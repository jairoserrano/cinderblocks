import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:cinderblocks_core/story/quests.dart';
import 'package:cinderblocks_core/story/script.dart';
import 'package:test/test.dart';

void main() {
  final island = Island.fromJson(jsonDecode(File('../../assets/world/island.json').readAsStringSync()) as Map<String, Object?>);
  late EventBus bus;
  late Story story;
  late List<GameEvent> heard;

  Story make() => Story(
    bus,
    heroName: () => ' Iri ',
    groundY: island.groundY,
    flag: island.checkpoints[1].flag,
    nearestStar: (x, z) => const Spot(1, 2, 3),
    random: math.Random(1),
  );
  setUp(() {
    bus = EventBus();
    heard = [];
    story = make();
    bus.listen(heard.add);
  });

  final plaza = Pos(0, 0, -9), plot = Pos(-86, 0, 0);
  void step(Pos p, [int frames = 1]) {
    for (var i = 0; i < frames; i++) {
      story.update(1 / 30, p);
    }
  }

  /// Escucha toda la conversación eligiendo siempre [option].
  int chat(String npc, [int option = 0]) {
    var pages = 1;
    for (DialogueNode? n = story.talk(npc); n != null; n = story.answer(option), pages++) {
      expect(n.text, isNot(anyOf(contains('{'), isEmpty)));
      expect(pages, lessThan(30));
    }
    return pages;
  }

  void home(int blocks, Map<String, int> f) => bus.emit(HomeChanged(blocks, f));
  Set<String> finished() => {
    for (final q in story.quests)
      if (q.done) q.id,
  };

  /// La historia entera, en el orden en que la viviría una jugadora.
  void playUntil(String quest) {
    const order = ['inicio', 'parcela', 'casa', 'muebles', 'playa', 'bosque', 'cerro', 'torre', 'fiesta'];
    const furnished = {'door': 1, 'bed_single': 1, 'floor_lamp': 1, 'sofa': 2, 'tv': 1, 'table': 1};
    final steps = <String, void Function()>{
      'inicio': () => chat('lia'),
      'parcela': () => step(plot),
      'casa': () => home(30, const {}),
      'muebles': () {
        chat('tomas');
        home(30, furnished);
      },
      'playa': () {
        bus.emit(const StarTaken(0, 8, 32));
        chat('coral');
      },
      'bosque': () {
        chat('musgo');
        home(30, {...furnished, 'flower_pot': 3, 'plant': 1});
        chat('musgo', 1);
      },
      'cerro': () {
        chat('ambar');
        bus.emit(const FurnitureUsed('piano'));
        chat('ambar', 1);
      },
      'torre': () {
        chat('nube');
        bus.emit(const CheckpointReached(1, ''));
        chat('nube');
      },
      'fiesta': () {
        step(plaza);
        step(plot);
      },
    };
    for (final q in order) {
      expect(story.quest!.id, q);
      steps[q]!();
      step(const {'parcela', 'casa', 'muebles', 'fiesta'}.contains(q) ? plot : plaza);
      expect(finished(), contains(q));
      if (q == quest) return;
    }
  }

  test('la historia se completa de principio a fin y enciende los siete colores', () {
    playUntil('fiesta');
    expect(heard.whereType<QuestDone>().map((e) => e.id), ['inicio', 'parcela', 'casa', 'muebles', 'playa', 'bosque', 'cerro', 'torre', 'fiesta']);
    expect(heard.whereType<StoryFinale>().length, 1);
    expect([for (var i = 0; i < 7; i++) story.archLit(i)], everyElement(isTrue));
    expect(story.quest!.id, 'estrellas');
    bus.emit(const StarTaken(1, 32, 32));
    expect(story.quest, isNull);
    step(plot);
    final locked = {
      for (final f in furniture)
        if (f.unlock != null) f.id,
    };
    expect(story.unlocked, locked);
    expect(heard.whereType<FurnitureUnlocked>().map((e) => e.furniture).toSet(), locked);
  });

  test('lo ya cumplido se acepta al presentarse, y los avisos esperan a que acabe la charla', () {
    playUntil('muebles');
    bus.emit(const CheckpointReached(1, ''));
    heard.clear();
    final n = story.talk('nube');
    expect(n.text, contains('Te vi en la torre'));
    step(plot);
    // Lejos del capitán la charla se cierra sola y el aviso llega.
    step(plot);
    expect(heard.whereType<QuestDone>().single.id, 'torre');
  });

  test('la flecha y los avisos acompañan cada paso', () {
    step(plaza);
    NpcState who(String id) => story.neighbors.firstWhere((n) => n.npc.id == id);
    expect(who('lia').mark, Mark.offer);
    expect(story.waypoint(plaza)!.x, who('lia').pos.x);
    expect(story.nearest(Pos(who('lia').pos.x + 1, who('lia').pos.y, who('lia').pos.z))!.id, 'lia');
    expect(story.nearest(plot), isNull);
    playUntil('casa');
    step(plot);
    expect(who('tomas').mark, Mark.offer);
    chat('tomas');
    step(plot);
    expect(who('tomas').mark, isNull);
    expect(story.quest!.hint, contains('una puerta, una cama, una luz'));
    expect(story.waypoint(plot), isNull, reason: 'ya está en la parcela');
    step(plaza);
    expect(story.waypoint(plaza)!.x, lessThan(Lot.x1));
  });

  test('los vecinos van a la fiesta sin que se les vea saltar, y vuelven', () {
    playUntil('torre');
    final far = Pos(40, 0, -40);
    for (final n in story.neighbors) {
      n.seen = true;
    }
    step(far);
    story.neighbors.first.seen = true;
    step(Pos(-8, 0, -9));
    step(plot);
    expect(story.neighbors.every((n) => n.pos.x < -60), isTrue, reason: 'al llegar a la parcela están todos');
    expect(chat('lia'), greaterThan(1));
    step(plaza);
    step(far, 3);
    expect(story.neighbors.where((n) => n.pos.x < -60).length, lessThan(7));
  });

  test('guardar a mitad y seguir en otra partida', () {
    playUntil('bosque');
    final data = jsonDecode(jsonEncode(story.serialize())), before = story.quest;
    bus = EventBus();
    final again = make()..load(data);
    expect(again.quest, before);
    expect(again.unlocked, story.unlocked);
    expect(jsonEncode(again.serialize()), jsonEncode(data));
    for (final junk in [
      null,
      3,
      'x',
      {
        'done': 'casa',
        'met': [1],
        'talks': [],
        'checkpoint': 'a',
      },
      {
        'done': ['fiesta', 'casa'],
      },
    ]) {
      again.load(junk);
      expect(again.quest!.id, 'inicio');
      expect(again.quests.where((q) => q.done), isEmpty);
    }
  });

  test('todos los diálogos terminan y todo mueble que se desbloquea pertenece a una misión', () {
    int depth(Talk t) => t.fold(0, (n, p) => n + 1 + p.options.fold(0, (m, o) => math.max(m, depth(o.$2))));
    for (final l in friendLines.values) {
      for (final t in [...l.before, ...l.early, l.offer, l.already, ...l.active, l.finish, ...l.done, ...l.party, ...l.after]) {
        expect(depth(t), inInclusiveRange(1, 8));
      }
    }
    for (final f in furniture) {
      if (f.unlock != null) expect(QuestId.parse(f.unlock), isNotNull, reason: f.id);
    }
    expect(QuestLog.archOrder.toSet().length, 7);
    expect(npcs.length, 7);
  });
}
