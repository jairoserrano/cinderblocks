import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import 'hud.dart' show FoundIsland;
import 'lan.dart';

const available = true;

/// Puerto donde se pregunta quién hay (UDP) y donde se juega (TCP). Si el segundo está ocupado se usa otro: va en la respuesta.
const _port = 41587;

/// «¿Hay alguien?» y «aquí estoy», seguido de los datos en JSON.
final _ask = Uint8List.fromList(utf8.encode('CINDERBLOCKS?')), _here = Uint8List.fromList(utf8.encode('CINDERBLOCKS!'));

bool _starts(Uint8List data, Uint8List with_) {
  if (data.length < with_.length) return false;
  for (var i = 0; i < with_.length; i++) {
    if (data[i] != with_[i]) return false;
  }
  return true;
}

/// Direcciones de casa: con el resto de internet no se habla.
@visibleForTesting
bool isHome(InternetAddress a) {
  if (a.isLoopback || a.isLinkLocal) return true;
  final b = a.rawAddress;
  return b.length == 4 && (b[0] == 10 || b[0] == 172 && b[1] >= 16 && b[1] < 32 || b[0] == 192 && b[1] == 168);
}

/// Android apaga la escucha de los mensajes para todos si nadie la pide.
const _android = MethodChannel('cinderblocks/red');
Future<void> _hearAll({required bool on}) async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await _android.invokeMethod<void>('escuchar', on);
  } catch (e) {
    debugPrint('Sin escucha de red: $e');
  }
}

class _Link implements LanLink {
  _Link(this._socket) {
    _socket.setOption(SocketOption.tcpNoDelay, true);
    // Los fallos de envío también acaban en la escucha.
    unawaited(_socket.done.catchError((_) {}));
    _data = _socket.listen((d) => _end?.data(d), onError: (_) => _end?.lost(), onDone: () => _end?.lost())..pause();
  }
  final Socket _socket;
  late final StreamSubscription<Uint8List> _data;
  LinkEnd? _end;

  @override
  void listen(LinkEnd end) {
    _end = end;
    _data.resume();
  }

  @override
  void send(Uint8List frame) => _socket.add(frame);

  @override
  void close() => unawaited(
    _socket.flush().timeout(const Duration(seconds: 1)).catchError((_) {}).whenComplete(() {
      _data.cancel();
      _socket.destroy();
    }),
  );
}

class _Host implements LanHost {
  _Host(this._server, this._udp, this._card, LinkEnd Function(Link) accept) {
    _server.listen((s) {
      if (!isHome(s.remoteAddress)) return s.destroy();
      final link = _Link(s);
      link.listen(accept(link));
    }, onError: (_) {});
    _udp.listen((e) {
      if (e != RawSocketEvent.read) return;
      final d = _udp.receive();
      if (d == null || !isHome(d.address) || !_starts(d.data, _ask)) return;
      final c = _card(), text = {'id': _id, 'v': netStamp, 'name': c.name, 'n': c.players, 'full': c.full, 'port': _server.port};
      _udp.send([..._here, ...utf8.encode(jsonEncode(text))], d.address, d.port);
    }, onError: (_) {});
  }
  final ServerSocket _server;
  final RawDatagramSocket _udp;
  final LanCard _card;
  final _id = math.Random().nextInt(1 << 32);

  @override
  void close() {
    _server.close();
    _udp.close();
    _hearAll(on: false);
  }
}

Future<LanHost> open(LanCard card, LinkEnd Function(Link) accept) async {
  ServerSocket server;
  try {
    server = await ServerSocket.bind(InternetAddress.anyIPv4, _port);
  } on SocketException {
    server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
  }
  try {
    final udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, _port, reuseAddress: true);
    await _hearAll(on: true);
    return _Host(server, udp, card, accept);
  } catch (_) {
    await server.close();
    rethrow;
  }
}

typedef _Seen = ({FoundIsland island, InternetAddress address, int port, int at});

