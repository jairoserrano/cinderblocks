/// Catálogo del creador de personajes: id → nombre visible.
/// Los ids de pelo, sombrero, gafas y espalda son también los nombres de nodo en assets/models: hair.glb y accessories.glb.
library;

import 'dart:math' as math;

import '../avatar/look.dart';
import 'packs.dart';

/// Peinados.
const hairs = <String, String>{
  'none': 'Sin pelo',
  'hair_short': 'Corto',
  'hair_crop': 'Muy corto',
  'hair_quiff': 'Tupé',
  'hair_bob': 'Melena',
  'hair_long': 'Largo',
  'hair_waist': 'Hasta la cintura',
  'hair_wavy': 'Ondulado largo',
  'hair_ponytail': 'Coleta',
  'hair_highpony': 'Coleta alta',
  'hair_twintails': 'Dos coletas',
  'hair_braid': 'Trenza larga',
  'hair_braids': 'Dos trenzas',
  'hair_buns': 'Moños',
  'hair_curly': 'Rizado',
  'hair_spiky': 'De punta',
};

/// Los que salen por sorpresa y los primeros que se ofrecen a un chico; puede elegir cualquiera.
const boyHairs = ['hair_crop', 'hair_quiff', 'hair_short', 'hair_spiky', 'hair_curly'];

/// Sombreros.
const hats = <String, String>{
  'none': 'Nada',
  'hat_cap': 'Gorra',
  'hat_beanie': 'Gorro',
  'hat_crown': 'Corona',
  'hat_cat': 'Orejas de gato',
  'hat_bunny': 'Orejas de conejo',
  'hat_wizard': 'Mago',
  'hat_headphones': 'Audífonos',
  'hat_helmet': 'Astronauta',
  'hat_pirate': 'Pirata',
  'hat_flowers': 'Flores',
  'hat_unicorn': 'Unicornio',
  'hat_builder': 'Casco de obra',
  'hat_explorer': 'Exploración',
  'hat_aviator': 'Piloto',
  'hat_knight': 'Caballería',
  'hat_horns': 'Cuernos de fuego',
  'hat_mushroom': 'Seta',
  'hat_tiara': 'Tiara de luna',
  'hat_earmuffs': 'Orejeras',
  'hat_dragon': 'Capucha de dragón',
};

/// Gafas.
const glasses = <String, String>{
  'none': 'Nada',
  'glasses_round': 'Redondas',
  'glasses_star': 'Estrellas',
  'glasses_shades': 'De sol',
  'glasses_heart': 'Corazones',
  'glasses_visor': 'Visor',
  'glasses_dive': 'De bucear',
};

/// Lo que se lleva en la espalda.
const backs = <String, String>{
  'none': 'Nada',
  'back_backpack': 'Mochila',
  'back_wings': 'Alas',
  'back_dragon': 'Alas de dragón',
  'back_cape': 'Capa',
  'back_jetpack': 'Cohete',
  'back_guitar': 'Guitarra',
  'back_surf': 'Tabla de surf',
  'back_turtle': 'Caparazón',
  'back_book': 'Libro gigante',
  'back_hammer': 'Martillo',
  'back_net': 'Red de mariposas',
  'back_broom': 'Escoba',
  'back_fire': 'Alas de fuego',
  'back_moon': 'Alas de luna',
  'back_skis': 'Esquís',
  'back_teddy': 'Osito',
};

/// Rasgos de la cara: qué cabeza lleva y cómo se dibujan los ojos, las cejas y la nariz.
const features = <String, String>{'soft': 'Chica', 'strong': 'Chico'};

/// Barbas, del color del pelo; son nodos de avatar.glb y solo encajan en la cabeza de chico.
const beards = <String, String>{
  'none': 'Sin barba',
  'beard_mustache': 'Bigote',
  'beard_goatee': 'Perilla',
  'beard_short': 'Barba corta',
  'beard_full': 'Barba larga',
};

/// Caras (se dibujan en scene/avatar/avatar_painter.dart).
const faces = <String, String>{
  'smile': 'Sonrisa',
  'happy': 'Feliz',
  'wink': 'Guiño',
  'cool': 'Confianza',
  'surprised': 'Sorpresa',
  'sleepy': 'Sueño',
  'freckles': 'Pecas',
  'cat': 'Gato',
};

/// Pantalones y faldas; las faldas son nodos de avatar.glb.
const bottoms = <String, String>{
  'pants': 'Pantalón',
  'shorts': 'Pantalón corto',
  'skirt_flared': 'Falda con vuelo',
  'skirt_pleated': 'Falda de tablas',
  'skirt_long': 'Falda larga',
  'skirt_tutu': 'Tutú',
};

