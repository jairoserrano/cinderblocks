import 'dart:math' as math;

import '../catalog/lot.dart';
import '../events.dart';
import '../geom.dart';
import '../market/market.dart';
import '../net/peer.dart';
import '../player/player.dart';
import '../sound/steps.dart';
import '../story/intro.dart';
import '../story/story.dart';
import '../avatar/look.dart';
import '../catalog/npcs.dart';
import 'cast.dart';
import 'challenge.dart';
import 'battle.dart';
import 'flyer.dart';
import 'games.dart';
import 'kittens.dart';
import 'land.dart';
import 'relief.dart';
import 'rides.dart';
import 'saga.dart';
import 'scenes.dart';
import 'siege.dart';
import 'worlds.dart';

part 'adventure_beasts.dart';
part 'adventure_quests.dart';
part 'adventure_saga.dart';
part 'adventure_siege.dart';
part 'adventure_stage.dart';
part 'adventure_talk.dart';

/// Por dónde va la aventura.
enum Chapter {
  /// Aún faltan estrellas.
  calma,

  /// Todas las estrellas: el pueblo celebra.
  fiesta,

  /// Pasó el dragón: toca cruzar los portales.
  mundos,
}

/// Lo que enseña el marcador mientras se está en un mundo. Es un registro: dos iguales no repintan nada.
typedef AdventureHud = ({String place, int wins, int sparks, int total, String? run, int step, int steps});

/// A dónde se vuelve tras una caída y qué se dice.
typedef Rescue = ({Spot to, String? say, Cue cue});

/// La aventura de los mundos: capítulos, portales, equipo, retos, chispas, gatitos y dragón. Sin nada visual.
class Adventure implements Obstacle, Talker {
  Adventure(
    this.events, {
    required this.villageY,
    required this.floorAt,
    required this.villageRespawn,
    required this.starsDone,
    required this.zoneAt,
    this.water = -1.2,
    List<NpcState> people = const [],
  }) : siege = Siege(events, people, villageY);

  final EventBus events;

  /// Altura del terreno del pueblo, y la de lo que haya encima (casas incluidas).
  final double Function(double x, double z) villageY, floorAt;
  final Spot Function() villageRespawn;

  /// Altura del mar.
  final double water;
  final bool Function() starsDone;
  final int Function(double x, double y, double z) zoneAt;

  final Atlas atlas = Atlas();

  /// Las monedas y las tiendas funcionan desde el principio, antes de que empiece nada.
  late final market = Market(events, atlas, villageY);
  final cats = [for (final k in kittens) KittenState(k)];

  /// Los jefes, en el orden de [BossId], y el mundo de cada uno.
  final beasts = [for (final f in foes) Beast(f)];
  late final _homes = [for (final b in BossId.values) atlas.lands.where((l) => l.def.boss == b).firstOrNull];
  Flyer get dragon => beasts[BossId.tizon.index].body;
  Flyer get phoenix => beasts[BossId.alba.index].body;
  Flyer get viper => beasts[BossId.sisi.index].body;
  Flyer get witch => beasts[BossId.malva.index].body;

  /// Montura en la que se va, y quién protagoniza la escena de su entrada o de su despertar.
  Beast? riding, rival;
  Beast? _wish;
  Flight? _flight;

  /// Baja flotando de una montura.
  bool _glide = false;
  final Siege siege;
  Chapter chapter = Chapter.calma;

  /// Lo que se lleva puesto. La espada y el escudo salen de los retos superados.
  bool armor = false, blessed = false;
  bool get sword => atlas.land(WorldId.arrecife).saved;
  bool get shield => atlas.land(WorldId.volcan).saved;

  /// La armadura de la cueva espanta a los gatitos hasta que se rompe la maldición.
  bool get cursed => armor && !blessed;

  /// Si el equipo se ve o va guardado, a gusto de quien juega.
  bool gearShown = true;

  /// Lo que se ve del equipo, en un número: es lo que se cuenta a los demás jugadores.
  int get gear => _worn | (riding == null ? 0 : riding!.foe.id.index + 1 << 4);
  int get _worn => !gearShown || chapter != Chapter.mundos
      ? 0
      : (sword ? Pose.sword : 0) | (shield ? Pose.shield : 0) | (armor ? Pose.armor : 0) | (blessed ? Pose.blessed : 0);

