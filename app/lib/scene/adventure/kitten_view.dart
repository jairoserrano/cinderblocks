import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../batch.dart';
import '../discs.dart';
import '../labels.dart';
import '../materials.dart';
import '../quality.dart';
import 'adventure_models.dart';

class _Cat {
  _Cat(this.state, AdventureModels models, Label sign) : sign = sign.twin() {
    final body = models.cat(state.kitten.id), tail = models.tail(state.kitten.id);
    tailAt = tail.at;
    node
      ..add(Node(name: 'cuerpo', mesh: body.mesh))
      ..add(this.tail..mesh = tail.mesh)
      ..visible = false;
  }
  final KittenState state;
  final Label sign;
  final node = Node(name: 'gatito'), tail = Node(name: 'cola');
  late final Vector3 tailAt;
  final place = Matrix4.identity(), wag = Matrix4.identity();
  double hearts = 0;
}

/// Los gatitos: saltitos, coletazos y corazones. Solo se crean los que ya han aparecido.
class KittenView {
  KittenView(this._cats, this._models, this._materials, this._quality, bool blobs) {
    _hearts = Batch('corazones', _models.prop('corazon'), _materials.matte(glow: 0.8), shadows: false);
    for (var i = 0; i < _heartLife.length; i++) {
      _hearts.add(0, -50, 0);
    }
    node.add(_hearts.node);
    if (blobs) node.add((_shadows = BlobShadows(_materials, _cats.length)).node);
  }

  final List<KittenState> _cats;
  final AdventureModels _models;
  final Materials _materials;
  final Quality _quality;
  final node = Node(name: 'gatitos');
  late final Batch _hearts;
  BlobShadows? _shadows;
  final _views = <int, _Cat>{};
  Label? _sign;
  final _heartLife = List.filled(18, 0.0), _heartAt = [for (var i = 0; i < 18; i++) Vector3.zero()];
  int _next = 0;

  /// El aviso que flota sobre los que aún no son amigos.
  set sign(Label l) => _sign = l;

  void update(double dt, double time, Facing facing) {
    for (var i = 0; i < _cats.length; i++) {
      final c = _cats[i];
      if (c.mode == KittenMode.lejos || _sign == null) continue;
      final v = _views[i] ??= _make(c), p = c.pos, far = c.distance > _quality.viewDistance * 1.2;
      final seen = !far && facing.sees(p.x, p.y + 0.4, p.z);
      v.node.visible = seen;
      final asking = seen && c.mode == KittenMode.suelto && c.distance > 2.5 && c.distance < 34 && !c.moving;
      v.sign.node.visible = asking;
      if (asking) v.sign.place(p.x, p.y + 1.35 + math.sin(time * 3 + i) * 0.06, p.z, facing, 0.5 + math.min(1, c.distance / 40) * 0.4);
      final up = math.sin(math.pi * c.hop), lift = c.moving ? up * 0.26 : 0.0;
      far ? _shadows?.hide(i) : _shadows?.set(i, p.x, p.y + 0.03, p.z, 0.36 - lift * 0.3);
      if (!seen) continue;
      // Se encoge al caer y se estira al subir; quieto, respira. Contento, da brincos.
      final happy = c.joy > 0 ? math.sin(time * 14).abs() : 0.0;
      final tall = c.moving ? 0.92 + up * 0.16 : 1 + math.sin(time * 2.2 + i) * 0.018 + happy * 0.06, wide = 1 - (tall - 1) * 0.6;
      final cos = math.cos(c.yaw), sin = math.sin(c.yaw), lean = c.moving ? (0.5 - c.hop) * 0.35 * up : 0.0, cl = math.cos(lean), sl = math.sin(lean);
      v.node.localTransform = v.place
        ..setValues(
          cos * wide,
          0,
          -sin * wide,
          0,
          -sin * sl * tall * -1,
          cl * tall,
          -cos * sl * tall * -1,
          0,
          sin * cl * wide,
          -sl * wide,
          cos * cl * wide,
          0,
          p.x,
          p.y + lift + happy * 0.16,
          p.z,
          1,
        );
      final swing = math.sin(time * (c.moving ? 9 : 2.6) + i) * (c.moving ? 0.22 : 0.16);
      v.tail.localTransform = v.wag
        ..setRotationZ(swing)
        ..setTranslationRaw(v.tailAt.x, v.tailAt.y, v.tailAt.z);
      if (c.joy > 0 && (v.hearts -= dt) <= 0) {
        v.hearts = 0.22;
        _heartLife[_next] = 1;
        _heartAt[_next].setValues(p.x + math.sin(time * 31) * 0.4, p.y + 0.85, p.z + math.cos(time * 23) * 0.4);
        _next = (_next + 1) % _heartLife.length;
      }
    }
    for (var i = 0; i < _heartLife.length; i++) {
      if (_heartLife[i] <= 0) continue;
      final k = _heartLife[i] -= dt, at = _heartAt[i];
      k <= 0
          ? _hearts.hide(i)
          : _hearts.place(i, at.x, at.y + (1 - k) * 0.9, at.z, yaw: math.atan2(facing.eye.x - at.x, facing.eye.z - at.z), sx: math.min(1, k * 3) * 1.3);
    }
  }

  _Cat _make(KittenState c) {
    final v = _Cat(c, _models, _sign!);
    node.addAll([v.node, v.sign.node]);
    return v;
  }
}
