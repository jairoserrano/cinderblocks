import '../events.dart' show Cue;

/// Quién manda en cada sitio: Tizón en el pueblo y uno distinto en cada mundo.
enum BossId { tizon, tragamar, alba, mandrok, sisi, ventisca, malva }

/// Cómo se mueve quien pelea.
enum Style {
  /// Planea alrededor de la arena.
  vuela,

  /// Se esconde bajo el suelo y sale por otro lado.
  asoma,

  /// Camina, salta y embiste.
  pisa,
}

/// Lo que sabe hacer. Todo avisa antes de llegar.
enum Move {
  /// Una bola que se devuelve con la espada.
  bola,

  /// Tres bolas a la vez.
  abanico,

  /// Un golpe en el suelo: la onda se salta.
  onda,

  /// Cruza la arena a toda velocidad: hay que apartarse.
  embestida,

  /// Cosas que caen donde hay una sombra.
  lluvia,

  /// Se mete bajo el suelo y sale justo donde uno está.
  emboscada,
}

/// Cómo se monta en alguien: por el aire o por el suelo, a qué velocidad y dónde se va sentado.
class Saddle {
  const Saddle({required this.speed, this.fly = true, this.high = 90, required this.up, this.ahead = 0, this.view = 11, this.leap = 0, required this.power});
  final bool fly;

  /// Metros por segundo; en el suelo, cuántas veces más deprisa que andando.
  final double speed;

  /// Altura máxima sobre el suelo o el mar.
  final double high;

  /// Del centro de la montura al asiento, y lo lejos que se pone la cámara.
  final double up, ahead, view;

  /// Saltos de más en el aire.
  final int leap;

  /// Lo que se cuenta en el menú.
  final String power;
}

/// Un jefe como datos: sus números, sus trucos y lo que se dice de él.
class Foe {
  const Foe(
    this.id,
    this.name,
    this.title, {
    required this.health,
    required this.style,
    required this.moves,
    this.escort = false,
    this.radius = 8,
    this.height = 0,
    this.low = 0,
    this.reach = 3.6,
    this.speed = 8,
    this.fury = 11,
    this.kind = Cue.roar,
    required this.saddle,
    required this.waits,
    required this.dare,
    required this.enters,
    required this.shows,
    required this.start,
    required this.mid,
    required this.last,
    required this.rest,
    required this.freed,
    required this.thanks,
    required this.chat,
  });
  final BossId id;
  final String name, title;

  /// Puntos de salud.
  final int health;
  final Style style;

  /// Sus trucos con la salud alta, a medias y baja. Cada tres se cansa; furioso, aguanta más.
  final List<List<Move>> moves;

  /// A mitad de batalla se escapa un vecino del refugio.
  final bool escort;

  /// Desde dónde ataca, y a qué altura queda cuando se cansa.
  final double radius, height, low;

  /// Hasta dónde lo alcanza la espada.
  final double reach;

  /// Velocidad de sus bolas al principio y al final.
  final double speed, fury;

  /// Cómo se queja.
  final Cue kind;
  final Saddle saddle;

  /// Antes de poder retarlo, al retarlo, las dos tomas de su entrada, y en cada momento de la batalla.
  final String waits, dare, enters, shows, start, mid, last, rest;

  /// Al vencerlo, lo que dice después y lo que cuenta siendo amigo.
  final String freed, thanks, chat;

  static Foe of(BossId id) => foes[id.index];
}

