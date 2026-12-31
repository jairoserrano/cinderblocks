import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../color.dart';
import '../materials.dart';
import '../quality.dart';
import '../visual.dart';
import 'arch_lights.dart';
import 'confetti.dart';

/// Dibuja la isla: terreno, objetos, mar, cielo y lo que se mueve. Todo lo repetido va instanciado.
class WorldView extends Visual {
  WorldView._(this.sim, this._materials, this._quality);

  final WorldSim sim;
  final Materials _materials;
  final Quality _quality;
  @override
  final Node node = Node(name: 'mundo');

  late final InstancedMesh _movers, _stars, _flags, _balloons;
  final _clouds = <InstancedMesh>[];
  late final List<double> _cloudX = [for (final c in sim.island.clouds) c.x];
  late final ArchLights arch;
  late final FmatMaterial _water;
  late final PreprocessedSky _sky;

  /// Papelitos, para quien quiera celebrar algo.
  late final Confetti confetti;

  /// Modelos del pueblo, por si otro sitio los repite.
  late final Node models;
  final _m = Matrix4.zero();
  double _show = 0, _nextRocket = 0;

  /// 0..1: ceniza sobre el pueblo y fiesta en la plaza. Los pone la partida.
  double ash = 0, festive = 0;

  /// Hay mundos de verdad en el horizonte: sobran los islotes de adorno.
  set crowded(bool on) => node.getChildByName('islet')?.visible = !on;

  /// Quien juega está en otro mundo: en aparatos modestos, lo menudo del pueblo no se dibuja, que desde allí no se distingue.
  set away(bool on) {
    if (on == _away) return;
    _away = on;
    for (final n in _small) {
      n.visible = !on;
    }
  }

  bool _away = false;

  /// Es de noche: en el Cielo de Luna.
  bool night = false;
  double _dark = 0;
  late final Scene _scene;
  static final _haze = linear('#d6f1ff').xyz, _dusk = linear('#5a4a9c').xyz;
  final _small = <Node>[];
  static final _tiny = RegExp('flowers|grass|mushroom|bush|rock|lamp|bench|towel|sign|flag');

  Spot _center = _lotCenter;
  static const _lotCenter = Spot((Lot.x0 + Lot.x1) / 2, 0, (Lot.z0 + Lot.z1) / 2);
  int _rockets = 0;

  /// Estrellas cuya animación de recogida ya terminó: no se vuelven a tocar.
  late final List<bool> _gone = List.filled(sim.starsTotal, false);

  static Future<WorldView> load(Scene scene, WorldSim sim, Quality quality, Materials materials) async {
    final view = WorldView._(sim, materials, quality);
    final (props, terrain, ground, signs, shore, water, sky) = await (
      loadScene('assets/models/props.glb'),
      loadScene('assets/models/terrain.glb'),
      Texture2D.fromAsset('assets/textures/ground.jpg', maxSize: quality.groundSize),
      Texture2D.fromAsset('assets/textures/signs.png'),
      Texture2D.fromAsset('assets/textures/shore.png', content: TextureContent.data, sampling: const TextureSampling(mipmaps: false)),
      loadFmatMaterial('assets/materials/water.fmat'),
      loadFmatSky('assets/materials/sky.fmat'),
    ).wait;
    view._light(scene, sky);
    view._ground(terrain, ground, signs);
    view._sea(water, shore);
    view._props(props);
    scene.add(view.node);
    return view;
  }

  void _light(Scene scene, PreprocessedSky sky) {
    _sky = sky;
    _scene = scene;
    if (_quality.shadowResolution > 0) {
      scene.directionalLight = DirectionalLight(direction: Vector3(-0.483, -0.743, 0.464), intensity: 1, castsShadow: true)
        ..shadowMaxDistance = _quality.shadowDistance
        ..shadowCascadeCount = _quality.shadowCascades
        ..shadowMapResolution = _quality.shadowResolution;
    }
    scene
      ..skybox = Skybox(sky)
      ..toneMapping = ToneMappingMode.pbrNeutral
      ..renderScale = _quality.renderScale
      ..antiAliasingMode = AntiAliasingMode.auto;
    scene.fog
      ..enabled = true
      ..mode = FogMode.linear
      ..color = _haze.clone()
      ..start = 90
      ..end = 480;
  }

