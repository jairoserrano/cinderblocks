import 'dart:math' as math;

import '../geom.dart';

const walkSpeed = 5.0, runSpeed = 8.5, jumpSpeed = 9.5, gravity = 24.0;
const playerHalf = 0.35, playerHeight = 1.8;
const _step = 0.52, _eps = 1e-3, _coyote = 0.1, _buffer = 0.13, _maxFall = 30.0;

/// Lo que se le pide al personaje. x, z en el mundo, con longitud 0..1.
class MoveCommand {
  double x = 0, z = 0;
  bool run = false, jump = false;
}

enum PlayerEvent { none, jump, land, bounce }

/// Física del personaje: caja contra cajas, con escalones, plataformas móviles y margen de salto.
/// Avanza a paso fijo para que se comporte igual a 30 que a 144 fps.
class Player {
  static const fixed = 1 / 120;

  final Pos pos = Pos();
  final Pos vel = Pos();
  double yaw = 0;
  bool grounded = false;

  Solid? _ground;
  double _air = 0, _jumpBuffer = 0, _time = 0;
  final _region = Box();
  final _near = <Solid>[];

  /// Tiempo aún sin simular: quien dibuja adelanta la posición con él para que el movimiento sea continuo.
  double get pending => _time;

  double get speed => math.sqrt(vel.x * vel.x + vel.z * vel.z);

  void bodyBox(Box out) => out.set(pos.x - playerHalf, pos.y, pos.z - playerHalf, pos.x + playerHalf, pos.y + playerHeight, pos.z + playerHalf);

  void teleport(double x, double y, double z, [double? yaw]) {
    pos.set(x, y, z);
    vel.set(0, 0, 0);
    this.yaw = yaw ?? this.yaw;
    grounded = false;
    _ground = null;
    _air = _coyote;
    _jumpBuffer = 0;
    _time = 0;
  }

  /// Avanza un frame. [onEvent] recibe salto, caída y rebote; [cmd.jump] se consume.
  void update(double dt, MoveCommand cmd, Obstacle space, void Function(PlayerEvent) onEvent) {
    // Una sola consulta por frame: lo alcanzable en él, con margen para escalones y plataformas.
    final reach = 1 + runSpeed * dt, fall = 1 + _maxFall * dt;
    _region.set(
      pos.x - playerHalf - reach,
      pos.y - fall,
      pos.z - playerHalf - reach,
      pos.x + playerHalf + reach,
      pos.y + playerHeight + fall,
      pos.z + playerHalf + reach,
    );
    _near.clear();
    space.collect(_region, _near);
    _carry();
    _time += dt;
    while (_time >= fixed) {
      _time -= fixed;
      final e = _advance(cmd);
      cmd.jump = false;
      if (e != PlayerEvent.none) onEvent(e);
    }
  }

  /// Arrastre de la plataforma que pisa.
  void _carry() {
    final g = _ground;
    if (g == null || !grounded || (g.dx == 0 && g.dy == 0 && g.dz == 0)) return;
    pos.y += g.dy;
    _moveX(g.dx, false);
    _moveZ(g.dz, false);
  }

  PlayerEvent _advance(MoveCommand cmd) {
    var event = PlayerEvent.none;
    final len = math.sqrt(cmd.x * cmd.x + cmd.z * cmd.z);
    final top = len > 0 ? (cmd.run ? runSpeed : walkSpeed) * math.min(1, len) / len : 0.0;
    final rate = grounded ? 14.0 : 6.0;
    vel.x = damp(vel.x, cmd.x * top, rate, fixed);
    vel.z = damp(vel.z, cmd.z * top, rate, fixed);
    if (len > 0.05) yaw += angleDelta(yaw, math.atan2(cmd.x, cmd.z)) * (1 - math.exp(-14 * fixed));

    _air = grounded ? 0 : _air + fixed;
    _jumpBuffer = cmd.jump ? _buffer : math.max(0, _jumpBuffer - fixed);
    if (_jumpBuffer > 0 && _air < _coyote) {
      vel.y = jumpSpeed;
      _jumpBuffer = 0;
      _air = _coyote;
      grounded = false;
      _ground = null;
      event = PlayerEvent.jump;
    }

    final wasGrounded = grounded;
    _moveX(vel.x * fixed, wasGrounded);
    _moveZ(vel.z * fixed, wasGrounded);

    final vy = vel.y;
    vel.y = math.max(-_maxFall, vy - gravity * fixed);
    final dy = (vy + vel.y) / 2 * fixed, before = pos.y;
    grounded = false;
    _ground = null;
    pos.y += dy;
    if (dy > 0) {
      for (var i = 0; i < _near.length; i++) {
        final s = _near[i];
        if (s.y0 >= before + playerHeight - _eps && s.y0 < pos.y + playerHeight && _over(s)) {
          pos.y = s.y0 - playerHeight;
          vel.y = 0;
        }
      }
      return event;
    }
    // Pegado al suelo al bajar escalones, sin rebotar por el aire.
    final reach = wasGrounded ? _step : 0;
    Solid? best;
    for (var i = 0; i < _near.length; i++) {
      final s = _near[i];
      if (s.y1 > before + _eps + math.max(0, s.dy) || s.y1 < pos.y - reach || !_over(s)) continue;
      if (best == null || s.y1 > best.y1) best = s;
    }
    if (best == null) return event;
    final impact = vel.y;
    pos.y = best.y1;
    if (best.bounce > 0) {
      vel.y = best.bounce;
      _air = _coyote;
      return PlayerEvent.bounce;
    }
    vel.y = 0;
    grounded = true;
    _ground = best;
    return !wasGrounded && impact < -5 ? PlayerEvent.land : event;
  }

  bool _over(Solid s) =>
      pos.x + playerHalf > s.x0 + _eps && pos.x - playerHalf < s.x1 - _eps && pos.z + playerHalf > s.z0 + _eps && pos.z - playerHalf < s.z1 - _eps;
  bool _overlaps(Solid s, double y) => y < s.y1 - _eps && y + playerHeight > s.y0 + _eps && _over(s);

  /// Sube el escalón si es bajo y hay sitio encima.
  bool _climb(Solid s, bool canStep) {
    if (!canStep || s.y1 - pos.y > _step) return false;
    for (var i = 0; i < _near.length; i++) {
      if (!identical(_near[i], s) && _overlaps(_near[i], s.y1)) return false;
    }
    pos.y = s.y1;
    return true;
  }

  void _moveX(double d, bool canStep) {
    if (d == 0) return;
    pos.x += d;
    for (var i = 0; i < _near.length; i++) {
      final s = _near[i];
      if (!_overlaps(s, pos.y) || _climb(s, canStep)) continue;
      // Solo empuja por el lado por el que entró: si ya estaba dentro no lo teletransporta.
      if ((d > 0 ? pos.x + playerHalf - s.x0 : s.x1 - pos.x + playerHalf) > d.abs() + 0.12) continue;
      pos.x = d > 0 ? s.x0 - playerHalf : s.x1 + playerHalf;
      vel.x = 0;
    }
  }

  void _moveZ(double d, bool canStep) {
    if (d == 0) return;
    pos.z += d;
    for (var i = 0; i < _near.length; i++) {
      final s = _near[i];
      if (!_overlaps(s, pos.y) || _climb(s, canStep)) continue;
      if ((d > 0 ? pos.z + playerHalf - s.z0 : s.z1 - pos.z + playerHalf) > d.abs() + 0.12) continue;
      pos.z = d > 0 ? s.z0 - playerHalf : s.z1 + playerHalf;
      vel.z = 0;
    }
  }
}