/// En el orden de [BossId].
const foes = <Foe>[
  Foe(
    BossId.tizon,
    'Tizón',
    'El dragón de ceniza',
    health: 480,
    style: Style.vuela,
    escort: true,
    radius: 17,
    height: 7.2,
    reach: 4.4,
    speed: 8.6,
    fury: 11.5,
    moves: [
      [Move.bola, Move.bola, Move.lluvia],
      [Move.abanico, Move.lluvia, Move.bola],
      [Move.abanico, Move.embestida, Move.lluvia],
    ],
    saddle: Saddle(speed: 15, up: 0.63, ahead: -0.5, power: 'Vuela altísimo y pinta el cielo'),
    waits: '',
    dare: '',
    enters: '',
    shows: '',
    start: '¡Devuélvele las bolas con la espada! Y cuando se canse, ¡corre a golpearlo!',
    mid: '¡Tizón está furioso! ¡Mira las sombras del suelo!',
    last: '¡Ya casi no puede más! ¡Aguanta!',
    rest: 'Respira hondo... ¡Tú puedes! Tizón también recuperó un poco de aire.',
    freed: '',
    thanks: '',
    chat: 'Tizón agacha el cuello hasta el suelo. ¡Quiere que te subas!',
  ),
  Foe(
    BossId.tragamar,
    'Tragamar',
    'El pez del abismo',
    health: 260,
    style: Style.asoma,
    radius: 8.6,
    height: 3.2,
    low: 1.1,
    reach: 4,
    speed: 7.4,
    fury: 9.6,
    kind: Cue.gulp,
    moves: [
      [Move.bola, Move.bola, Move.emboscada],
      [Move.bola, Move.emboscada, Move.abanico],
      [Move.emboscada, Move.abanico, Move.emboscada],
    ],
    saddle: Saddle(speed: 13, high: 5, up: 1.15, ahead: -0.4, view: 9, power: 'Nada por el mar, por la arena y un poquito por el aire'),
    waits: 'Bajo la arena se mueve una lucecita. Va y viene, despacio, como si pescara. Sin una espada, mejor no acercarse: faltan los tres retos.',
    dare: 'La lucecita se para justo delante de ti. Debajo hay algo enorme. Y tiene muchísimos dientes. ¿Le plantas cara?',
    enters: 'La arena tembló. Una lucecita verde salió despacio, bailando, como si dijera «ven, ven».',
    shows: 'La luz no era una luz: era el anzuelo. Detrás venía una boca donde cabe una barca. En sus ojos arde un hechizo verde.',
    start: '¡Devuélvele las bolas! Si se esconde, ¡no te quedes en la mancha!',
    mid: '¡Tragamar está rabioso! ¡Muévete!',
    last: '¡Le quedan pocas fuerzas! ¡No pares!',
    rest: 'Respira hondo... Tragamar también se dio un baño. ¡Otra vez!',
    freed: 'Un humo verde se le escapó entre los dientes, ¡puf!, y sus ojos se volvieron redondos y mansos. Alguien lo había hechizado.',
    thanks: 'Tragamar infló los mofletes y te salpicó de pies a cabeza. En el idioma de los peces del abismo, eso es un abrazo.',
    chat: 'Tragamar enciende y apaga su lucecita. ¡Quiere salir a nadar contigo!',
  ),
  Foe(
    BossId.alba,
    'Alba',
    'El fénix del amanecer',
    health: 340,
    style: Style.vuela,
    radius: 13,
    height: 5,
    reach: 4.2,
    speed: 8,
    fury: 10.6,
    kind: Cue.cry,
    moves: [
      [Move.bola, Move.lluvia, Move.bola],
      [Move.embestida, Move.bola, Move.lluvia],
      [Move.abanico, Move.embestida, Move.lluvia],
    ],
    saddle: Saddle(speed: 17, up: 0.4, ahead: -0.35, power: 'La más rápida del cielo'),
    waits: 'Un ave de fuego enorme da vueltas sobre la lava. Ni te mira. Primero harán falta los tres retos y el Escudo de Brasas.',
    dare: 'El ave de fuego baja y clava las garras en la piedra. Sus ojos arden de un verde que no es suyo. ¿Le plantas cara?',
    enters: 'El volcán contuvo la respiración. Del cráter salió una llamarada... y la llamarada abrió las alas.',
    shows: 'Es más vieja que las montañas. Cuentan que renace de sus cenizas. Hoy no reconoce a nadie: alguien le robó la memoria.',
    start: '¡Devuélvele las plumas de fuego! ¡Y ojo con las sombras del suelo!',
    mid: '¡Alba baja en picado! ¡Apártate de su camino!',
    last: '¡Ya casi recuerda quién es! ¡Sigue!',
    rest: 'Respira hondo... Alba no quiere hacerte daño. ¡Otra vez!',
    freed: 'El verde se apagó en sus ojos y debajo había oro. Alba sacudió las alas y miró alrededor, como quien despierta de una siesta larguísima.',
    thanks: 'Agachó la cabeza hasta tocar la tuya. En su lomo hay una silla pequeñita, con estrellas bordadas. ¿De quién será?',
    chat: 'Alba esponja las plumas y baja un ala como si fuera una escalera.',
  ),
  Foe(
    BossId.mandrok,
    'Mandrok',
    'El rey mono de la selva',
    health: 400,
    style: Style.pisa,
    radius: 7.6,
    reach: 4,
    speed: 8.4,
    fury: 11,
    kind: Cue.howl,
    moves: [
      [Move.onda, Move.bola, Move.embestida],
      [Move.onda, Move.abanico, Move.embestida],
      [Move.lluvia, Move.onda, Move.embestida],
    ],
    saddle: Saddle(speed: 1.7, fly: false, up: 1.75, ahead: -0.35, view: 9, leap: 1, power: 'Corre a zancadas y salta dos veces'),
    waits: 'En el trono de piedra hay una sombra enorme. Respira. Los pájaros se callaron todos a la vez. Todavía no: primero, los tres retos.',
    dare: 'Dos ojos naranjas se abren en lo alto del templo. Mandrok se golpea el pecho y tiembla toda la selva. ¿Le plantas cara?',
    enters: 'Se callaron los pájaros. Se callaron las ranas. En lo alto del templo, algo muy grande se puso de pie.',
    shows: 'Colmillos como espadas y una cara pintada de guerra. Desde que un humo verde entró en la selva, el rey mono no deja pasar a nadie.',
    start: '¡Salta la onda cuando golpee el suelo! Cuando se canse, ¡a por él!',
    mid: '¡Mandrok ruge más fuerte! ¡Apártate cuando embista!',
    last: '¡El rey se tambalea! ¡Un poco más!',
    rest: 'Respira hondo... Mandrok se rasca un hombro y espera. ¡Otra vez!',
    freed: 'Bostezó, y con el bostezo se fue el humo verde. Sin él, su cara no daba tanto miedo. Bueno: un poquito menos.',
    thanks: 'El rey mono te puso su corona de hojas. Te quedaba enorme. Toda la selva aplaudió con las hojas.',
    chat: 'Mandrok pone la mano en el suelo, como un escalón, y señala sus hombros.',
  ),
  Foe(
    BossId.sisi,
    'Sisi',
    'La serpiente que rodea la luna',
    health: 460,
    style: Style.asoma,
    radius: 11,
    height: 4.8,
    low: 1.5,
    reach: 4.4,
    speed: 8.6,
    fury: 11.4,
    kind: Cue.hiss,
    moves: [
      [Move.bola, Move.emboscada, Move.bola],
      [Move.abanico, Move.onda, Move.emboscada],
      [Move.abanico, Move.emboscada, Move.onda],
    ],
    saddle: Saddle(speed: 14, up: 1.1, ahead: -0.9, view: 12, power: 'Serpentea por el cielo como una cometa larguísima'),
    waits: '',
    dare: '',
    enters: '',
    shows: '',
    start: '¡No la mires a los ojos! Devuélvele la mirada con la espada.',
    mid: '¡Se esconde bajo la luna! ¡No te quedes en la mancha!',
    last: '¡El hechizo se está rompiendo! ¡Sigue!',
    rest: 'Respira hondo... ¡Stella te anima desde la torre! ¡Otra vez!',
    freed: '',
    thanks: '',
    chat: '«Sssube, sssube —dice Sisi, y se aplana todo lo que puede—. Prometo no hacer nudos.»',
  ),
  Foe(
    BossId.ventisca,
    'Ventisca',
    'La loba de hielo',
    health: 500,
    style: Style.pisa,
    radius: 8,
    reach: 4,
    speed: 9,
    fury: 12,
    kind: Cue.howl,
    moves: [
      [Move.embestida, Move.bola, Move.embestida],
      [Move.lluvia, Move.embestida, Move.onda],
      [Move.embestida, Move.abanico, Move.lluvia],
    ],
    saddle: Saddle(speed: 2, fly: false, up: 1.5, ahead: -0.3, view: 9, power: 'Galopa como el viento y congela el mar bajo sus patas'),
    waits: 'Hay huellas en el lago helado. Cada una es más grande que tú. A lo lejos se oye un aullido. Todavía no: primero, los tres retos.',
    dare: 'La niebla se abre y aparece ella, sin hacer ruido. Tiene el lomo lleno de carámbanos. Gruñe bajito. ¿Le plantas cara?',
    enters: 'Un aullido bajó de la cumbre. La niebla se puso a girar, y en la niebla se encendieron dos ojos.',
    shows: 'Tiene cuchillos de hielo en el lomo y una cicatriz vieja. Guardaba la montaña para que nadie se perdiera. Ahora no deja salir a nadie.',
    start: '¡Es rapidísima! Cuando baje la cabeza, ¡apártate!',
    mid: '¡Ventisca llama a la tormenta! ¡Mira las sombras!',
    last: '¡Se le derrite el hechizo! ¡Aguanta!',
    rest: 'Respira hondo... Ventisca da vueltas y espera. ¡Otra vez!',
    freed: 'Aulló una última vez, y el aullido se llevó el humo verde. La tormenta paró de golpe. Empezó a nevar flojito.',
    thanks: 'Te olió una mano. Luego la otra. Y te dio un lametón tan frío que se te congeló la risa.',
    chat: 'Ventisca se tumba en la nieve y espera a que subas. Mueve la cola, pero no quiere que lo cuentes.',
  ),
  Foe(
    BossId.malva,
    'Malva',
    'La bruja de la cueva',
    health: 600,
    style: Style.vuela,
    radius: 8.2,
    height: 5.4,
    low: 2.4,
    reach: 3.8,
    speed: 9,
    fury: 12,
    kind: Cue.cackle,
    moves: [
      [Move.bola, Move.lluvia, Move.bola],
      [Move.abanico, Move.embestida, Move.lluvia],
      [Move.onda, Move.abanico, Move.embestida],
    ],
    saddle: Saddle(speed: 16, up: 0.12, ahead: -0.1, view: 8, power: 'La escoba de Malva: gira en un palmo'),
    waits: 'Alguien se ríe en lo hondo de la cueva. Es una risa muy vieja. «Vuelve cuando tengas algo que me interese», dice la oscuridad.',
    dare: '',
    enters: '',
    shows: '',
    start: '¡Devuélvele los hechizos! Cuando baje de la escoba, ¡a por ella!',
    mid: '¡Malva se ríe! ¡Ahora vuela contra ti!',
    last: '¡Su magia parpadea! ¡Es el momento!',
    rest: 'Respira hondo... La bruja también se bebió algo del caldero. ¡Otra vez!',
    freed: '',
    thanks: '',
    chat: '«¿Una vuelta en la escoba? Es viejita, pero corre que se las pela. Agárrate el sombrero.»',
  ),
];
