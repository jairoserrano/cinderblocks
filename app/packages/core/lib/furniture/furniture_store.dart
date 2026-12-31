import 'dart:math' as math;

import '../catalog/furniture.dart';
import '../catalog/lot.dart';
import '../geom.dart';
import 'shapes.dart';

/// Un mueble puesto. x, z = centro de la huella; y = base. La huella gira con rot (1 y 3 intercambian ancho y fondo).
class Placed {
  Placed({required this.uid, required this.id, required this.x, required this.y, required this.z, required this.rot, required this.color, this.on = false});
  final int uid;
  final String id;
  final double x, y, z;
  final int rot, color;

  /// Encendido o abierto.
  bool on;

  /// Puertas: lado hacia el que se abre (1 = frente, −1 = atrás), siempre lejos de quien empuja.
  int side = 1;

  /// Columpio: ángulo de las cuerdas en radianes.
  double angle = 0;

  FurnitureDef get def => furnitureById[id]!;
}

class Seat {
  const Seat(this.spot, {required this.lying});
  final Spot spot;
  final bool lying;
}

/// Volúmenes de un mueble ya en su sitio.
class _Body {
  _Body(this.item, this.full, this.shape) : pick = shape, solids = item.def.soft ? const [] : shape;
  final Placed item;

  /// Caja completa.
  final Solid full;

  /// Las cajas de su forma, sin contar si la puerta está abierta.
  final List<Solid> shape;

  /// Lo que se puede señalar y aquello con lo que se choca.
  List<Solid> pick, solids;
  double push = 0.035;
  double seatedAgo = 9;
  int seat = 0;
}

/// Muebles colocados: reglas, colisiones, asientos y guardado. La vista escucha [onChange].
class FurnitureStore implements Obstacle {
  /// Se llama al añadir, quitar o cambiar de estado un mueble (item null = se quitó).
  void Function(int uid, Placed? item)? onChange;

  final items = <int, Placed>{};
  final _bodies = <int, _Body>{};
  final _swings = <_Body>[];
  final _probe = Box();
  int _next = 1, _lane = 0;

  /// Jugando con más gente cada cual numera sus muebles en su carril: así nunca hay dos con el mismo número.
  static const _laneSize = 1 << 20;
  set lane(int i) {
    _lane = i;
    _next = i * _laneSize + 1;
    for (final uid in items.keys) {
      if (uid ~/ _laneSize == i) _next = math.max(_next, uid + 1);
    }
  }

  double _time = 0;

  static const _eps = 0.02;

  static BoxSpec _turn(BoxSpec b, int rot) => switch (rot) {
    0 => b,
    1 => (b.$3, b.$2, -b.$4, b.$6, b.$5, -b.$1),
    2 => (-b.$4, b.$2, -b.$6, -b.$1, b.$5, -b.$3),
    _ => (-b.$6, b.$2, b.$1, -b.$3, b.$5, b.$4),
  };

  static Solid _at(BoxSpec b, double x, double y, double z, int rot) {
    final t = _turn(b, rot);
    return Solid(t.$1 + x, t.$2 + y, t.$3 + z, t.$4 + x, t.$5 + y, t.$6 + z);
  }

  static List<Solid> _shape(String id, double x, double y, double z, int rot) => [for (final b in furnitureShapes[id]!.boxes) _at(b, x, y, z, rot)];
  static bool _flat(Box a, Box b) => a.overlapsXZ(b, _eps);
  static bool _isRug(FurnitureDef d) => d.h <= 0.06;

  static bool _inGrid(FurnitureDef d, double x, double y, double z, int rot) {
    if (!x.isFinite || !y.isFinite || !z.isFinite || rot < 0 || rot > 3) return false;
    final w = d.widthAt(rot) / 2, e = d.depthAt(rot) / 2;
    return x - w >= Grid.x0 && x + w <= Grid.x1 && z - e >= Grid.z0 && z + e <= Grid.z1 && y >= Grid.y0 && y + d.h <= Grid.y1 + 0.5;
  }

