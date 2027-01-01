import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import '../scene/adventure/adventure_view.dart';
import '../scene/avatar/avatar_models.dart';
import '../scene/avatar/avatar_view.dart';
import '../scene/build/build_preview.dart';
import '../scene/discs.dart';
import '../scene/furniture/furniture_models.dart';
import '../scene/furniture/furniture_view.dart';
import '../scene/labels.dart';
import '../scene/materials.dart';
import '../scene/people/peers_view.dart';
import '../scene/people/people_view.dart';
import '../scene/quality.dart';
import '../scene/visual.dart';
import '../scene/voxel/voxel_view.dart';
import '../scene/world/arch_lights.dart';
import '../scene/world/world_view.dart';
import 'build_mode.dart';
import 'controls.dart';
import 'hud.dart';
import 'input_mode.dart';
import 'lan.dart';
import 'saves.dart';
import 'sound.dart';
import 'together.dart';

/// La partida: une las reglas (núcleo), lo que se ve (scene) y lo que se pulsa (controles).
/// No dibuja ni decide reglas; solo pone cada cosa en marcha en el orden correcto.
class Game implements GameActions, TogetherGame {
  Game({required this.quality, required this.controls, this.volume = 0.5}) {
    controls.keys.listen(_onKey);
    controls.taps.listen(_onTap);
  }

  final Quality quality;
  final Controls controls;

  /// Volumen general, 0..1.
  final double volume;
  final hud = HudModel();
  final events = EventBus();
  final scene = Scene();
  final camera = PerspectiveCamera(fovRadiansY: 55 * math.pi / 180, fovNear: 0.1, fovFar: 900);

  final player = Player();
  final follow = FollowCamera();
  final voxels = VoxelGrid();
  final furniture = FurnitureStore();
  final _steering = Steering();
  final _facing = Facing();
  late final WorldSim world;
  late final Story story;
  late final Adventure adventure;
  late final Builder builder;
  late final BuildMode build;
  late final Together together;
  late final Obstacle _space, _sight;
  late final AdventureView _worlds;
  late final WorldView _island;
  late final AvatarView _hero;
  late final BlobShadows? _shadows;
  late final Materials _materials;
  late final Saves _saves;
  late final Sound _sound = Sound(events);
  @override
  late final List<Prefab> prefabs;

  /// Todo lo que se dibuja, en orden de actualización.
  final _visuals = <Visual>[];
  final _ray = Ray();
  final _hit = RayHit()..liquids = false;
  bool _ready = false, _paused = false, _introSeen = false, _started = false;

  /// Vecino (Npc), mueble (Placed) o algo de la aventura (reto, gatito, personaje, reliquia) al alcance, o null.
  Object? _reachable;

  /// Quien lleva la charla en curso.
  late Talker _talker = story;
  Object? _place;

  /// Mueble donde está sentada y sitio al que vuelve al levantarse.
  ({int uid, Spot back})? _seated;
  Label? _nameTag;
  double _glance = 0;
  int _steps = 0;

  // ---------------------------------------------------------------- carga

  Future<void> load() async {
    try {
      final saved = await Saves.read();
      hud.look.value = saved.look;
      hud.wardrobe.value = saved.wardrobe;
      hud.muted.value = _sound.muted = saved.muted;
      hud.music.value = _sound.music = saved.music;
      _introSeen = saved.introSeen;
      await Scene.initializeStaticResources();
      hud.progress.value = 0.15;

      final (islandJson, prefabJson) = await (rootBundle.loadString('assets/world/island.json'), rootBundle.loadString('assets/world/prefabs.json')).wait;
      final island = Island.fromJson(jsonDecode(islandJson) as Map<String, Object?>);
      prefabs = Prefab.listFromJson(jsonDecode(prefabJson));
      world = WorldSim(island, events);
      story = Story(
        events,
        heroName: () => _ready ? _me.name : hud.look.value.name,
        groundY: island.groundY,
        flag: island.checkpoints[1].flag,
        nearestStar: world.nearestStar,
      );
      world.restoreStars(saved.stars);
      world.restorePlace(saved.place);
      voxels.load(saved.blocks);
      furniture.load(saved.furniture);
      story.load(saved.story);
      adventure = Adventure(
        events,
        villageY: island.groundY,
        floorAt: _floorOfLot,
        villageRespawn: () => world.respawn,
        starsDone: () => world.collected == world.starsTotal,
        zoneAt: island.zoneAt,
        people: story.neighbors,
        water: island.water,
      )..load(saved.adventure);
      _knowTwin();
      adventure.market.load(saved.market);
      hud.coins.value = adventure.market.purse;
      hud.owned.value = {...adventure.market.owned};
      _place = saved.place;
      player.water = voxels;
      _space = ObstacleSet([world, voxels, furniture, story, adventure]);
      // La cámara atraviesa los muebles: en una habitación llena no pararía de saltar.
      _sight = ObstacleSet([world, voxels, adventure]);

      final materials = _materials = Materials(quality);
      _visuals.add(_island = await WorldView.load(scene, world, quality, materials));
      hud.progress.value = 0.45;
      final blockView = await VoxelView.load(voxels, materials);
      final models = await FurnitureModels.load();
      final avatars = await AvatarModels.load(materials);
      hud.progress.value = 0.7;
      _hero = AvatarView(avatars, detail: quality.tier == QualityTier.low ? 0.75 : 1);
      await _hero.wear(hud.look.value);
      _shadows = quality.shadowResolution > 0 ? null : BlobShadows(materials, 1 + story.neighbors.length + maxPlayers);
      final people = await PeopleView.load(story, avatars, materials, quality, _facing, _shadows, 1);
      final furnitureView = FurnitureView(furniture, models, materials, player.pos);
      final crowd = ObstacleSet([story]);
      builder = Builder(world: world, voxels: voxels, furniture: furniture, people: crowd, player: player, events: events);
      together = Together(this, hud, builder, voxels, furniture);
      crowd.parts.add(together.peers);
      final preview = BuildPreview(builder.plan, blockView, models, materials);
      build = BuildMode(builder, preview, voxels, furniture, player, follow, controls, hud, camera);
      _worlds = await AdventureView.load(adventure, _island, materials, quality, _facing, events, avatars)
        ..hero = _hero;
      final mates = PeersView(together.peers, avatars, materials, quality, _facing, _shadows, 1 + story.neighbors.length, _worlds.gearFor, _worlds.mountFor);
      _visuals.addAll([_hero, blockView, furnitureView, people, _worlds, mates]);
      scene.addAll([_hero.node, blockView.node, furnitureView.node, people.node, _worlds.node, mates.node, preview.node, if (_shadows != null) _shadows.node]);
      hud.progress.value = 0.85;
      await _drawName();
      await materials.ready();
      _saves = Saves(_collect, () => hud.toasts.add('No se pudo guardar la partida.'));
      events.listen(_onEvent);
      builder.reset();
      hud.stars.value = (taken: world.collected, total: world.starsTotal);
      _setMood();
      _refreshStory();
      openCreator();
      _ready = true;
      hud.progress.value = 1;
      hud.loaded.value = true;
      final fountain = island.props['fountain']!.first;
      unawaited(_sound.load(Soundscape(island, Spot(fountain.x, fountain.y, fountain.z), math.Random()), volume: volume));
      unawaited(people.dress());
    } catch (e, stack) {
      debugPrint('No se pudo cargar: $e\n$stack');
      hud.error.value = '$e';
    }
  }

