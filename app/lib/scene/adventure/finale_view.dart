import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import '../batch.dart';
import '../color.dart';
import '../discs.dart';
import '../materials.dart';
import '../world/confetti.dart';
import 'adventure_models.dart';

/// Lo del final y lo de después: los aros que atrapan, el vuelo con Tizón, la lluvia de estrellas y el hielo de Copo.
class FinaleView {
  FinaleView(this._adventure, this._models, this._materials) {
    _cage = Batch('aros', _models.prop('aros'), _materials.matte(glow: 1), shadows: false)
      ..add(0, -50, 0)
      ..add(0, -50, 0);
    _ice = Batch('hielo', _models.prop('placa'), _materials.matte(glow: 0.25), shadows: false);
    for (final _ in _adventure.floes) {
      _ice.add(0, -50, 0);
    }
    node.addAll([_cage.node, _ice.node]);
  }

  final Adventure _adventure;
  final AdventureModels _models;
  final Materials _materials;
  final node = Node(name: 'final');
  late final Batch _cage, _ice;

  /// Se crean la primera vez que se juega.
  Batch? _hoops, _stars;
  Discs? _spots;
  final _pop = List.filled(12, 0.0);
  Hoop? _next;
  static final _gold = linear('#ffe27a'), _white = linear('#fff6d0'), _shade = linear('#6a4fd0');

  void update(double dt, double time) {
    final a = _adventure;
    final who = _held();
    if (who == null) {
      _cage
        ..hide(0)
        ..hide(1);
    } else {
      final p = who.pos, breath = 1 + math.sin(time * 2.2) * 0.04;
      _cage
        ..place(0, p.x, p.y, p.z, yaw: time * 1.1, sx: breath)
        ..place(1, p.x, p.y + 0.02, p.z, yaw: -time * 0.8 + 1, sx: breath * 0.93);
    }
    final floes = a.floes;
    for (var i = 0; i < floes.length; i++) {
      final f = floes[i], u = f.life / Floe.seconds;
      if (f.life <= 0) {
        _ice.hide(i);
        continue;
      }
      final k = Floe.half * 1.12 * math.min(1, math.min(u * 3.2, (1 - u) * 26 + 0.4));
      _ice.place(i, f.x, a.water + 0.09, f.z, yaw: i * 0.9, sx: k, sy: 1);
    }
    _ride(dt, time, a.game);
    _rain(time, a.game);
    _things(time);
  }

  /// Quién va dentro de los aros. Al salir de su sitio se rompen, salvo cuando la bruja se los lleva.
  Person? _held() {
    final a = _adventure;
    if (a.acting == StoryScene.rapto) return a.actingShot == 2 ? a.stella : null;
    if (a.acting == StoryScene.cambio) return a.actingShot > 0 ? a.twin : null;
    if (a.caged case (final who, final at) when who.visible && (who.pos.y - at.y).abs() < 1 && at.flatDistance(who.pos.x, who.pos.z) < 1) return who;
    return null;
  }

  /// Lo que las escenas nombran y se tiene que ver: las notas de la nana, los juguetes de la bruja y el Espejo de Hielo.
  void _things(double time) {
    final a = _adventure, s = a.acting, n = a.cave;
    final sing = s == StoryScene.nana, h = sing ? a.heroSpot(StoryScene.nana)! : n;
    for (var i = 0; i < 3; i++) {
      final u = (time * 0.28 + i / 3) % 1, turn = i * 2.1 + time * 0.9;
      _thing(
        _notes[i],
        sing,
        h.x + math.sin(turn) * 1.3,
        h.y + 1.2 + u * 2.6,
        h.z + math.cos(turn) * 1.3,
        yaw: math.sin(time + i) * 0.5 + h.yaw,
        size: 0.9 * math.sin(u * math.pi),
      );
    }
    // Hasta que se le devuelven, van en la mochila; luego, junto al caldero.
    final given = a.beast(BossId.malva).friend,
        home = a.here?.def.id == WorldId.gruta && (given || a.duel != null || s == StoryScene.bruja && a.actingShot > 0);
    final far = given ? 6.4 : 1.4, side = given ? 3.4 : 0.0;
    _thing('osito', home, n.x + side - 1.1, n.y + 0.1, n.z + far, yaw: math.pi + 0.4);
    _thing('mantita', home, n.x + side, n.y + 0.08, n.z + far + 0.3, yaw: math.pi + 0.2, size: 1.2);
    _thing('cascabel', home, n.x + side + 1.1, n.y + 0.1, n.z + far, yaw: math.pi - 0.3);
    // Delante de quien juega, plantándole cara a la bruja.
    final mirror = s == StoryScene.espejo && a.actingShot < 2, y = n.y + 0.25 + math.sin(time * 2) * 0.03;
    _thing('espejo_mango', mirror, n.x, y, n.z - 2.3, size: 1.25);
    _thing('espejo_marco', mirror, n.x, y + 0.86, n.z - 2.3, size: 1.25);
    _thing('espejo_cristal', mirror, n.x, y + 0.86, n.z - 2.3, size: 1.25);
  }

