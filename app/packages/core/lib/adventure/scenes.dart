import 'dart:math' as math;

import '../geom.dart';
import '../story/intro.dart';

/// Escenas cortas de la aventura: las mismas tomas que la introducción. Lo que hace cada personaje está en adventure_stage.dart.
enum StoryScene {
  /// Tizón cubre el pueblo de ceniza.
  ataque,

  /// Malva rompe la maldición y despierta las armas.
  encanto,

  /// Suena la campana, se enciende la cúpula y vuelven los dragones.
  regreso,

  /// Pixel sale del refugio a por su patito.
  fuga,

  /// Llegan Alba, el fénix, y la princesa Stella.
  alba,

  /// Alguien hechiza a Alba, que se lleva a Stella.
  rapto,

  /// En la luna: la nana de Alba, y empieza el duelo.
  nana,

  /// Alba despierta, Stella está libre y asoma la víbora.
  estrella,

  /// La mirada alcanza a quien juega: ahora le toca a Stella.
  cambio,

  /// En el nido: Tizón recuerda quién es, y la víbora se levanta.
  tesoros,

  /// La víbora se ve en el espejo.
  espejo,

  /// La fiesta del final.
  fin,
}

const _attack = <IntroShot>[
  IntroShot(
    '¿Qué es eso?',
    'En mitad de la fiesta, una sombra enorme pasó por encima del Arco. La música se paró.',
    from: Spot(5, 2.2, -13),
    to: Spot(2.5, 2.6, -10),
    lookFrom: Spot(0, 7, 14),
    lookTo: Spot(-3, 11, 20),
    seconds: 6,
  ),
  IntroShot(
    'Tizón, el dragón de ceniza',
    'Tizón sopló y sopló. Pero de su boca no salió fuego: salió ceniza, y todo lo que tocaba perdía el color.',
    from: Spot(-11, 3, -15),
    to: Spot(-7, 4.5, -17),
    lookFrom: Spot(2, 5, 4),
    lookTo: Spot(0, 4, 2),
    seconds: 7.5,
  ),
  IntroShot(
    'Los gatitos se escondieron',
    'En la plaza se abrieron unos portales y los gatitos de colores saltaron dentro, cada uno a un mundo distinto. Nadie se hizo daño, pero el pueblo se quedó gris.',
    from: Spot(24, 22, -34),
    to: Spot(14, 17, -27),
    lookFrom: Spot(0, 2, 4),
    lookTo: Spot(-4, 2, 4),
    seconds: 7.5,
  ),
  IntroShot(
    '¡Te necesitan otra vez!',
    'Cuenta la leyenda que una espada, un escudo y una armadura pueden vencer a cualquier dragón. Están perdidos en otros mundos. Un portal se enciende: ¡entra y empieza tu aventura!',
    from: Spot(-10.5, 5.2, 2.4),
    to: Spot(-13.9, 2.5, -1.3),
    lookFrom: Spot(-17.6, 2.4, -6.4),
    lookTo: Spot(-18, 1.9, -8),
    seconds: 8.5,
  ),
];

/// Tomas de una escena. [at] = el sitio alrededor del que ocurre, para las que no son del pueblo.
/// [swapped] = se juega con Stella: se cuenta desde el otro lado.
List<IntroShot> shotsOf(StoryScene s, Spot at, {bool swapped = false}) => switch (s) {
  StoryScene.ataque => _attack,
  StoryScene.encanto => _charm(at),
  StoryScene.regreso => _toll(at),
  StoryScene.fuga => _escape(at),
  StoryScene.alba => _dawn,
  StoryScene.rapto => _snatch,
  StoryScene.nana => _lullaby(at),
  StoryScene.estrella => _rescue(at),
  StoryScene.cambio => _swap(at),
  StoryScene.tesoros => _treasures(at),
  StoryScene.espejo => _mirror(at, swapped),
  StoryScene.fin => _end(swapped),
};