  SaveData _collect() => SaveData(
    look: hud.look.value,
    wardrobe: hud.wardrobe.value,
    blocks: together.blocks,
    furniture: together.furniture,
    story: story.serialize(),
    stars: world.starsTaken,
    place: {...?world.place as Map<String, Object>?, ...?adventure.place as Map<String, Object>?},
    adventure: adventure.serialize(),
    market: adventure.market.serialize(),
    introSeen: _introSeen,
    muted: hud.muted.value,
    music: hud.music.value,
  );

  /// Con quién se juega: su personaje o, cambiados los papeles, Stella.
  AvatarLook get _me => adventure.swapped ? adventure.stella.look : hud.look.value;

  /// Se viste a quien toca; en el creador, siempre al personaje propio.
  void _dressHero(AvatarLook look) {
    _hero.wear(look);
    _drawName();
  }

  void _knowTwin() => adventure.twin
    ..name = hud.look.value.name
    ..look = hud.look.value;

  /// Ropa nueva para quien juega ahora.
  void _change(AvatarLook look) {
    if (!adventure.swapped) return changeLook(look);
    adventure.stella.look = look;
    _hero.wear(look);
    _saves.touch();
  }

  /// Primer hueco libre sobre el césped de la parcela.
  double _floorOfLot(double x, double z) {
    var y = Lot.y.toDouble();
    while (y < Lot.y + 12 && voxels.valueAt(x.floor(), y.floor(), z.floor()) != 0) {
      y++;
    }
    return y;
  }

  /// Al perder el foco o cerrar.
  void suspend() {
    if (_ready) _saves.flush();
  }

  /// La aplicación deja de verse o vuelve.
  void setHidden(bool hidden) {
    _sound.asleep = hidden;
    if (hidden) suspend();
  }

  String get soundStatus => _sound.status;

  // ---------------------------------------------------------------- bucle

  /// Un frame. Sin reservar memoria en el camino normal.
  void tick(double elapsed) {
    if (!_ready) return;
    if (!hud.drawn.value) scheduleMicrotask(() => hud.drawn.value = true);
    final dt = math.min(elapsed, 0.1);
    controls.update(dt);
    together.update(dt);
    switch (hud.mode.value) {
      case GameMode.play:
        // Con más gente la isla sigue viva detrás del menú, pero nada le pasa a quien está en él.
        if (_paused && !together.active) return;
        _paused ? _placeHero(0) : _tickPlay(dt);
      case GameMode.intro:
        _tickIntro(dt);
      case GameMode.creator:
        _tickPose(dt, world.island.showcase);
      case GameMode.shop:
        _tickPose(dt, _stall!.counter);
    }
    _worlds
      ..worn = hud.mode.value != GameMode.creator && hud.mode.value != GameMode.shop
      ..hands = !build.active;
    if (adventure.heroEmote case final e?) {
      _hero.animator.playEmote(e);
      adventure.heroEmote = null;
    }
    _facing.look(camera.position, camera.target);
    for (var i = 0; i < _visuals.length; i++) {
      _visuals[i].update(dt);
    }
    _sound.update(dt, camera.position.x, camera.position.y, camera.position.z);
    if (_hero.animator.steps != _steps) {
      _steps = _hero.animator.steps;
      if (hud.mode.value == GameMode.play && !player.swimming) {
        events.emit(Footstep(adventure.surfaceUnder(player.pos) ?? surfaceUnder(player.pos, world.island, voxels)));
      }
    }
  }

