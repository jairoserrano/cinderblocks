import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

const x = Lot.x0 + 12.0, z = Lot.z0 + 12.0;

void main() {
  late FurnitureStore s;
  setUp(() => s = FurnitureStore());
  Placed put(String id, double dx, double dz, {double y = 0, int rot = 0, bool on = false}) =>
      s.add(id: id, x: x + dx, y: y, z: z + dz, rot: rot, color: 0x123456, on: on)!;
  bool fits(String id, double dx, double dz, {double y = 0, int rot = 0}) => s.fits(id: id, x: x + dx, y: y, z: z + dz, rot: rot);

  test('todos los muebles tienen forma, y las cajas no se salen de su huella', () {
    for (final f in furniture) {
      final shape = furnitureShapes[f.id]!, full = fullBox(f);
      for (final b in shape.boxes) {
        expect(b.$1 >= full.$1 - 0.01 && b.$4 <= full.$4 + 0.01 && b.$3 >= full.$3 - 0.01 && b.$6 <= full.$6 + 0.01, isTrue, reason: f.id);
        expect(b.$1 < b.$4 && b.$2 < b.$5 && b.$3 < b.$6, isTrue, reason: f.id);
      }
      if (f.action == FurnitureAction.sit || f.action == FurnitureAction.lie) expect(shape.seats, isNotEmpty, reason: f.id);
    }
    expect(furnitureShapes.length, furniture.length);
  });

  test('no se solapan, pero el oso va en el sofá, la alfombra debajo y el cuadro encima de la cama', () {
    put('sofa', 0, 0);
    expect(fits('armchair', 0.5, 0), isFalse);
    expect(fits('armchair', 2, 0), isTrue);
    expect(fits('rug_rect', 0, 0), isTrue);
    expect(s.topAt(x, 1, z + 0.1), closeTo(0.48, 1e-9));
    expect(fits('teddy', 0, 0.15, y: 0.48), isTrue);
    expect(fits('teddy', 0, 0.15), isFalse);
    expect(fits('table', 0, 0, y: 1), isFalse, reason: 'un mueble grande no se sube a otro');
    final bear = s.add(id: 'teddy', x: x, y: 0.48, z: z + 0.15, rot: 0, color: 1)!;
    expect(s.onTopOf(1), [bear.uid]);
  });

  test('girar cambia la huella', () {
    put('bookshelf', 0, 0, rot: 1);
    final b = Box();
    s.boxOf(s.items[1]!, b);
    expect((b.x1 - b.x0, b.z1 - b.z0), (0.5, 1.0));
    expect(s.topAt(x, 3, z + 0.4), closeTo(2, 1e-9));
    expect(s.topAt(x + 0.4, 3, z), isNull);
  });

  test('la puerta abierta deja pasar, se abre lejos de quien empuja y se puede volver a señalar', () {
    final d = put('door', 0, 0), out = <Solid>[], region = Box(x - 1, 0, z - 1, x + 1, 2, z + 1);
    s.collect(region, out);
    expect(out, isNotEmpty);
    expect(s.toggle(d.uid, Pos(x, 0, z + 1)), isTrue);
    expect(d.side, -1);
    out.clear();
    s.collect(region, out);
    expect(out, isEmpty);
    final hit = RayHit()..reset(5);
    s.raycast(Ray()..set(x - 0.42, 1, z - 3, 0, 0, 1), hit);
    expect(hit.target, d.uid);
  });

  test('sentarse elige el puesto cercano y el columpio coge impulso', () {
    final sofa = put('sofa', 0, 0, rot: 1);
    final seat = s.seat(sofa.uid, Pos(x + 1, 0, z - 1))!;
    expect(seat.lying, isFalse);
    expect(seat.spot.z, closeTo(z - 0.37, 1e-9));
    expect(seat.spot.yaw, closeTo(math.pi / 2, 1e-9));
    final w = put('swing', 4, 4);
    var still = 0.0, high = 0.0;
    for (var i = 0; i < 300; i++) {
      s.update(1 / 60);
      still = math.max(still, w.angle.abs());
    }
    for (var i = 0; i < 600; i++) {
      s.seat(w.uid, Pos(x, 0, z));
      s.update(1 / 60);
      high = math.max(high, w.angle.abs());
    }
    expect(still, lessThan(0.05));
    expect(high, greaterThan(0.3));
  });

  test('guardar y cargar conserva todo; lo dañado se salta', () {
    put('tv', 0, 0, rot: 2, on: true);
    put('table_lamp', 3, 3, rot: 3);
    final data = jsonDecode(jsonEncode(s.serialize()));
    final t = FurnitureStore()..load(data);
    expect(jsonEncode(t.serialize()), jsonEncode(s.serialize()));
    expect(t.items.values.first.on, isTrue);
    t.load([
      1,
      ['nada', 0, 0, 0, 0],
      ['sofa', 'x', 0, 0, 0],
      ['sofa', x, 0, z, 7],
      ['sofa', x, 0, z, 0],
    ]);
    expect(t.items.length, 1);
  });

  test('las casas listas caben: bloques y muebles válidos y sin solaparse', () {
    final houses = Prefab.listFromJson(jsonDecode(File('../../assets/world/prefabs.json').readAsStringSync()));
    expect(houses.length, 5);
    for (final h in houses) {
      expect(h.w <= Lot.x1 - Lot.x0 && h.d <= Lot.z1 - Lot.z0, isTrue, reason: h.id);
      final grid = VoxelGrid();
      for (final b in h.blocks) {
        expect(grid.set(Lot.x0 + b.x, b.y, Lot.z0 + b.z, BlockCell(b.id, b.rot)), isTrue, reason: '${h.id} ${b.id}');
      }
      s.clear();
      for (final f in h.furniture) {
        final at = (x: Lot.x0 + f.x, y: f.y, z: Lot.z0 + f.z);
        expect(
          s.fits(id: f.id, x: at.x, y: at.y, z: at.z, rot: f.rot),
          isTrue,
          reason: '${h.id}: ${f.id} en ${f.x}, ${f.y}, ${f.z}',
        );
        s.add(id: f.id, x: at.x, y: at.y, z: at.z, rot: f.rot, color: 0);
      }
    }
  });
}
