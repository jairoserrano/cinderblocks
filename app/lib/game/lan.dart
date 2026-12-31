import 'package:cinderblocks_core/cinderblocks_core.dart';

import 'hud.dart' show FoundIsland;
import 'lan_none.dart' if (dart.library.io) 'lan_io.dart' as impl;

/// Anuncia la isla propia y atiende a quien llega.
abstract interface class LanHost {
  void close();
}

/// Busca islas en la red de casa. No sale de ella: solo se habla con direcciones privadas.
abstract interface class LanSearch {
  /// Conecta con una de las encontradas; null si no contesta.
  Future<LanLink?> join(String key);
  void close();
}

/// Una conexión aún sin dueño: los datos esperan a [listen].
abstract interface class LanLink implements Link {
  void listen(LinkEnd end);
}

/// Lo que se anuncia de la isla, preguntado cada vez.
typedef LanCard = ({String name, int players, bool full}) Function();

bool get lanAvailable => impl.available;

/// Lanza una excepción si la red no deja.
Future<LanHost> openLan(LanCard card, LinkEnd Function(Link) accept) => impl.open(card, accept);
Future<LanSearch> searchLan(void Function(List<FoundIsland>) onFound) => impl.search(onFound);
