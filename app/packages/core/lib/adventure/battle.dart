import 'dart:math' as math;

import '../events.dart';
import '../geom.dart';
import '../player/player.dart';
import '../story/story.dart';
import 'flyer.dart';
import 'worlds.dart' show angleOf;

/// Por dónde va la batalla de la plaza.
enum Round {
  /// Tizón llega y ocupa su sitio.
  llega,

  /// Hay que devolverle cuatro bolas.
  primera,

  /// Pixel salió del refugio: hay que traerlo de vuelta.
  escolta,

  /// Tizón, enfadado de verdad: seis más, y a veces de dos en dos.
  furia,

  /// Se acabó.
  fin,
}

/// Una bola de ceniza encendida. Va hacia alguien o, devuelta con la espada, hacia quien la lanzó.
class Ember {
  final pos = Pos();
  double vx = 0, vy = 0, vz = 0;
  double life = 0;
  bool back = false;

  /// Va a por el vecino y no a por quien juega.
  bool atWard = false;
  bool get live => life > 0;
}

/// Cómo se mueve quien lanza.
enum Style {
  /// Planea y cambia de sitio de vez en cuando.
  vuela,

  /// Se esconde y sale por otro lado.
  asoma,
}

/// Contra quién se pelea: sus números y lo que se dice en cada ronda.
class Foe {
  const Foe(
    this.name, {
    this.first = 4,
    this.last = 6,
    this.escort = false,
    this.radius = 19,
    this.height = 7.6,
    this.speed = 7.6,
    this.fury = 9.2,
    this.sway = math.pi,
    this.style = Style.vuela,
    this.kind = Cue.roar,
    required this.start,
    required this.mid,
    required this.rest,
  });
  final String name;

  /// Bolas que hay que devolver en cada ronda, y si entre una y otra se escapa alguien.
  final int first, last;
  final bool escort;

  /// Desde dónde lanza y a qué velocidad van las bolas, antes y después de enfadarse.
  final double radius, height, speed, fury;

  /// Cuánto se aparta del frente de la plaza donde se pelea; pi = da la vuelta entera.
  final double sway;
  final Style style;

  /// Cómo se queja.
  final Cue kind;

  /// Al empezar, al enfadarse y al quedarse sin corazones.
  final String start, mid, rest;

  static const tizon = Foe(
    'Tizón',
    escort: true,
    start: '¡Devuélvele las bolas de ceniza con la espada!',
    mid: '¡Tizón está furioso! ¡Aguanta!',
    rest: 'Respira hondo... ¡Tú puedes! Tizón también se está cansando.',
  );
  static const alba = Foe(
    'Alba',
    last: 5,
    radius: 16,
    height: 6.6,
    speed: 7.2,
    fury: 8.6,
    sway: 1.5,
    kind: Cue.cry,
    start: '¡Devuélvele las plumas de sombra! Cada una se lleva un poco de humo.',
    mid: '¡Ya casi se acuerda de ti! ¡Sigue!',
    rest: 'Respira hondo... Alba no quiere hacerte daño. ¡Otra vez!',
  );
  static const vibora = Foe(
    'la víbora',
    last: 7,
    radius: 15,
    height: 4.6,
    speed: 6.8,
    fury: 8.2,
    style: Style.asoma,
    kind: Cue.hiss,
    start: '¡No la mires! Devuélvele la mirada con la espada.',
    mid: '¡Se esconde y sale por otro lado! ¡Búscala!',
    rest: 'Respira hondo... ¡Tizón te anima desde arriba! ¡Otra vez!',
  );

  /// Tizón ya es amigo: esto es jugar.
  static const juego = Foe(
    'Tizón',
    start: '¡A jugar! Devuélvele a Tizón las bolas de colores.',
    mid: '¡Se está divirtiendo muchísimo! ¡Más!',
    rest: '¡Pausa para beber agua! Seguimos.',
  );
}

/// Lo que enseña el marcador. Es un registro: dos iguales no repintan nada.
typedef BattleHud = ({String name, int hearts, int left, int need});

/// Una batalla de devolver bolas. No hay forma de perderla: si se acaban los corazones se respira y se sigue, un poco más despacio.
/// Sin nada visual y sin reservar memoria en el bucle.
class Battle {
  Battle(
    this.events,
    this.foe,
    this.boss, {
    required this.groundY,
    this.at = const Spot(0, 0, 0),
    this.ward,
    this.toy = const Spot(0, 0, 0),
    this.door = const Spot(0, 0, 0),
  });

  final EventBus events;
  final Foe foe;
  final Flyer boss;

  /// Centro del sitio donde se pelea; mira hacia donde suele estar el contrincante.
  final Spot at;