  static const _notes = ['nota_a', 'nota_b', 'nota_c'];
  final _stuff = <String, Batch>{};
  void _thing(String name, bool on, double x, double y, double z, {double yaw = 0, double size = 1}) {
    var b = _stuff[name];
    if (b == null) {
      if (!on) return;
      b = _stuff[name] = Batch(name, _models.prop(name), _materials.matte(glow: name.startsWith('nota') || name == 'espejo_cristal' ? 0.8 : 0.2))
        ..add(0, -50, 0);
      node.add(b.node);
    }
    on ? b.place(0, x, y, z, yaw: yaw, sx: size) : b.hide(0);
  }

  void _ride(double dt, double time, Minigame? g) {
    if (g is! Ride) {
      _hoops?.node.visible = false;
      return;
    }
    final hoops = g.hoops;
    var view = _hoops;
    if (view == null) {
      view = _hoops = Batch('vuelo', _models.prop('aro_vuelo'), _materials.matte(glow: 1), shadows: false);
      for (final _ in hoops) {
        view.add(0, -50, 0);
      }
      node.add(view.node);
    }
    if (!view.node.visible || g.score == 0 && g.seconds > 79.5) {
      view.node.visible = true;
      _pop.fillRange(0, 12, 0);
      for (var i = 0; i < hoops.length; i++) {
        view.tint(i, Confetti.rainbow[i % 7]);
      }
    }
    final next = g.next;
    if (!identical(next, _next)) {
      for (var i = 0; i < hoops.length; i++) {
        if (identical(hoops[i], _next)) view.tint(i, Confetti.rainbow[i % 7]);
        if (identical(hoops[i], next)) view.tint(i, _white);
      }
      _next = next;
    }
    for (var i = 0; i < hoops.length; i++) {
      final h = hoops[i];
      if (h.taken) _pop[i] = math.min(1, _pop[i] + dt * 2.4);
      final u = _pop[i], size = identical(h, next) ? 1.06 + math.sin(time * 5) * 0.05 : 1.0;
      u >= 1 ? view.hide(i) : view.place(i, h.at.x, h.at.y, h.at.z, yaw: h.at.yaw, sx: (size + u * 0.8) * (1 - u * u));
    }
  }

  void _rain(double time, Minigame? g) {
    final on = g is StarRain;
    _stars?.node.visible = on;
    _spots?.node.visible = on;
    if (!on) return;
    var view = _stars, spots = _spots;
    if (view == null || spots == null) {
      view = _stars = Batch('lluvia', _models.prop('star'), _materials.matte(glow: 0.8), shadows: false);
      spots = _spots = Discs(_materials, g.stars.length, opacity: 0.85);
      for (var i = 0; i < g.stars.length; i++) {
        view.add(0, -50, 0);
        spots.tint(i, _shade);
      }
      node.addAll([view.node, spots.node]);
    }
    for (var i = 0; i < g.stars.length; i++) {
      final s = g.stars[i];
      if (!s.live) {
        view.hide(i);
        spots.hide(i);
        continue;
      }
      view
        ..tint(i, s.gold ? _gold : Confetti.rainbow[(i * 3) % 7])
        ..place(i, s.x, s.y - 0.4, s.z, yaw: time * 3 + i, sx: s.gold ? 2.1 : 1.4);
      // La mancha crece según se acerca.
      spots.set(i, s.x, 0.07, s.z, (s.gold ? 1.7 : 1.25) * (1.15 - s.y / StarRain.top * 0.75));
    }
  }
}