/// Punto a [side] metros a la derecha, [up] arriba y [ahead] delante de [at].
Spot spotBy(Spot at, double side, double up, double ahead) {
  final s = math.sin(at.yaw), c = math.cos(at.yaw);
  return Spot(at.x + s * ahead + c * side, at.y + up, at.z + c * ahead - s * side);
}

/// Dónde se pone el personaje mientras Malva lo encanta.
Spot charmSpot(Spot at) {
  final p = spotBy(at, 0, 0.02, 3);
  return Spot(p.x, p.y, p.z, at.yaw + math.pi);
}

List<IntroShot> _charm(Spot at) => [
  IntroShot(
    'El caldero de Malva',
    'Malva echó el rocío, la risa y la sombra. El caldero hizo glup, glup, y se puso de todos los colores a la vez.',
    from: spotBy(at, 6.5, 3.4, 5.5),
    to: spotBy(at, 4.6, 2.5, 4.6),
    lookFrom: spotBy(at, 0.6, 1.4, 1),
    lookTo: spotBy(at, 0.6, 1.2, 1.2),
    seconds: 6.5,
  ),
  IntroShot(
    '¡Fuera, maldición!',
    'La sombra salió de la armadura con un chillido chiquitito y se fue corriendo. Ya no daba miedo. Ya brillaba.',
    from: spotBy(at, -3.4, 1.5, 0.8),
    to: spotBy(at, 2.6, 2, 0.4),
    lookFrom: spotBy(at, 0, 1.1, 3),
    lookTo: spotBy(at, 0, 1.2, 3),
    seconds: 7,
  ),
  IntroShot(
    'Un corazón valiente',
    '«Esta espada no hiere —dijo Malva—. Devuelve lo que te tiran. Pero solo despierta en manos de alguien que cuida de los demás.» Y despertó.',
    from: spotBy(at, 0.8, 0.7, 0.6),
    to: spotBy(at, -1.5, 1.1, 0.5),
    lookFrom: spotBy(at, 0, 1.5, 3),
    lookTo: spotBy(at, 0, 1.3, 3),
    seconds: 8,
  ),
];

/// [at] = el refugio.
List<IntroShot> _toll(Spot at) => [
  IntroShot(
    '¡Tolón, tolón, tolón!',
    'Sonó la campana y la puerta redonda rodó hasta cerrarse. Todos a salvo. Todos menos tú, que te quedaste fuera a propósito.',
    from: spotBy(at, 7.6, 2.8, 10),
    to: spotBy(at, 5.2, 2.3, 8.2),
    lookFrom: spotBy(at, 1.9, 1.9, 1),
    lookTo: spotBy(at, 1.9, 1.7, 1),
    seconds: 6.5,
  ),
  const IntroShot(
    'La Muralla Arcoíris',
    'Los siete cristales se encendieron, uno por cada color. Y sobre la plaza creció una cúpula hecha de arcoíris.',
    from: Spot(31, 12, -39),
    to: Spot(24, 15, -36),
    lookFrom: Spot(0, 4, 0),
    lookTo: Spot(0, 7, 0),
    seconds: 7,
  ),
  const IntroShot(
    'Ahí vienen',
    'Los dragoncitos de ceniza rebotarán en la cúpula. Pero Tizón sopla tan fuerte que sus bolas la atraviesan. Tu espada sabe qué hacer con ellas.',
    from: Spot(4.4, 1.5, -13.5),
    to: Spot(3, 1.7, -12.4),
    lookFrom: Spot(0, 10, 20),
    lookTo: Spot(0, 5.6, 14),
    seconds: 7.5,
  ),
];

