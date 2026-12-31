enum Emote { wave, dance, jump, spin }

enum Posture { none, sit, lie }

/// Apariencia completa de un personaje. Colores 0xRRGGBB; los ids están en core/catalog/looks.dart.
class AvatarLook {
  const AvatarLook({
    this.name = '',
    this.skinColor = 0xF6C9A0,
    this.face = 'smile',
    this.hair = 'hair_long',
    this.hairColor = 0x4A2C1D,
    this.hat = 'none',
    this.hatColor = 0xFF6FB5,
    this.glasses = 'none',
    this.glassesColor = 0x23263A,
    this.back = 'none',
    this.backColor = 0x8C5BFF,
    this.pattern = 'star',
    this.shirtColor = 0x2ED3C6,
    this.shirtColor2 = 0xFFD23F,
    this.bottom = 'pants',
    this.pantsColor = 0x3D5AFE,
    this.shoesColor = 0xFFFFFF,
  });

  /// [bottom] es el pantalón o la falda, y [pantsColor] su color.
  final String name, face, hair, hat, glasses, back, pattern, bottom;
  final int skinColor, hairColor, hatColor, glassesColor, backColor, shirtColor, shirtColor2, pantsColor, shoesColor;

  AvatarLook copyWith({
    String? name,
    int? skinColor,
    String? face,
    String? hair,
    int? hairColor,
    String? hat,
    int? hatColor,
    String? glasses,
    int? glassesColor,
    String? back,
    int? backColor,
    String? pattern,
    int? shirtColor,
    int? shirtColor2,
    String? bottom,
    int? pantsColor,
    int? shoesColor,
  }) => AvatarLook(
    name: name ?? this.name,
    skinColor: skinColor ?? this.skinColor,
    face: face ?? this.face,
    hair: hair ?? this.hair,
    hairColor: hairColor ?? this.hairColor,
    hat: hat ?? this.hat,
    hatColor: hatColor ?? this.hatColor,
    glasses: glasses ?? this.glasses,
    glassesColor: glassesColor ?? this.glassesColor,
    back: back ?? this.back,
    backColor: backColor ?? this.backColor,
    pattern: pattern ?? this.pattern,
    shirtColor: shirtColor ?? this.shirtColor,
    shirtColor2: shirtColor2 ?? this.shirtColor2,
    bottom: bottom ?? this.bottom,
    pantsColor: pantsColor ?? this.pantsColor,
    shoesColor: shoesColor ?? this.shoesColor,
  );

  /// Se pone un traje completo sin cambiar de nombre ni de piel.
  AvatarLook wearing(AvatarLook skin) => skin.copyWith(name: name, skinColor: skinColor);

  /// Se pone solo la ropa y los accesorios de [pack]: la cara y el peinado siguen siendo suyos.
  AvatarLook dressed(AvatarLook pack) => pack.copyWith(name: name, skinColor: skinColor, face: face, hair: hair, hairColor: hairColor);

  Map<String, Object> toJson() => {
    'name': name,
    'skinColor': skinColor,
    'face': face,
    'hair': hair,
    'hairColor': hairColor,
    'hat': hat,
    'hatColor': hatColor,
    'glasses': glasses,
    'glassesColor': glassesColor,
    'back': back,
    'backColor': backColor,
    'pattern': pattern,
    'shirtColor': shirtColor,
    'shirtColor2': shirtColor2,
    'bottom': bottom,
    'pantsColor': pantsColor,
    'shoesColor': shoesColor,
  };

  /// Tolera campos que falten o tengan otro tipo.
  factory AvatarLook.fromJson(Object? json) {
    const d = AvatarLook();
    if (json is! Map) return d;
    String s(String k, String or) => json[k] is String ? json[k] as String : or;
    int c(String k, int or) => json[k] is int ? (json[k] as int) & 0xFFFFFF : or;
    return AvatarLook(
      name: s('name', d.name),
      skinColor: c('skinColor', d.skinColor),
      face: s('face', d.face),
      hair: s('hair', d.hair),
      hairColor: c('hairColor', d.hairColor),
      hat: s('hat', d.hat),
      hatColor: c('hatColor', d.hatColor),
      glasses: s('glasses', d.glasses),
      glassesColor: c('glassesColor', d.glassesColor),
      back: s('back', d.back),
      backColor: c('backColor', d.backColor),
      pattern: s('pattern', d.pattern),
      shirtColor: c('shirtColor', d.shirtColor),
      shirtColor2: c('shirtColor2', d.shirtColor2),
      bottom: s('bottom', d.bottom),
      pantsColor: c('pantsColor', d.pantsColor),
      shoesColor: c('shoesColor', d.shoesColor),
    );
  }

  @override
  bool operator ==(Object other) => other is AvatarLook && _key == other._key;
  @override
  int get hashCode => _key.hashCode;
  (String, int, String, String, int, String, int, String, int, (String, int, String, int, int, String, int, int)) get _key => (
    name,
    skinColor,
    face,
    hair,
    hairColor,
    hat,
    hatColor,
    glasses,
    glassesColor,
    (back, backColor, pattern, shirtColor, shirtColor2, bottom, pantsColor, shoesColor),
  );
}
