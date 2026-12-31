import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import '../batch.dart';
import '../color.dart';
import '../discs.dart';
import '../materials.dart';
import '../quality.dart';
import '../world/confetti.dart';
import 'smoke.dart';

/// Las bolas de una batalla, con su estela y la mancha que dice por dónde vienen. Los colores los pone el contrincante.
class BattleView {
  BattleView(this._adventure, Materials materials, Quality quality)
    : _trail = Smoke(quality.tier == QualityTier.low ? 24 : 48, materials, life: 0.55, small: 0.75, grow: -0.5, glow: 0.9) {
    _embers = Batch('brasas', IcosphereGeometry(radius: 0.5, subdivisions: 2), materials.matte(glow: 1), shadows: false);
    _marks = Discs(materials, _balls, opacity: 0.75);
    for (var i = 0; i < _balls; i++) {
      _embers.add(0, -50, 0);
      _marks.hide(i);
    }
    node.addAll([_embers.node, _marks.node, _trail.node]);
  }

  static const _balls = 5;
  final Adventure _adventure;
  final node = Node(name: 'batalla');
  late final Batch _embers;
  late final Discs _marks;
  final Smoke _trail;
  double _wait = 0;
  int _sparks = 0;
  Battle? _seen;

  /// Bola, bola a tiro y las dos de la estela.
  static final _ash = (linear('#ff9a3d'), linear('#ffd27a'), linear('#7a6f9c'), linear('#ff9a3d')),
      _spell = (linear('#b86bff'), linear('#f0d0ff'), linear('#5a3a9c'), linear('#d79aff')),
      _gaze = (linear('#d65cff'), linear('#fff0a0'), linear('#7a35c8'), linear('#8dffd0'));

  void update(double dt, double time) {
    final b = _adventure.battle, on = b != null && b.round != Round.fin;
    _embers.node.visible = _marks.node.visible = on;
    _trail.update(dt);
    if (!on) return;
    final play = b.foe == Foe.juego, look = b.foe == Foe.alba ? _spell : (b.foe == Foe.vibora ? _gaze : _ash);
    if (!identical(b, _seen)) {
      _seen = b;
      for (var i = 0; i < _balls; i++) {
        _marks.tint(i, play ? Confetti.rainbow[i] : look.$1);
      }
    }
    final emit = (_wait -= dt) <= 0;
    if (emit) _wait = 0.03;
    for (var i = 0; i < _balls; i++) {
      final e = b.embers[i];
      if (!e.live) {
        _embers.hide(i);
        _marks.hide(i);
        continue;
      }
      final p = e.pos, near = identical(e, b.near), size = (e.back ? 0.95 : 1.15) * (1 + math.sin(time * 18 + i) * 0.06) * (near ? 1.25 : 1);
      _embers
        ..tint(i, e.back || play && !near ? Confetti.rainbow[(time * (e.back ? 14 : 5) + i * 2).floor() % 7] : (near ? look.$2 : look.$1))
        ..place(i, p.x, p.y, p.z, yaw: time * 6, sx: size);
      final ground = b.groundY(p.x, p.z);
      e.back || ground < -20 ? _marks.hide(i) : _marks.set(i, p.x, ground + 0.05, p.z, math.max(0.35, 1.5 - (p.y - ground) * 0.12));
      if (!emit) continue;
      final k = _sparks++;
      _trail.puff(p.x, p.y, p.z, 0, 0.4, 0, e.back || play ? Confetti.rainbow[k % 7] : (k.isEven ? look.$3 : look.$4));
    }
  }
}
