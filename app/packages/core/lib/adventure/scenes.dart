import 'dart:math' as math;

import '../geom.dart';
import '../story/intro.dart';
import 'foes.dart';

/// Escenas cortas de la aventura: las mismas tomas que la introducción. Lo que hace cada personaje está en adventure_stage.dart.
enum StoryScene {
  /// Tizón cubre el pueblo de ceniza.
  ataque,

  /// El caldero de la casa abandonada rompe la maldición y despierta las armas.
  encanto,

  /// Entra en escena quien manda en un mundo, y cómo se rompe su hechizo.
  jefe,
  amigo,

  /// Suena la campana, se enciende la cúpula y vuelven los dragones.
  regreso,

  /// Pixel sale del refugio a por su patito.
  fuga,

  /// Tizón despierta. Llegan Alba y la princesa Stella.
  alba,

  /// La bruja se lleva a Stella.
  rapto,

  /// En la luna: la nana despierta a Sisi, y empieza el duelo.
  nana,

  /// Sisi despierta, Stella está libre y aparece la bruja.
  estrella,

  /// El hechizo alcanza a quien juega: ahora le toca a Stella.
  cambio,

  /// En la cueva: la bruja ve sus juguetes, duda... y se enfada.
  bruja,

  /// La bruja se ve en el espejo.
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
    'Tizón sopló y sopló. Pero de su boca no salió fuego: salió ceniza, y todo lo que tocaba perdía el color. Sus ojos ardían de un verde muy raro.',
    from: Spot(-11, 3, -15),
    to: Spot(-7, 4.5, -17),
    lookFrom: Spot(2, 5, 4),
    lookTo: Spot(0, 4, 2),
    seconds: 7.5,
  ),
  IntroShot(
    'Los gatitos se escondieron',
    'En la plaza se abrieron unos portales y los gatitos de colores saltaron dentro, cada uno a un mundo distinto. Nadie se hizo daño, pero el pueblo se quedó gris. Y Tizón se quedó allá arriba, dando vueltas.',
    from: Spot(24, 22, -34),
    to: Spot(14, 17, -27),
    lookFrom: Spot(0, 2, 4),
    lookTo: Spot(-4, 2, 4),
    seconds: 7.5,
  ),
  IntroShot(
    '¡Te necesitan otra vez!',
    'Cuenta la leyenda que una espada, un escudo y una armadura pueden vencer a cualquier dragón. Están perdidos en otros mundos, y en cada mundo manda alguien terrible. Un portal se enciende: ¡entra y empieza tu aventura!',
    from: Spot(-10.5, 5.2, 2.4),
    to: Spot(-13.9, 2.5, -1.3),
    lookFrom: Spot(-17.6, 2.4, -6.4),
    lookTo: Spot(-18, 1.9, -8),
    seconds: 8.5,
  ),
];

/// Tomas de una escena. [at] = el sitio alrededor del que ocurre, para las que no son del pueblo.
/// [swapped] = se juega con Stella: se cuenta desde el otro lado. [foe] = quién protagoniza la escena.
List<IntroShot> shotsOf(StoryScene s, Spot at, {bool swapped = false, Foe? foe}) => switch (s) {
  StoryScene.ataque => _attack,
  StoryScene.encanto => _charm(at),
  StoryScene.jefe => _entrance(at, foe!),
  StoryScene.amigo => _awake(at, foe!),
  StoryScene.regreso => _toll(at),
  StoryScene.fuga => _escape(at),
  StoryScene.alba => _dawn,
  StoryScene.rapto => _snatch,
  StoryScene.nana => _lullaby(at),
  StoryScene.estrella => _rescue(at),
  StoryScene.cambio => _swap(at),
  StoryScene.bruja => _toys(at),
  StoryScene.espejo => _mirror(at, swapped),
  StoryScene.fin => _end(swapped),
};

/// Punto a [side] metros a la derecha, [up] arriba y [ahead] delante de [at].
Spot spotBy(Spot at, double side, double up, double ahead) {
  final s = math.sin(at.yaw), c = math.cos(at.yaw);
  return Spot(at.x + s * ahead + c * side, at.y + up, at.z + c * ahead - s * side);
}

/// Dónde se pone el personaje mientras el caldero hace lo suyo.
Spot charmSpot(Spot at) {
  final p = spotBy(at, 0, 0.02, 3);
  return Spot(p.x, p.y, p.z, at.yaw + math.pi);
}

List<IntroShot> _charm(Spot at) => [
  IntroShot(
    'El caldero de la casa abandonada',
    'Echaste el rocío, la risa y la sombra. El caldero hizo glup, glup, y se puso de todos los colores a la vez.',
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
    'El libro pasó una página él solo: «La Espada Arcoíris no hiere: devuelve lo que te tiran. Pero solo despierta en manos de alguien que cuida de los demás». Y despertó.',
    from: spotBy(at, 0.8, 0.7, 0.6),
    to: spotBy(at, -1.5, 1.1, 0.5),
    lookFrom: spotBy(at, 0, 1.5, 3),
    lookTo: spotBy(at, 0, 1.3, 3),
    seconds: 8,
  ),
];

