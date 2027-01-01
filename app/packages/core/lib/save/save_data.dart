import 'dart:convert';
import 'dart:math' as math;

import '../avatar/look.dart';
import '../catalog/looks.dart';
import '../catalog/names.dart';

/// La partida guardada: un solo texto JSON. Lo que falte o esté dañado vuelve a su valor inicial sin perder el resto.
class SaveData {
  SaveData({
    this.look = const AvatarLook(),
    this.wardrobe = const [],
    this.blocks,
    this.furniture,
    this.story,
    this.place,
    this.adventure,
    this.market,
    this.stars = const [],
    this.introSeen = false,
    this.muted = false,
    this.music = true,
  });

  final AvatarLook look;

  /// Personajes guardados en el creador.
  final List<AvatarLook> wardrobe;
  final Object? blocks, furniture, story, place, adventure, market;
  final List<int> stars;
  final bool introSeen, muted, music;

  static const version = 1, maxWardrobe = 6;

  factory SaveData.decode(String? text, math.Random random) {
    Object? json;
    try {
      json = text == null ? null : jsonDecode(text);
    } on FormatException {
      // Dañada: se empieza de nuevo.
    }
    final d = json is Map && json['version'] == version ? json : const {};
    final wardrobe = d['wardrobe'], stars = d['stars'];
    return SaveData(
      look: validLook(d['look'], random),
      wardrobe: [
        if (wardrobe is List)
          for (final l in wardrobe.take(maxWardrobe)) validLook(l, random),
      ],
      blocks: d['blocks'],
      furniture: d['furniture'],
      story: d['story'],
      place: d['place'],
      adventure: d['adventure'],
      market: d['market'],
      stars: stars is List ? [...stars.whereType<int>()] : const [],
      introSeen: d['introSeen'] == true,
      muted: d['muted'] == true,
      music: d['music'] != false,
    );
  }

  String encode() => jsonEncode({
    'version': version,
    'look': look.toJson(),
    'wardrobe': [for (final l in wardrobe) l.toJson()],
    'blocks': blocks,
    'furniture': furniture,
    'story': story,
    'place': place,
    'adventure': ?adventure,
    'market': ?market,
    'stars': stars,
    'introSeen': introSeen,
    'muted': muted,
    'music': music,
  });
}

/// Conserva lo que exista en el catálogo; el nombre que no valga se cambia por uno inventado.
AvatarLook validLook(Object? json, math.Random random) {
  final l = AvatarLook.fromJson(json), name = cleanName(l.name);
  const d = AvatarLook();
  String known(String id, Map<String, String> list, String or) => list.containsKey(id) ? id : or;
  return l.copyWith(
    name: nameError(name) == null ? name : inventName(random),
    features: known(l.features, features, d.features),
    beard: known(l.beard, beards, d.beard),
    face: known(l.face, faces, d.face),
    hair: known(l.hair, hairs, d.hair),
    hat: known(l.hat, hats, d.hat),
    glasses: known(l.glasses, glasses, d.glasses),
    back: known(l.back, backs, d.back),
    pattern: known(l.pattern, patterns, d.pattern),
    bottom: known(l.bottom, bottoms, d.bottom),
  );
}
