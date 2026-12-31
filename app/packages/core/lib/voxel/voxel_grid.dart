import 'dart:math' as math;
import 'dart:typed_data';

import '../catalog/blocks.dart';
import '../catalog/lot.dart';
import '../geom.dart';
import 'block_model.dart';

/// Contenido de una celda. rot gira alrededor de +Y en pasos de 90°; en las escaleras con rot 0 la parte alta está en −Z.
/// Las losas ocupan la mitad inferior.
class BlockCell {
  const BlockCell(this.id, [this.rot = 0]);
  final String id;
  final int rot;
}

/// Bloques construidos: datos por trozos de 16³, rayos y colisiones. No sabe nada de mallas ni del motor.
class VoxelGrid implements Obstacle, Water {
  static const chunkSize = 16;
  static const _nx = Grid.x1 - Grid.x0, _ny = Grid.y1 - Grid.y0, _nz = Grid.z1 - Grid.z0;
  static const chunksX = (_nx + 15) ~/ 16, chunksY = (_ny + 15) ~/ 16, chunksZ = (_nz + 15) ~/ 16;

  /// Trozos cuya malla quedó vieja (índice de trozo). La vista los consume.
  final Set<int> dirty = {};

  /// Bloques puestos de uno en uno, para que la vista los anime. La vista la vacía.
  final List<BlockPos> placed = [];

  final _chunks = List<Uint16List?>.filled(chunksX * chunksY * chunksZ, null);
  final _used = Int32List(chunksX * chunksY * chunksZ);
  final _pool = <Solid>[];
  final _box = Box();
  int _count = 0;
  int get count => _count;

  /// Esquina mínima de un trozo.
  static (int, int, int) origin(int chunk) =>
      (Grid.x0 + chunk % chunksX * 16, Grid.y0 + chunk ~/ (chunksX * chunksZ) * 16, Grid.z0 + chunk ~/ chunksX % chunksZ * 16);

  bool isEmpty(int chunk) => _used[chunk] == 0;

  /// Valor crudo de una celda ([BlockModel.value]); 0 = vacía o fuera.
  int valueAt(int x, int y, int z) {
    final gx = x - Grid.x0, gy = y - Grid.y0, gz = z - Grid.z0;
    if (gx < 0 || gy < 0 || gz < 0 || gx >= _nx || gy >= _ny || gz >= _nz) return 0;
    final c = _chunks[(gx >> 4) + ((gz >> 4) + (gy >> 4) * chunksZ) * chunksX];
    return c == null ? 0 : c[gx & 15 | (gz & 15) << 4 | (gy & 15) << 8];
  }

  static BlockCell _cell(int v) => BlockCell(blocks[(v >> 2) - 1].id, v & 3);

  BlockCell? get(int x, int y, int z) {
    final v = valueAt(x, y, z);
    return v == 0 ? null : _cell(v);
  }

  /// false si está fuera de la cuadrícula, supera el máximo o el id no existe.
  bool set(int x, int y, int z, BlockCell? cell) {
    if (cell == null) return _put(x, y, z, 0);
    final code = blockIndex(cell.id);
    if (code < 0 || !_put(x, y, z, BlockModel.value(code, cell.rot))) return false;
    if (placed.length < 8) placed.add(BlockPos(x, y, z));
    return true;
  }

  /// Lo mismo con el valor crudo de [valueAt], que es lo que viaja por la red.
  bool setValue(int x, int y, int z, int v) {
    if (v != 0 && (v < 4 || v ~/ 4 > blocks.length)) return false;
    final changed = valueAt(x, y, z) != v;
    if (!_put(x, y, z, v)) return false;
    if (changed && v != 0 && placed.length < 8) placed.add(BlockPos(x, y, z));
    return true;
  }

  bool _put(int x, int y, int z, int v) {
    if (!Grid.contains(x, y, z)) return false;
    final old = valueAt(x, y, z);
    if (old == v) return true;
    if (old == 0 && _count >= maxBlocks) return false;
    final gx = x - Grid.x0, gy = y - Grid.y0, gz = z - Grid.z0, chunk = (gx >> 4) + ((gz >> 4) + (gy >> 4) * chunksZ) * chunksX;
    (_chunks[chunk] ??= Uint16List(4096))[gx & 15 | (gz & 15) << 4 | (gy & 15) << 8] = v;
    final d = (v != 0 ? 1 : 0) - (old != 0 ? 1 : 0);
    _used[chunk] += d;
    _count += d;
    // También los vecinos: comparten caras ocultas y sombra en las esquinas.
    for (var cy = math.max(0, gy - 1 >> 4); cy <= math.min(chunksY - 1, gy + 1 >> 4); cy++) {
      for (var cz = math.max(0, gz - 1 >> 4); cz <= math.min(chunksZ - 1, gz + 1 >> 4); cz++) {
        for (var cx = math.max(0, gx - 1 >> 4); cx <= math.min(chunksX - 1, gx + 1 >> 4); cx++) {
          final i = cx + (cz + cy * chunksZ) * chunksX;
          if (_chunks[i] != null) dirty.add(i);
        }
      }
    }
    return true;
  }

