import 'dart:typed_data';

import '../avatar/look.dart';
import 'edit.dart';
import 'message.dart';
import 'peer.dart';
import 'wire.dart';

/// Una conexión abierta, sin saber de qué está hecha.
abstract interface class Link {
  void send(Uint8List frame);

  /// Cierra cuando haya salido lo enviado.
  void close();
}

/// Lo que la partida pone y lo que quiere saber.
abstract interface class RoomKeeper {
  /// La casa tal como está, para quien llega.
  ({Object? blocks, List<Edit> furniture}) home();

  /// Aplica lo que hizo una visita y devuelve lo que se aceptó y lo que hay que deshacerle.
  /// Sin [building] solo valen las puertas y los interruptores.
  ({List<Edit> done, List<Edit> undo}) review(List<Edit> edits, {required bool building});

  /// Cambios que ya son definitivos.
  void changed(List<Edit> edits);

  /// Se entró en otra isla.
  void welcomed(Welcome w);
  void arrived(Peer p);
  void gone(Peer p);
  void rights({required bool canBuild});

  /// Se acabó sin que nadie de aquí lo pidiera.
  void ended(Goodbye why);
}

/// Lo que llega de una conexión se entrega aquí. Quien esté al otro lado puede mandar cualquier cosa: lo ilegible corta.
class LinkEnd {
  LinkEnd._(this._link, int max, this._onMessage, this._onLost) : _frames = FrameReader(max);
  final Link _link;
  final FrameReader _frames;
  final void Function(NetMessage) _onMessage;
  final void Function() _onLost;
  bool _open = true;

  /// Segundos sin oír nada y sin decir nada, y mensajes recibidos en este segundo.
  double _silence = 0, _quiet = 0, _second = 0;
  int _received = 0;
  static const _patience = 8.0, _heartbeat = 2.0, _flood = 400;

  void data(Uint8List chunk) {
    if (!_open) return;
    _silence = 0;
    try {
      _frames.add(chunk, (body) {
        if (!_open) return;
        if (++_received > _flood) throw const FormatException('demasiados mensajes');
        _onMessage(NetMessage.read(body));
      });
    } on FormatException {
      lost();
    }
  }

  /// La conexión se cayó.
  void lost() {
    if (!_open) return;
    close();
    _onLost();
  }

  void close() {
    if (!_open) return;
    _open = false;
    _link.close();
  }

  void _send(Uint8List frame) {
    if (!_open) return;
    _quiet = 0;
    _link.send(frame);
  }

  void _tick(double dt) {
    if ((_second += dt) >= 1) {
      _second = 0;
      _received = 0;
    }
    if ((_silence += dt) > _patience) return lost();
    if ((_quiet += dt) > _heartbeat) _send(const Ping().frame);
  }
}

/// Una isla compartida: a quién se ve y cómo se cuentan las cosas. No sabe de red ni de pantalla.
sealed class Room {
  Room(this.keeper, this.peers);
  final RoomKeeper keeper;
  final Peers peers;

  /// Si las visitas pueden construir.
  bool get canBuild => _canBuild;
  bool _canBuild = true;

  void _tell(NetMessage m);

  void move(Pose p);
  void act(Act a);
  void dress(AvatarLook look);
  void edit(List<Edit> edits) {
    for (var i = 0; i < edits.length; i += Edited.max) {
      _tell(Edited(edits.length <= Edited.max ? edits : edits.skip(i).take(Edited.max).toList()));
    }
  }

  /// Latidos y conexiones muertas. Se llama también con el juego en pausa.
  void tick(double dt);
  void close();

  static void _play(Peer p, Act a) => a == Act.slash ? p.slash = true : p.emote = Emote.values[a.index];
}

class _Visitor {
  late final LinkEnd end;

  /// null hasta que se presenta.
  Peer? peer;
}

/// Quien abre su isla. Da los números, aprueba los cambios y los cuenta a todos en el mismo orden.
class HostRoom extends Room {
  HostRoom(super.keeper, super.peers, this._look);
  AvatarLook _look;
  final _visitors = <_Visitor>[];

  /// Un mensaje de visita nunca es largo.
  static const _maxFrame = 1 << 17;

  bool get full => peers.count >= maxPlayers - 1;

  LinkEnd accept(Link link) {
    final v = _Visitor();
    v.end = LinkEnd._(link, _maxFrame, (m) => _hear(v, m), () => _drop(v));
    _visitors.add(v);
    if (_visitors.length > maxPlayers * 2) _refuse(v, Goodbye.full);
    return v.end;
  }

  void _refuse(_Visitor v, Goodbye why) {
    v.end._send(Bye(why).frame);
    v.end.close();
    _drop(v);
  }

  void _drop(_Visitor v) {
    if (!_visitors.remove(v)) return;
    final p = v.peer;
    if (p == null) return;
    peers.remove(p.id);
    _tell(Left(p.id));
    keeper.gone(p);
  }

