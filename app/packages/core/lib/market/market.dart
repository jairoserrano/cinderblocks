import 'dart:math' as math;

import '../adventure/land.dart';
import '../adventure/worlds.dart';
import '../catalog/packs.dart';
import '../events.dart';
import '../geom.dart';
import '../world/box_index.dart';

/// Una moneda por el suelo.
class Coin {
  Coin(this.x, this.y, this.z);
  final double x, y, z;
  bool taken = false;

  /// Momento en que se recogió, para animarla.
  double at = -1;
}

/// El puesto de Don Caracol en un sitio. Mira hacia uno de los cuatro rumbos.
class Stall {
  Stall(this.world, this.at, this.hello);

  /// null = el pueblo.
  final WorldId? world;
  final Spot at;

  /// Con qué recibe.
  final String hello;

  /// Dónde se pone quien compra: delante, de espaldas al puesto y de cara a la cámara.
  late final Spot counter = Land.front(at, 3.7);

  /// Con lo que se choca: el caracol entero, concha y mostradores.
  static List<Solid> solids(Spot at) {
    final a = Land.front(at, 0.25);
    final (hx, hz) = math.sin(at.yaw).abs() > 0.5 ? (2.05, 1.5) : (1.5, 2.05);
    return [Solid(a.x - hx, at.y - 0.5, a.z - hz, a.x + hx, at.y + 2.7, a.z + hz)];
  }
}

/// Monedas, tiendas y lo comprado. Sin nada visual. Se gana jugando: aquí no hay dinero de verdad.
class Market {
  Market(this.events, Atlas atlas, double Function(double x, double z) villageY) {
    stalls.add(Stall(null, Spot(_village.x, villageY(_village.x, _village.z), _village.z, _village.yaw), _hellos[null]!));
    coins[null] = [for (final (x, z) in _villageCoins) Coin(x, villageY(x, z) + height, z)];
    for (final l in atlas.lands) {
      stalls.add(Stall(l.def.id, l.stall, _hellos[l.def.id] ?? _hellos[null]!));
      coins[l.def.id] = [for (final s in l.coins) Coin(s.x, s.y + height, s.z)];
    }
    _solids = BoxIndex(Stall.solids(stalls.first.at));
  }

  final EventBus events;
  final stalls = <Stall>[];

  /// Por sitio; null = el pueblo.
  final coins = <WorldId?, List<Coin>>{};
  late final BoxIndex _solids;

  /// Monedas en el bolsillo y packs comprados.
  int purse = 0;
  final owned = <String>{};

  /// A qué altura flota una moneda sobre el suelo.
  static const height = 0.95;

  static const _village = Spot(-37, 0, 4, math.pi);

  /// Repartidas para que apetezca pasear: ninguna queda a menos de veinte pasos de otra. La prueba vigila que se llegue a pie.
  static const _villageCoins = <(double, double)>[
    (0, -14),
    (-14, 2),
    (11, 7),
    (-6, 21),
    (19, 24),
    (17, 49),
    (-23, 30),
    (-36, 45),
    (-35, 15),
    (-28, -13),
    (-54, -7),
    (-31, -40),
    (-7, -38),
    (17, -40),
    (32, -18),
    (30, 1),
    (49, -26),
    (55, 23),
  ];

  static const _hellos = <WorldId?, String>{
    null: '¡Pasa, pasa! Pruébate lo que quieras: probar es gratis. Y sin prisa, que aquí el que atiende es un caracol.',
    WorldId.arrecife: '¿Que cómo llegué antes que tú? Saliendo antes. Muchísimo antes.',
    WorldId.volcan: 'Aquí todo está calentito, recién hecho. ¡Y con este suelo voy rapidísimo! Bueno, casi.',
    WorldId.cumbre: '¡Brrr! Menos mal que llevo la casa puesta. Pasa, que hay estufa. Pequeña, pero hay.',
    WorldId.luna: 'Aquí peso tan poquito que por fin corro. ¡Mira qué rápido! ¿No? Pues yo lo noto.',
    WorldId.gruta: 'La vecina de ahí dentro ronca con los ojos abiertos. Yo no digo nada. Yo solo vendo sombreros.',
    WorldId.selva: 'Cuidado, que el suelo resbala un poco. Es culpa mía, perdón.',
  };

  Stall stall(WorldId? world) => stalls.firstWhere((s) => s.world == world);
  List<Pack> shelf(WorldId? world) => [
    for (final p in packs)
      if (p.shop == world) p,
  ];

  /// Puesto al alcance, o null.
  Stall? nearest(Pos p, WorldId? here) {
    for (var i = 0; i < stalls.length; i++) {
      final s = stalls[i];
      if (s.world == here && s.counter.flatDistance(p.x, p.z) < 2.3 && (s.at.y - p.y).abs() < 1.5) return s;
    }
    return null;
  }

  /// Recoge las monedas a menos de [reach].
  void update(double time, Pos p, WorldId? here, double reach) {
    final near = coins[here]!;
    for (var i = 0; i < near.length; i++) {
      final c = near[i];
      if (c.taken) continue;
      final dx = c.x - p.x, dz = c.z - p.z, dy = math.max(0.0, (c.y - p.y - 0.9).abs() - 0.6);
      if (dx * dx + dz * dz + dy * dy > reach * reach) continue;
      c
        ..taken = true
        ..at = time;
      purse++;
      events.emit(CoinsEarned(1, purse, at: Spot(c.x, c.y, c.z)));
    }
  }

  /// Premio por algo que no estaba en el suelo.
  void earn(int n) {
    purse += n;
    events.emit(CoinsEarned(n, purse));
  }

  /// Compra un pack si alcanza y no se tiene ya.
  bool buy(Pack p) {
    if (owned.contains(p.id) || purse < p.price) return false;
    purse -= p.price;
    owned.add(p.id);
    events.emit(PackBought(p.id, p.label, purse));
    return true;
  }

  void collect(Box region, List<Solid> out) => _solids.collect(region, out);
  void raycast(Ray ray, RayHit hit) => _solids.raycast(ray, hit);

  Object serialize() => {
    'purse': purse,
    'owned': [...owned],
    'taken': {
      for (final MapEntry(:key, :value) in coins.entries)
        if (value.any((c) => c.taken))
          key?.name ?? 'pueblo': [
            for (var i = 0; i < value.length; i++)
              if (value[i].taken) i,
          ],
    },
  };

  void load(Object? data) {
    if (data is! Map) return;
    if (data['purse'] case final int n) purse = n.clamp(0, 9999);
    if (data['owned'] case final List<Object?> ids) {
      owned.addAll([
        for (final p in packs)
          if (ids.contains(p.id)) p.id,
      ]);
    }
    if (data['taken'] case final Map<Object?, Object?> taken) {
      for (final MapEntry(:key, :value) in coins.entries) {
        final list = taken[key?.name ?? 'pueblo'];
        if (list is! List) continue;
        for (final i in list.whereType<int>()) {
          if (i >= 0 && i < value.length) value[i].taken = true;
        }
      }
    }
  }
}
