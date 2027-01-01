import 'dart:math' as math;

import '../adventure/foes.dart';
import '../adventure/worlds.dart';
import '../avatar/look.dart';
import '../geom.dart';
import '../player/player.dart';
import 'wire.dart';

/// Lo que se cuenta de alguien quince veces por segundo.
class Pose {
  /// Reloj de quien lo envía, en milisegundos.
  int time = 0;
  double x = 0, y = 0, z = 0, yaw = 0, speed = 0, vy = 0;

  /// Combinación de [grounded], [swimming]…
  int flags = 0;

  /// Lo que lleva puesto de la aventura: ver Adventure.gear.
  int gear = 0;

  /// 0 = el pueblo; si no, el puesto en [WorldId.values] más uno.
  int place = 0;

  static const grounded = 1, swimming = 2, sitting = 4, lying = 8, building = 16, away = 32;

  /// Para [gear].
  static const sword = 1, shield = 2, armor = 4, blessed = 8;

  /// En los cuatro bits altos de [gear], en quién va montado: el puesto en [BossId.values] más uno; 0 = a pie.
  BossId? get mount => switch (gear >> 4) {
    0 => null,
    final n => BossId.values[n - 1],
  };
  bool has(int flag) => flags & flag != 0;
  WorldId? get world => place == 0 ? null : WorldId.values[place - 1];

  void setFrom(Pose o) {
    time = o.time;
    x = o.x;
    y = o.y;
    z = o.z;
    yaw = o.yaw;
    speed = o.speed;
    vy = o.vy;
    flags = o.flags;
    gear = o.gear;
    place = o.place;
  }

  void write(WireWriter w) => w
    ..u32(time)
    ..f32(x)
    ..f32(y)
    ..f32(z)
    ..f32(yaw)
    ..f32(speed)
    ..f32(vy)
    ..u8(flags)
    ..u8(gear)
    ..u8(place);

  void read(WireReader r) {
    time = r.u32();
    x = _within(r.f32());
    y = _within(r.f32());
    z = _within(r.f32());
    yaw = r.f32() % (2 * math.pi);
    speed = r.f32().clamp(0, 60);
    vy = r.f32().clamp(-60, 60);
    flags = r.u8();
    gear = r.u8();
    if (gear >> 4 > BossId.values.length) throw const FormatException('montura desconocida');
    place = r.u8();
    if (place > WorldId.values.length) throw const FormatException('mundo desconocido');
  }

  static double _within(double v) => v.abs() < 1e5 ? v : throw const FormatException('fuera del mapa');
}

/// Otra persona jugando. Se la ve un instante después de lo que ocurrió: así su movimiento es continuo aunque la red vaya a tirones.
class Peer {
  Peer(this.id, this.look);
  final int id;
  AvatarLook look;

  /// Cómo se la ve ahora mismo.
  final Pose now = Pose();

  /// Ya se sabe dónde está.
  bool get placed => _count > 0;

  /// Gesto o tajo recién llegado. La vista lo borra.
  Emote? emote;
  bool slash = false;

  static const _delay = 0.13, _jump = 5.0;
  final _past = [for (var i = 0; i < 12; i++) Pose()];
  int _newest = -1, _count = 0;
  double _clock = 0;

  void moved(Pose p) {
    if (_count > 0 && p.time < _past[_newest].time) return;
    _newest = (_newest + 1) % _past.length;
    _past[_newest].setFrom(p);
    if (_count++ == 0) {
      _clock = p.time / 1000;
      now.setFrom(p);
    }
  }

  Pose _back(int i) => _past[(_newest - i) % _past.length];

  void update(double dt) {
    if (_count == 0) return;
    final last = _back(0).time / 1000, off = last - _delay - _clock;
    _clock = off.abs() > 0.6 ? last - _delay : math.min(last, _clock + dt + off * 2 * dt);
    final at = _clock * 1000, known = math.min(_count, _past.length);
    var i = 0;
    while (i < known - 1 && _back(i).time > at) {
      i++;
    }
    final a = _back(i), b = i == 0 ? a : _back(i - 1), span = b.time - a.time;
    final k = span <= 0 ? 1.0 : ((at - a.time) / span).clamp(0.0, 1.0), dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z;
    now.setFrom(k < 0.5 ? a : b);
    // Un portal o una caída: aparece allí, no cruza el mapa volando.
    if (dx * dx + dy * dy + dz * dz > _jump * _jump) return;
    now
      ..x = a.x + dx * k
      ..y = a.y + dy * k
      ..z = a.z + dz * k
      ..yaw = a.yaw + angleDelta(a.yaw, b.yaw) * k
      ..speed = a.speed + (b.speed - a.speed) * k
      ..vy = a.vy + (b.vy - a.vy) * k;
  }
}

/// Quienes juegan en la misma isla, cada cual en el hueco de su número. Al construir cuentan como vecinos; al caminar no estorban.
class Peers implements Obstacle {
  Peers(int max) : slots = List.filled(max, null), _bodies = [for (var i = 0; i < max; i++) Solid()];
  final List<Peer?> slots;
  final List<Solid> _bodies;

  Peer? operator [](int id) => id >= 0 && id < slots.length ? slots[id] : null;
  Iterable<Peer> get all => slots.nonNulls;
  int get count => all.length;

  void add(Peer p) => slots[p.id] = p;
  void remove(int id) => slots[id] = null;
  void clear() => slots.fillRange(0, slots.length, null);

  void update(double dt) {
    for (var i = 0; i < slots.length; i++) {
      slots[i]?.update(dt);
    }
  }

  @override
  void collect(Box region, List<Solid> out) {
    for (var i = 0; i < slots.length; i++) {
      final p = slots[i];
      if (p == null || !p.placed) continue;
      final n = p.now, b = _bodies[i]..set(n.x - playerHalf, n.y, n.z - playerHalf, n.x + playerHalf, n.y + playerHeight, n.z + playerHalf);
      if (b.overlaps(region)) out.add(b);
    }
  }

  @override
  void raycast(Ray ray, RayHit hit) {}
}
