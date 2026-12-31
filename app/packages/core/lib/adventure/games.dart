import 'dart:math' as math;

import '../events.dart';
import '../geom.dart';
import '../player/player.dart';
import 'flyer.dart';

/// Lo que enseña el marcador de un minijuego. [goal] 0 = no hay tope.
typedef GameHud = ({String name, int score, int goal, int seconds});

/// Algo a lo que se juega un ratito en el pueblo. Sin nada visual.
abstract class Minigame {
  Minigame(this.events, this.seconds);
  final EventBus events;
  double seconds;
  int score = 0;

  /// Con qué nombre se guarda la mejor marca.
  String get id;
  String get name;
  int get goal => 0;
  bool get over => seconds <= 0;

  /// Puntos con los que se gana una moneda.
  int get prize;
  GameHud get hud => (name: name, score: score, goal: goal, seconds: math.max(0, seconds.ceil()));
}

/// Una estrella que cae despacito.
class FallingStar {
  double x = 0, y = -99, z = 0, speed = 0;
  bool gold = false;
  bool get live => y > -50;
}

/// Lluvia de estrellas: hay que estar debajo cuando llegan.
class StarRain extends Minigame {
  StarRain(EventBus events, this.random) : super(events, 45);
  final math.Random random;
  final stars = List.generate(12, (_) => FallingStar());
  double _next = 0.4;
  int _made = 0;
  static const inner = 4.6, outer = 12.5, top = 15.0, _reach = 1.7;
  @override
  String get id => 'lluvia';
  @override
  String get name => 'Lluvia de estrellas';
  @override
  int get prize => 12;

  void update(double dt, Player p) {
    seconds -= dt;
    if ((_next -= dt) <= 0 && seconds > 3) {
      // Cada vez un poco más seguidas.
      _next = 0.62 + 0.5 * seconds / 45;
      _drop(p.pos);
    }
    for (var i = 0; i < stars.length; i++) {
      final s = stars[i];
      if (!s.live) continue;
      s.y -= s.speed * dt;
      final dx = s.x - p.pos.x, dz = s.z - p.pos.z, up = s.y - p.pos.y;
      if (dx * dx + dz * dz < _reach * _reach && up < 2.5 && up > -0.4) {
        score += s.gold ? 3 : 1;
        events
          ..emit(Moment(s.gold ? Cue.star : Cue.spark))
          ..emit(Sparkle(Spot(s.x, s.y, s.z), s.gold ? 18 : 8, s.gold ? 3.4 : 2.2));
        s.y = -99;
      } else if (s.y < 0.2) {
        events.emit(Sparkle(Spot(s.x, 0.3, s.z), 3, 1.2));
        s.y = -99;
      }
    }
  }

  void _drop(Pos p) {
    for (final s in stars) {
      if (s.live) continue;
      s.gold = ++_made % 7 == 0;
      s.speed = (s.gold ? 5.4 : 4.0) + random.nextDouble() * 1.2;
      // A una carrera de distancia: siempre se puede llegar.
      for (var tries = 0; tries < 20; tries++) {
        final a = random.nextDouble() * tau, r = inner + random.nextDouble() * (outer - inner);
        s
          ..x = math.sin(a) * r
          ..z = math.cos(a) * r;
        final d = Spot(s.x, 0, s.z).flatDistance(p.x, p.z);
        if (d > 2.5 && d < 13) break;
      }
      s.y = top;
      return;
    }
  }
}

/// Un aro en el cielo. El valor de yaw es hacia donde se cruza.
class Hoop {
  Hoop(this.at);
  final Spot at;
  bool taken = false;
}

/// Un vuelo a lomos de Tizón por los aros del cielo del pueblo.
class Ride extends Minigame {
  Ride(EventBus events, this.dragon) : super(events, 80) {
    dragon
      ..pos.set(hoops.first.at.x - math.sin(hoops.first.at.yaw) * 30, 12, hoops.first.at.z - math.cos(hoops.first.at.yaw) * 30)
      ..yaw = hoops.first.at.yaw
      ..pitch = 0
      ..visible = true
      ..flap = 1
      ..rainbow = true
      ..breathing = false;
  }
  final Flyer dragon;
  static const radius = 2.7, speed = 12.5, _low = 9.0, _high = 42.0, _far = 105.0;

