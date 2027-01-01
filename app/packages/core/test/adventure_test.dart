import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

/// Juega un reto con la física de verdad: anda, espera a las plataformas y salta. Devuelve en qué escalón se quedó.
int _play(ChallengeRun run, Player p, {double seconds = 150}) {
  const dt = 1 / 60;
  final cmd = MoveCommand(), s0 = run.spot(0);
  p
    ..weight = run.world.weight
    ..teleport(s0.x, s0.y, s0.z, s0.yaw);
  var on = 0, waited = 0.0;
  for (var t = 0.0; t < seconds; t += dt) {
    final e = run.update(dt, p.pos, grounded: p.grounded);
    if (e == RunEvent.llega) return run.steps.length - 1;
    if (e == RunEvent.cae) {
      final back = run.fall();
      p.teleport(back.x, back.y, back.z, back.yaw);
      on = run.flag;
      continue;
    }
    final under = run.stepUnder(p.pos);
    if (under >= 0 && (p.grounded || run.steps[under].kind == StepKind.rebote) && under != on) {
      on = under;
      waited = 0;
    }
    final next = run.steps[math.min(on + 1, run.steps.length - 1)], b = next.solid, here = run.steps[on].solid;
    final tx = (b.x0 + b.x1) / 2, tz = (b.z0 + b.z1) / 2, dx = tx - p.pos.x, dz = tz - p.pos.z, d = math.sqrt(dx * dx + dz * dz);
    cmd
      ..run = true
      ..jump = false;
    final gap = gapBetween((here.x0 + here.x1) / 2, (here.z0 + here.z1) / 2, run.steps[on].half, tx, tz, next.half), up = b.y1 - p.pos.y;
    if (p.grounded) {
      waited += dt;
      // Espera a que lo móvil esté a tiro; lo que se rompe no espera.
      final ready = up < 1.55 && up > -4 && gap < 4.2 + (1 - run.world.weight) * 2 && b.y1 > -100;
      final edge = math.min(
        dx.abs() < 1e-3 ? 9 : ((dx > 0 ? here.x1 - p.pos.x : p.pos.x - here.x0) / (dx.abs() / d)),
        dz.abs() < 1e-3 ? 9 : ((dz > 0 ? here.z1 - p.pos.z : p.pos.z - here.z0) / (dz.abs() / d)),
      );
      final k = ready ? 1.0 : 0.0;
      cmd
        ..x = dx / d * k
        ..z = dz / d * k
        ..jump = ready && edge < 0.22 && waited > 0.05;
    } else {
      // En el aire frena al llegar encima.
      final want = math.min(1.0, d / 1.4), stop = p.speed > d * 4 ? 0.0 : want;
      cmd
        ..x = dx / d * stop
        ..z = dz / d * stop;
    }
    p.update(dt, cmd, run, (_) {});
  }
  return on;
}

