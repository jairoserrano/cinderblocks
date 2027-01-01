import 'dart:math' as math;

import '../events.dart';
import '../geom.dart';
import '../player/player.dart';
import '../story/story.dart';
import 'flyer.dart';
import 'foes.dart';
import 'worlds.dart' show angleOf;

export 'foes.dart';

/// Por dónde va una batalla.
enum Round {
  /// Llega y ocupa su sitio.
  llega,
  pelea,

  /// Pixel salió del refugio: hay que traerlo de vuelta.
  escolta,

  /// Se acabó.
  fin,
}

/// Una bola encendida. Va hacia alguien o, devuelta con la espada, hacia quien la lanzó.
class Ember {
  final pos = Pos();
  double vx = 0, vy = 0, vz = 0;
  double life = 0;
  bool back = false;

  /// Va a por el vecino y no a por quien juega; las de los lados de un abanico no persiguen.
  bool atWard = false, straight = false;
  bool get live => life > 0;
}

/// Una onda por el suelo: se salta.
class Shock {
  double x = 0, y = 0, z = 0, r = -1;
  bool hit = false;
  bool get live => r >= 0;
}

/// Algo que cae donde está su sombra. [t] 0..1; al llegar a 1, ¡pum!
class Falling {
  double x = 0, y = 0, z = 0, t = -1;
  bool get live => t >= 0;
}

/// Qué está haciendo quien pelea.
enum _Act { ronda, avisa, embiste, acecha, cansa }

/// Lo que enseña el marcador. Es un registro: dos iguales no repintan nada.
typedef BattleHud = ({String name, String title, int hearts, int hp, int health, bool tired});

/// Una batalla. Cada golpe quita una cantidad al azar. No hay forma de perderla: si se acaban los corazones se respira y se
/// sigue; el jefe recupera un poco, pero va más despacio. Sin nada visual y sin reservar memoria en el bucle.
class Battle {
  Battle(
    this.events,
    this.foe,
    this.boss, {
    required this.groundY,
    this.at = const Spot(0, 0, 0),
    this.shielded = true,
    this.replay = false,
    this.ward,
    this.toy = const Spot(0, 0, 0),
    this.door = const Spot(0, 0, 0),
    math.Random? random,
  }) : hp = foe.health,
       _random = random ?? math.Random() {
    boss
      ..visible = true
      ..flap = foe.style == Style.pisa ? 0 : 1
      ..yaw = at.yaw + math.pi;
    final far = foe.style == Style.vuela ? foe.radius + 34 : foe.radius;
    boss.pos.set(at.x + math.sin(at.yaw) * far, switch (foe.style) {
      Style.vuela => at.y + foe.height + 14,
      Style.asoma => at.y - 9,
      Style.pisa => at.y,
    }, at.z + math.cos(at.yaw) * far);
  }

  final EventBus events;
  final Foe foe;
  final Flyer boss;
  final math.Random _random;

  /// Centro del sitio donde se pelea; mira hacia donde suele estar el contrincante.
  final Spot at;

  /// Si ya se tiene escudo, y si es por jugar.
  final bool shielded, replay;

  /// El vecino que se escapa del refugio, dónde está lo que fue a buscar y a dónde hay que devolverlo.
  final NpcState? ward;
  final Spot toy, door;
  final double Function(double x, double z) groundY;

  static const maxHearts = 4, reach = 7.0, _dodge = 4.5, rest = 4.6, stamina = 3, _dashTime = 0.85;

  Round round = Round.llega;
  int hearts = maxHearts, hp;

  /// Veces que se acabaron los corazones: cada una lo hace todo un poco más lento.
  int falls = 0;

  /// El vecino ya va detrás de quien juega.
  bool led = false;

  /// Hay que enseñar cómo se escapa el vecino; la aventura lo pone a false al hacerlo.
  bool escaping = false;
  final embers = List.generate(6, (_) => Ember()), shocks = List.generate(3, (_) => Shock()), falling = List.generate(7, (_) => Falling());

  /// Por dónde va a cruzar: de (x0, z0) a (x1, z1). [dash] 0..1 = avisando o cruzando; -1 = no.
  double dashX0 = 0, dashZ0 = 0, dashX1 = 0, dashZ1 = 0, dash = -1;