/// [at] = el refugio.
List<IntroShot> _escape(Spot at) => [
  IntroShot(
    '¿Quién abrió la puerta?',
    'La puerta redonda rodó un poquito. Y luego otro poquito. «¡Mi patito! ¡Lo dejé en la fuente!» Era Pixel, corriendo a toda velocidad.',
    from: spotBy(at, -4.2, 1.7, 9.4),
    to: spotBy(at, -3.6, 1.6, 8.4),
    lookFrom: spotBy(at, 0, 1.2, 3),
    lookTo: spotBy(at, 2.4, 1.0, 9),
    seconds: 6,
  ),
  const IntroShot(
    '¡Cuidado, Pixel!',
    'Pixel abrazó a su patito de goma. Entonces miró hacia arriba. Tizón también lo miraba.',
    from: Spot(8.6, 1.7, 9.6),
    to: Spot(7.2, 1.3, 8.4),
    lookFrom: Spot(3, 1.3, 4.6),
    lookTo: Spot(2.4, 2.1, 4),
    seconds: 6,
  ),
];

const _dawn = <IntroShot>[
  IntroShot(
    'La última bocanada',
    'Tizón tomó todo el aire del cielo para soplar una vez más. Levantaste el escudo. Y entonces, muy arriba, se encendió una luz.',
    from: Spot(4.6, 1.4, -12.6),
    to: Spot(3.4, 1.6, -11.6),
    lookFrom: Spot(-1, 6, 10),
    lookTo: Spot(2, 9, 14),
    seconds: 7,
  ),
  IntroShot(
    'Alba, el fénix del amanecer',
    'No era una estrella: era un ave de fuego. Sus alas barrieron la ceniza de la plaza como quien sopla las velas de un pastel.',
    from: Spot(-3, 2.6, -14),
    to: Spot(-5, 3, -13),
    lookFrom: Spot(9, 9.5, 6),
    lookTo: Spot(-5, 6.4, -1),
    seconds: 7.5,
  ),
  IntroShot(
    'Tizón se marcha',
    'El dragón dio media vuelta y huyó. Pero antes, por un momento, sus ojos brillaron de color violeta. Como si otra mirada se asomara por ellos.',
    from: Spot(-2, 2.2, -12),
    to: Spot(-1, 2.6, -11),
    lookFrom: Spot(4, 9, 20),
    lookTo: Spot(12, 13, 40),
    seconds: 7.5,
  ),
  IntroShot(
    'La princesa Stella',
    'Alba plegó las alas en la plaza. De su lomo bajó de un salto una princesa con estrellas en el vestido. Lo primero que hizo fue saludarte a ti.',
    from: Spot(4.2, 1.7, -10.4),
    to: Spot(5, 1.6, -8.4),
    lookFrom: Spot(9.2, 2.2, -2.4),
    lookTo: Spot(8.2, 1.5, -3),
    seconds: 8,
  ),
];

const _snatch = <IntroShot>[
  IntroShot(
    'Se apagó la música',
    'Una sombra tapó el sol. Sobre el Arco se abrieron dos ojos violetas, enormes, y miraron a Alba sin pestañear.',
    from: Spot(2.4, 1.5, -13),
    to: Spot(1.4, 1.7, -12),
    lookFrom: Spot(0, 6, 12),
    lookTo: Spot(0, 11, 18),
    seconds: 7,
  ),
  IntroShot(
    '¡Alba, no!',
    'Alba dejó de cantar. Ya no conocía a nadie. Abrió las alas, se llenó de humo violeta y empezó a subir.',
    from: Spot(4.6, 1.5, -7.6),
    to: Spot(5, 1.3, -7),
    lookFrom: Spot(9, 2.4, -2.4),
    lookTo: Spot(9, 4, -2.4),
    seconds: 6.5,
  ),
  IntroShot(
    '¡Stella!',
    'Agarró a la princesa con sus garras y voló hacia lo más alto. «¡Búscame donde duerme la luna!», gritó Stella desde muy lejos.',
    from: Spot(0, 1.6, -11),
    to: Spot(0.6, 1.8, -10),
    lookFrom: Spot(6.4, 5, -1),
    lookTo: Spot(22, 18, 32),
    seconds: 7,
  ),
  IntroShot(
    'Una pluma tibia',
    'En la plaza solo quedó una pluma. Cuando la recogiste, tu espada brilló. Y el pueblo entero dijo lo mismo: «Vamos a traerla de vuelta».',
    from: Spot(5.6, 1.7, -5.4),
    to: Spot(4.9, 1.5, -6),
    lookFrom: Spot(2.6, 1.7, -7.7),
    lookTo: Spot(2.7, 1.25, -7.6),
    seconds: 8.5,
  ),
];