/// [at] = el centro de la arena; mira hacia el jefe.
List<IntroShot> _entrance(Spot at, Foe f) => [
  IntroShot(
    'Algo se mueve',
    f.enters,
    from: spotBy(at, 3.6, 0.9, -7),
    to: spotBy(at, 2.6, 1.4, -5.6),
    lookFrom: spotBy(at, 0, 1, 6),
    lookTo: spotBy(at, 0, 3.4, 8),
    seconds: 6,
  ),
  IntroShot(
    '${f.name}. ${f.title}',
    f.shows,
    from: spotBy(at, -3.4, 0.6, 0.4),
    to: spotBy(at, -1.8, 0.9, 1.6),
    lookFrom: spotBy(at, 0, 2.6, 8),
    lookTo: spotBy(at, 0, 3.4, 8),
    seconds: 7.5,
  ),
];

List<IntroShot> _awake(Spot at, Foe f) => [
  IntroShot(
    'Se rompe el hechizo',
    f.freed,
    from: spotBy(at, 4.6, 1.6, -3.4),
    to: spotBy(at, 3.6, 1.8, -2.2),
    lookFrom: spotBy(at, 0, 1.4, 4.4),
    lookTo: spotBy(at, 0, 2, 4.4),
    seconds: 7,
  ),
  IntroShot(
    '¡${f.name} está de tu parte!',
    f.thanks,
    from: spotBy(at, -4.4, 1.3, -5.6),
    to: spotBy(at, -3.4, 1.6, -4.6),
    lookFrom: spotBy(at, 0, 1.8, 2),
    lookTo: spotBy(at, 0, 2, 3),
    seconds: 7.5,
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
    'Los dragoncitos de ceniza rebotarán en la cúpula. Pero Tizón la atraviesa como si fuera de papel. Devuélvele las bolas, mira las sombras... y cuando baje a descansar, ¡a por él!',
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
    'Tizón tomó todo el aire del cielo para soplar una vez más. Levantaste el escudo. Y en vez de ceniza... le salió un hipo de humo verde.',
    from: Spot(4.6, 1.4, -14.6),
    to: Spot(3.4, 1.6, -13.6),
    lookFrom: Spot(0, 6, 6),
    lookTo: Spot(0, 7, 6),
    seconds: 7,
  ),
  IntroShot(
    'Así era él',
    'El hechizo se le escapó por la nariz, y detrás salió humo de todos los colores. ¡Así era Tizón de verdad! Un dragón que pinta el cielo cuando se ríe.',
    from: Spot(-3, 1.8, -14),
    to: Spot(-4.4, 2.4, -13),
    lookFrom: Spot(0, 3, -3),
    lookTo: Spot(0, 6, 2),
    seconds: 7.5,
  ),
  IntroShot(
    'Alguien baja del cielo',
    'Entonces se encendió una luz muy arriba. Era Alba, que volvía. Y no venía sola.',
    from: Spot(-2, 2.2, -12),
    to: Spot(-3, 2.6, -13),
    lookFrom: Spot(9, 12, 12),
    lookTo: Spot(4, 5.4, 0),
    seconds: 7,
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
    'Una nube tapó el sol. Sobre el Arco se abrieron dos ojos verdes, enormes. Y alguien se rio. Fue una risa de esas que se te meten por debajo de la puerta.',
    from: Spot(2.4, 1.5, -13),
    to: Spot(1.4, 1.7, -12),
    lookFrom: Spot(0, 6, 12),
    lookTo: Spot(0, 11, 18),
    seconds: 7.5,
  ),
  IntroShot(
    'La bruja',
    '«Qué fiesta tan bonita. Qué pena que a mí nunca me invite nadie.» Bajó montada en una escoba vieja, y con ella bajó el frío.',
    from: Spot(1.6, 1.1, -11.4),
    to: Spot(1, 1.2, -10.4),
    lookFrom: Spot(0.4, 6, 2),
    lookTo: Spot(0.4, 4.2, -3),
    seconds: 7.5,
  ),
  IntroShot(
    '¡Stella!',
    'Unos aros de humo se cerraron alrededor de la princesa y se la llevaron por los aires. «¡Búscame donde duerme la luna!», gritó Stella desde muy lejos.',
    from: Spot(0, 1.6, -11),
    to: Spot(0.6, 1.8, -10),
    lookFrom: Spot(6.4, 5, -1),
    lookTo: Spot(22, 18, 32),
    seconds: 7,
  ),
  IntroShot(
    'Una pluma tibia',
    'Alba quiso seguirlas, pero el humo la devolvió al suelo. Se arrancó una pluma y te la dio. Y el pueblo entero dijo lo mismo: «Vamos a traerla de vuelta».',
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
    'Cantaste. La primera nota tembló un poco. La segunda, no. Y entonces la luna entera... se movió.',
    from: spotBy(at, 2.7, 1.5, -5.6),
    to: spotBy(at, 2.0, 1.7, -5.0),
    lookFrom: spotBy(at, 0, 1.6, 2),
    lookTo: spotBy(at, 0, 2, 10),
    seconds: 7,
  ),
  IntroShot(
    'Sisi, la serpiente que rodea la luna',
    'No era la luna. Era ella, tan larga que no se le veía el final. Dormía ahí desde siempre, guardando los sueños. Pero abrió los ojos, y no eran los suyos: ardían de verde.',
    from: spotBy(at, -3.4, 1.1, -4.4),
    to: spotBy(at, -3.0, 1.2, -1.6),
    lookFrom: spotBy(at, 0, 4.4, 11),
    lookTo: spotBy(at, 0, 5.4, 11),
    seconds: 8,
  ),
];

