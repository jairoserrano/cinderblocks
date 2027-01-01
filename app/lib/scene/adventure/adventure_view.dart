import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import '../avatar/avatar_models.dart';
import '../avatar/avatar_view.dart';
import '../labels.dart';
import '../materials.dart';
import '../quality.dart';
import '../visual.dart';
import '../world/world_view.dart';
import 'adventure_models.dart';
import 'battle_view.dart';
import 'beasts_view.dart';
import 'creature_view.dart';
import 'finale_view.dart';
import 'gear_view.dart';
import 'kitten_view.dart';
import 'land_view.dart';
import 'market_view.dart';
import 'portal_view.dart';
import 'saga_view.dart';
import 'siege_view.dart';

/// Dibuja la aventura: mundos, portales, gatitos, dragón y el equipo del personaje. Mientras no empieza, no ocupa ni la tarjeta gráfica ni el reloj.
class AdventureView extends Visual {
  AdventureView._(this._adventure, this._world, this._materials, this._quality, this._facing, this._models, this._avatars)
    : _cats = KittenView(_adventure.cats, _models, _materials, _quality, _quality.shadowResolution == 0),
      _beasts = BeastsView(_adventure, _models, _materials, _quality) {
    node.addAll([_cats.node, _beasts.node, _market.node]);
  }

  final Adventure _adventure;
  final WorldView _world;
  final Materials _materials;
  final Quality _quality;
  final Facing _facing;
  final AdventureModels _models;
  final AvatarModels _avatars;
  final KittenView _cats;
  final BeastsView _beasts;
  late final _market = MarketView(_adventure.market, _models, _materials);
  @override
  final Node node = Node(name: 'aventura');
  late final _lands = [for (final l in _adventure.atlas.lands) LandView(l, _models, _materials, _quality)];

  /// Se crean al empezar los mundos.
  PortalView? _portals;
  SagaView? _saga;
  SiegeView? _siege;
  BattleView? _battle;
  FinaleView? _finale;
  GearView? _gear;
  AvatarView? _hero;

  /// Si el equipo va puesto, y si quedan manos libres para la espada y el escudo.
  bool worn = true, hands = true;

  /// Quien lleva el equipo de la aventura.
  set hero(AvatarView v) => _hero = v;

  /// Lo mismo para quienes juegan en la misma isla.
  GearView gearFor(AvatarView v) => GearView(v, _models, _materials);

  /// En quién van montados.
  CreatureView mountFor(BossId id, Flyer f) => _beasts.mount(id, f);

  static Future<AdventureView> load(
    Adventure adventure,
    WorldView world,
    Materials materials,
    Quality quality,
    Facing facing,
    EventBus events,
    AvatarModels avatars,
  ) async {
    final view = AdventureView._(adventure, world, materials, quality, facing, await AdventureModels.load(world.models, materials), avatars);
    view._cats.sign = await Label.badge(materials, '!', const Color(0xFFFFD23F));
    events.listen(view._onEvent);
    return view;
  }

  void _onEvent(GameEvent e) {
    final c = _world.confetti;
    switch (e) {
      case RunFlag(:final run):
        final s = run.steps[run.flag];
        c.burst(s.x, s.y + 1.6, s.z, 14, 3);
      case ChallengeWon(:final run):
        final s = run.steps.last;
        c
          ..burst(s.x, s.y + 1.2, s.z, 34, 4.5)
          ..bloom(s.x, s.y + 6, s.z, 40, 6);
      case KittenJoined(:final id):
        final p = _adventure.cat(id).pos;
        c.burst(p.x, p.y + 1, p.z, 26, 3.4);
      case SparkTaken(:final world, :final index):
        final s = _adventure.atlas.land(world).sparks[index];
        c.burst(s.x, s.y, s.z, 7, 2.2);
      case CoinsEarned(at: final s?):
        c.burst(s.x, s.y, s.z, 5, 1.8);
      case Blow(:final at, :final lucky):
        c.burst(at.x, at.y, at.z, lucky ? 22 : 7, lucky ? 5 : 3);
      case BeastJoined(:final id):
        final p = _adventure.beast(id).body.pos;
        c.bloom(p.x, p.y + 3, p.z, 60, 7);
      case PortalOpened(:final world):
        final p = _adventure.atlas.gate(world).def.at;
        c.bloom(p.x, p.y + 2, p.z, 46, 5);
      case Sparkle(:final at, :final count, :final speed):
        c.bloom(at.x, at.y, at.z, count, speed);
      default:
    }
  }

  @override
  void update(double dt) {
    final a = _adventure;
    _world
      ..ash = a.ash
      ..festive = a.festive
      ..away = a.here != null
      ..night = a.here?.def.id == WorldId.luna || a.here?.def.id == WorldId.gruta;
    _beasts.update(dt, a.time);
    _market.update(a.time, a.here?.def.id, _facing);
    if (a.chapter == Chapter.calma) return;
    // Cada pocos frames, como mucho una pieza nueva: ni un tirón al acercarse. La fiesta ya da tiempo a preparar los suelos.
    if ((_wait -= dt) <= 0) {
      _wait = 0.05;
      for (var i = 0; i < _lands.length; i++) {
        if (_lands[i].prepare(open: a.openLand(_lands[i].land))) break;
      }
    }
    if (a.chapter != Chapter.mundos) return;
    _cats.update(dt, a.time, _facing);
    if (_portals == null) {
      node.addAll([
        (_portals = PortalView(_adventure.atlas.gates, _models, _materials)).node,
        (_saga = SagaView(_adventure, _models, _avatars, _materials, _quality)).node,
      ]);
    }
    _portals!.update(a.time, _facing);
    _saga!.update(dt, a.time, _facing);
    // Lo del pueblo se prepara al volver con la armadura arreglada.
    if (_siege == null && a.siege.step != SiegeStep.paz) {
      node.add((_siege = SiegeView(a, _models, _materials, _quality)).node);
    }
    if (_battle == null && a.battle != null) node.add((_battle = BattleView(a, _materials, _quality)).node);
    _battle?.update(dt, a.time);
    // Lo del final, desde que hay portal de plata; el hielo, en cuanto se tiene a Copo.
    if (_finale == null && (a.saga != SagaStep.espera || a.acting == StoryScene.rapto || a.riding != null))
      node.add((_finale = FinaleView(a, _models, _materials)).node);
    _finale?.update(dt, a.time);
    _siege?.update(dt, a.time);
    if (_gear == null && _hero != null && a.gear & 15 != 0) _gear = GearView(_hero!, _models, _materials);
    _gear?.update(a.time, worn ? a.gear : 0, hands: hands);
    for (var i = 0; i < _lands.length; i++) {
      final v = _lands[i];
      if (!_shown[i] && a.openLand(v.land)) {
        _shown[i] = true;
        node.add(v.node);
        // Los que ya estaban abiertos al cargar no hacen su entrada.
        if (a.time > 2) v.emerge();
      }
      if (_shown[i]) v.update(dt, a.time, _facing.eye, _facing);
    }
  }

  late final _shown = List.filled(_lands.length, false);
  double _wait = 0;
}