/// [at] = el corro de piedras de la luna; delante solo hay cielo.
List<IntroShot> _lullaby(Spot at) => [
  IntroShot(
    'La nana de la luna',
    'Cantaste. La primera nota tembló un poco. La segunda, no. Alba dejó de dar vueltas y ladeó la cabeza, como si intentara acordarse de algo.',
    from: spotBy(at, 2.7, 1.5, -5.6),
    to: spotBy(at, 2.0, 1.7, -5.0),
    lookFrom: spotBy(at, 0, 3, 4),
    lookTo: spotBy(at, -0.6, 4.4, 8),
    seconds: 7,
  ),
  IntroShot(
    'El humo no quiere soltarla',
    '¡Pero el hechizo apretó! Alba lanza plumas de sombra sin querer. Cada una que le devuelvas se llevará un poco de humo.',
    from: spotBy(at, -2.7, 1.3, -5.6),
    to: spotBy(at, -2.0, 1.5, -5.2),
    lookFrom: spotBy(at, 0, 5, 10),
    lookTo: spotBy(at, 0, 6, 12),
    seconds: 6.5,
  ),
];

List<IntroShot> _rescue(Spot at) => [
  IntroShot(
    '¡Buenos días, Alba!',
    'La última pluma deshizo el hechizo. Alba sacudió la cola, parpadeó y te miró como quien despierta de una siesta larguísima.',
    from: spotBy(at, 4.6, 1.8, -3.6),
    to: spotBy(at, 3.6, 1.7, -2.4),
    lookFrom: spotBy(at, 0, 3, 5),
    lookTo: spotBy(at, 0, 2, 4),
    seconds: 7,
  ),
  IntroShot(
    'La princesa baja volando',
    'Con dos aletazos, Alba subió al observatorio y bajó con Stella. «¡Sabía que vendrías! —dijo ella—. Bueno. Casi lo sabía.»',
    from: spotBy(at, -7.5, 2.6, 13),
    to: spotBy(at, -6.2, 2.2, 12),
    lookFrom: spotBy(at, 0, 6, -6),
    lookTo: spotBy(at, 0.6, 2.2, 3),
    seconds: 7.5,
  ),
  IntroShot(
    'Dos lunas violetas',
    'Entonces, por detrás del borde de la luna, salieron otras dos. No eran lunas. Eran ojos.',
    from: spotBy(at, -2.4, 1.5, -5.5),
    to: spotBy(at, -1.8, 1.6, -5.0),
    lookFrom: spotBy(at, 0, 2, 10),
    lookTo: spotBy(at, 0, 5.4, 12),
    seconds: 7,
  ),
  IntroShot(
    'La víbora que rodea montañas',
    'Era tan larga que no se le veía el final. Siseó bajito: «Nadie... juega... nunca... con Sisi». Y abrió los ojos del todo.',
    from: spotBy(at, -3.4, 1.1, -4.4),
    to: spotBy(at, -3.0, 1.2, -1.6),
    lookFrom: spotBy(at, 0, 5.4, 12),
    lookTo: spotBy(at, 0, 5.8, 12),
    seconds: 7,
  ),
];

