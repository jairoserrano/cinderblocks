enum Emote { wave, dance, jump, spin }

enum Posture { none, sit, lie }

/// Apariencia completa de un personaje. Colores 0xRRGGBB; los ids están en core/catalog/looks.dart.
class AvatarLook {
  const AvatarLook({
    this.name = '',
    this.skinColor = 0xF6C9A0,
    this.features = 'soft',
    this.beard = 'none',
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
  /// [features] son los rasgos de la cara, de chica o de chico, y [beard] la barba, del color del pelo.
  final String name, features, beard, face, hair, hat, glasses, back, pattern, bottom;
  final int skinColor, hairColor, hatColor, glassesColor, backColor, shirtColor, shirtColor2, pantsColor, shoesColor;

  AvatarLook copyWith({
    String? name,
    int? skinColor,
    String? features,
    String? beard,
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
    features: features ?? this.features,
    beard: beard ?? this.beard,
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

  bool get isMan => features == 'strong';

  /// Se pone un traje completo sin cambiar de nombre, de piel ni de rasgos. Los trajes traen peinado y falda de chica: un chico
  /// conserva su pelo y lleva pantalón; luego puede ponerse lo que quiera.
  AvatarLook wearing(AvatarLook skin) {
    final next = skin.copyWith(name: name, skinColor: skinColor, features: features, beard: beard);
    return isMan ? next.copyWith(hair: hair, hairColor: hairColor, bottom: skin.bottom.startsWith('skirt') ? 'pants' : null) : next;
  }

  /// Se pone solo la ropa y los accesorios de [pack]: la cara y el peinado siguen siendo suyos.
  AvatarLook dressed(AvatarLook pack) => pack.copyWith(
    name: name,
    skinColor: skinColor,
    features: features,
    beard: beard,
    face: face,
    hair: hair,
    hairColor: hairColor,
    bottom: isMan && pack.bottom.startsWith('skirt') ? 'pants' : null,
  );

  Map<String, Object> toJson() => {
    'name': name,
    'skinColor': skinColor,
    'features': features,
    'beard': beard,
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
      features: s('features', d.features),
      beard: s('beard', d.beard),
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
  (String, int, String, String, int, String, int, String, int, (String, int, String, int, int, String, int, int), (String, String)) get _key => (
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
    (features, beard),
  );
}
