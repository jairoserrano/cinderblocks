import '../geom.dart';
import 'worlds.dart';

enum KittenId { momo, gotin, cuarzo, brasita, trebol, nimbo, copo, lucero, luna, iris }

/// Cómo se hace amigo de quien lo encuentra.
enum Wish {
  /// Está asustado: basta con acercarse.
  mimo,

  /// Juega al escondite: hay que encontrarlo tres veces.
  escondite,

  /// Quiere chispas de color.
  chispas,

  /// Legendario: solo viene cuando ya tienes a todos los demás.
  legendario,
}

/// Un gatito: solo datos. Lo que hace cada poder está en [Adventure].
class Kitten {
  const Kitten(this.id, this.name, this.title, this.power, this.world, this.wish, this.hello, this.thanks);
  final KittenId id;
  final String name, title, power;

  /// null = vive en el pueblo.
  final WorldId? world;
  final Wish wish;

  /// Lo que dice al encontrarlo y al hacerse amigo.
  final String hello, thanks;
  bool get female => title.startsWith('Gata') || title.startsWith('Gatita');
}

const kittens = <Kitten>[
  Kitten(
    KittenId.momo,
    'Momo',
    'Gatita de las carreras',
    'Corres más rápido',
    null,
    Wish.mimo,
    '¿Miau? Se escondió cuando llegó la ceniza. Tiembla un poquito, pero te mira con ojos grandes.',
    '¡Prrr! Momo se sacude la ceniza y da tres vueltas a tu alrededor. ¡Quiere ir contigo!',
  ),
  Kitten(
    KittenId.gotin,
    'Gotín',
    'Gatito de las burbujas',
    'Si caes en un reto, una burbuja te salva una vez entre bandera y bandera',
    WorldId.arrecife,
    Wish.escondite,
    '¡Glu! Gotín te salpica, se ríe y sale corriendo. ¡Quiere jugar al escondite!',
    '¡Glu, glu! Me encontraste tres veces. ¡Nadie me había encontrado ni una!',
  ),
  Kitten(
    KittenId.cuarzo,
    'Cuarzo',
    'Gatita de cristal',
    'Atrae las chispas y las estrellas cercanas',
    WorldId.arrecife,
    Wish.chispas,
    'Cuarzo mira tus manos y ronronea. Le encantan las chispas de color.',
    '¡Miaaau! Las chispas dan vueltas a su alrededor como si la conocieran de siempre.',
  ),
  Kitten(
    KittenId.brasita,
    'Brasita',
    'Gatito de fuego',
    'Enciende los faroles apagados, y la lava no quema',
    WorldId.volcan,
    Wish.escondite,
    '¡Fsss! Brasita suelta una chispa por la nariz y echa a correr. ¡A que no me pillas!',
    '¡Fsss, prrr! Está calentito, como un pan recién hecho. Ya no quiere esconderse.',
  ),
  Kitten(
    KittenId.trebol,
    'Trébol',
    'Gatito de las hojas',
    'Hace crecer los brotes: te lanzan muy alto',
    WorldId.selva,
    Wish.escondite,
    'Una hoja estornuda. No era una hoja: era Trébol. ¡Y ya se escapó!',
    'Trébol te deja una flor en la mano. Es su forma de decir que sí.',
  ),
  Kitten(
    KittenId.nimbo,
    'Nimbo',
    'Gatita de las nubes',
    'Puedes saltar otra vez en el aire',
    WorldId.selva,
    Wish.chispas,
    'Nimbo flota medio dormida. Dice que solo baja de su nube por unas chispas.',
    '¡Miu! Nimbo se comió una chispa y ahora truena bajito. ¡Está feliz!',
  ),
  Kitten(
    KittenId.copo,
    'Copo',
    'Gatito de nieve',
    'Congela el agua a tu paso, y el hielo no resbala',
    WorldId.cumbre,
    Wish.escondite,
    'La nieve parpadea. ¡Era Copo! Deja un montoncito de copos y desaparece.',
    'Copo te pone las patas frías en la mejilla. ¡Brrr! Eso es un abrazo.',
  ),
  Kitten(
    KittenId.lucero,
    'Lucero',
    'Gatito de la noche',
    'Ves las chispas escondidas',
    WorldId.luna,
    Wish.chispas,
    'Lucero cuenta estrellas. Le faltan unas cuantas para llegar a cien.',
    '¡Noventa y nueve y cien! Lucero apaga la cola, la enciende, y te sigue.',
  ),
  Kitten(
    KittenId.luna,
    'Luna',
    'Gatita de luna llena',
    'Caes despacito, como una pluma',
    WorldId.luna,
    Wish.escondite,
    'Luna, la hermana de Lucero, salta y tarda muchísimo en caer. ¡Te reta a alcanzarla!',
    'Luna aterriza en tu cabeza sin hacer ruido. Desde ahí se ve todo mejor.',
  ),
  Kitten(
    KittenId.iris,
    'Iris',
    'Gata legendaria del arcoíris',
    'Salta en el aire, cae despacio y corre como el viento',
    null,
    Wish.legendario,
    'Una luz de siete colores baja del Arco. Tiene orejas. Y bigotes.',
    'Iris te había visto desde el principio. Solo esperaba a que ninguno de sus amigos faltara.',
  ),
];

Kitten kittenOf(KittenId id) => kittens[id.index];

/// Chispas que pide quien las pide.
const sparksWanted = 8;

enum KittenMode {
  /// Aún no ha aparecido.
  lejos,

  /// En su mundo, esperando o escondido.
  suelto,

  /// Es amigo y espera en tu casa.
  casa,

  /// Te acompaña.
  contigo,
}

/// Un gatito en la partida, para que la vista lo dibuje.
class KittenState {
  KittenState(this.kitten);
  final Kitten kitten;
  KittenMode mode = KittenMode.lejos;
  final pos = Pos();
  double yaw = 0;

  /// 0..1 dentro del salto actual, y cuánto sube.
  double hop = 0;
  bool moving = false;

  /// Veces que lo han encontrado jugando al escondite.
  int found = 0;

  /// Segundos que le quedan de ponerse contento; la vista suelta corazones.
  double joy = 0;

  /// Distancia al personaje.
  double distance = 1e9;
  bool get friend => mode == KittenMode.casa || mode == KittenMode.contigo;

  /// Camina a saltitos hacia (x, y, z). Devuelve true al llegar.
  bool goTo(double x, double y, double z, double speed, double dt) {
    final dx = x - pos.x, dz = z - pos.z, d = Spot(x, y, z).flatDistance(pos.x, pos.z);
    moving = d > 0.05;
    if (!moving) {
      pos.y = damp(pos.y, y, 14, dt);
      hop = 0;
      return true;
    }
    final step = speed * dt >= d ? 1.0 : speed * dt / d;
    pos.set(pos.x + dx * step, damp(pos.y, y, 10, dt), pos.z + dz * step);
    hop = (hop + dt * (1.6 + speed * 0.22)) % 1;
    final want = Spot(0, 0, 0).flatDistance(dx, dz) > 0.1 ? _heading(dx, dz) : yaw;
    yaw += angleDelta(yaw, want) * (1 - _exp(dt));
    return step >= 1;
  }

  static double _heading(double dx, double dz) => angleOf(dx, dz);
  static double _exp(double dt) => damp(1, 0, 12, dt);
}
