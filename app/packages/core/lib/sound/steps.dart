import 'dart:math' as math;
import 'dart:typed_data';

import '../catalog/blocks.dart';
import '../geom.dart';
import '../voxel/voxel_grid.dart';
import '../world/island.dart';
import 'wav.dart';

/// Lo que se pisa, en cuanto a cómo suena.
enum Surface { grass, sand, stone, wood }

const _blocks = {
  'grass': Surface.grass,
  'dirt': Surface.grass,
  'leaves': Surface.grass,
  'cloud': Surface.grass,
  'sand': Surface.sand,
  'snow': Surface.sand,
  'log': Surface.wood,
  'planks': Surface.wood,
  'planks_dark': Surface.wood,
  'planks_slab': Surface.wood,
  'planks_stairs': Surface.wood,
};

/// Suelo bajo los pies [p].
Surface surfaceUnder(Pos p, Island island, VoxelGrid voxels) {
  final v = voxels.valueAt(p.x.floor(), (p.y - 0.05).floor(), p.z.floor());
  if (v != 0) return _blocks[blocks[(v >> 2) - 1].id] ?? Surface.stone;
  final zone = island.zoneAt(p.x, p.y, p.z), id = zone < 0 ? '' : island.zones[zone].id;
  // Por encima del terreno: puentes, muelle y muebles son de madera; las escaleras de las lomas y la plaza, de piedra.
  if (p.y > island.groundY(p.x, p.z) + 0.12) return const {'cerro', 'plaza', 'pueblo', 'torre'}.contains(id) ? Surface.stone : Surface.wood;
  return switch (id) {
    'playa' || '' => Surface.sand,
    'plaza' => Surface.stone,
    _ => Surface.grass,
  };
}

/// Una pisada: roce (ruido filtrado) y golpe (tono grave que cae).
Uint8List synthesizeStep(Surface s) {
  final (length, low, high, rub, attack, thud, hz) = switch (s) {
    Surface.grass => (0.11, 500.0, 2600.0, 0.8, 0.012, 0.35, 110.0),
    Surface.sand => (0.15, 300.0, 1500.0, 1.0, 0.03, 0.2, 90.0),
    Surface.stone => (0.08, 900.0, 4200.0, 0.55, 0.001, 0.7, 190.0),
    Surface.wood => (0.13, 250.0, 1400.0, 0.4, 0.001, 1.0, 165.0),
  };
  final mix = Float64List((length * soundRate).round()), random = math.Random(3 + s.index), n = mix.length;
  final noise = Band(low, high);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / soundRate, k = i / n, fade = (1 - k) * (1 - k), rise = math.min(1.0, t / attack);
    phase += hz * (1.25 - 0.5 * k) / soundRate;
    // La hierba cruje en dos veces.
    final crackle = s == Surface.grass ? 0.6 + 0.4 * math.cos(k * math.pi * 4) : 1.0;
    mix[i] =
        (noise.next(random.nextDouble() * 2 - 1) * rub * crackle * rise + math.sin(phase * math.pi * 2) * thud * math.exp(-t * 38) * math.min(1.0, t / 0.002)) *
        fade;
  }
  normalize(mix, 0.7);
  return encodeWav(mix);
}

/// Deja pasar lo que hay entre dos frecuencias.
class Band {
  Band(double low, double high) : _a = 1 - math.exp(-2 * math.pi * high / soundRate), _b = 1 - math.exp(-2 * math.pi * low / soundRate);
  double _a;
  final double _b;
  double _x = 0, _y = 0, _z = 0;
  set high(double hz) => _a = 1 - math.exp(-2 * math.pi * hz / soundRate);

  double next(double v) {
    _x += (v - _x) * _a;
    _y += (_x - _y) * _a;
    _z += (_y - _z) * _b;
    return _y - _z;
  }
}