  void _ground(Node model, Texture2D ground, Texture2D signs) {
    for (final (name, map) in [('terreno', ground), ('rotulos', signs)]) {
      final part = model.getChildByName(name)!;
      part.mesh!.primitives.first.material = _materials.matte(map: map, village: true);
      part.shadowStatic = true;
    }
    node.add(model);
  }

  void _sea(FmatMaterial water, Texture2D shore) {
    _water = water..parameters.setTextureSource('shore', shore);
    node.add(
      Node(name: 'mar', mesh: Mesh(PlaneGeometry(width: 1100, depth: 1100), water))
        ..position = Vector3(0, sim.island.water, 0)
        ..shadowCastingMode = ShadowCastingMode.off,
    );
  }

  void _props(Node all) {
    models = all;
    final base = _materials.matte(village: true), tree = _materials.matte(bend: 0.004, village: true), plant = _materials.matte(bend: 0.18, village: true);
    final shiny = _materials.matte(glow: 0.45), cloud = _materials.matte(glow: 0.55);
    Material materialOf(String p) => switch (p) {
      _ when p.startsWith(RegExp('tree|palm|bush|mushroom')) => tree,
      _ when p.startsWith(RegExp('flowers|grass')) => plant,
      _ when p.startsWith('cloud') => cloud,
      _ when p.startsWith('crystal') || p == 'star' || p == 'trophy' => shiny,
      _ => base,
    };
    InstancedMesh batch(String p, List<PropItem> items, {bool moves = false}) {
      final mesh = InstancedMesh(geometry: models.getChildByName(p)!.mesh!.primitives.first.geometry, material: materialOf(p));
      for (final it in items) {
        mesh.addInstance(_place(it.x, it.y, it.z, it.yaw, it.scale).clone(), color: it.tint == null ? null : linear(it.tint!));
      }
      final n = Node(name: p)..addComponent(InstancedMeshComponent(mesh));
      if (!moves) n.shadowStatic = true;
      if (p.startsWith(RegExp('flowers|grass|towel|cloud_[ab]|islet|balloon'))) n.shadowCastingMode = ShadowCastingMode.off;
      node.add(n);
      if (_quality.tier == QualityTier.low && p.startsWith(_tiny)) _small.add(n);
      return mesh;
    }

    final island = sim.island;
    island.props.forEach((p, items) {
      final small = p.startsWith(RegExp('flowers|grass'));
      final mesh = batch(
        p,
        small && _quality.particles < 1
            ? [
                for (var i = 0; i < items.length; i++)
                  if (i * _quality.particles % 1 < _quality.particles) items[i],
              ]
            : items,
      );
      if (p == 'arch') node.add((arch = ArchLights(mesh, Vector3(items.first.x, items.first.y, items.first.z), _materials)).node);
    });
    _movers = batch('platform', [for (final m in island.movers) m.item], moves: true);
    _stars = batch('star', [for (final s in island.stars) PropItem(s.x, s.y, s.z, 0, 1)], moves: true);
    _flags = batch('flag', [for (final c in island.checkpoints) PropItem(c.flag.x, c.flag.y, c.flag.z, math.pi, 1, '#aab6d6')]);
    _raiseFlags(sim.checkpoint);
    _balloons = batch('balloon', const [PropItem(0, 0, 0, 0, 1), PropItem(0, 0, 0, 0, 1)], moves: true);
    for (final (k, p) in const ['cloud_a', 'cloud_b'].indexed) {
      _clouds.add(
        batch(p, [
          for (final c in island.clouds)
            if (c.model == k) PropItem(c.x, c.y, c.z, c.yaw, c.scale),
        ], moves: true),
      );
    }
    confetti = Confetti(_materials, _quality.particles < 1 ? 90 : 220);
    node.add(confetti.node);
    sim.events.listen(_onEvent);
  }

