import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../batch.dart';
import '../color.dart';
import '../discs.dart';
import '../materials.dart';
import '../quality.dart';
import '../world/confetti.dart';
import 'smoke.dart';

/// Los colores de un jefe: bola, bola a tiro, las dos de la estela, la onda y lo que cae del cielo ([tall] = alargado).
typedef _Look = ({Vector4 ball, Vector4 near, Vector4 dark, Vector4 light, Vector4 wave, Vector4 drop, double tall});

/// Lo que vuela, rueda y cae en una batalla, con las manchas rojas que avisan de dónde no hay que estar.
class BattleView {
  BattleView(this._adventure, this._materials, Quality quality)
    : _trail = Smoke(quality.tier == QualityTier.low ? 30 : 60, _materials, life: 0.55, small: 0.75, grow: -0.5, glow: 0.9) {
    _embers = Batch('brasas', IcosphereGeometry(radius: 0.5, subdivisions: 2), _materials.matte(glow: 1), shadows: false);
    _rings = Batch('ondas', _wave(), _materials.matte(glow: 0.9), shadows: false);
    _marks = Discs(_materials, _balls + _drops + _steps, opacity: 0.8);
    for (var i = 0; i < _balls + _drops; i++) {
      _embers.add(0, -50, 0);
    }
    for (var i = 0; i < _shocks; i++) {
      _rings.add(0, -50, 0);
    }
    for (var i = _balls; i < _marks.count; i++) {
      _marks.tint(i, _danger);
    }
    node.addAll([_embers.node, _rings.node, _marks.node, _trail.node]);
  }

  static const _balls = 6, _drops = 7, _shocks = 3, _steps = 9;
  final Adventure _adventure;
  final Materials _materials;
  final node = Node(name: 'batalla');
  late final Batch _embers, _rings;
  late final Discs _marks;
  final Smoke _trail;
  double _wait = 0;
  int _sparks = 0;
  Battle? _seen;
  static final _danger = linear('#ff2a3c');

  static _Look _paint(String ball, String near, String dark, String light, String drop, [double tall = 1]) =>
      (ball: linear(ball), near: linear(near), dark: linear(dark), light: linear(light), wave: linear(light), drop: linear(drop), tall: tall);

  /// En el orden de [BossId].
  static final _looks = [
    _paint('#ff7a2e', '#ffd27a', '#7a6f9c', '#ff9a3d', '#ff5a1a'),
    _paint('#2fd8c8', '#d8fff4', '#1f6f9c', '#8dfff0', '#2fd8c8'),
    _paint('#ffb52e', '#fff0b0', '#d8402a', '#ffd257', '#ff8a1a', 1.5),
    _paint('#b8602a', '#ffc27a', '#5a3a24', '#ffb000', '#6e4426'),
    _paint('#7dff3a', '#f4ffc0', '#3a7a2e', '#c8ff8d', '#7dff3a'),
    _paint('#7fd4ff', '#ffffff', '#4a7fd0', '#d8f6ff', '#a8e8ff', 2.4),
    _paint('#9b4dff', '#e8c8ff', '#2e6f2a', '#8dff3a', '#6dff2e'),
  ];

  /// Una ola redonda de radio 1: por dentro y por fuera baja al suelo.
  static MeshGeometry _wave() {
    const sides = 48, rows = 3, radii = [0.9, 1.0, 1.05], tall = [0.02, 0.42, 0.02];
    final pos = Float32List(sides * rows * 3), nor = Float32List(sides * rows * 3), col = Float32List(sides * rows * 4)..fillRange(0, sides * rows * 4, 1);
    final ix = <int>[];
    for (var i = 0; i < sides; i++) {
      final a = i / sides * tau, s = math.sin(a), c = math.cos(a);
      for (var r = 0; r < rows; r++) {
        final v = i * rows + r;
        pos
          ..[v * 3] = s * radii[r]
          ..[v * 3 + 1] = tall[r]
          ..[v * 3 + 2] = c * radii[r];
        nor[v * 3 + 1] = 1;
        if (r == rows - 1) continue;
        final w = (i + 1) % sides * rows + r;
        ix.addAll([v, v + 1, w, w, v + 1, w + 1, v, w, v + 1, w, w + 1, v + 1]);
      }
    }
    return MeshGeometry.fromArrays(positions: pos, normals: nor, colors: col, indices: ix);
  }

