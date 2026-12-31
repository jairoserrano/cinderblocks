import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

/// La defensa del pueblo de principio a fin, en la isla de verdad.
void main() {
  const dt = 1 / 60;
  final island = Island.fromJson(jsonDecode(File('../../assets/world/island.json').readAsStringSync()) as Map<String, Object?>);
  late EventBus events;
  late List<GameEvent> log;
  late Story story;
  late WorldSim world;
  late Player p;

  Map<String, Object?> saved({Object? siege}) => {
    'chapter': 'mundos',
    'worlds': {
      for (final w in ['arrecife', 'volcan', 'selva'])
        w: {
          'wins': [
            for (var i = 0; i < 3; i++) [1, 0, 0],
          ],
        },
    },
    'kittens': {'momo': 3},
    'saga': {'armor': true, 'blessed': true, 'met': true, 'siege': ?siege},
  };

  Adventure make([Object? data]) {
    events = EventBus()..listen((e) => log.add(e));
    log = [];
    world = WorldSim(island, events);
    story = Story(events, heroName: () => 'Ana', groundY: island.groundY, flag: const Spot(0, 0, 0), nearestStar: (_, _) => null, random: math.Random(1));
    p = Player()..grounded = true;
    return Adventure(
      events,
      villageY: island.groundY,
      floorAt: (_, _) => 0,
      villageRespawn: () => island.spawn,
      starsDone: () => true,
      zoneAt: island.zoneAt,
      people: story.neighbors,
    )..load(data ?? saved());
  }

  void step(Adventure a) {
    story.update(dt, p.pos);
    a.update(dt, p);
  }

  void spend(Adventure a, double seconds) {
    for (var t = 0.0; t < seconds; t += dt) {
      step(a);
    }
  }

  void read(Adventure a) {
    for (var n = a.takeNews(); n != null; n = a.answer(0)) {}
  }

  void go(Spot s) => p
    ..teleport(s.x, island.groundY(s.x, s.z) + 0.02, s.z, s.yaw)
    ..grounded = true;

  void play(Adventure a, StoryScene s) {
    expect(a.scene, s);
    a.scene = null;
    final shots = shotsOf(s, a.anchorOf(s));
    for (var i = 0; i < shots.length; i++) {
      a.showShot(s, i);
      for (var t = 0.0; t <= 1; t += 0.05) {
        a
          ..update(dt, null)
          ..perform(s, i, t);
      }
    }
    a.endScene(s);
    read(a);
  }

  void walls(Adventure a) {
    for (var i = 0; i < 7; i++) {
      go(a.waypoint(p.pos)!);
      spend(a, 0.1);
      final w = a.nearest(p.pos);
      expect(w, isA<Rampart>(), reason: 'tramo $i');
      expect(a.prompt(w), contains('muralla'));
      while (!(w! as Rampart).done) {
        expect(a.talk(w), isNull);
        spend(a, 0.2);
      }
    }
    read(a);
  }

  void callAll(Adventure a) {
    for (var i = 0; i < 7; i++) {
      go(a.waypoint(p.pos)!);
      spend(a, 0.05);
      final n = story.nearest(p.pos)!;
      expect(a.mustCall(n), isTrue);
      expect(a.prompt(n), 'Llamar a ${n.name}');
      a.talk(n);
      while (a.answer(0) != null) {}
    }
    read(a);
  }

  /// Pelea hasta el final. [skill] = cada cuánto acierta el tajo; al vecino lo lleva andando.
  double fight(Adventure a, double skill, {double limit = 400}) {
    final random = math.Random(3), b = a.battle!;
    Ember? judged;
    var t = 0.0;
    for (; t < limit && a.scene != StoryScene.alba; t += dt) {
      if (a.scene == StoryScene.fuga) play(a, StoryScene.fuga);
      if (b.round == Round.escolta) {
        final to = b.led ? b.door : Spot(b.ward!.pos.x, 0, b.ward!.pos.z), dx = to.x - p.pos.x, dz = to.z - p.pos.z, d = math.sqrt(dx * dx + dz * dz);
        if (d > 1.2) {
          final k = 4.5 * dt / d;
          p.pos.set(p.pos.x + dx * k, island.groundY(p.pos.x, p.pos.z) + 0.02, p.pos.z + dz * k);
        }
      }
      final e = b.near;
      if (e != null && !identical(e, judged)) {
        judged = e;
        if (random.nextDouble() < skill) b.strike();
      }
      if (e == null) judged = null;
      step(a);
    }
    return t;
  }

  test('los tramos dejan libres los caminos, los portales y lo que ya había', () {
    final a = make();
    final out = <Solid>[];
    for (final w in a.siege.walls) {
      for (final u in const [-4.5, -2.0, 0.0, 2.0, 4.5]) {
        final x = w.at.x + math.cos(w.at.yaw) * u, z = w.at.z - math.sin(w.at.yaw) * u;
        world.collect(Box(x - 0.5, 0.8, z - 0.5, x + 0.5, 3, z + 0.5), out..clear());
        expect(out, isEmpty, reason: 'torre ${w.name}, $u: ${out.firstOrNull?.x0},${out.firstOrNull?.z0}');
      }
      for (final g in a.atlas.gates) {
        expect(w.at.flatDistance(g.def.at.x, g.def.at.z), greaterThan(4), reason: '${w.name} y ${g.def.to.name}');
      }
    }
    for (final s in [a.siege.door, a.siege.bell, Siege.toy, AdventureSiege.perch, AdventureSiege.court]) {
      world.collect(Box(s.x - 0.4, s.y + 0.3, s.z - 0.4, s.x + 0.4, s.y + 1.8, s.z + 0.4), out..clear());
      expect(out, isEmpty, reason: '${s.x},${s.z}');
    }
  });

  test('de la muralla al rapto, y todo se guarda', () {
    final a = make();
    go(const Spot(0, 0, -9));
    spend(a, 0.2);
    expect(a.siege.step, SiegeStep.muralla);
    read(a);
    expect(a.quest!.id, 'muralla');
    walls(a);
    expect((a.siege.step, a.quest!.id, a.siege.built), (SiegeStep.refugio, 'refugio', 7));
    // Un tramo levantado corta el paso; y a quien estaba encima lo aparta.
    final out = <Solid>[], w = a.siege.walls.first.at;
    a.collect(Box(w.x - 0.3, w.y, w.z - 0.3, w.x + 0.3, w.y + 1, w.z + 0.3), out);
    expect(out, isNotEmpty);
    final half = make(a.serialize());
    expect(half.serialize(), a.serialize());

    final b = make(a.serialize());
    callAll(b);
    expect((b.siege.step, b.quest!.id), (SiegeStep.campana, 'batalla'));
    spend(b, 8);
    expect(story.neighbors.every((n) => n.mode == NpcMode.dentro), isTrue);
    expect(story.nearest(story.neighbors.first.pos), isNull);
    go(b.siege.bell);
    spend(b, 0.1);
    expect(b.nearest(p.pos), Relic.campana);
    b.talk(Relic.campana);
    b.answer(0);
    play(b, StoryScene.regreso);
    spend(b, 0.1);
    expect((b.siege.step, b.dragon.visible), (SiegeStep.batalla, true));
    // Guardar a mitad de batalla lleva de vuelta a la campana.
    expect(make(b.serialize()).siege.step, SiegeStep.campana);
  });

  for (final (name, skill, falls) in const [('con buen ojo', 0.95, 0), ('fallando mucho', 0.4, 99)]) {
    test('la batalla $name se gana', () {
      final a = make(saved(siege: {'step': 'campana'}));
      go(const Spot(0, 0, -8));
      a.scene = StoryScene.regreso;
      play(a, StoryScene.regreso);
      final b = a.battle!, t = fight(a, skill);
      // ignore: avoid_print
      print('$name: ${t.toStringAsFixed(0)} s, ${b.falls} respiros');
      expect(b.falls, lessThanOrEqualTo(falls));
      play(a, StoryScene.alba);
      expect((a.siege.step, a.quest!.id, a.stella.visible, a.phoenix.visible, a.celebrating), (SiegeStep.princesa, 'princesa', true, true, true));
      expect(story.neighbors.every((n) => n.mode == NpcMode.libre), isTrue);
      go(Land.front(AdventureSiege.court, 1.8));
      spend(a, 0.1);
      expect(a.nearest(p.pos), a.stella);
      for (var n = a.talk(a.stella); n != null; n = a.answer(0)) {}
      play(a, StoryScene.rapto);
      expect((a.siege.step, a.saga, a.quest!.id, a.phoenix.visible, a.celebrating), (SiegeStep.rescate, SagaStep.luna, 'rescate', false, false));
      expect(a.caged!.$1, a.stella);
      final again = make(a.serialize());
      expect((again.siege.step, again.saga), (SiegeStep.rescate, SagaStep.luna));
    });
  }

  test('quien no hace nada no gana, pero tampoco pierde', () {
    final a = make(saved(siege: {'step': 'campana'}));
    go(const Spot(0, 0, -8));
    a.scene = StoryScene.regreso;
    play(a, StoryScene.regreso);
    spend(a, 90);
    expect((a.battle!.round, a.battle!.falls > 0, a.battle!.hearts > 0), (Round.primera, true, true));
  });

  test('salir por un portal en plena batalla la deja para luego', () {
    final a = make(saved(siege: {'step': 'campana'}));
    go(const Spot(0, 0, -8));
    a.scene = StoryScene.regreso;
    play(a, StoryScene.regreso);
    final e = a.atlas.lands.first.entrance;
    p.teleport(e.x, e.y, e.z);
    spend(a, 0.2);
    expect((a.battle, a.siege.step), (null, SiegeStep.campana));
  });

  test('guardados raros del asedio no rompen nada', () {
    for (final s in [
      3,
      {},
      {'step': 'x', 'walls': 4},
      {
        'step': 'muralla',
        'walls': [9, -1, 'a'],
        'safe': 2,
      },
      {
        'step': 'refugio',
        'safe': [for (final n in npcs) n.id],
      },
    ]) {
      final a = make(saved(siege: s));
      go(const Spot(0, 0, -9));
      spend(a, 0.5);
      expect(a.quests, isNotEmpty);
    }
  });
}