  /// null si el id no existe, no cabe en la cuadrícula o se alcanzó el máximo. No mira solapes: usar antes [fits].
  Placed? add({int? uid, required String id, required double x, required double y, required double z, required int rot, required int color, bool on = false}) {
    final def = furnitureById[id];
    if (def == null || items.length >= maxFurniture || !_inGrid(def, x, y, z, rot)) return null;
    final free = uid != null && uid > 0 && !items.containsKey(uid) ? uid : _next;
    if (free ~/ _laneSize == _lane) _next = math.max(_next, free + 1);
    final canTurnOn = def.action == FurnitureAction.toggle || def.action == FurnitureAction.door;
    final p = Placed(uid: free, id: id, x: x, y: y, z: z, rot: rot, color: color & 0xFFFFFF, on: on && canTurnOn);
    final b = _Body(p, _at(fullBox(def), x, y, z, rot), _shape(id, x, y, z, rot));
    items[free] = p;
    _bodies[free] = b;
    if (id == 'swing') _swings.add(b);
    if (def.action == FurnitureAction.door) _doorway(b);
    onChange?.call(free, p);
    return p;
  }

  Placed? remove(int uid) {
    final p = items.remove(uid);
    if (p == null) return null;
    _swings.remove(_bodies.remove(uid));
    onChange?.call(uid, null);
    return p;
  }

  void clear() => items.keys.toList().forEach(remove);

  /// Abierta no estorba, pero marco y hoja se pueden señalar para cerrarla.
  void _doorway(_Body b) {
    final p = b.item;
    b.pick = p.on
        ? [
            for (final s in [...doorFrame, p.side > 0 ? doorLeafFront : doorLeafBack]) _at(s, p.x, p.y, p.z, p.rot),
          ]
        : b.shape;
    b.solids = p.on ? const [] : b.shape;
  }

  /// Solo contra otros muebles. Las alfombras no estorban; un Mount.top puede apoyar sobre la cara superior de otro.
  bool fits({required String id, required double x, required double y, required double z, required int rot}) {
    final def = furnitureById[id];
    if (def == null || !_inGrid(def, x, y, z, rot)) return false;
    final full = _at(fullBox(def), x, y, z, rot), rug = _isRug(def);
    List<Solid>? mine;
    for (final b in _bodies.values) {
      final other = b.item.def;
      if (rug != _isRug(other)) continue;
      if (rug) {
        if (_flat(full, b.full) && (b.item.y - y).abs() < 0.04) return false;
        continue;
      }
      if (def.mount != Mount.floor || other.mount != Mount.floor) {
        // Pequeños o de pared: cuentan las formas reales (un oso cabe en el sofá, un cuadro sobre la cama).
        if (!full.overlaps(b.full, _eps)) continue;
        mine ??= _shape(id, x, y, z, rot);
        final theirs = other.action == FurnitureAction.door ? [b.full] : b.shape;
        if (mine.any((m) => theirs.any((t) => m.overlaps(t, _eps)))) return false;
        continue;
      }
      if (full.overlaps(b.full, _eps)) return false;
      // Un mueble grande no se sube encima de otro.
      if (!def.soft && !other.soft && (y - b.full.y1).abs() < 0.06 && _flat(full, b.full)) return false;
    }
    return true;
  }

  /// Altura de apoyo del mueble bajo ese punto, o null.
  double? topAt(double x, double y, double z) {
    double? best;
    for (final b in _bodies.values) {
      final tops = furnitureShapes[b.item.id]!.tops, f = b.full;
      if (tops.isEmpty || x < f.x0 || x > f.x1 || z < f.z0 || z > f.z1) continue;
      for (final (top, x0, z0, x1, z1) in tops) {
        final h = b.item.y + top;
        if (h > y + 0.05 || best != null && h <= best) continue;
        final a = _at((x0, 0, z0, x1, 0, z1), b.item.x, 0, b.item.z, b.item.rot);
        if (x >= a.x0 && x <= a.x1 && z >= a.z0 && z <= a.z1) best = h;
      }
    }
    return best;
  }