  /// Tal como es sin su propio hechizo.
  final malva = Person('Malva', 'Bruja, pero de las que invitan a merendar', malvaLook);
  final stella = Person('Stella', 'Princesa del Cielo de Luna', stellaLook);

  /// El personaje de quien juega, para cuando se juega con Stella. Su nombre y su aspecto los pone la partida.
  final twin = Person('', 'Quien salvó el pueblo', const AvatarLook());
  late final cast = [malva, stella, twin];

  /// Por dónde va el final, y si se juega con Stella.
  SagaStep saga = SagaStep.espera;
  bool swapped = false;

  /// Duelo en marcha fuera de la muralla, minijuego en marcha y mejores marcas.
  Battle? duel;
  Minigame? game;
  final records = <String, int>{};

  /// Tamaño de Sisi: 1 = rodea la luna; [cosy] = para jugar y pasear.
  double viperSize = 1;
  static const cosy = 0.5;

  /// Segundos de fiesta que quedan tras el final, y de alegría de Tizón.
  double _after = 0, _giddy = 0;

  /// Donde vive Tizón en el pueblo: detrás de la fuente.
  static const den = Spot(-2, 0, 8.6, math.pi - 0.12);
  static final _denBox = Solid(den.x - 1.3, 0, den.z - 1.6, den.x + 1.3, 2.6, den.z + 1.6);

  /// Hielo de Copo sobre el mar.
  final floes = List.generate(18, (_) => Floe());

  /// Se está rodando una escena: quien juega no está, así que nadie está lejos de él.
  bool filming = false;

  /// Escena, toma e instante (0..1) que se están representando; [acting] null = ninguna.
  StoryScene? acting;
  int actingShot = 0;
  double beat = 0;

  /// 0..1: los ojos de la bruja sobre el Arco, y lo que lleva caído la pluma de Alba.
  double eyes = 0, feather = 0;

  /// Dónde estaba quien juega en el último frame.
  final _feet = Pos();

  /// A dónde apartarse porque ahí mismo creció una pared.
  Spot? _nudge;

  /// Se acabó la fiesta: ya pasó algo triste.
  bool _hush = false;
  bool _met = false;
  int _chats = 0;

  /// Gesto que el personaje debe hacer; la partida lo pone a null al empezarlo.
  Emote? heroEmote;

  /// Mundo en el que se está, o null en el pueblo.
  Land? here;

  /// Reto en marcha.
  ChallengeRun? run;

  /// Escena que la partida debe mostrar en cuanto pueda; la pone a null al empezar.
  StoryScene? scene;

  /// 0..1: ceniza sobre el pueblo y ambiente de fiesta, ya suavizados para la vista.
  double ash = 0, festive = 0;
  double time = 0;

  double _party = 0, _meow = 6, _ground = 0;
  Spot? _safe;
  int _rescued = -1;
  bool _moved = true;

  /// Total de retos de la aventura completa: cada uno devuelve una parte del color.
  static int get challengesTotal => WorldId.values.length * 3;
  static const plaza = Spot(0, 0, 2), hiding = Spot(6.2, 0, -5.2), partyTime = 26.0;

  int get wins => atlas.lands.fold(0, (n, l) => n + l.wins);
  int get friends => cats.where((c) => c.friend).length;
  KittenState cat(KittenId id) => cats[id.index];
  KittenState? get companion {
    for (var i = 0; i < cats.length; i++) {
      if (cats[i].mode == KittenMode.contigo) return cats[i];
    }
    return null;
  }

  bool _with(KittenId id) => cats[id.index].mode == KittenMode.contigo;

  /// El pueblo está de fiesta: por las estrellas o por la batalla ganada.
  bool get celebrating => chapter == Chapter.fiesta || siege.step == SiegeStep.princesa && !_hush || _after > 0;

  /// Mundos a los que ya se puede ir.
  bool openLand(Land l) => atlas.gate(l.def.id).open;

  // ---------------------------------------------------------------- bucle

