import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

/// Monedas y tiendas, en la isla y los mundos de verdad.
void main() {
  final island = Island.fromJson(jsonDecode(File('../../assets/world/island.json').readAsStringSync()) as Map<String, Object?>);
  final atlas = Atlas(), quiet = EventBus(), world = WorldSim(island, quiet), box = Box(), hits = <Solid>[];
  final siege = Siege(quiet, const [], island.groundY);
  Market make([EventBus? events]) => Market(events ?? EventBus(), atlas, island.groundY);

  bool free(double x, double z, double r) {
    final y = island.groundY(x, z);
    if (y <= island.water + 0.3) return false;
    box.set(x - r, y + 0.35, z - r, x + r, y + 1.8, z + r);
    hits.clear();
    world.collect(box, hits);
    return !hits.any((s) => s.overlaps(box));
  }

  test('a todas las monedas del pueblo se llega andando', () {
    const n = 180;
    int id(int i, int j) => j * n + i;
    final seen = List.filled(n * n, false), queue = [id((island.spawn.x + 90).round(), (island.spawn.z + 90).round())];
    seen[queue.first] = true;
    while (queue.isNotEmpty) {
      final c = queue.removeLast(), i = c % n, j = c ~/ n;
      for (final (a, b) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final k = i + a, l = j + b;
        if (k < 0 || l < 0 || k >= n || l >= n || seen[id(k, l)] || !free(k - 90, l - 90, 0.35)) continue;
        if ((island.groundY(k - 90, l - 90) - island.groundY(i - 90, j - 90)).abs() > 1.05) continue;
        seen[id(k, l)] = true;
        queue.add(id(k, l));
      }
    }
    for (final c in make().coins[null]!) {
      expect(seen[id((c.x + 90).round(), (c.z + 90).round())], isTrue, reason: 'moneda en ${c.x}, ${c.z}');
      // Ni dentro de la muralla ni del refugio, que llegan después.
      for (final w in siege.walls) {
        expect(w.at.flatDistance(c.x, c.z), greaterThan(5.5));
      }
      expect(siege.shelter.flatDistance(c.x, c.z), greaterThan(6));
      expect(Lot.contains(c.x, c.z), isFalse);
    }
  });

  test('las de los mundos están en suelo firme y al alcance', () {
    for (final l in atlas.lands) {
      final reach = l.ground.reachable(l.portal);
      expect(l.coins, hasLength(8));
      for (final c in l.coins) {
        expect(reach[l.ground.cellAt(c.x, c.z)], 1);
        box.set(c.x - 0.3, c.y + 0.4, c.z - 0.3, c.x + 0.3, c.y + 1.6, c.z + 0.3);
        hits.clear();
        l.solids.collect(box, hits);
        expect(hits.where((s) => s.overlaps(box)), isEmpty, reason: '${l.def.name} ${c.x}, ${c.z}');
      }
    }
  });

  test('cada tienda está en llano, con sitio para probarse la ropa', () {
    for (final s in make().stalls) {
      final l = s.world == null ? null : atlas.land(s.world!);
      double floor(double x, double z) => l == null ? island.groundY(x, z) : l.ground.heightAt(x, z) ?? -99;
      for (var v = 0.0; v < 7; v += 0.5) {
        final p = Land.front(s.at, v);
        expect(floor(p.x, p.z), closeTo(s.at.y, 0.35), reason: '${s.world} a $v m');
        if (v < 2.6) continue;
        box.set(p.x - 0.5, p.y + 0.4, p.z - 0.5, p.x + 0.5, p.y + 1.7, p.z + 0.5);
        hits.clear();
        l == null ? world.collect(box, hits) : l.solids.collect(box, hits);
        expect(hits.where((q) => q.overlaps(box)), isEmpty, reason: '${s.world} a $v m');
      }
      if (l == null) continue;
      // Cerca del portal, sin taparlo ni tapar un reto.
      expect(s.at.flatDistance(l.portal.x, l.portal.z), inInclusiveRange(4.5, 9));
      expect(s.at.flatDistance(l.entrance.x, l.entrance.z), greaterThan(3.4));
      for (final g in l.gates) {
        expect(g.flatDistance(s.at.x, s.at.z), greaterThan(5));
      }
    }
  });

  test('se recogen una vez, se compra si alcanza y todo se guarda', () {
    final log = <GameEvent>[], m = make(EventBus()..listen(log.add)), c = m.coins[null]!.first, p = Pos()..set(c.x, c.y - 0.9, c.z);
    m
      ..update(1, p, null, 1.3)
      ..update(2, p, null, 1.3);
    expect(m.purse, 1);
    expect(log.whereType<CoinsEarned>().single.at, isNotNull);
    final pack = packs.first;
    expect(m.buy(pack), isFalse);
    m.earn(pack.price);
    expect(m.buy(pack), isTrue);
    expect(m.buy(pack), isFalse, reason: 'no se paga dos veces');
    expect(m.purse, 1);
    final again = make()..load(jsonDecode(jsonEncode(m.serialize())));
    expect((again.purse, again.owned.single, again.coins[null]!.first.taken, again.coins[null]![1].taken), (1, pack.id, true, false));
    expect(
      () => make()
        ..load({
          'purse': 'x',
          'owned': 3,
          'taken': {
            'pueblo': [99, -1, 'a'],
          },
        }),
      returnsNormally,
    );
  });

  test('el catálogo cuadra: cada accesorio existe, es de un solo pack y las monedas alcanzan', () {
    final all = {...hats, ...glasses, ...backs}, extras = [for (final p in packs) ...p.extras];
    expect(extras.toSet(), hasLength(extras.length));
    for (final p in packs) {
      expect(all.keys, containsAll([p.look.hat, p.look.glasses, p.look.back]));
      expect([p.look.hat, p.look.glasses, p.look.back], containsAll(p.extras), reason: '${p.id} se ve con lo que da');
      expect(p.extras, isNotEmpty);
      for (final id in [p.look.hat, p.look.glasses, p.look.back]) {
        expect(packOf[id] == null || packOf[id] == p, isTrue, reason: '${p.id} no enseña algo de otro pack');
      }
    }
    // En cada sitio hay algo que comprar, y con lo del suelo y ganar cada reto en fácil y en medio da para todo.
    final m = make(), found = m.coins.values.fold<int>(0, (n, l) => n + l.length), prizes = atlas.lands.length * 3 * (1 + 2);
    for (final s in m.stalls) {
      expect(m.shelf(s.world), isNotEmpty);
    }
    expect(found + prizes, greaterThanOrEqualTo(packs.fold<int>(0, (n, p) => n + p.price)));
    expect(m.coins[null]!.length, greaterThanOrEqualTo(m.shelf(null).first.price * 3));
    // La ropa de un vecino no cambia la cara ni el pelo de quien se la pone.
    const me = AvatarLook(name: 'Ana', hair: 'hair_braids', face: 'cat', skinColor: 0x48291A);
    final on = me.dressed(packs.first.look);
    expect((on.name, on.hair, on.face, on.skinColor, on.hat), ('Ana', 'hair_braids', 'cat', 0x48291A, 'hat_builder'));
  });

  test('la sorpresa del creador no regala lo de la tienda', () {
    final random = math.Random(3);
    var seen = 0;
    for (var i = 0; i < 400; i++) {
      final free = surpriseLook(const AvatarLook(), random), mine = surpriseLook(const AvatarLook(), random, {'lia'});
      for (final id in [free.hat, free.glasses, free.back]) {
        expect(packOf[id], isNull);
      }
      if (mine.hat == 'hat_builder') seen++;
    }
    expect(seen, greaterThan(0));
  });

  test('los rasgos se conservan con cualquier ropa, al azar y al guardar', () {
    const boy = AvatarLook(name: 'Leo', features: 'strong', beard: 'beard_goatee', hair: 'hair_crop', bottom: 'shorts');
    for (final l in [for (final s in skins) boy.wearing(s.look), for (final p in packs) boy.dressed(p.look)]) {
      expect((l.name, l.features, l.beard, l.hair, l.bottom.startsWith('skirt')), ('Leo', 'strong', 'beard_goatee', 'hair_crop', false));
    }
    const girl = AvatarLook(name: 'Ana');
    expect([for (final s in skins) girl.wearing(s.look).bottom], [for (final s in skins) s.look.bottom]);
    final random = math.Random(5), beards = <String>{};
    for (var i = 0; i < 200; i++) {
      final l = surpriseLook(boy, random), g = surpriseLook(girl, random);
      beards.add(l.beard);
      expect(l.isMan && boyHairs.contains(l.hair) && !l.bottom.startsWith('skirt'), isTrue);
      expect((g.isMan, g.beard), (false, 'none'));
    }
    expect(beards.length, greaterThan(2));
    expect(validLook(boy.toJson(), random), boy);
    // Una partida de antes no trae rasgos, y unos dañados no rompen nada.
    final old = boy.toJson()..removeWhere((k, _) => k == 'features' || k == 'beard');
    expect((validLook(old, random).features, validLook(old, random).beard), ('soft', 'none'));
    expect(validLook({...boy.toJson(), 'features': 'x', 'beard': 7}, random).isMan, isFalse);
  });

  test('los hombres del pueblo tienen rasgos de hombre', () {
    expect(
      [
        for (final n in npcs)
          if (n.look.isMan) n.id,
      ],
      ['tomas', 'musgo', 'nube', 'pixel'],
    );
  });
}
