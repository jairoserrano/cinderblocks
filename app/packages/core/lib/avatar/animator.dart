import 'dart:math' as math;
import 'dart:typed_data';

import '../geom.dart';
import 'look.dart';

/// Partes articuladas; el orden es el de los tríos de [AvatarAnimator.joints].
enum Joint { torso, head, armL, armR, legL, legR, foreL, foreR, shinL, shinR }

/// Movimiento del personaje como números: ángulos por articulación, sin saber cómo se dibuja.
/// Todo se mezcla con suavizado, así que cambiar de estado a mitad de un gesto nunca da saltos.
class AvatarAnimator {
  AvatarAnimator([int seed = 1]) : _random = math.Random(seed) {
    _time = _random.nextDouble() * 10;
    _blinkIn = 2 + _random.nextDouble() * 3;
  }

  static const _tau = math.pi * 2;

  /// Altura de la cadera de pie y sentada, en metros.
  static const _hip = 0.767, _seat = 0.47;
  static double _length(Emote e) => switch (e) {
    Emote.wave => 2.4,
    Emote.dance => 4.8,
    Emote.jump => 1.0,
    Emote.spin => 1.1,
  };

  /// Giros x, y, z (radianes) de cada [Joint].
  final joints = Float64List(Joint.values.length * 3);

  /// Cuerpo entero: altura, avance (acostada), cabeceo, giro y aplastamiento.
  double rootY = 0, rootZ = 0, rootPitch = 0, rootYaw = 0, squash = 0;

  /// Capa, melena y alas (radianes) y llama del cohete (0 = apagada).
  double cape = 0.05, hair = 0, wings = 0, flame = 0;

  /// Lo que se abren las piernas hacia delante o hacia atrás (radianes): la falda se ensancha con ellas.
  double get stride => math.max(joints[Joint.legL.index * 3].abs(), joints[Joint.legR.index * 3].abs());
  bool eyesClosed = false;

  /// Cuánto de sentada y de acostada, 0..1.
  double sit = 0, lie = 0;

  /// Cuánto nada, 0..1, y cuánto de tumbada al avanzar.
  double swim = 0, _prone = 0;
  bool _swimming = false;

  /// Mochila y guitarra atravesarían el respaldo o el colchón.
  bool get hidesBack => lie >= 0.35;
  bool get hidesBulkyBack => hidesBack || sit > 0.35;

  final math.Random _random;
  final _goal = Float64List(Joint.values.length * 3);
  double _goalY = 0, _goalYaw = 0, _goalSquash = 0, _y = 0;
  double _wantSpeed = 0, _vy = 0, _speed = 0, _air = 0, _phase = 0, _land = 0, _time = 0;
  double _blinkIn = 0, _lying = 0, _emoteTime = 0;
  bool _grounded = true;
  Emote? _emote;
  Posture _posture = Posture.none;

  /// Pisadas dadas desde el principio; sube cuando un pie llega al suelo.
  int steps = 0;

  void setMotion(double speed, {required bool grounded, required double vy, bool swimming = false}) {
    _swimming = swimming;
    if (swimming) grounded = true;
    if (grounded && !_grounded) _land = math.min(1, math.max(0, -_vy) / 14 + 0.25);
    _wantSpeed = speed;
    _grounded = grounded;
    _vy = vy;
  }

  void playEmote(Emote e) {
    // Sentada solo saluda.
    if (_posture == Posture.lie || _posture == Posture.sit && e != Emote.wave) return;
    _emote = e;
    _emoteTime = 0;
  }

  double _slash = -1;
  static const _slashTime = 0.44;

  /// Un tajo con lo que lleve en la mano derecha. No interrumpe el paso. Devuelve false si no puede.
  bool slash() {
    if (_posture != Posture.none || _swimming || _slash >= 0 && _slash < 0.28) return false;
    _slash = 0;
    _emote = null;
    return true;
  }

  Posture get posture => _posture;
  void setPosture(Posture p) {
    if (p == _posture) return;
    _posture = p;
    _lying = 0;
    if (p != Posture.none) _emote = null;
  }