  /// [p] = null fuera de la partida: solo pasa el tiempo.
  void update(double dt, Player? p) {
    time += dt;
    ash = damp(ash, chapter == Chapter.mundos ? _gray : 0, 1.2, dt);
    festive = damp(festive, celebrating ? 1 : 0, 1.5, dt);
    _updatePortals(dt);
    if (p == null) return;
    _feet.set(p.pos.x, p.pos.y, p.pos.z);
    if (p.grounded) _ground = p.pos.y;
    _updateChapter(dt, p.pos);
    _updatePlace(p);
    _updateRuns(dt, p);
    if (here != null) _updateSparks(p.pos);
    market.update(time, p.pos, here?.def.id, _with(KittenId.cuarzo) ? 6 : 1.3);
    for (var i = 0; i < cast.length; i++) {
      cast[i].update(dt, p.pos);
    }
    _cross(dt, p.pos);
    _updateCats(dt, p);
    _updatePowers(p);
    if (chapter == Chapter.mundos) {
      _updateSiege(dt, p);
      _updateSaga(dt, p);
      _updateGame(dt, p);
      _freeze(dt, p);
    }
    _updateBeasts(dt, p.pos);
  }

  /// Cada reto devuelve color; el último lo trae el final.
  double get _gray => free ? 0 : math.max(0.16, 0.85 * (1 - wins / challengesTotal));

  void _updateChapter(double dt, Pos p) {
    switch (chapter) {
      case Chapter.calma:
        if (starsDone()) _begin(Chapter.fiesta);
      case Chapter.fiesta:
        if (plaza.flatDistance(p.x, p.z) < 15 && (_party += dt) > partyTime && scene == null) scene = StoryScene.ataque;
      case Chapter.mundos:
        break;
    }
  }

  void _begin(Chapter c) {
    chapter = c;
    _view = null;
    if (c == Chapter.mundos) _release();
    events.emit(ChapterBegan(c));
  }

  /// Los gatitos salen a escena: Momo en el pueblo y los demás en sus mundos.
  void _release() {
    for (final c in cats) {
      if (c.mode != KittenMode.lejos) continue;
      final at = _homeOf(c);
      if (at == null) continue;
      c
        ..mode = KittenMode.suelto
        ..yaw = at.yaw
        ..pos.set(at.x, at.y, at.z);
    }
  }

  /// Dónde está un gatito que aún no es amigo; null si todavía no toca.
  Spot? _homeOf(KittenState c) {
    if (c.kitten.id == KittenId.momo) return Spot(hiding.x, villageY(hiding.x, hiding.z), hiding.z, 2.4);
    // La legendaria baja del Arco cuando ya no falta ninguno de sus amigos.
    if (c.kitten.wish == Wish.legendario) return cats.every((o) => o == c || o.friend) ? Spot(0, villageY(0, 13), 13, math.pi) : null;
    final land = atlas.lands.where((l) => l.def.id == c.kitten.world).firstOrNull;
    if (land == null) return null;
    return c.kitten.wish == Wish.chispas ? land.corner : land.hideouts[math.min(c.found, 2)];
  }

  /// Aparecen los mundos: en la última toma del ataque, para ver encenderse el portal.
  void reveal() {
    if (chapter != Chapter.mundos) _begin(Chapter.mundos);
  }

  void _bless() {
    if (blessed) return;
    blessed = true;
    _view = null;
    events.emit(const GearChanged());
  }

  // ---------------------------------------------------------------- sitios y portales

  void _updatePlace(Player p) {
    final x = p.pos.x, z = p.pos.z;
    Land? found;
    for (var i = 0; i < atlas.lands.length; i++) {
      final l = atlas.lands[i];
      if (openLand(l) && l.flat(x, z) < l.def.radius + 1 && p.pos.y > l.def.y - 8 && p.pos.y < l.def.y + 60) found = l;
    }
    final was = here;
    if (found == null) {
      // Fuera de la costa se sigue "en" el último mundo hasta pisar el pueblo.
      if (here != null && zoneAt(x, p.pos.y, z) >= 0) {
        here = null;
        _view = null;
        _safe = null;
        _moved = true;
      }
    } else if (found != here) {
      here = found;
      final first = !found.visited;
      found.visited = true;
      _view = null;
      events.emit(WorldEntered(found.def.id, found.def.name, first: first));
      if (first) _news.add(_Page(found.def.name, found.def.arrival));
      _moved = true;
    }
    if (was != here) _settle();
    if (p.grounded && run == null) _remember(p.pos);
  }