  /// Dónde va a salir. [ambush] 0..1 mientras se acerca; -1 = no.
  double ambushX = 0, ambushZ = 0, ambush = -1;

  _Act _act = _Act.ronda;
  Move _move = Move.bola;
  double _time = 0, _angle = 0, _goal = 0, _next = 1.6, _left = 0, _stun = 0, _safe = 0, _shield = 0, _calm = 0, _dive = 0, _cool = 0, _lock = 0;
  int _turn = 0, _count = 0, _taught = 0, _phase = 0;
  bool _escorted = false, _burst = false;

  /// 0..1 justo después de recibir un golpe, para que la vista lo note.
  double get stun => math.min(1, _stun);
  bool get tired => _act == _Act.cansa && round == Round.pelea;

  /// 0, 1 o 2 según la salud que le queda.
  int get phase => _phase;
  double get _ease => 1 / (1 + falls * 0.16);
  BattleHud get hud => (name: foe.name, title: foe.title, hearts: hearts, hp: hp, health: foe.health, tired: tired);

  /// Bola que se puede devolver ahora mismo, o null.
  Ember? near;

  /// Está a tiro de espada.
  bool close = false;

  /// Lo que pide atención ahora: la bola que viene o el jefe agotado; null = nada.
  Object? get target => near ?? (close && tired ? this : null);

  /// Rastro de quien juega: el vecino pisa donde él pisó y no atraviesa la fuente.
  final _crumbs = List.generate(40, (_) => Pos());
  int _first = 0, _last = 0;

  void update(double dt, Player p) {
    _time += dt;
    if (_safe > 0) _safe -= dt;
    if (_shield > 0) _shield -= dt;
    if (_stun > 0) _stun -= dt;
    if (_cool > 0) _cool -= dt;
    if (round == Round.llega && _time > 2.2) {
      round = Round.pelea;
      _next = 1.0;
      events.emit(Notice(foe.start));
    }
    if (round == Round.escolta) _escort(dt, p);
    _think(dt, p.pos);
    _pose(dt, p.pos);
    _touch(p);
    near = null;
    var closest = reach;
    for (var i = 0; i < embers.length; i++) {
      final e = embers[i];
      if (!e.live) continue;
      _fly(e, dt, p);
      if (!e.live || e.back) continue;
      final d = _distance(e.pos, p.pos, 1);
      if (d < closest) {
        closest = d;
        near = e;
      }
    }
    _waves(dt, p);
    _fall(dt, p);
  }

  // ---------------------------------------------------------------- la espada

  /// Un tajo: devuelve las bolas que haya cerca o golpea al jefe si está a mano. true si dio a algo.
  bool strike() {
    if (near case final e?) {
      near = null;
      for (var i = 0; i < embers.length; i++) {
        final o = embers[i];
        if (!o.live || o.back || !identical(o, e) && _distance(o.pos, e.pos, 0) > 3.4) continue;
        o
          ..back = true
          ..life = 6;
        events.emit(Sparkle(Spot(o.pos.x, o.pos.y, o.pos.z), 12, 3.5));
      }
      events.emit(const Moment(Cue.clang));
      return true;
    }
    if (!close || round != Round.pelea || _cool > 0) return false;
    _cool = 0.3;
    // De frente y con fuerzas se cubre: hay que esperar a que se canse.
    tired ? _wound(7, 14) : _wound(2, 5);
    return true;
  }