  void update(double dt, double time) {
    final b = _adventure.battle, on = b != null && b.round != Round.fin;
    _embers.node.visible = _marks.node.visible = _rings.node.visible = on;
    _trail.update(dt);
    if (!on) return;
    final look = _looks[b.foe.id.index], play = b.replay;
    if (!identical(b, _seen)) {
      _seen = b;
      for (var i = 0; i < _balls; i++) {
        _marks.tint(i, play ? Confetti.rainbow[i % 7] : look.ball);
      }
      for (var i = 0; i < _drops; i++) {
        _embers.tint(_balls + i, look.drop);
      }
      for (var i = 0; i < _shocks; i++) {
        _rings.tint(i, look.wave);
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
        ..tint(i, e.back || play && !near ? Confetti.rainbow[(time * (e.back ? 14 : 5) + i * 2).floor() % 7] : (near ? look.near : look.ball))
        ..place(i, p.x, p.y, p.z, yaw: time * 6, sx: size);
      final ground = b.groundY(p.x, p.z);
      e.back || ground < -20 ? _marks.hide(i) : _marks.set(i, p.x, ground + 0.05, p.z, math.max(0.35, 1.5 - (p.y - ground) * 0.12));
      if (!emit) continue;
      final k = _sparks++;
      _trail.puff(p.x, p.y, p.z, 0, 0.4, 0, e.back || play ? Confetti.rainbow[k % 7] : (k.isEven ? look.dark : look.light));
    }
    _falls(b, look, time);
    for (var i = 0; i < _shocks; i++) {
      final s = b.shocks[i];
      // Al llegar al borde se deshace.
      s.live ? _rings.place(i, s.x, s.y + 0.03, s.z, sx: s.r, sy: 1.25 * math.min(1, (15 - s.r) / 4)) : _rings.hide(i);
    }
    _warn(b, time);
  }

  /// Lo que cae: su mancha crece hasta el momento del golpe.
  void _falls(Battle b, _Look look, double time) {
    for (var i = 0; i < _drops; i++) {
      final f = b.falling[i], k = _balls + i;
      if (!f.live) {
        _embers.hide(k);
        _marks.hide(k);
        continue;
      }
      _marks.set(k, f.x, f.y + 0.07, f.z, 0.5 + f.t * 1.05);
      // Baja cada vez más deprisa, y solo se ve en la segunda mitad.
      final u = ((f.t - 0.35) / 0.65).clamp(0.0, 1.0);
      u <= 0 ? _embers.hide(k) : _embers.place(k, f.x, f.y + 0.6 + (1 - u * u) * 15, f.z, yaw: time * 5 + i, sx: 1.25, sy: 1.25 * look.tall);
    }
  }

  /// Por dónde va a cruzar el jefe, o de dónde va a salir.
  void _warn(Battle b, double time) {
    const first = _balls + _drops;
    final beat = 1 + math.sin(time * 16) * 0.12;
    for (var i = 0; i < _steps; i++) {
      if (b.ambush >= 0 && i == 0) {
        _marks.set(first, b.ambushX, b.at.y + 0.08, b.ambushZ, (b.ambush < 0.92 ? 1.1 + b.ambush * 1.5 : 2.4) * beat);
        continue;
      }
      final u = i / (_steps - 1), x = lerp(b.dashX0, b.dashX1, u), z = lerp(b.dashZ0, b.dashZ1, u);
      // El camino ya recorrido se borra.
      if (b.dash < 0 || b.dash > u + 0.1) {
        _marks.hide(first + i);
        continue;
      }
      final ground = b.groundY(x, z);
      _marks.set(first + i, x, (ground < -20 ? b.at.y : ground) + 0.08, z, 1.25 * beat);
    }
  }
}