void main() {
  group('retos', () {
    test('miles de recorridos: siempre iguales con la misma semilla, alcanzables y sin techos', () {
      var courses = 0;
      for (final w in worlds) {
        final reach = 1 / w.weight;
        for (final c in w.challenges) {
          for (final d in Difficulty.values) {
            for (var seed = 0; seed < 400; seed++) {
              final ease = [for (var k = 0; k < 6; k++) (seed >> k) % 3],
                  a = buildCourse(w, c, d, seed, ease: ease),
                  why = '${w.name} · ${c.name} · ${d.label} · $seed';
              courses++;
              if (seed < 5) {
                final b = buildCourse(w, c, d, seed, ease: ease);
                expect([for (final s in a) (s.kind, s.x, s.y, s.z, s.half)], [for (final s in b) (s.kind, s.x, s.y, s.z, s.half)], reason: why);
              }
              expect(a.last.kind, StepKind.meta);
              for (var i = 1; i < a.length; i++) {
                final s = a[i], q = a[i - 1], from = q.kind == StepKind.rebote;
                final gap = gapBetween(q.x, q.z, q.half, s.x, s.z, s.half), rise = s.y - q.y;
                final top = (from ? CourseStep.bounceSpeed : jumpSpeed) * (from ? CourseStep.bounceSpeed : jumpSpeed) / 2 / gravity * reach;
                expect(rise, lessThan(top * 0.8), reason: '$why: escalón $i muy alto');
                // Tiempo hasta caer a esa altura, a paso de carrera.
                final v = from ? CourseStep.bounceSpeed : jumpSpeed, g = gravity * w.weight, time = (v + math.sqrt(v * v - 2 * g * rise)) / g;
                expect(gap, lessThan(time * walkSpeed * 1.05), reason: '$why: hueco $i muy ancho');
                // Nada a menos de tres metros por encima de otro escalón cercano en el camino.
                for (var k = 0; k < i - 1; k++) {
                  final o = a[k], over = s.y - CourseStep.thick - s.by.y.abs() - o.y - o.by.y.abs();
                  if (over > 3.4 || gapBetween(o.x, o.z, o.half + o.by.x.abs(), s.x, s.z, s.half + s.by.x.abs()) > 0.1) continue;
                  fail('$why: el escalón $i (${s.kind.name}) tapa el $k (${o.kind.name}) (${over.toStringAsFixed(2)} m)');
                }
              }
            }
          }
        }
      }
      print('$courses recorridos');
    });

    test('un jugador de verdad los termina', () {
      final p = Player();
      for (final w in worlds) {
        for (final (i, c) in w.challenges.indexed) {
          for (final d in Difficulty.values) {
            for (var n = 0; n < 6; n++) {
              final run = ChallengeRun(w, c, i)..wins[0] = n;
              run.choose(d);
              final at = _play(run, p);
              expect(
                at,
                run.steps.length - 1,
                reason:
                    '${w.name} · ${c.name} · ${d.label} · intento $n: se quedó en $at (${run.steps[at].kind.name} → ${run.steps[math.min(at + 1, run.steps.length - 1)].kind.name})',
              );
            }
          }
        }
      }
    });

    test('la ayuda no mueve lo ya andado', () {
      for (final w in worlds) {
        for (final (i, c) in w.challenges.indexed) {
          for (final d in Difficulty.values) {
            final run = ChallengeRun(w, c, i)..choose(d);
            final flag = run.steps.indexWhere((s) => s.kind == StepKind.bandera);
            final before = [for (final s in run.steps.take(flag + 1)) (s.x, s.y, s.z, s.half)];
            // Llega a la primera bandera y se cae seis veces.
            for (var k = 0; k <= flag; k++) {
              run.update(0.01, Pos(run.steps[k].x, run.steps[k].y, run.steps[k].z), grounded: true);
            }
            expect(run.flag, flag);
            final was = run.steps[flag + 1].half;
            for (var k = 0; k < 6; k++) {
              final s = run.fall();
              expect(s.x, closeTo(run.steps[flag].x, 1e-9));
              expect(s.z, closeTo(run.steps[flag].z, 1e-9));
            }
            expect([for (final s in run.steps.take(flag + 1)) (s.x, s.y, s.z, s.half)], before);
            expect(run.steps[flag + 1].half, greaterThanOrEqualTo(was));
          }
        }
      }
    });
  });

  group('mundos', () {
    final watch = Stopwatch()..start(), atlas = Atlas();
    print('atlas: ${watch.elapsedMilliseconds} ms');

    test('todo lo importante está al alcance andando', () {
      for (final l in atlas.lands) {
        final reach = l.ground.reachable(l.entrance);
        void check(double x, double z, String what) {
          final c = l.ground.cellAt(x, z);
          expect(c >= 0 && reach[c] == 1, isTrue, reason: '${l.def.name}: $what');
        }

        check(l.portal.x, l.portal.z, 'portal');
        check(l.entrance.x, l.entrance.z, 'entrada');
        if (l.mark case final m?) {
          final p = Land.front(m, 2.2);
          check(p.x, p.z, 'delante de ${l.def.site!.model}');
        }
        for (final (i, g) in l.gates.indexed) {
          check(g.x, g.z, 'puerta de ${l.def.challenges[i].name}');
        }
        for (final (i, h) in l.hideouts.indexed) {
          check(h.x, h.z, 'escondite $i');
        }
        check(l.corner.x, l.corner.z, 'rincón');
        for (final (i, s) in l.sparks.indexed) {
          check(s.x, s.z, 'chispa $i');
        }
        // Del borde junto a la puerta al primer escalón hay un salto normal.
        for (final (i, r) in l.runs.indexed) {
          final s = r.steps.first, g = l.gates[i];
          var best = 99.0;
          for (var t = 0.0; t < 1; t += 0.02) {
            final x = lerp(g.x, s.x, t), z = lerp(g.z, s.z, t), h = l.ground.heightAt(x, z);
            if (h != null && s.y - h < 1.5) best = math.min(best, gapBetween(x, z, 0, s.x, s.z, s.half));
          }
          expect(best, lessThan(2.6), reason: '${l.def.name}: entrada de ${r.def.name} a ${best.toStringAsFixed(1)} m');
        }
      }
    });

    test('nada sólido invade portales, puertas ni primeros escalones', () {
      final out = <Solid>[];
      for (final l in atlas.lands) {
        for (final s in [
          l.entrance,
          l.portal,
          ...l.gates,
          ...l.hideouts,
          l.corner,
          if (l.def.id == WorldId.selva) ...[l.mark!, charmSpot(l.mark!)],
        ]) {
          out.clear();
          l.solids.collect(Box(s.x - 0.8, s.y + 0.1, s.z - 0.8, s.x + 0.8, s.y + 1.8, s.z + 0.8), out);
          expect(out, isEmpty, reason: '${l.def.name} ${s.x} ${s.z}');
        }
      }
    });

    test('al salir de un portal la cámara se queda delante de él', () {
      final hit = RayHit();
      for (final l in atlas.lands) {
        final e = l.entrance;
        hit.reset(6);
        l.veil.raycast(Ray()..set(e.x, e.y + 1.5, e.z, -math.sin(e.yaw), 0, -math.cos(e.yaw)), hit);
        expect(hit.found && hit.distance > 2 && hit.distance < 3, isTrue, reason: '${l.def.name}: ${hit.distance}');
      }
    });

    test('a la cueva se entra andando y se sale', () {
      final l = atlas.land(WorldId.volcan),
          m = l.mark!,
          space = ObstacleSet([l.ground.index, l.solids]),
          out = Land.front(m, 9),
          p = Player()..teleport(out.x, l.ground.heightAt(out.x, out.z)! + 0.1, out.z);
      for (final goal in [Land.front(m, 1.8), out]) {
        final cmd = MoveCommand()..run = true;
        var t = 0.0;
        for (; t < 8 && goal.flatDistance(p.pos.x, p.pos.z) > 0.5; t += 1 / 60) {
          final d = goal.flatDistance(p.pos.x, p.pos.z);
          cmd
            ..x = (goal.x - p.pos.x) / d
            ..z = (goal.z - p.pos.z) / d;
          p.update(1 / 60, cmd, space, (_) {});
        }
        expect(t, lessThan(8), reason: 'atascado en ${p.pos.x} ${p.pos.y} ${p.pos.z}');
      }
    });

    test('las mallas tienen un tamaño razonable', () {
      for (final l in atlas.lands) {
        final m = l.ground.mesh();
        print(
          '${l.def.name}: suelo ${m.indices.length ~/ 3} triángulos, ${l.ground.index.solids.length} cajas, ${l.props.values.fold(0, (n, p) => n + p.length)} objetos',
        );
        expect(m.indices.length ~/ 3, lessThan(16000));
        expect(m.positions.every((v) => v.isFinite), isTrue);
      }
    });
  });

  group('aventura', () {
    late List<GameEvent> log;
    late bool stars;
    Adventure make() {
      log = [];
      final bus = EventBus()..listen(log.add);
      return Adventure(
        bus,
        villageY: (x, z) => 0,
        floorAt: (x, z) => 0,
        villageRespawn: () => const Spot(0, 0, -9),
        starsDone: () => stars,
        zoneAt: (x, y, z) => x > -110 && y > -1 ? 1 : -1,
      );
    }

    void spend(Adventure a, Player p, double seconds) {
      for (var t = 0.0; t < seconds; t += 1 / 30) {
        a.update(1 / 30, p);
      }
    }

    /// Cierra todo lo que haya que leer.
    void read(Adventure a) {
      for (DialogueNode? n = a.takeNews(); n != null; n = a.answer(0)) {}
    }

    DialogueNode? talkAll(Adventure a, Object target, [int option = 0]) {
      final first = a.talk(target);
      for (DialogueNode? n = first; n != null; n = a.answer(option)) {}
      return first;
    }

    void stand(Player p, Spot s) => p
      ..teleport(s.x, s.y, s.z)
      ..grounded = true;

    test('de la fiesta al dragón y al primer mundo, con todos sus gatitos', () {
      stars = false;
      final a = make(), p = Player();
      stand(p, const Spot(0, 0, -5));
      spend(a, p, 1);
      expect((a.chapter, a.quest), (Chapter.calma, null));
      stars = true;
      spend(a, p, 1);
      expect(a.chapter, Chapter.fiesta);
      expect(a.serialize(), isNotNull);
      spend(a, p, Adventure.partyTime + 1);
      expect(a.scene, StoryScene.ataque);
      a
        ..scene = null
        ..endScene(StoryScene.ataque);
      expect((a.chapter, a.atlas.gates.first.open), (Chapter.mundos, false));
      spend(a, p, 5);
      expect((a.atlas.gates.first.open, a.atlas.gates.first.grown, a.quest!.id), (true, 1, 'momo'));
      expect(a.atlas.gates.skip(1).any((g) => g.open), isFalse);

      // Momo.
      final momo = a.cat(KittenId.momo);
      stand(p, Spot(momo.pos.x + 1, momo.pos.y, momo.pos.z));
      spend(a, p, 0.1);
      expect(a.nearest(p.pos), momo);
      talkAll(a, momo);
      expect((momo.mode, a.quest!.id), (KittenMode.contigo, 'arrecife'));
      spend(a, p, 0.1);
      expect(p.pace, greaterThan(1));
      final gate = a.atlas.gates.first;
      expect(a.waypoint(p.pos), gate.def.at);

      // Corre hacia el portal y lo cruza.
      stand(p, gate.front);
      expect(a.takeCrossing(), isNull);
      for (var x = gate.front.x; x > gate.def.at.x - 1; x -= 0.28) {
        p.pos.x = x;
        a.update(1 / 30, p);
      }
      expect(a.takeCrossing(), (to: WorldId.arrecife));
      expect(a.takeCrossing(), isNull);
      expect(a.travel(WorldId.arrecife), a.atlas.lands.first.entrance);

      // El arrecife.
      final land = a.atlas.lands.first;
      stand(p, land.entrance);
      spend(a, p, 0.2);
      expect(a.here, land);
      expect(a.takeNews()?.title, land.def.name);
      a.answer(0);
      expect(a.place, {'world': 'arrecife'});
      expect(a.waypoint(p.pos), isNotNull);

      // Los tres retos, pisando sus escalones.
      for (final (i, r) in land.runs.indexed) {
        stand(p, land.gates[i]);
        spend(a, p, 0.1);
        expect(a.nearest(p.pos), r);
        talkAll(a, r, i);
        expect(r.difficulty, Difficulty.values[i]);
        for (final s in r.steps) {
          p
            ..pos.set(s.solid.x0 + s.half, s.solid.y1, s.solid.z0 + s.half)
            ..grounded = true;
          a.update(1 / 60, p);
        }
        expect((r.state, r.won, land.wins), (RunState.terminado, true, i + 1), reason: r.def.name);
        read(a);
        stand(p, land.entrance);
        spend(a, p, 0.1);
        expect(a.run, isNull);
      }
      expect(land.saved, isTrue);
      expect((a.sword, a.shield, a.armor), (true, false, false));
      expect(log.whereType<WorldSaved>(), hasLength(1));
      spend(a, p, 6);
      expect(a.ash, closeTo(0.85 * (1 - 3 / Adventure.challengesTotal), 0.02));

      // Gotín se esconde tres veces.
      final gotin = a.cat(KittenId.gotin);
      for (var k = 0; k < 3; k++) {
        stand(p, Spot(gotin.pos.x + 1, gotin.pos.y, gotin.pos.z));
        spend(a, p, 0.1);
        expect(a.nearest(p.pos), gotin, reason: 'vez $k');
        talkAll(a, gotin);
        spend(a, p, 8);
      }
      expect(gotin.friend, isTrue);

      // Cuarzo quiere chispas.
      final cuarzo = a.cat(KittenId.cuarzo);
      talkAll(a, cuarzo);
      expect(cuarzo.friend, isFalse);
      for (final s in land.sparks) {
        stand(p, Spot(s.x, s.y - 1, s.z));
        spend(a, p, 0.1);
      }
      expect(land.taken, greaterThanOrEqualTo(sparksWanted));
      talkAll(a, cuarzo);
      expect((cuarzo.mode, gotin.mode, momo.mode), (KittenMode.contigo, KittenMode.casa, KittenMode.casa));

      // Guardar y volver.
      final b = make()..load(a.serialize());
      expect(b.serialize(), a.serialize());
      expect((b.companion?.kitten.id, b.atlas.lands.first.saved, b.friends), (KittenId.cuarzo, true, 3));
      expect(b.restorePlace(a.place)!.x, closeTo(land.entrance.x, 0.01));
    });

    /// Da por superados los retos de un mundo.
    void win(Adventure a, WorldId id) {
      for (final r in a.atlas.land(id).runs) {
        r.wins[0] = 1;
      }
      a.beast(worldOf(id).boss).friend = true;
    }

    test('la armadura maldita, el recetario y el encantamiento', () {
      stars = true;
      final a = make()
            ..load({
              'chapter': 'mundos',
              'worlds': {
                'arrecife': {
                  'wins': [
                    [1, 0, 0],
                    [0, 1, 0],
                    [1, 0, 0],
                  ],
                },
              },
              'kittens': {'momo': 3},
              'with': 'momo',
            }),
          p = Player();
      stand(p, const Spot(0, 0, 0));
      spend(a, p, 4);
      // El siguiente mundo espera a que alguien le gane al jefe de este.
      expect((a.atlas.gate(WorldId.volcan).open, a.quest!.id), (false, 'jefe-arrecife'));
      a.beast(BossId.tragamar).friend = true;
      spend(a, p, 4);
      expect((a.sword, a.shield, a.companion?.kitten.id), (true, false, KittenId.momo));
      expect((a.atlas.gate(WorldId.volcan).open, a.atlas.gate(WorldId.selva).open), (true, false));

      // El volcán: con el escudo entero, la flecha lleva a la cueva.
      final volcan = a.atlas.land(WorldId.volcan);
      stand(p, volcan.entrance);
      spend(a, p, 0.2);
      win(a, WorldId.volcan);
      a.pick(KittenId.momo);
      expect((a.shield, a.quest!.id, a.waypoint(p.pos)), (true, 'cueva', volcan.mark));
      stand(p, Land.front(volcan.mark!, 1.6));
      spend(a, p, 0.1);
      expect(a.nearest(p.pos), Relic.armadura);
      talkAll(a, Relic.armadura, 1);
      expect(a.armor, isFalse);
      talkAll(a, Relic.armadura);
      spend(a, p, 0.1);
      expect((a.cursed, a.companion, a.nearest(p.pos)), (true, null, null));
      expect(log.whereType<GearChanged>(), isNotEmpty);
      a.pick(KittenId.momo);
      expect(a.companion, isNull);
      expect(a.waypoint(p.pos), volcan.portal);
      a.travel(null);
      stand(p, a.atlas.gate(WorldId.volcan).front);
      spend(a, p, 4);
      expect((a.atlas.gate(WorldId.selva).open, a.quest!.id, a.here), (true, 'malva', null));
      expect(a.waypoint(p.pos), a.atlas.gate(WorldId.selva).def.at);

      // El recetario pide los ingredientes y, con los tres, empieza la escena.
      final selva = a.atlas.land(WorldId.selva);
      stand(p, selva.entrance);
      spend(a, p, 0.2);
      read(a);
      expect(a.quest!.id, 'malva');
      stand(p, Land.front(selva.mark!, 2));
      spend(a, p, 0.1);
      expect(a.nearest(p.pos), Relic.caldero);
      talkAll(a, Relic.caldero);
      expect(a.quest!.id, 'selva');
      final b = make()..load(a.serialize());
      expect(b.serialize(), a.serialize());
      expect(b.cursed, isTrue);
      win(a, WorldId.selva);
      a.pick(null);
      expect(a.quest!.id, 'encanto');
      talkAll(a, Relic.caldero);
      expect(a.scene, StoryScene.encanto);
      a.scene = null;
      final shots = shotsOf(StoryScene.encanto, a.anchorOf(StoryScene.encanto));
      for (var i = 0; i < shots.length; i++) {
        a.showShot(StoryScene.encanto, i);
        expect(a.cursed, i == 0);
      }
      a.endScene(StoryScene.encanto);
      read(a);
      a.pick(KittenId.momo);
      expect((a.blessed, a.companion?.kitten.id), (true, KittenId.momo));
    });

    test('caer al mar, al vacío y de un reto siempre devuelve a un sitio seguro', () {
      stars = true;
      final a = make()..load({'chapter': 'mundos'}), p = Player(), land = a.atlas.lands.first;
      stand(p, land.entrance);
      spend(a, p, 0.2);
      expect(a.rescue(p, -4), isNull);
      p.pos.set(land.def.x + 60, -5, land.def.z);
      final back = a.rescue(p, -4)!;
      expect(land.ground.heightAt(back.to.x, back.to.z), isNotNull);
      final r = land.runs.first..choose(Difficulty.medio);
      for (final s in r.steps.take(3)) {
        p
          ..pos.set(s.solid.x0 + s.half, s.solid.y1, s.solid.z0 + s.half)
          ..grounded = true;
        a.update(1 / 60, p);
      }
      p
        ..pos.y -= 9
        ..grounded = false;
      a.update(1 / 60, p);
      final flag = a.rescue(p, -4)!;
      expect(flag.to.x, closeTo(r.spot(0).x, 0.01));
    });

    test('guardados raros no rompen nada', () {
      stars = false;
      for (final data in [
        null,
        3,
        [],
        {},
        {'chapter': 'x'},
        {'chapter': 'mundos', 'worlds': 4, 'kittens': []},
        {
          'chapter': 'mundos',
          'worlds': {
            'arrecife': {
              'wins': [3, null],
              'sparks': [99, -1, 'a'],
            },
          },
          'kittens': {'momo': 'x', 'gotin': 77},
          'with': 3,
        },
      ]) {
        final a = make()..load(data), p = Player();
        stand(p, const Spot(0, 0, 0));
        spend(a, p, 0.2);
      }
    });
  });

  test('una partida de la 0.2 sigue cargando', () {
    final s = SaveData.decode('{"version":1,"stars":[1,2],"place":{"zone":"playa"},"introSeen":true}', math.Random(1));
    expect(s.stars, [1, 2]);
    expect((s.introSeen, s.adventure), (true, null));
  });

  test('el gatito del pueblo se esconde en un sitio libre', () {
    final file = File('../../assets/world/island.json');
    final island = Island.fromJson(jsonDecode(file.readAsStringSync()) as Map<String, Object?>),
        out = <Solid>[],
        s = Adventure.hiding,
        y = island.groundY(s.x, s.z);
    WorldSim(island, EventBus()).collect(Box(s.x - 0.5, y + 0.1, s.z - 0.5, s.x + 0.5, y + 1, s.z + 0.5), out);
    expect(out, isEmpty);
    // Los portales de la plaza están en llano, con sitio para pasar por delante y por detrás.
    final sim = WorldSim(island, EventBus());
    for (final g in portals) {
      for (final d in [-2.0, -1.0, 0.0, 1.0, 2.0, 3.0]) {
        final q = Land.front(g.at, d);
        expect(island.groundY(q.x, q.z), closeTo(0, 0.05), reason: '${g.to} a $d m');
        out.clear();
        sim.collect(Box(q.x - 1.3, 0.1, q.z - 1.3, q.x + 1.3, 3, q.z + 1.3), out);
        expect(out, isEmpty, reason: '${g.to} a $d m');
      }
    }
  });
}