  /// Le quita entre [low] y [high] puntos. De vez en cuando, ¡el doble!
  void _wound(int low, int high) {
    final lucky = _random.nextDouble() < 0.16, help = 1 + falls * 0.15;
    final n = ((low + _random.nextInt(high - low + 1)) * help * (lucky ? 2 : 1)).round();
    hp = math.max(round == Round.escolta || foe.escort && ward != null && !_escorted ? foe.health ~/ 2 : 0, hp - n);
    _stun = math.max(_stun, 0.35);
    final b = boss.pos, y = b.y + (foe.style == Style.pisa || boss.flap < 0.5 ? 2.4 : 0.8);
    events
      ..emit(Blow(Spot(b.x, y, b.z), n, lucky: lucky))
      ..emit(Sparkle(Spot(b.x, y - 0.6, b.z), lucky ? 34 : 14, lucky ? 6 : 4))
      ..emit(Moment(lucky ? Cue.clang : Cue.thud));
    if (hp <= 0) {
      round = Round.fin;
      _act = _Act.cansa;
      _clear();
      events.emit(Moment(foe.kind));
      return;
    }
    if (foe.escort && ward != null && !_escorted && hp <= foe.health ~/ 2) {
      _escorted = true;
      _clear();
      round = Round.escolta;
      _act = _Act.ronda;
      led = false;
      _next = 3;
      escaping = true;
      return;
    }
    final now = hp * 3 > foe.health * 2 ? 0 : (hp * 3 > foe.health ? 1 : 2);
    if (now <= _phase) return;
    _phase = now;
    events
      ..emit(Notice(now == 1 ? foe.mid : foe.last))
      ..emit(Moment(foe.kind));
  }

  void _clear() {
    near = null;
    dash = ambush = -1;
    for (final e in embers) {
      e.life = 0;
    }
    for (final s in shocks) {
      s.r = -1;
    }
    for (final f in falling) {
      f.t = -1;
    }
  }

  // ---------------------------------------------------------------- lo que decide

  void _think(double dt, Pos p) {
    if (round == Round.llega || round == Round.fin) return;
    if (_dive > 0) return;
    switch (_act) {
      case _Act.ronda:
        if (_stun > 0 || at.flatDistance(p.x, p.z) > 34 || (_next -= dt * _ease) > 0) return;
        if (round == Round.escolta) return _announce(Move.bola, 0.6);
        if (_count >= stamina + _phase) return _tire();
        _count++;
        final list = foe.moves[_phase];
        _announce(list[_turn++ % list.length], 0.75);
      case _Act.avisa:
        // La línea sigue a quien juega y se queda quieta un poco antes: hay tiempo de apartarse.
        if (_move == Move.embestida && _left > 0.35) _lock = angleOf(p.x - boss.pos.x, p.z - boss.pos.z);
        if (_move == Move.embestida) _aim(boss.pos.x, boss.pos.z, _lock);
        if ((_left -= dt * _ease) <= 0) _release(p);
      case _Act.embiste:
        dash = math.min(1, dash + dt * _ease / _dashTime);
        if (dash >= 1) _settle();
      case _Act.acecha:
        _stalk(dt, p);
      case _Act.cansa:
        if ((_left -= dt) > 0) return;
        _act = _Act.ronda;
        _count = 0;
        _next = 0.8;
        _wander(1.2);
        events.emit(Moment(foe.kind));
    }
  }

  void _announce(Move m, double wait) {
    _move = m;
    _act = _Act.avisa;
    _left = wait;
    final b = boss.pos;
    if (m == Move.emboscada) {
      _act = _Act.acecha;
      ambush = 0;
      _burst = false;
      events.emit(const Moment(Cue.rumble));
    } else if (m == Move.embestida) {
      _left = 1.05;
      dash = 0;
      events.emit(Moment(foe.kind));
    } else if (m == Move.lluvia) {
      events.emit(const Moment(Cue.magic));
    }
    dashX0 = b.x;
    dashZ0 = b.z;
  }

  void _release(Pos p) {
    final angry = _phase + 1;
    switch (_move) {
      case Move.bola:
        _launch(p, 0);
      case Move.abanico:
        _launch(p, 0);
        _launch(p, 0.34);
        _launch(p, -0.34);
      case Move.onda:
        for (final s in shocks) {
          if (s.live) continue;
          final b = boss.pos;
          s
            ..x = b.x
            ..z = b.z
            ..y = at.y
            ..r = 0.6
            ..hit = false;
          break;
        }
        events
          ..emit(const Moment(Cue.slam))
          ..emit(Sparkle(Spot(boss.pos.x, at.y + 0.3, boss.pos.z), 30, 6));
      case Move.lluvia:
        _pour(p, 2 + angry);
      case Move.embestida:
        _aim(boss.pos.x, boss.pos.z, _lock);
        dash = 0;
        _act = _Act.embiste;
        events.emit(const Moment(Cue.slash));
        return;
      case Move.emboscada:
        return;
    }
    _settle();
  }

