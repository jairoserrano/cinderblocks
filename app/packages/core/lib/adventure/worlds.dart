import 'dart:math' as math;

import '../geom.dart';
import '../sound/steps.dart';
import 'foes.dart';
import 'saga.dart';

/// Rumbo de un vector en planta; 0 = +Z.
double angleOf(double dx, double dz) => math.atan2(dx, dz);

enum WorldId {
  arrecife,
  volcan,
  selva,
  cumbre,
  luna,
  gruta;

  /// Hasta la 0.9 la gruta era el nido de Tizón.
  static WorldId? named(Object? name) => name == 'nido' ? gruta : values.asNameMap()[name];
}

enum Difficulty {
  facil('Fácil'),
  medio('Medio'),
  dificil('Difícil');

  const Difficulty(this.label);
  final String label;
}

/// Forma del recorrido: torre en espiral, camino que rodea la costa o escalera en zigzag.
enum CourseStyle { espiral, sendero, zigzag }

/// Un reto: dónde está su puerta (rumbo desde el centro del mundo) y hacia dónde gira.
class ChallengeDef {
  const ChallengeDef(this.name, this.style, this.angle, [this.turn = 1]);
  final String name;
  final CourseStyle style;
  final double angle;
  final int turn;
}

/// Un objeto repetido al azar por el mundo.
class Scatter {
  const Scatter(this.model, this.count, this.small, this.big, {this.tints = const [], this.half = 0, this.tall = 0, this.low = 0.4, this.high = 99});
  final String model;
  final int count;
  final double small, big;
  final List<String> tints;

  /// Medio ancho y alto con los que se choca a escala 1; 0 = se atraviesa.
  final double half, tall;

  /// Alturas del suelo donde crece.
  final double low, high;
}

/// Un mundo como datos: dónde está, cómo se llama y qué tiene. El relieve está en [reliefs].
class WorldDef {
  const WorldDef({
    required this.id,
    required this.name,
    required this.x,
    required this.z,
    this.y = 0,
    required this.radius,
    required this.seed,
    required this.route,
    required this.arrival,
    required this.saved,
    required this.challenges,
    required this.scatter,
    required this.top,
    required this.side,
    required this.boss,
    required this.arena,
    this.weight = 1,
    this.bounce = 0,
    this.surface = Surface.grass,
    this.loot,
    this.site,
  });
  final WorldId id;
  final String name;

  /// Centro. [y] > 0 = flota en el cielo.
  final double x, z, y, radius;
  final int seed;

  /// Cómo se llega, qué se cuenta al llegar por primera vez y qué al salvarlo.
  final String route, arrival, saved;
  final List<ChallengeDef> challenges;
  final List<Scatter> scatter;

  /// Colores del suelo de abajo arriba, (hasta esa altura, 0xRRGGBB), y de los cortes.
  final List<(double, int)> top;
  final List<int> side;

  /// Quién manda aquí y dónde espera.
  final BossId boss;
  final ArenaDef arena;

  /// Gravedad: 1 = la del pueblo.
  final double weight;

  /// Proporción de escalones que hacen rebotar, 0..1.
  final double bounce;

  /// Cómo suena su suelo.
  final Surface surface;

  final Loot? loot;
  final SiteDef? site;

  Spot at(double angle, double r, [double up = 0]) => Spot(x + math.sin(angle) * r, y + up, z + math.cos(angle) * r, angle);
}

/// Lo que guardan los tres retos de un mundo, y lo que forman al juntarse.
class Loot {
  const Loot(this.quest, this.pieces, this.models, this.whole, this.story);

  /// Nombre de la misión, de cada pieza ("la hoja de la espada") y de su modelo.
  final String quest;
  final List<String> pieces, models;

  /// Lo que se anuncia al tener las tres.
  final String whole, story;
}

/// Un sitio especial del mundo, siempre en llano: una cueva, una casa. Mira hacia uno de los cuatro rumbos.
class SiteDef {
  const SiteDef(this.model, this.angle, this.distance, this.quarter, this.radius, this.boxes, this.mark, {this.level = true});
  final String model;
  final double angle, distance, radius;