  void update(double dt) {
    dt = math.min(dt, 0.1);
    _time += dt;
    _speed = damp(_speed, _wantSpeed, 12, dt);
    _air = damp(_air, _grounded ? 0 : 1, 14, dt);
    _land = damp(_land, 0, 9, dt);
    final next = _phase + dt * (_speed * 1.15 + 1.2 * math.min(1, _speed));
    // Los pies tocan el suelo con las piernas más abiertas: a un cuarto y a tres cuartos de cada ciclo.
    if (_grounded && !_swimming && _wantSpeed > 0.5 && (next / math.pi - 0.5).floor() != (_phase / math.pi - 0.5).floor()) steps++;
    _phase = next % _tau;

    _locomotion();
    var rate = 18.0;
    final e = _emote;
    if (e != null) {
      _emoteTime += dt;
      if (_emoteTime >= _length(e) || e != Emote.wave && (_wantSpeed > 0.6 || !_grounded)) {
        _emote = null;
        // Sin esto se desenrollaría el giro.
        rootYaw = (rootYaw + math.pi) % _tau - math.pi;
      } else {
        _gesture(e, _emoteTime);
        rate = 22;
      }
    }
    if (_slash >= 0) {
      _slash += dt;
      _slash > _slashTime ? _slash = -1 : _swing(_slash);
      rate = 36;
    }
    swim = damp(swim, _swimming ? 1 : 0, 9, dt);
    _prone = damp(_prone, _swimming && _wantSpeed > 0.4 ? 1 : 0, 6, dt);
    if (swim > 0.002 && _emote == null) _paddle();
    sit = damp(sit, _posture == Posture.sit ? 1 : 0, 11, dt);
    lie = damp(lie, _posture == Posture.lie ? 1 : 0, 11, dt);
    if (_posture == Posture.lie) _lying += dt;
    if (sit > 0.002 || lie > 0.002) _rest();

    final k = 1 - math.exp(-rate * dt);
    for (var i = 0; i < joints.length; i++) {
      joints[i] += (_goal[i] - joints[i]) * k;
    }
    _y += (_goalY - _y) * k;
    squash += (_goalSquash - squash) * k;
    rootYaw += (_goalYaw - rootYaw) * k;
    // Sentada, la cadera baja a la altura del asiento. Acostada, gira boca arriba y se centra en el origen.
    rootY = _y - (_hip - _seat) * sit + 0.15 * lie;
    rootZ = 0.87 * lie;
    rootPitch = -math.pi / 2 * lie;
    final flat = swim * _prone;
    if (flat > 0.002) {
      rootPitch += 1.28 * flat;
      rootY += 0.62 * flat;
      rootZ -= 0.72 * flat;
    }
    _back(dt);
    _blink(dt);
  }

  /// Arriba y atrás, y de golpe hacia delante y al otro lado.
  void _swing(double t) {
    final up = t < 0.12, k = up ? 1.0 : math.min(1.0, (_slashTime - t) * 9);
    _mix(Joint.armR, k, up ? -2.75 : -0.55, 0, up ? -0.35 : 0.42);
    _mix(Joint.foreR, k, up ? -0.75 : -0.10, 0, 0);
    _mix(Joint.armL, k * 0.7, up ? 0.35 : -0.5, 0, 0.35);
    final i = Joint.torso.index * 3;
    _goal[i] += (up ? -0.10 : 0.20) * k;
    _goal[i + 1] += (up ? -0.35 : 0.50) * k;
  }

  void _set(Joint j, double x, double y, double z) {
    final i = j.index * 3;
    _goal[i] = x;
    _goal[i + 1] = y;
    _goal[i + 2] = z;
  }

  void _mix(Joint j, double k, double x, double y, double z) {
    final i = j.index * 3;
    _goal[i] += (x - _goal[i]) * k;
    _goal[i + 1] += (y - _goal[i + 1]) * k;
    _goal[i + 2] += (z - _goal[i + 2]) * k;
  }