List<IntroShot> _rescue(Spot at) => [
  IntroShot(
    '¡Buenos días, Sisi!',
    'El último golpe deshizo el hechizo. Sisi parpadeó, bostezó y preguntó bajito: «¿Ya esss de día?». Estaba muerta de vergüenza.',
    from: spotBy(at, 4.6, 1.8, -3.6),
    to: spotBy(at, 3.6, 1.7, -2.4),
    lookFrom: spotBy(at, 0, 3, 7),
    lookTo: spotBy(at, 0, 2.2, 5),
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
    'Se acabó la risa',
    'Las estrellas se apagaron de una en una. Y en la oscuridad, por detrás del borde de la luna, subió una sombra con sombrero.',
    from: spotBy(at, -2.4, 1.5, -5.5),
    to: spotBy(at, -1.8, 1.6, -5.0),
    lookFrom: spotBy(at, 0, 2, 9),
    lookTo: spotBy(at, 0, 4, 9),
    seconds: 7,
  ),
  IntroShot(
    'La bruja de la cueva',
    '«Qué conmovedor. Todos con amigos. Todos jugando. ¿Y a mí quién me canta una nana?» Levantó una mano llena de uñas. En la palma ardía un rayo verde.',
    from: spotBy(at, -2.2, 1.1, 0.6),
    to: spotBy(at, -1.4, 1.3, 2.2),
    lookFrom: spotBy(at, 0, 3.8, 8.4),
    lookTo: spotBy(at, 0, 4, 8.4),
    seconds: 8,
  ),
];

List<IntroShot> _swap(Spot at) => [
  IntroShot(
    '¡Cuidado, Stella!',
    'No hubo tiempo de pensarlo. Un salto, los brazos abiertos... y el rayo verde dio de lleno en quien no debía.',
    from: spotBy(at, -3.6, 1.4, 1.4),
    to: spotBy(at, -2.8, 1.5, 0.6),
    lookFrom: spotBy(at, 0, 1.3, -2.6),
    lookTo: spotBy(at, 0, 1.4, -2.8),
    seconds: 5.5,
  ),
  IntroShot(
    'Una espada al vuelo',
    'Un remolino de aros verdes se cerró y empezó a subir. Desde dentro, alguien gritó: «¡Stella! ¡Te toca!». Y le lanzó la espada. Y ella la atrapó.',
    from: spotBy(at, -4.4, 1.4, 1.8),
    to: spotBy(at, -3.4, 1.6, 0.6),
    lookFrom: spotBy(at, 0.8, 1.8, -2),
    lookTo: spotBy(at, 1, 2.8, -1.4),
    seconds: 7.5,
  ),
  IntroShot(
    'La heroína de la luna',
    'La bruja se marchó riéndose, con los aros detrás. Stella se apretó la corona y miró al horizonte. «Tú viniste a buscarme. Ahora voy yo.»',
    from: spotBy(at, 2, 1, 0.4),
    to: spotBy(at, 1.3, 1.1, -0.5),
    lookFrom: spotBy(at, 0, 1.5, -3),
    lookTo: spotBy(at, 0, 1.45, -3),
    seconds: 7.5,
  ),
];