  /// El terreno se allana para él; si no, es que el relieve ya lo tiene en cuenta.
  final bool level;

  /// Cuartos de vuelta: 0 = su frente mira a +Z, 1 = a +X, 2 = a −Z, 3 = a −X.
  final int quarter;

  /// Cajas con las que se choca, sin girar: x0, y0, z0, x1, y1, z1.
  final List<(double, double, double, double, double, double)> boxes;

  /// Lo que importa del sitio (la armadura, la bruja), sin girar.
  final Spot mark;
}

/// Donde se pelea con quien manda en un mundo: un claro redondo con seis pilares, abierto por delante y por detrás.
class ArenaDef {
  const ArenaDef(this.angle, this.distance, this.radius, {this.model, this.throne, this.yaw, this.level = true});
  final double angle, distance, radius;

  /// Lo que lo rodea y lo que hay detrás de quien manda.
  final String? model, throne;

  /// Hacia dónde está quien manda; si no se dice, hacia la costa.
  final double? yaw;
  final bool level;

  /// Rumbos de los pilares, y a qué distancia están.
  static const pillars = [0.87, 1.57, 2.27, -0.87, -1.57, -2.27], ring = 9.7;
}

/// Las paredes y el techo de la cueva de la bruja, sin girar: anillos de cajas cada vez más cerrados. La boca mira a +Z.
List<(double, double, double, double, double, double)> caveBoxes() => [
  for (var i = 0; i < 24; i++)
    if (i * math.pi / 12 case final a)
      for (final (r, half, y0, y1) in const [(14.5, 2.0, 0.0, 5.6), (13.0, 2.0, 5.4, 8.8), (10.0, 2.4, 8.4, 11.4)])
        if (y0 > 5 || i > 1 && i < 23)
          if ((math.sin(a) * r, math.cos(a) * r) case (final x, final z)) (x - half, y0, z - half, x + half, y1, z + half),
  (-8, 10.4, -8, 8, 12.4, 8),
  // El caldero.
  (-1.7, 0, -10.3, 1.7, 2.1, -6.9),
];

/// Portal de la plaza que lleva a un mundo.
class PortalDef {
  const PortalDef(this.to, this.needs, this.at, this.tint, {this.after = SagaStep.espera});
  final WorldId to;

  /// Mundos que hay que salvar antes de que se encienda.
  final List<WorldId> needs;

  /// Y hasta dónde tiene que haber llegado la historia.
  final SagaStep after;

  /// Dónde está en el pueblo; su frente mira a la plaza.
  final Spot at;
  final int tint;
}

const _coral = ['#ff6f95', '#ffa25a', '#a98bff', '#38cfc4', '#ffd95e'];

