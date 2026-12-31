import '../catalog/furniture.dart';
import '../furniture/furniture_store.dart';
import 'wire.dart';

/// Un cambio en la isla que se cuenta a los demás: un bloque o un mueble.
sealed class Edit {
  const Edit();

  void write(WireWriter w);

  static Edit read(WireReader r) => switch (r.u8()) {
    0 => BlockEdit(r.i16(), r.i16(), r.i16(), r.u16()),
    1 => FurnitureAdded(uid: r.u32(), id: _known(r.u16()), x: r.f64(), y: r.f64(), z: r.f64(), rot: r.u8() & 3, color: r.u32() & 0xFFFFFF, on: r.flag()),
    2 => FurnitureRemoved(r.u32()),
    3 => FurnitureTurned(r.u32(), on: r.flag(), back: r.flag()),
    _ => throw const FormatException('cambio desconocido'),
  };

  static String _known(int i) => i < furniture.length ? furniture[i].id : throw const FormatException('mueble desconocido');
}

/// La celda queda con [value], el valor crudo de la cuadrícula; 0 = vacía.
class BlockEdit extends Edit {
  const BlockEdit(this.x, this.y, this.z, this.value);
  final int x, y, z, value;

  @override
  void write(WireWriter w) => w
    ..u8(0)
    ..i16(x)
    ..i16(y)
    ..i16(z)
    ..u16(value);
}

class FurnitureAdded extends Edit {
  const FurnitureAdded({
    required this.uid,
    required this.id,
    required this.x,
    required this.y,
    required this.z,
    required this.rot,
    required this.color,
    required this.on,
  });
  FurnitureAdded.of(Placed p) : this(uid: p.uid, id: p.id, x: p.x, y: p.y, z: p.z, rot: p.rot, color: p.color, on: p.on);
  final int uid, rot, color;
  final String id;
  final double x, y, z;
  final bool on;

  @override
  void write(WireWriter w) => w
    ..u8(1)
    ..u32(uid)
    ..u16(furniture.indexWhere((f) => f.id == id))
    ..f64(x)
    ..f64(y)
    ..f64(z)
    ..u8(rot)
    ..u32(color)
    ..flag(on);
}

class FurnitureRemoved extends Edit {
  const FurnitureRemoved(this.uid);
  final int uid;

  @override
  void write(WireWriter w) => w
    ..u8(2)
    ..u32(uid);
}

/// Encendido, abierto o tocado. [back] = la puerta abre hacia atrás.
class FurnitureTurned extends Edit {
  const FurnitureTurned(this.uid, {required this.on, required this.back});
  FurnitureTurned.of(Placed p) : this(p.uid, on: p.on, back: p.side < 0);
  final int uid;
  final bool on, back;

  @override
  void write(WireWriter w) => w
    ..u8(3)
    ..u32(uid)
    ..flag(on)
    ..flag(back);
}