  void _tickPlay(double dt) {
    final talking = hud.dialogue.value != null, cursor = build.usesCursor;
    follow.rotate(controls.lookX, controls.lookY);
    if (controls.zoom != 1) follow.zoom(controls.zoom);
    // Con el mando de la tele hay un solo botón: junto a alguien o a un mueble, usa; si no, salta.
    // En la batalla la bola manda, aunque se esté corriendo.
    final fight = adventure.battle, ball = fight?.target != null, aloft = adventure.flying;
    final use = !aloft && controls.jump && controls.oneButton && !cursor && (ball || !_steering.moving && hud.prompt.value != null);
    if (use) {
      interact();
      // Abrir la tienda deja de ser jugar: lo que queda de frame ya no toca.
      if (hud.mode.value != GameMode.play) return;
    }
    if (cursor && controls.jump) build.act();
    if (aloft && controls.jump && controls.oneButton && controls.right == 0 && controls.forward == 0) interact();
    final free = !talking && !cursor && !use && !aloft;
    _steering.update(
      dt,
      free ? controls.right : 0,
      free ? controls.forward : 0,
      cameraYaw: follow.yaw,
      run: controls.run,
      jump: free && controls.jump,
      oneButton: controls.oneButton,
      grounded: player.grounded,
    );
    if (!free) _steering.stop();
    if (_seated != null && (_steering.moving || _steering.command.jump)) _standUp();

    world.update(dt, player.pos);
    furniture.update(dt);
    story.update(dt, player.pos);
    adventure.update(dt, player);
    if (adventure.scene case final s? when !talking && !build.active) return _playScene(s);
    if (_seated case (:final uid, back: _)) {
      final seat = furniture.seat(uid, player.pos);
      seat == null ? _standUp() : player.teleport(seat.spot.x, seat.spot.y, seat.spot.z, seat.spot.yaw);
    } else if (adventure.flying) {
      _fly(dt, talking);
    } else {
      player.update(dt, _steering.command, _space, _onStep);
    }
    if (adventure.rescue(player, world.island.killY) case final r?) _rescue(r);
    if (adventure.takeCrossing() case final c?) travel(c.to);
    // El mando de la tele no tiene palanca de cámara: la vista sigue a quien camina.
    final escort = fight?.round == Round.escolta;
    follow.least = fight == null || escort || fight.round == Round.fin || build.active ? 0 : (adventure.here == null ? 7.2 : 8.4);
    _still = controls.lookX != 0 || controls.lookY != 0 ? 0 : _still + dt;
    if (adventure.ridden case final m? when adventure.flying) {
      if (_still > 0.6) follow.ease(m.yaw, 0.26, 2.6, dt);
    } else if (fight != null && !escort && fight.round != Round.fin && _still > 1.2 && !build.active) {
      // La vista busca al contrincante mientras nadie mueva la cámara.
      final d = fight.boss.pos;
      follow.ease(angleOf(d.x - player.pos.x, d.z - player.pos.z), -0.05, 1.8, dt);
    } else if (controls.oneButton && _steering.moving) {
      follow.trail(player.yaw, 1.5, dt);
    }
    _placeHero(dt);
    build.update(dt);
    follow.update(dt, build.usesCursor ? build.focus : _drawn, _sight);
    camera.position.setValues(follow.eye.x, follow.eye.y, follow.eye.z);
    camera.target.setValues(follow.focus.x, follow.focus.y, follow.focus.z);
    if (follow.shownDistance < 0.3) _lookOut();
    final shown = build.usesCursor || follow.shownDistance > 1.3;
    _hero.node.visible = shown;
    final tag = _nameTag;
    if (tag != null) {
      // En los duelos y volando taparía lo que hay que mirar.
      tag.node.visible = shown && !build.active && fight == null && adventure.ridden == null;
      tag.place(_drawn.x, _drawn.y + 2.62, _drawn.z, _facing);
    }
    if ((_glance -= dt) <= 0) {
      _glance = 0.1;
      _look();
    }
  }

  /// Vuela la montura. Mira qué hay debajo y delante para no atravesar nada.
  void _fly(double dt, bool talking) {
    final m = adventure.ridden!, floor = _groundBelow(m.pos.x, m.pos.y + 1, m.pos.z);
    final ahead = _groundBelow(m.pos.x + math.sin(m.yaw) * 7, m.pos.y + 14, m.pos.z + math.cos(m.yaw) * 7);
    adventure.fly(dt, player, talking ? 0 : controls.right, talking ? 0 : controls.forward, floor: floor, ahead: ahead);
  }

  /// Altura de lo primero que hay bajo un punto; si no hay nada, la del mar. [_solid] dice si se puede pisar.
  double _groundBelow(double x, double y, double z) {
    _ray.set(x, y, z, 0, -1, 0);
    _hit.reset(140);
    _space.raycast(_ray, _hit);
    _solid = _hit.found && y - _hit.distance > adventure.water + 0.2;
    return _hit.found ? math.max(y - _hit.distance, adventure.water) : (y - 140 > adventure.water ? y - 140 : adventure.water);
  }

  bool _solid = false;

  void _dismount() {
    _groundBelow(player.pos.x, player.pos.y + 0.5, player.pos.z);
    adventure.dismount(player, solid: _solid);
  }

  /// En primera persona el ojo y el foco casi coinciden: el punto de mira se aleja para que la dirección sea exacta.
  void _lookOut() {
    final c = math.cos(follow.pitch);
    camera.target.setValues(
      follow.eye.x + math.sin(follow.yaw) * c * 4,
      follow.eye.y - math.sin(follow.pitch) * 4,
      follow.eye.z + math.cos(follow.yaw) * c * 4,
    );
  }

  /// Segundos sin mover la cámara a mano.
  double _still = 0;

  /// Dónde se dibuja: la última posición simulada más lo que falta hasta este instante.
  final _drawn = Pos();
  void _placeHero(double dt) {
    final p = player.pos, v = player.vel, t = player.pending, seated = _seated != null || _riding;
    _drawn.set(p.x + v.x * t, player.grounded ? p.y : p.y + v.y * t, p.z + v.z * t);
    adventure.carry(_drawn, player, dt);
    _hero.place(_drawn.x, _drawn.y, _drawn.z, player.yaw);
    _hero.animator.setMotion(seated ? 0 : player.speed, grounded: seated || player.grounded, vy: seated ? 0 : v.y, swimming: !seated && player.swimming);
    final shadows = _shadows;
    if (shadows == null) return;
    _ray.set(p.x, p.y + 0.3, p.z, 0, -1, 0);
    _hit.reset(9);
    _sight.raycast(_ray, _hit);
    _hit.found && !seated ? shadows.cast(0, _drawn.x, p.y + 0.3 - _hit.distance, _drawn.z, _hit.distance - 0.3) : shadows.hide(0);
  }