List<IntroShot> _swap(Spot at) => [
  IntroShot(
    '¡Cuidado, Stella!',
    'No hubo tiempo de pensarlo. Un salto, los brazos abiertos... y la mirada violeta dio de lleno en quien no debía.',
    from: spotBy(at, -3.6, 1.4, 1.4),
    to: spotBy(at, -2.8, 1.5, 0.6),
    lookFrom: spotBy(at, 0, 1.3, -2.6),
    lookTo: spotBy(at, 0, 1.4, -2.8),
    seconds: 5.5,
  ),
  IntroShot(
    'Una espada al vuelo',
    'Un remolino de aros violetas se cerró y empezó a subir. Desde dentro, alguien gritó: «¡Stella! ¡Te toca!». Y le lanzó la espada. Y ella la atrapó.',
    from: spotBy(at, -4.4, 1.4, 1.8),
    to: spotBy(at, -3.4, 1.6, 0.6),
    lookFrom: spotBy(at, 0.8, 1.8, -2),
    lookTo: spotBy(at, 1, 2.8, -1.4),
    seconds: 7.5,
  ),
  IntroShot(
    'La heroína de la luna',
    'La víbora se marchó llevándose los aros. Stella se apretó la corona y miró al horizonte. «Tú viniste a buscarme. Ahora voy yo.»',
    from: spotBy(at, 2, 1, 0.4),
    to: spotBy(at, 1.3, 1.1, -0.5),
    lookFrom: spotBy(at, 0, 1.5, -3),
    lookTo: spotBy(at, 0, 1.45, -3),
    seconds: 7.5,
  ),
];

/// [at] = el nido, en lo alto de la montaña.
List<IntroShot> _treasures(Spot at) => [
  IntroShot(
    'Un osito, una mantita y un cascabel',
    'Los tres tesoros quedaron junto a Tizón. El dragón olió el osito. Y una lágrima muy gorda apagó el violeta de sus ojos.',
    from: spotBy(at, 8.6, 3.4, 14.5),
    to: spotBy(at, 7, 2.8, 13),
    lookFrom: spotBy(at, 0, 3.4, 2),
    lookTo: spotBy(at, 0, 3, 2.6),
    seconds: 7,
  ),
  IntroShot(
    'Así era él',
    'Tizón bostezó... ¡y le salió humo de colores! Así era de verdad: un dragón que pinta el cielo cuando se ríe.',
    from: spotBy(at, -6.8, 1.6, 10.6),
    to: spotBy(at, -5.6, 1.9, 9.6),
    lookFrom: spotBy(at, 0.6, 3.4, 1),
    lookTo: spotBy(at, 2.2, 6, 0),
    seconds: 6.5,
  ),
  IntroShot(
    'La montaña se mueve',
    'Pero no era la montaña. «¡Ese amigo es mío!», siseó una voz enorme. Y una cabeza se levantó por encima de las nubes.',
    from: spotBy(at, 3, 1.5, 7.4),
    to: spotBy(at, 2.2, 1.6, 6.4),
    lookFrom: spotBy(at, 0, 2, -8),
    lookTo: spotBy(at, 0, 5, -13),
    seconds: 7,
  ),
];

