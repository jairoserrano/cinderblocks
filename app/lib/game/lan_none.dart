import 'package:cinderblocks_core/cinderblocks_core.dart';

import 'hud.dart' show FoundIsland;
import 'lan.dart';

/// En el navegador no se puede abrir una isla ni buscar otras.
const available = false;
Future<LanHost> open(LanCard card, LinkEnd Function(Link) accept) => throw UnsupportedError('sin red local');
Future<LanSearch> search(void Function(List<FoundIsland>) onFound) => throw UnsupportedError('sin red local');