  /// Último sitio firme lejos de un borde: ahí se vuelve si se cae.
  void _remember(Pos p) {
    final g = here?.ground;
    if (g != null) {
      final h = g.heightAt(p.x, p.z);
      if (h != null && (h - p.y).abs() < 0.1 && g.stuffAt(p.x, p.z) != Stuff.lava) {
        for (final (dx, dz) in const [(1.6, 0.0), (-1.6, 0.0), (0.0, 1.6), (0.0, -1.6)]) {
          final q = g.heightAt(p.x + dx, p.z + dz);
          if (q == null || (q - h).abs() > 1 || g.stuffAt(p.x + dx, p.z + dz) == Stuff.lava) return;
        }
        _safe = Spot(p.x, p.y + 0.02, p.z, angleOf(here!.def.x - p.x, here!.def.z - p.z));
        return;
      }
    }
  }

  void _updatePortals(double dt) {
    for (var i = 0; i < atlas.gates.length; i++) {
      final g = atlas.gates[i];
      if (!g.open) {
        if (chapter == Chapter.mundos && _reached(g)) {
          g.open = true;
          _view = null;
          events.emit(PortalOpened(g.def.to, g.land.def.name));
        }
      } else if (g.grown < 1) {
        g.grown = math.min(1, g.grown + dt / 2.5);
      }
    }
  }

  /// Un mundo ya visitado (en una partida de antes) no se vuelve a cerrar.
  bool _reached(Portal g) => g.land.visited || saga.index >= g.def.after.index && g.def.needs.every((w) => atlas.land(w).saved && _beaten(w));

  ({WorldId? to})? _crossing;
  double _landed = 0;

  /// Mira si se está cruzando un portal.
  void _cross(double dt, Pos p) {
    if ((_landed -= dt) > 0 || chapter != Chapter.mundos || battle != null || game != null || flying) return;
    if (here case final l?) {
      if (Portal.crossing(l.portal, p)) _crossing = (to: null);
      return;
    }
    for (var i = 0; i < atlas.gates.length; i++) {
      final g = atlas.gates[i];
      if (g.grown >= 1 && Portal.crossing(g.def.at, p)) _crossing = (to: g.def.to);
    }
  }

  /// Portal que se acaba de cruzar y a dónde lleva (null = al pueblo), o null si ninguno. Se pide una vez.
  ({WorldId? to})? takeCrossing() {
    final c = _crossing;
    _crossing = null;
    return c;
  }

  // ---------------------------------------------------------------- retos

  void _updateRuns(double dt, Player p) {
    final land = here;
    if (land == null) {
      if (run != null) _leaveRun();
      return;
    }
    for (var i = 0; i < land.runs.length; i++) {
      final r = land.runs[i], mine = run == null || identical(run, r);
      switch (r.update(dt, mine && riding == null ? p.pos : null, grounded: p.grounded)) {
        case RunEvent.nada:
          break;
        case RunEvent.empieza:
          run = r;
          _chosen = null;
          _rescued = -1;
          events.emit(const Moment(Cue.checkpoint));
        case RunEvent.bandera:
          _rescued = -1;
          events.emit(RunFlag(r));
        case RunEvent.cae:
          _fell = true;
        case RunEvent.llega:
          _win(land, r);
      }
    }
    // Volver al suelo del mundo es abandonar el reto.
    final active = run;
    if (active != null && active.state == RunState.corriendo && p.grounded && active.stepUnder(p.pos) < 0) {
      final h = land.ground.heightAt(p.pos.x, p.pos.z);
      if (h != null && (h - p.pos.y).abs() < 0.1) _leaveRun();
    }
    if (active != null && active.state == RunState.terminado && active.stepUnder(p.pos) < 0) _leaveRun();
  }

  bool _fell = false;

  /// Reto recién elegido: hacia su primer escalón apuntan la flecha y, una vez, la cámara.
  ChallengeRun? _chosen;

  /// Sigue junto a la puerta del reto elegido: no se le vuelve a ofrecer, que con un solo botón taparía el salto.
  bool _atGate = false;
  double? _heading;

  /// Rumbo al que conviene girar la vista ahora, o null. Se pide una vez.
  double? takeHeading() {
    final h = _heading;
    _heading = null;
    return h;
  }

  void _leaveRun() {
    run?.leave();
    run = null;
    _fell = false;
  }

