import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

void main() {
  final json = jsonDecode(File('../../assets/world/island.json').readAsStringSync()) as Map<String, Object?>;
  final houses = Prefab.listFromJson(jsonDecode(File('../../assets/world/prefabs.json').readAsStringSync()));
  late VoxelGrid grid;
  late FurnitureStore store;
  late Player player;
  late Builder builder;
  late List<GameEvent> heard;
  final ray = Ray();

  setUp(() {
    final events = EventBus()..listen((e) => heard.add(e));
    heard = [];
    grid = VoxelGrid();
    store = FurnitureStore();
    player = Player()..teleport(-86, 0, 0, 0);
    builder = Builder(world: WorldSim(Island.fromJson(json), events), voxels: grid, furniture: store, people: ObstacleSet([]), player: player, events: events);
  });

  /// Apunta desde los ojos hacia un punto.
  void aimAt(double x, double y, double z, {bool remove = false}) {
    const ex = -86.0, ey = 1.5, ez = 0.0;
    final dx = x - ex, dy = y - ey, dz = z - ez, d = math.sqrt(dx * dx + dy * dy + dz * dz);
    builder.aim(ray..set(ex, ey, ez, dx / d, dy / d, dz / d), math.atan2(dx, dz), remove: remove);
  }

  test('pone bloques en el suelo y contra otros, los quita y deshace', () {
    builder.tool = const BlockTool('brick');
    aimAt(-85.5, 0, 3.5);
    expect(builder.plan.kind, PlanKind.block);
    expect(builder.act(), isNull);
    expect(grid.get(-86, 0, 3)?.id, 'brick');
    aimAt(-85.5, 0.5, 3.4);
    builder.act();
    expect(grid.get(-86, 0, 2)?.id, 'brick', reason: 'se pega a la cara señalada');
    expect((heard.whereType<HomeChanged>().last).blocks, 2);
    aimAt(-85.5, 0.5, 2.4, remove: true);
    expect(builder.plan.cell, const BlockPos(-86, 0, 2));
    builder.act();
    expect(grid.count, 1);
    builder
      ..undo()
      ..undo()
      ..undo();
    expect(grid.count, 0);
    expect(builder.undo(), isFalse);
  });

  test('explica por qué no se puede', () {
    builder.tool = const BlockTool('brick');
    aimAt(-86, 0, 0.1);
    expect(builder.act(), 'Hay alguien ahí');
    builder.tool = const FurnitureTool('painting', 1);
    aimAt(-85.5, 0, 3);
    expect(builder.act(), 'Apunta a una pared');
    aimAt(-60, 0, 0);
    expect(builder.plan.kind, PlanKind.none, reason: 'demasiado lejos');
    expect(heard.whereType<Moment>().where((m) => m.cue == Cue.error).length, 2);
  });

  test('con el cursor del mando se apila, se decora y se cuelga en la pared', () {
    builder.tool = const BlockTool('planks');
    for (var i = 0; i < 3; i++) {
      final y = builder.settle(-80, 0, 0);
      expect(y, i);
      builder.aimCell(-80, y, 0, 0);
      expect(builder.act(), isNull);
    }
    expect(builder.settle(-79, 3, 0), 0, reason: 'al otro lado del muro vuelve a bajar');
    builder.tool = const FurnitureTool('table', 1);
    builder.aimCell(-85, 0, 5, 0);
    expect(builder.act(), isNull);
    builder.tool = const FurnitureTool('cake', 1);
    builder.aimCell(-85, 0, 5, 0);
    expect(builder.act(), isNull);
    expect(store.items.values.last.y, closeTo(0.8, 1e-9));
    builder.tool = const FurnitureTool('painting', 1);
    var hung = false;
    for (var turn = 0; turn < 4 && !hung; turn++) {
      builder.aimCell(-79, 1, 0, 0);
      hung = builder.plan.kind == PlanKind.furniture && builder.act() == null;
      builder.rotate();
    }
    expect(hung, isTrue);
    builder.aimCell(-85, 0, 5, 0, remove: true);
    builder.act();
    expect(store.items.values.map((p) => p.id), ['painting'], reason: 'con la mesa se va la torta');
  });

  test('las casas listas se ponen enteras, dejan libre la entrada y se deshacen de una vez', () {
    for (final h in houses) {
      builder.place(h);
      final home = heard.whereType<HomeChanged>().last;
      expect(home.blocks, h.blocks.length, reason: h.id);
      expect(store.items.length, h.furniture.length, reason: h.id);
      grid.forEach((x, y, z, _) => expect(x, lessThan(Lot.x1 - 3), reason: h.id));
      expect(home.blocks, greaterThanOrEqualTo(30));
    }
    builder.clearLot();
    expect((grid.count, store.items.length), (0, 0));
    builder.undo();
    expect(grid.count, houses.last.blocks.length);
  });

  test('guardar la partida: ida y vuelta, y datos dañados', () {
    builder.place(houses.first);
    final random = math.Random(1);
    final text = SaveData(
      look: const AvatarLook(name: 'Iri', hat: 'hat_cat'),
      wardrobe: const [AvatarLook(name: 'Kiwi Pop')],
      blocks: grid.serialize(),
      furniture: store.serialize(),
      stars: const [1, 5],
      introSeen: true,
    ).encode();
    final back = SaveData.decode(text, random);
    expect((back.look.name, back.look.hat, back.wardrobe.single.name, back.introSeen), ('Iri', 'hat_cat', 'Kiwi Pop', true));
    expect(back.stars, [1, 5]);
    final other = VoxelGrid()..load(back.blocks);
    expect(other.count, houses.first.blocks.length);
    for (final bad in [null, '', '{', '[]', '{"version":1,"look":{"name":"puta","hat":"nada"},"stars":"x"}']) {
      final d = SaveData.decode(bad, random);
      expect(nameError(d.look.name), isNull);
      expect(d.look.hat, 'none');
    }
  });

  test('el filtro de nombres rechaza lo feo y acepta los nombres normales', () {
    for (final n in ['Penélope', 'Vergara', 'Iri', 'Computadora', 'Ana_7', 'Ñandú', 'Colibrí Zen', 'Paco 2']) {
      expect(nameError(n), isNull, reason: n);
    }
    for (final n in ['puta', 'PuTa', 'p u t a', 'mier-da', 'm1erda', 'FuckYou', 'cooooño', 'x', '', 'a@b', '--']) {
      expect(nameError(n), isNotNull, reason: n);
    }
    for (var i = 0; i < 200; i++) {
      expect(nameError(inventName(math.Random(i))), isNull);
    }
  });

  test('todos los sonidos se sintetizan sin saturar y terminan en silencio', () {
    for (final c in Cue.values) {
      final wav = synthesize(c), pcm = wav.buffer.asInt16List(44);
      expect(pcm.length, inInclusiveRange(1000, 22050 * 4), reason: c.name);
      expect(pcm.any((v) => v.abs() > 1500), isTrue, reason: c.name);
      expect(pcm.last.abs(), lessThan(300), reason: c.name);
    }
  });
}
