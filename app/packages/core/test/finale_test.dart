import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

void main() {
  const dt = 1 / 30;
  final island = Island.fromJson(jsonDecode(File('../../assets/world/island.json').readAsStringSync()) as Map<String, Object?>);
  late EventBus events;
  late WorldSim world;
  late Story story;
  late Player p;
  final heard = <GameEvent>[];

  Map<String, Object> done(int n) => {
    'wins': [
      for (var i = 0; i < n; i++) const [1, 0, 0],
    ],
  };

  /// Una partida con esos mundos a salvo y la muralla ganada.
  Map<String, Object?> saved(List<WorldId> worlds, {Object? finale}) => {
    'chapter': 'mundos',
    'worlds': {for (final w in worlds) w.name: done(3)},
    'kittens': {'momo': 3},
    'saga': {
      'armor': true,
      'blessed': true,
      'met': true,
      'siege': {'step': 'rescate'},
      'finale': ?finale,
    },
  };
  const first = [WorldId.arrecife, WorldId.volcan, WorldId.selva];

  Adventure make([Object? data]) {
    heard.clear();
    events = EventBus()..listen(heard.add);
    world = WorldSim(island, events);
    story = Story(events, heroName: () => 'Prueba', groundY: island.groundY, flag: const Spot(0, 0, 0), nearestStar: (_, _) => null);
    p = Player()..grounded = true;
    final a = Adventure(
      events,
      villageY: island.groundY,
      floorAt: (_, _) => Lot.y.toDouble(),
      villageRespawn: () => island.spawn,
      starsDone: () => true,
      zoneAt: island.zoneAt,
      people: story.neighbors,
      water: island.water,
    )..load(data);
    a.twin.name = 'Prueba';
    return a;
  }

  void step(Adventure a) {
    p.grounded = true;
    story.update(dt, p.pos);
    a.update(dt, p);
  }

  void spend(Adventure a, double s) {
    for (var t = 0.0; t < s; t += dt) {
      step(a);
    }
  }

  /// Lee lo que haya que contar, eligiendo siempre la opción [pick].
  void read(Adventure a, [int pick = 0]) {
    for (var n = a.takeNews(); n != null; n = a.answer(n.options.isEmpty ? 0 : pick)) {}
  }

  void enter(Adventure a, WorldId id) {
    final s = a.travel(id);
    p.teleport(s.x, s.y, s.z, s.yaw);
    spend(a, 0.2);
    expect(a.here!.def.id, id);
    read(a);
  }

  void win(Adventure a, WorldId id) {
    enter(a, id);
    for (final r in a.atlas.land(id).runs) {
      r.wins[0] = 1;
    }
    // Lo que falta lo pone el último reto, superado de verdad.
    expect(a.atlas.land(id).saved, isTrue);
  }

  void play(Adventure a, StoryScene s, {int pick = 0}) {
    expect(a.scene, s);
    a.scene = null;
    if (a.heroSpot(s) case final h?) p.teleport(h.x, h.y, h.z, h.yaw);
    final shots = a.shots(s);
    for (var i = 0; i < shots.length; i++) {
      a.showShot(s, i);
      for (var t = 0.0; t <= 1; t += 0.05) {
        a
          ..update(dt, null)
          ..perform(s, i, t);
        for (final f in [a.dragon, a.phoenix, a.viper]) {
          expect(f.pos.x.isFinite && f.pos.y.isFinite && f.pos.z.isFinite, isTrue);
        }
      }
    }
    a.endScene(s);
    read(a, pick);
  }

  /// Pelea sin moverse, acertando con esa frecuencia. Devuelve los segundos.
  double fight(Adventure a, double skill, {double limit = 300}) {
    final random = math.Random(5), b = a.battle!;
    Ember? judged;
    var t = 0.0;
    for (; t < limit && a.battle == b; t += dt) {
      final e = b.near;
      if (e != null && !identical(e, judged)) {
        judged = e;
        if (random.nextDouble() < skill) b.strike();
      }
      if (e == null) judged = null;
      step(a);
      expect(b.boss.pos.x.isFinite, isTrue);
    }
    return t;
  }

  void talkTo(Adventure a, Object what, [int pick = 0]) {
    expect(a.nearest(p.pos), what);
    expect(a.prompt(what), isNotNull);
    for (var n = a.talk(what); n != null; n = a.answer(n.options.isEmpty ? 0 : pick)) {}
  }

  void go(Spot s) => p.teleport(s.x, s.y + 0.02, s.z, s.yaw);

  for (final swap in [false, true]) {
    test('del rapto al final ${swap ? 'jugando con Stella' : 'con los dos juntos'}', () {
      final a = make(saved(first));
      // Una partida de la 0.6 sigue por donde iba.
      expect((a.saga, a.atlas.gate(WorldId.luna).open, a.atlas.gate(WorldId.cumbre).open), (SagaStep.luna, true, false));
      expect(a.quest!.id, 'luna');
      enter(a, WorldId.luna);
      expect((a.stella.visible, a.phoenix.visible, a.caged!.$1), (true, true, a.stella));
      expect(a.nearest(p.pos), isNot(Relic.corro));
      go(a.ring);
      spend(a, 0.1);
      expect(a.nearest(p.pos), isNot(Relic.corro), reason: 'antes de los retos no se canta');
      win(a, WorldId.luna);
      go(a.ring);
      spend(a, 0.1);
      expect(a.quest!.id, 'rescate');
      talkTo(a, Relic.corro);
      play(a, StoryScene.nana);
      expect(a.battle!.foe, Foe.alba);
      final good = fight(a, 0.95);
      play(a, StoryScene.estrella, pick: swap ? 1 : 0);
      if (swap) {
        play(a, StoryScene.cambio);
        expect(heard.whereType<RolesChanged>(), hasLength(1));
      }
      expect((a.saga, a.swapped, a.battle), (SagaStep.camino, swap, null));
      expect(a.caged?.$1, swap ? a.twin : null);
      spend(a, 0.2);
      expect((a.atlas.gate(WorldId.cumbre).open, a.atlas.gate(WorldId.nido).open), (true, false));

      // Guardar y volver a mitad de camino.
      final b = make(a.serialize());
      expect(b.serialize(), a.serialize());
      expect((b.saga, b.swapped), (SagaStep.camino, swap));
      win(b, WorldId.cumbre);
      spend(b, 0.2);
      expect(b.atlas.gate(WorldId.nido).open, isTrue);
      enter(b, WorldId.nido);
      expect((b.dragon.visible, b.viper.visible, b.twin.visible, b.stella.visible), (true, true, swap, !swap));
      win(b, WorldId.nido);
      go(Land.front(Spot(b.nest.x, b.nest.y, b.nest.z, 0), 4.6));
      spend(b, 0.1);
      expect(b.quest!.id, 'vibora');
      talkTo(b, Relic.nido);
      play(b, StoryScene.tesoros);
      expect(b.battle!.foe, Foe.vibora);
      final last = fight(b, 0.95);
      play(b, StoryScene.espejo);
      play(b, StoryScene.fin);
      go(const Spot(2.4, 0, -7.8));
      expect((b.free, b.celebrating, b.here, b.quest?.id == 'vibora'), (true, true, null, false));
      spend(b, 6);
      expect(b.ash, lessThan(0.05));
      expect((b.partner, b.partner.visible, b.dragon.visible, b.phoenix.visible), (swap ? b.twin : b.stella, true, true, true));
      final again = make(b.serialize());
      expect((again.free, again.swapped, again.partner.visible), (true, swap, true));
      print('${swap ? 'papeles cambiados' : 'juntos'}: Alba ${good.toStringAsFixed(0)} s, víbora ${last.toStringAsFixed(0)} s');
    });
  }

  for (final foe in [Foe.alba, Foe.vibora, Foe.juego]) {
    test('contra ${foe.name} (${foe.kind.name}) se gana fallando mucho, y se puede repetir', () {
      final a = make(saved(WorldId.values, finale: {'step': 'libre'}));
      if (foe == Foe.juego) {
        go(const Spot(0, 0, -8));
        spend(a, 0.2);
        go(a.siege.bell);
        spend(a, 0.1);
        talkTo(a, Relic.campana);
        go(const Spot(0, 0, -8));
      } else {
        enter(a, foe == Foe.alba ? WorldId.luna : WorldId.nido);
        go(foe == Foe.alba ? a.ring : Land.front(Spot(a.nest.x, a.nest.y, a.nest.z, 0), 4.6));
        spend(a, 0.1);
        talkTo(a, foe == Foe.alba ? Relic.corro : Relic.nido);
      }
      final b = a.battle!, before = a.market.purse, t = fight(a, 0.45);
      print('${foe.name}: ${t.toStringAsFixed(0)} s, ${b.falls} respiros');
      expect((a.battle, a.scene, a.market.purse), (null, null, before + 1));
      expect(t, lessThan(220));
    });
  }

  test('la víbora se esconde y sale por otro lado, y Alba nunca se pone a la espalda', () {
    final a = make(saved(WorldId.values, finale: {'step': 'libre'}));
    enter(a, WorldId.nido);
    go(Land.front(Spot(a.nest.x, a.nest.y, a.nest.z, 0), 4.6));
    spend(a, 0.1);
    talkTo(a, Relic.nido);
    var low = 99.0, sides = <int>{};
    for (var t = 0.0; t < 40; t += dt) {
      step(a);
      low = math.min(low, a.viper.pos.y - a.nest.y);
      if (t > 4) sides.add((math.atan2(a.viper.pos.x - a.nest.x, a.viper.pos.z - a.nest.z) / (math.pi / 2)).round());
    }
    expect(low, lessThan(-4));
    expect(sides.length, greaterThan(1));
  });

  test('los aros del cielo están libres y se pueden cruzar todos a tiempo', () {
    final a = make(saved(WorldId.values, finale: {'step': 'libre'})), out = <Solid>[];
    for (final h in Ride.spots) {
      world.collect(Box(h.x - 4, h.y - 4, h.z - 4, h.x + 4, h.y + 4, h.z + 4), out..clear());
      expect(out, isEmpty, reason: '${h.x.toStringAsFixed(0)}, ${h.y.toStringAsFixed(0)}, ${h.z.toStringAsFixed(0)}');
    }
    go(Land.front(Adventure.den, 3.4));
    spend(a, 0.2);
    expect(a.dragon.visible, isTrue);
    talkTo(a, Relic.tizon);
    final r = a.game! as Ride, d = a.dragon;
    var t = 0.0;
    for (; t < 90 && a.game == r; t += dt) {
      final to = r.next;
      // Vuela torpe: gira de golpe y corrige la altura con un botón.
      final turn = to == null ? 0.0 : angleDelta(d.yaw, math.atan2(to.at.x - d.pos.x, to.at.z - d.pos.z));
      a.fly(dt, r, p, turn > 0.06 ? -1 : (turn < -0.06 ? 1 : 0), to == null || (to.at.y - d.pos.y).abs() < 0.6 ? 0 : (to.at.y > d.pos.y ? 1 : -1));
      a.update(dt, p);
    }
    print('vuelo: ${r.score} aros en ${t.toStringAsFixed(0)} s');
    expect(r.score, r.goal);
    expect((a.game, a.records['vuelo']), (null, r.goal));
    expect(p.pos.y, lessThan(1));
  });

  test('la lluvia de estrellas da una moneda a quien corre, y ninguna a quien se queda quieto', () {
    for (final run in [true, false]) {
      final a = make(saved(WorldId.values, finale: {'step': 'libre'}));
      go(Land.front(AdventureSaga.porch, 1.8));
      spend(a, 0.2);
      talkTo(a, a.stella);
      final g = a.game! as StarRain;
      for (var t = 0.0; t < 60 && a.game == g; t += dt) {
        FallingStar? best;
        for (final s in g.stars) {
          if (s.live && (best == null || s.y < best.y)) best = s;
        }
        if (run && best != null) {
          final dx = best.x - p.pos.x, dz = best.z - p.pos.z, d = math.sqrt(dx * dx + dz * dz), k = math.min(1.0, runSpeed * 0.8 * dt / math.max(d, 0.01));
          p.pos.set(p.pos.x + dx * k, 0.02, p.pos.z + dz * k);
        }
        step(a);
      }
      print('lluvia: ${g.score}');
      expect(a.game, isNull);
      expect(a.market.purse, run ? 1 : 0);
    }
  });

  test('se cambia de papeles y se vuelve a contar la historia', () {
    final a = make(saved(WorldId.values, finale: {'step': 'libre'}));
    go(Land.front(AdventureSaga.porch, 1.8));
    spend(a, 0.2);
    talkTo(a, a.stella, 1);
    expect((a.swapped, a.twin.visible, a.stella.visible), (true, true, false));
    spend(a, 0.1);
    talkTo(a, a.twin, 1);
    expect((a.swapped, a.stella.visible), (false, true));
    spend(a, 0.1);
    talkTo(a, a.stella, 2);
    expect((a.saga, a.free, a.stella.visible), (SagaStep.luna, false, true));
    enter(a, WorldId.luna);
    go(a.ring);
    spend(a, 0.1);
    talkTo(a, Relic.corro);
    expect(a.scene, StoryScene.nana);
  });

  test('con Copo se camina sobre el mar, y sin Copo no', () {
    for (final copo in [true, false]) {
      final a = make({
        ...saved(WorldId.values, finale: {'step': 'libre'}),
        'kittens': {'copo': 3},
        if (copo) 'with': 'copo',
      });
      final cmd = MoveCommand()..z = -1, space = ObstacleSet([world, a]);
      // Desde la playa del sur, andando mar adentro.
      var z = -20.0;
      while (island.groundY(0, z) > -0.6) {
        z -= 0.5;
      }
      p.teleport(0, island.groundY(0, z + 1) + 0.1, z + 1, math.pi);
      for (var t = 0.0; t < 6; t += dt) {
        a.update(dt, p);
        p.update(dt, cmd, space, (_) {});
      }
      expect(p.pos.y > island.water - 0.1, copo, reason: 'y ${p.pos.y}');
      if (copo) expect(p.pos.z, lessThan(z - 15));
    }
  });

  test('Iris baja del Arco cuando ya no falta nadie', () {
    final all = {
      for (final k in KittenId.values)
        if (k != KittenId.iris && k != KittenId.copo) k.name: 3,
    };
    final a = make({
      ...saved(WorldId.values, finale: {'step': 'libre'}),
      'kittens': {...all, 'copo': 2},
    });
    expect(a.cat(KittenId.iris).mode, KittenMode.lejos);
    enter(a, WorldId.cumbre);
    final c = a.cat(KittenId.copo);
    go(Spot(c.pos.x, c.pos.y, c.pos.z));
    spend(a, 0.1);
    talkTo(a, c);
    expect((c.friend, a.cat(KittenId.iris).mode), (true, KittenMode.suelto));
    read(a);
    final home = a.travel(null);
    go(home);
    spend(a, 0.2);
    final i = a.cat(KittenId.iris);
    go(Spot(i.pos.x, i.pos.y, i.pos.z - 1));
    spend(a, 0.1);
    talkTo(a, i);
    expect(i.friend, isTrue);
  });
}
