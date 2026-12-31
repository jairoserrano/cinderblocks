import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../avatar/avatar_view.dart';
import '../batch.dart';
import '../color.dart';
import '../materials.dart';
import 'adventure_models.dart';

/// Espada, escudo y armadura, colgadas de las articulaciones del personaje: se mueven con él sin animar nada aparte.
class GearView {
  GearView(this._hero, AdventureModels models, this._materials) {
    Node piece(String model, Material m, {bool shadows = true}) =>
        Node(name: model, mesh: Mesh(models.prop(model), m))..shadowCastingMode = shadows ? ShadowCastingMode.on : ShadowCastingMode.off;
    final solid = _materials.matte();
    _plain = _materials.matte(glow: 0.35, color: Vector4(0.80, 0.86, 1, 1));
    _plate = _materials.matte(glow: 0.12);
    _sword
      ..addAll([piece('eq_puno', solid), piece('eq_hoja', _plain)])
      ..localTransform = (Matrix4.rotationX(-0.15)..setTranslationRaw(0, -0.30, 0.02));
    _shield
      ..add(piece('eq_escudo', _materials.matte(glow: 0.15)))
      ..localTransform = (Matrix4.rotationY(math.pi / 2)..setTranslationRaw(0.095, -0.17, 0.02));
    _hero
      ..attach(Joint.foreR, _sword)
      ..attach(Joint.foreL, _shield);
    for (final (j, model) in const [
      (Joint.torso, 'eq_peto'),
      (Joint.armL, 'eq_hombro'),
      (Joint.armR, 'eq_hombro'),
      (Joint.foreL, 'eq_muneca'),
      (Joint.foreR, 'eq_muneca'),
      (Joint.shinL, 'eq_bota'),
      (Joint.shinR, 'eq_bota'),
    ]) {
      final n = piece(model, _plate)..visible = false;
      _armor.add(n);
      _hero.attach(j, n);
    }
    _curse = Batch('maldicion', models.prop('humo_paso'), _materials.matte(glow: 0.7, color: linear('#a45cff')), shadows: false);
    for (var i = 0; i < _wisps; i++) {
      _curse.add(0, -50, 0);
    }
    _hero.attach(Joint.torso, _curse.node);
  }

  final AvatarView _hero;
  final Materials _materials;
  late final Material _plain, _plate;
  final _sword = Node(name: 'espada'), _shield = Node(name: 'escudo'), _armor = <Node>[];
  late final Batch _curse;
  static const _wisps = 5;
  final _hue = Vector4.all(1);

  int _gear = -1;

  /// [gear] = lo que lleva puesto (Pose.sword…); [hands] = hay manos libres para la espada y el escudo.
  void update(double time, int gear, {required bool hands}) {
    final blessed = gear & Pose.blessed != 0;
    if (gear != _gear) {
      _gear = gear;
      // La armadura cambia de color al romperse la maldición.
      _materials.setColor(_plate, blessed ? Vector4(1.0, 0.93, 0.74, 1) : linear('#9a86dc'));
    }
    final a = _hero.animator, free = hands && a.sit < 0.3 && a.lie < 0.3 && a.swim < 0.5;
    _sword.visible = free && gear & Pose.sword != 0;
    _shield.visible = free && gear & Pose.shield != 0;
    final armor = gear & Pose.armor != 0;
    for (var i = 0; i < _armor.length; i++) {
      _armor[i].visible = armor;
    }
    final cursed = armor && !blessed;
    _curse.node.visible = cursed;
    if (cursed) {
      for (var i = 0; i < _wisps; i++) {
        final u = (time * 0.45 + i / _wisps) % 1, turn = i * 2.4 + time * 0.9;
        _curse.place(i, math.sin(turn) * 0.42, 0.05 + u * 0.85, math.cos(turn) * 0.42, yaw: turn, sx: 0.17 * math.sin(u * math.pi));
      }
    }
    if (_sword.visible && blessed) {
      // Despierta, la hoja pasa despacio por todos los colores del arcoíris.
      double wave(double at) => 0.80 + 0.42 * math.cos(time * 1.3 + at);
      _materials.setColor(_plain, _hue..setValues(wave(0), wave(2.1), wave(4.2), 1));
    }
  }
}