  void _hear(_Visitor v, NetMessage m) {
    final p = v.peer;
    if (p == null) {
      if (m is Hello) _greet(v, m);
      return;
    }
    switch (m) {
      case Moved(:final pose):
        p.moved(pose);
        _tell(Moved(p.id, pose), v);
      case Acted(:final act):
        Room._play(p, act);
        _tell(Acted(p.id, act), v);
      case Dressed(:final look):
        p.look = look;
        _tell(Dressed(p.id, look), v);
      case Edited(:final edits):
        final r = keeper.review(edits, building: canBuild);
        // También a quien lo hizo: así todos ven lo mismo aunque dos toquen el mismo sitio a la vez.
        if (r.done.isNotEmpty) _tell(Edited(r.done));
        if (r.undo.isNotEmpty) v.end._send(Edited(r.undo).frame);
      case Bye():
        v.end.lost();
      default:
    }
  }

  void _greet(_Visitor v, Hello h) {
    if (h.stamp != netStamp) return _refuse(v, Goodbye.version);
    var id = 1;
    while (id < maxPlayers && peers[id] != null) {
      id++;
    }
    if (id == maxPlayers) return _refuse(v, Goodbye.full);
    final p = Peer(id, h.look), home = keeper.home();
    v.end._send(
      Welcome(
        me: id,
        canBuild: canBuild,
        players: [(id: 0, look: _look), for (final o in peers.all) (id: o.id, look: o.look)],
        blocks: home.blocks,
        furniture: home.furniture,
      ).frame,
    );
    _tell(Joined(id, h.look));
    v.peer = p;
    peers.add(p);
    keeper.arrived(p);
  }

  @override
  void _tell(NetMessage m, [_Visitor? except]) {
    if (_visitors.isEmpty) return;
    final frame = m.frame;
    for (final v in _visitors) {
      if (v != except && v.peer != null) v.end._send(frame);
    }
  }

  @override
  void move(Pose p) => _tell(Moved(0, p));
  @override
  void act(Act a) => _tell(Acted(0, a));
  @override
  void dress(AvatarLook look) => _tell(Dressed(0, _look = look));

  void allow({required bool building}) {
    _canBuild = building;
    _tell(Rights(canBuild: building));
  }

  void expel(int id) {
    for (final v in [..._visitors]) {
      if (v.peer?.id == id) _refuse(v, Goodbye.expelled);
    }
  }

  @override
  void tick(double dt) {
    for (final v in [..._visitors]) {
      v.end._tick(dt);
    }
  }

  @override
  void close() {
    for (final v in [..._visitors]) {
      v.end
        .._send(const Bye(Goodbye.closed).frame)
        ..close();
    }
    _visitors.clear();
    peers.clear();
  }
}

/// Quien entra en la isla de otra persona.
class GuestRoom extends Room {
  GuestRoom(super.keeper, super.peers, Link link, AvatarLook look) {
    end = LinkEnd._(link, _maxFrame, _hear, () => _end(Goodbye.lost));
    _tell(Hello(netStamp, look));
  }
  late final LinkEnd end;

  /// Cabe una isla con todos los bloques.
  static const _maxFrame = 1 << 21;

  /// Número propio; −1 hasta que dan la bienvenida.
  int me = -1;
  bool _over = false;

  void _end(Goodbye why) {
    if (_over) return;
    _over = true;
    end.close();
    peers.clear();
    keeper.ended(why);
  }

  void _hear(NetMessage m) {
    switch (m) {
      case Bye(:final why):
        _end(why);
      case Welcome() when me < 0:
        me = m.me;
        _canBuild = m.canBuild;
        for (final p in m.players) {
          if (p.id != me && p.id < maxPlayers) peers.add(Peer(p.id, p.look));
        }
        keeper.welcomed(m);
      case _ when me < 0:
        break;
      case Joined(:final id, :final look) when id != me && id < maxPlayers:
        final p = Peer(id, look);
        peers.add(p);
        keeper.arrived(p);
      case Left(:final id):
        final p = peers[id];
        if (p == null) return;
        peers.remove(id);
        keeper.gone(p);
      case Dressed(:final id, :final look):
        peers[id]?.look = look;
      case Moved(:final id, :final pose):
        peers[id]?.moved(pose);
      case Acted(:final id, :final act):
        final p = peers[id];
        if (p != null) Room._play(p, act);
      case Edited(:final edits):
        keeper.changed(edits);
      case Rights(:final canBuild):
        _canBuild = canBuild;
        keeper.rights(canBuild: canBuild);
      default:
    }
  }

  @override
  void _tell(NetMessage m) => end._send(m.frame);
  @override
  void move(Pose p) => _tell(Moved(0, p));
  @override
  void act(Act a) => _tell(Acted(0, a));
  @override
  void dress(AvatarLook look) => _tell(Dressed(0, look));
  @override
  void tick(double dt) => end._tick(dt);
  @override
  void close() {
    _over = true;
    end
      .._send(const Bye(Goodbye.closed).frame)
      ..close();
    peers.clear();
  }
}