  void _win(Land land, ChallengeRun r) {
    final was = land.saved, first = !r.won;
    // La primera vez que se supera cada dificultad da más monedas; repetir, siempre una.
    final prize = r.wins[r.difficulty.index] == 0 ? r.difficulty.index + 1 : 1;
    r.wins[r.difficulty.index]++;
    _view = null;
    events.emit(ChallengeWon(land.def.id, r, first: first));
    market.earn(prize);
    if (land.saved && !was) {
      events.emit(WorldSaved(land.def.id, land.def.name));
      final loot = land.def.loot;
      if (loot != null) _news.add(_Page(loot.whole, loot.story));
      _news.add(_Page('¡${land.def.name} a salvo!', land.def.saved));
      events.emit(const GearChanged());
    } else if (first) {
      final piece = land.def.loot?.pieces[r.number], left = 3 - land.wins;
      _news.add(
        _Page(
          piece == null ? '¡Reto superado!' : '¡Encontraste $piece!',
          'Un poco de color vuela de vuelta al pueblo. Te ${left == 1 ? 'falta 1 pedazo' : 'faltan $left pedazos'} aquí.',
        ),
      );
    }
  }

  /// Si el personaje se cayó (al mar, al vacío, a la lava o de un reto), a dónde vuelve; null si está bien.
  Rescue? rescue(Player p, double killY) {
    final r = run;
    if (_fell && r != null) {
      _fell = false;
      if (_with(KittenId.gotin) && _rescued != r.flag) {
        _rescued = r.flag;
        cat(KittenId.gotin).joy = 1.5;
        return (to: r.spot(r.last), say: '¡Burbuja de Gotín!', cue: Cue.poof);
      }
      return (to: r.fall(), say: null, cue: Cue.splash);
    }
    final land = here;
    if (land != null && p.grounded && !_with(KittenId.brasita) && land.ground.stuffAt(p.pos.x, p.pos.z) == Stuff.lava) {
      final h = land.ground.heightAt(p.pos.x, p.pos.z);
      if (h != null && (p.pos.y - h).abs() < 0.1) return (to: _safe ?? land.entrance, say: '¡Uy, quema! Mejor por la piedra.', cue: Cue.error);
    }
    if (flying) return null;
    final low = land == null || land.def.y == 0 ? killY : land.def.y - 14;
    if (p.pos.y >= low) return null;
    if (duel case final d? when d.foe.id != BossId.tizon) {
      return (to: AdventureSiege._facing(spotBy(d.at, 0, 0.02, -3.5), d.at.yaw), say: '¡Arriba otra vez!', cue: Cue.poof);
    }
    if (battle != null) return (to: const Spot(0, 0.02, -9.5), say: '¡Al agua! Vuelves a la plaza.', cue: Cue.splash);
    if (land == null && _safe == null) return (to: villageRespawn(), say: '¡Al agua! Vuelves al último punto de control.', cue: Cue.splash);
    return (to: _safe ?? land!.entrance, say: land?.def.y == 0 ? '¡Al agua!' : null, cue: Cue.splash);
  }

  // ---------------------------------------------------------------- chispas

  void _updateSparks(Pos p) {
    final land = here!, reach = _with(KittenId.cuarzo) ? 6.0 : 1.3;
    for (var i = 0; i < land.sparks.length; i++) {
      final s = land.sparks[i];
      if (s.taken) continue;
      final need = s.needs, dx = s.x - p.x, dz = s.z - p.z, flat = dx * dx + dz * dz;
      if (need != null && !s.awake) {
        if (flat < 49 && _with(need) || need == KittenId.lucero && _with(KittenId.lucero)) {
          s.awake = true;
          events.emit(const Moment(Cue.bridge));
        } else if (need != KittenId.trebol) {
          continue;
        }
      }
      final dy = math.max(0.0, (s.y - p.y - 0.9).abs() - 0.6);
      if (flat + dy * dy > reach * reach) continue;
      s
        ..taken = true
        ..at = time;
      _view = null;
      events.emit(SparkTaken(land.def.id, i, land.taken, land.sparks.length));
    }
  }

  // ---------------------------------------------------------------- gatitos