  void _locomotion() {
    final t = _time, s = _speed;
    final move = math.min(1.0, s / 2.5), run = ((s - 4) / 4).clamp(0.0, 1.0), idle = 1 - move;
    final swing = math.sin(_phase), breath = math.sin(t * 2.1);
    final legs = move * (0.62 + 0.30 * run), arms = move * (0.55 + 0.5 * run);
    _set(Joint.legL, swing * legs, 0, 0);
    _set(Joint.legR, -swing * legs, 0, 0);
    // La rodilla se dobla mientras la pierna vuelve hacia delante, y el codo más cuanto más corre.
    final pass = math.cos(_phase), knee = move * (0.75 + 0.75 * run);
    _set(Joint.shinL, 0.06 * move + knee * math.max(0, -pass), 0, 0);
    _set(Joint.shinR, 0.06 * move + knee * math.max(0, pass), 0, 0);
    _set(Joint.armL, -swing * arms - run * 0.10, 0, 0.17 + idle * 0.02 * breath + run * 0.06);
    _set(Joint.armR, swing * arms - run * 0.10, 0, -0.17 - idle * 0.02 * breath - run * 0.06);
    _set(Joint.foreL, -0.16 - move * 0.22 - run * 0.95, 0, -0.06);
    _set(Joint.foreR, -0.16 - move * 0.22 - run * 0.95, 0, 0.06);
    _set(Joint.torso, move * 0.04 + run * 0.14, swing * 0.07 * move, math.sin(t * 0.9) * 0.012 * idle);
    _set(Joint.head, -run * 0.10 + breath * 0.018 * idle, math.sin(t * 0.55) * 0.12 * idle - swing * 0.05 * move, math.sin(t * 0.8) * 0.03 * idle);
    _goalY = math.cos(_phase).abs() * (0.035 + 0.05 * run) * move - (1 - math.cos(swing * legs)) * 0.42;
    _goalYaw = 0;
    _goalSquash = breath * 0.006 * idle - _land * 0.16;
    if (_air <= 0.01) return;
    // En el aire: r = 1 subiendo, 0 cayendo con los brazos abiertos.
    final k = _air, r = (_vy / 5).clamp(-1.0, 1.0) * 0.5 + 0.5, f = 1 - r, flap = math.sin(t * 17) * 0.16 * f;
    _mix(Joint.legL, k, -0.75 * r - 0.18 * f, 0, 0.05);
    _mix(Joint.legR, k, 0.42 * r + 0.28 * f, 0, -0.05);
    _mix(Joint.shinL, k, 1.05 * r + 0.35 * f, 0, 0);
    _mix(Joint.shinR, k, 0.55 * r + 0.45 * f, 0, 0);
    _mix(Joint.foreL, k, -0.30 * r - 0.15 * f, 0, 0);
    _mix(Joint.foreR, k, -0.60 * r - 0.15 * f, 0, 0);
    _mix(Joint.armL, k, -0.35 * r, 0, 2.35 * r + (1.65 + flap) * f);
    _mix(Joint.armR, k, 0.45 * r, 0, -0.55 * r - (1.65 + flap) * f);
    _mix(Joint.torso, k, 0.08 * r + 0.05 * f, 0, 0);
    _mix(Joint.head, k, -0.14 * r + 0.20 * f, 0, 0);
    _goalY *= 1 - k;
    _goalSquash += k * 0.04 * r;
  }

  /// Crol al avanzar; quieta, mueve brazos y piernas para flotar.
  void _paddle() {
    final p = _prone, q = 1 - p, t = _time, stroke = t * 6.2, kick = math.sin(t * 13) * 0.3, tread = math.sin(t * 3.4);
    // Los brazos dan la vuelta entera por encima de la cabeza, uno detrás de otro.
    double arm(double at) => -(at % _tau);
    _mix(Joint.armL, swim, p * _wrap(Joint.armL, arm(stroke)) + q * (-0.5 + 0.3 * tread), 0, 0.25 * p + q * (0.9 + 0.25 * tread));
    _mix(Joint.armR, swim, p * _wrap(Joint.armR, arm(stroke + math.pi)) + q * (-0.5 - 0.3 * tread), 0, -0.25 * p - q * (0.9 - 0.25 * tread));
    _mix(Joint.foreL, swim, -0.25, 0, 0);
    _mix(Joint.foreR, swim, -0.25, 0, 0);
    _mix(Joint.legL, swim, p * kick + q * (-0.3 + 0.35 * tread), 0, 0.08);
    _mix(Joint.legR, swim, -p * kick + q * (-0.3 - 0.35 * tread), 0, -0.08);
    _mix(Joint.shinL, swim, 0.15 * p + 0.6 * q, 0, 0);
    _mix(Joint.shinR, swim, 0.15 * p + 0.6 * q, 0, 0);
    _mix(Joint.torso, swim, 0, math.sin(stroke) * 0.16 * p, 0);
    _mix(Joint.head, swim, -0.75 * p, 0, 0);
    _goalY *= 1 - swim;
  }

