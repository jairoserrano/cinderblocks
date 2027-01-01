import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

import 'fighter.dart';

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

  /// Una partida con esos mundos a salvo, sus jefes vencidos y la muralla ganada. Sisi y Malva, solo si se dice.
  Map<String, Object?> saved(List<WorldId> worlds, {Object? finale, List<BossId> also = const []}) => {
    'chapter': 'mundos',
    'worlds': {for (final w in worlds) w.name: done(3)},
    'kittens': {'momo': 3},
    'saga': {
      'armor': true,
      'blessed': true,
      'met': true,
      'siege': {'step': 'rescate'},
      'finale': ?finale,
      'beaten': [
        'tizon',
        for (final w in worlds)
          if (w != WorldId.luna && w != WorldId.gruta) worldOf(w).boss.name,
        for (final b in also) b.name,
      ],
    },
  };
  const first = [WorldId.arrecife, WorldId.volcan, WorldId.selva];

  /// Todo ganado.
  Map<String, Object?> done0() => saved(WorldId.values, finale: {'step': 'libre'}, also: [BossId.sisi, BossId.malva]);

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
        for (final f in [for (final b in a.beasts) b.body]) {
          expect(f.pos.x.isFinite && f.pos.y.isFinite && f.pos.z.isFinite, isTrue);
        }
      }
    }
    a.endScene(s);
    read(a, pick);
  }

  /// Pelea hasta el final. Devuelve los segundos.
  double fight(Adventure a, double skill, {double limit = 600}) {
    final b = a.battle!, f = Fighter(b, p, skill);
    var t = 0.0;
    for (; t < limit && a.battle == b; t += dt) {
      f.act(dt);
      story.update(dt, p.pos);
      a.update(dt, p);
      expect(b.boss.pos.x.isFinite, isTrue);
    }
    p.pos.y = a.groundAt(p.pos.x, p.pos.z) + 0.02;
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
      expect((a.stella.visible, a.viper.visible, a.caged!.$1), (true, false, a.stella));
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
      expect(a.battle!.foe.id, BossId.sisi);
      expect(a.viperSize, 1);
      final good = fight(a, 0.95);
      play(a, StoryScene.estrella, pick: swap ? 1 : 0);
      if (swap) {
        play(a, StoryScene.cambio);
        expect(heard.whereType<RolesChanged>(), hasLength(1));
      }
      expect((a.saga, a.swapped, a.battle), (SagaStep.camino, swap, null));
      expect(a.caged?.$1, swap ? a.twin : null);
      expect((a.beast(BossId.sisi).friend, a.viperSize), (true, Adventure.cosy));
      spend(a, 0.2);
      expect((a.atlas.gate(WorldId.cumbre).open, a.atlas.gate(WorldId.gruta).open), (true, false));

      // Guardar y volver a mitad de camino.
      final b = make(a.serialize());
      expect(b.serialize(), a.serialize());
      expect((b.saga, b.swapped), (SagaStep.camino, swap));
      win(b, WorldId.cumbre);
      spend(b, 0.2);
      expect(b.atlas.gate(WorldId.gruta).open, isFalse, reason: 'falta ganarse a Ventisca');
      expect(b.quests.firstWhere((q) => q.id == 'jefe-cumbre').done, isFalse);
      final wolf = b.beast(BossId.ventisca);
      go(spotBy(b.here!.arena, 0, 0, 0));
      spend(b, 0.2);
      talkTo(b, wolf);
      expect(b.rival, wolf);
      play(b, StoryScene.jefe);
      expect(b.battle!.foe.id, BossId.ventisca);
      fight(b, 0.95);
      play(b, StoryScene.amigo);
      expect((wolf.friend, wolf.body.rainbow), (true, true));
      spend(b, 0.2);
      expect(b.atlas.gate(WorldId.gruta).open, isTrue);
      enter(b, WorldId.gruta);
      expect((b.witch.visible, b.twin.visible, b.malva.visible), (true, swap, false));
      go(spotBy(b.cave, 0, 0, -2));
      spend(b, 0.1);
      final hag = b.beast(BossId.malva);
      talkTo(b, hag);
      expect(b.scene, isNull, reason: 'sin los juguetes no escucha');
      win(b, WorldId.gruta);
      go(spotBy(b.cave, 0, 0, -2));
      spend(b, 0.1);
      expect(b.quest!.id, 'bruja');
      talkTo(b, hag);
      play(b, StoryScene.bruja);
      expect(b.battle!.foe.id, BossId.malva);
      final last = fight(b, 0.95);
      play(b, StoryScene.espejo);
      expect((hag.friend, b.wild), (true, 0));
      play(b, StoryScene.fin);
      go(const Spot(2.4, 0, -7.8));
      expect((b.free, b.celebrating, b.here, b.quest?.id == 'bruja'), (true, true, null, false));
      spend(b, 6);
      expect(b.ash, lessThan(0.05));
      expect((b.partner, b.partner.visible, b.dragon.visible, b.phoenix.visible), (swap ? b.twin : b.stella, true, true, true));
      final again = make(b.serialize());
      expect((again.free, again.swapped, again.partner.visible), (true, swap, true));
      print('${swap ? 'papeles cambiados' : 'juntos'}: Sisi ${good.toStringAsFixed(0)} s, Malva ${last.toStringAsFixed(0)} s');
    });
  }

  for (final foe in foes) {
    test('la revancha contra ${foe.name} se gana fallando mucho, y más deprisa con buen ojo', () {
      final times = <double>[];
      for (final skill in [0.95, 0.4]) {
        final a = make(done0()), b = a.beast(foe.id), home = a.landOf(foe.id);
        expect((a.free, a.wild), (true, 0));
        if (home == null) {
          go(const Spot(0, 0, -8));
          spend(a, 0.2);
          go(Land.front(Adventure.den, 3.4));
        } else {
          enter(a, home.def.id);
          final s = foe.id == BossId.malva ? a.hearth : spotBy(home.arena, 0, 0, 1.5);
          go(Spot(s.x, s.y, s.z));
        }
        spend(a, 0.2);
        talkTo(a, foe.id == BossId.malva ? a.malva : b, 1);
        spend(a, 0.1);
        final fightOn = a.battle!, before = a.market.purse, t = fight(a, skill);
        times.add(t);
        print('${foe.name} ($skill): ${t.toStringAsFixed(0)} s, ${fightOn.falls} respiros, ${(fightOn.falls + 1) * Battle.maxHearts - fightOn.hearts} corazones perdidos');
        expect((a.battle, a.scene, a.market.purse), (null, null, before + 2));
        expect(b.friend, isTrue);
        final hits = heard.whereType<Blow>().toList();
        expect(hits.fold(0, (n, h) => n + h.amount), greaterThanOrEqualTo(foe.health));
        expect(hits.map((h) => h.amount).toSet().length, greaterThan(5), reason: 'cada golpe quita una cantidad distinta');
      }
      expect(times[0], inInclusiveRange(25, 200));
      expect(times[1], lessThan(520));
    });
  }

  test('quien no hace nada no le gana a nadie, y cada caída le da un respiro al jefe', () {
    for (final foe in foes) {
      final b = Battle(EventBus(), foe, Flyer(), groundY: (_, _) => 0, random: math.Random(2)), q = Player();
      q.pos.set(0, 0, -3);
      for (var t = 0.0; t < 90; t += dt) {
        b.update(dt, q);
      }
      expect((b.hp, b.falls > 0, b.hearts > 0, b.round), (foe.health, true, true, Round.pelea), reason: foe.name);
    }
  });

  test('todo lo que hace un jefe avisa con tiempo para apartarse', () {
    for (final foe in foes) {
      final log = <GameEvent>[],
          b = Battle(EventBus()..listen(log.add), foe, Flyer(), groundY: (_, _) => 0, random: math.Random(4), shielded: false),
          q = Player();
      q.pos.set(0, 0, -3);
      final f = Fighter(b, q, 1);
      for (var t = 0.0; t < 400 && b.round != Round.fin; t += dt) {
        f.act(dt);
        b.update(dt, q);
      }
      print('${foe.name}: ${log.whereType<Moment>().where((m) => m.cue == Cue.hurt).length} golpes recibidos sin fallar');
      expect(b.round, Round.fin, reason: foe.name);
      expect(b.falls, 0, reason: foe.name);
    }
  });

  test('se monta en todos: los que vuelan suben y bajan, los que andan corren, y nadie cae al vacío', () {
    for (final foe in foes) {
      final a = make(done0()), b = a.beast(foe.id);
      go(const Spot(0, 0, -14));
      spend(a, 0.2);
      expect(a.ride(b, p), isTrue);
      expect((a.riding, a.flying, b.mount.visible, a.gear >> 4), (b, foe.saddle.fly, true, foe.id.index + 1));
      expect(a.nearest(p.pos), b);
      expect(a.prompt(b), startsWith('Bajar'));
      final from = Spot(p.pos.x, p.pos.y, p.pos.z);
      if (foe.saddle.fly) {
        for (var t = 0.0; t < 6; t += dt) {
          a
            ..fly(dt, p, 0.2, 1)
            ..update(dt, p);
        }
        expect(from.flatDistance(p.pos.x, p.pos.z), greaterThan(20), reason: foe.name);
        expect(p.pos.y, greaterThan(foe.id == BossId.tragamar ? 3 : 15), reason: foe.name);
        expect(a.rescue(p, -4), isNull);
        // Lejos, da la vuelta solo; y bajo él nunca hay menos del mínimo.
        for (var t = 0.0; t < 60; t += dt) {
          a
            ..fly(dt, p, 0, -1, floor: -1.2)
            ..update(dt, p);
        }
        expect(math.sqrt(p.pos.x * p.pos.x + p.pos.z * p.pos.z), lessThan(400), reason: foe.name);
        expect(b.mount.pos.y, greaterThan(-0.6), reason: foe.name);
        a.dismount(p, solid: false);
        expect(a.riding, b, reason: 'sobre el mar no se baja');
        a.dismount(p);
        a.update(dt, p);
        expect((a.riding, p.maxFall), (null, 7));
      } else {
        a.update(dt, p);
        expect(p.pace, foe.saddle.speed);
        final cmd = MoveCommand()..z = -1, space = ObstacleSet([world, a]);
        cmd.run = true;
        for (var t = 0.0; t < 2; t += dt) {
          a.update(dt, p);
          p.update(dt, cmd, space, (_) {});
          a.carry(Pos(p.pos.x, p.pos.y, p.pos.z), p, dt);
        }
        expect(b.mount.pos.y, closeTo(p.pos.y, 0.01));
        expect(from.flatDistance(p.pos.x, p.pos.z), greaterThan(9), reason: foe.name);
        a.dismount(p);
        a.update(dt, p);
        expect((a.riding, p.pace), (null, 1));
      }
    }
  });

  test('una partida de la 0.9 conserva a los amigos y le queda la bruja', () {
    final old = saved([...first, WorldId.luna, WorldId.cumbre], finale: {'step': 'libre'});
    (old['worlds']! as Map<String, Object?>)['nido'] = done(3);
    (old['saga']! as Map<String, Object?>).remove('beaten');
    final a = make(old);
    expect((a.saga, a.atlas.land(WorldId.gruta).saved, a.atlas.gate(WorldId.gruta).open), (SagaStep.camino, true, true));
    expect(
      [
        for (final b in a.beasts)
          if (b.friend) b.foe.id,
      ],
      [BossId.tizon, BossId.alba, BossId.sisi],
    );
    go(const Spot(0, 0, -8));
    spend(a, 0.2);
    expect(a.takeNews()!.title, '¡La historia ha crecido!');
    // Nunca se sube a quien no se ha vencido.
    expect(a.ride(a.beast(BossId.mandrok), p), isFalse);
  });

  test('las arenas están en llano, libres y lejos de portales y tiendas', () {
    final a = make(done0());
    for (final l in a.atlas.lands) {
      final at = l.arena, def = l.def.arena;
      if (def.radius == 0) continue;
      final low = <double>[], out = <Solid>[];
      for (var i = 0; i < 16; i++) {
        for (final r in [2.0, 5.0, 7.0]) {
          final x = at.x + math.sin(i * tau / 16) * r, z = at.z + math.cos(i * tau / 16) * r, h = l.ground.heightAt(x, z);
          expect(h, isNotNull, reason: l.def.name);
          low.add(h!);
          if (r > 5.5 && l.def.id == WorldId.luna) continue;
          l.solids.collect(Box(x - 0.3, h + 0.2, z - 0.3, x + 0.3, h + 1.6, z + 0.3), out);
        }
      }
      expect(low.reduce(math.max) - low.reduce(math.min), lessThan(1.3), reason: '${l.def.name}: ${low.toSet()}');
      expect(out, isEmpty, reason: '${l.def.name}: ${[for (final s in out) (s.x0 - at.x, s.z0 - at.z, s.y1 - at.y)]}');
      expect(at.flatDistance(l.portal.x, l.portal.z), greaterThan(12), reason: l.def.name);
      expect(at.flatDistance(l.stall.x, l.stall.z), greaterThan(9), reason: l.def.name);
      for (final r in l.runs) {
        for (final s in r.steps) {
          expect(at.flatDistance(s.x, s.z) > 6 || s.y > at.y + 6, isTrue, reason: '${l.def.name}: ${r.def.name} pasa por la arena');
        }
      }
    }
  });

  test('los aros del cielo están libres y se pueden cruzar todos a tiempo', () {
    final a = make(done0()), out = <Solid>[];
    for (final h in Ride.spots) {
      world.collect(Box(h.x - 4, h.y - 4, h.z - 4, h.x + 4, h.y + 4, h.z + 4), out..clear());
      expect(out, isEmpty, reason: '${h.x.toStringAsFixed(0)}, ${h.y.toStringAsFixed(0)}, ${h.z.toStringAsFixed(0)}');
    }
    go(Land.front(Adventure.den, 3.4));
    spend(a, 0.2);
    expect(a.dragon.visible, isTrue);
    talkTo(a, a.beast(BossId.tizon), 2);
    final r = a.game! as Ride, d = a.dragon;
    var t = 0.0;
    for (; t < 90 && a.game == r; t += dt) {
      final to = r.next;
      // Vuela torpe: gira de golpe y corrige la altura con un botón.
      final turn = to == null ? 0.0 : angleDelta(d.yaw, math.atan2(to.at.x - d.pos.x, to.at.z - d.pos.z));
      a.fly(dt, p, turn > 0.06 ? -1 : (turn < -0.06 ? 1 : 0), to == null || (to.at.y - d.pos.y).abs() < 0.6 ? 0 : (to.at.y > d.pos.y ? 1 : -1));
      a.update(dt, p);
    }
    print('vuelo: ${r.score} aros en ${t.toStringAsFixed(0)} s');
    expect(r.score, r.goal);
    expect((a.game, a.records['vuelo']), (null, r.goal));
    expect(p.pos.y, lessThan(1));
  });

  test('la lluvia de estrellas da una moneda a quien corre, y ninguna a quien se queda quieto', () {
    for (final run in [true, false]) {
      final a = make(done0());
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
    final a = make(done0());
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
        ...done0(),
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
      ...done0(),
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