  /// El vecino que se escapa del refugio, dónde está lo que fue a buscar y a dónde hay que devolverlo.
  final NpcState? ward;
  final Spot toy, door;
  final double Function(double x, double z) groundY;

  static const maxHearts = 5, reach = 7.0, _dodge = 4.5;

  Round round = Round.llega;
  int hearts = maxHearts, hits = 0;

  /// Veces que se acabaron los corazones: cada una hace las bolas más lentas.
  int falls = 0;

  /// El vecino ya va detrás de quien juega.
  bool led = false;

  /// Hay que enseñar cómo se escapa el vecino; la aventura lo pone a false al hacerlo.
  bool escaping = false;
  final embers = List.generate(5, (_) => Ember());

  double _time = 0, _angle = 0, _goal = 0, _next = 3, _stun = 0, _safe = 0, _shield = 0, _inhale = 0, _calm = 0, _dive = 0;
  int _shots = 0, _taught = 0;
  bool _double = false;

  /// 0..1 justo después de recibir un golpe, para que la vista lo note.
  double get stun => math.min(1, _stun);
  int get need => switch (round) {
    Round.primera => foe.first,
    Round.furia => foe.last,
    _ => 0,
  };
  double get _ease => 1 / (1 + falls * 0.22);
  BattleHud get hud => (name: foe.name, hearts: hearts, left: math.max(0, need - hits), need: need);

  /// Bola que se puede devolver ahora mismo, o null.
  Ember? near;

  /// Rastro de quien juega: el vecino pisa donde él pisó y no atraviesa la fuente.
  final _crumbs = List.generate(40, (_) => Pos());
  int _first = 0, _last = 0;

  void update(double dt, Player p) {
    _time += dt;
    if (_safe > 0) _safe -= dt;
    if (_shield > 0) _shield -= dt;
    if (_stun > 0) _stun -= dt;
    _fly(dt, p.pos);
    if (round == Round.llega && _time > 3.2) _begin(Round.primera);
    if (round == Round.escolta) _escort(dt, p);
    if (round != Round.llega && round != Round.fin) _shoot(dt, p.pos);
    near = null;
    var close = reach;
    for (var i = 0; i < embers.length; i++) {
      final e = embers[i];
      if (!e.live) continue;
      _move(e, dt, p);
      if (!e.live || e.back) continue;
      final d = _distance(e.pos, p.pos, 1);
      if (d < close) {
        close = d;
        near = e;
      }
    }
  }

  /// Un tajo: devuelve lo que haya cerca. true si devolvió algo.
  bool strike() {
    final e = near;
    if (e == null) return false;
    near = null;
    e
      ..back = true
      ..life = 6;
    events
      ..emit(const Moment(Cue.clang))
      ..emit(Sparkle(Spot(e.pos.x, e.pos.y, e.pos.z), 12, 3.5));
    return true;
  }

  void _begin(Round r) {
    round = r;
    hits = 0;
    _next = 1.6;
    _clear();
    if (r == Round.primera) events.emit(Notice(foe.start));
    if (r == Round.furia) {
      hearts = maxHearts;
      events.emit(Notice(foe.mid));
    }
  }

  void _clear() {
    near = null;
    for (final e in embers) {
      e.life = 0;
    }
  }

  // ---------------------------------------------------------------- el contrincante

  /// Se mueve alrededor de la plaza y mira a quien juega.
  void _fly(double dt, Pos p) {
    final away = round == Round.fin ? 1.0 : 0.0, arrive = round == Round.llega ? math.pow(1 - math.min(1, _time / 3), 2).toDouble() : 0.0;
    if (_dive > 0) _dive = math.max(0, _dive - dt / 1.5);
    // Al esconderse cambia de lado mientras no se la ve.
    final hidden = math.sin(_dive * math.pi), snake = foe.style == Style.asoma;
    _angle += (_goal - _angle) * (1 - math.exp(-(snake ? 0.2 + hidden * 7 : 1.1) * dt));
    final r = foe.radius + (snake ? 0 : arrive * 60) + away * 6 + math.max(0, _stun) * (snake ? 1.5 : 4), a = at.yaw + _angle;
    boss
      ..visible = true
      ..flap = 1
      ..pos.set(
        at.x + math.sin(a) * r,
        at.y +
            foe.height +
            (snake ? -arrive * 12 - hidden * 13 - away * 9 : arrive * 22) +
            math.sin(_time * 0.8) * 0.7 +
            math.max(0, _stun) * (snake ? -1.2 : 1.5),
        at.z + math.cos(a) * r,
      );
    final to = angleOf(p.x - boss.pos.x, p.z - boss.pos.z);
    boss
      ..yaw += angleDelta(boss.yaw, to) * (1 - math.exp(-5 * dt)) + (_stun > 0 && !snake ? dt * 9 * _stun : 0)
      ..pitch = damp(boss.pitch, _inhale > 0 ? -0.35 : 0.12, 9, dt)
      ..breathing = _inhale > 0 && _inhale < 0.18;
  }

