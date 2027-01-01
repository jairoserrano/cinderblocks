import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../batch.dart';
import '../color.dart';
import '../materials.dart';
import '../quality.dart';
import 'adventure_models.dart';
import 'creature_view.dart';

/// Sisi: una cabeza y un collar de cuentas que la sigue. Enorme, el cuerpo se hunde en la luna; de paseo, ondea detrás como una
/// cometa; quieta, se enrosca en el suelo.
class ViperView implements CreatureView {
  ViperView(this._flyer, this._sizeOf, AdventureModels models, Materials materials, Quality quality) : _count = quality.tier == QualityTier.low ? 40 : 64 {
    _eyes = materials.matte(glow: 1, color: spell);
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

  final Flyer _flyer;
  final double Function() _sizeOf;
  final int _count;
  final node = Node(name: 'vibora');
  @override
  List<Node> get nodes => [node];
  final _head = Node(name: 'frente');
  late final Batch _body;
  late final Material _eyes;
  late final Materials _materials;
  final _m = Matrix4.identity();
  bool _kind = false;
  static final _honey = linear('#ffc94a');

  /// Separación entre cuentas y altura del cuello sobre el cuerpo, a tamaño 1.
  static const _gap = 1.02, _scale = 1.65;

  @override
  void update(double dt, double time) {
    final v = _flyer;
    node.visible = v.visible;
    if (!v.visible) {
      _marks = 0;
      return;
    }
    if (v.rainbow != _kind) _materials.setColor(_eyes, (_kind = v.rainbow) ? _honey : spell);
    final k = _sizeOf() * _scale, s = math.sin(v.yaw), c = math.cos(v.yaw), sway = math.sin(time * 1.3) * 0.16 * k;
    final x = v.pos.x + c * sway, y = v.pos.y + math.sin(time * 1.7) * 0.06 * k, z = v.pos.z - s * sway;
    _head.localTransform = _m
      ..setIdentity()
      ..setTranslationRaw(x, y, z)
      ..rotateY(v.yaw)
      ..rotateX(v.pitch)
      ..rotateZ(math.sin(time * 1.1) * 0.05)
      ..scaleByDouble(k, k, k, 1);
    if (v.stride > 0 && v.rainbow) return _stream(x, y - 0.25 * k, z, s, c, k, time);
    _marks = 0;
    _coil(x - s * 0.5 * k, y - 0.9 * k, z - c * 0.5 * k, s, c, k, time);
  }

  /// Por dónde ha pasado la cabeza, cada [_every] metros.
  static const _every = 0.5;
  late final _path = List.filled((_count + 4) * 3 * 3, 0.0);
  int _marks = 0, _last = 0;

  void _mark(double x, double y, double z) {
    _last = (_last + 1) % (_path.length ~/ 3);
    _path
      ..[_last * 3] = x
      ..[_last * 3 + 1] = y
      ..[_last * 3 + 2] = z;
    _marks++;
  }

  /// Volando, cada cuenta pasa por donde pasó la cabeza.
  void _stream(double x, double y, double z, double s, double c, double k, double time) {
    final room = _path.length ~/ 3;
    if (_marks == 0) {
      for (var i = room; i > 0; i--) {
        _mark(x - s * i * _every, y - 0.02 * i, z - c * i * _every);
      }
    }
    while (true) {
      final lx = _path[_last * 3], ly = _path[_last * 3 + 1], lz = _path[_last * 3 + 2];
      final d = math.sqrt((x - lx) * (x - lx) + (y - ly) * (y - ly) + (z - lz) * (z - lz));
      // Un salto grande es un viaje: se empieza de nuevo.
      if (d > 14) _marks = 0;
      if (d < _every || d > 14) break;
      final u = _every / d;
      _mark(lerp(lx, x, u), lerp(ly, y, u), lerp(lz, z, u));
    }
    var px = x, pz = z;
    for (var i = 0; i < _count; i++) {
      final d = (0.45 + i * _gap) * k / _every,
          n = math.min(room - 2, d.floor()),
          u = d - d.floor(),
          a = (_last - n) % room * 3,
          b = (_last - n - 1) % room * 3;
      final tail = i / (_count - 1), sway = math.sin(time * 3 - i * 0.45) * 0.3 * k * math.min(1, i / 8);
      final qx = lerp(_path[a], _path[b], u), qy = lerp(_path[a + 1], _path[b + 1], u), qz = lerp(_path[a + 2], _path[b + 2], u);
      final yaw = i == 0 ? math.atan2(s, c) : math.atan2(px - qx, pz - qz);
      _body.place(i, qx + math.cos(yaw) * sway, qy + math.sin(time * 2.2 - i * 0.3) * 0.12 * k, qz - math.sin(yaw) * sway, yaw: yaw, sx: _fat(i, tail) * k);
      px = qx;
      pz = qz;
    }
  }

  static double _fat(int i, double tail) => (0.80 + 0.42 * math.sin(math.min(1.0, i / 12) * math.pi / 2)) * (1 - math.pow(tail, 3) * 0.82);

  /// Del cuello al suelo en una curva, y luego en espiral alrededor de su centro.
  void _coil(double x, double y, double z, double s, double c, double k, double time) {
    final double cx, cz, radius, floor;
    if (_sizeOf() > 0.9) {
      // Sin suelo debajo: el cuerpo baja y se pierde.
      (cx, cz, radius, floor) = (x - s * 6, z - c * 6, 6, y - 70);
    } else {
      (cx, cz, radius, floor) = (x - s * 1.7 * k, z - c * 1.7 * k, 1.9 * k, y - 1.35 * k);
    }
    final start = math.atan2(x - cx, z - cz), neck = math.max(1.2 * k, y - floor), ringX = cx + math.sin(start) * radius, ringZ = cz + math.cos(start) * radius;
    for (var i = 0; i < _count; i++) {
      final d = i * _gap * k, tail = i / (_count - 1), fat = _fat(i, tail) * k;
      double px, py, pz, yaw;
      if (d < neck) {
        final u = d / neck, w = u * u * (3 - 2 * u), out = math.sin(u * math.pi) * 1.1 * k;
        px = lerp(x, ringX, w) - s * out + c * math.sin(time * 1.3 - i * 0.35) * 0.12 * k;
        py = y - d;
        pz = lerp(z, ringZ, w) - c * out - s * math.sin(time * 1.3 - i * 0.35) * 0.12 * k;
        yaw = math.atan2(s, c);
      } else {
        final far = d - neck, r = radius * (1 - 0.55 * tail), angle = start + far / math.max(r, 0.01);
        px = cx + math.sin(angle) * r;
        pz = cz + math.cos(angle) * r;
        py = floor + far * 0.012 + math.sin(time * 1.6 - i * 0.4) * 0.05 * k;
        yaw = angle + math.pi / 2;
      }
      _body.place(i, px, py, pz, yaw: yaw, sx: fat);
    }
  }
}