  /// Cruza la arena por donde está quien juega y acaba al otro lado.
  void _aim(double x, double z, double a) {
    dashX0 = x;
    dashZ0 = z;
    // Hasta el borde: la distancia desde aquí a la circunferencia, en esa dirección.
    final r = math.min(foe.radius, 11.0), dx = math.sin(a), dz = math.cos(a), ox = x - at.x, oz = z - at.z, b = ox * dx + oz * dz;
    final inside = b * b - ox * ox - oz * oz + r * r, far = inside > 0 ? -b + math.sqrt(inside) : 14.0;
    dashX1 = x + dx * math.max(6, far);
    dashZ1 = z + dz * math.max(6, far);
  }

  /// Acaba lo que hacía y piensa lo siguiente.
  void _settle() {
    if (_act == _Act.embiste) _angle = angleDelta(at.yaw, angleOf(dashX1 - at.x, dashZ1 - at.z));
    _act = _Act.ronda;
    dash = -1;
    _next = round == Round.escolta ? 2.4 : 1.25 - _phase * 0.25;
    if (foe.style == Style.asoma && _move != Move.emboscada && _turn.isEven) {
      _dive = 1;
      _wander(2.0);
    } else {
      _wander(foe.style == Style.pisa ? 1.1 : 0.9);
    }
  }

  /// Otro sitio desde donde atacar, sin irse a la espalda de quien juega.
  void _wander(double most) {
    _goal = (_angle + (_random.nextBool() ? 1 : -1) * most * (0.6 + 0.4 * _random.nextDouble()));
    if (foe.style != Style.pisa) _goal = _goal.clamp(-1.5, 1.5);
  }

  void _tire() {
    _act = _Act.cansa;
    _left = 4.4 + falls * 0.6;
    events.emit(const Moment(Cue.poof));
    if (_taught & 2 == 0) {
      _taught |= 2;
      events.emit(Notice('¡${foe.name} se cansó! ¡Corre y golpea!'));
    }
  }

  // ---------------------------------------------------------------- cómo se mueve

  void _pose(double dt, Pos p) {
    final b = boss.pos, calm = _act == _Act.cansa, ground = foe.style == Style.pisa;
    if (_dive > 0) _dive = math.max(0, _dive - dt / 1.5);
    final hidden = math.sin(_dive * math.pi);
    _angle += angleDelta(_angle, _goal) * (1 - math.exp(-(foe.style == Style.asoma ? 0.2 + hidden * 7 : (ground ? 1.4 : 1.0)) * dt));
    final a = at.yaw + _angle, x0 = b.x, z0 = b.z;
    var follow = true;
    if (_act == _Act.embiste) {
      final k = dash * dash * (3 - 2 * dash), want = lerp(foe.height, 0.9, math.sin(k * math.pi));
      b.set(lerp(dashX0, dashX1, k), at.y + (ground ? math.sin(k * math.pi) * 0.5 : want), lerp(dashZ0, dashZ1, k));
      boss.yaw += angleDelta(boss.yaw, angleOf(dashX1 - dashX0, dashZ1 - dashZ0)) * (1 - math.exp(-14 * dt));
      follow = false;
    } else if (_act == _Act.acecha) {
      follow = false;
    } else {
      var r = foe.radius, y = at.y + foe.height - hidden * 13;
      if (calm) {
        r = math.min(rest, foe.radius);
        y = at.y + foe.low;
      } else if (foe.style == Style.vuela) {
        y += math.sin(_time * 0.8) * 0.5;
      }
      final k = 1 - math.exp(-(round == Round.llega ? 1.7 : (calm ? 3.2 : (ground ? 2.4 : 2.8 + hidden * 8))) * dt);
      // Al avisar de una embestida, retrocede un paso.
      if (_act == _Act.avisa && _move == Move.embestida) r += 1.2;
      b.set(b.x + (at.x + math.sin(a) * r - b.x) * k, b.y + (y - b.y) * k, b.z + (at.z + math.cos(a) * r - b.z) * k);
      // El salto antes de golpear el suelo.
      if (_act == _Act.avisa && _move == Move.onda) {
        final u = 1 - (_left / 0.75).clamp(0.0, 1.0);
        b.y = (foe.style == Style.pisa ? at.y : b.y) + (ground ? math.sin(u * math.pi) * 1.9 : 0);
      }
    }
    if (follow) boss.yaw += angleDelta(boss.yaw, angleOf(p.x - b.x, p.z - b.z)) * (1 - math.exp(-(calm ? 2 : 6) * dt));
    final warn = _act == _Act.avisa, moved = math.sqrt((b.x - x0) * (b.x - x0) + (b.z - z0) * (b.z - z0)) / math.max(dt, 1e-4);
    boss
      ..visible = true
      ..stride = damp(boss.stride, math.min(16, moved), 8, dt)
      ..flap = ground ? 0 : damp(boss.flap, calm ? 0 : 1, 5, dt)
      ..tired = damp(boss.tired, calm ? 1 : 0, 6, dt)
      ..raise = damp(boss.raise, warn && (_move == Move.onda || _move == Move.lluvia) || _act == _Act.embiste ? 1 : 0, 11, dt)
      ..jaw = damp(boss.jaw, warn || _act == _Act.acecha || _act == _Act.embiste || round == Round.llega && _time > 1 ? 1 : 0, 10, dt)
      ..pitch = damp(
        boss.pitch,
        switch (foe.style) {
          Style.pisa => 0,
          Style.asoma => calm ? 0.35 : (warn ? -0.3 : 0.08),
          Style.vuela => calm ? 0.12 : (warn ? -0.35 : 0.1),
        },
        9,
        dt,
      )
      ..breathing = foe.style == Style.vuela && (warn && _left < 0.2 || _act == _Act.embiste);
  }

