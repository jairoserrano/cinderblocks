import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../color.dart';
import '../discs.dart';
import '../materials.dart';
import '../visual.dart';
import 'furniture_models.dart';

/// Muebles que comparten malla por estar en el mismo cuadro del suelo.
class _Zone {
  final items = <int, Placed>{};
  final nodes = <Node>[];
}

/// Pieza que se mueve: su matriz se reescribe en el sitio.
class _Joint {
  _Joint(this.part, this.node);
  final FurniturePart part;
  final Node node;
  final Matrix4 _m = Matrix4.identity();

  void pose({Vector3? at, double rx = 0, double ry = 0, double rz = 0, double sx = 1, double sy = 1, double sz = 1}) {
    _m.setIdentity();
    if (rx != 0) _m.setRotationX(rx);
    if (ry != 0) _m.setRotationY(ry);
    if (rz != 0) _m.setRotationZ(rz);
    if (sx != 1 || sy != 1 || sz != 1) _m.scaleByDouble(sx, sy, sz, 1);
    final p = at ?? part.pivot;
    _m.setTranslationRaw(p.x, p.y, p.z);
    node.localTransform = _m;
  }
}

/// Mueble con piezas móviles o pantalla.
class _Live {
  _Live(this.item, this.root, this.joints, this.screen) : open = item.on ? 1 : 0, phase = item.uid * 1.7;
  final Placed item;
  final Node root;
  final Map<String, _Joint> joints;
  final Node? screen;
  final double phase;

  /// 0 cerrado, 1 abierto.
  double open;

  /// Segundos de música que quedan.
  double playing = 0;
}

/// Dibuja los muebles. Lo que no se mueve se funde por zonas, así una casa llena cuesta pocas llamadas de dibujo;
/// solo se rehace la zona donde algo cambió.
class FurnitureView extends Visual {
  /// [eye] = posición de quien juega; lejos de ella las piezas dejan de moverse.
  FurnitureView(this.store, this.models, Materials materials, this.eye)
    : _solid = materials.matte(),
      _glass = materials.matte(translucent: true, color: linear('#bfeaff', 0.22)),
      _water = materials.flow(linear('#4fb9e6', 0.75)),
      _tv = materials.screen(computer: false),
      _computer = materials.screen(computer: true),
      _pools = Discs(materials, _maxPools, opacity: 0.34) {
    node.add(_pools.node);
    store.onChange = _changed;
    store.items.forEach(_changed);
  }

  final FurnitureStore store;
  final FurnitureModels models;
  final Pos eye;
  final Material _solid, _glass, _water, _tv, _computer;

  /// Charcos de luz bajo las lámparas encendidas.
  final Discs _pools;
  @override
  final Node node = Node(name: 'muebles');
  final _zones = <int, _Zone>{};
  final _dirty = <int>{};
  final _live = <int, _Live>{};
  bool _lampsChanged = false;
  double _time = 0;

  static const _maxPools = 48, _zoneSize = 8, _playTime = 3.6, _near = 40.0;

  /// Zonas a la espera de dibujarse.
  bool get busy => _dirty.isNotEmpty;

  static int _zoneOf(Placed p) => (p.x / _zoneSize).floor() * 1000 + (p.z / _zoneSize).floor();
  static bool _lit(Placed p) => p.id == 'fish_tank' || p.on && p.def.action == FurnitureAction.toggle;

  void _changed(int uid, Placed? item) {
    if (item == null) {
      for (final e in _zones.entries) {
        if (e.value.items.remove(uid) != null) _dirty.add(e.key);
      }
      _live.remove(uid)?.root.detach();
      _lampsChanged = true;
      return;
    }
    final key = _zoneOf(item), zone = _zones[key] ??= _Zone(), known = zone.items.containsKey(uid);
    zone.items[uid] = item;
    if (!known) _enliven(item);
    final live = _live[uid];
    // Las puertas solo mueven su hoja; lo demás cambia de brillo al encenderse.
    if (!known || item.def.action == FurnitureAction.toggle) _dirty.add(key);
    if (known && item.def.action == FurnitureAction.play) live?.playing = _playTime;
    live?.screen?.visible = item.on;
    _lampsChanged = true;
  }

  void _enliven(Placed p) {
    final parts = models.movingParts(p.id), screen = models.screen(p.id);
    if (parts.isEmpty && screen == null) return;
    final root = Node(name: p.id, localTransform: Matrix4.rotationY(p.rot * math.pi / 2)..setTranslationRaw(p.x, p.y, p.z));
    final joints = <String, _Joint>{};
    for (final part in parts) {
      final n = Node(name: part.name, mesh: Mesh(models.moving(p.id, part, p.color), _solid))..position = part.pivot;
      if (part.onlyOn) n.shadowCastingMode = ShadowCastingMode.off;
      root.add(n);
      joints[part.name] = _Joint(part, n);
    }
    Node? panel;
    if (screen != null) {
      root.add(panel = Node(name: 'pantalla', mesh: Mesh(screen, p.id == 'tv' ? _tv : _computer))..visible = p.on);
    }
    node.add(root);
    _animate(_live[p.uid] = _Live(p, root, joints, panel), 0, force: true);
  }

