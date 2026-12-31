import 'dart:math' as math;

import '../avatar/look.dart';
import '../catalog/lot.dart';
import '../catalog/npcs.dart';
import '../events.dart';
import '../geom.dart';
import 'quests.dart';

export 'quests.dart' show Mark;

/// Lo que dice alguien (o lo que se cuenta) y las respuestas posibles (vacío = solo continuar).
class DialogueNode {
  const DialogueNode({required this.title, this.subtitle, required this.text, this.options = const []});
  final String title, text;
  final String? subtitle;
  final List<String> options;
}

/// Quien lleva una conversación.
abstract interface class Talker {
  /// Responde y devuelve lo siguiente, o null al terminar.
  DialogueNode? answer(int option);
}

class QuestView {
  const QuestView({required this.id, required this.title, required this.hint, this.value, this.goal, required this.done});
  final String id, title, hint;
  final int? value, goal;
  final bool done;
  @override
  bool operator ==(Object other) =>
      other is QuestView && other.id == id && other.title == title && other.hint == hint && other.value == value && other.goal == goal && other.done == done;
  @override
  int get hashCode => Object.hash(id, title, hint, value, goal, done);
}

/// Dónde está un vecino: en su sitio, en la parcela (inauguración) o en la plaza (fiesta de las estrellas).
enum Venue { home, party, plaza }

/// Estado de un vecino, para que la vista lo dibuje.
/// Qué hace un vecino: su vida, o lo que le pide la aventura.
enum NpcMode {
  libre,

  /// Corre a su [NpcState.post].
  corre,

  /// A cubierto: ni se le ve ni se le habla.
  dentro,

  /// Lo mueve la aventura.
  guiado,
}

class NpcState {
  NpcState(this.npc);
  final Npc npc;
  final Pos pos = Pos();
  double yaw = 0;

  /// Aviso sobre su cabeza, o null.
  Mark? mark;
  bool talking = false;
  NpcMode mode = NpcMode.libre;

  /// Sitio al que corre.
  Spot? post;

  /// Lo deprisa que va, para animar el paso.
  double speed = 0;

  /// Gesto pedido; la vista lo consume poniéndolo a null.
  Emote? emote;

  /// La vista lo pone a true en cada frame en que la cámara lo alcanza: nadie cambia de sitio a la vista.
  bool seen = false;

  /// Distancia al jugador en el último frame.
  double distance = 0;

  Venue _venue = Venue.home;
  bool _near = false;
  double _homeYaw = 0, _nextIdle = 0, _running = 0;
  final Solid _body = Solid();
}

/// Historia, misiones y vecinos. Escucha los eventos de la partida y emite QuestDone, FurnitureUnlocked y StoryFinale.
class Story implements Obstacle, Talker {
  Story(this.events, {required String Function() heroName, required this.groundY, required this.flag, required this.nearestStar, math.Random? random})
    : _log = QuestLog(heroName),
      _random = random ?? math.Random() {
    for (final (i, n) in npcs.indexed) {
      neighbors.add(
        NpcState(n)
          .._nextIdle = 3 + i * 1.7
          ..yaw = n.home.yaw,
      );
      _put(neighbors.last, Venue.home);
    }
    events.listen(_log.fact);
  }

  final EventBus events;
  final double Function(double x, double z) groundY;

  /// Bandera a la que manda el Capitán Nube.
  final Spot flag;
  final Spot? Function(double x, double z) nearestStar;
  final QuestLog _log;
  final math.Random _random;
  final neighbors = <NpcState>[];
  double _time = 0;
  bool _onPlot = false;

  static const reach = 2.6, showDistance = 70.0;

  /// En la plaza, en corro alrededor de la fuente.
  Spot _spotOf(NpcState n, Venue v) {
    switch (v) {
      case Venue.home:
        return n.npc.home;
      case Venue.party:
        return Spot(n.npc.party.x, 0, n.npc.party.z, -math.pi / 2);
      case Venue.plaza:
        final a = (neighbors.indexOf(n) + 0.5) / npcs.length * 2 * math.pi;
        return Spot(math.sin(a) * 6.4, 0, math.cos(a) * 6.4, a);
    }
  }

  void _put(NpcState n, Venue v) {
    final s = _spotOf(n, v), y = groundY(s.x, s.z);
    n
      .._venue = v
      ..yaw = s.yaw
      .._homeYaw = s.yaw
      ..pos.set(s.x, y, s.z)
      .._body.set(s.x - 0.35, y, s.z - 0.35, s.x + 0.35, y + 1.8, s.z + 0.35);
  }

  /// [player] = null en el creador y la introducción.
  void update(double dt, Pos? player) {
    _time += dt;
    if (player != null) {
      _onPlot = player.x < Lot.x1 + 4.5 && player.y > -1.5 && groundY(player.x, player.z) > -2;
      if (_onPlot) _log.arrive();
      _gather(player);
    }
    for (final n in neighbors) {
      n.talking = _log.talkingTo == n.npc.id;
      if (n.talking && player != null && n.distance > 6) _log.close();
      n.distance = player == null ? 0 : _distance(n.pos, player);
      n.mark = player == null || n.talking || n.mode != NpcMode.libre ? null : _log.mark(n.npc.id);
      if (n.mode == NpcMode.libre) {
        n.speed = 0;
        n._running = 0;
        if (n.distance < showDistance) _live(n, dt, player);
      } else if (n.mode == NpcMode.corre) {
        _run(n, dt);
      }
      n.seen = false;
    }
    for (final e in _log.takeEvents()) {
      events.emit(e);
    }
  }