  /// Bajo el suelo va detrás de quien juega; luego se queda quieto un instante... y sale.
  void _stalk(double dt, Pos p) {
    final b = boss.pos;
    ambush += dt * _ease / 1.75;
    if (ambush < 0.62) {
      final k = 1 - math.exp(-6 * dt);
      if (ambush < 0.2) {
        ambushX = b.x;
        ambushZ = b.z;
      }
      ambushX += (p.x - ambushX) * k;
      ambushZ += (p.z - ambushZ) * k;
    }
    if (ambush < 0.92) {
      b.y = damp(b.y, at.y - 9, 5, dt);
      if (b.y < at.y - 5) b.set(ambushX, b.y, ambushZ);
      return;
    }
    if (!_burst) {
      _burst = true;
      events
        ..emit(const Moment(Cue.slam))
        ..emit(Moment(foe.kind))
        ..emit(Sparkle(Spot(ambushX, at.y + 0.4, ambushZ), 44, 7));
      final dx = p.x - ambushX, dz = p.z - ambushZ;
      if (dx * dx + dz * dz < 5.6 && p.y - at.y < 3) {
        _harm(Spot(p.x, p.y + 1, p.z));
        // Asoma a su lado, hacia el centro: nunca con quien juega dentro.
        final to = angleOf(at.x - p.x, at.z - p.z);
        ambushX = p.x + math.sin(to) * 3;
        ambushZ = p.z + math.cos(to) * 3;
      }
      b.set(ambushX, at.y - 5, ambushZ);
    }
    // Sale de golpe, se queda un momento arriba y vuelve a su orilla.
    final up = ((ambush - 0.92) / 0.55).clamp(0.0, 1.0);
    b.set(ambushX, at.y - 5 + math.sin(math.min(1, up * 1.35) * math.pi / 2) * (foe.height + 5), ambushZ);
    boss.yaw += angleDelta(boss.yaw, angleOf(p.x - b.x, p.z - b.z)) * (1 - math.exp(-9 * dt));
    if (up < 1) return;
    ambush = -1;
    _dive = 0.62;
    _settle();
  }

  /// A mano o no; y nadie se mete dentro de nadie.
  void _touch(Player p) {
    final dx = p.pos.x - boss.pos.x, dz = p.pos.z - boss.pos.z, d = math.sqrt(dx * dx + dz * dz), up = boss.pos.y - p.pos.y;
    close = d < foe.reach && up < 2.6 && up > -2.5 && round == Round.pelea;
    if (_act == _Act.embiste && d < 1.9 && up < 2.2 && up > -1.5) _harm(Spot(p.pos.x, p.pos.y + 1, p.pos.z));
    if (d < 1.7 && d > 0.05 && up < 2 && up > -2 && round == Round.pelea && _act != _Act.embiste) {
      final k = (1.7 - d) / d;
      p.pos
        ..x += dx * k
        ..z += dz * k;
    }
  }

