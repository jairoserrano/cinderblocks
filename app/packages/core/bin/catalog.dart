import 'dart:convert';

import 'package:cinderblocks_core/cinderblocks_core.dart';

/// Escribe los catálogos en JSON para tools/content: así las herramientas no repiten ninguna lista.
void main() => print(
  jsonEncode({
    'blocks': [
      for (final b in blocks) {'id': b.id, 'shape': b.shape.name, 'glass': b.glass, 'glow': b.glow},
    ],
    'furniture': {
      for (final f in furniture) f.id: [f.w, f.h, f.d],
    },
  }),
);
