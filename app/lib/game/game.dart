import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import '../scene/avatar/avatar_models.dart';
import '../scene/avatar/avatar_view.dart';
import '../scene/build/build_preview.dart';
import '../scene/discs.dart';
import '../scene/furniture/furniture_models.dart';
import '../scene/furniture/furniture_view.dart';
import '../scene/labels.dart';
import '../scene/materials.dart';
import '../scene/people/people_view.dart';
import '../scene/quality.dart';
import '../scene/visual.dart';
import '../scene/voxel/voxel_view.dart';
import '../scene/world/arch_lights.dart';
import '../scene/world/world_view.dart';
import 'build_mode.dart';
import 'controls.dart';
import 'hud.dart';
import 'saves.dart';
import 'sound.dart';

/// La partida: une las reglas (núcleo), lo que se ve (scene) y lo que se pulsa (controles).
/// No dibuja ni decide reglas; solo pone cada cosa en marcha en el orden correcto.
class Game implements GameActions {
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
  late final Builder builder;
  late final BuildMode build;
  late final Obstacle _space, _sight;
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
  final _hit = RayHit();
  bool _ready = false, _paused = false, _introSeen = false, _started = false;

  /// Vecino (Npc) o mueble (Placed) al alcance, o null.
  Object? _reachable;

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
      story = Story(events, heroName: () => hud.look.value.name, groundY: island.groundY, flag: island.checkpoints[1].flag, nearestStar: world.nearestStar);
      world.restoreStars(saved.stars);
      world.restorePlace(saved.place);
      voxels.load(saved.blocks);
      furniture.load(saved.furniture);
      story.load(saved.story);
      _space = ObstacleSet([world, voxels, furniture, story]);
      // La cámara atraviesa los muebles: en una habitación llena no pararía de saltar.
      _sight = ObstacleSet([world, voxels]);