  /// Copia un trozo con un borde de una celda ([BlockModel.pad] de lado), poniendo el suelo de la parcela donde toca.
  void copyPadded(int chunk, Uint16List out) {
    final data = _chunks[chunk]!;
    final (ox, oy, oz) = origin(chunk);
    for (var y = -1; y <= 16; y++) {
      final floor = oy + y == Lot.y - 1;
      for (var z = -1; z <= 16; z++) {
        final row = BlockModel.step(0, y + 1, z + 1), inside = y >= 0 && y < 16 && z >= 0 && z < 16;
        if (inside) out.setRange(row + 1, row + 17, data, z << 4 | y << 8);
        for (var x = -1; x <= 16; x += inside ? 17 : 1) {
          out[row + x + 1] = valueAt(ox + x, oy + y, oz + z);
        }
        if (!floor) continue;
        for (var x = -1; x <= 16; x++) {
          if (out[row + x + 1] == 0 && Lot.contains(ox + x, oz + z)) out[row + x + 1] = BlockModel.ground;
        }
      }
    }
  }

  void forEach(void Function(int x, int y, int z, BlockCell cell) visit) {
    for (var c = 0; c < _chunks.length; c++) {
      if (_used[c] == 0) continue;
      final data = _chunks[c]!;
      final (ox, oy, oz) = origin(c);
      for (var i = 0; i < 4096; i++) {
        if (data[i] != 0) visit(ox + (i & 15), oy + (i >> 8), oz + (i >> 4 & 15), _cell(data[i]));
      }
    }
  }

  void clear() {
    for (var c = 0; c < _chunks.length; c++) {
      if (_used[c] == 0) continue;
      _chunks[c]!.fillRange(0, 4096, 0);
      _used[c] = 0;
      dirty.add(c);
    }
    _count = 0;
    placed.clear();
  }

  /// [versión, x0, y0, z0, nx, ny, nz, …(vacías, iguales, valor)] recorriendo x, luego z, luego y; valor = código·4 + giro.
  /// La cuadrícula va incluida: si [Grid] cambia, las partidas viejas siguen cargando en su sitio.
  Object serialize() {
    final out = [1, Grid.x0, Grid.y0, Grid.z0, _nx, _ny, _nz];
    var skip = 0, run = 0, now = 0;
    if (_count > 0) {
      for (var y = Grid.y0; y < Grid.y1; y++) {
        for (var z = Grid.z0; z < Grid.z1; z++) {
          for (var x = Grid.x0; x < Grid.x1; x++) {
            final v = valueAt(x, y, z);
            if (v == now) {
              v != 0 ? run++ : skip++;
              continue;
            }
            if (now != 0) {
              out.addAll([skip, run, now - 4]);
              skip = 0;
            }
            v != 0 ? run = 1 : skip = 1;
            now = v;
          }
        }
      }
    }
    if (now != 0) out.addAll([skip, run, now - 4]);
    return out;
  }

  /// Sustituye todo. Datos ilegibles = parcela vacía; los tramos dañados se saltan.
  void load(Object? data) {
    clear();
    if (data is! List || data.length < 7 || data[0] != 1) return;
    bool ok(Object? v, int lo, int hi) => v is int && v >= lo && v <= hi;
    if (![1, 2, 3].every((i) => ok(data[i], -4096, 4096)) || ![4, 5, 6].every((i) => ok(data[i], 1, 1024))) return;
    final x0 = data[1] as int, y0 = data[2] as int, z0 = data[3] as int, nx = data[4] as int, ny = data[5] as int, nz = data[6] as int;
    final total = nx * ny * nz;
    var at = 0;
    for (var i = 7; i + 2 < data.length && at < total; i += 3) {
      // Sin longitudes fiables no se sabe dónde sigue.
      if (!ok(data[i], 0, total) || !ok(data[i + 1], 1, total)) return;
      at += data[i] as int;
      final end = math.min(total, at + (data[i + 1] as int));
      if (ok(data[i + 2], 0, blocks.length * 4 - 1)) {
        for (; at < end && _count < maxBlocks; at++) {
          _put(x0 + at % nx, y0 + at ~/ (nx * nz), z0 + at ~/ nx % nz, (data[i + 2] as int) + 4);
        }
      }
      at = end;
    }
  }