/// Estampados de camiseta.
const patterns = <String, String>{
  'plain': 'Lisa',
  'stripes': 'Rayas',
  'star': 'Estrella',
  'heart': 'Corazón',
  'rainbow': 'Arcoíris',
  'dots': 'Lunares',
  'checks': 'Cuadros',
  'bolt': 'Rayo',
  'galaxy': 'Galaxia',
  'overall': 'Overol',
  'sailor': 'Marinera',
};

const skinColors = [0xFFE0C7, 0xF6C9A0, 0xE0A878, 0xC18555, 0x97603A, 0x6B4128, 0x48291A, 0x8FD6FF, 0xB9F2A1, 0xD5B3FF, 0xFFB3D1, 0xC9CED8];
const colors = [
  0xFFFFFF,
  0xC9CED8,
  0x5B6275,
  0x23263A,
  0xFF4D5E,
  0xFF8A3D,
  0xFFD23F,
  0x8DDB4F,
  0x1FA971,
  0x2ED3C6,
  0x3AA0FF,
  0x3D5AFE,
  0x8C5BFF,
  0xD65BFF,
  0xFF6FB5,
  0x8A5A3C,
];
const hairColors = [0x1D1A22, 0x4A2C1D, 0x7A4A2A, 0xB5763A, 0xF0C75E, 0xD9532C, 0xE9E6F2, 0xFF6FB5, 0x8C5BFF, 0x3AA0FF, 0x2ED3C6, 0x8DDB4F];

/// Traje completo: al ponérselo se conservan el nombre, la piel y los rasgos.
class Skin {
  const Skin(this.id, this.label, this.look);
  final String id, label;
  final AvatarLook look;
}

const skins = <Skin>[
  Skin(
    'marinera',
    'Marinera',
    AvatarLook(
      hair: 'hair_waist',
      hairColor: 0xFF9CC4,
      pattern: 'sailor',
      shirtColor: 0xFFFFFF,
      shirtColor2: 0x1F7F8C,
      bottom: 'skirt_pleated',
      pantsColor: 0x2FA7A4,
      shoesColor: 0x6B4256,
    ),
  ),
  Skin(
    'exploradora',
    'Safari',
    AvatarLook(
      face: 'happy',
      hair: 'hair_ponytail',
      hairColor: 0x7A4A2A,
      hat: 'hat_cap',
      hatColor: 0xFF8A3D,
      glasses: 'none',
      back: 'back_backpack',
      backColor: 0x1FA971,
      pattern: 'overall',
      shirtColor: 0xFFD23F,
      shirtColor2: 0x1FA971,
      bottom: 'shorts',
      pantsColor: 0x1FA971,
      shoesColor: 0x8A5A3C,
    ),
  ),
  Skin(
    'astronauta',
    'Astronauta',
    AvatarLook(
      face: 'surprised',
      hair: 'hair_short',
      hairColor: 0x1D1A22,
      hat: 'hat_helmet',
      hatColor: 0xFFFFFF,
      glasses: 'none',
      back: 'back_jetpack',
      backColor: 0xFF4D5E,
      pattern: 'stripes',
      shirtColor: 0xFFFFFF,
      shirtColor2: 0x3AA0FF,
      pantsColor: 0xFFFFFF,
      shoesColor: 0x5B6275,
    ),
  ),
  Skin(
    'maga',
    'Magia',
    AvatarLook(
      face: 'wink',
      hair: 'hair_wavy',
      hairColor: 0x8C5BFF,
      hat: 'hat_wizard',
      hatColor: 0x3D5AFE,
      glasses: 'none',
      back: 'back_cape',
      backColor: 0x8C5BFF,
      pattern: 'galaxy',
      shirtColor: 0x23263A,
      shirtColor2: 0xD65BFF,
      bottom: 'skirt_long',
      pantsColor: 0x23263A,
      shoesColor: 0xFFD23F,
    ),
  ),
  Skin(
    'gamer',
    'Gamer',
    AvatarLook(
      face: 'cool',
      hair: 'hair_twintails',
      hairColor: 0xFF6FB5,
      hat: 'hat_headphones',
      hatColor: 0x2ED3C6,
      glasses: 'none',
      back: 'back_backpack',
      backColor: 0x23263A,
      pattern: 'bolt',
      shirtColor: 0x23263A,
      shirtColor2: 0x8DDB4F,
      bottom: 'skirt_flared',
      pantsColor: 0x5B6275,
      shoesColor: 0xFF6FB5,
    ),
  ),
  Skin(
    'pirata',
    'Pirata',
    AvatarLook(
      face: 'cool',
      hair: 'hair_braids',
      hairColor: 0xD9532C,
      hat: 'hat_pirate',
      hatColor: 0x23263A,
      glasses: 'none',
      back: 'back_cape',
      backColor: 0xFF4D5E,
      pattern: 'stripes',
      shirtColor: 0xFFFFFF,
      shirtColor2: 0xFF4D5E,
      bottom: 'shorts',
      pantsColor: 0x8A5A3C,
      shoesColor: 0x23263A,
    ),
  ),
  Skin(
    'dragon',
    'Dragón',
    AvatarLook(
      face: 'cat',
      hair: 'hair_spiky',
      hairColor: 0x1FA971,
      hat: 'none',
      glasses: 'none',
      back: 'back_dragon',
      backColor: 0x1FA971,
      pattern: 'checks',
      shirtColor: 0x8DDB4F,
      shirtColor2: 0x1FA971,
      pantsColor: 0x1FA971,
      shoesColor: 0xFFD23F,
    ),
  ),
  Skin(
    'unicornio',
    'Unicornio',
    AvatarLook(
      face: 'freckles',
      hair: 'hair_curly',
      hairColor: 0xFF6FB5,
      hat: 'hat_unicorn',
      hatColor: 0xFFFFFF,
      glasses: 'none',
      back: 'back_wings',
      backColor: 0xFFFFFF,
      pattern: 'rainbow',
      shirtColor: 0xFFFFFF,
      shirtColor2: 0xFF6FB5,
      bottom: 'skirt_tutu',
      pantsColor: 0xD5B3FF,
      shoesColor: 0xFFD23F,
    ),
  ),
  Skin(
    'rockera',
    'Rock',
    AvatarLook(
      face: 'wink',
      hair: 'hair_buns',
      hairColor: 0x3AA0FF,
      hat: 'none',
      glasses: 'glasses_star',
      glassesColor: 0xFFD23F,
      back: 'back_guitar',
      backColor: 0xFF4D5E,
      pattern: 'checks',
      shirtColor: 0xFF4D5E,
      shirtColor2: 0x23263A,
      bottom: 'skirt_pleated',
      pantsColor: 0x23263A,
      shoesColor: 0xFF4D5E,
    ),
  ),
];