  static double _distance(Pos a, Pos b) => math.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y) + (a.z - b.z) * (a.z - b.z));

  /// Corre a su sitio. Si ya no lo ve nadie, o tarda, llega sin dar el paseo.
  void _run(NpcState n, double dt) {
    final to = n.post!, dx = to.x - n.pos.x, dz = to.z - n.pos.z, left = math.sqrt(dx * dx + dz * dz);
    n._running += dt;
    if (left < 0.6 || n._running > 7 || n._running > 1.5 && !n.seen) {
      n
        ..mode = NpcMode.dentro
        ..speed = 0;
      return;
    }
    final step = math.min(left, 7 * dt), x = n.pos.x + dx / left * step, z = n.pos.z + dz / left * step;
    n
      ..speed = 7
      ..pos.set(x, damp(n.pos.y, groundY(x, z), 16, dt), z)
      ..yaw += angleDelta(n.yaw, math.atan2(dx, dz)) * (1 - math.exp(-10 * dt));
  }

  void _live(NpcState n, double dt, Pos? player) {
    final near = player != null && n.distance < 7, celebrating = _log.party && n._venue == Venue.party || _log.festival && n._venue == Venue.plaza;
    if (near && !n._near && !n.talking) n.emote = n.npc.hello;
    n._near = near || n._near && n.distance < 12;
    final look = player != null && (n.talking || near || celebrating)
        ? math.atan2(player.x - n.pos.x, player.z - n.pos.z)
        : n._homeYaw + math.sin(_time * 0.23 + n._homeYaw * 3) * 0.45;
    n.yaw += angleDelta(n.yaw, look) * (1 - math.exp(-5 * dt));
    if ((n._nextIdle -= dt) > 0) return;
    n._nextIdle = celebrating ? 2.5 + _random.nextDouble() * 3 : 8 + _random.nextDouble() * 9;
    if (n.talking || !celebrating && n.distance <= 4) return;
    n.emote = celebrating && _random.nextDouble() < 0.75
        ? (_log.festival && _random.nextBool() ? Emote.jump : Emote.dance)
        : n.npc.idle[_random.nextInt(n.npc.idle.length)];
  }

  /// Van y vuelven de la fiesta cuando nadie los mira; al llegar a la parcela ya están todos.
  void _gather(Pos p) {
    if (_log.party && p.x > -44) _log.party = false;
    final party = _log.party || _log.isOpen(QuestLog.finale) && !_log.done.contains(QuestLog.finale);
    final venue = _log.festival ? Venue.plaza : (party ? Venue.party : Venue.home), near = _log.festival ? 3.0 : 14.0;
    for (final n in neighbors) {
      if (n._venue == venue || n.talking || n.mode != NpcMode.libre) continue;
      final to = _spotOf(n, venue), here = Spot(n.pos.x, 0, n.pos.z).flatDistance(p.x, p.z), there = to.flatDistance(p.x, p.z);
      if (there < 1.4) continue;
      if (_log.party || here > showDistance && there > showDistance || !n.seen && here > 9 && there > near) _put(n, venue);
    }
  }

  /// Vecino con quien se puede hablar ahora.
  Npc? nearest(Pos player) {
    Npc? best;
    var d = reach;
    for (final n in neighbors) {
      if (n.mode != NpcMode.libre) continue;
      final q = Spot(n.pos.x, 0, n.pos.z).flatDistance(player.x, player.z);
      if (q >= d || (n.pos.y - player.y).abs() > 1.7) continue;
      d = q;
      best = n.npc;
    }
    return best;
  }

  /// Abre la conversación; [answer] responde y devuelve null al terminar.
  DialogueNode talk(String npcId) {
    final node = _log.talk(npcId);
    neighbors.firstWhere((n) => n.npc.id == _log.talkingTo).emote = Emote.wave;
    return node;
  }

  @override
  DialogueNode? answer(int option) => _log.answer(option);
  bool get talking => _log.talkingTo != null;

  /// Los vecinos celebran en la plaza, o hablan de la ceniza.
  set festival(bool on) => _log.festival = on;

  /// Tras la batalla celebran otra cosa.
  set victory(bool on) => _log.victory = on;

  /// Los que estaban a cubierto salen a la plaza, donde celebran.
  void regroup() {
    for (final n in neighbors) {
      _put(n, _log.festival ? Venue.plaza : Venue.home);
    }
  }

  set gloom(bool on) => _log.gloom = on;

  /// Misión en curso y lista completa. Cambian de identidad solo cuando cambia algo.
  QuestView? get quest => _log.quest;
  List<QuestView> get quests => _log.quests;
  Set<String> get unlocked => _log.unlocked;

  /// Franja [band] del Arco (0 = rojo, por fuera) encendida.
  bool archLit(int band) => _log.done.contains(QuestLog.archOrder[band]);

  /// Punto del objetivo actual, o null si no hay o ya se está en él.
  Spot? waypoint(Pos player) {
    switch (_log.target) {
      case null:
        return null;
      case NpcTarget(:final npc):
        final p = neighbors.firstWhere((n) => n.npc.id == npc).pos;
        return Spot(p.x, p.y + 1.2, p.z);
      case PlaceTarget.parcela:
        return _onPlot ? null : const Spot(Lot.x1 - 2, 1, -2);
      case PlaceTarget.estrella:
        return nearestStar(player.x, player.z);
      case PlaceTarget.bandera:
        return flag;
    }
  }

  Object serialize() => _log.serialize();
  void load(Object? data) {
    _log.load(data);
    for (final n in neighbors) {
      _put(n, Venue.home);
      n._near = false;
    }
  }

  @override
  void collect(Box region, List<Solid> out) {
    for (final n in neighbors) {
      if (n.mode == NpcMode.libre && n._body.overlaps(region)) out.add(n._body);
    }
  }

  /// No tapan la vista ni se construye sobre ellos apuntándoles.
  @override
  void raycast(Ray ray, RayHit hit) {}
}
