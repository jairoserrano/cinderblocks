import 'package:flutter/widgets.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import 'input_mode.dart';

export 'package:cinderblocks_core/build/tool.dart';

enum GameMode { creator, intro, play }

@immutable
class BuildView {
  const BuildView({required this.tool, required this.blocks, required this.furniture, required this.canUndo, required this.inLot});
  final Tool tool;
  final int blocks, furniture;
  final bool canUndo, inLot;
}

@immutable
class IntroCard {
  const IntroCard(this.title, this.text, this.index, this.total);
  final String title, text;
  final int index, total;
}

/// Hacia dónde está el objetivo: angle respecto a la cámara (0 = al frente, + = derecha) y distancia en metros.
@immutable
class Waypoint {
  const Waypoint(this.angle, this.distance);
  final double angle;
  final int distance;
}

/// Todo lo que la interfaz muestra de la partida. El juego escribe solo cuando algo cambia, así que ningún widget
/// se reconstruye en cada frame. La interfaz nunca toca el núcleo: lee de aquí y actúa por [GameActions].
class HudModel {
  final mode = ValueNotifier(GameMode.creator);

  /// 0..1 mientras carga.
  final progress = ValueNotifier(0.0);

  /// Todo está en memoria; y ya se dibujó el primer frame, así que la portada puede irse.
  final loaded = ValueNotifier(false), drawn = ValueNotifier(false);

  /// Mensaje de fallo de carga, o null.
  final error = ValueNotifier<String?>(null);
  final look = ValueNotifier(const AvatarLook());

  /// Personajes guardados en el creador.
  final wardrobe = ValueNotifier<List<AvatarLook>>(const []);
  final stars = ValueNotifier((taken: 0, total: 0));
  final quest = ValueNotifier<QuestView?>(null);
  final quests = ValueNotifier<List<QuestView>>(const []);
  final unlocked = ValueNotifier<Set<String>>(const {});

  /// "Hablar con Lía", "Abrir puerta"… o null.
  final prompt = ValueNotifier<String?>(null);
  final waypoint = ValueNotifier<Waypoint?>(null);
  final dialogue = ValueNotifier<DialogueNode?>(null);
  final intro = ValueNotifier<IntroCard?>(null);

  /// null = fuera del modo construcción.
  final build = ValueNotifier<BuildView?>(null);
  final muted = ValueNotifier(false), music = ValueNotifier(true);

  /// Último aparato usado: decide qué botones se dibujan en los avisos.
  final inputMode = ValueNotifier(InputMode.keyboard);

  /// Órdenes de teclado o mando que atiende la interfaz.
  final commands = Signal<UiCommand>();

  /// Avisos breves, en orden de llegada. La interfaz los muestra y los descarta.
  final toasts = ToastQueue();
}

/// Aviso sin estado: quien escucha recibe cada valor una vez.
class Signal<T> {
  final _listeners = <void Function(T)>[];
  void listen(void Function(T) l) => _listeners.add(l);
  void unlisten(void Function(T) l) => _listeners.remove(l);
  void emit(T value) {
    for (final l in [..._listeners]) {
      l(value);
    }
  }
}

class ToastQueue extends ChangeNotifier {
  final _pending = <String>[];
  void add(String message) {
    _pending.add(message);
    notifyListeners();
  }

  List<String> take() {
    final all = [..._pending];
    _pending.clear();
    return all;
  }
}

/// Lo que la interfaz puede pedir al juego. Moverse y mirar no pasan por aquí: eso es de [Controls].
abstract interface class GameActions {
  List<Prefab> get prefabs;

  // Personaje
  void changeLook(AvatarLook look);
  void changeWardrobe(List<AvatarLook> looks);

  /// Gira la vista previa del creador (radianes).
  void turnPreview(double delta);

  /// Hueco de la pantalla donde se ve el personaje en el creador.
  void setPreviewArea(Rect free, Size screen);
  void play();
  void openCreator();
  void emote(Emote e);

  // Partida
  /// Hay un menú de la interfaz encima: el juego se detiene y los mandos pasan a la interfaz.
  void setPaused(bool paused);
  void interact();
  void answer(int option);
  void nextIntro();
  void skipIntro();
  void replayIntro();
  void setMuted(bool muted);
  void setMusic(bool on);
  void click();

  // Construcción
  void setBuilding(bool on);
  void pickTool(Tool tool);
  void rotatePiece();
  void undo();
  void placePrefab(String id);
  void clearLot();

  /// Gira la vista un cuarto de vuelta cuando se construye con el cursor.
  void turnView();
}
