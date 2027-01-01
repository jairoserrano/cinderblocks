import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../batch.dart';
import '../color.dart';
import '../materials.dart';
import '../quality.dart';
import '../world/confetti.dart';
import 'adventure_models.dart';
import 'flyer_view.dart';

/// La muralla con su cúpula de arcoíris, el refugio, las bolas de ceniza y lo que la batalla deja en la plaza.
class SiegeView {
  SiegeView(this._adventure, AdventureModels models, Materials materials, this._quality) {
    final solid = materials.matte(), bright = materials.matte(glow: 0.55);
    _bases = Batch('cimientos', models.prop('cimiento'), solid);
    _walls = Batch('muralla', models.prop('muralla'), solid);
    _colors = Batch('colores', models.prop('muralla_color'), bright, shadows: false);
    _ribs = Batch('cupula', models.prop('arco_cupula'), materials.matte(glow: 0.85), shadows: false);
    for (var i = 0; i < _siege.walls.length; i++) {
      final at = _siege.walls[i].at;
      _bases.add(at.x, at.y, at.z, yaw: at.yaw);
      _walls.add(0, -50, 0);
      _colors.add(0, -50, 0, color: Confetti.rainbow[i % 7]);
      _ribs.add(0, -50, 0, color: Confetti.rainbow[i % 7]);
    }
    final home = Node(name: 'refugio');
    Node piece(String model, Material m) => Node(name: model, mesh: Mesh(models.prop(model), m));
    home.addAll([
      piece('refugio', solid),
      piece('refugio_luz', materials.matte(glow: 0.9)),
      _door = piece('refugio_puerta', solid),
      _bell = piece('campana', bright),
    ]);
    _home = home..visible = false;
    _duck = Batch('patito', models.prop('patito'), solid);
    _feather = Batch('pluma', models.prop('pluma'), bright, shadows: false);
    _eyes = Batch('ojos', models.prop('ojos_vibora'), materials.matte(glow: 1), shadows: false);
    _gloom = Batch('sombra', models.prop('sombra'), materials.matte(glow: 0.35), shadows: false)..add(0, -50, 0);
    _duck.add(0, -50, 0);
    _feather.add(0, -50, 0);
    _eyes.add(0, -50, 0, color: linear('#86ff2e'));
    // Los pequeños no pasan de la cúpula: son decorado, así que en una tele basta con uno.
    for (var i = 0; i < (_quality.tier == QualityTier.low ? 1 : 3); i++) {
      final f = Flyer();
      _brood.add((f, FlyerView(f, models.dragon, materials, size: 1.25, beat: 9, smokes: false)));
    }
    node.addAll([
      for (final b in [_bases, _walls, _colors, _ribs, _duck, _feather, _eyes, _gloom]) b.node,
      home,
      for (final (_, v) in _brood) v.node,
    ]);
  }

  final Adventure _adventure;
  final Quality _quality;
  Siege get _siege => _adventure.siege;
  final node = Node(name: 'asedio')..visible = false;
  late final Batch _bases, _walls, _colors, _ribs, _duck, _feather, _eyes, _gloom;
  late final Node _home, _door, _bell;
  final _brood = <(Flyer, FlyerView)>[];
  // Una matriz por pieza: los nodos se quedan con la que reciben.
  final _homeAt = Matrix4.identity(), _doorAt = Matrix4.identity(), _bellAt = Matrix4.identity();
  final _seen = List.filled(7, -1.0);
  double _dome = -1;

  void update(double dt, double time) {
    final s = _siege;
    node.visible = s.step != SiegeStep.paz && _adventure.here == null || _adventure.eyes > 0;
    if (!node.visible) return;
    _build();
    _shelter(time);
    _fight(dt, time);
    _keepsakes(time);
  }

  void _build() {
    final s = _siege;
    for (var i = 0; i < s.walls.length; i++) {
      final w = s.walls[i], at = w.at, k = w.raised;
      if (_seen[i] == k) continue;
      _seen[i] = k;
      // Crece desde el suelo; el cristal y las banderas aparecen al acabar.
      final bloom = w.done ? ((k - 0.92) / 0.08).clamp(0.0, 1.0) : 0.0;
      k > 0 ? _walls.place(i, at.x, at.y, at.z, yaw: at.yaw, sy: math.max(0.02, k)) : _walls.hide(i);
      bloom > 0 ? _colors.place(i, at.x, at.y, at.z, yaw: at.yaw, sx: bloom) : _colors.hide(i);
      if (k > 0) _bases.hide(i);
      _dome = -1;
    }
    if (_dome == s.dome) return;
    _dome = s.dome;
    for (var i = 0; i < s.walls.length; i++) {
      final at = s.walls[i].at, u = ((s.dome * 1.6) - i * 0.09).clamp(0.0, 1.0), k = u * u * (3 - 2 * u);
      k > 0 ? _ribs.place(i, at.x, at.y, at.z, yaw: at.yaw, sx: k) : _ribs.hide(i);
    }
  }

