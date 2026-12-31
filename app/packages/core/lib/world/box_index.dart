import 'dart:math' as math;
import 'dart:typed_data';

import '../geom.dart';

/// Rejilla en planta sobre cajas fijas: encontrar las cercanas cuesta lo mismo con diez que con miles.
class BoxIndex implements Obstacle {
  BoxIndex(this.solids, {this.cell = 4}) {
    var x0 = double.infinity, z0 = double.infinity, x1 = -double.infinity, z1 = -double.infinity;
    for (final s in solids) {
      x0 = math.min(x0, s.x0);
      z0 = math.min(z0, s.z0);
      x1 = math.max(x1, s.x1);
      z1 = math.max(z1, s.z1);
    }
    _x0 = x0;
    _z0 = z0;
    _nx = ((x1 - x0) / cell).ceil() + 1;
    _nz = ((z1 - z0) / cell).ceil() + 1;
    // Dos pasadas: contar y rellenar una sola lista plana.
    _start = Int32List(_nx * _nz + 1);
    _each((c, _) => _start[c + 1]++);
    for (var i = 1; i < _start.length; i++) {
      _start[i] += _start[i - 1];
    }
    _items = Int32List(_start.last);
    final next = Int32List.fromList(_start);
    _each((c, i) => _items[next[c]++] = i);
    _seen = Int32List(solids.length);
  }

  final List<Solid> solids;
  final double cell;
  late final double _x0, _z0;
  late final int _nx, _nz;
  late final Int32List _start, _items, _seen;
  int _stamp = 0;
  final _span = Box();

  int _ix(double x) => ((x - _x0) / cell).floor().clamp(0, _nx - 1);
  int _iz(double z) => ((z - _z0) / cell).floor().clamp(0, _nz - 1);

  void _each(void Function(int cell, int solid) visit) {
    for (var i = 0; i < solids.length; i++) {
      final s = solids[i];
      for (var z = _iz(s.z0), z1 = _iz(s.z1); z <= z1; z++) {
        for (var x = _ix(s.x0), x1 = _ix(s.x1); x <= x1; x++) {
          visit(z * _nx + x, i);
        }
      }
    }
  }

  @override
  void collect(Box region, List<Solid> out) {
    _stamp++;
    for (var z = _iz(region.z0), z1 = _iz(region.z1); z <= z1; z++) {
      for (var x = _ix(region.x0), x1 = _ix(region.x1); x <= x1; x++) {
        final c = z * _nx + x;
        for (var k = _start[c]; k < _start[c + 1]; k++) {
          final i = _items[k];
          if (_seen[i] == _stamp) continue;
          _seen[i] = _stamp;
          if (solids[i].overlaps(region)) out.add(solids[i]);
        }
      }
    }
  }

  @override
  void raycast(Ray ray, RayHit hit) {
    final d = math.min(hit.distance, 80.0), ex = ray.x(d), ez = ray.z(d);
    _span.set(math.min(ray.ox, ex), 0, math.min(ray.oz, ez), math.max(ray.ox, ex), 0, math.max(ray.oz, ez));
    _stamp++;
    for (var z = _iz(_span.z0), z1 = _iz(_span.z1); z <= z1; z++) {
      for (var x = _ix(_span.x0), x1 = _ix(_span.x1); x <= x1; x++) {
        final c = z * _nx + x;
        for (var k = _start[c]; k < _start[c + 1]; k++) {
          final i = _items[k];
          if (_seen[i] == _stamp) continue;
          _seen[i] = _stamp;
          hit.box(ray, solids[i]);
        }
      }
    }
  }
}
