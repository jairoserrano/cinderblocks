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
  const HomeChanged(this.blocks, this.furniture);
  final int blocks;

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
enum Cue { click, jump, land, bounce, star, checkpoint, place, remove, error, door, piano, talk, quest, splash }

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
