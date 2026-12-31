import 'dart:math' as math;

import 'player.dart';

/// Pasa de "arriba, derecha" en el mando a una dirección en el mundo según a dónde mira la cámara.
///
/// El mando de la tele solo deja pulsar un botón cada vez, así que con él se corre solo al rato de andar, y si se salta
/// justo después de soltar la dirección el salto conserva el impulso: sin eso no se podría cruzar ningún hueco.
class Steering {
  static const _runAfter = 0.8, _remember = 0.45;
  final MoveCommand command = MoveCommand();
  double _walking = 0, _idle = 1, _x = 0, _z = 0, _flight = 0;
  bool _running = false, _carrying = false;

  bool get moving => command.x != 0 || command.z != 0;

  /// [right] y [forward] en −1..1.
  void update(
    double dt,
    double right,
    double forward, {
    required double cameraYaw,
    required bool run,
    required bool jump,
    bool oneButton = false,
    bool grounded = true,
  }) {
    final s = math.sin(cameraYaw), c = math.cos(cameraYaw), pushed = right != 0 || forward != 0;
    if (pushed) {
      _x = s * forward - c * right;
      _z = c * forward + s * right;
      _walking += dt;
      _idle = 0;
      _carrying = false;
      _running = run || oneButton && _walking > _runAfter;
    } else {
      if (oneButton && jump && _idle < _remember) {
        _carrying = true;
        _flight = 0;
      }
      _idle += dt;
      if (_idle > _remember) _walking = 0;
      _flight += dt;
      if (_carrying && grounded && _flight > 0.2) _carrying = false;
    }
    final go = pushed || _carrying;
    command
      ..x = go ? _x : 0
      ..z = go ? _z : 0
      ..run = _running
      ..jump = command.jump || jump;
  }

  void stop() {
    command
      ..x = 0
      ..z = 0
      ..jump = false;
    _carrying = false;
    _walking = 0;
  }
}
