import 'dart:math' as math;

import '../geom.dart';

/// Un ser con alas en la partida (Tizón, el fénix, los dragoncitos): dónde vuela y qué hace. Sin nada visual.
class Flyer {
  final pos = Pos();
  double yaw = 0, pitch = 0;

  /// Ritmo del aleteo, 0 = alas plegadas.
  double flap = 1;
  bool visible = false;

  /// Echa ceniza (o, si toca, chispas de colores).
  bool breathing = false, rainbow = false;

  /// Vuela en círculo sobre un punto.
  void circle(double x, double y, double z, double radius, double time) {
    final a = time * 0.32;
    pos.set(x + math.sin(a) * radius, y + math.sin(time * 0.7) * 2.2, z + math.cos(a) * radius);
    yaw = a + math.pi / 2;
    pitch = 0;
    flap = 1;
    visible = true;
    breathing = false;
  }

  /// En línea recta de [a] a [b], mirando hacia donde va.
  void fly(Spot a, Spot b, double t) {
    final k = t * t * (3 - 2 * t);
    pos.set(lerp(a.x, b.x, k), lerp(a.y, b.y, k), lerp(a.z, b.z, k));
    yaw = math.atan2(b.x - a.x, b.z - a.z);
    pitch = math.atan2(a.y - b.y, a.flatDistance(b.x, b.z)) * 0.5;
    flap = 1;
    visible = true;
  }

  void sit(double x, double y, double z, double yaw) {
    pos.set(x, y, z);
    this.yaw = yaw;
    pitch = 0;
    flap = 0;
    visible = true;
    breathing = false;
  }
}
