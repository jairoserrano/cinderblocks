import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

BlockAtlas get _atlas => BlockAtlas(
  Float64List.fromList([
    for (var i = 0; i < blocks.length * 3; i++) ...[0, 0, 1, 1],
  ]),
);

void main() {
  const x = Lot.x0 + 10, z = Lot.z0 + 10;

  test('poner, leer, girar y quitar; fuera o desconocido se rechaza', () {
    final g = VoxelGrid();
    expect(g.set(x, 0, z, const BlockCell('planks_stairs', 3)), isTrue);
    expect((g.get(x, 0, z)!.id, g.get(x, 0, z)!.rot, g.count), ('planks_stairs', 3, 1));
    expect(g.set(x, 0, z, null), isTrue);
    expect((g.get(x, 0, z), g.count), (null, 0));
    expect(g.set(Grid.x1, 0, 0, const BlockCell('dirt')), isFalse);
    expect(g.set(x, 0, z, const BlockCell('inventado')), isFalse);
  });

  test('guardar y cargar devuelve lo mismo; lo dañado no rompe', () {
    final g = VoxelGrid(), r = math.Random(4), kept = <BlockPos, (String, int)>{};
    for (var i = 0; i < 900; i++) {
      final p = BlockPos(x + r.nextInt(24) - 9, r.nextInt(12), z + r.nextInt(24) - 9), b = blocks[r.nextInt(blocks.length)], rot = r.nextInt(4);
      g.set(p.x, p.y, p.z, BlockCell(b.id, rot));
      kept[p] = (b.id, rot);
    }
    final h = VoxelGrid()..load(g.serialize());
    final seen = <BlockPos, (String, int)>{};
    h.forEach((x, y, z, c) => seen[BlockPos(x, y, z)] = (c.id, c.rot));
    expect(seen, kept);
    for (final bad in [
      null,
      'x',
      <Object?>[],
      [1, 2],
      [1, 0, 0, 0, 5, 5, 5, -3, 9, 1],
      [1, 0, 0, 0, 9, 9, 9, 0, 3, 99999],
    ]) {
      h.load(bad);
      expect(h.count, 0);
    }
  });

  test('el rayo coincide con probar todas las cajas', () {
    final g = VoxelGrid(), r = math.Random(9), boxes = <(Box, BlockPos)>[];
    for (var i = 0; i < 260; i++) {
      g.set(x + r.nextInt(12), r.nextInt(9), z + r.nextInt(12), BlockCell(blocks[r.nextInt(blocks.length)].id, r.nextInt(4)));
    }
    g.forEach((x, y, z, c) {
      final all = Solid();
      final out = <Solid>[];
      g.collect(Box(x + 0.01, y + 0.01, z + 0.01, x + 0.99, y + 0.99, z + 0.99), out);
      for (final s in out) {
        boxes.add((Box(s.x0, s.y0, s.z0, s.x1, s.y1, s.z1), BlockPos(x, y, z)));
      }
      expect(all.bounce, 0);
    });
    // Sin contar el agua, que no se choca pero sí se señala.
    final ray = Ray(), a = RayHit()..liquids = false, b = RayHit();
    for (var i = 0; i < 600; i++) {
      final yaw = r.nextDouble() * tau, pitch = r.nextDouble() * 3 - 1.5;
      ray.set(
        x + r.nextDouble() * 30 - 9,
        r.nextDouble() * 14,
        z + r.nextDouble() * 30 - 9,
        math.cos(yaw) * math.cos(pitch),
        math.sin(pitch),
        math.sin(yaw) * math.cos(pitch),
      );
      a.reset(25);
      b.reset(25);
      g.raycast(ray, a);
      for (final (box, at) in boxes) {
        b.box(ray, box, at);
      }
      expect(a.found, b.found, reason: 'rayo $i');
      if (a.found) expect(a.distance, closeTo(b.distance, 1e-6));
    }
  });

  test('la malla oculta las caras compartidas y mira hacia fuera', () {
    final g = VoxelGrid(), mesher = ChunkMesher(_atlas);
    int quads(String id) {
      g.clear();
      g.set(x, 3, z, BlockCell(id));
      g.set(x + 1, 3, z, BlockCell(id));
      var n = 0;
      for (final c in g.dirty) {
        final (s, t) = mesher.build(g, c);
        n += (s.indices.length + t.indices.length) ~/ 6;
        for (final m in [s, t]) {
          for (var i = 0; i < m.indices.length; i += 3) {
            List<double> p(int k) => [for (var a = 0; a < 3; a++) m.positions[m.indices[i + k] * 3 + a]];
            final a = p(0), b = p(1), c = p(2), u = [for (var k = 0; k < 3; k++) b[k] - a[k]], v = [for (var k = 0; k < 3; k++) c[k] - a[k]];
            final cross = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
            var dot = 0.0;
            for (var k = 0; k < 3; k++) {
              dot += cross[k] * m.normals[m.indices[i] * 3 + k];
            }
            expect(dot, greaterThan(0));
          }
        }
      }
      g.dirty.clear();
      return n;
    }

    expect(quads('dirt'), 10);
    expect(quads('glass'), 10);
    expect(quads('planks_slab'), 10);
    expect(quads('planks_stairs'), greaterThan(12));
  });

  test('sobre la parcela no se dibuja la cara de abajo y la base se oscurece', () {
    final g = VoxelGrid()..set(x, 0, z, const BlockCell('dirt'));
    final (m, _) = ChunkMesher(_atlas).build(g, g.dirty.firstWhere((c) => !g.isEmpty(c)));
    expect(m.indices.length ~/ 6, 5);
    final low = [
      for (var i = 0; i < m.vertexCount; i++)
        if (m.normals[i * 3 + 1] == 0) (m.positions[i * 3 + 1], m.colors[i * 4]),
    ];
    final base = low.map((e) => e.$1).reduce(math.min);
    expect(low.where((e) => e.$1 == base).every((e) => e.$2 < 0.9), isTrue);
    expect(low.where((e) => e.$1 > base).every((e) => e.$2 > 0.9), isTrue);
  });

  test('mallar un trozo lleno es rápido', () {
    final g = VoxelGrid(), r = math.Random(2);
    for (var i = 0; i < 4096; i++) {
      if (r.nextBool()) g.set(Grid.x0 + (i & 15), Grid.y0 + (i >> 8), Grid.z0 + 64 + (i >> 4 & 15), const BlockCell('brick'));
    }
    final mesher = ChunkMesher(_atlas), chunk = g.dirty.firstWhere((c) => !g.isEmpty(c));
    mesher.build(g, chunk);
    final sw = Stopwatch()..start();
    for (var i = 0; i < 10; i++) {
      mesher.build(g, chunk);
    }
    // ignore: avoid_print
    print('trozo al 50 %: ${sw.elapsedMicroseconds / 10000} ms');
    expect(sw.elapsedMilliseconds, lessThan(600));
  });
}