  /// Lo que no hace falta mirar en cada frame: qué hay al alcance, la flecha y las misiones.
  void _look() {
    final talking = hud.dialogue.value != null;
    hud.battle.value = adventure.battle?.hud;
    hud.game.value = adventure.game?.hud;
    _reachable = talking ? null : _findReachable();
    hud.prompt.value = talking || build.usesCursor ? null : _promptText();
    final goal = talking || build.active
        ? null
        : switch (adventure.game) {
            final Ride r => r.next?.at,
            null => adventure.quest == null ? story.waypoint(player.pos) : adventure.waypoint(player.pos),
            _ => null,
          };
    Waypoint? way;
    if (goal != null) {
      final d = goal.flatDistance(player.pos.x, player.pos.z);
      if (d > 4) way = Waypoint(-angleDelta(follow.yaw, math.atan2(goal.x - player.pos.x, goal.z - player.pos.z)), d.round());
    }
    hud.waypoint.value = way;
    _refreshStory();
    // Lo que haya que contar espera a tener los pies en el suelo.
    if (!talking && !build.active && player.grounded) {
      if (adventure.takeNews() case final news?) _showTalk(news, adventure);
    }
  }

  Object? _findReachable() {
    final usable = furniture.nearestUsable(player.pos, player.yaw);
    if (build.active) return usable;
    if (adventure.battle case final b?) return b.target;
    if (adventure.game case final g?) return g is Ride ? g : null;
    final a = adventure.nearest(player.pos);
    // Un gatito en casa no tapa la puerta ni la cama.
    if (a != null && !(a is KittenState && a.friend && usable != null)) return a;
    return story.nearest(player.pos) ?? usable;
  }

  String? _promptText() {
    if (_seated != null) return 'Levantarte';
    return switch (_reachable) {
      final Npc n => adventure.mustCall(n) ? adventure.prompt(n) : 'Hablar con ${n.name}',
      Placed(:final def, :final on) => switch (def.action!) {
        FurnitureAction.door => on ? 'Cerrar puerta' : 'Abrir puerta',
        FurnitureAction.sit => 'Sentarte · ${def.label}',
        FurnitureAction.lie => 'Acostarte · ${def.label}',
        FurnitureAction.play => 'Tocar · ${def.label}',
        FurnitureAction.toggle => 'Usar · ${def.label}',
      },
      _ => adventure.prompt(_reachable),
    };
  }

  List<QuestView>? _storyQuests, _adventureQuests;

  void _refreshStory() {
    hud
      ..quest.value = adventure.quest ?? story.quest
      ..adventure.value = adventure.hud;
    if (!identical(_storyQuests, story.quests) || !identical(_adventureQuests, adventure.quests)) {
      hud.quests.value = [...(_adventureQuests = adventure.quests), ...(_storyQuests = story.quests)];
      _refreshAdventure();
    }
    if (hud.unlocked.value.length != story.unlocked.length) hud.unlocked.value = {...story.unlocked};
    var lit = 0;
    for (var b = 0; b < ArchLights.bands; b++) {
      if (story.archLit(b)) lit |= 1 << b;
    }
    _island.arch.light(lit);
  }

  /// Álbum y viajes: solo cambian con la misión, al elegir compañía o al cambiar de mundo.
  void _refreshAdventure() {
    if (adventure.chapter != Chapter.mundos) return;
    _refreshGear();
    hud.album.value = [
      for (final c in adventure.cats) (kitten: c.kitten, friend: c.friend, seen: c.friend || c.found > 0, beside: c.mode == KittenMode.contigo),
    ];
    hud.trips.value = [
      (id: null, name: 'El pueblo', wins: 0, here: adventure.here == null),
      for (final l in adventure.atlas.lands)
        if (l.visited) (id: l.def.id, name: l.def.name, wins: l.wins, here: adventure.here == l),
    ];
    hud.mounts.value = [
      for (final b in adventure.beasts)
        (
          id: b.foe.id,
          name: b.foe.id == BossId.malva ? 'La escoba de Malva' : b.foe.name,
          power: b.foe.saddle.power,
          friend: b.friend,
          home: adventure.landOf(b.foe.id)?.def.name ?? 'El pueblo',
          riding: identical(b, adventure.riding),
        ),
    ];
  }

  void _refreshGear() => hud.gear.value = (sword: adventure.sword, any: adventure.sword || adventure.shield || adventure.armor, shown: adventure.gearShown);

  /// Música y vecinos según el capítulo.
  void _setMood() {
    final c = adventure.chapter;
    story
      ..festival = adventure.celebrating
      ..victory = adventure.siege.step == SiegeStep.princesa || adventure.free
      ..gloom = c == Chapter.mundos && !adventure.free;
    _island.crowded = c == Chapter.mundos;
    _sound.mood = _scene != null
        ? Mood.escena
        : adventure.battle != null
        ? Mood.batalla
        : adventure.celebrating || adventure.game != null
        ? Mood.fiesta
        : (adventure.here == null ? Mood.pueblo : Mood.mundos);
  }

  // ---------------------------------------------------------------- sucesos

  void _onStep(PlayerEvent e) {
    final cue = switch (e) {
      PlayerEvent.jump => Cue.jump,
      PlayerEvent.land => Cue.land,
      PlayerEvent.bounce => Cue.bounce,
      PlayerEvent.splash => Cue.splash,
      PlayerEvent.none => null,
    };
    if (cue != null) events.emit(Moment(cue));
  }

  void _rescue(Rescue r) {
    _moveTo(r.to);
    events.emit(Moment(r.cue));
    if (r.say case final say?) hud.toasts.add(say);
  }

  void _moveTo(Spot s) {
    player.teleport(s.x, s.y, s.z, s.yaw);
    follow.reset(player.pos, player.yaw);
    _steering.stop();
  }

