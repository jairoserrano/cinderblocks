import 'dart:math' as math;

import '../geom.dart';

/// Cámara en tercera persona que se acerca cuando algo tapa al personaje.
class FollowCamera {
  double yaw = 0, pitch = 0.32;
  double _chosen = 6, _shown = 6;

  /// Distancia impuesta por el juego (al construir con mando); null = la que eligió quien juega.
  double? hold;

  /// Lo más cerca que puede estar ahora; con un jefe delante hace falta ver más.
  double least = 0;
  double get _distance => hold ?? math.max(_chosen, least);

  /// Dónde está y a dónde mira.
  final Pos eye = Pos();
  final Pos focus = Pos();
  final _ray = Ray();
  final _hit = RayHit()..liquids = false;

  /// Con el zoom al máximo se ve desde los ojos: útil para construir en interiores.
  bool get firstPerson => _distance < 1.7;
  double get shownDistance => _shown;

  /// Se coloca detrás del personaje.
  void reset(Pos p, double playerYaw) {
    yaw = playerYaw;
    pitch = 0.32;
    _shown = _distance;
    focus.set(p.x, p.y + 1.5, p.z);
  }

  /// Giro en radianes.
  void rotate(double dYaw, double dPitch) {
    yaw -= dYaw;
    pitch = (pitch + dPitch).clamp(firstPerson ? -1.3 : -0.35, 1.3);
  }

  void zoom(double factor) {
    if (hold != null) return;
    _chosen = (_chosen * factor).clamp(1.4, 14.0);
    if (!firstPerson) pitch = math.max(pitch, -0.35);
  }

  /// Vuelve poco a poco detrás del personaje. Para mandos sin palanca derecha, como el de la tele.
  void trail(double playerYaw, double rate, double dt) {
    final d = angleDelta(yaw, playerYaw);
    // Al andar hacia la cámara no gira: daría vueltas sin fin.
    if (d.abs() < 2.4) yaw += d * (1 - math.exp(-rate * dt));
    pitch = damp(pitch, 0.32, rate * 0.6, dt);
  }

  /// Se acerca a una vista concreta.
  void ease(double toYaw, double toPitch, double rate, double dt) {
    yaw += angleDelta(yaw, toYaw) * (1 - math.exp(-rate * dt));
    pitch = damp(pitch, toPitch, rate, dt);
  }

  void update(double dt, Pos p, Obstacle space) {
    focus.x = p.x;
    focus.z = p.z;
    focus.y = damp(focus.y, p.y + 1.5, 12, dt);
    final c = math.cos(pitch), dx = -math.sin(yaw) * c, dy = math.sin(pitch), dz = -math.cos(yaw) * c;
    var want = 0.05;
    if (!firstPerson) {
      _ray.set(focus.x, focus.y, focus.z, dx, dy, dz);
      _hit.reset(_distance);
      space.raycast(_ray, _hit);
      want = math.max(0.6, _hit.distance - 0.25);
    }
    _shown = want < _shown ? want : damp(_shown, want, 5, dt);
    eye.set(focus.x + dx * _shown, focus.y + dy * _shown, focus.z + dz * _shown);
  }
}