  @override
  void update(double dt) {
    _time += dt;
    // Una zona por frame: al cargar una casa entera se reparte sin tirones.
    if (_dirty.isNotEmpty) {
      final key = _dirty.first;
      _dirty.remove(key);
      _rebuild(_zones[key]!);
    }
    if (_lampsChanged) _placeLights();
    for (final l in _live.values) {
      _animate(l, dt);
    }
  }

  void _rebuild(_Zone z) {
    for (final n in z.nodes) {
      n.detach();
    }
    z.nodes.clear();
    final still = StillMeshes();
    for (final p in z.items.values) {
      models.addStill(p, still, on: _lit(p));
    }
    for (final (merger, material) in [(still.solid, _solid), (still.water, _water), (still.glass, _glass)]) {
      final geometry = merger.build();
      if (geometry == null) continue;
      final n = Node(name: 'zona', mesh: Mesh(geometry, material));
      if (material != _solid) n.shadowCastingMode = ShadowCastingMode.off;
      z.nodes.add(n);
      node.add(n);
    }
  }

  void _placeLights() {
    _lampsChanged = false;
    var i = 0;
    for (final p in store.items.values) {
      final light = furnitureShapes[p.id]!.light;
      if (light == null || !p.on || i == _maxPools) continue;
      final a = p.rot * math.pi / 2;
      _pools
        ..tint(i, rgbLinear(light.color))
        ..set(i++, p.x + light.z * math.sin(a), p.y + 0.06, p.z + light.z * math.cos(a), light.range * 0.32);
    }
    while (i < _maxPools) {
      _pools.hide(i++);
    }
  }

  void _animate(_Live l, double dt, {bool force = false}) {
    final p = l.item, j = l.joints, t = _time + l.phase;
    if (p.id == 'door' || p.id == 'wardrobe' || p.id == 'fridge' || p.id == 'toy_box') {
      final goal = p.on ? 1.0 : 0.0;
      if (l.open == goal && !force) return;
      final next = damp(l.open, goal, 7, dt), o = l.open = (next - goal).abs() < 1e-3 ? goal : next;
      switch (p.id) {
        case 'door':
          j['leaf']!.pose(ry: -p.side * o * 1.62);
        case 'wardrobe':
          j['doorL']!.pose(ry: -o * 1.9);
          j['doorR']!.pose(ry: o * 1.9);
        case 'fridge':
          j['doorB']!.pose(ry: -o * 1.95);
          j['doorT']!.pose(ry: -math.max(0, o * 1.35 - 0.35) * 1.95);
        default:
          j['lid']!.pose(rx: -o * 1.75);
      }
      return;
    }
    if (!force && ((p.x - eye.x).abs() > _near || (p.z - eye.z).abs() > _near)) return;
    switch (p.id) {
      case 'fireplace':
        final fire = j['fire']!;
        fire.node.visible = p.on;
        if (p.on) {
          fire.pose(
            rz: math.sin(t * 7) * 0.04,
            sx: 1 + math.sin(t * 9) * 0.05,
            sy: 1 + math.sin(t * 13) * 0.09 + math.sin(t * 29) * 0.06,
            sz: 1 + math.sin(t * 11) * 0.05,
          );
        }
      case 'clock':
        final now = DateTime.now(), minutes = now.minute + now.second / 60;
        j['minute']!.pose(rz: -minutes / 60 * math.pi * 2);
        j['hour']!.pose(rz: -(now.hour % 12 + minutes / 60) / 12 * math.pi * 2);
      case 'fish_tank':
        for (var i = 0; i < 3; i++) {
          final way = i == 1 ? -1 : 1, a = t * (0.5 + i * 0.13) * way + i * 2.1;
          _at.setValues(math.cos(a) * 0.33, _fishDepth[i] + math.sin(t * 1.3 + i) * 0.025, 0.045 + math.sin(a) * 0.085);
          j[_fish[i]]!.pose(at: _at, ry: math.atan2(-math.cos(a) * way * 0.26, -math.sin(a) * way) + math.sin(t * 9 + i) * 0.12);
        }
        _at.setValues(0.36 + math.sin(t * 3) * 0.008, 0.2 + (t * 0.13) % 0.135, 0.08);
        j['bubbles']!.pose(at: _at);
      case 'piano':
        final wasPlaying = l.playing > 0;
        l.playing = math.max(0, l.playing - dt);
        if (!wasPlaying && !force) return;
        final k = _playTime - l.playing;
        for (var i = 0; i < 3; i++) {
          final n = j[_notes[i]]!, u = (k * 0.85 + i / 3) % 1, s = math.max(0.01, math.sin(u * math.pi) * 1.3);
          n.node.visible = l.playing > 0;
          _at.setValues(-0.42 + i * 0.42 + math.sin(k * 4 + i * 2) * 0.07, 0.85 + u * 0.95, 0.1 + u * 0.12);
          n.pose(at: _at, rz: math.sin(k * 5 + i) * 0.25, sx: s, sy: s, sz: s);
        }
      case 'crystal_ball':
        j['orbit']!.pose(ry: t * (p.on ? 1.4 : 0.15));
      case 'swing':
        j['seat']!.pose(rx: p.angle);
    }
  }

  static final _at = Vector3.zero();
  static const _fish = ['fish1', 'fish2', 'fish3'], _notes = ['note1', 'note2', 'note3'], _fishDepth = [0.5, 0.6, 0.37];
}