  void _onEvent(GameEvent e) {
    switch (e) {
      case StarTaken(collected: final taken, :final total):
        hud.stars.value = (taken: taken, total: total);
        if (taken == total) hud.toasts.add('¡Encontraste todas las estrellas!');
      case CheckpointReached(:final label) || ZoneEntered(:final label):
        if (label.isNotEmpty) hud.toasts.add(label);
      case QuestDone(:final title):
        hud.toasts.add('¡Misión cumplida! $title');
      case FurnitureUnlocked(furniture: final id):
        hud.toasts.add('Nuevo mueble: ${furnitureById[id]?.label ?? id}');
      case HomeChanged():
        build.changed();
        adventure.homeChanged();
      case ChapterBegan(:final chapter):
        if (chapter == Chapter.fiesta) hud.toasts.add('¡El pueblo celebra! Corre a la plaza.');
        _setMood();
        _refreshAdventure();
      case WorldEntered(:final name):
        hud.toasts.add(name);
        _setMood();
        _refreshAdventure();
      case WorldSaved(:final name):
        hud.toasts.add('¡Salvaste $name!');
        _setMood();
      case PortalOpened(:final name):
        hud.toasts.add('¡Se encendió el portal de $name!');
      case GearChanged():
        _refreshGear();
      case MoodChanged():
        _setMood();
        _mount();
      case RideChanged():
        _mount();
        _refreshAdventure();
      case BeastJoined(:final name):
        hud.toasts.add('¡$name está de tu parte!');
        _refreshAdventure();
      case Blow():
        _showBlow(e);
      case RolesChanged():
        _dressHero(_me);
        hud.toasts.add('Juegas con ${_me.name}');
      case SparkTaken(:final taken, :final total):
        // El marcador ya las cuenta; solo se avisa de la última.
        if (taken == total) hud.toasts.add('¡Todas las chispas!');
      case CoinsEarned(:final count, :final purse, :final at):
        hud.coins.value = purse;
        if (at == null) {
          hud.toasts.add(count == 1 ? '+1 moneda' : '+$count monedas');
        } else if (purse == 1 && adventure.market.owned.isEmpty) {
          hud.toasts.add('¡Una moneda! Don Caracol las cambia por ropa.');
        }
      case PackBought(:final label, :final purse):
        hud.coins.value = purse;
        hud.owned.value = {...adventure.market.owned};
        hud.toasts.add('¡$label! Ya está en tu armario.');
      case RunFlag():
        hud.toasts.add('¡Bandera!');
      case ChallengeWon(:final run):
        hud.toasts.add('¡${run.def.name} superado!');
      case Notice(:final text):
        hud.toasts.add(text);
      case KittenJoined():
        _refreshAdventure();
      case StoryFinale() || FurnitureUsed() || Moment() || Footstep() || Sparkle():
        break;
    }
    if (e is! Moment && e is! Footstep && e is! Sparkle && e is! Blow) _saves.touch();
  }

  /// A lomos de alguien: con la cámara más lejos.
  bool _riding = false;
  void _mount() {
    final s = adventure.saddle, on = s != null;
    if (_riding == on) return;
    _riding = on;
    if (on) setBuilding(false);
    _hero.animator.setPosture(on ? Posture.sit : Posture.none);
    follow
      ..hold = s?.view
      ..reset(player.pos, on ? adventure.ridden!.yaw : player.yaw);
    _steering.stop();
  }

  int _blows = 0;

  /// Un número que salta de donde se dio el golpe.
  void _showBlow(Blow e) {
    final f = _facing, dx = e.at.x - f.eye.x, dy = e.at.y - f.eye.y, dz = e.at.z - f.eye.z;
    final along = dx * f.forward.x + dy * f.forward.y + dz * f.forward.z, half = math.tan(camera.fovRadiansY / 2) * math.max(1, along);
    final u = (dx * f.right.x + dy * f.right.y + dz * f.right.z) / (half * _screen.width / _screen.height),
        v = (dx * f.up.x + dy * f.up.y + dz * f.up.z) / half;
    // Si queda fuera de la vista, en el borde de arriba: siempre se ve cuánto se quitó.
    final seen = along > 0.5;
    hud.blows.value = [
      ...hud.blows.value.skip(math.max(0, hud.blows.value.length - 4)),
      (id: _blows++, amount: e.amount, lucky: e.lucky, x: seen ? u.clamp(-0.85, 0.85) : 0.0, y: seen ? (-v).clamp(-0.6, 0.6) : -0.4),
    ];
  }

  void _onKey(PlayKey k) {
    if (hud.mode.value != GameMode.play) return;
    switch (k) {
      case PlayKey.act:
        interact();
      case PlayKey.build:
        setBuilding(!build.active);
      case PlayKey.rotate when build.active:
        rotatePiece();
      case PlayKey.undo when build.active:
        undo();
      case PlayKey.place when build.active:
        build.act();
      case PlayKey.remove when build.active:
        build.act(remove: true);
      default:
    }
  }

  void _onTap((Offset, bool) tap) {
    if (!controls.playing) return;
    if (build.active) return build.actAt(tap.$1.dx, tap.$1.dy, remove: tap.$2);
    // Con el dedo hay un botón: un toque suelto suele ser para mirar.
    if (controls.mode.value == InputMode.keyboard) swing();
  }

  // ---------------------------------------------------------------- modos

  /// Los mandos mueven al personaje solo si se juega y no hay nada encima.
  void _syncControls() {
    controls.playing = hud.mode.value == GameMode.play && !_paused && hud.dialogue.value == null;
    _steering.stop();
  }

  void _setMode(GameMode m) {
    hud.mode.value = m;
    _paused = false;
    _nameTag?.node.visible = false;
    hud.waypoint.value = null;
    hud.prompt.value = null;
    _syncControls();
  }

  double _previewYaw = 0;
  Rect _free = Rect.zero;
  Size _screen = const Size(16, 9);