  /// El mismo ángulo, a menos de media vuelta de donde está la articulación: el brazo sigue girando sin volver atrás.
  double _wrap(Joint j, double angle) {
    final now = joints[j.index * 3];
    if (now < -_tau) joints[j.index * 3] = now + _tau;
    final from = joints[j.index * 3];
    return angle + ((from - angle) / _tau).round() * _tau;
  }

  void _rest() {
    final t = _time, b = math.sin(t * 1.9);
    if (sit > 0.002) {
      final kick = 0.05 * math.sin(t * 2.3);
      _mix(Joint.legL, sit, -1.52, 0, 0.09);
      _mix(Joint.legR, sit, -1.52, 0, -0.09);
      _mix(Joint.shinL, sit, 1.46 + kick, 0, 0);
      _mix(Joint.shinR, sit, 1.46 - kick, 0, 0);
      _mix(Joint.armL, sit, -0.42, 0, 0.12);
      _mix(Joint.foreL, sit, -0.80, 0, -0.30);
      if (_emote != Emote.wave) {
        _mix(Joint.armR, sit, -0.42, 0, -0.12);
        _mix(Joint.foreR, sit, -0.80, 0, 0.30);
      }
      _mix(Joint.torso, sit, -0.06 + b * 0.008, 0, 0);
      _mix(Joint.head, sit, 0.05 + b * 0.015, math.sin(t * 0.5) * 0.22, math.sin(t * 0.7) * 0.04);
      _goalY *= 1 - sit;
    }
    if (lie > 0.002) {
      _mix(Joint.legL, lie, 0, 0, 0.06);
      _mix(Joint.legR, lie, 0, 0, -0.06);
      _mix(Joint.shinL, lie, 0.04, 0, 0);
      _mix(Joint.shinR, lie, 0.04, 0, 0);
      _mix(Joint.foreL, lie, -0.12, 0, 0);
      _mix(Joint.foreR, lie, -0.12, 0, 0);
      _mix(Joint.armL, lie, -0.12, 0, 0.16);
      _mix(Joint.armR, lie, -0.12, 0, -0.16);
      _mix(Joint.torso, lie, 0, 0, 0);
      _mix(Joint.head, lie, 0.10, 0, math.sin(t * 0.3) * 0.10);
      _goalY *= 1 - lie;
      _goalSquash = _goalSquash * (1 - lie) + b * 0.008 * lie;
    }
  }

