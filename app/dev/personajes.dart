import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:iriblocks/scene/avatar/avatar_models.dart';
import 'package:iriblocks/scene/avatar/avatar_view.dart';
import 'package:iriblocks/scene/color.dart';
import 'package:iriblocks/scene/materials.dart';
import 'package:iriblocks/scene/quality.dart';
import 'package:iriblocks_core/iriblocks_core.dart';

import 'visor.dart';

/// Dos filas con todos los trajes del catálogo; cada captura los pone a hacer algo distinto.
void main() => runViewer(() async {
  final quality = Quality.of(QualityTier.values.byName(Platform.environment['CALIDAD'] ?? 'low'));
  final scene = Scene()
    ..skybox = Skybox(await loadFmatSky('assets/materials/sky.fmat'))
    ..toneMapping = ToneMappingMode.pbrNeutral;
  final materials = Materials(quality), models = await AvatarModels.load(materials);
  scene.add(Node(mesh: Mesh(PlaneGeometry(width: 60, depth: 60), materials.matte(color: linear('#8ed27a')))));
  final views = <AvatarView>[];
  final looks = [for (final s in skins) s.look, for (final n in npcs) n.look];
  for (final (i, look) in looks.indexed) {
    final v = AvatarView(models, seed: i + 1);
    final sw = Stopwatch()..start();
    await v.wear(look);
    if (i < 3) log('vestir ${sw.elapsedMilliseconds} ms');
    v.place((i % 8 - 3.5) * 1.25, 0, -(i ~/ 8) * 2.0, i == 7 ? math.pi : 0);
    scene.add(v.node);
    views.add(v);
  }
  await materials.ready();
  log('${views.length} personajes');
  void all(void Function(AvatarView v, int i) f) {
    for (final (i, v) in views.indexed) {
      f(v, i);
    }
  }

  return (
    scene,
    (double dt) => all((v, _) => v.update(dt)),
    [
      const Shot('quietos', (0, 2.2, 7), (0, 1.0, 0)),
      const Shot('cara', (-3.75, 1.5, 2.2), (-3.75, 1.35, 0)),
      Shot('corren', (6, 2.4, 6), (0, 1.0, 0), () => all((v, _) => v.animator.setMotion(8, grounded: true, vy: 0))),
      Shot('espaldas', (0, 2.6, -11), (0, 1.0, -2), () => all((v, _) => v.animator.setMotion(4, grounded: false, vy: -6))),
      Shot(
        'gestos',
        (0, 2.6, 7),
        (0, 1.0, 0),
        () => all(
          (v, i) => v.animator
            ..setMotion(0, grounded: true, vy: 0)
            ..playEmote(Emote.values[i % 4]),
        ),
      ),
      Shot('sentados', (0, 2.6, 7), (0, 0.8, 0), () => all((v, i) => v.animator.setPosture(i % 3 == 0 ? Posture.lie : Posture.sit))),
    ],
  );
});