  // ---------------------------------------------------------------- bolas

  void _launch(Pos p, double aside) {
    for (var i = 0; i < embers.length; i++) {
      final e = embers[i];
      if (e.live) continue;
      final s = math.sin(boss.yaw), c = math.cos(boss.yaw), ahead = foe.style == Style.vuela && foe.radius > 9 ? 3.2 : 1.6;
      e
        ..back = false
        ..atWard = round == Round.escolta
        ..straight = aside != 0
        ..life = 8
        ..pos.set(boss.pos.x + s * ahead, boss.pos.y + (foe.style == Style.pisa ? 2.2 : 0.8), boss.pos.z + c * ahead);
      final to = e.atWard ? ward!.pos : p, speed = _speed;
      final dx = to.x - e.pos.x, dy = to.y + 1 - e.pos.y, dz = to.z - e.pos.z, d = math.max(0.1, math.sqrt(dx * dx + dy * dy + dz * dz));
      final cos = math.cos(aside), sin = math.sin(aside);
      e
        ..vx = (dx * cos + dz * sin) / d * speed
        ..vy = dy / d * speed
        ..vz = (dz * cos - dx * sin) / d * speed;
      events.emit(const Moment(Cue.puff));
      return;
    }
  }

  double get _speed => lerp(foe.speed, foe.fury, _phase / 2) * _ease;

  static double _distance(Pos a, Pos feet, double up) {
    final dx = a.x - feet.x, dy = a.y - feet.y - up, dz = a.z - feet.z;
    return math.sqrt(dx * dx + dy * dy + dz * dz);
  }

  void _fly(Ember e, double dt, Player p) {
    e.life -= dt;
    final target = e.back ? boss.pos : (e.atWard ? ward!.pos : p.pos), up = e.back ? 0.6 : 1.0;
    final dx = target.x - e.pos.x, dy = target.y + up - e.pos.y, dz = target.z - e.pos.z, d = math.max(0.01, math.sqrt(dx * dx + dy * dy + dz * dz));
    if (e.back) {
      const speed = 26.0;
      e
        ..vx = dx / d * speed
        ..vy = dy / d * speed
        ..vz = dz / d * speed;
      if (d < 2.4) {
        e.life = 0;
        return _returned();
      }
    } else {
      // Persigue un poco mientras está lejos; de cerca sigue recta y se puede esquivar.
      if (d > _dodge && !e.straight) {
        final speed = _speed, k = 1 - math.exp(-1.6 * dt);
        e
          ..vx += (dx / d * speed - e.vx) * k
          ..vy += (dy / d * speed - e.vy) * k
          ..vz += (dz / d * speed - e.vz) * k;
      }
      if (d < 0.95) {
        e.life = 0;
        return e.atWard ? _guard(Spot(e.pos.x, e.pos.y, e.pos.z), p.pos) : _harm(Spot(e.pos.x, e.pos.y, e.pos.z));
      }
    }
    e.pos.set(e.pos.x + e.vx * dt, e.pos.y + e.vy * dt, e.pos.z + e.vz * dt);
    if (!e.back && e.pos.y < groundY(e.pos.x, e.pos.z) + 0.25 || e.life <= 0) {
      e.life = 0;
      events.emit(const Moment(Cue.poof));
    }
  }

  /// Le llega una bola devuelta.
  void _returned() {
    if (round == Round.fin) return;
    if (round == Round.escolta) {
      _stun = 1.1;
      _next = 4.5;
      events.emit(Moment(foe.kind));
      return;
    }
    _wound(8, 17);
    if (round != Round.pelea) return;
    _stun = 0.9;
    // Un buen golpe lo hace pensárselo.
    if (_act == _Act.avisa && _move != Move.embestida) _settle();
    _next = math.max(_next, 0.9);
  }

  // ---------------------------------------------------------------- ondas y lluvia