  void _onEvent(GameEvent e) {
    switch (e) {
      case StarTaken(:final id):
        final s = sim.island.stars[id];
        confetti.burst(s.x, s.y, s.z, 10, 2.6);
      case CheckpointReached(:final index):
        final c = sim.island.checkpoints[index], last = index == sim.island.checkpoints.length - 1;
        _raiseFlags(index);
        confetti.burst(c.flag.x, c.y + 2.4, c.flag.z, last ? 40 : 16, last ? 5 : 3);
      case StoryFinale():
        _show = 12;
        _center = _lotCenter;
      case WorldSaved():
        _show = 6;
        _center = const Spot(0, 0, 4);
      default:
    }
  }

  /// Colorea las banderas ya alcanzadas, hasta [last].
  void _raiseFlags(int last) {
    for (var k = 0; k <= last; k++) {
      _flags.setInstanceColor(k, Confetti.rainbow[k * 2 % 7]);
    }
  }

  Matrix4 _place(double x, double y, double z, double yaw, double scale) {
    final c = math.cos(yaw) * scale, s = math.sin(yaw) * scale;
    return _m..setValues(c, 0, -s, 0, 0, scale, 0, 0, s, 0, c, 0, x, y, z, 1);
  }

  @override
  void update(double dt) {
    final t = sim.time, island = sim.island;
    _materials.update(t);
    _water.parameters.setFloat('time', t);
    for (var i = 0; i < island.movers.length; i++) {
      final m = island.movers[i], k = m.phase;
      _movers.setInstanceTransform(i, _place(m.item.x + m.by.x * k, m.item.y + m.by.y * k, m.item.z + m.by.z * k, 0, m.item.scale));
    }
    _updateStars(t);
    _updateSky(t, dt);
    _materials.ash = ash;
    _sky.parameters
      ..setFloat('festive', festive)
      ..setFloat('ash', ash);
    final dark = damp(_dark, night ? 1.0 : 0.0, 3, dt);
    if ((dark - _dark).abs() > 0.0005) {
      _dark = dark;
      _sky.parameters.setFloat('night', dark);
      _scene.fog.color = _haze + (_dusk - _haze) * dark;
    }
    if (festive > 0.5) {
      _show = 1;
      _center = const Spot(0, 0, 3);
    }
    if (_show > 0) _updateShow(dt);
    confetti.update(dt);
  }

  void _updateStars(double t) {
    for (var i = 0; i < _gone.length; i++) {
      if (_gone[i]) continue;
      final s = sim.island.stars[i], at = sim.takenAt[i];
      var scale = 1.15, lift = math.sin(t * 2.2 + i) * 0.09;
      if (at >= 0) {
        final u = (t - at) / 0.35;
        _gone[i] = u >= 1;
        scale = u < 1 ? 1.61 * (1 - u * u) : 0;
        lift += u * 0.9;
      }
      _stars.setInstanceTransform(i, _place(s.x, s.y - 0.5 * scale + lift, s.z, t * (at >= 0 ? 14 : 1.8) + i, scale));
    }
  }

  void _updateSky(double t, double dt) {
    final clouds = sim.island.clouds, half = clouds.length ~/ 2;
    for (var i = 0; i < clouds.length; i++) {
      final c = clouds[i];
      var x = _cloudX[i] + c.speed * dt;
      if (x > 230) x = -230;
      _cloudX[i] = x;
      // Crecen y encogen al cruzar el límite para no aparecer de golpe.
      _clouds[c.model].setInstanceTransform(i % half, _place(x, c.y, c.z, c.yaw, math.max(0.001, c.scale * math.min(1, (230 - x.abs()) / 30))));
    }
    for (var i = 0; i < 2; i++) {
      final a = t * 0.02 + i * 2.6 + 1.9, r = i == 0 ? 66 : 95;
      _balloons.setInstanceTransform(i, _place(math.cos(a) * r, 27 + i * 8 + math.sin(t * 0.5 + i) * 1.2, math.sin(a) * r, t * 0.08, 1.1));
    }
  }

  /// Fuegos artificiales sobre la parcela o la plaza.
  void _updateShow(double dt) {
    _show -= dt;
    _nextRocket -= dt;
    if (_nextRocket > 0) return;
    _nextRocket = 0.55;
    final a = ++_rockets * 2.4;
    confetti.bloom(_center.x + math.cos(a) * 9, 13 + _rockets % 3 * 2.0, _center.z + math.sin(a) * 9, 42, 6);
  }
}