class _Search implements LanSearch {
  _Search(this._onFound) {
    _look();
    _timer = Timer.periodic(const Duration(milliseconds: 1500), (_) => _look());
  }
  final void Function(List<FoundIsland>) _onFound;
  final _clock = Stopwatch()..start();
  final _seen = <String, _Seen>{};
  late final Timer _timer;
  RawDatagramSocket? _udp;
  int _round = 0;
  bool _closed = false;

  Future<RawDatagramSocket?> _socket() async {
    if (_udp case final u?) return u;
    try {
      final u = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      if (_closed) {
        u.close();
        return null;
      }
      u
        ..broadcastEnabled = true
        ..listen(
          (e) {
            if (e != RawSocketEvent.read) return;
            final d = u.receive();
            if (d != null) _heard(d);
          },
          onError: (_) => _drop(u),
          onDone: () => _drop(u),
        );
      return _udp = u;
    } catch (e) {
      debugPrint('No se puede buscar: $e');
      return null;
    }
  }

  /// Windows cierra el puerto si alguien contesta que no hay nadie: se abre otro en la vuelta siguiente.
  void _drop(RawDatagramSocket u) {
    u.close();
    if (_udp == u) _udp = null;
  }

  Future<void> _look() async {
    final u = await _socket();
    if (u == null || _closed) return;
    void ask(InternetAddress to) {
      try {
        u.send(_ask, to, _port);
      } catch (_) {
        // Esa red no deja; quedan las demás.
      }
    }

    ask(InternetAddress('255.255.255.255'));
    ask(InternetAddress.loopbackIPv4);
    // Hay redes que no reparten los mensajes para todos: si nadie contesta, se pregunta aparato por aparato.
    final sweep = _seen.isEmpty && _round % 4 == 2;
    _round++;
    final List<NetworkInterface> cards;
    try {
      cards = await NetworkInterface.list(type: InternetAddressType.IPv4);
    } catch (_) {
      return;
    }
    for (final a in [for (final c in cards) ...c.addresses]) {
      if (!isHome(a) || a.isLoopback) continue;
      final b = a.rawAddress;
      InternetAddress at(int last) => InternetAddress.fromRawAddress(Uint8List.fromList([b[0], b[1], b[2], last]));
      ask(at(255));
      for (var i = 1; sweep && i < 255; i++) {
        if (i % 32 == 0) await Future<void>.delayed(const Duration(milliseconds: 20));
        if (_closed) return;
        if (i != b[3]) ask(at(i));
      }
    }
    // Las que dejaron de contestar se quitan.
    final before = _seen.length;
    _seen.removeWhere((_, s) => _clock.elapsedMilliseconds - s.at > 5500);
    if (_seen.length != before) _tell();
  }

  void _heard(Datagram d) {
    if (_closed || !isHome(d.address) || !_starts(d.data, _here)) return;
    try {
      final card = jsonDecode(utf8.decode(Uint8List.sublistView(d.data, _here.length)));
      if (card case {'id': final int id, 'v': final int v, 'name': final String name, 'n': final int n, 'full': final bool full, 'port': final int port}) {
        final key = '$id', clean = cleanName(name);
        // La misma isla contesta por cada red: vale la primera.
        final old = _seen[key];
        final island = (key: key, name: nameError(clean) == null ? clean : 'Alguien', players: n.clamp(1, maxPlayers), full: full, sameVersion: v == netStamp);
        _seen[key] = (island: island, address: old?.address ?? d.address, port: port, at: _clock.elapsedMilliseconds);
        if (old?.island != island) _tell();
      }
    } on FormatException {
      // No era para esto.
    }
  }

  void _tell() => _onFound([for (final s in _seen.values) s.island]);

  @override
  Future<LanLink?> join(String key) async {
    final s = _seen[key];
    if (s == null) return null;
    try {
      return _Link(await Socket.connect(s.address, s.port, timeout: const Duration(seconds: 5)));
    } catch (e) {
      debugPrint('No se pudo entrar: $e');
      return null;
    }
  }

  @override
  void close() {
    _closed = true;
    _timer.cancel();
    _udp?.close();
  }
}

Future<LanSearch> search(void Function(List<FoundIsland>) onFound) async => _Search(onFound);