  void _shoot(double dt, Pos p) {
    if (_stun > 0 || _dive > 0 || at.flatDistance(p.x, p.z) > 40) return;
    if (_inhale > 0) {
      if ((_inhale -= dt) > 0) return;
      _launch(p, 0);
      if (_double) _launch(p, 1);
      _double = false;
      return;
    }
    if ((_next -= dt * _ease) > 0) return;
    _shots++;
    final escort = round == Round.escolta, angry = round == Round.furia;
    _inhale = 0.55;
    _double = angry && hits >= 2 && _shots.isEven;
    _next = escort ? 3.0 : (angry ? 2.1 : 2.6);
    // Cada dos soplidos cambia de sitio, sin irse nunca a la espalda de quien juega.
    if (foe.style == Style.asoma) {
      if (_shots % 3 == 1 && _shots > 1) {
        _dive = 1;
        _inhale = 0;
        _next = 0.5;
        _goal = _angle + (_shots % 2 == 0 ? 1 : -1) * (angry ? 2.2 : 1.3);
        events.emit(Moment(foe.kind));
      }
    } else if (_shots.isEven) {
      _goal = (_angle + (_shots % 4 == 0 ? 0.8 : -1.0) * (angry ? 1.2 : 0.8));
      if (foe.sway < math.pi) _goal = _goal.clamp(-foe.sway, foe.sway);
    }
  }

  void _launch(Pos p, int k) {
    for (var i = 0; i < embers.length; i++) {
      final e = embers[i];
      if (e.live) continue;
      final s = math.sin(boss.yaw), c = math.cos(boss.yaw);
      e
        ..back = false
        ..atWard = round == Round.escolta
        ..life = 9
        ..pos.set(boss.pos.x + s * 3.2 + (k == 0 ? 0 : c * 2.4), boss.pos.y + 0.8 + k * 1.2, boss.pos.z + c * 3.2 - (k == 0 ? 0 : s * 2.4));
      final to = e.atWard ? ward!.pos : p, speed = _speed * (k == 0 ? 1 : 0.8);
      final dx = to.x - e.pos.x, dy = to.y + 1 - e.pos.y, dz = to.z - e.pos.z, d = math.max(0.1, math.sqrt(dx * dx + dy * dy + dz * dz));
      e
        ..vx = dx / d * speed
        ..vy = dy / d * speed
        ..vz = dz / d * speed;
      events.emit(const Moment(Cue.puff));
      return;
    }
  }

  double get _speed => (round == Round.furia ? foe.fury : foe.speed) * _ease;

  // ---------------------------------------------------------------- bolas

  static double _distance(Pos a, Pos feet, double up) {
    final dx = a.x - feet.x, dy = a.y - feet.y - up, dz = a.z - feet.z;
    return math.sqrt(dx * dx + dy * dy + dz * dz);
  }

  void _move(Ember e, double dt, Player p) {
    e.life -= dt;
    final target = e.back ? boss.pos : (e.atWard ? ward!.pos : p.pos), up = e.back ? 0.6 : 1.0;
    final dx = target.x - e.pos.x, dy = target.y + up - e.pos.y, dz = target.z - e.pos.z, d = math.max(0.01, math.sqrt(dx * dx + dy * dy + dz * dz));
    if (e.back) {
      const speed = 26.0;
      e
        ..vx = dx / d * speed
        ..vy = dy / d * speed
        ..vz = dz / d * speed;
      if (d < 2.4) return _hurt(e);
    } else {
      // Persigue un poco mientras está lejos; de cerca sigue recta y se puede esquivar.
      if (d > _dodge) {
        final speed = _speed, k = 1 - math.exp(-1.6 * dt);
        e
          ..vx += (dx / d * speed - e.vx) * k
          ..vy += (dy / d * speed - e.vy) * k
          ..vz += (dz / d * speed - e.vz) * k;
      }
      if (d < 0.95) return _impact(e, p.pos);
    }
    e.pos.set(e.pos.x + e.vx * dt, e.pos.y + e.vy * dt, e.pos.z + e.vz * dt);
    if (!e.back && e.pos.y < groundY(e.pos.x, e.pos.z) + 0.25 || e.life <= 0) _fizzle(e);
  }

  void _fizzle(Ember e) {
    e.life = 0;
    events.emit(const Moment(Cue.poof));
  }

