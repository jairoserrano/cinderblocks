import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks/scene/furniture/furniture_models.dart';
import 'package:cinderblocks/scene/furniture/furniture_view.dart';
import 'package:cinderblocks/scene/materials.dart';
import 'package:cinderblocks/scene/quality.dart';
import 'package:cinderblocks/scene/voxel/voxel_view.dart';
import 'package:cinderblocks/scene/world/world_view.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import 'visor.dart';

/// Una casa lista con todo encendido, un muestrario de muebles y otro de bloques.
void main() => runViewer(() async {
  final quality = Quality.of(QualityTier.values.byName(Platform.environment['CALIDAD'] ?? 'low'));
  final island = Island.fromJson(jsonDecode(await rootBundle.loadString('assets/world/island.json')) as Map<String, Object?>);
  final events = EventBus(), sim = WorldSim(island, events), scene = Scene(), materials = Materials(quality);
  final grid = VoxelGrid(), store = FurnitureStore(), player = Player()..teleport(-86, 0, 10, 0);
  final world = await WorldView.load(scene, sim, quality, materials);
  final voxels = await VoxelView.load(grid, materials);
  final sw = Stopwatch()..start();
  final models = await FurnitureModels.load();
  log('modelos de muebles en ${sw.elapsedMilliseconds} ms');
  final view = FurnitureView(store, models, materials, player.pos);
  scene.addAll([voxels.node, view.node]);
  final houses = Prefab.listFromJson(jsonDecode(await rootBundle.loadString('assets/world/prefabs.json')));
  final builder = Builder(world: sim, voxels: grid, furniture: store, people: ObstacleSet([]), player: player, events: events);

  void house(int i) {
    builder.place(houses[i]);
    for (final p in [...store.items.values]) {
      if (p.def.action == FurnitureAction.toggle && !p.on || p.def.action == FurnitureAction.door) store.toggle(p.uid, player.pos);
    }
    log('${houses[i].id}: ${houses[i].blocks.length} bloques, ${store.items.length} muebles');
  }

  void samples({required bool on}) {
    builder.clearLot();
    var i = 0;
    for (final f in furniture) {
      final p = store.add(id: f.id, x: Lot.x0 + 2.0 + i % 8 * 3, y: 0, z: Lot.z0 + 2.0 + i ~/ 8 * 3, rot: 2, color: f.color, on: on)!;
      if (f.action == FurnitureAction.play) store.toggle(p.uid);
      i++;
    }
  }

  void wall() {
    builder.clearLot();
    var i = 0;
    for (final b in blocks) {
      grid.set(Lot.x0 + 6 + i % 10 * 2, i ~/ 10 * 2, Lot.z0 + 10, BlockCell(b.id, 2));
      i++;
    }
  }

  await materials.ready();
  var worst = 0;
  return (
    scene,
    (double dt) {
      final t = Stopwatch()..start();
      sim.update(dt, null);
      store.update(dt);
      materials.update(sw.elapsedMilliseconds / 1000);
      for (final v in [world, voxels, view]) {
        v.update(dt);
      }
      if (t.elapsedMicroseconds > worst) log('frame de ${(worst = t.elapsedMicroseconds) / 1000} ms en reglas y mallas');
    },
    [
      Shot('casa-fuera', const (-72, 7, -14), const (-86, 2, -2), () => house(0)),
      const Shot('casa-arriba', (-86, 15, -10), (-86, 0, -2)),
      const Shot('casa-dentro', (-88, 2.4, -4), (-84, 1, 0)),
      Shot('casa-3', const (-72, 9, -16), const (-86, 2, -2), () => house(3)),
      const Shot('casa-3-dentro', (-88, 2.2, -4), (-83, 1, 1)),
      Shot('muebles-1', const (-91, 7, -23), const (-91, 0, -11), () => samples(on: true)),
      const Shot('muebles-2', (-91, 6, -9), (-91, 0, 1)),
      const Shot('salon', (-97, 2, -19), (-94, 0.8, -14)),
      Shot('bloques', const (-86, 6, -18), const (-86, 3, -8), wall),
    ],
  );
});
