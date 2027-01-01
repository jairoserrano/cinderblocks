import 'package:flutter/widgets.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import 'input_mode.dart';

export 'package:cinderblocks_core/build/tool.dart';

enum GameMode { creator, intro, play, shop }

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

/// Un gatito en el álbum. [seen] = ya se le ha visto, aunque aún no sea amigo.
typedef KittenCard = ({Kitten kitten, bool friend, bool seen, bool beside});

/// Un jefe en el menú de monturas. [home] = dónde encontrarlo si aún no es amigo.
typedef MountCard = ({BossId id, String name, String power, bool friend, String home, bool riding});

/// Lo que se le quitó al jefe de un golpe, y dónde se ve (de -1 a 1, como un Alignment).
typedef BlowView = ({int id, int amount, bool lucky, double x, double y});

typedef Gear = ({bool sword, bool any, bool shown});

/// Lo que se ve en la tienda: el saludo, los packs y el que se está probando.
typedef Shelf = ({String hello, List<Pack> packs, Pack? trying});

/// Un sitio al que viajar desde el menú; [id] null = el pueblo.
typedef Trip = ({WorldId? id, String name, int wins, bool here});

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

  /// Monedas en el bolsillo, packs comprados y tienda abierta (o null).
  final coins = ValueNotifier(0);
  final owned = ValueNotifier<Set<String>>(const {});
  final shop = ValueNotifier<Shelf?>(null);
  final quest = ValueNotifier<QuestView?>(null);
  final quests = ValueNotifier<List<QuestView>>(const []);
  final unlocked = ValueNotifier<Set<String>>(const {});

  /// "Hablar con Lía", "Abrir puerta"… o null.
  final prompt = ValueNotifier<String?>(null);
  final waypoint = ValueNotifier<Waypoint?>(null);
  final dialogue = ValueNotifier<DialogueNode?>(null);
  final intro = ValueNotifier<IntroCard?>(null);

  /// Marcador del mundo en el que se está, o null en el pueblo.
  final adventure = ValueNotifier<AdventureHud?>(null);

  /// Marcador de la batalla, o null.
  final battle = ValueNotifier<BattleHud?>(null);

  /// Los últimos golpes dados.
  final blows = ValueNotifier<List<BlowView>>(const []);

  /// Marcador del minijuego en marcha, o null.
  final game = ValueNotifier<GameHud?>(null);

  /// Lo que se lleva puesto: si hay espada, si hay algo y si va a la vista.
  final gear = ValueNotifier<Gear>((sword: false, any: false, shown: true));

  /// Sube uno en cada viaje por un portal: la pantalla destella.
  final flash = ValueNotifier(0);

  /// Vacíos hasta que empieza la aventura.
  final album = ValueNotifier<List<KittenCard>>(const []);
  final trips = ValueNotifier<List<Trip>>(const []);
  final mounts = ValueNotifier<List<MountCard>>(const []);

  /// Con quién se juega en la misma red.
  final together = ValueNotifier(const TogetherView());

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

/// Una isla abierta en la misma red.
typedef FoundIsland = ({String key, String name, int players, bool full, bool sameVersion});

/// Otra persona en la isla. [place] = el mundo en el que anda, o null en el pueblo.
typedef Mate = ({int id, String name, String? place});

enum LanPhase { off, searching, joining, hosting, visiting }

/// Jugar juntos: en qué se está, qué islas hay y quién está. [host] = de quién es la isla que se visita; [note] = lo último que pasó.
class TogetherView {
  const TogetherView({this.phase = LanPhase.off, this.islands = const [], this.mates = const [], this.host, this.note, this.canBuild = true});
  final LanPhase phase;
  final List<FoundIsland> islands;
  final List<Mate> mates;
  final String? host, note;

  /// Si las visitas pueden construir.
  final bool canBuild;
  bool get active => phase == LanPhase.hosting || phase == LanPhase.visiting;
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

  // Tienda
  void tryOn(Pack pack);

  /// Compra lo que se está probando y se lo queda puesto.
  void buyPack();

  /// Sale con lo que se está probando, que ya es suyo.
  void wearPack();
  void closeShop();

  // Partida
  /// Hay un menú de la interfaz encima: el juego se detiene y los mandos pasan a la interfaz.
  void setPaused(bool paused);
  void interact();

  /// Un tajo con la espada.
  void swing();

  /// Lleva la espada, el escudo y la armadura a la vista o guardados.
  void showGear(bool on);
  void answer(int option);
  void nextIntro();
  void skipIntro();
  void replayIntro();

  /// Quién acompaña; null = nadie.
  void pickKitten(KittenId? id);

  /// Se sube en un jefe ya vencido.
  void ride(BossId id);

  /// Va a un mundo ya visitado; null = al pueblo.
  void travel(WorldId? id);
  void setMuted(bool muted);
  void setMusic(bool on);
  void click();

  // Jugar juntos, en la misma red
  /// Si este aparato puede.
  bool get canPlayTogether;

  /// Busca islas abiertas mientras se mira la lista.
  void searchIslands(bool on);
  void openIsland();
  void joinIsland(String key);

  /// Cierra la isla propia o vuelve de la ajena.
  void leaveIsland();

  /// Aparece al lado de esa persona.
  void goTo(int mate);
  void expel(int mate);
  void letBuild(bool on);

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
