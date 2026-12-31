import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

void main() {
  final json = jsonDecode(File('../../assets/world/island.json').readAsStringSync()) as Map<String, Object?>;
  late WorldSim world;
  late List<GameEvent> events;
  setUp(() {
    events = [];
    world = WorldSim(Island.fromJson(json), EventBus()..listen(events.add));
  });
  Pos at(Spot s) => Pos(s.x, s.y, s.z);

  test('la búsqueda por región y el rayo dan lo mismo que mirar todas las cajas', () {
    final all = [...world.island.boxes, ...world.island.stairs, ...world.island.movers.map((m) => m.solid)], r = math.Random(3);
    for (var n = 0; n < 400; n++) {
      final x = r.nextDouble() * 180 - 110, y = r.nextDouble() * 28 - 3, z = r.nextDouble() * 140 - 70;
      final region = Box(x, y, z, x + r.nextDouble() * 9, y + 3, z + r.nextDouble() * 9), out = <Solid>[];
      world.collect(region, out);
      expect(out.toSet(), all.where(region.overlaps).toSet());
      expect(out.toSet().length, out.length);
      final a = r.nextDouble() * tau, p = r.nextDouble() * 2 - 1, c = math.sqrt(1 - p * p);
      final ray = Ray()..set(x, y, z, math.cos(a) * c, p, math.sin(a) * c), got = RayHit()..reset(22), want = RayHit()..reset(22);
      world.raycast(ray, got);
      for (final s in all) {
        want.box(ray, s);
      }
      expect((got.found, got.distance), (want.found, want.distance));
    }
  });

  test('recoge cada estrella una vez y recuerda las guardadas', () {
    world.restoreStars([0, 0, 99, -1]);
    expect(world.starsTaken, [0]);
    final s = world.island.stars[1], p = Pos(s.x, s.y - 0.9, s.z);
    world
      ..update(0.01, p)
      ..update(0.01, p);
    expect(events.whereType<StarTaken>().map((e) => (e.id, e.collected, e.total)), [(1, 2, 32)]);
    expect(world.nearestStar(s.x, s.z), isNot(s));
  });

  test('las banderas guardan el sitio y salir de la torre lo cambia', () {
    final c = world.island.checkpoints;
    world.update(0.01, at(c[2].respawn));
    expect(world.respawn, c[2].respawn);
    final plaza = at(world.island.spawn);
    for (var i = 0; i < 40; i++) {
      world.update(0.02, plaza);
    }
    expect(events.whereType<ZoneEntered>().last.id, 'plaza');
    expect(world.respawn.y, lessThan(1));
  });

  test('se continúa en la última bandera de la torre o en la última zona', () {
    WorldSim again(Object? place) => WorldSim(Island.fromJson(json), EventBus())..restorePlace(jsonDecode(jsonEncode(place)));
    expect(world.place, isNull);
    expect((again(null).respawn.x, again(null).respawn.z), (world.island.spawn.x, world.island.spawn.z));
    final c = world.island.checkpoints;
    for (var i = 0; i < 40; i++) {
      world.update(0.02, at(c[2].respawn));
    }
    final tower = again(world.place);
    expect((tower.checkpoint, tower.respawn.y), (2, c[2].respawn.y));
    // Al seguir jugando desde ahí no se pierde la bandera.
    for (var i = 0; i < 40; i++) {
      tower.update(0.02, at(tower.respawn));
    }
    expect(tower.respawn.y, c[2].respawn.y);
    final beach = world.island.zones.firstWhere((z) => z.id == 'playa').at;
    for (var i = 0; i < 40; i++) {
      world.update(0.02, Pos(0, world.island.groundY(0, -45), -45));
    }
    final later = again(world.place);
    expect((later.checkpoint, later.respawn.x, later.respawn.z), (-1, beach.x, beach.z));
    // Guardar antes de dar un paso no olvida el lugar.
    expect(later.place, {'zone': 'playa'});
    expect(tower.place, {'checkpoint': 2});
    for (final broken in [
      7,
      {'checkpoint': 99},
      {'checkpoint': -3},
      {'zone': 'luna'},
    ]) {
      expect(again(broken).respawn.y, world.island.spawn.y);
    }
  });

  test('se camina de la plaza a la parcela y se queda en el suelo en cada zona', () {
    for (final z in world.island.zones) {
      final p = Player()..teleport(z.at.x, z.at.y + 0.5, z.at.z), cmd = MoveCommand();
      for (var i = 0; i < 60; i++) {
        p.update(1 / 60, cmd, world, (_) {});
      }
      expect(p.grounded, isTrue, reason: z.id);
      expect(p.pos.y, closeTo(z.at.y, 0.1), reason: z.id);
    }
  });

  test('las plataformas móviles llevan a quien va encima', () {
    final m = world.island.movers.first,
        p = Player()..teleport((m.solid.x0 + m.solid.x1) / 2, m.solid.y1 + 0.02, (m.solid.z0 + m.solid.z1) / 2),
        cmd = MoveCommand();
    for (var i = 0; i < 600; i++) {
      world.update(1 / 60, null);
      p.update(1 / 60, cmd, world, (_) {});
    }
    expect(p.grounded, isTrue);
    expect(p.pos.y, closeTo(m.solid.y1, 1e-6));
  });

  test('reglas de construcción', () {
    expect(world.canBuild(-90, 0, 0), isNull);
    expect(world.canBuild(-90, -1, 0), isNotNull);
    expect(world.canBuild(0, 0, -10), contains('gente nueva'));
    expect(world.canBuild(-104, 0, -60), contains('mar'));
  });
}