  @override
  void openCreator() {
    _standUp();
    setBuilding(false);
    if (_ready && adventure.swapped) _dressHero(hud.look.value);
    _previewYaw = 0;
    _hero.node.visible = true;
    _hero.animator.setMotion(0, grounded: true, vy: 0);
    _setMode(GameMode.creator);
  }

  /// Quien juega posa en [s], de cara a la cámara: en el creador o delante de una tienda.
  void _tickPose(double dt, Spot s) {
    world.update(dt, null);
    story.update(dt, null);
    adventure.update(dt, null);
    final half = math.tan(camera.fovRadiansY / 2), h = _screen.height;
    _hero.place(s.x, s.y, s.z, s.yaw + _previewYaw);
    _shadows?.cast(0, s.x, s.y, s.z, 0);
    // Encuadra al personaje dentro del hueco que deja el panel, corriendo la cámara de lado.
    final free = _free.isEmpty ? Offset.zero & _screen : _free;
    final d = math.max(1.45 / half * h / free.height, 1.2 / half * h / free.width);
    final cx = (free.center.dx - _screen.width / 2) / (h / 2) * half * d, cy = (free.center.dy - h / 2) / (h / 2) * half * d;
    final sin = math.sin(s.yaw), cos = math.cos(s.yaw), ox = s.x - cos * cx, oz = s.z + sin * cx;
    camera.position.setValues(ox + sin * d, s.y + 1.45 + cy, oz + cos * d);
    camera.target.setValues(ox, s.y + 1.1 + cy, oz);
  }

  /// Tienda en la que se está, o null.
  Stall? _stall;

  void _openShop(Stall s) {
    _stall = s;
    _previewYaw = 0;
    player.teleport(s.counter.x, s.counter.y, s.counter.z, s.counter.yaw);
    _hero.node.visible = true;
    _hero.animator.setMotion(0, grounded: true, vy: 0);
    hud.shop.value = (hello: s.hello, packs: adventure.market.shelf(s.world), trying: null);
    events.emit(const Moment(Cue.talk));
    _setMode(GameMode.shop);
  }

  @override
  void tryOn(Pack pack) {
    final shelf = hud.shop.value;
    if (shelf == null || shelf.trying == pack) return;
    hud.shop.value = (hello: shelf.hello, packs: shelf.packs, trying: pack);
    _hero.wear(_me.dressed(pack.look));
  }

  @override
  void buyPack() {
    final pack = hud.shop.value?.trying;
    if (pack == null || !adventure.market.buy(pack)) return;
    _change(_me.dressed(pack.look));
    _hero.animator.playEmote(Emote.spin);
    final p = player.pos;
    events.emit(Sparkle(Spot(p.x, p.y + 1.3, p.z), 30, 3.2));
  }

  @override
  void wearPack() {
    final pack = hud.shop.value?.trying;
    if (pack != null && adventure.market.owned.contains(pack.id)) _change(_me.dressed(pack.look));
    closeShop();
  }

  @override
  void closeShop() {
    if (_stall == null) return;
    _stall = null;
    hud.shop.value = null;
    // Lo que solo se probó se queda en la tienda.
    _hero.wear(_me);
    follow.reset(player.pos, player.yaw);
    _setMode(GameMode.play);
  }

  @override
  void play() {
    if (!_started) {
      final s = adventure.restorePlace(_place) ?? world.respawn;
      player.teleport(s.x, s.y, s.z, s.yaw);
    }
    _started = true;
    follow.reset(player.pos, player.yaw);
    _setMode(GameMode.play);
    if (adventure.swapped) _dressHero(_me);
    if (!_introSeen) replayIntro();
  }

  /// Tomas que se están viendo: la introducción o una escena de la aventura ([_scene]).
  List<IntroShot> _shots = introShots;
  StoryScene? _scene;
  int _shot = 0;
  double _shotTime = 0;

  void _playScene(StoryScene s) {
    adventure.scene = null;
    if (adventure.heroSpot(s) case final to?) _moveTo(to);
    _startShots(adventure.shots(s), s);
  }

  @override
  void replayIntro() => _startShots(introShots, null);

  void _startShots(List<IntroShot> shots, StoryScene? scene) {
    _shots = shots;
    _scene = scene;
    _setMood();
    _standUp();
    setBuilding(false);
    _setMode(GameMode.intro);
    _hero.node.visible = true;
    _placeHero(0);
    _playShot(0);
  }

  void _playShot(int i) {
    if (i >= _shots.length) return skipIntro();
    _shot = i;
    _shotTime = 0;
    hud.intro.value = IntroCard(_shots[i].title, _shots[i].text, i, _shots.length);
    if (_scene case final s?) adventure.showShot(s, i);
  }

  @override
  void nextIntro() => _playShot(_shot + 1);

  @override
  void skipIntro() {
    if (_scene case final s?) {
      _scene = null;
      adventure.endScene(s);
      _setMood();
      if (s == StoryScene.alba) story.regroup();
      _refreshAdventure();
    } else {
      _introSeen = true;
    }
    _saves.touch();
    hud.intro.value = null;
    follow.reset(player.pos, player.yaw);
    _setMode(GameMode.play);
  }

  void _tickIntro(double dt) {
    final s = _shots[_shot];
    // Al acabar el vuelo la cámara espera: quien lee marca el ritmo.
    _shotTime = math.min(s.seconds, _shotTime + dt);
    final t = _shotTime / s.seconds, k = t * t * (3 - 2 * t);
    world.update(dt, null);
    story.update(dt, null);
    furniture.update(dt);
    adventure.update(dt, null);
    if (_scene case final scene?) adventure.perform(scene, _shot, t);
    camera.position.setValues(lerp(s.from.x, s.to.x, k), lerp(s.from.y, s.to.y, k), lerp(s.from.z, s.to.z, k));
    camera.target.setValues(lerp(s.lookFrom.x, s.lookTo.x, k), lerp(s.lookFrom.y, s.lookTo.y, k), lerp(s.lookFrom.z, s.lookTo.z, k));
  }

