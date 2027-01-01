import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks/scene/avatar/avatar_models.dart';
import 'package:cinderblocks/scene/avatar/avatar_view.dart';
import 'package:cinderblocks/scene/color.dart';
import 'package:cinderblocks/scene/materials.dart';
import 'package:cinderblocks/scene/quality.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import 'visor.dart';

/// Filas de personajes, una por tema (trajes y vecinos, peinados, faldas, sombreros, gafas y espalda, caras); cada captura mira una
/// fila y la pone a hacer algo.
void main() => runViewer(() async {
  final quality = Quality.of(QualityTier.values.byName(Platform.environment['CALIDAD'] ?? 'low'));
  final scene = Scene()
    ..skybox = Skybox(await loadFmatSky('assets/materials/sky.fmat'))
    ..toneMapping = ToneMappingMode.pbrNeutral;
  final materials = Materials(quality), models = await AvatarModels.load(materials);
  scene.add(Node(mesh: Mesh(PlaneGeometry(width: 90, depth: 260), materials.matte(color: linear('#8ed27a')))));
  final marinera = skins.first.look, some = [for (final s in skins) s.look];
  AvatarLook plain(int i) => marinera.copyWith(hairColor: hairColors[(i * 5 + 3) % hairColors.length], skinColor: skinColors[i % 7]);
  final rows = <String, List<AvatarLook>>{
    'trajes': some,
    'vecinos': [for (final n in npcs) n.look],
    'pelos': [for (final (i, h) in hairs.keys.skip(1).indexed) plain(i).copyWith(hair: h)],
    'faldas': [for (final (i, b) in bottoms.keys.indexed) plain(i).copyWith(bottom: b, hair: 'hair_short', pattern: patterns.keys.elementAt(i + 1))],
    'sombreros': [for (final (i, h) in hats.keys.skip(1).indexed) plain(i).copyWith(hat: h, hair: i.isEven ? 'hair_waist' : 'hair_highpony')],
    'gafas': [
      for (final g in glasses.keys.skip(1)) marinera.copyWith(glasses: g, hair: 'hair_long'),
      for (final b in backs.keys.skip(1)) marinera.copyWith(back: b, hair: 'hair_ponytail'),
    ],
    'caras': [for (final (i, f) in faces.keys.indexed) plain(i).copyWith(face: f)],
    'chicos': [
      for (final (i, f) in faces.keys.indexed)
        plain(i).copyWith(
          features: 'strong',
          face: f,
          hair: boyHairs[i % boyHairs.length],
          bottom: i.isEven ? 'pants' : 'shorts',
          pattern: patterns.keys.elementAt(i),
        ),
    ],
    'barbas': [
      for (final (i, b) in [...beards.keys, ...beards.keys.skip(1)].indexed)
        plain(i + 2).copyWith(
          features: 'strong',
          beard: b,
          face: faces.keys.elementAt(i % 6),
          hair: boyHairs[i % 3],
          bottom: 'pants',
          pattern: 'checks',
          hat: i == 7 ? 'hat_cap' : 'none',
          glasses: i == 6 ? 'glasses_round' : 'none',
        ),
    ],
  };
  rows['tienda'] = [
    for (final (i, p) in packs.indexed) plain(i).copyWith(hair: const ['hair_waist', 'hair_ponytail', 'hair_bob', 'hair_twintails'][i % 4]).dressed(p.look),
  ];
  rows['nuevos'] = [
    for (final (i, p) in packs.skip(packs.length - 4).indexed)
      plain(i + 3).copyWith(hair: const ['hair_long', 'hair_waist', 'hair_bob', 'hair_twintails'][i]).dressed(p.look),
  ];
  final views = <String, List<AvatarView>>{};
  for (final (r, MapEntry(:key, value: looks)) in rows.entries.indexed) {
    views[key] = [];
    for (final (i, look) in looks.indexed) {
      final v = AvatarView(models, seed: i + 1);
      final sw = Stopwatch()..start();
      await v.wear(look);
      if (r == 0 && i < 3) log('vestir ${sw.elapsedMilliseconds} ms');
      v.place((i - (looks.length - 1) / 2) * 0.95, 0, -r * 24.0, 0);
      scene.add(v.node);
      views[key]!.add(v);
    }
  }
  await materials.ready();
  log('${views.values.expand((v) => v).length} personajes');
  void each(String row, void Function(AvatarView v, int i) f) {
    for (final (i, v) in views[row]!.indexed) {
      f(v, i);
    }
  }

  void turn(String row, double yaw) {
    final z = -rows.keys.toList().indexOf(row) * 24.0, n = views[row]!.length;
    each(row, (v, i) => v.place((i - (n - 1) / 2) * 0.95, 0, z, yaw));
  }

  void motion(String row, double speed, {bool grounded = true, double vy = 0}) => each(row, (v, _) => v.animator.setMotion(speed, grounded: grounded, vy: vy));
  // Cada fila a la distancia en que cabe entera.
  Shot row(String name, String row, {double y = 0.95, double near = 1, double side = 0, void Function()? before}) {
    final z = -rows.keys.toList().indexOf(row) * 24.0, far = (rows[row]!.length * 0.95 + 0.3) * 0.46 * near;
    return Shot(name, (side * far, y + 0.35 * near, z + far), (0, y, z), before);
  }

  return (
    scene,
    (double dt) => views.values.expand((v) => v).forEach((v) => v.update(dt)),
    [
      row('tienda', 'tienda'),
      row('tienda-izq', 'tienda', near: 0.5, y: 1.05, side: -0.4),
      row('tienda-cara', 'tienda', y: 1.5, near: 0.36),
      row('tienda-espalda', 'tienda', before: () => turn('tienda', math.pi - 0.45)),
      row('nuevos', 'nuevos', y: 1.15, near: 0.5),
      row('nuevos-lado', 'nuevos', y: 1.15, near: 0.5, before: () => turn('nuevos', 0.9)),
      row('nuevos-espalda', 'nuevos', y: 1.15, near: 0.5, before: () => turn('nuevos', math.pi - 0.4)),
      row('trajes', 'trajes', before: () => turn('tienda', 0)),
      row('vecinos', 'vecinos'),
      for (final (i, s) in const [-0.72, 0.0, 0.72].indexed) row('vecinos-$i', 'vecinos', y: 1.5, near: 0.34, side: s),
      row('pelos', 'pelos'),
      row('pelos-espalda', 'pelos', before: () => turn('pelos', math.pi - 0.35)),
      row('faldas', 'faldas'),
      row('faldas-corren', 'faldas', side: 0.8, before: () => motion('faldas', 8)),
      row('faldas-saltan', 'faldas', side: 0.5, before: () => motion('faldas', 5, grounded: false, vy: 3)),
      row(
        'faldas-sentadas',
        'faldas',
        side: 0.5,
        before: () => each(
          'faldas',
          (v, _) => v.animator
            ..setMotion(0, grounded: true, vy: 0)
            ..setPosture(Posture.sit),
        ),
      ),
      row('faldas-acostadas', 'faldas', y: 0.4, before: () => each('faldas', (v, _) => v.animator.setPosture(Posture.lie))),
      row('sombreros', 'sombreros'),
      row('sombreros-lado', 'sombreros', before: () => turn('sombreros', 2.2)),
      row('gafas', 'gafas'),
      row('gafas-espalda', 'gafas', before: () => turn('gafas', math.pi - 0.5)),
      row('chicos', 'chicos', near: 0.8),
      for (final (i, s) in const [-0.62, 0.0, 0.62].indexed) row('chicos-$i', 'chicos', y: 1.48, near: 0.28, side: s),
      row('chicos-lado', 'chicos', y: 1.45, near: 0.5, before: () => turn('chicos', 1.1)),
      row('chicos-espalda', 'chicos', y: 1.45, near: 0.5, before: () => turn('chicos', math.pi - 0.5)),
      row('barbas', 'barbas', y: 1.45, near: 0.5),
      for (final (i, s) in const [-0.62, 0.0, 0.62].indexed) row('barbas-$i', 'barbas', y: 1.48, near: 0.26, side: s),
      row('barbas-lado', 'barbas', y: 1.45, near: 0.5, before: () => turn('barbas', 1.1)),
      row('caras', 'caras', y: 1.42, near: 1),
      row('caras-cerca', 'caras', y: 1.45, near: 0.34),
      row('caras-lado', 'caras', y: 1.45, near: 0.5, before: () => turn('caras', 1.1)),
      row('gestos', 'trajes', before: () => each('trajes', (v, i) => v.animator.playEmote(Emote.values[i % 4]))),
      row('corren', 'trajes', side: 0.8, before: () => motion('trajes', 8)),
    ],
  );
});
