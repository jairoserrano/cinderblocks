import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../color.dart';
import '../materials.dart';
import '../world/confetti.dart';
import 'adventure_models.dart';
import 'creature_view.dart';
import 'smoke.dart';

/// Un ser con alas: cuerpo, dos alas y lo que echa por la boca o deja al volar.
class FlyerView implements CreatureView {
  FlyerView(this._flyer, this._model, this._materials, {this.size = 4.1, this.beat = 5.2, bool smokes = true})
    : _embers = _materials.matte(glow: 1, color: spell),
      _smoke = !smokes
          ? null
          : (_model.trails
                ? Smoke(60, _materials, life: 1.5, small: 0.42, grow: 0.7, glow: 0.8)
                : Smoke(60, _materials, life: 1.15, small: 0.34, grow: 2.1, glow: 0.9)) {
    node
      ..add(Node(name: 'cuerpo', mesh: _model.body.mesh))
      ..add(Node(name: 'brasas', mesh: Mesh(_model.embers, _embers))..shadowCastingMode = ShadowCastingMode.off)
      ..visible = false;
    if (_model.tail case (final part, final embers)) {
      node.add(
        _tail
          ..mesh = part.mesh
          ..add(Node(name: 'brasas', mesh: Mesh(embers, _embers))..shadowCastingMode = ShadowCastingMode.off),
      );
    }
    for (final w in _model.wings) {
      final n = Node(name: 'ala', mesh: w.mesh);
      node.add(n);
      _wings.add((n, w.at, Matrix4.identity()));
    }
  }

  final Flyer _flyer;
  final WingedModel _model;
  final Materials _materials;

  /// Ojos y grietas: verde hechizo o, ya libre, su propio color.
  final Material _embers;
  static final _calm = linear('#ff9a2e'), _dawn = linear('#ffc94a');
  final _hue = Vector4.all(1);

  /// Tamaño y aleteos (radianes por segundo).
  final double size, beat;
  final node = Node(name: 'alado');
  final Smoke? _smoke;
  @override
  List<Node> get nodes => [node, ?_smoke?.node];
  final _wings = <(Node, Vector3, Matrix4)>[];
  final _tail = Node(name: 'cola'), _tailMatrix = Matrix4.identity();
  final _m = Matrix4.identity();
  final _random = math.Random(4);
  double _wait = 0;
  int _puffs = 0;

  /// Humo negro con lenguas de fuego.
  static final _fire = [
    for (final c in const ['#ff7a1a', '#ffb52e', '#ff4a0a', '#4a3f56', '#7dff3a', '#ffd257', '#ff5a10', '#332c40']) linear(c),
  ];

  @override
  void update(double dt, double time) {
    final d = _flyer;
    node.visible = d.visible;
    if (d.visible) {
      // De posado (0) a volando (1), sin saltos. Agotado jadea; a punto de atacar abre las alas.
      final f = d.flap.clamp(0.0, 1.0), t = time * beat, gasp = d.tired * math.sin(time * 6) * 0.04;
      final bob = lerp(math.sin(time * 1.6) * 0.03 + gasp, math.sin(t + 1.2) * 0.1 * size, f);
      node.localTransform = _m
        ..setIdentity()
        ..setTranslationRaw(d.pos.x, d.pos.y + bob + (1 - f) * size * (_model.feet - d.tired * 0.12), d.pos.z)
        ..rotateY(d.yaw)
        ..rotateX(d.pitch - d.raise * 0.3 + d.tired * 0.16)
        ..rotateZ(d.tired * math.sin(time * 1.7) * 0.07)
        ..scaleByDouble(size, size, size, 1);
      for (var i = 0; i < 2; i++) {
        final (n, at, m) = _wings[i];
        final side = i == 0 ? 1.0 : -1.0;
        final angle = lerp(-0.62 + math.sin(time * 1.6) * 0.04 + d.tired * 0.3, math.sin(t) * 0.62 + 0.12, f) + d.raise * 0.35;
        n.localTransform = m
          ..setIdentity()
          ..setTranslationRaw(at.x, at.y, at.z)
          ..rotateY(side * lerp(1.2 - d.tired * 0.7, -math.cos(t) * 0.18, f))
          ..rotateZ(side * angle);
      }
      // La cola ondea en el aire y, al posarse, descansa en el suelo.
      if (_model.tail case (final part, _)) {
        final fly = f > 0.5;
        _tail.localTransform = _tailMatrix
          ..setIdentity()
          ..setTranslationRaw(part.at.x, part.at.y, part.at.z)
          ..rotateY(math.sin(time * (fly ? 1.9 : 0.7)) * (fly ? 0.12 : 0.05))
          ..rotateX(fly ? math.sin(time * 2.6 + 0.8) * 0.09 : -0.15 + math.sin(time * 0.9) * 0.012);
      }
      // Las brasas laten; furioso, más deprisa.
      final base = d.rainbow ? (_model.trails ? _dawn : _calm) : spell, pulse = 0.82 + 0.28 * math.sin(time * (d.rainbow ? 1.8 : 5.5));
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
