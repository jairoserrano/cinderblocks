import 'adventure/adventure.dart';
import 'adventure/challenge.dart';
import 'adventure/foes.dart';
import 'adventure/kittens.dart';
import 'adventure/worlds.dart';
import 'geom.dart';
import 'sound/steps.dart';

/// Lo que ocurre en la partida. La simulación emite y el resto (historia, sonido, avisos, guardado) escucha:
/// ningún sistema necesita conocer a los demás.
sealed class GameEvent {
  const GameEvent();
}

class StarTaken extends GameEvent {
  const StarTaken(this.id, this.collected, this.total);
  final int id, collected, total;
}

class CheckpointReached extends GameEvent {
  const CheckpointReached(this.index, this.label);
  final int index;
  final String label;
}

class ZoneEntered extends GameEvent {
  const ZoneEntered(this.id, this.label);
  final String id, label;
}

/// Estado de la parcela tras cada cambio.
class HomeChanged extends GameEvent {
  const HomeChanged(this.blocks, this.furniture, {this.mine = true});
  final int blocks;

  /// false de visita en la isla de otra persona: no cuenta para las misiones.
  final bool mine;

  /// Cuántos muebles hay de cada id.
  final Map<String, int> furniture;
}

class FurnitureUsed extends GameEvent {
  const FurnitureUsed(this.furniture);
  final String furniture;
}

class QuestDone extends GameEvent {
  const QuestDone(this.id, this.title);
  final String id, title;
}

class FurnitureUnlocked extends GameEvent {
  const FurnitureUnlocked(this.furniture);
  final String furniture;
}

/// Fin de la historia principal: fuegos artificiales.
class StoryFinale extends GameEvent {
  const StoryFinale();
}

/// La aventura pasa a otro capítulo.
class ChapterBegan extends GameEvent {
  const ChapterBegan(this.chapter);
  final Chapter chapter;
}

class WorldEntered extends GameEvent {
  const WorldEntered(this.id, this.name, {required this.first});
  final WorldId id;
  final String name;
  final bool first;
}

class WorldSaved extends GameEvent {
  const WorldSaved(this.id, this.name);
  final WorldId id;
  final String name;
}

/// Se enciende un portal de la plaza.
class PortalOpened extends GameEvent {
  const PortalOpened(this.world, this.name);
  final WorldId world;
  final String name;
}

/// Lo que se lleva puesto cambió: espada, escudo o armadura.
class GearChanged extends GameEvent {
  const GearChanged();
}

/// Destellos en un sitio, para la vista.
class Sparkle extends GameEvent {
  const Sparkle(this.at, this.count, this.speed);
  final Spot at;
  final int count;
  final double speed;
}

class SparkTaken extends GameEvent {
  const SparkTaken(this.world, this.index, this.taken, this.total);
  final WorldId world;
  final int index, taken, total;
}

/// Monedas ganadas: del suelo, en [at], o de premio.
class CoinsEarned extends GameEvent {
  const CoinsEarned(this.count, this.purse, {this.at});
  final int count, purse;
  final Spot? at;
}

class PackBought extends GameEvent {
  const PackBought(this.id, this.label, this.purse);
  final String id, label;
  final int purse;
}

/// Bandera tocada en mitad de un reto.
class RunFlag extends GameEvent {
  const RunFlag(this.run);
  final ChallengeRun run;
}

class ChallengeWon extends GameEvent {
  const ChallengeWon(this.world, this.run, {required this.first});
  final WorldId world;
  final ChallengeRun run;

  /// Primera vez que se supera, con cualquier dificultad.
  final bool first;
}

/// Cambió quién se maneja: su aspecto y su nombre.
class RolesChanged extends GameEvent {
  const RolesChanged();
}

/// Empieza o acaba algo con otra música: una batalla, un minijuego, la fiesta.
class MoodChanged extends GameEvent {
  const MoodChanged();
}

class KittenJoined extends GameEvent {
  const KittenJoined(this.id);
  final KittenId id;
}

/// Un golpe que quita [amount] puntos de salud; [lucky] = de los que valen doble.
class Blow extends GameEvent {
  const Blow(this.at, this.amount, {this.lucky = false});
  final Spot at;
  final int amount;
  final bool lucky;
}

/// Alguien a quien se venció ya es de los nuestros y se deja montar.
class BeastJoined extends GameEvent {
  const BeastJoined(this.id, this.name);
  final BossId id;
  final String name;
}

/// Quien juega se sube a alguien o se baja.
class RideChanged extends GameEvent {
  const RideChanged();
}

/// Un aviso corto en pantalla.
class Notice extends GameEvent {
  const Notice(this.text);
  final String text;
}

/// Efectos momentáneos que solo interesan al sonido y a las partículas.
class Moment extends GameEvent {
  const Moment(this.cue);
  final Cue cue;
}

/// Un pie que toca el suelo.
class Footstep extends GameEvent {
  const Footstep(this.surface);
  final Surface surface;
}

/// Los sonidos están en core/sound/synth.dart.
enum Cue {
  click,
  jump,
  land,
  bounce,
  star,
  checkpoint,
  place,
  remove,
  error,
  door,
  piano,
  talk,
  quest,
  splash,
  meow,
  spark,
  coin,
  buy,
  win,
  roar,
  bridge,
  poof,
  portal,
  curse,
  magic,
  slash,
  clang,
  puff,
  hurt,
  bell,
  cry,
  hiss,
  gulp,
  howl,
  cackle,
  rumble,
  slam,
  thud,
}

typedef EventListener = void Function(GameEvent event);

class EventBus {
  final _listeners = <EventListener>[];
  void listen(EventListener l) => _listeners.add(l);
  void emit(GameEvent e) {
    for (var i = 0; i < _listeners.length; i++) {
      _listeners[i](e);
    }
  }
}
