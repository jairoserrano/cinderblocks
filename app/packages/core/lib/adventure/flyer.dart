import 'dart:math' as math;

import '../geom.dart';

/// Un ser grande en la partida (dragón, fénix, serpiente, mono…): dónde está y qué gesto hace. Sin nada visual.
class Flyer {
  final pos = Pos();
  double yaw = 0, pitch = 0;

  /// Ritmo del aleteo, 0 = alas plegadas y patas en el suelo.
  double flap = 1;
  bool visible = false;

  /// Echa ceniza (o, si toca, chispas de colores); [rainbow] = es de los nuestros.
  bool breathing = false, rainbow = false;

  /// 0..1: brazos en alto o a punto de atacar, agotado, y boca abierta. [stride] = metros por segundo que anda.
  double raise = 0, tired = 0, jaw = 0, stride = 0;

  /// Vuela en círculo sobre un punto.
  void circle(double x, double y, double z, double radius, double time) {
    final a = time * 0.32;
    pos.set(x + math.sin(a) * radius, y + math.sin(time * 0.7) * 2.2, z + math.cos(a) * radius);
    yaw = a + math.pi / 2;
    pitch = 0;
    flap = 1;
    visible = true;
    breathing = false;
    calm();
  }

  /// En línea recta de [a] a [b], mirando hacia donde va.
  void fly(Spot a, Spot b, double t) {
    final k = t * t * (3 - 2 * t);
    pos.set(lerp(a.x, b.x, k), lerp(a.y, b.y, k), lerp(a.z, b.z, k));
    yaw = math.atan2(b.x - a.x, b.z - a.z);
    pitch = math.atan2(a.y - b.y, a.flatDistance(b.x, b.z)) * 0.5;
    flap = 1;
    visible = true;
    calm();
  }

  void sit(double x, double y, double z, double yaw) {
    pos.set(x, y, z);
    this.yaw = yaw;
    pitch = 0;
    flap = 0;
    visible = true;
    breathing = false;
    calm();
  }

  void calm() => raise = tired = jaw = stride = 0;
}

/// El vuelo de quien monta: siempre avanza, gira, sube y baja. Cerca del suelo va más despacio.
class Flight {
  Flight(this.body, this.speed, {this.low = 1.2, this.high = 90, this.far = 330});
  final Flyer body;

  /// Alturas sobre el suelo, y hasta dónde se puede alejar del pueblo.
  final double speed, low, high, far;
  double _turn = 0, _climb = 0;

  /// [right] y [up] en -1..1; [floor] = altura de lo que hay debajo; [ahead] = altura de lo que hay delante.
  void update(double dt, double right, double up, {double floor = 0, double ahead = 0}) {
    final p = body.pos, out = math.sqrt(p.x * p.x + p.z * p.z);
    var steer = -right;
    // Al alejarse demasiado, da la vuelta solo.
    if (out > far) steer = angleDelta(body.yaw, math.atan2(-p.x, -p.z)).clamp(-1.0, 1.0);
    final over = p.y - floor, least = math.max(floor, ahead) + low, gentle = far < 200 ? 1.0 : (0.35 + over / 14).clamp(0.35, 1.0);
    _turn = damp(_turn, steer * 1.35, 4, dt);
    _climb = damp(_climb, up * (up < 0 ? 9 : 7.5), 3, dt);
    body.yaw += _turn * dt;
    var y = p.y + _climb * dt;
    // Si se acerca algo alto, sube solo.
    if (y < least) {
      y = math.min(least, math.max(y, p.y + 16 * dt));
      _climb = math.max(0, _climb);
    }
    if (y > floor + high) {
      y = math.max(floor + high, p.y - 10 * dt);
      _climb = math.min(0, _climb);
    }
    final v = speed * gentle * dt;
    p.set(p.x + math.sin(body.yaw) * v, y, p.z + math.cos(body.yaw) * v);
    body
      ..pitch = damp(body.pitch, -_climb * 0.055, 6, dt)
      ..flap = 1
      ..stride = speed * gentle
      ..visible = true;
  }
}
