import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';

/// Alguien que pelea como una persona: se aparta de lo que avisa, devuelve lo que vuela y corre a golpear cuando el jefe se cansa.
/// [skill] = cada cuánto hace bien cada cosa.
class Fighter {
  Fighter(this.battle, this.player, this.skill, {int seed = 5, this.swing, this.jump}) : _random = math.Random(seed);
  final Battle battle;
  final Player player;
  final double skill;
  final math.Random _random;

  /// En la partida de verdad, los botones de la espada y de saltar; si no se dan, lo hace a mano.
  final void Function()? swing, jump;
  bool _strike() {
    final press = swing;
    if (press == null) return battle.strike();
    press();
    return true;
  }

  static const _pace = 5.0;
  Object? _judged, _danger;
  bool _dodges = false;
  double _hit = 0, _air = -1;

  /// Golpes recibidos por el jefe.
  int blows = 0;

  /// Decide una vez por cada peligro si lo ve venir.
  bool _sees(Object what) {
    if (!identical(what, _danger)) {
      _danger = what;
      _dodges = _random.nextDouble() < skill;
    }
    return _dodges;
  }

  void _walk(double dx, double dz, double dt) {
    final d = math.sqrt(dx * dx + dz * dz);
    if (d < 0.05) return;
    final k = math.min(1.0, _pace * dt / d), p = player.pos;
    p
      ..x += dx * k
      ..z += dz * k;
  }

  void act(double dt) {
    final b = battle, p = player.pos;
    if (b.near case final e?) {
      if (!identical(e, _judged)) {
        _judged = e;
        if (_random.nextDouble() < skill && _strike()) blows++;
      }
    } else {
      _judged = null;
    }
    if (_hit > 0) _hit -= dt;
    if (b.round == Round.escolta) {
      final to = b.led ? b.door : Spot(b.ward!.pos.x, 0, b.ward!.pos.z);
      if (to.flatDistance(p.x, p.z) > 1.2) _walk(to.x - p.x, to.z - p.z, dt);
    } else if (b.tired) {
      if (b.close) {
        if (_hit <= 0 && _strike()) {
          _hit = 0.42;
          blows++;
        }
      } else {
        _walk(b.boss.pos.x - p.x, b.boss.pos.z - p.z, dt);
      }
    } else if (!_avoid(dt)) {
      // A la espera, a media distancia.
      final s = spotBy(b.at, 0, 0, -3.5);
      if (s.flatDistance(p.x, p.z) > 1) _walk(s.x - p.x, s.z - p.z, dt);
    }
    // Salta las ondas.
    for (final s in b.shocks) {
      if (!s.live || s.hit || _air >= 0) continue;
      final gap = math.sqrt(math.pow(p.x - s.x, 2) + math.pow(p.z - s.z, 2)) - s.r;
      if (gap > 0 && gap < 1.4 && _sees(s)) {
        _air = 0;
        jump?.call();
      }
    }
    if (_air >= 0) _air += dt / 0.62;
    if (_air > 1) _air = -1;
    if (jump != null) return;
    p.y = math.max(b.groundY(p.x, p.z), b.at.y - 0.5) + 0.02 + (_air < 0 ? 0 : math.sin(_air * math.pi) * 1.4);
    player.grounded = _air < 0;
  }

  bool _avoid(double dt) {
    final b = battle, p = player.pos;
    for (final f in b.falling) {
      final dx = p.x - f.x, dz = p.z - f.z;
      if (!f.live || dx * dx + dz * dz > 4 || !_sees(f)) continue;
      _walk(dx == 0 && dz == 0 ? 5 : dx * 9, dz * 9, dt);
      return true;
    }
    if (b.ambush >= 0) {
      if (!_sees(b)) return true;
      final dx = p.x - b.at.x, dz = p.z - b.at.z;
      // Corre en círculo: lo que sale del suelo llega tarde.
      _walk(-dz * 3 - dx * 0.6 + 0.1, dx * 3 - dz * 0.6, dt);
      return true;
    }
    if (b.dash >= 0) {
      final ax = b.dashX1 - b.dashX0, az = b.dashZ1 - b.dashZ0, l = math.max(0.1, math.sqrt(ax * ax + az * az));
      final side = ((p.x - b.dashX0) * az - (p.z - b.dashZ0) * ax) / l;
      if (side.abs() > 2.6 || !_sees(b.boss)) return true;
      final s = side >= 0 ? 1.0 : -1.0;
      _walk(az / l * s * 9, -ax / l * s * 9, dt);
      return true;
    }
    _danger = null;
    return false;
  }
}