const worlds = <WorldDef>[
  WorldDef(
    id: WorldId.arrecife,
    name: 'Arrecife Burbuja',
    x: -150,
    z: 40,
    radius: 36,
    seed: 11,
    route: 'Entra en el portal turquesa de la plaza.',
    arrival: 'Aquí el mar canta bajito. Hace cien años se rompió aquí la Espada Arcoíris, y cada reto guarda un pedazo. Un arco señala dónde empieza cada uno. ¡Y ojo con la lucecita que baila en la arena!',
    saved: 'Los corales brillan otra vez, y en el pueblo ha vuelto parte del color. Pero entre las costillas de la playa algo te está mirando. Ahora ya tienes con qué plantarle cara.',
    challenges: [
      ChallengeDef('Torre de Medusas', CourseStyle.espiral, 4.35),
      ChallengeDef('Paseo de Burbujas', CourseStyle.sendero, 2.55),
      ChallengeDef('Escalera de Corales', CourseStyle.zigzag, 5.5, -1),
    ],
    scatter: [
      Scatter('coral_a', 26, 0.8, 2, tints: _coral, half: 0.28, tall: 1.5),
      Scatter('coral_b', 20, 0.8, 1.7, tints: _coral, half: 0.4, tall: 1.4),
      Scatter('anemone', 22, 0.8, 1.6, tints: ['#ff8fc0', '#8ff0e0', '#ffc46b']),
      Scatter('seaweed', 30, 0.8, 1.7),
      Scatter('shell', 8, 0.7, 1.3, tints: ['#ffd3de', '#fff0d2', '#d9ccff']),
      Scatter('palm', 7, 0.9, 1.2, half: 0.3, tall: 4),
    ],
    top: [(0.6, 0xFFE9B5), (1.6, 0xFFD9A0), (2.6, 0xFFB9C6), (99, 0x8FE6D6)],
    side: [0xF2C190, 0xF59DAE, 0xA98AE0, 0x6CC8E0],
    boss: BossId.tragamar,
    arena: ArenaDef(0.55, 20, 8.6, model: 'arena_coral'),
    bounce: 0.14,
    surface: Surface.sand,
    loot: Loot(
      'La espada partida',
      ['la empuñadura', 'la guarda', 'la hoja'],
      ['espada_puno', 'espada_guarda', 'espada_hoja'],
      '¡La Espada Arcoíris!',
      'Los tres pedazos se buscan, hacen ¡clinc! y se unen en tus manos. La espada está apagada, pero late despacito, como si se despertara.',
    ),
  ),
  WorldDef(
    id: WorldId.volcan,
    name: 'Volcán Brasa',
    x: 122,
    z: 20,
    radius: 36,
    seed: 23,
    route: 'Se encendió el portal naranja de la plaza. Llévate ganas de saltar.',
    arrival: 'Hace calorcito, como al lado de un horno. Aquí se forjó el Escudo de Brasas, y cada reto guarda un trozo. No pises la lava. Hay una cueva que susurra. Y ahí arriba... ¿eso que arde está volando?',
    saved: 'El volcán ronronea tranquilo y otro trozo del pueblo recupera el color. El ave de fuego acaba de posarse en su círculo de obsidiana. Te espera.',
    challenges: [
      ChallengeDef('Torre de Brasas', CourseStyle.espiral, 0.61),
      ChallengeDef('Paso de Obsidiana', CourseStyle.sendero, 5.12),
      ChallengeDef('Escalera de Chispas', CourseStyle.zigzag, 1.76, -1),
    ],
    scatter: [
      Scatter('basalto', 26, 0.8, 1.7, half: 0.85, tall: 1.6, high: 3),
      Scatter('arbol_brasa', 12, 0.9, 1.5, half: 0.3, tall: 3, high: 3),
      Scatter('llama', 18, 0.7, 1.4),
      Scatter('crystal', 12, 0.9, 1.9, tints: ['#ff7a3d', '#ffb03d', '#ff4f6a'], half: 0.3, tall: 0.9),
    ],
    top: [(1.6, 0x84607A), (3, 0x96687A), (8, 0x6F5070), (99, 0xA65C5C)],
    side: [0x5A3F60, 0x6E4664, 0x4B3654, 0x7E485A],
    boss: BossId.alba,
    arena: ArenaDef(0.02, 21.5, 8.6, model: 'arena_brasa'),
    bounce: 0.05,
    surface: Surface.stone,
    loot: Loot(
      'El escudo de las brasas',
      ['el aro', 'el corazón', 'la estrella'],
      ['escudo_aro', 'escudo_centro', 'escudo_estrella'],
      '¡El Escudo de Brasas!',
      'El aro se enciende, el corazón encaja y la estrella se pone en su sitio. Está calentito, como una taza de chocolate.',
    ),
    site: SiteDef('cueva', 2.7, 22, 3, 7.5, [
      (-4.4, 0, -4.4, -2.6, 5.4, 3.4),
      (2.6, 0, -4.4, 4.4, 5.4, 3.4),
      (-2.6, 0, -4.4, 2.6, 5.4, -3.2),
      (-2.6, 3.8, -3.2, 2.6, 5.4, 3.2),
      (-0.85, 0, -2.7, 0.85, 0.5, -1.1),
    ], Spot(0, 0.5, -1.9)),
  ),
  WorldDef(
    id: WorldId.selva,
    name: 'Selva Gigante',
    x: -112,
    z: 135,
    radius: 36,
    seed: 37,
    route: 'Se encendió el portal verde de la plaza. Huele a tierra mojada.',
    arrival: 'Los árboles tapan el cielo y las lianas cuelgan hasta el suelo. Todo respira. Hay caras de piedra entre los helechos, una casa abandonada con forma de seta... y alguien que se golpea el pecho, muy lejos. O no tan lejos.',
    saved: 'La selva entera florece a la vez, y en el pueblo los jardines vuelven a oler a algo. Pero en el templo se han encendido dos hogueras. El rey te ha visto.',
    challenges: [
      ChallengeDef('Torre de Lianas', CourseStyle.espiral, 6.1),
      ChallengeDef('Sendero de Hojas', CourseStyle.sendero, 4.1),
      ChallengeDef('Escalera de Setas', CourseStyle.zigzag, 0.78, -1),
    ],
    scatter: [
      Scatter('arbol_selva_a', 17, 1, 1.75, half: 0.42, tall: 6),
      Scatter('arbol_selva_b', 17, 0.9, 1.6, half: 0.42, tall: 5),
      Scatter('palma_selva', 13, 0.9, 1.5, half: 0.26, tall: 4),
      Scatter('totem', 5, 1, 1.35, half: 0.65, tall: 2.3),
      Scatter('ruina', 7, 0.8, 1.4, half: 0.6, tall: 2.4),
      Scatter('tronco_caido', 6, 0.9, 1.3, half: 0.6, tall: 0.7),
      Scatter('bambu', 10, 0.9, 1.5, half: 0.4, tall: 4),
      Scatter('monstera', 30, 0.9, 1.9),
      Scatter('helecho', 54, 0.9, 2.1),
      Scatter('hojon', 22, 0.8, 1.7),
      Scatter('flor_a', 4, 0.7, 1.1, half: 0.22, tall: 4),
      Scatter('flor_c', 4, 0.7, 1.1, half: 0.22, tall: 4),
      Scatter('mushroom_big', 7, 1, 1.8, tints: ['#ffd9ff', '#d9f0ff', '#ffe9b0'], half: 0.4, tall: 2.2),
    ],
    top: [(1.6, 0x4E9A3C), (2.6, 0x3E8A3C), (4, 0x347A40), (99, 0x6DB84A)],
    side: [0x7A5638, 0x8C6644, 0x6A4A34, 0x5C6A3C],
    boss: BossId.mandrok,
    arena: ArenaDef(1.5, 20, 8.6, throne: 'trono_mono', yaw: 1.5 + math.pi),
    bounce: 0.2,
    loot: Loot(
      'Los ingredientes de la selva',
      ['el rocío de liana', 'la risa de hoja', 'la sombra de seta'],
      ['frasco_a', 'frasco_b', 'frasco_c'],
      '¡Los tres ingredientes!',
      'El rocío tintinea, la risa hace cosquillas y la sombra... la sombra no se está quieta. En la casa abandonada hay un caldero esperándolos.',
    ),
    site: SiteDef('casa_bruja', 3.2, 21, 2, 7, [(-2.3, 0, -4.6, 2.3, 4.5, -0.7), (1.5, 0, 0.7, 3.1, 1.1, 2.3)], Spot(0, 0, 1.2)),
  ),
  WorldDef(
    id: WorldId.cumbre,
    name: 'Cumbre Cristal',
    x: 0,
    z: 150,
    radius: 36,
    seed: 41,
    route: 'Se encendió el portal blanco de la plaza. ¡Abrígate!',
    arrival: 'Cruje la nieve y el aire huele a menta. Aquí se guarda el Espejo de Hielo, el único que puede devolverle el hechizo a una bruja. Cada reto esconde un trozo. Y hay huellas en el lago. De lobo. De un lobo grandísimo.',
    saved: 'La cumbre brilla como un diamante, y sobre el pueblo el cielo vuelve a ser azul del todo. En el lago helado, unos ojos te siguen sin pestañear.',
    challenges: [
      ChallengeDef('Torre de Hielo', CourseStyle.espiral, 1.9),
      ChallengeDef('Paseo de Témpanos', CourseStyle.sendero, 5.3),
      ChallengeDef('Escalera de Carámbanos', CourseStyle.zigzag, 4.2),
    ],
    scatter: [
      Scatter('pino_nevado', 30, 0.9, 1.7, half: 0.32, tall: 3, high: 8),
      Scatter('iglu', 3, 1, 1.25, half: 1.5, tall: 1.5, high: 3),
      Scatter('muneco', 6, 0.9, 1.3, half: 0.4, tall: 1.6, high: 4),
      Scatter('crystal', 16, 0.9, 2, tints: ['#9fe4ff', '#c9c4ff', '#ffffff'], half: 0.3, tall: 0.9),
      Scatter('rock_b', 8, 0.8, 1.3, tints: ['#c6d6ee'], half: 0.4, tall: 0.7),
    ],
    top: [(1.6, 0xEAF4FF), (3, 0xDCEBFF), (8, 0xC2D6F5), (99, 0xFFFFFF)],
    side: [0x9FB8E0, 0x8AA6D6, 0xB7C9EC, 0x7C93C8],
    boss: BossId.ventisca,
    arena: ArenaDef(4.193, 16.12, 8, model: 'arena_hielo', level: false),
    bounce: 0.05,
    surface: Surface.sand,
    loot: Loot(
      'El espejo de hielo',
      ['el marco', 'el cristal', 'el mango'],
      ['espejo_marco', 'espejo_cristal', 'espejo_mango'],
      '¡El Espejo de Hielo!',
      'Los trozos se pegan con un ¡crac! al revés. El espejo salta a tu escudo y se queda ahí, brillando. Ahora, si la bruja te mira... se verá a sí misma.',
    ),
  ),
  WorldDef(
    id: WorldId.luna,
    name: 'Cielo de Luna',
    x: 80,
    z: 230,
    y: 16,
    radius: 30,
    seed: 53,
    route: 'Se encendió el portal de plata de la plaza. La pluma de Alba da saltitos en tu mano.',
    arrival: 'Aquí la noche es suave y todo pesa poquito: ¡salta! En lo alto del observatorio, dentro de unos aros verdes, alguien agita la mano. ¡Es Stella! Pero la luna... ¿la luna acaba de moverse?',
    saved: 'La luna tararea bajito, y las noches del pueblo vuelven a tener estrellas.',
    challenges: [
      ChallengeDef('Torre de Medias Lunas', CourseStyle.espiral, 0.9),
      ChallengeDef('Vía Láctea', CourseStyle.sendero, 3.95),
      ChallengeDef('Escalera de Cometas', CourseStyle.zigzag, 2.4),
    ],
    scatter: [
      Scatter('arbol_luna', 14, 0.8, 1.4, tints: ['#cfc4ff', '#ffc9ee', '#b9e6ff'], half: 0.28, tall: 3),
      Scatter('estrella_suelo', 22, 0.7, 1.5),
      Scatter('crystal', 14, 0.8, 1.9, tints: ['#ffe27a', '#c9b8ff', '#9fd0ff'], half: 0.3, tall: 0.9),
      Scatter('mushroom', 12, 1, 1.8, tints: ['#d9ccff']),
    ],
    top: [(0.9, 0x8F84D8), (1.8, 0xA99CEB), (99, 0xC7BBFA)],
    side: [0x6A5CC0, 0x5A4DAA, 0x8274D2, 0x4D4296],
    boss: BossId.sisi,
    arena: ArenaDef(math.pi / 2, 17, 6.5, level: false),
    weight: 0.55,
    bounce: 0.1,
    surface: Surface.sand,
    loot: Loot(
      'La nana de la luna',
      ['el principio de la nana', 'la mitad de la nana', 'el final de la nana'],
      ['nota_a', 'nota_b', 'nota_c'],
      '¡La nana entera!',
      'Es la canción con la que duerme Sisi, la serpiente que guarda la luna. Solo quien la cante podrá hablar con ella. Ve al corro de piedras, junto al observatorio, y cántala.',
    ),
    site: SiteDef('corro', math.pi / 2, 17, 1, 7.5, [
      (4.23, 0, 3.77, 5.13, 1.1, 4.67),
      (5.71, 0, 0.86, 6.61, 1.1, 1.76),
      (5.54, 0, -2.40, 6.44, 1.1, -1.50),
      (3.77, 0, -5.13, 4.67, 1.1, -4.23),
      (-5.13, 0, 3.77, -4.23, 1.1, 4.67),
      (-6.61, 0, 0.86, -5.71, 1.1, 1.76),
      (-6.44, 0, -2.40, -5.54, 1.1, -1.50),
      (-4.67, 0, -5.13, -3.77, 1.1, -4.23),
    ], Spot(0, 0, 0)),
  ),
  WorldDef(
    id: WorldId.gruta,
    name: 'Cueva de la Bruja',
    x: 178,
    z: 192,
    radius: 33,
    seed: 67,
    route: 'Se encendió el último portal de la plaza. Detrás se oye una risa muy vieja.',
    arrival: 'No es una montaña: es una cara. Tiene los ojos encendidos y la boca abierta, y la única entrada es la boca. Alrededor, tirados entre las espinas, hay juguetes muy viejos. Los tres retos guardan los que más falta hacen.',
    saved: 'Los juguetes ya están contigo. Dentro de la cueva, la risa se ha callado de golpe. Alguien ha olido algo que creía perdido.',
    challenges: [
      ChallengeDef('Torre de Murciélagos', CourseStyle.espiral, 1.35),
      ChallengeDef('Camino de Telarañas', CourseStyle.sendero, 5.2),
      ChallengeDef('Escalera de Púas', CourseStyle.zigzag, 2.55),
    ],
    scatter: [
      Scatter('pua', 20, 0.7, 1.4, half: 0.55, tall: 3.4),
      Scatter('basalto', 10, 0.7, 1.3, tints: ['#7a6ca8', '#6a5f94'], half: 0.85, tall: 1.6, high: 3),
      Scatter('crystal', 14, 0.8, 1.8, tints: ['#8dff5a', '#b45cff', '#5affb0'], half: 0.3, tall: 0.9),
      Scatter('mushroom', 22, 1, 2.2, tints: ['#b8ff9a', '#c9b0ff']),
    ],
    top: [(1.3, 0x4A4466), (2, 0x554C6E), (99, 0x5F5578)],
    side: [0x3A3452, 0x463E60, 0x302A46, 0x524868],
    boss: BossId.malva,
    arena: ArenaDef(0, 0, 0, yaw: 0, level: false),
    bounce: 0.05,
    surface: Surface.stone,
    loot: Loot(
      'Los juguetes perdidos',
      ['el osito', 'la mantita', 'el cascabel'],
      ['osito', 'mantita', 'cascabel'],
      '¡Los tres juguetes!',
      'En la etiqueta del osito, con letra de niña chica, pone un nombre: «Malva». La bruja también tuvo ocho años. Entra en la cueva y devuélveselos. Con cuidado.',
    ),
    site: SiteDef('guarida', 0, 0, 2, 17, [], Spot(0, 0, 0), level: false),
  ),
];

WorldDef worldOf(WorldId id) => worlds.firstWhere((w) => w.id == id);

/// Tres a cada lado de la plaza, con un hueco en medio para que pasen los caminos.
const portals = <PortalDef>[
  PortalDef(WorldId.arrecife, [], Spot(-18, 0, -8, math.pi / 2), 0x35CFD0),
  PortalDef(WorldId.volcan, [WorldId.arrecife], Spot(18, 0, -8.8, -math.pi / 2), 0xFF7A2E),
  PortalDef(WorldId.selva, [WorldId.volcan], Spot(-18, 0, -4.3, math.pi / 2), 0x6FD84A),
  PortalDef(WorldId.luna, [WorldId.selva], Spot(18, 0, -4.6, -math.pi / 2), 0xC4B6FF, after: SagaStep.luna),
  PortalDef(WorldId.cumbre, [WorldId.luna], Spot(-18, 0, 4.2, math.pi / 2), 0xBFE9FF, after: SagaStep.camino),
  PortalDef(WorldId.gruta, [WorldId.cumbre], Spot(18, 0, 4.2, -math.pi / 2), 0x8DFF5A, after: SagaStep.camino),
];
