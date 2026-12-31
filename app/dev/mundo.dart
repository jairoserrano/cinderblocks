import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks/scene/materials.dart';
import 'package:cinderblocks/scene/quality.dart';
import 'package:cinderblocks/scene/world/world_view.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import 'visor.dart';

void main() => runViewer(() async {
  final quality = Quality.of(QualityTier.values.byName(Platform.environment['CALIDAD'] ?? 'low'));
  final json = jsonDecode(await rootBundle.loadString('assets/world/island.json')) as Map<String, Object?>;
  // Con LIENZO, las tomas del icono y los rótulos (tools/content/icons.py): arco encendido y sin letreros que lo tapen.
  final poster = Platform.environment['LIENZO'] != null;
  if (poster) (json['props']! as Map).remove('sign');
  final island = Island.fromJson(json);
  final sim = WorldSim(island, EventBus()), scene = Scene(), materials = Materials(quality);
  final view = await WorldView.load(scene, sim, quality, materials);
  await materials.ready();
  final s = island.spawn;
  if (poster) {
    view.arch.light(127);
    view.node.getChildByName('rotulos')!.visible = false;
  }
  log('estrellas ${sim.starsTotal}, cajas ${island.boxes.length}');
  return (
    scene,
    (double dt) {
      if (!poster) sim.update(dt, null);
      view.update(dt);
    },
    [
      if (poster) ...[
        // Varias, porque la estrella gira: se elige la que mire de frente.
        for (var i = 0; i < 4; i++) Shot('icono-$i', const (1.35, 1.5, 2), const (0.1, 3.9, 14), () => sim.update(0.44, null), 1.374),
        const Shot('rotulo', (0, 19, -38), (0, 9.5, 10)),
      ],
      Shot('salida', (s.x, s.y + 3.2, s.z - 6), (s.x, s.y + 1.4, s.z)),
      const Shot('plaza', (14, 9, -24), (0, 2, 0)),
      const Shot('aerea', (60, 55, -70), (0, 0, 0)),
      const Shot('playa', (30, 6, 48), (0, 3, 10)),
      Shot('final', (Lot.x0 - 6, 8, Lot.z0 - 14), ((Lot.x0 + Lot.x1) / 2, 8, (Lot.z0 + Lot.z1) / 2), () => sim.events.emit(const StoryFinale())),
    ],
  );
});
