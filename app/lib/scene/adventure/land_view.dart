import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../batch.dart';
import '../color.dart';
import '../labels.dart';
import '../materials.dart';
import '../mesh_upload.dart';
import '../quality.dart';
import '../world/confetti.dart';
import 'adventure_models.dart';
import 'course_view.dart';

/// Un mundo: de lejos, su suelo y su silueta; de cerca, todo lo demás. Se prepara por partes, una por frame.
class LandView {
  LandView(this.land, this._models, this._materials, this._quality);
  final Land land;
  final AdventureModels _models;
  final Materials _materials;
  final Quality _quality;
  final node = Node(name: 'mundo');
  final _near = Node(name: 'detalle')..visible = false;

  static const _water = -1.2;

  CourseView? _course;
  Batch? _sparks, _gates, _lamps, _sprout, _smoke;
  static const _puffs = 7;
  final _signs = <Label>[];
  List<void Function()>? _tasks;
  int _wins = -1;

  /// 0..1: cuánto ha salido del mar (o bajado del cielo). Nadie puede llegar antes de que termine: el portal tarda más.
  double _risen = 1;
  final _lift = Matrix4.identity();

  /// Aparece emergiendo, la primera vez que se enciende su portal.
  void emerge() => _risen = 0;

  void _rise(double dt) {
    if (_risen >= 1) return;
    _risen = math.min(1, _risen + dt / 2.2);
    final k = 1 - _risen;
    node.localTransform = _lift..setTranslationRaw(0, -k * k * (land.def.y > 0 ? -30 : 26), 0);
  }

  /// Metros desde la cámara hasta la costa.
  double _distance(Vector3 eye) => land.flat(eye.x, eye.z) - land.def.radius;
  bool get ready => _tasks?.isEmpty ?? false;

  /// Hace una parte del trabajo pendiente. Devuelve true si hizo algo. El detalle espera a que el mundo esté abierto ([open]):
  /// por el portal se llega de golpe y tiene que estar listo.
  bool prepare({required bool open}) {
    final tasks = _tasks ??= [_ground, _landmark, ..._details()];
    if (tasks.isEmpty || _done >= 2 && !open) return false;
    _done++;
    tasks.removeAt(0)();
    return true;
  }

  int _done = 0;

  List<void Function()> _details() => [
    for (final p in land.props.keys)
      if (p != Land.landmarkOf(land.def.id) && p != 'farol') () => _props(p),
    _specials,
    () => _near.add((_course = CourseView(land, _models, _materials)).node),
    _labels,
  ];

  void _ground() {
    final solid = _materials.matte();
    node.add(Node(name: 'suelo', mesh: Mesh(upload(land.ground.mesh()), solid))..shadowStatic = true);
    if (land.ground.lava() case final lava?) {
      node.add(Node(name: 'lava', mesh: Mesh(upload(lava), _materials.lava()))..shadowCastingMode = ShadowCastingMode.off);
    }
    if (land.def.id == WorldId.volcan) {
      node.add((_smoke = Batch('humo', _models.prop('humo_paso'), _materials.matte(), shadows: false)).node);
      for (var i = 0; i < _puffs; i++) {
        _smoke!.add(0, -50, 0, color: linear(const ['#b7a6bd', '#cbbccb', '#a392ad'][i % 3]));
      }
    }
    final edge = land.ground.shallows(_water);
    if (edge != null) {
      // En aparatos modestos lo transparente cuesta: solo de cerca.
      (_quality.tier == QualityTier.low ? _near : node).add(
        Node(name: 'orilla', mesh: Mesh(upload(edge), _materials.matte(translucent: true, glow: 0.7)))..shadowCastingMode = ShadowCastingMode.off,
      );
    }
  }

  void _landmark() {
    final name = Land.landmarkOf(land.def.id), items = name == null ? null : land.props[name];
    if (items != null) node.add(_batch(name!, items).node);
    node.add(_near);
  }

  static final _swaying = RegExp('tree|palm|bush|mushroom|arbol|flor|bambu'),
      _soft = RegExp('seaweed|flowers|grass|anemone|hojon|helecho|monstera'),
      _bright = RegExp('crystal|estrella|corro');

  Batch _batch(String name, List<PropItem> items) {
    final m = name == 'llama'
        ? _materials.matte(glow: 1)
        : name.startsWith(_soft)
        ? _materials.matte(bend: 0.05)
        : name.startsWith(_swaying)
        ? _materials.matte(bend: 0.004)
        : _materials.matte(glow: name.startsWith(_bright) ? 0.45 : 0);
    final b = Batch(name, _models.prop(name), m, still: true, shadows: name != 'llama' && !name.startsWith(_soft));
    for (final p in items) {
      b.add(p.x, p.y, p.z, yaw: p.yaw, sx: p.scale, color: p.tint == null ? null : linear(p.tint!));
    }
    return b;
  }

  void _props(String name) {
    final items = land.props[name]!, thin = name.startsWith(_soft) && _quality.particles < 1;
    _near.add(
      _batch(name, [
        for (var i = 0; i < items.length; i++)
          if (!thin || i.isEven) items[i],
      ]).node,
    );
  }