  void _shelter(double time) {
    final s = _siege, at = s.shelter, k = s.sheltered;
    _home.visible = k > 0;
    if (k <= 0) return;
    // Asoma con un pequeño rebote.
    final rise = 1 - math.pow(1 - k, 3).toDouble(), swell = 1 + math.sin(k * math.pi) * 0.06;
    _home.localTransform = _homeAt
      ..setIdentity()
      ..setTranslationRaw(at.x, at.y - 4.6 * (1 - rise), at.z)
      ..rotateY(at.yaw)
      ..scaleByDouble(swell, 1, swell, 1);
    // Rueda hacia un lado, como un queso.
    final open = s.gate;
    _door.localTransform = _doorAt
      ..setIdentity()
      ..setTranslationRaw(-2.35 * open, 1.38, 2.52)
      ..rotateZ(2.35 * open / 1.34);
    _bell.localTransform = _bellAt
      ..setIdentity()
      ..setTranslationRaw(3.9, 2.56, 1.6)
      ..rotateX(math.sin(time * 8.4) * 0.75 * s.ring + math.sin(time * 1.1) * 0.03);
  }

  void _fight(double dt, double time) {
    final b = _siege.battle, on = b != null && b.round != Round.fin;
    for (var i = 0; i < _brood.length; i++) {
      final (f, v) = _brood[i];
      f.visible = on;
      if (on) _prowl(f, i, time);
      v.update(dt, time);
    }
  }

  /// Un dragoncito da vueltas por fuera, se lanza contra la cúpula y rebota.
  void _prowl(Flyer f, int i, double time) {
    final a = time * 0.42 + i * 2.1, dive = math.pow(math.max(0.0, math.sin(time * 1.1 + i * 2)), 6).toDouble(), r = 31 - dive * 5.5;
    f
      ..flap = 1
      ..pos.set(math.sin(a) * r, 11.5 + math.sin(time * 1.3 + i) * 1.6 - dive * 1.5, math.cos(a) * r)
      ..yaw = a + math.pi / 2 + dive * 1.4
      ..pitch = dive * 0.4;
  }

  void _keepsakes(double time) {
    final a = _adventure, b = _siege.battle, ward = b?.ward;
    if (ward != null && ward.mode == NpcMode.guiado) {
      // En brazos, por delante del pecho.
      final p = ward.pos, s = math.sin(ward.yaw), c = math.cos(ward.yaw);
      _duck.place(0, p.x + s * 0.42, p.y + 0.95, p.z + c * 0.42, yaw: ward.yaw, sx: 0.85);
    } else if (_siege.step == SiegeStep.batalla) {
      _duck.place(0, Siege.toy.x, _siege.groundY(Siege.toy.x, Siege.toy.z), Siege.toy.z, yaw: 0.8);
    } else {
      _duck.hide(0);
    }
    if (a.feather > 0) {
      final at = a.heroSpot(StoryScene.rapto)!, left = 1 - math.min(1, a.feather * 1.35), sway = math.sin(a.feather * 14) * left;
      _feather.place(0, at.x + 0.75 + sway * 1.3, 0.95 + left * 5, at.z + 0.55 + sway * 0.5, yaw: time * 1.4, sx: 0.8);
    } else {
      _feather.hide(0);
    }
    if (a.eyes > 0) {
      // Se abren de golpe y pestañean una vez.
      final blink = (time % 3.1) < 0.12 ? 0.1 : 1.0;
      final y = 14 + math.sin(time * 0.9) * 0.4;
      _eyes.place(0, 0, y, 24, yaw: math.pi, sx: 2.9, sy: 3.6 * math.max(0.02, a.eyes * blink));
      _gloom.place(0, 0, y, 27, yaw: math.pi, sx: 1.5 * math.min(1, a.eyes * 1.5));
    } else {
      _eyes.hide(0);
      _gloom.hide(0);
    }
  }
}