  void _gesture(Emote e, double t) {
    switch (e) {
      case Emote.wave:
        final k = math.min(1.0, math.min(t * 6, (_length(e) - t) * 5));
        _mix(Joint.armR, k, -0.20, 0, -1.95 + math.sin(t * 11) * 0.10);
        _mix(Joint.foreR, k, -0.10, 0, -0.55 + math.sin(t * 11) * 0.42);
        _mix(Joint.head, k, 0, 0, 0.12);
        _goal[Joint.torso.index * 3 + 2] += 0.05 * k;
      case Emote.dance:
        final b = t * _tau, s = math.sin(b), hop = s.abs(), second = t > _length(e) / 2;
        _set(Joint.torso, 0.04, s * 0.30, -s * 0.13);
        _set(Joint.head, 0.04 * math.cos(b * 2), -s * 0.22, s * 0.20);
        if (second) {
          final f = math.sin(b * 2) * 0.35;
          _set(Joint.armL, -0.3, 0, 2.35 + f);
          _set(Joint.armR, -0.3, 0, -2.35 + f);
          _set(Joint.foreL, 0, 0, 0.5);
          _set(Joint.foreR, 0, 0, -0.5);
        } else {
          _set(Joint.armL, -0.55 + s * 0.65, 0, 0.30);
          _set(Joint.armR, -0.55 - s * 0.65, 0, -0.30);
          _set(Joint.foreL, -1.35, 0, 0);
          _set(Joint.foreR, -1.35, 0, 0);
        }
        _set(Joint.legL, math.max(0, s) * -0.65, 0, 0.10);
        _set(Joint.legR, math.max(0, -s) * -0.65, 0, -0.10);
        _set(Joint.shinL, math.max(0, s) * 1.05, 0, 0);
        _set(Joint.shinR, math.max(0, -s) * 1.05, 0, 0);
        _goalY = hop * 0.07;
        _goalSquash = -(1 - hop) * 0.04;
        if (second) _goalYaw = math.sin(b * 0.5) * 0.5;
      case Emote.jump:
        final u = ((t - 0.18) / 0.55).clamp(0.0, 1.0), h = 4 * u * (1 - u);
        final crouch = t < 0.18
            ? math.sin(t / 0.18 * math.pi / 2)
            : t > 0.73
            ? math.max(0.0, 1 - (t - 0.73) / 0.2)
            : 0.0;
        _set(Joint.armL, 0, 0, 0.3 + h * 2.3);
        _set(Joint.armR, 0, 0, -0.3 - h * 2.3);
        _set(Joint.legL, -0.15 * h - 0.62 * crouch, 0, 0.42 * h);
        _set(Joint.legR, -0.15 * h - 0.62 * crouch, 0, -0.42 * h);
        _set(Joint.shinL, 0.25 * h + 1.22 * crouch, 0, 0);
        _set(Joint.shinR, 0.25 * h + 1.22 * crouch, 0, 0);
        _set(Joint.foreL, -0.5 * crouch, 0, 0);
        _set(Joint.foreR, -0.5 * crouch, 0, 0);
        _set(Joint.head, -0.15 * h, 0, 0);
        _goalY = h * 0.6 - crouch * 0.14;
        _goalSquash = h * 0.05 - crouch * 0.04;
      case Emote.spin:
        final x = ((t - 0.05) / (_length(e) - 0.2)).clamp(0.0, 1.0), u = x * x * x * (x * (x * 6 - 15) + 10);
        final k = math.sin(math.min(1, t / _length(e)) * math.pi);
        _set(Joint.armL, 0, 0, 0.1 + 1.4 * k);
        _set(Joint.armR, 0, 0, -0.1 - 1.4 * k);
        _set(Joint.legR, -0.6 * k, 0, 0);
        _set(Joint.legL, 0, 0, 0);
        _set(Joint.shinR, 1.1 * k, 0, 0);
        _set(Joint.shinL, 0, 0, 0);
        _set(Joint.head, 0, 0.2 * k, 0);
        _goalYaw = u * _tau;
        _goalY = k * 0.05;
    }
  }

  void _back(double dt) {
    final t = _time, fast = math.min(1.0, _speed / 8), falling = _air * (-_vy / 8).clamp(0.0, 1.0);
    final goal = 0.04 + fast * 0.75 + falling * 0.8 + math.sin(t * (2 + fast * 9)) * (0.025 + fast * 0.06) * (1 - sit) - sit * 0.02;
    cape = damp(cape, goal, 7, dt);
    final flow = fast * 0.26 + falling * 0.45 + math.sin(t * (1.4 + fast * 8)) * (0.012 + fast * 0.05) * (1 - lie);
    hair = damp(hair, flow * (1 - sit * 0.5) * (1 - lie), 6, dt);
    wings = math.sin(t * (2 + fast * 4 + _air * 14)) * (0.10 + 0.08 * fast + 0.35 * _air) + 0.10;
    final k = math.max(_air, fast * 0.7);
    flame = k > 0.05 ? k * (1 + math.sin(t * 43) * 0.18 + math.sin(t * 71) * 0.12) : 0;
  }

  void _blink(double dt) {
    if (_lying > 1.2) {
      eyesClosed = true;
      _blinkIn = 0;
      return;
    }
    _blinkIn -= dt;
    if (_blinkIn > 0) return;
    eyesClosed = !eyesClosed;
    _blinkIn = eyesClosed
        ? 0.12
        : _random.nextDouble() < 0.15
        ? 0.18
        : 2.2 + _random.nextDouble() * 3.5;
  }
}