  void _updateCats(double dt, Player p) {
    for (var i = 0; i < cats.length; i++) {
      final c = cats[i];
      if (c.mode == KittenMode.lejos) continue;
      if (c.joy > 0) c.joy -= dt;
      c.distance = math.sqrt(math.pow(c.pos.x - p.pos.x, 2) + math.pow(c.pos.y - p.pos.y, 2) + math.pow(c.pos.z - p.pos.z, 2));
      switch (c.mode) {
        case KittenMode.contigo:
          _follow(c, p, dt);
        case KittenMode.casa:
          final at = _bed(i);
          // Si nadie lo ve, llega a casa sin dar el paseo.
          if (c.distance > 30) c.pos.set(at.x, at.y, at.z);
          c.goTo(at.x, at.y, at.z, 3, dt);
          if (!c.moving) _watch(c, p.pos, dt);
        case KittenMode.suelto:
          final at = _homeOf(c)!, land = c.kitten.world == null ? null : atlas.land(c.kitten.world!);
          // Al escaparse corre por el suelo del mundo, no en línea recta por el aire.
          final y = land?.ground.heightAt(c.pos.x, c.pos.z) ?? at.y;
          c.goTo(at.x, c.moving ? y : at.y, at.z, 10, dt);
          if (!c.moving) _watch(c, p.pos, dt);
        case KittenMode.lejos:
          break;
      }
    }
    // Maúlla de vez en cuando si hay uno escondido cerca.
    if ((_meow -= dt) > 0) return;
    _meow = 7;
    for (var i = 0; i < cats.length; i++) {
      if (cats[i].mode == KittenMode.suelto && cats[i].distance < 26) return events.emit(const Moment(Cue.meow));
    }
  }

  void _watch(KittenState c, Pos p, double dt) {
    if (c.distance < 9) c.yaw += angleDelta(c.yaw, angleOf(p.x - c.pos.x, p.z - c.pos.z)) * (1 - math.exp(-6 * dt));
  }

  void _follow(KittenState c, Player p, double dt) {
    final back = run != null ? 0.62 : 1.5, side = run != null ? 0.0 : 0.55;
    final sin = math.sin(p.yaw), cos = math.cos(p.yaw), x = p.pos.x - sin * back + cos * side, z = p.pos.z - cos * back - sin * side;
    final far = c.distance > 12 || (c.pos.y - _ground).abs() > 3.5;
    if (far && p.grounded || c.distance > 40) {
      c.pos.set(x, _ground, z);
      return;
    }
    // Parado cerca no se recoloca con cada pasito.
    if (!c.moving && c.distance < 2.4 && run == null) {
      c.pos.y = damp(c.pos.y, _ground, 14, dt);
      _watch(c, p.pos, dt);
      c.hop = 0;
      return;
    }
    c.goTo(x, _ground, z, math.max(p.speed * 1.12, c.distance * 2.2), dt);
  }

  /// Rincón de cada gatito en la parcela, junto a la entrada.
  Spot _bed(int i) {
    if (_moved || _beds.isEmpty) {
      _moved = false;
      _beds
        ..clear()
        ..addAll([for (var k = 0; k < cats.length; k++) _bedAt(k)]);
    }
    return _beds[i];
  }

  final _beds = <Spot>[];
  Spot _bedAt(int k) {
    final x = Lot.x1 - 1.6 - (k ~/ 5) * 1.3, z = -7.5 + (k % 5) * 1.25 + (k ~/ 5) * 0.6;
    return Spot(x, floorAt(x, z), z, math.pi / 2);
  }

  /// Lo construido cambió: los que esperan en casa se recolocan.
  void homeChanged() => _moved = true;

  /// Elige quién acompaña; null = nadie. Solo amigos.
  void pick(KittenId? id) {
    if (cursed && id != null) return events.emit(const Notice('La maldición espanta a los gatitos. ¡Busca cómo romperla en la selva!'));
    for (final c in cats) {
      if (c.mode == KittenMode.contigo && c.kitten.id != id) c.mode = KittenMode.casa;
      if (c.kitten.id == id && c.friend) {
        c
          ..mode = KittenMode.contigo
          ..joy = 1.5;
      }
    }
    _moved = true;
    _view = null;
    events.emit(const Moment(Cue.meow));
  }

  void _befriend(KittenState c) {
    c.mode = KittenMode.casa;
    pick(c.kitten.id);
    c.joy = 3;
    events.emit(KittenJoined(c.kitten.id));
    if (cat(KittenId.iris).mode != KittenMode.lejos) return;
    _release();
    if (cat(KittenId.iris).mode == KittenMode.suelto) {
      _news.add(_Page('Una luz en el Arco', 'Ya no falta ningún gatito... ¿o sí? Algo de siete colores acaba de bajar del Arco del pueblo. Tiene orejas.'));
    }
  }