  void _specials() {
    final glow = _materials.matte(glow: 0.8), solid = _materials.matte();
    _sparks = Batch('chispas', _models.prop('chispa'), glow, shadows: false);
    for (var i = 0; i < land.sparks.length; i++) {
      _sparks!.add(0, -50, 0, color: Confetti.rainbow[i % 7]);
    }
    _gates = Batch('arcos', _models.prop('arco_reto'), solid);
    for (final g in land.gates) {
      _gates!.add(g.x, g.y, g.z, yaw: g.yaw);
    }
    _near.addAll([_sparks!.node, _gates!.node]);
    // Lo que en cada objeto tiene luz propia: ventanas, hogueras, ojos de piedra... y la penumbra de dentro.
    final dim = _materials.matte(glow: 0.42);
    for (final MapEntry(key: name, value: items) in land.props.entries) {
      for (final (part, material) in [('luz', glow), ('dentro', dim)]) {
        final model = '${name}_$part';
        if (!_models.has(model)) continue;
        final b = Batch(model, _models.prop(model), material, still: true, shadows: false);
        for (final p in items) {
          b.add(p.x, p.y, p.z, yaw: p.yaw, sx: p.scale);
        }
        _near.add(b.node);
      }
    }
    if (land.props['farol'] case final items?) {
      _near.add((_lamps = Batch('faroles', _models.prop('farol'), _materials.matte(glow: 0.3))).node);
      for (final p in items) {
        _lamps!.add(p.x + 0.9, p.y, p.z, yaw: p.yaw, color: linear('#6f6a88'));
      }
    }
    if (land.sparks.any((s) => s.needs == KittenId.trebol)) {
      _near.add((_sprout = Batch('brote', _models.prop('brote'), solid)).node);
      _sprout!.add(land.sprout.x0 + 0.9, land.sprout.y0, land.sprout.z0 + 0.9, sx: 0.5);
    }
  }

  void _labels() {
    for (final c in land.def.challenges) {
      final i = _signs.length;
      _signs.add(_blank);
      Label.text(_materials, c.name, fill: const Color(0xFFFFF3C9), outline: const Color(0xFF4A2F7C), height: 0.55).then((l) {
        _signs[i] = l;
        _near.add(l.node);
      });
    }
  }

  static final _blank = Label.empty();
  double _sprouted = 0;

  void update(double dt, double time, Vector3 eye, Facing facing) {
    _rise(dt);
    if (_smoke != null) _updateSmoke(time);
    if (_course == null) return;
    final d = _distance(eye);
    if (_near.visible ? d > _quality.landDistance + 16 : d < _quality.landDistance) _near.visible = !_near.visible;
    if (!_near.visible) return;
    _course!.update(time);
    _updateSparks(dt, time);
    if (land.wins != _wins) {
      _wins = land.wins;
      for (final (i, r) in land.runs.indexed) {
        _gates!.tint(i, linear(r.won ? '#8ff0a0' : const ['#ffb3d4', '#a8d8ff', '#ffe08a'][i % 3]));
      }
    }
    for (var i = 0; i < _signs.length; i++) {
      final g = land.gates[i],
          far = (g.x - eye.x) * (g.x - eye.x) + (g.z - eye.z) * (g.z - eye.z),
          seen = far < 1600 && land.runs[i].state != RunState.corriendo;
      _signs[i].node.visible = seen;
      if (seen) _signs[i].place(g.x, g.y + 5.0, g.z, facing);
    }
  }

  /// Bocanadas que salen del cráter, crecen y se deshacen.
  void _updateSmoke(double time) {
    for (var i = 0; i < _puffs; i++) {
      final u = (time * 0.07 + i / _puffs) % 1, size = 3.4 * math.sin(math.pi * math.sqrt(u));
      _smoke!.place(
        i,
        land.def.x + math.sin(i * 2.4) * 1.5 + u * u * 9,
        land.def.y + 14 + u * 20,
        land.def.z + math.cos(i * 2.4) * 1.5,
        yaw: i * 1.9 + time * 0.1,
        sx: size,
      );
    }
  }

  void _updateSparks(double dt, double time) {
    final batch = _sparks!;
    for (var i = 0; i < land.sparks.length; i++) {
      final s = land.sparks[i], hidden = s.needs != null && s.needs != KittenId.trebol && !s.awake;
      var scale = 1 + math.sin(time * 5 + i * 1.7) * 0.12, y = s.y + math.sin(time * 2 + i) * 0.12;
      if (s.taken) {
        final u = s.at < 0 ? 1.0 : (time - s.at) / 0.35;
        scale = u < 1 ? 1.5 * (1 - u * u) : 0;
        y += u;
      }
      hidden || scale <= 0 ? batch.hide(i) : batch.place(i, s.x, y, s.z, yaw: time * 2 + i, sx: scale);
      if (s.needs == KittenId.brasita && s.awake) _lamps?.tint(0, _lit);
      if (s.needs == KittenId.trebol && s.awake && _sprouted < 1) {
        _sprouted = math.min(1, _sprouted + dt * 1.4);
        final k = 0.5 + 1.2 * _sprouted + math.sin(_sprouted * math.pi) * 0.35;
        _sprout?.place(0, land.sprout.x0 + 0.9, land.sprout.y0, land.sprout.z0 + 0.9, sx: k);
      }
    }
  }

  static final _lit = Vector4(1.5, 1.35, 1, 1);
}