  /// Una vuelta al pueblo que sube y baja como una ola.
  final hoops = [
    for (var i = 0; i < 12; i++)
      if (_path(i / 12) case final a)
        if (_path((i + 0.05) / 12) case final b) Hoop(Spot(a.x, a.y, a.z, math.atan2(b.x - a.x, b.z - a.z))),
  ];
  static Spot _path(double t) {
    final a = t * tau + 2.4, r = 50 + 9 * math.sin(a * 3);
    return Spot(math.sin(a) * r, 27 + 7 * math.sin(a * 2 - 0.05), math.cos(a) * r);
  }

  /// Los sitios de los aros, para probarlos.
  static Iterable<Spot> get spots => [for (var i = 0; i < 12; i++) _path(i / 12)];

  double _turn = 0, _climb = 0, _shine = 0;
  bool landed = false;
  @override
  String get id => 'vuelo';
  @override
  String get name => 'Vuelo con Tizón';
  @override
  int get goal => hoops.length;
  @override
  int get prize => hoops.length;
  @override
  bool get over => landed || seconds <= 0 || score == hoops.length && _shine <= 0;

  /// El aro sin cruzar más cercano, o null.
  Hoop? get next {
    Hoop? best;
    var d = 1e9;
    for (var i = 0; i < hoops.length; i++) {
      final h = hoops[i];
      if (h.taken) continue;
      final q = h.at.flatDistance(dragon.pos.x, dragon.pos.z);
      // Los que quedan a la espalda cuentan como más lejanos.
      final ahead = (h.at.x - dragon.pos.x) * math.sin(dragon.yaw) + (h.at.z - dragon.pos.z) * math.cos(dragon.yaw);
      if ((ahead < 0 ? q + 40 : q) < d) {
        d = ahead < 0 ? q + 40 : q;
        best = h;
      }
    }
    return best;
  }

  /// [right] y [up] en -1..1.
  void update(double dt, double right, double up) {
    seconds -= dt;
    if (_shine > 0) _shine -= dt;
    final p = dragon.pos, out = math.sqrt(p.x * p.x + p.z * p.z);
    var steer = -right;
    // Al alejarse demasiado, Tizón da la vuelta solo.
    if (out > _far) steer = angleDelta(dragon.yaw, math.atan2(-p.x, -p.z)).clamp(-1.0, 1.0);
    _turn = damp(_turn, steer * 1.25, 4, dt);
    _climb = damp(_climb, up * 7.5, 3, dt);
    dragon.yaw += _turn * dt;
    final y = (p.y + _climb * dt).clamp(_low, _high);
    if (y == _low || y == _high) _climb = 0;
    p.set(p.x + math.sin(dragon.yaw) * speed * dt, y, p.z + math.cos(dragon.yaw) * speed * dt);
    dragon.pitch = damp(dragon.pitch, -_climb * 0.055, 6, dt);
    for (var i = 0; i < hoops.length; i++) {
      final h = hoops[i];
      if (h.taken || _distance(h.at, p) > radius + 0.9) continue;
      h.taken = true;
      score++;
      _shine = 0.9;
      events
        ..emit(Moment(score == hoops.length ? Cue.win : Cue.checkpoint))
        ..emit(Sparkle(h.at, 26, 5));
    }
  }

  static double _distance(Spot a, Pos p) => math.sqrt((a.x - p.x) * (a.x - p.x) + (a.y - p.y) * (a.y - p.y) + (a.z - p.z) * (a.z - p.z));

  /// Dónde va sentado quien monta.
  void seat(Pos out) {
    final s = math.sin(dragon.yaw), c = math.cos(dragon.yaw);
    out.set(dragon.pos.x - s * 0.5, dragon.pos.y + 0.63, dragon.pos.z - c * 0.5);
  }
}

/// Una placa de hielo sobre el mar, a los pies de quien lleva a Copo.
class Floe {
  double x = 0, z = 0, life = 0;
  late final Solid solid = Solid(0, -99, 0, 0, -98, 0);
  static const half = 1.25, seconds = 6.0;
}