      final materials = _materials = Materials(quality);
      _visuals.add(_island = await WorldView.load(scene, world, quality, materials));
      hud.progress.value = 0.45;
      final blockView = await VoxelView.load(voxels, materials);
      final models = await FurnitureModels.load();
      final avatars = await AvatarModels.load(materials);
      hud.progress.value = 0.7;
      _hero = AvatarView(avatars, detail: quality.tier == QualityTier.low ? 0.75 : 1);
      await _hero.wear(hud.look.value);
      _shadows = quality.shadowResolution > 0 ? null : BlobShadows(materials, 1 + story.neighbors.length);
      final people = await PeopleView.load(story, avatars, materials, quality, _facing, _shadows, 1);
      final furnitureView = FurnitureView(furniture, models, materials, player.pos);
      builder = Builder(world: world, voxels: voxels, furniture: furniture, people: story, player: player, events: events);
      final preview = BuildPreview(builder.plan, blockView, models, materials);
      build = BuildMode(builder, preview, voxels, furniture, player, follow, controls, hud, camera);
      _visuals.addAll([_hero, blockView, furnitureView, people]);
      scene.addAll([_hero.node, blockView.node, furnitureView.node, people.node, preview.node, if (_shadows != null) _shadows.node]);
      hud.progress.value = 0.85;
      await _drawName();
      await materials.ready();
      _saves = Saves(_collect, () => hud.toasts.add('No se pudo guardar la partida.'));
      events.listen(_onEvent);
      builder.reset();
      hud.stars.value = (taken: world.collected, total: world.starsTotal);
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
    blocks: voxels.serialize(),
    furniture: furniture.serialize(),
    story: story.serialize(),
    stars: world.starsTaken,
    place: world.place,
    introSeen: _introSeen,
    muted: hud.muted.value,
    music: hud.music.value,
  );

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
    switch (hud.mode.value) {
      case GameMode.play:
        if (_paused) return;
        _tickPlay(dt);
      case GameMode.intro:
        _tickIntro(dt);
      case GameMode.creator:
        _tickCreator(dt);
    }
    _facing.look(camera.position, camera.target);
    for (var i = 0; i < _visuals.length; i++) {
      _visuals[i].update(dt);
    }
    _sound.update(dt, camera.position.x, camera.position.y, camera.position.z);
    if (_hero.animator.steps != _steps) {
      _steps = _hero.animator.steps;
      if (hud.mode.value == GameMode.play) events.emit(Footstep(surfaceUnder(player.pos, world.island, voxels)));
    }
  }

  void _tickPlay(double dt) {
    final talking = hud.dialogue.value != null, cursor = build.usesCursor;
    follow.rotate(controls.lookX, controls.lookY);
    if (controls.zoom != 1) follow.zoom(controls.zoom);
    // Con el mando de la tele hay un solo botón: junto a alguien o a un mueble, usa; si no, salta.
    final use = controls.jump && controls.oneButton && !cursor && !_steering.moving && hud.prompt.value != null;
    if (use) interact();
    if (cursor && controls.jump) build.act();
    final free = !talking && !cursor && !use;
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
    if (_seated case (:final uid, back: _)) {
      final seat = furniture.seat(uid, player.pos);
      seat == null ? _standUp() : player.teleport(seat.spot.x, seat.spot.y, seat.spot.z, seat.spot.yaw);
    } else {
      player.update(dt, _steering.command, _space, _onStep);
    }
    if (player.pos.y < world.island.killY) _fellIntoWater();
    // El mando de la tele no tiene palanca de cámara: la vista sigue a quien camina.
    if (controls.oneButton && _steering.moving) follow.trail(player.yaw, 1.5, dt);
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
      tag.node.visible = shown && !build.active;
      tag.place(_drawn.x, _drawn.y + 2.62, _drawn.z, _facing);
    }
    if ((_glance -= dt) <= 0) {
      _glance = 0.1;
      _look();
    }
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

  /// Dónde se dibuja: la última posición simulada más lo que falta hasta este instante.
  final _drawn = Pos();
  void _placeHero(double dt) {
    final p = player.pos, v = player.vel, t = player.pending, seated = _seated != null;
    _drawn.set(p.x + v.x * t, player.grounded ? p.y : p.y + v.y * t, p.z + v.z * t);
    _hero.place(_drawn.x, _drawn.y, _drawn.z, player.yaw);
    _hero.animator.setMotion(seated ? 0 : player.speed, grounded: seated || player.grounded, vy: seated ? 0 : v.y);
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
    _reachable = talking ? null : (build.active ? null : story.nearest(player.pos)) ?? furniture.nearestUsable(player.pos, player.yaw);
    hud.prompt.value = talking || build.usesCursor ? null : _promptText();
    final goal = talking || build.active ? null : story.waypoint(player.pos);
    Waypoint? way;
    if (goal != null) {
      final d = goal.flatDistance(player.pos.x, player.pos.z);
      if (d > 4) way = Waypoint(-angleDelta(follow.yaw, math.atan2(goal.x - player.pos.x, goal.z - player.pos.z)), d.round());
    }
    hud.waypoint.value = way;
    _refreshStory();
  }

  String? _promptText() {
    if (_seated != null) return 'Levantarte';
    return switch (_reachable) {
      Npc(:final name) => 'Hablar con $name',
      Placed(:final def, :final on) => switch (def.action!) {
        FurnitureAction.door => on ? 'Cerrar puerta' : 'Abrir puerta',
        FurnitureAction.sit => 'Sentarte · ${def.label}',
        FurnitureAction.lie => 'Acostarte · ${def.label}',
        FurnitureAction.play => 'Tocar · ${def.label}',
        FurnitureAction.toggle => 'Usar · ${def.label}',
      },
      _ => null,
    };
  }

  void _refreshStory() {
    hud
      ..quest.value = story.quest
      ..quests.value = story.quests;
    if (hud.unlocked.value.length != story.unlocked.length) hud.unlocked.value = {...story.unlocked};
    var lit = 0;
    for (var b = 0; b < ArchLights.bands; b++) {
      if (story.archLit(b)) lit |= 1 << b;
    }
    _island.arch.light(lit);
  }

  // ---------------------------------------------------------------- sucesos

  void _onStep(PlayerEvent e) {
    final cue = switch (e) {
      PlayerEvent.jump => Cue.jump,
      PlayerEvent.land => Cue.land,
      PlayerEvent.bounce => Cue.bounce,
      PlayerEvent.none => null,
    };
    if (cue != null) events.emit(Moment(cue));
  }

  void _fellIntoWater() {
    final r = world.respawn;
    player.teleport(r.x, r.y, r.z, r.yaw);
    follow.reset(player.pos, player.yaw);
    _steering.stop();
    events.emit(const Moment(Cue.splash));
    hud.toasts.add('¡Al agua! Vuelves al último punto de control.');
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
      case StoryFinale() || FurnitureUsed() || Moment() || Footstep():
        break;
    }
    if (e is! Moment && e is! Footstep) _saves.touch();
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
    if (build.active && controls.playing) build.actAt(tap.$1.dx, tap.$1.dy, remove: tap.$2);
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
    _previewYaw = 0;
    _hero.node.visible = true;
    _hero.animator.setMotion(0, grounded: true, vy: 0);
    _setMode(GameMode.creator);
  }

  void _tickCreator(double dt) {
    world.update(dt, null);
    story.update(dt, null);
    final s = world.island.showcase, half = math.tan(camera.fovRadiansY / 2), h = _screen.height;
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

  @override
  void play() {
    if (!_started) {
      final s = world.respawn;
      player.teleport(s.x, s.y, s.z, s.yaw);
    }
    _started = true;
    follow.reset(player.pos, player.yaw);
    _setMode(GameMode.play);
    if (!_introSeen) replayIntro();
  }

  int _shot = 0;
  double _shotTime = 0;

  @override
  void replayIntro() {
    _standUp();
    setBuilding(false);
    _setMode(GameMode.intro);
    _hero.node.visible = true;
    _placeHero(0);
    _playShot(0);
  }

  void _playShot(int i) {
    if (i >= introShots.length) return skipIntro();
    _shot = i;
    _shotTime = 0;
    hud.intro.value = IntroCard(introShots[i].title, introShots[i].text, i, introShots.length);
  }

  @override
  void nextIntro() => _playShot(_shot + 1);

  @override
  void skipIntro() {
    _introSeen = true;
    _saves.touch();
    hud.intro.value = null;
    follow.reset(player.pos, player.yaw);
    _setMode(GameMode.play);
  }

  void _tickIntro(double dt) {
    final s = introShots[_shot];
    // Al acabar el vuelo la cámara espera: quien lee marca el ritmo.
    _shotTime = math.min(s.seconds, _shotTime + dt);
    final t = _shotTime / s.seconds, k = t * t * (3 - 2 * t);
    world.update(dt, null);
    story.update(dt, null);
    furniture.update(dt);
    camera.position.setValues(lerp(s.from.x, s.to.x, k), lerp(s.from.y, s.to.y, k), lerp(s.from.z, s.to.z, k));
    camera.target.setValues(lerp(s.lookFrom.x, s.lookTo.x, k), lerp(s.lookFrom.y, s.lookTo.y, k), lerp(s.lookFrom.z, s.lookTo.z, k));
  }

  // ---------------------------------------------------------------- lo que pide la interfaz

  @override
  void changeLook(AvatarLook look) {
    final renamed = look.name != hud.look.value.name;
    hud.look.value = look;
    _hero.wear(look);
    if (renamed) _drawName();
    _saves.touch();
  }

  @override
  void changeWardrobe(List<AvatarLook> looks) {
    hud.wardrobe.value = looks;
    _saves.touch();
  }

  Future<void> _drawName() async {
    final name = hud.look.value.name, tag = await Label.text(_materials, name);
    if (name != hud.look.value.name) return;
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
  void emote(Emote e) => _hero.animator.playEmote(e);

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
      case Npc(:final id):
        _showTalk(story.talk(id));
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
          events.emit(
            Moment(switch (def.action) {
              FurnitureAction.play => Cue.piano,
              FurnitureAction.door => Cue.door,
              _ => Cue.click,
            }),
          );
        }
        events.emit(FurnitureUsed(def.id));
      default:
        return;
    }
    _glance = 0;
  }

  void _standUp() {
    if (_seated case (uid: _, :final back)) {
      player.teleport(back.x, back.y, back.z, back.yaw);
      _hero.animator.setPosture(Posture.none);
      _seated = null;
    }
  }

  void _showTalk(DialogueNode? node) {
    hud.dialogue.value = node;
    hud.prompt.value = null;
    if (node != null) events.emit(const Moment(Cue.talk));
    _syncControls();
    _refreshStory();
    _saves.touch();
  }

  @override
  void answer(int option) => _showTalk(story.answer(option));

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
    if (on && (hud.mode.value != GameMode.play || hud.dialogue.value != null)) return;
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
    final p = prefabs.firstWhere((p) => p.id == id);
    _leaveLot();
    // A pie: lo primero que apetece es entrar a verla.
    setBuilding(false);
    builder.place(p);
    hud.toasts.add('¡${p.label} lista! Entra y decórala a tu gusto.');
  }

  @override
  void clearLot() {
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
}