  void _hurt(Ember e) {
    e.life = 0;
    _stun = 1.1;
    _inhale = 0;
    _next = math.max(_next, 1.2);
    events
      ..emit(Sparkle(Spot(boss.pos.x, boss.pos.y + 0.5, boss.pos.z), 40, 6))
      ..emit(Moment(foe.kind));
    if (round == Round.escolta) {
      _next = 5;
      return;
    }
    if (++hits < need) return;
    if (round == Round.primera) {
      if (!foe.escort) return _begin(Round.furia);
      _clear();
      round = Round.escolta;
      led = false;
      _next = 3;
      escaping = true;
    } else {
      round = Round.fin;
      _clear();
    }
  }

  void _impact(Ember e, Pos p) {
    e.life = 0;
    final at = Spot(e.pos.x, e.pos.y, e.pos.z);
    // El escudo para solo la primera; luego tarda unos segundos en volver a encenderse. A un vecino lo cubre siempre que se esté cerca.
    final covered = e.atWard ? _distance(ward!.pos, p, 0) < 4.2 : _shield <= 0;
    if (covered) {
      if (!e.atWard) _shield = 6;
      events
        ..emit(const Moment(Cue.clang))
        ..emit(Sparkle(at, 10, 3));
      if (_taught++ == 0) events.emit(const Notice('¡Clonc! El escudo te cubrió. Tarda un poco en volver a brillar.'));
      return;
    }
    if (_safe > 0) return;
    _safe = 1.4;
    events
      ..emit(const Moment(Cue.hurt))
      ..emit(Sparkle(at, 8, 2));
    if (e.atWard) {
      ward!.emote = null;
      events.emit(Notice('¡${ward!.npc.name} necesita que lo cubras! Quédate cerca.'));
    }
    if (--hearts > 0) return;
    hearts = maxHearts;
    falls++;
    hits = math.max(0, hits - 1);
    _next = 4;
    _safe = 3;
    _clear();
    events.emit(Notice(foe.rest));
  }

  // ---------------------------------------------------------------- el vecino

  /// Empieza el rescate, ya contada la escena.
  void beginEscort() {
    final ward = this.ward!;
    round = Round.escolta;
    escaping = false;
    led = false;
    _next = 2.4;
    _first = _last = 0;
    ward
      ..mode = NpcMode.guiado
      ..speed = 0
      ..yaw = angleOf(-toy.x, -toy.z)
      ..pos.set(toy.x, groundY(toy.x, toy.z), toy.z);
    events.emit(Notice('¡Corre! ¡Protege a ${ward.npc.name}!'));
  }

  void _escort(double dt, Player p) {
    if (escaping) return;
    final ward = this.ward!, w = ward.pos, d = _distance(w, p.pos, 0);
    if (!led) {
      ward.speed = 0;
      if (d > 2.4) return;
      led = true;
      _first = _last = 0;
      events
        ..emit(Notice('¡${ward.npc.name} te sigue! ¡Al refugio!'))
        ..emit(const Moment(Cue.talk));
    }
    final last = _crumbs[(_last - 1) % _crumbs.length];
    if (_first == _last || math.pow(last.x - p.pos.x, 2) + math.pow(last.z - p.pos.z, 2) > 0.6) {
      _crumbs[_last % _crumbs.length].set(p.pos.x, p.pos.y, p.pos.z);
      if (++_last - _first > _crumbs.length) _first++;
    }
    final to = _crumbs[_first % _crumbs.length], dx = to.x - w.x, dz = to.z - w.z, left = math.sqrt(dx * dx + dz * dz);
    if (left < 0.3 && _last - _first > 1) _first++;
    if (d < 1.7 || left < 0.05) {
      ward.speed = 0;
    } else {
      final step = math.min(left, (d > 6 ? 7.5 : 5.6) * dt);
      ward.speed = step / dt;
      w
        ..x += dx / left * step
        ..z += dz / left * step;
      w.y = damp(w.y, groundY(w.x, w.z), 16, dt);
      ward.yaw += angleDelta(ward.yaw, angleOf(dx, dz)) * (1 - math.exp(-12 * dt));
    }
    if (door.flatDistance(w.x, w.z) > 3.4) return;
    ward
      ..mode = NpcMode.dentro
      ..speed = 0;
    events
      ..emit(Notice('¡${ward.npc.name} está a salvo! ¡Y su patito también!'))
      ..emit(const Moment(Cue.quest))
      ..emit(Sparkle(Spot(door.x, door.y + 1.4, door.z), 24, 4));
    _begin(Round.furia);
  }

  /// Segundos desde el último golpe dado, para que la escena final no corte el festejo.
  bool ended(double dt) => round == Round.fin && (_calm += dt) > 1.6;
}