  // ---------------------------------------------------------------- lo que pide la interfaz

  @override
  void changeLook(AvatarLook look) {
    final renamed = look.name != hud.look.value.name;
    hud.look.value = look;
    _knowTwin();
    _hero.wear(look);
    if (renamed) _drawName();
    _saves.touch();
  }

  @override
  void changeWardrobe(List<AvatarLook> looks) {
    hud.wardrobe.value = looks;
    _saves.touch();
  }

  String get _shownName => hud.mode.value == GameMode.creator ? hud.look.value.name : _me.name;
  Future<void> _drawName() async {
    final name = _shownName, tag = await Label.text(_materials, name);
    if (name != _shownName) return;
    _nameTag?.node.detach();
    scene.add((_nameTag = tag).node..visible = false);
  }

  @override
  void turnPreview(double delta) => _previewYaw += delta;
  @override
  void setPreviewArea(Rect free, Size screen) {
    _free = free;
    _screen = screen;
  }

  @override
  void emote(Emote e) {
    _hero.animator.playEmote(e);
    together.act(Act.values[e.index]);
  }

  @override
  void setPaused(bool paused) {
    if (_paused == paused) return;
    _paused = paused;
    _syncControls();
  }

  @override
  void interact() {
    if (hud.mode.value != GameMode.play || _paused || hud.dialogue.value != null) return;
    if (_seated != null) return _standUp();
    _look();
    switch (_reachable) {
      case final Ride r:
        r.landed = true;
      case final Beast b when identical(b, adventure.riding):
        _dismount();
      case final Npc n when adventure.mustCall(n):
        _showTalk(adventure.talk(n), adventure);
        _refreshAdventure();
      case Npc(:final id):
        _showTalk(story.talk(id), story);
      case final Stall s:
        _openShop(s);
      case Ember() || Battle():
        swing();
      case Placed(:final uid, :final def):
        final p = player.pos, seat = furniture.seat(uid, p);
        if (seat != null) {
          _seated = (uid: uid, back: Spot(p.x, p.y, p.z, player.yaw));
          player.teleport(seat.spot.x, seat.spot.y, seat.spot.z, seat.spot.yaw);
          _hero.animator.setPosture(seat.lying ? Posture.lie : Posture.sit);
          // De frente: detrás de una silla suele haber una pared.
          follow.yaw = seat.spot.yaw + math.pi - 0.5;
        } else {
          furniture.toggle(uid, p);
          if (furniture.items[uid] case final item?) together.turned(item);
          events.emit(
            Moment(switch (def.action) {
              FurnitureAction.play => Cue.piano,
              FurnitureAction.door => Cue.door,
              _ => Cue.click,
            }),
          );
        }
        events.emit(FurnitureUsed(def.id));
      case final Object a:
        _showTalk(adventure.talk(a), adventure);
        _refreshAdventure();
      case null:
        // Construyendo con el mando, X también pone: hay mandos sin gatillos.
        return build.active && controls.mode.value == InputMode.gamepad ? build.act() : swing();
    }
    _glance = 0;
  }

  /// Un tajo al aire, si lleva la espada a la vista.
  @override
  void swing() {
    if (hud.mode.value != GameMode.play || _paused || build.active || adventure.game != null || adventure.riding != null) return;
    if (!adventure.sword || !adventure.gearShown || !_hero.animator.slash()) return;
    together.act(Act.slash);
    // Se gira hacia la bola o hacia el jefe, si lo tiene a mano.
    if (adventure.battle case final b?) {
      final to = b.near?.pos ?? (b.close ? b.boss.pos : null);
      if (to != null) player.yaw = angleOf(to.x - player.pos.x, to.z - player.pos.z);
      b.strike();
    }
    final p = player.pos;
    events
      ..emit(const Moment(Cue.slash))
      ..emit(Sparkle(Spot(p.x + math.sin(player.yaw) * 1.1, p.y + 1.1, p.z + math.cos(player.yaw) * 1.1), adventure.blessed ? 9 : 4, 1.8));
  }

  @override
  void showGear(bool on) {
    adventure.gearShown = on;
    _refreshGear();
    _saves.touch();
  }

  /// Se levanta de un mueble o se baja de una montura.
  void _standUp() {
    if (_ready) adventure.unseat(player);
    if (_seated case (uid: _, :final back)) {
      player.teleport(back.x, back.y, back.z, back.yaw);
      _hero.animator.setPosture(Posture.none);
      _seated = null;
    }
  }

  void _showTalk(DialogueNode? node, Talker who) {
    _talker = who;
    hud.dialogue.value = node;
    hud.prompt.value = null;
    if (node != null) events.emit(const Moment(Cue.talk));
    _syncControls();
    _refreshStory();
    _saves.touch();
  }

  @override
  void answer(int option) {
    _showTalk(_talker.answer(option), _talker);
    if (_talker != adventure) return;
    _refreshAdventure();
    if (adventure.takeWish() case final b?) ride(b.foe.id);
    if (adventure.takeHeading() case final yaw?) {
      player.teleport(player.pos.x, player.pos.y, player.pos.z, yaw);
      follow.yaw = yaw;
    }
  }

  @override
  void pickKitten(KittenId? id) {
    adventure.pick(id);
    _refreshAdventure();
    _saves.touch();
  }

  /// Llama a una montura y se sube.
  @override
  void ride(BossId id) {
    setBuilding(false);
    _standUp();
    if (!adventure.ride(adventure.beast(id), player)) return;
    follow.reset(player.pos, player.yaw);
    _glance = 0;
  }

  @override
  void travel(WorldId? id) {
    _standUp();
    setBuilding(false);
    _moveTo(adventure.travel(id));
    hud.flash.value++;
    events.emit(const Moment(Cue.portal));
    _setMood();
    _refreshAdventure();
    _saves.touch();
  }