/// [at] = el centro de la cueva; mira hacia el caldero.
List<IntroShot> _toys(Spot at) => [
  IntroShot(
    'Alguien se ríe en la oscuridad',
    'El caldero era lo único que daba luz. Detrás, muy despacio, se levantó un sombrero. Y debajo del sombrero, una sonrisa con demasiados dientes.',
    from: spotBy(at, 2.6, 0.9, -6),
    to: spotBy(at, 1.6, 1.2, -4),
    lookFrom: spotBy(at, 0, 1.6, 8),
    lookTo: spotBy(at, 0, 3, 8),
    seconds: 7.5,
  ),
  IntroShot(
    'Un osito, una mantita y un cascabel',
    'Pusiste los tres juguetes en el suelo. A la bruja se le borró la sonrisa. «¿De dónde...? Eso era mío. Eso era mío cuando todavía me esperaban para cenar.»',
    from: spotBy(at, -2.6, 0.7, -2.6),
    to: spotBy(at, -1.7, 0.9, -1.6),
    lookFrom: spotBy(at, 0, 0.6, 1.6),
    lookTo: spotBy(at, 0, 2.6, 7),
    seconds: 8,
  ),
  IntroShot(
    'Malva, la bruja de la cueva',
    'Por un momento pareció que iba a llorar. Pero le dio más miedo llorar que pelear. «¡FUERA DE MI CUEVA!» El caldero estalló y ella subió con el humo, riéndose otra vez.',
    from: spotBy(at, 1.6, 0.6, 2),
    to: spotBy(at, 1.1, 0.8, 3.2),
    lookFrom: spotBy(at, 0, 3, 8),
    lookTo: spotBy(at, 0, 4.4, 8),
    seconds: 8,
  ),
];

List<IntroShot> _mirror(Spot at, bool swapped) => [
  IntroShot(
    'Se vio a sí misma',
    'Su último hechizo rebotó en el Espejo de Hielo. Y la bruja se vio por primera vez en cien años. No vio a una bruja terrible. Vio a alguien a quien nunca invitaron a jugar.',
    from: spotBy(at, 3.6, 2, -6),
    to: spotBy(at, 2.9, 1.9, -5),
    lookFrom: spotBy(at, 0, 2.6, 5),
    lookTo: spotBy(at, 0, 2.4, 5),
    seconds: 8,
  ),
  IntroShot(
    'El último hechizo',
    'El primer hechizo que hizo en su vida se lo había hecho a ella misma: «que nadie me quiera, y así no me duele». Se rompió con un crujido chiquitito, como una galleta.',
    from: spotBy(at, -3.4, 1.4, -1.6),
    to: spotBy(at, -2.6, 1.5, -0.4),
    lookFrom: spotBy(at, 0, 1.8, 4.6),
    lookTo: spotBy(at, 0, 1.4, 4.4),
    seconds: 8,
  ),
  IntroShot(
    'Se llamaba Malva',
    'Debajo de la bruja había otra persona, con gafas redondas y el pelo hecho un nudo. «Perdón —dijo muy bajito—. Hechicé a todos para que nadie tuviera amigos si yo no tenía.» Y abrazó a su osito.',
    from: spotBy(at, 2, 1.6, 0.8),
    to: spotBy(at, 1.3, 1.5, 1.6),
    lookFrom: spotBy(at, 0, 1.2, 4.4),
    lookTo: spotBy(at, 0, 1.2, 4.4),
    seconds: 8.5,
  ),
  swapped
      ? IntroShot(
          '¡Libre!',
          'Los aros verdes se abrieron de golpe. Stella corrió a abrazar a quien la había cubierto en la luna. «Estamos en paz», dijo. Y se rieron hasta que les dolió la tripa.',
          from: spotBy(at, 3.2, 1.7, 0.4),
          to: spotBy(at, 2.4, 1.5, -0.6),
          lookFrom: spotBy(at, -1.6, 2.4, -3),
          lookTo: spotBy(at, -0.8, 1.2, -3.4),
          seconds: 8,
        )
      : IntroShot(
          'A casa',
          'Stella llegó corriendo. Miró a Malva, miró el osito, te miró a ti. «¿Y si volvemos todos? Hay un pueblo que nos debe una fiesta. Y esta vez invitamos bien.»',
          from: spotBy(at, 3.2, 1.7, 0.4),
          to: spotBy(at, 2.4, 1.5, -0.6),
          lookFrom: spotBy(at, -1.6, 1.5, -3),
          lookTo: spotBy(at, -0.8, 1.2, -3.2),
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
    'Tizón pintó el cielo, Alba encendió las guirnaldas, Mandrok tocó el tambor y Malva sirvió chocolate del caldero. Era la primera vez que la invitaban a algo. Repitió tres veces.',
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
    'Los seis mundos están a salvo y los portales se quedan abiertos. Quedan gatitos, monedas y retos. Y un dragón, un fénix, una serpiente, un pez, un mono, una loba y una escoba que se mueren de ganas de llevarte.',
    from: Spot(-3, 1.8, -12.6),
    to: Spot(-2.4, 2.2, -10.6),
    lookFrom: Spot(-1.6, 2.4, 8),
    lookTo: Spot(-1.8, 3, 8.4),
    seconds: 8.5,
  ),
];