  void _updatePowers(Player p) {
    if (_glide && (p.grounded || p.swimming)) _glide = false;
    _soak(p);
    final s = riding?.foe.saddle, back = s != null && !s.fly;
    p
      ..pace = (_with(KittenId.momo) || _with(KittenId.iris) ? 1.2 : 1) * (back ? s.speed : 1)
      ..weight = (here?.def.weight ?? 1) * (back ? 0.75 : 1)
      ..sure = back || duel != null || _with(KittenId.copo)
      ..airJumps = (_with(KittenId.nimbo) || _with(KittenId.iris) ? 1 : 0) + (back ? s.leap : 0)
      ..maxFall = _glide ? 7 : (_with(KittenId.luna) || _with(KittenId.iris) ? 4.5 : 30);
  }

  // ---------------------------------------------------------------- misiones y charlas (en sus archivos)

  _Plan? _view;
  final _pages = <_Page>[], _news = <_Page>[];

  /// Algo que contar sin que nadie pregunte (llegar a un mundo, ganar un reto), o null.
  DialogueNode? takeNews() {
    if (_news.isEmpty || run?.state == RunState.corriendo) return null;
    _pages
      ..clear()
      ..addAll(_news);
    _news.clear();
    return _pages.first.node;
  }

  @override
  DialogueNode? answer(int option) {
    if (_pages.isEmpty) return null;
    final p = _pages.removeAt(0);
    if (p.options.isNotEmpty) p.options[option.clamp(0, p.options.length - 1)].$2();
    return _pages.firstOrNull?.node;
  }

  AdventureHud? _hud;
  AdventureHud? get hud {
    final l = here;
    if (l == null) return _hud = null;
    final r = run, h = _hud;
    final name = r?.def.name, step = r?.last ?? 0, steps = r == null ? 0 : r.steps.length - 1;
    if (h != null && h.place == l.def.name && h.wins == l.wins && h.sparks == l.taken && h.run == name && h.step == step && h.steps == steps) return h;
    return _hud = (place: l.def.name, wins: l.wins, sparks: l.taken, total: l.sparks.length, run: name, step: step, steps: steps);
  }

  /// Lleva a un mundo abierto, o al pueblo (null): se aparece delante del portal.
  Spot travel(WorldId? id) {
    _leaveRun();
    _safe = null;
    _landed = 0.8;
    if (duel != null) _stopDuel();
    if (game case final g? when g is! Ride) g.seconds = 0;
    if (id == null) {
      final from = here;
      here = null;
      _view = null;
      _moved = true;
      return from == null ? const Spot(0, 0.02, -9.5) : atlas.gate(from.def.id).front;
    }
    return atlas.land(id).entrance;
  }

  // ---------------------------------------------------------------- choques

  bool _near(Land l, Box r) => (r.x0 - l.def.x).abs() < l.def.radius + 40 && (r.z0 - l.def.z).abs() < l.def.radius + 40;

  @override
  void collect(Box region, List<Solid> out) {
    market.collect(region, out);
    if (chapter != Chapter.mundos) return;
    for (var i = 0; i < atlas.lands.length; i++) {
      final l = atlas.lands[i];
      if (!openLand(l) || !_near(l, region)) continue;
      l.ground.index.collect(region, out);
      l.solids.collect(region, out);
      for (var k = 0; k < l.runs.length; k++) {
        l.runs[k].collect(region, out);
      }
      for (var k = 0; k < l.sparks.length; k++) {
        final s = l.sparks[k];
        if (s.needs == KittenId.trebol && s.awake && l.sprout.overlaps(region)) out.add(l.sprout);
      }
    }
    atlas.posts.collect(region, out);
    siege.collect(region, out);
    if (dragon.visible && dragon.flap == 0 && here == null && _denBox.overlaps(region)) out.add(_denBox);
    for (var i = 0; i < floes.length; i++) {
      if (floes[i].life > 0 && floes[i].solid.overlaps(region)) out.add(floes[i].solid);
    }
  }

  @override
  void raycast(Ray ray, RayHit hit) {
    market.raycast(ray, hit);
    if (chapter != Chapter.mundos) return;
    atlas.posts.raycast(ray, hit);
    atlas.veils.raycast(ray, hit);
    siege.raycast(ray, hit);
    for (var i = 0; i < atlas.lands.length; i++) {
      final l = atlas.lands[i];
      if (!openLand(l)) continue;
      if ((ray.ox - l.def.x).abs() > l.def.radius + 40 || (ray.oz - l.def.z).abs() > l.def.radius + 40) continue;
      l.ground.index.raycast(ray, hit);
      l.solids.raycast(ray, hit);
      l.veil.raycast(ray, hit);
      for (var k = 0; k < l.runs.length; k++) {
        l.runs[k].raycast(ray, hit);
      }
    }
  }