/// Camiseta, segundo color, pantalón, zapatos y accesorio: combinaciones que siempre se ven bien.
const _palettes = [
  (0x2ED3C6, 0xFFD23F, 0x3D5AFE, 0xFFFFFF, 0xFF6FB5),
  (0xFF6FB5, 0xFFFFFF, 0x8C5BFF, 0xFFD23F, 0xD65BFF),
  (0xFF8A3D, 0xFFD23F, 0x8A5A3C, 0xFFFFFF, 0x1FA971),
  (0x23263A, 0x2ED3C6, 0x5B6275, 0x2ED3C6, 0xFF4D5E),
  (0x8DDB4F, 0x1FA971, 0x8A5A3C, 0xFFD23F, 0xFF8A3D),
  (0x3AA0FF, 0xFFFFFF, 0x23263A, 0xFF4D5E, 0xFFD23F),
  (0xFFFFFF, 0xFF4D5E, 0x3D5AFE, 0xFF4D5E, 0x3AA0FF),
  (0x8C5BFF, 0xFFD23F, 0x23263A, 0xD65BFF, 0x2ED3C6),
];

/// Un aspecto al azar que conserva el nombre, la piel y los rasgos de [look], con los accesorios libres y los de los packs comprados ([owned]).
AvatarLook surpriseLook(AvatarLook look, math.Random random, [Set<String> owned = const {}]) {
  T any<T>(Iterable<T> all) => all.elementAt(random.nextInt(all.length));
  // La mitad de las veces no lleva: con todo puesto a la vez se pierde la gracia.
  String maybe(Map<String, String> all) => random.nextBool() ? 'none' : any(all.keys.where((id) => canWear(id, owned)));
  final (shirt, second, pants, shoes, extra) = any(_palettes);
  return look.copyWith(
    face: any(faces.keys),
    beard: look.isMan && random.nextInt(3) == 0 ? any(beards.keys.skip(1)) : 'none',
    hair: any(look.isMan ? boyHairs : hairs.keys.skip(1)),
    hairColor: any(hairColors),
    hat: maybe(hats),
    hatColor: extra,
    glasses: maybe(glasses),
    glassesColor: extra,
    back: maybe(backs),
    backColor: extra,
    pattern: any(patterns.keys),
    shirtColor: shirt,
    shirtColor2: second,
    bottom: any(look.isMan ? const ['pants', 'shorts'] : bottoms.keys),
    pantsColor: pants,
    shoesColor: shoes,
  );
}
