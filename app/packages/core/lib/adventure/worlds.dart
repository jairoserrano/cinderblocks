import 'dart:math' as math;

import '../geom.dart';
import '../sound/steps.dart';
import 'saga.dart';

/// Rumbo de un vector en planta; 0 = +Z.
double angleOf(double dx, double dz) => math.atan2(dx, dz);

enum WorldId { arrecife, volcan, selva, cumbre, luna, nido }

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
    arrival: 'Aquí el mar canta bajito. Hace cien años se rompió aquí la Espada Arcoíris, y cada reto guarda un pedazo. Un arco señala dónde empieza cada uno. ¡Y busca a los gatitos!',
    saved: 'Los corales brillan otra vez, y en el pueblo ha vuelto parte del color.',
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
    arrival: 'Hace calorcito, como al lado de un horno. Aquí se forjó el Escudo de Brasas, y cada reto guarda un trozo. No pises la lava. Y esa cueva... ¿acaba de susurrar algo?',
    saved: 'El volcán ronronea tranquilo y otro trozo del pueblo recupera el color.',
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
    arrival: 'Aquí todo creció muchísimo. ¡O tú encogiste! Entre las flores hay una casita con forma de seta. Sale humo morado por la chimenea.',
    saved: 'La selva entera florece a la vez. En el pueblo, los jardines vuelven a oler a algo.',
    challenges: [
      ChallengeDef('Tallo de Habichuela', CourseStyle.espiral, 6.1),
      ChallengeDef('Sendero de Hojas', CourseStyle.sendero, 4.1),
      ChallengeDef('Escalera de Setas', CourseStyle.zigzag, 0.78, -1),
    ],
    scatter: [
      Scatter('flor_a', 7, 0.8, 1.7, half: 0.22, tall: 4),
      Scatter('flor_b', 7, 0.8, 1.6, half: 0.22, tall: 4),
      Scatter('flor_c', 7, 0.8, 1.7, half: 0.22, tall: 4),
      Scatter('mushroom_big', 12, 1, 2.2, tints: ['#ffffff', '#ffd9ff', '#d9f0ff', '#ffe9b0'], half: 0.4, tall: 2.2),
      Scatter('hojon', 26, 0.8, 1.7),
      Scatter('tree_teal', 9, 1.1, 1.6, half: 0.35, tall: 4),
      Scatter('bush', 16, 1, 1.8),
    ],
    top: [(1.6, 0x7DD656), (2.6, 0x5CC257), (4, 0x49B060), (99, 0x9BE45C)],
    side: [0xB0804F, 0xC4925C, 0x986A46, 0xBC8A8E],
    bounce: 0.2,
    loot: Loot(
      'Los ingredientes de Malva',
      ['el rocío de habichuela', 'la risa de hoja', 'la sombra de seta'],
      ['frasco_a', 'frasco_b', 'frasco_c'],
      '¡Los tres ingredientes!',
      'El rocío tintinea, la risa hace cosquillas y la sombra... la sombra no se está quieta. ¡Corre a llevárselos a Malva!',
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
    arrival: 'Cruje la nieve y el aire huele a menta. Aquí se guarda el Espejo de Hielo, el único que puede devolverle la mirada a la víbora. Cada reto esconde un trozo.',
    saved: 'La cumbre brilla como un diamante, y sobre el pueblo el cielo vuelve a ser azul del todo.',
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
    bounce: 0.05,
    surface: Surface.sand,
    loot: Loot(
      'El espejo de hielo',
      ['el marco', 'el cristal', 'el mango'],
      ['espejo_marco', 'espejo_cristal', 'espejo_mango'],
      '¡El Espejo de Hielo!',
      'Los trozos se pegan con un ¡crac! al revés. El espejo salta a tu escudo y se queda ahí, brillando. Ahora, si la víbora te mira... se verá a sí misma.',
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
    arrival: 'Aquí la noche es suave y todo pesa poquito: ¡salta! En lo alto del observatorio alguien agita la mano. ¡Es Stella! Y Alba da vueltas a su alrededor, envuelta en humo violeta.',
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
    weight: 0.55,
    bounce: 0.1,
    surface: Surface.sand,
    loot: Loot(
      'La nana de Alba',
      ['el principio de la nana', 'la mitad de la nana', 'el final de la nana'],
      ['nota_a', 'nota_b', 'nota_c'],
      '¡La nana entera!',
      'Es la canción con la que Alba se duerme desde que era un huevo. Ningún hechizo puede con una nana. Ve al corro de piedras, junto al observatorio, y cántala.',
    ),
    site: SiteDef('corro', math.pi / 2, 17, 1, 7.5, [
      (4.23, 0, 3.77, 5.13, 1.5, 4.67),
      (5.71, 0, 0.86, 6.61, 1.5, 1.76),
      (5.54, 0, -2.40, 6.44, 1.5, -1.50),
      (3.77, 0, -5.13, 4.67, 1.5, -4.23),
      (-5.13, 0, 3.77, -4.23, 1.5, 4.67),
      (-6.61, 0, 0.86, -5.71, 1.5, 1.76),
      (-6.44, 0, -2.40, -5.54, 1.5, -1.50),
      (-4.67, 0, -5.13, -3.77, 1.5, -4.23),
    ], Spot(0, 0, 0)),
  ),
  WorldDef(
    id: WorldId.nido,
    name: 'Nido de Tizón',
    x: 175,
    z: 190,
    radius: 28,
    seed: 67,
    route: 'Se encendió el último portal de la plaza. Detrás se oye... ¿un bostezo?',
    arrival: 'Así que aquí vive Tizón. No hay oro ni calaveras: hay juguetes viejos. Y alrededor de la montaña, una cola violeta que no se acaba nunca. Los tres retos guardan los tesoros que más quería el dragón.',
    saved: 'Las nubes se abren un poquito. Arriba, muy arriba, algo enorme acaba de moverse.',
    challenges: [
      ChallengeDef('Torre de Humo', CourseStyle.espiral, 1.5),
      ChallengeDef('Camino de Ceniza', CourseStyle.sendero, 4.6),
      ChallengeDef('Escalera de Púas', CourseStyle.zigzag, 2.7),
    ],
    scatter: [
      Scatter('pua', 13, 0.7, 1.3, half: 0.55, tall: 3.4),
      Scatter('basalto', 12, 0.7, 1.3, tints: ['#9b8fd0', '#8f84b8'], half: 0.85, tall: 1.6, high: 3),
      Scatter('crystal', 16, 0.8, 1.8, tints: ['#b45cff', '#ff8fd0', '#7f6cff'], half: 0.3, tall: 0.9),
      Scatter('mushroom', 10, 1, 1.9, tints: ['#c9b0ff']),
    ],
    top: [(1.6, 0x6F6694), (5, 0x7C719F), (9, 0x8B7BA8), (99, 0x9D8AB0)],
    side: [0x4C4670, 0x5C5480, 0x413B62, 0x6A5A86],
    bounce: 0.05,
    surface: Surface.stone,
    loot: Loot(
      'Los tesoros de Tizón',
      ['su osito', 'su mantita', 'su cascabel'],
      ['osito', 'mantita', 'cascabel'],
      '¡Los tres tesoros de Tizón!',
      'Huelen a ceniza y a siesta. Tizón no es malo: alguien le hizo olvidar quién es. Sube por el camino de la montaña hasta el nido y devuélveselos.',
    ),
    // Cajas: el borde de ramas del nido, bajito, con su entrada.
    site: SiteDef(
      'nido',
      0,
      0,
      0,
      7,
      [
        (2.4, 0, 2.3, 3.6, 0.45, 3.4),
        (3.1, 0, 0.9, 4.3, 0.45, 2.3),
        (3.2, 0, -0.9, 4.4, 0.45, 0.9),
        (2.6, 0, -2.6, 3.9, 0.45, -0.9),
        (1.1, 0, -3.9, 2.6, 0.45, -2.6),
        (-1.1, 0, -4.4, 1.1, 0.45, -3.2),
        (-2.6, 0, -3.9, -1.1, 0.45, -2.6),
        (-3.9, 0, -2.6, -2.6, 0.45, -0.9),
        (-4.4, 0, -0.9, -3.2, 0.45, 0.9),
        (-4.3, 0, 0.9, -3.1, 0.45, 2.3),
        (-3.6, 0, 2.3, -2.4, 0.45, 3.4),
      ],
      Spot(0, 0.12, 0),
      level: false,
    ),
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
  PortalDef(WorldId.nido, [WorldId.cumbre], Spot(18, 0, 4.2, -math.pi / 2), 0xB45CFF, after: SagaStep.camino),
];
