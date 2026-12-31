import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../color.dart';
import '../materials.dart';
import '../world/confetti.dart';
import 'adventure_models.dart';
import 'smoke.dart';

/// Un ser con alas: cuerpo, dos alas y lo que echa por la boca o deja al volar.
class FlyerView {
  FlyerView(this._flyer, this._model, this._materials, {this.size = 4.1, this.beat = 5.2, bool smokes = true})
    : _embers = _materials.matte(glow: 1, color: _rage),
      _smoke = !smokes
          ? null
          : (_model.trails
                ? Smoke(60, _materials, life: 1.5, small: 0.42, grow: 0.7, glow: 0.8)
                : Smoke(60, _materials, life: 1.15, small: 0.34, grow: 2.1, glow: 0.9)) {
    node
      ..add(Node(name: 'cuerpo', mesh: _model.body.mesh))
      ..add(Node(name: 'brasas', mesh: Mesh(_model.embers, _embers))..shadowCastingMode = ShadowCastingMode.off)
      ..visible = false;
    for (final w in _model.wings) {
      final n = Node(name: 'ala', mesh: w.mesh);
      node.add(n);
      _wings.add((n, w.at, Matrix4.identity()));
    }
  }

  final Flyer _flyer;
  final WingedModel _model;
  final Materials _materials;

  /// Ojos y grietas: rojo brasa cuando ataca, sereno cuando es amigo.
  final Material _embers;
  static final _rage = linear('#ff4a0a'), _calm = linear('#2fe6a8'), _dawn = linear('#ffc94a');
  final _hue = Vector4.all(1);

  /// Tamaño y aleteos (radianes por segundo).
  final double size, beat;
  final node = Node(name: 'alado');
  final Smoke? _smoke;
  List<Node> get nodes => [node, ?_smoke?.node];
  final _wings = <(Node, Vector3, Matrix4)>[];
  final _m = Matrix4.identity();
  final _random = math.Random(4);
  double _wait = 0;
  int _puffs = 0;

  /// Humo negro con lenguas de fuego.
  static final _fire = [
    for (final c in const ['#ff7a1a', '#ffb52e', '#ff4a0a', '#4a3f56', '#ff961f', '#ffd257', '#ff5a10', '#332c40']) linear(c),
  ];

  void update(double dt, double time) {
    final d = _flyer;
    node.visible = d.visible;
    if (d.visible) {
      final t = time * beat, bob = d.flap > 0 ? math.sin(t + 1.2) * 0.1 * size * d.flap : math.sin(time * 1.6) * 0.03;
      node.localTransform = _m
        ..setIdentity()
        ..setTranslationRaw(d.pos.x, d.pos.y + bob + (d.flap > 0 ? 0 : size * _model.feet), d.pos.z)
        ..rotateY(d.yaw)
        ..rotateX(d.pitch)
        ..scaleByDouble(size, size, size, 1);
      for (var i = 0; i < 2; i++) {
        final (n, at, m) = _wings[i];
        final side = i == 0 ? 1.0 : -1.0;
        final angle = d.flap > 0 ? math.sin(t) * 0.62 * d.flap + 0.12 : -0.62 + math.sin(time * 1.6) * 0.04;
        n.localTransform = m
          ..setIdentity()
          ..setTranslationRaw(at.x, at.y, at.z)
          ..rotateY(side * (d.flap > 0 ? -math.cos(t) * 0.18 : 1.2))
          ..rotateZ(side * angle);
      }
      // Las brasas laten; furioso, más deprisa.
      final base = d.rainbow ? (_model.trails ? _dawn : _calm) : _rage, pulse = 0.82 + 0.28 * math.sin(time * (d.rainbow ? 1.8 : 5.5));
      _materials.setColor(_embers, _hue..setValues(base.x * pulse, base.y * pulse, base.z * pulse, 1));
      if (d.breathing) _breathe(dt);
    }
    _smoke?.update(dt);
  }

  void _breathe(double dt) {
    final smoke = _smoke;
    if (smoke == null || (_wait -= dt) > 0) return;
    _wait = 0.035;
    final d = _flyer, s = math.sin(d.yaw), c = math.cos(d.yaw), k = _puffs++, color = d.rainbow ? Confetti.rainbow[k % 7] : _fire[k % _fire.length];
    double jitter(double v) => (_random.nextDouble() - 0.5) * v;
    if (_model.trails) {
      // Deja la estela por la cola.
      smoke.puff(d.pos.x - s * size * 1.3 + jitter(1.4), d.pos.y + jitter(1), d.pos.z - c * size * 1.3 + jitter(1.4), jitter(2), -0.6, jitter(2), color);
      return;
    }
    // Sopla hacia abajo.
    final (up, ahead) = _model.mouth;
    smoke.puff(
      d.pos.x + s * size * ahead,
      d.pos.y + size * (up - math.sin(d.pitch) * ahead),
      d.pos.z + c * size * ahead,
      s * 9 + jitter(3),
      -4.5 + jitter(2),
      c * 9 + jitter(3),
      color,
    );
  }
}