  @override
  void collect(Box region, List<Solid> out) {
    if (_count == 0) return;
    final x0 = math.max(Grid.x0, region.x0.floor()), x1 = math.min(Grid.x1 - 1, region.x1.floor());
    final y0 = math.max(Grid.y0, region.y0.floor()), y1 = math.min(Grid.y1 - 1, region.y1.floor());
    final z0 = math.max(Grid.z0, region.z0.floor()), z1 = math.min(Grid.z1 - 1, region.z1.floor());
    var used = 0;
    for (var y = y0; y <= y1; y++) {
      for (var z = z0; z <= z1; z++) {
        for (var x = x0; x <= x1; x++) {
          final v = valueAt(x, y, z);
          if (v == 0) continue;
          final model = BlockModel.all[v]!, boxes = model.boxes;
          if (model.def.liquid) continue;
          for (var i = 0; i < boxes.length; i++) {
            final b = boxes[i];
            if (used == _pool.length) _pool.add(Solid());
            final s = _pool[used]..set(x + b.x0, y + b.y0, z + b.z0, x + b.x1, y + b.y1, z + b.z1);
            if (!s.overlaps(region)) continue;
            used++;
            out.add(s);
          }
        }
      }
    }
  }

  bool _wet(int x, int y, int z) {
    final v = valueAt(x, y, z);
    return v != 0 && BlockModel.all[v]!.def.liquid;
  }

  @override
  double surfaceAt(double x, double y, double z) {
    final cx = x.floor(), cz = z.floor();
    var cy = y.floor();
    if (_count == 0 || !_wet(cx, cy, cz)) return double.nan;
    while (_wet(cx, cy + 1, cz)) {
      cy++;
    }
    return cy + 1.0;
  }

  /// Deja en [RayHit.target] el [BlockPos] tocado.
  @override
  void raycast(Ray ray, RayHit hit) {
    if (_count == 0) return;
    // Tramo del rayo dentro de la cuadrícula.
    var t = 0.0, end = hit.distance;
    for (var a = 0; a < 3; a++) {
      final o = _axis(a, ray.ox, ray.oy, ray.oz), d = _axis(a, ray.dx, ray.dy, ray.dz);
      final lo = _axis(a, Grid.x0, Grid.y0, Grid.z0).toDouble(), hi = _axis(a, Grid.x1, Grid.y1, Grid.z1).toDouble();
      if (d.abs() < 1e-12) {
        if (o < lo || o >= hi) return;
        continue;
      }
      final p = (lo - o) / d, q = (hi - o) / d;
      t = math.max(t, math.min(p, q));
      end = math.min(end, math.max(p, q));
    }
    if (!(t <= end)) return;
    var x = ray.x(t).floor().clamp(Grid.x0, Grid.x1 - 1), y = ray.y(t).floor().clamp(Grid.y0, Grid.y1 - 1), z = ray.z(t).floor().clamp(Grid.z0, Grid.z1 - 1);
    final sx = ray.dx > 0 ? 1 : -1, sy = ray.dy > 0 ? 1 : -1, sz = ray.dz > 0 ? 1 : -1;
    final ix = ray.dx.abs() < 1e-12 ? double.infinity : 1 / ray.dx.abs(), iy = ray.dy.abs() < 1e-12 ? double.infinity : 1 / ray.dy.abs();
    final iz = ray.dz.abs() < 1e-12 ? double.infinity : 1 / ray.dz.abs();
    var tx = _first(x, sx, ray.ox, ix), ty = _first(y, sy, ray.oy, iy), tz = _first(z, sz, ray.oz, iz);
    while (t <= end) {
      final v = valueAt(x, y, z);
      if (v != 0 && (hit.liquids || !BlockModel.all[v]!.def.liquid)) {
        final boxes = BlockModel.all[v]!.boxes;
        var touched = false;
        for (var i = 0; i < boxes.length; i++) {
          final b = boxes[i];
          _box.set(x + b.x0, y + b.y0, z + b.z0, x + b.x1, y + b.y1, z + b.z1);
          touched = hit.box(ray, _box) || touched;
        }
        if (touched) {
          hit.target = BlockPos(x, y, z);
          return;
        }
      }
      if (tx < ty && tx < tz) {
        t = tx;
        x += sx;
        tx += ix;
        if (x < Grid.x0 || x >= Grid.x1) return;
      } else if (ty < tz) {
        t = ty;
        y += sy;
        ty += iy;
        if (y < Grid.y0 || y >= Grid.y1) return;
      } else {
        t = tz;
        z += sz;
        tz += iz;
        if (z < Grid.z0 || z >= Grid.z1) return;
      }
    }
  }

  static T _axis<T>(int a, T x, T y, T z) => a == 0
      ? x
      : a == 1
      ? y
      : z;

  /// Distancia hasta salir de la primera celda por este eje.
  static double _first(int cell, int step, double origin, double inverse) =>
      inverse == double.infinity ? inverse : (step > 0 ? cell + 1 - origin : origin - cell) * inverse;
}
