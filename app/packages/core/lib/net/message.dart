import 'dart:math' as math;
import 'dart:typed_data';

import '../adventure/worlds.dart';
import '../avatar/look.dart';
import '../catalog/blocks.dart';
import '../catalog/furniture.dart';
import '../save/save_data.dart';
import 'edit.dart';
import 'peer.dart';
import 'wire.dart';

/// Resume lo que dos juegos deben tener igual para entenderse: mensajes, bloques, muebles y mundos.
/// Si no coincide, uno de los dos está sin actualizar.
final int netStamp = () {
  const protocol = 3;
  var h = 0x811C9DC5 ^ protocol;
  for (final word in [for (final b in blocks) b.id, for (final f in furniture) f.id, for (final w in WorldId.values) w.name]) {
    for (final c in [...word.codeUnits, 0]) {
      h = (h ^ c) * 0x01000193 & 0xFFFFFFFF;
    }
  }
  return h;
}();

/// Jugadores en una isla, contando a quien la abre.
const maxPlayers = 6;

/// Por qué no se entra o por qué se acabó.
enum Goodbye {
  version('Las dos teles o teléfonos necesitan la misma versión del juego.'),
  full('Esa isla está llena.'),
  closed('La isla se cerró.'),
  expelled('Volviste a tu isla.'),
  lost('Se perdió la conexión.');

  const Goodbye(this.text);
  final String text;
}

/// Gestos y tajos: lo que ocurre una vez.
enum Act { wave, dance, jump, spin, slash }

/// Un jugador que llega con la bienvenida.
typedef Guest = ({int id, AvatarLook look});

/// Lo que se dicen dos juegos. Quien abre la isla manda: reparte los números y ordena los cambios.
sealed class NetMessage {
  const NetMessage();

  /// El mensaje entero, listo para enviar.
  Uint8List get frame {
    final w = WireWriter();
    _write(w);
    return FrameReader.wrap(w.take());
  }

  void _write(WireWriter w);

  static final _random = math.Random();
  static AvatarLook _look(WireReader r) => validLook(r.json(), _random);
  static T _of<T>(List<T> all, int i) => i < all.length ? all[i] : throw const FormatException('valor desconocido');

  static NetMessage read(Uint8List body) {
    final r = WireReader(body);
    final m = switch (r.u8()) {
      0 => Hello(r.u32(), _look(r)),
      1 => Welcome(
        me: r.u8(),
        canBuild: r.flag(),
        players: [for (var n = r.u8(); n > 0; n--) (id: r.u8(), look: _look(r))],
        blocks: r.json(),
        furniture: [for (var n = r.u16(); n > 0; n--) Edit.read(r)],
      ),
      2 => Bye(_of(Goodbye.values, r.u8())),
      3 => Joined(r.u8(), _look(r)),
      4 => Left(r.u8()),
      5 => Dressed(r.u8(), _look(r)),
      6 => Moved(r.u8(), Pose()..read(r)),
      7 => Acted(r.u8(), _of(Act.values, r.u8())),
      8 => Edited([for (var n = r.u16(); n > 0; n--) Edit.read(r)]),
      9 => Rights(canBuild: r.flag()),
      10 => const Ping(),
      _ => throw const FormatException('mensaje desconocido'),
    };
    if (!r.done) throw const FormatException('sobran datos');
    return m;
  }
}

/// Primer mensaje de quien llega.
class Hello extends NetMessage {
  const Hello(this.stamp, this.look);
  final int stamp;
  final AvatarLook look;
  @override
  void _write(WireWriter w) => w
    ..u8(0)
    ..u32(stamp)
    ..json(look.toJson());
}

/// La isla entera: quién está, los bloques y los muebles.
class Welcome extends NetMessage {
  const Welcome({required this.me, required this.canBuild, required this.players, required this.blocks, required this.furniture});
  final int me;
  final bool canBuild;
  final List<Guest> players;
  final Object? blocks;
  final List<Edit> furniture;
  @override
  void _write(WireWriter w) {
    w
      ..u8(1)
      ..u8(me)
      ..flag(canBuild)
      ..u8(players.length);
    for (final p in players) {
      w
        ..u8(p.id)
        ..json(p.look.toJson());
    }
    w
      ..json(blocks)
      ..u16(furniture.length);
    for (final e in furniture) {
      e.write(w);
    }
  }
}

class Bye extends NetMessage {
  const Bye(this.why);
  final Goodbye why;
  @override
  void _write(WireWriter w) => w
    ..u8(2)
    ..u8(why.index);
}

class Joined extends NetMessage {
  const Joined(this.id, this.look);
  final int id;
  final AvatarLook look;
  @override
  void _write(WireWriter w) => w
    ..u8(3)
    ..u8(id)
    ..json(look.toJson());
}

class Left extends NetMessage {
  const Left(this.id);
  final int id;
  @override
  void _write(WireWriter w) => w
    ..u8(4)
    ..u8(id);
}

class Dressed extends NetMessage {
  const Dressed(this.id, this.look);
  final int id;
  final AvatarLook look;
  @override
  void _write(WireWriter w) => w
    ..u8(5)
    ..u8(id)
    ..json(look.toJson());
}

class Moved extends NetMessage {
  const Moved(this.id, this.pose);
  final int id;
  final Pose pose;
  @override
  void _write(WireWriter w) {
    w
      ..u8(6)
      ..u8(id);
    pose.write(w);
  }
}

class Acted extends NetMessage {
  const Acted(this.id, this.act);
  final int id;
  final Act act;
  @override
  void _write(WireWriter w) => w
    ..u8(7)
    ..u8(id)
    ..u8(act.index);
}

class Edited extends NetMessage {
  const Edited(this.edits);
  final List<Edit> edits;

  /// Cambios que caben en un mensaje; lo demás va en otro.
  static const max = 2000;
  @override
  void _write(WireWriter w) {
    w
      ..u8(8)
      ..u16(edits.length);
    for (final e in edits) {
      e.write(w);
    }
  }
}

/// Si las visitas pueden construir.
class Rights extends NetMessage {
  const Rights({required this.canBuild});
  final bool canBuild;
  @override
  void _write(WireWriter w) => w
    ..u8(9)
    ..flag(canBuild);
}

/// Sigo aquí.
class Ping extends NetMessage {
  const Ping();
  @override
  void _write(WireWriter w) => w.u8(10);
}
