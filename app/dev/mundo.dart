import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:iriblocks/scene/materials.dart';
import 'package:iriblocks/scene/quality.dart';
import 'package:iriblocks/scene/world/world_view.dart';
import 'package:iriblocks_core/iriblocks_core.dart';

import 'visor.dart';

void main() => runViewer(() async {
  final quality = Quality.of(QualityTier.values.byName(Platform.environment['CALIDAD'] ?? 'low'));
  final island = Island.fromJson(jsonDecode(await rootBundle.loadString('assets/world/island.json')) as Map<String, Object?>);
  final sim = WorldSim(island, EventBus()), scene = Scene(), materials = Materials(quality);
  final view = await WorldView.load(scene, sim, quality, materials);
  await materials.ready();
  final s = island.spawn;
  log('estrellas ${sim.starsTotal}, cajas ${island.boxes.length}');
  return (
    scene,
    (double dt) {
      sim.update(dt, null);
      view.update(dt);
    },
    [
      Shot('salida', (s.x, s.y + 3.2, s.z - 6), (s.x, s.y + 1.4, s.z)),
      const Shot('plaza', (14, 9, -24), (0, 2, 0)),
      const Shot('aerea', (60, 55, -70), (0, 0, 0)),
      const Shot('playa', (30, 6, 48), (0, 3, 10)),
      Shot('final', (Lot.x0 - 6, 8, Lot.z0 - 14), ((Lot.x0 + Lot.x1) / 2, 8, (Lot.z0 + Lot.z1) / 2), () => sim.events.emit(const StoryFinale())),
    ],
  );
});