List<IntroShot> _mirror(Spot at, bool swapped) => [
  IntroShot(
    'Se vio a sí misma',
    'Su última mirada rebotó en el Espejo de Hielo. Y la víbora se vio por primera vez. No vio un monstruo. Vio a alguien que llevaba cien años sin jugar con nadie.',
    from: spotBy(at, 3.6, 2, 10),
    to: spotBy(at, 2.9, 1.9, 8.8),
    lookFrom: spotBy(at, 0, 3.6, -6),
    lookTo: spotBy(at, 0, 3.4, -6),
    seconds: 8,
  ),
  IntroShot(
    'Cada vez más pequeña',
    'El hechizo se le escapó en burbujas de colores. Con cada burbuja encogía un poco. Y otro poco. Y otro.',
    from: spotBy(at, -4.6, 2.4, 7.4),
    to: spotBy(at, -2.4, 1.7, 7),
    lookFrom: spotBy(at, 0, 3.4, -3),
    lookTo: spotBy(at, 0, 0.9, 3.4),
    seconds: 7,
  ),
  IntroShot(
    'Se llamaba Sisi',
    'Al final cabía en una taza. Pidió perdón muy bajito: «Hechicé a Tizón y a Alba para que nadie se fuera». Tizón le prestó su osito.',
    from: spotBy(at, 2, 1.9, 6.2),
    to: spotBy(at, 1.3, 1.6, 5.7),
    lookFrom: spotBy(at, 0, 0.8, 3.4),
    lookTo: spotBy(at, 0, 0.8, 3.4),
    seconds: 8,
  ),
  swapped
      ? IntroShot(
          '¡Libre!',
          'Los aros violetas se abrieron de golpe. Stella corrió a abrazar a quien la había cubierto en la luna. «Estamos en paz», dijo. Y se rieron hasta que les dolió la tripa.',
          from: spotBy(at, 3.6, 1.7, 8.4),
          to: spotBy(at, 2.6, 1.5, 7.6),
          lookFrom: spotBy(at, 0, 2.4, 4.6),
          lookTo: spotBy(at, 0, 1.2, 5.2),
          seconds: 8,
        )
      : IntroShot(
          'A casa',
          'Stella llegó volando con Alba. Miró a Sisi, miró a Tizón, te miró a ti. «¿Y si volvemos todos? Hay un pueblo que nos debe una fiesta.»',
          from: spotBy(at, 8.4, 2.6, 15),
          to: spotBy(at, 6.4, 2.2, 13),
          lookFrom: spotBy(at, -5, 4.6, 4),
          lookTo: spotBy(at, -2, 2.4, 4.4),
          seconds: 8,
        ),
];

List<IntroShot> _end(bool swapped) => [
  const IntroShot(
    'Todos los colores',
    'El último color volvió a Pueblo Colorín a la hora de la merienda. Nadie supo cuál era. Todos dijeron que el suyo.',
    from: Spot(30, 20, -40),
    to: Spot(20, 14, -34),
    lookFrom: Spot(0, 5, 4),
    lookTo: Spot(0, 4, 4),
    seconds: 7.5,
  ),
  const IntroShot(
    'La fiesta más grande del mundo',
    'Tizón pintó el cielo, Alba encendió las guirnaldas y Sisi ganó al escondite siete veces seguidas. Es buenísima: cabe en cualquier parte.',
    from: Spot(6, 2, -13),
    to: Spot(4.6, 2.4, -12),
    lookFrom: Spot(0, 6, 6),
    lookTo: Spot(-2, 7, 8),
    seconds: 8,
  ),
  swapped
      ? const IntroShot(
          'Dos maneras de contarlo',
          'Desde aquel día hay quien cuenta que alguien del pueblo salvó a una princesa. Y hay quien cuenta que una princesa salvó a alguien del pueblo. Las dos historias son verdad.',
          from: Spot(-0.8, 1.9, -9.6),
          to: Spot(0.2, 1.7, -10.2),
          lookFrom: Spot(5.6, 1.8, -13.4),
          lookTo: Spot(5.2, 1.7, -13.2),
          seconds: 8.5,
        )
      : const IntroShot(
          'Una amiga de la luna',
          'Stella decidió quedarse una temporada. Dice que desde el pueblo las estrellas se ven mejor. Y que las galletas de la Abuela Ámbar no tienen nada que ver.',
          from: Spot(-0.8, 1.9, -9.6),
          to: Spot(0.2, 1.7, -10.2),
          lookFrom: Spot(5.6, 1.8, -13.4),
          lookTo: Spot(5.2, 1.7, -13.2),
          seconds: 8.5,
        ),
  const IntroShot(
    'Y ahora... ¡a jugar!',
    'Los seis mundos están a salvo y los portales se quedan abiertos. Quedan gatitos, monedas y retos. Y un dragón que se muere de ganas de llevarte a volar.',
    from: Spot(-3, 1.8, -12.6),
    to: Spot(-2.4, 2.2, -10.6),
    lookFrom: Spot(-1.6, 2.4, 8),
    lookTo: Spot(-1.8, 3, 8.4),
    seconds: 8.5,
  ),
];