  /// Muebles apoyados directamente sobre este.
  List<int> onTopOf(int uid) {
    final b = _bodies[uid];
    if (b == null) return const [];
    final tops = furnitureShapes[b.item.id]!.tops;
    return [
      for (final o in _bodies.values)
        if (o != b && _flat(o.full, b.full) && tops.any((t) => (b.item.y + t.$1 - o.item.y).abs() < 0.04)) o.item.uid,
    ];
  }

  /// Interruptor, puerta o instrumento; devuelve el nuevo estado. Las puertas abiertas dejan pasar y se abren lejos de [from].
  bool toggle(int uid, [Pos? from]) {
    final b = _bodies[uid], action = b?.item.def.action;
    if (b == null) return false;
    final p = b.item;
    switch (action) {
      case FurnitureAction.play:
        onChange?.call(uid, p);
        return true;
      case FurnitureAction.toggle || FurnitureAction.door:
        p.on = !p.on;
        if (action == FurnitureAction.door) {
          if (p.on && from != null) {
            final a = p.rot * math.pi / 2;
            p.side = (from.x - p.x) * math.sin(a) + (from.z - p.z) * math.cos(a) > 0 ? -1 : 1;
          }
          _doorway(b);
        }
        onChange?.call(uid, p);
        return p.on;
      default:
        return false;
    }
  }

  /// Deja una puerta o un interruptor como lo dejó otra persona; un instrumento, suena.
  void turn(int uid, {required bool on, required bool back}) {
    final b = _bodies[uid], action = b?.item.def.action;
    if (b == null || action != FurnitureAction.play && action != FurnitureAction.toggle && action != FurnitureAction.door) return;
    if (action != FurnitureAction.play) {
      b.item
        ..on = on
        ..side = back ? -1 : 1;
      if (action == FurnitureAction.door) _doorway(b);
    }
    onChange?.call(uid, b.item);
  }

  /// Dónde se acomoda el personaje. En sofás y bancas, el sitio más cercano a [near] la primera vez; después lo conserva.
  /// En el columpio conviene pedirlo en cada frame para seguir el vaivén.
  Seat? seat(int uid, Pos near) {
    final b = _bodies[uid], action = b?.item.def.action;
    if (b == null || action != FurnitureAction.sit && action != FurnitureAction.lie) return null;
    final p = b.item, seats = furnitureShapes[p.id]!.seats;
    if (seats.isEmpty) return null;
    final a = p.rot * math.pi / 2, s = math.sin(a), c = math.cos(a);
    if (b.seatedAgo > 0.5) {
      var least = double.infinity;
      for (final (i, q) in seats.indexed) {
        final d = Spot(p.x + q.x * c + q.z * s, 0, p.z - q.x * s + q.z * c).flatDistance(near.x, near.z);
        if (d < least - 1e-6) {
          least = d;
          b.seat = i;
        }
      }
    }
    b.seatedAgo = 0;
    final q = seats[b.seat], swing = p.id == 'swing', lying = action == FurnitureAction.lie;
    final y = swing ? swingPivot - swingRope * math.cos(p.angle) : q.y, z = swing ? -swingRope * math.sin(p.angle) : q.z;
    return Seat(Spot(p.x + q.x * c + z * s, p.y + y - (lying ? 0 : 0.5), p.z - q.x * s + z * c, a), lying: lying);
  }

