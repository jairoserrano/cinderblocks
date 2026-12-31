import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../color.dart';
import '../materials.dart';

/// Papelitos de colores en una sola llamada de dibujo: estrellas recogidas, banderas y fuegos artificiales.
class Confetti {
  Confetti(Materials materials, this.count)
    : _mesh = InstancedMesh(geometry: CuboidGeometry(Vector3.all(0.13)), material: materials.matte(glow: 1)),
      _state = List.filled(count * 7, 0) {
    for (var i = 0; i < count; i++) {
      _mesh.addInstance(Matrix4.zero(), color: rainbow[i % rainbow.length]);
    }
    node = Node(name: 'confeti')
      ..addComponent(InstancedMeshComponent(_mesh))
      ..shadowCastingMode = ShadowCastingMode.off
      ..visible = false;
  }

  static final rainbow = [
    for (final c in const ['#ff5a6e', '#ff9440', '#ffd23f', '#7fdc5a', '#35cfd0', '#4b8dff', '#a06bff']) linear(c),
  ];

  final int count;
  final InstancedMesh _mesh;

  /// x, y, z, vx, vy, vz, vida de cada papelito.
  final List<double> _state;
  final _m = Matrix4.zero();
  int _next = 0;
  bool _alive = false;
  late final Node node;

  /// Aro que se abre hacia arriba.
  void burst(double x, double y, double z, int n, double speed) {
    for (var i = 0; i < n; i++) {
      final a = i / n * math.pi * 2;
      _launch(x, y, z, math.cos(a) * speed, (0.4 + i % 3 * 0.5) * speed + 1.5, math.sin(a) * speed, 0.8);
    }
  }

  /// Esfera de chispas.
  void bloom(double x, double y, double z, int n, double speed) {
    for (var i = 0; i < n; i++) {
      final v = 1 - 2 * (i + 0.5) / n, r = math.sqrt(1 - v * v), a = i * 2.39996;
      _launch(x, y, z, math.cos(a) * r * speed, v * speed + 2, math.sin(a) * r * speed, 1.5);
    }
  }

  void _launch(double x, double y, double z, double vx, double vy, double vz, double life) {
    final k = _next * 7;
    _next = (_next + 1) % count;
    _state[k] = x;
    _state[k + 1] = y;
    _state[k + 2] = z;
    _state[k + 3] = vx;
    _state[k + 4] = vy;
    _state[k + 5] = vz;
    _state[k + 6] = life;
    _alive = node.visible = true;
  }

  void update(double dt) {
    if (!_alive) return;
    _alive = false;
    for (var i = 0, k = 0; i < count; i++, k += 7) {
      final life = _state[k + 6];
      if (life <= 0) continue;
      final left = _state[k + 6] = life - dt;
      _alive = true;
      _state[k + 4] -= 11 * dt;
      _state[k] += _state[k + 3] * dt;
      _state[k + 1] += _state[k + 4] * dt;
      _state[k + 2] += _state[k + 5] * dt;
      final s = left > 0 ? math.min(1.0, left * 2.5) : 0.0;
      _m
        ..setIdentity()
        ..rotateY(left * 9)
        ..rotateX(left * 7)
        ..scaleByDouble(s, s, s, 1)
        ..setTranslationRaw(_state[k], _state[k + 1], _state[k + 2]);
      _mesh.setInstanceTransform(i, _m);
    }
    if (!_alive) node.visible = false;
  }
}