  void _waves(double dt, Player p) {
    for (var i = 0; i < shocks.length; i++) {
      final s = shocks[i];
      if (!s.live) continue;
      s.r += (7.5 + _phase) * _ease * dt;
      if (s.r > 15) {
        s.r = -1;
        continue;
      }
      if (s.hit) continue;
      final dx = p.pos.x - s.x, dz = p.pos.z - s.z;
      if ((math.sqrt(dx * dx + dz * dz) - s.r).abs() > 0.45 || p.pos.y - s.y > 0.5) continue;
      s.hit = true;
      _harm(Spot(p.pos.x, p.pos.y + 0.6, p.pos.z));
    }
  }

  void _pour(Pos p, int count) {
    for (var i = 0; i < falling.length; i++) {
      final f = falling[i];
      if (f.live || count <= 0) continue;
      count--;
      // La primera, donde se está; las demás, alrededor.
      final a = _random.nextDouble() * tau, r = i == 0 ? 0.0 : 2.4 + _random.nextDouble() * 4.2;
      f
        ..x = p.x + math.sin(a) * r
        ..z = p.z + math.cos(a) * r
        ..t = 0;
      final g = groundY(f.x, f.z);
      f.y = g < at.y - 3 ? at.y : g;
    }
  }

  void _fall(double dt, Player p) {
    for (var i = 0; i < falling.length; i++) {
      final f = falling[i];
      if (!f.live) continue;
      // Un pelín escalonadas.
      f.t += dt * _ease / (1.25 + i * 0.14);
      if (f.t < 1) continue;
      f.t = -1;
      events
        ..emit(const Moment(Cue.thud))
        ..emit(Sparkle(Spot(f.x, f.y + 0.3, f.z), 12, 4));
      final dx = p.pos.x - f.x, dz = p.pos.z - f.z;
      if (dx * dx + dz * dz < 2.1 && p.pos.y - f.y < 2.2) _harm(Spot(p.pos.x, p.pos.y + 1, p.pos.z));
    }
  }

  // ---------------------------------------------------------------- corazones

  /// El escudo para solo el primer golpe; luego tarda unos segundos en volver a encenderse.
  void _harm(Spot where) {
    if (_safe > 0 || round != Round.pelea && round != Round.escolta) return;
    if (shielded && _shield <= 0) {
      _shield = 9;
      _safe = 0.7;
      events
        ..emit(const Moment(Cue.clang))
        ..emit(Sparkle(where, 10, 3));
      if (_taught & 1 == 0) {
        _taught |= 1;
        events.emit(const Notice('¡Clonc! El escudo te cubrió. Tarda un poco en volver a brillar.'));
      }
      return;
    }
    _lose(where);
  }

  /// A un vecino lo cubre siempre que se esté cerca.
  void _guard(Spot where, Pos p) {
    if (_distance(ward!.pos, p, 0) < 4.2) {
      events
        ..emit(const Moment(Cue.clang))
        ..emit(Sparkle(where, 10, 3));
      return;
    }
    if (_safe > 0) return;
    events.emit(Notice('¡${ward!.npc.name} necesita que lo cubras! Quédate cerca.'));
    _lose(where);
  }

  void _lose(Spot where) {
    _safe = 1.5;
    events
      ..emit(const Moment(Cue.hurt))
      ..emit(Sparkle(where, 8, 2));
    if (--hearts > 0) return;
    hearts = maxHearts;
    falls++;
    _safe = 3;
    _clear();
    // El jefe también respira, sin volver a la fase de antes.
    final top = _phase == 0 ? foe.health : (_phase == 1 ? foe.health * 2 ~/ 3 : foe.health ~/ 3);
    hp = math.max(hp, math.min(top, hp + foe.health ~/ 10));
    _act = _Act.ronda;
    _count = 0;
    _next = 3.4;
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
    _clear();
    hearts = maxHearts;
    round = Round.pelea;
    _count = 0;
    _next = 1.6;
    _phase = 1;
    events.emit(Notice(foe.mid));
  }

  /// Segundos desde el último golpe dado, para que la escena final no corte el festejo.
  bool ended(double dt) => round == Round.fin && (_calm += dt) > 1.8;
}
