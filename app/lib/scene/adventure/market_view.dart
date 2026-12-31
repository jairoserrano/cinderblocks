import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import '../batch.dart';
import '../labels.dart';
import '../materials.dart';
import 'adventure_models.dart';

/// Las monedas del sitio en el que se está, el puesto del pueblo (los de los mundos van con su mundo) y el rótulo de la tienda.
class MarketView {
  MarketView(this._market, AdventureModels models, Materials materials)
    : _coins = Batch('monedas', models.prop('moneda'), materials.matte(glow: 0.55), shadows: false),
      _stall = Batch('tienda', models.prop('tienda'), materials.matte(), still: true) {
    for (final MapEntry(:key, :value) in _market.coins.entries) {
      _first[key] = _coins.length;
      for (var i = 0; i < value.length; i++) {
        _coins.add(0, -50, 0, sx: 0.01);
      }
    }
    final at = _market.stalls.first.at;
    _stall.add(at.x, at.y, at.z, yaw: at.yaw);
    node.addAll([_coins.node, _stall.node]);
    Label.text(materials, 'Tienda', fill: const Color(0xFFFFF3C9), outline: const Color(0xFF4A2F7C), height: 0.5).then((l) {
      node.add((_sign = l).node);
    });
  }

  final Market _market;
  final node = Node(name: 'mercado');
  final Batch _coins, _stall;
  final _first = <WorldId?, int>{};
  Label? _sign;
  WorldId? _shown;

  void update(double time, WorldId? here, Facing facing) {
    if (here != _shown) {
      final old = _first[_shown]!, n = _market.coins[_shown]!.length;
      for (var i = 0; i < n; i++) {
        _coins.hide(old + i);
      }
      _shown = here;
    }
    final coins = _market.coins[here]!, first = _first[here]!;
    for (var i = 0; i < coins.length; i++) {
      final c = coins[i];
      var size = 1.15, y = c.y + math.sin(time * 2.2 + i) * 0.08, spin = time * 2.4 + i;
      if (c.taken) {
        // Salta, gira deprisa y se va encogiendo.
        final u = c.at < 0 ? 1.0 : (time - c.at) / 0.45;
        size = u < 1 ? 1.15 * (1 - u * u) : 0;
        y += u * 1.3;
        spin += u * 9;
      }
      size <= 0 ? _coins.hide(first + i) : _coins.place(first + i, c.x, y, c.z, yaw: spin, sx: size);
    }
    final sign = _sign;
    if (sign == null) return;
    final at = _market.stall(here).at, dx = at.x - facing.eye.x, dz = at.z - facing.eye.z, seen = dx * dx + dz * dz < 2500;
    sign.node.visible = seen;
    if (seen) sign.place(at.x, at.y + 4.75, at.z, facing);
  }
}