  @override
  void setMuted(bool muted) {
    hud.muted.value = _sound.muted = muted;
    _saves.touch();
  }

  @override
  void setMusic(bool on) {
    hud.music.value = _sound.music = on;
    _saves.touch();
  }

  @override
  void click() => events.emit(const Moment(Cue.click));

  @override
  void setBuilding(bool on) {
    if (on && (hud.mode.value != GameMode.play || hud.dialogue.value != null || adventure.battle != null || adventure.game != null || adventure.flying)) return;
    if (on && !together.canBuild) return hud.toasts.add('En esta isla las visitas solo miran');
    if (on) _standUp();
    build.set(on: on);
    _glance = 0;
  }

  @override
  void pickTool(Tool tool) {
    builder.tool = tool;
    if (!build.active) return setBuilding(true);
    build.sync();
  }

  @override
  void rotatePiece() => builder.rotate();
  @override
  void undo() {
    _standUp();
    builder.undo();
  }

  @override
  void placePrefab(String id) {
    if (together.visiting) return;
    final p = prefabs.firstWhere((p) => p.id == id);
    _leaveLot();
    // A pie: lo primero que apetece es entrar a verla.
    setBuilding(false);
    builder.place(p);
    hud.toasts.add('¡${p.label} lista! Entra y decórala a tu gusto.');
  }

  @override
  void clearLot() {
    if (together.visiting) return;
    _leaveLot();
    builder.clearLot();
    build.recenter();
  }

  /// Saca al personaje a la entrada antes de cambiar toda la parcela.
  void _leaveLot() {
    _standUp();
    if (!Lot.contains(player.pos.x, player.pos.z)) return;
    player.teleport(Lot.x1 - 1.5, Lot.y + 0.02, -2, -math.pi / 2);
    follow.reset(player.pos, player.yaw);
  }

  @override
  void turnView() => build.turnView();

  // ---------------------------------------------------------------- jugar juntos

  @override
  bool get canPlayTogether => lanAvailable;
  @override
  void searchIslands(bool on) => together.search(on: on);
  @override
  void openIsland() => together.open();
  @override
  void joinIsland(String key) => together.join(key);
  @override
  void leaveIsland() => together.leave();
  @override
  void expel(int mate) => together.expel(mate);
  @override
  void letBuild(bool on) => together.letBuild(on: on);

  @override
  void goTo(int mate) {
    final p = together.peers[mate];
    if (p == null || !p.placed) return;
    if (adventure.battle != null || adventure.game != null) return hud.toasts.add('Primero termina lo que estás haciendo');
    final w = p.now.world;
    if (w != null && !adventure.atlas.land(w).visited) return hud.toasts.add('${p.look.name} está en un mundo que todavía no conoces');
    _standUp();
    setBuilding(false);
    if (adventure.here?.def.id != w) travel(w);
    _moveTo(_beside(p.now));
    events.emit(const Moment(Cue.portal));
  }

  /// Un sitio libre y con suelo a un paso de alguien, mirándole; si no lo hay, el suyo.
  Spot _beside(Pose p) {
    final box = Box(), solids = <Solid>[];
    for (var i = 0; i < 8; i++) {
      final a = p.yaw + 0.6 + i * math.pi / 4, x = p.x + math.sin(a) * 1.4, z = p.z + math.cos(a) * 1.4;
      box.set(x - 0.4, p.y + 0.55, z - 0.4, x + 0.4, p.y + 2, z + 0.4);
      solids.clear();
      _space.collect(box, solids);
      if (solids.any((s) => s.overlaps(box))) continue;
      _ray.set(x, p.y + 0.6, z, 0, -1, 0);
      _hit.reset(1.6);
      _space.raycast(_ray, _hit);
      if (_hit.found) return Spot(x, p.y + 0.62 - _hit.distance, z, a + math.pi);
    }
    return Spot(p.x, p.y, p.z, p.yaw);
  }

  @override
  AvatarLook get me => _me;

  @override
  void pose(Pose out) {
    final p = player.pos, playing = hud.mode.value == GameMode.play, posture = _hero.animator.posture, still = !playing || _paused;
    final here = adventure.here?.def.id;
    out
      ..x = p.x
      ..y = p.y
      ..z = p.z
      ..yaw = player.yaw
      ..speed = still || posture != Posture.none ? 0 : player.speed
      ..vy = still ? 0 : player.vel.y
      ..flags =
          (still || player.grounded ? Pose.grounded : 0) |
          (player.swimming ? Pose.swimming : 0) |
          (posture == Posture.sit ? Pose.sitting : 0) |
          (posture == Posture.lie ? Pose.lying : 0) |
          (build.active ? Pose.building : 0) |
          (still ? Pose.away : 0)
      ..gear = adventure.gear
      ..place = here == null ? 0 : here.index + 1;
  }

  @override
  void beforeSwap() {
    _standUp();
    setBuilding(false);
    if (hud.dialogue.value != null) _showTalk(null, _talker);
  }

  @override
  void meet(Peer? p) {
    if (!_started || adventure.battle != null || adventure.game != null) return;
    // De vuelta en casa solo hace falta salir de donde ahora puede haber una pared.
    if (p != null) return goTo(p.id);
    if (adventure.here == null) _moveTo(world.respawn);
  }

  @override
  void say(String text, {Cue? cue}) {
    hud.toasts.add(text);
    if (cue != null) events.emit(Moment(cue));
  }

  @override
  void used(Placed item) {
    if (Spot(item.x, item.y, item.z).flatDistance(player.pos.x, player.pos.z) > 14) return;
    events.emit(
      Moment(switch (item.def.action) {
        FurnitureAction.play => Cue.piano,
        FurnitureAction.door => Cue.door,
        _ => Cue.click,
      }),
    );
  }

  @override
  void stopBuilding() => setBuilding(false);
  @override
  void save() => _saves.touch();
}
