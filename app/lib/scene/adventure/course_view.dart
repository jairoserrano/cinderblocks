import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../batch.dart';
import '../color.dart';
import '../materials.dart';
import 'adventure_models.dart';

/// Colores y adorno de los escalones de un mundo.
class StepStyle {
  const StepStyle(this.tints, {this.moving = '#b79bff', this.fragile = '#ffe1a0', this.under, this.underTints = const ['#ffffff']});
  final List<String> tints, underTints;
  final String moving, fragile;

  /// Modelo que asoma por debajo de los escalones fijos.
  final String? under;
}

const _styles = <WorldId, StepStyle>{
  WorldId.volcan: StepStyle(['#a9839c', '#8f6c8c', '#b98a94'], moving: '#ff9a5a', fragile: '#ffb257', under: 'brasa_paso'),
  WorldId.selva: StepStyle(['#8fdc62', '#ffb3d6', '#6fd08a', '#ffd27a'], moving: '#c6a4ff', fragile: '#ffe39a', under: 'hoja_paso'),
  WorldId.cumbre: StepStyle(['#e4f2ff', '#bfe2ff', '#d9d2ff'], moving: '#9fc4ff', fragile: '#c9f7ff', under: 'carambano', underTints: ['#a8dcff', '#c9c4ff']),
  WorldId.luna: StepStyle(['#a995ff', '#86b0ff', '#f0a6e6'], moving: '#ffe27a', fragile: '#fff0b0', under: 'media_luna', underTints: ['#ffe27a', '#fff3c4']),
  WorldId.gruta: StepStyle(['#8d82b8', '#a48bb0', '#76709c'], moving: '#ff8f9f', fragile: '#d8b0a0', under: 'humo_paso', underTints: ['#c9c4dc', '#a9a3c4']),
  WorldId.arrecife: StepStyle(['#6be8dd', '#ffa6c8', '#ffdb78', '#9cc0ff'], under: 'medusa', underTints: ['#ffb0dc', '#ffe2a8', '#c2d6ff']),
};
const _plain = StepStyle(['#ffffff', '#e8e0ff']);

/// Los escalones de los retos de un mundo, de una vez: una malla por tipo.
class CourseView {
  CourseView(this.land, AdventureModels models, Materials materials) : _style = _styles[land.def.id] ?? _plain {
    final solid = materials.matte(), soft = materials.matte(glow: 0.25);
    _plates = Batch('escalones', models.prop('escalon'), solid);
    _brittle = Batch('fragiles', models.prop('escalon_fragil'), solid);
    _springs = Batch('rebotes', models.prop('escalon_rebote'), soft);
    _goals = Batch('metas', models.prop('escalon_meta'), solid);
    _flags = Batch('banderas', models.prop('flag'), solid);
    _prizes = Batch('premios', models.prop('trophy'), soft);
    _under = _style.under == null ? null : Batch('adornos', models.prop(_style.under!), soft, shadows: false);
    _loot = [for (final m in land.def.loot?.models ?? const <String>[]) Batch(m, models.prop(m), soft)..add(0, -50, 0)];
    node.addAll([for (final b in _all) b.node, for (final b in _loot) b.node]);
  }

  final Land land;
  final StepStyle _style;
  final node = Node(name: 'retos');
  late final Batch _plates, _brittle, _springs, _goals, _flags, _prizes;
  late final Batch? _under;

  /// Lo que guarda cada reto: flota sobre su meta hasta que se consigue.
  late final List<Batch> _loot;
  List<Batch> get _all => [_plates, _brittle, _springs, _goals, _flags, _prizes, ?_under];

  late final _seen = List.filled(land.runs.length, -1), _flagged = List.filled(land.runs.length, -1);

  /// Lo que cambia de sitio: (reto, escalón, malla, copia).
  final _live = <(int, int, Batch, int)>[];
  final _flagOf = <(int, int, int)>[];
  static final _off = linear('#aab6d6'), _on = linear('#ff5f8a'), _white = Vector4.all(1);

  void update(double time) {
    for (var i = 0; i < land.runs.length; i++) {
      if (land.runs[i].version != _seen[i]) {
        _build();
        break;
      }
    }
    for (var k = 0; k < _live.length; k++) {
      final (r, i, batch, at) = _live[k];
      final run = land.runs[r], s = run.steps[i], b = s.solid, t = run.cracked[i], w = s.half * 2;
      final x = (b.x0 + b.x1) / 2, z = (b.z0 + b.z1) / 2;
      if (s.kind == StepKind.rebote) {
        batch.place(at, x, b.y1 + math.sin(time * 2.4 + i) * 0.03, z, sx: w, sy: 1 + math.sin(time * 2.4 + i) * 0.05, sz: w);
      } else if (b.y1 > -100) {
        // Tiembla antes de caer.
        final shake = t >= 0 ? math.sin(time * 60 + i) * 0.035 : 0.0;
        batch.place(at, x + shake, b.y1 - (t > 0 ? t * 0.06 : 0), z, sx: w, sy: 1, sz: w);
      } else {
        final fall = t - run.holdOf(s);
        fall < 0.9 ? batch.place(at, s.x, s.y - fall * fall * 11, s.z, yaw: fall * 2, sx: w, sy: 1, sz: w) : batch.hide(at);
      }
    }
    for (var r = 0; r < _loot.length; r++) {
      final run = land.runs[r], s = run.steps.last;
      run.won ? _loot[r].hide(0) : _loot[r].place(0, s.x, s.y + 1.55 + math.sin(time * 1.8 + r) * 0.12, s.z, yaw: time * 1.1);
    }
    for (var r = 0; r < land.runs.length; r++) {
      final run = land.runs[r];
      if (run.flag == _flagged[r]) continue;
      _flagged[r] = run.flag;
      for (final (q, step, at) in _flagOf) {
        if (q == r) _flags.tint(at, step <= run.flag ? _on : _off);
      }
    }
  }

  void _build() {
    for (final b in _all) {
      b.clear();
    }
    _live.clear();
    _flagOf.clear();
    for (final (r, run) in land.runs.indexed) {
      _seen[r] = run.version;
      _flagged[r] = -1;
      for (final (i, s) in run.steps.indexed) {
        final w = s.half * 2, tint = linear(_style.tints[(i + r) % _style.tints.length]);
        final (batch, color) = switch (s.kind) {
          StepKind.fija => (_plates, tint),
          StepKind.bandera => (_plates, _white),
          StepKind.movil => (_plates, linear(_style.moving)),
          StepKind.fragil => (_brittle, linear(_style.fragile)),
          StepKind.rebote => (_springs, linear('#ff9fd0')),
          StepKind.meta => (_goals, _white),
        };
        final at = batch.add(s.x, s.y, s.z, sx: w, sy: 1, sz: w, color: color);
        if (s.kind == StepKind.movil || s.kind == StepKind.fragil || s.kind == StepKind.rebote) _live.add((r, i, batch, at));
        if (s.kind == StepKind.fija) {
          _under?.add(s.x, s.y - 0.5 - s.half * 0.9, s.z, sx: s.half * 0.95, color: linear(_style.underTints[(i + r) % _style.underTints.length]));
        }
        if (s.kind == StepKind.bandera) {
          final e = s.half - 0.35;
          _flagOf.add((r, i, _flags.add(s.x + e, s.y, s.z + e, yaw: math.pi, color: _off)));
        }
        if (s.kind == StepKind.meta) _prizes.add(s.x, s.y, s.z + s.half - 0.7, yaw: math.pi, sx: 0.8);
      }
    }
  }
}