  // ---------------------------------------------------------------- guardado

  /// Lo que se pisa en los mundos, para los pasos; null = decide el pueblo.
  Surface? surfaceUnder(Pos p) {
    final l = here;
    if (l == null) return null;
    final h = l.ground.heightAt(p.x, p.z);
    if (h == null || (h - p.y).abs() > 0.15) return Surface.stone;
    return l.ground.stuffAt(p.x, p.z) == Stuff.earth ? l.def.surface : Surface.stone;
  }

  /// Mundo donde continuar, o null si se está en el pueblo.
  Object? get place => here == null ? null : {'world': here!.def.id.name};

  /// Entrada del mundo guardado, si existe.
  Spot? restorePlace(Object? json) {
    if (json is! Map || chapter != Chapter.mundos) return null;
    for (final l in atlas.lands) {
      if (l.def.id == WorldId.named(json['world']) && openLand(l)) return l.entrance;
    }
    return null;
  }

  Object? serialize() => chapter == Chapter.calma
      ? null
      : {
          'chapter': chapter.name,
          'worlds': {
            for (final l in atlas.lands)
              if (l.visited)
                l.def.id.name: {
                  'wins': [for (final r in l.runs) r.wins],
                  'sparks': [
                    for (var i = 0; i < l.sparks.length; i++)
                      if (l.sparks[i].taken) i,
                  ],
                },
          },
          'kittens': {
            for (final c in cats)
              if (c.friend || c.found > 0) c.kitten.id.name: c.friend ? 3 : c.found,
          },
          'with': companion?.kitten.id.name,
          'saga': {
            'armor': armor,
            'blessed': blessed,
            'met': _met,
            'shown': gearShown,
            'beaten': [
              for (final b in beasts)
                if (b.friend) b.foe.id.name,
            ],
            'siege': siege.serialize(),
            'finale': _serializeSaga(),
          },
        };

  void load(Object? data) {
    if (data is! Map) return;
    chapter = Chapter.values.asNameMap()[data['chapter']] ?? Chapter.calma;
    if (chapter != Chapter.mundos) return;
    ash = 0.85;
    final saved = data['worlds'], known = data['kittens'];
    if (saved is Map) {
      for (final l in atlas.lands) {
        final w = saved[l.def.id.name] ?? (l.def.id == WorldId.gruta ? saved['nido'] : null);
        if (w is! Map) continue;
        l.visited = true;
        final wins = w['wins'], sparks = w['sparks'];
        for (var i = 0; i < l.runs.length; i++) {
          final row = wins is List && i < wins.length ? wins[i] : null;
          for (var d = 0; d < 3; d++) {
            final n = row is List && d < row.length ? row[d] : null;
            l.runs[i].wins[d] = n is int ? n.clamp(0, 9999) : 0;
          }
          l.runs[i].choose(Difficulty.facil);
        }
        if (sparks is List) {
          for (final i in sparks.whereType<int>()) {
            if (i >= 0 && i < l.sparks.length) l.sparks[i].taken = l.sparks[i].awake = true;
          }
        }
      }
    }
    if (data['saga'] case final Map<Object?, Object?> s) {
      armor = s['armor'] == true;
      blessed = armor && s['blessed'] == true;
      _met = s['met'] == true;
      gearShown = s['shown'] != false;
      siege.load(s['siege']);
      _loadSaga(s['finale']);
      _loadBeasts(s['beaten']);
    }
    for (final c in cats) {
      final n = known is Map ? known[c.kitten.id.name] : null;
      if (n is! int) continue;
      c.found = n.clamp(0, 3);
      if (c.found == 3 || c.kitten.wish != Wish.escondite) {
        c.mode = data['with'] == c.kitten.id.name ? KittenMode.contigo : KittenMode.casa;
        final at = _bedAt(c.kitten.id.index);
        c.pos.set(at.x, at.y, at.z);
      }
    }
    _release();
    for (final g in atlas.gates) {
      g.open = _reached(g);
      if (g.open) g.grown = 1;
    }
    _view = null;
    _settle();
  }
}