  /// Mueble utilizable al alcance de la mano; entre dos parecidos gana el que se tiene delante.
  Placed? nearestUsable(Pos p, double yaw) {
    Placed? best;
    var least = 1.9;
    for (final f in items.values) {
      final def = f.def;
      if (def.action == null || f.y > p.y + 1.8 || f.y + def.h < p.y - 0.2) continue;
      final dx = f.x - p.x, dz = f.z - p.z;
      final gx = math.max(0, dx.abs() - def.widthAt(f.rot) / 2), gz = math.max(0, dz.abs() - def.depthAt(f.rot) / 2), gap = math.sqrt(gx * gx + gz * gz);
      if (gap >= 1.4) continue;
      final away = math.sqrt(dx * dx + dz * dz), score = gap - 0.5 * (dx * math.sin(yaw) + dz * math.cos(yaw)) / (away == 0 ? 1 : away);
      if (score >= least) continue;
      least = score;
      best = f;
    }
    return best;
  }

  /// Vaivén de los columpios: con alguien sentado cogen impulso.
  void update(double dt) {
    _time += dt;
    for (final b in _bodies.values) {
      b.seatedAgo += dt;
    }
    for (final b in _swings) {
      final used = b.seatedAgo < 0.25;
      b.push = damp(b.push, used ? 0.42 : 0.035, used ? 0.7 : 1.1, dt);
      b.item.angle = math.sin((_time + b.item.uid * 1.7) * 2.4) * b.push;
    }
  }

  /// Caja completa del mueble, también si es atravesable.
  void boxOf(Placed p, Box out) => out.setFrom(_bodies[p.uid]!.full);

  /// Cada mueble: [id, x, y, z, giro, color, encendido].
  Object serialize() {
    double r(double v) => (v * 1000).round() / 1000;
    return [
      for (final p in items.values) [p.id, r(p.x), r(p.y), r(p.z), p.rot, p.color, p.on ? 1 : 0],
    ];
  }

  /// Sustituye todo. Lo que no se entienda se salta.
  void load(Object? data) {
    clear();
    if (data is! List) return;
    for (final e in data) {
      if (e case [String id, num x, num y, num z, int rot, ...final rest]) {
        final color = rest.isNotEmpty && rest[0] is int ? rest[0] as int : furnitureById[id]?.color ?? 0xFFFFFF;
        add(id: id, x: x.toDouble(), y: y.toDouble(), z: z.toDouble(), rot: rot, color: color, on: rest.length > 1 && rest[1] == 1);
      }
    }
  }

  @override
  void collect(Box region, List<Solid> out) {
    for (final b in _bodies.values) {
      if (b.solids.isEmpty || !b.full.overlaps(region)) continue;
      for (var i = 0; i < b.solids.length; i++) {
        if (b.solids[i].overlaps(region)) out.add(b.solids[i]);
      }
    }
  }

  /// Deja en [RayHit.target] el uid (int).
  @override
  void raycast(Ray ray, RayHit hit) {
    for (final b in _bodies.values) {
      // Primero la caja completa, con margen para la hoja de una puerta abierta.
      final f = b.full;
      _probe.set(f.x0 - 1, f.y0 - 0.1, f.z0 - 1, f.x1 + 1, f.y1 + 0.3, f.z1 + 1);
      if (!_touches(ray, _probe, hit.distance)) continue;
      for (var i = 0; i < b.pick.length; i++) {
        hit.box(ray, b.pick[i], b.item.uid);
      }
    }
  }

  static bool _touches(Ray r, Box b, double max) {
    var t0 = 0.0, t1 = max;
    bool axis(double o, double d, double lo, double hi) {
      if (d.abs() < 1e-9) return o >= lo && o <= hi;
      final p = (lo - o) / d, q = (hi - o) / d;
      t0 = math.max(t0, math.min(p, q));
      t1 = math.min(t1, math.max(p, q));
      return t0 <= t1;
    }

    return axis(r.ox, r.dx, b.x0, b.x1) && axis(r.oy, r.dy, b.y0, b.y1) && axis(r.oz, r.dz, b.z0, b.z1);
  }
}
