import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../batch.dart';
import '../color.dart';
import '../materials.dart';
import '../quality.dart';
import 'adventure_models.dart';

/// Sisi: una cabeza y un collar de cuentas que la sigue. Enorme, el cuerpo rodea la montaña; pequeña, se enrosca en el suelo.
class ViperView {
  ViperView(this._adventure, AdventureModels models, Materials materials, Quality quality) : _count = quality.tier == QualityTier.low ? 40 : 64 {
    _eyes = materials.matte(glow: 1, color: _spell);
    _head.addAll([
      Node(name: 'cabeza', mesh: models.viper.mesh),
      Node(name: 'brasas', mesh: Mesh(models.prop('vibora_brasas'), _eyes))..shadowCastingMode = ShadowCastingMode.off,
    ]);
    _body = Batch('cuerpo', models.prop('vibora_anillo'), materials.matte(glow: 0.1));
    for (var i = 0; i < _count; i++) {
      _body.add(0, -50, 0);
    }
    _materials = materials;
    node
      ..addAll([_head, _body.node])
      ..visible = false;
  }

  final Adventure _adventure;
  final int _count;
  final node = Node(name: 'vibora');
  final _head = Node(name: 'frente');
  late final Batch _body;
  late final Material _eyes;
  late final Materials _materials;
  final _m = Matrix4.identity();
  bool _kind = false;
  static final _spell = linear('#c24dff'), _honey = linear('#ffc94a');

  /// Separación entre cuentas y altura del cuello sobre el cuerpo, a tamaño 1.
  static const _gap = 1.02, _scale = 1.65;

  void update(double time) {
    final a = _adventure, v = a.viper;
    node.visible = v.visible;
    if (!v.visible) return;
    final kind = a.free && a.duel == null;
    if (kind != _kind) _materials.setColor(_eyes, (_kind = kind) ? _honey : _spell);
    final k = a.viperSize * _scale, s = math.sin(v.yaw), c = math.cos(v.yaw), sway = math.sin(time * 1.3) * 0.16 * k;
    final x = v.pos.x + c * sway, y = v.pos.y + math.sin(time * 1.7) * 0.06 * k, z = v.pos.z - s * sway;
    _head.localTransform = _m
      ..setIdentity()
      ..setTranslationRaw(x, y, z)
      ..rotateY(v.yaw)
      ..rotateX(v.pitch)
      ..rotateZ(math.sin(time * 1.1) * 0.05)
      ..scaleByDouble(k, k, k, 1);
    _coil(x - s * 0.5 * k, y - 0.9 * k, z - c * 0.5 * k, s, c, k, time);
  }

  /// Del cuello al suelo en una curva, y luego en espiral alrededor de su centro.
  void _coil(double x, double y, double z, double s, double c, double k, double time) {
    final a = _adventure, big = a.viperSize > 0.9, around = big && a.here?.def.id == WorldId.nido;
    final double cx, cz, radius, floor;
    if (around) {
      (cx, cz, radius, floor) = (a.nest.x, a.nest.z, 14.8, a.nest.y - 4.4);
    } else if (big) {
      // Sin suelo debajo: el cuerpo baja y se pierde.
      (cx, cz, radius, floor) = (x - s * 6, z - c * 6, 6, y - 70);
    } else {
      (cx, cz, radius, floor) = (x - s * 1.7 * k, z - c * 1.7 * k, 1.9 * k, y - 1.35 * k);
    }
    final start = math.atan2(x - cx, z - cz), neck = math.max(1.2 * k, y - floor), ringX = cx + math.sin(start) * radius, ringZ = cz + math.cos(start) * radius;
    for (var i = 0; i < _count; i++) {
      final d = i * _gap * k, tail = i / (_count - 1), fat = (0.80 + 0.42 * math.sin(math.min(1.0, i / 12) * math.pi / 2)) * (1 - math.pow(tail, 3) * 0.82) * k;
      double px, py, pz, yaw;
      if (d < neck) {
        final u = d / neck, w = u * u * (3 - 2 * u), out = math.sin(u * math.pi) * 1.1 * k;
        px = lerp(x, ringX, w) - s * out + c * math.sin(time * 1.3 - i * 0.35) * 0.12 * k;
        py = y - d;
        pz = lerp(z, ringZ, w) - c * out - s * math.sin(time * 1.3 - i * 0.35) * 0.12 * k;
        yaw = math.atan2(s, c);
      } else {
        final far = d - neck, r = around ? radius + math.sin(far * 0.32) * 0.7 : radius * (1 - 0.55 * tail), angle = start + far / math.max(r, 0.01);
        px = cx + math.sin(angle) * r;
        pz = cz + math.cos(angle) * r;
        py = floor - far * (around ? 0.05 : -0.012) + math.sin(time * 1.6 - i * 0.4) * 0.05 * k;
        if (around) py = math.max(py, (a.here!.ground.heightAt(px, pz) ?? -9) + 0.35 * k);
        yaw = angle + math.pi / 2;
      }
      _body.place(i, px, py, pz, yaw: yaw, sx: fat);
    }
  }
}
