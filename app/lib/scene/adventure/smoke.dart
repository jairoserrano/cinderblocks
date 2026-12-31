import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../batch.dart';
import '../materials.dart';

/// Bocanadas que salen, se frenan, crecen y se deshacen. Un número fijo que se recicla: no reserva memoria.
class Smoke {
  Smoke(this._count, Materials materials, {this.life = 1.7, this.small = 0.5, this.grow = 2.6, double glow = 0.55}) {
    _batch = Batch('humo', IcosphereGeometry(radius: 0.5, subdivisions: 1), materials.matte(glow: glow), shadows: false);
    for (var i = 0; i < _count; i++) {
      _batch.add(0, -50, 0);
    }
    _batch.node.visible = false;
  }

  final int _count;
  final double life, small, grow;
  late final Batch _batch;
  Node get node => _batch.node;

  /// x, y, z, vx, vy, vz y vida de cada una.
  late final _puffs = List.filled(_count * 7, 0.0);
  int _next = 0;

  void puff(double x, double y, double z, double vx, double vy, double vz, Vector4 color) {
    final k = _next * 7;
    _puffs
      ..[k] = x
      ..[k + 1] = y
      ..[k + 2] = z
      ..[k + 3] = vx
      ..[k + 4] = vy
      ..[k + 5] = vz
      ..[k + 6] = life;
    _batch.tint(_next, color);
    _next = (_next + 1) % _count;
  }

  void update(double dt) {
    var alive = false;
    for (var i = 0, k = 0; i < _count; i++, k += 7) {
      if (_puffs[k + 6] <= 0) continue;
      final left = _puffs[k + 6] -= dt;
      if (left <= 0) {
        _batch.hide(i);
        continue;
      }
      alive = true;
      final drag = math.exp(-1.3 * dt);
      for (var a = 0; a < 3; a++) {
        _puffs[k + 3 + a] *= drag;
        _puffs[k + a] += _puffs[k + 3 + a] * dt;
      }
      final u = 1 - left / life;
      _batch.place(i, _puffs[k], _puffs[k + 1], _puffs[k + 2], yaw: i * 1.0, sx: (small + u * grow) * math.min(1, left * 3.7 / life));
    }
    _batch.node.visible = alive;
  }
}
