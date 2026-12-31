import 'script.dart';

/// Lo que dicen los vecinos en la fiesta de las estrellas, con el pueblo cubierto de ceniza y tras ganar la batalla, por id.
typedef AdventureLines = ({List<Talk> festival, List<Talk> gloom, List<Talk> victory});

const adventureLines = <String, AdventureLines>{
  'lia': (
    festival: [
      [Page('¡Las 32 estrellas, {n}! ¡Todas! He declarado este día fiesta oficial. Bueno, lo he declarado en una servilleta.')],
      [Page('Mira el cielo: ¡los arcoíris se encendieron! Eso no estaba en mis planos. Me encanta que no esté en mis planos.')],
    ],
    gloom: [
      [
        Page('Se llama Tizón. No parecía enfadado, {n}. Parecía... triste. Pero dejó todo gris.'),
        Page('Cada reto que superes en los otros mundos nos devuelve un poquito de color. El portal está aquí mismo, en la plaza.'),
      ],
      [Page('Los gatitos de colores se fueron por los portales. Uno se quedó por aquí: oigo miaus cerca de la fuente.')],
    ],
    victory: [
      [Page('¡La muralla aguantó! ¡Y tú también! Voy a poner una placa. Con tu nombre. Y con purpurina.')],
      [Page('¿Viste a esa princesa? ¡Bajó de un pájaro de fuego como quien baja del autobús!')],
    ],
  ),
  'tomas': (
    festival: [
      [Page('¡Hasta la silla paciente está bailando! ¿La ves? Bueno, la muevo yo. Pero con ritmo.')],
      [Page('Esta noche no hay clavos ni martillo. ¡Hoy se baila, {n}!')],
    ],
    gloom: [
      [Page('Pinté la puerta de rojo y salió gris. La pinté de azul y salió gris. Esto no lo arregla una brocha: lo arreglas tú.')],
      [Page('Si un reto se pone difícil, inténtalo otra vez. Los caminos de los mundos tienen buen corazón: se van poniendo más fáciles.')],
    ],
    victory: [
      [Page('El refugio pasó la prueba. Las galletas, no: se las comió Pixel antes de que sonara la campana.')],
      [Page('Cada bola que devolvías, yo daba un martillazo de alegría. Hay que arreglar una pared.')],
    ],
  ),
  'coral': (
    festival: [
      [Page('¡Brilla tanto que se puede surfear de noche! ¡Ven, baila como una ola!')],
      [Page('Treinta y dos. ¡Las contaste todas! Yo siempre me perdía en la diecinueve.')],
    ],
    gloom: [
      [Page('El Arrecife Burbuja es precioso, {n}. Si caes al agua no pasa nada: el mar te devuelve.')],
      [Page('Dicen que en el arrecife vive un gatito que hace burbujas. Le encanta jugar al escondite.')],
    ],
    victory: [
      [Page('¡Les devolviste la ceniza como el mar devuelve las botellas! ¡Fuaaa!')],
      [Page('Las plumas de ese pájaro son del color de la puesta de sol. Quiero una tabla así.')],
    ],
  ),
  'musgo': (
    festival: [
      [Page('Fascinante: las flores bailan al compás. Lo anotaré en cuanto deje de bailar yo.')],
      [Page('Según mis cálculos, la alegría de hoy se nota desde el mar. ¡Felicidades, {n}!')],
    ],
    gloom: [
      [Page('He analizado la ceniza: no quema y huele un poco a galleta. Muy raro en un dragón.')],
      [Page('Los escalones amarillos se caen al pisarlos. No te quedes a admirarlos: ¡salta!')],
    ],
    victory: [
      [Page('He contado ocho bolas devueltas y cero vecinos chamuscados. Un resultado excelente, {n}.')],
      [Page('Un fénix auténtico. ¡Auténtico! Llevo toda la vida dibujándolos con las alas al revés.')],
    ],
  ),
  'ambar': (
    festival: [
      [Page('Hacía cien años que no veía los arcoíris encendidos. Bueno, noventa y nueve. ¡Qué bonito, {n}!')],
      [Page('Baila, que las historias buenas empiezan con música.')],
    ],
    gloom: [
      [
        Page('Conozco un cuento muy viejo: el de un dragón que encendía las fiestas con su fuego de colores.'),
        Page('Un día se le apagó. Nadie le preguntó qué le pasaba. Quizá alguien debería hacerlo.'),
      ],
      [
        Page('¿Sabes por qué se rompió la Espada Arcoíris? Porque la usaron para pelear. Se hizo para proteger.'),
        Page('Un pedazo aquí, otro allá... El arrecife los guarda desde hace cien años. Contando a partir de hoy, claro.'),
      ],
      [Page('Los gatitos de colores solo siguen a quien los trata con cariño. Por eso sé que te seguirán a ti.')],
    ],
    victory: [
      [Page('Protegiste a los demás antes que a ti. Por eso la espada te hace caso, mi cielo.')],
      [Page('Un ave que nace con cada amanecer... Ese cuento sí lo sé. Pregúntale a la princesa el resto.')],
    ],
  ),
  'nube': (
    festival: [
      [Page('¡Aquí Capitán Nube! Cielo despejado, arcoíris a babor y muchísimas ganas de pastel.')],
      [Page('Desde arriba, la plaza parece una caja de lápices de colores. ¡A bailar!')],
    ],
    gloom: [
      [Page('Vi a Tizón dar vueltas sobre el mundo que toca salvar. Solo mira. No te hará nada.')],
      [Page('Consejo de piloto: mira dónde vas a caer, no dónde estás. Y respira.')],
    ],
    victory: [
      [Page('¡Maniobra perfecta, {n}! Desde la rendija del refugio te aplaudíamos con las orejas.')],
      [Page('Ese pájaro aterriza mejor que yo. No se lo digas a nadie.')],
    ],
  ),
  'pixel': (
    festival: [
      [Page('¡FIESTA! ¡Llevo tres trozos de pastel y son las... no sé qué hora es!')],
      [Page('¡Eres la leyenda del barrio, {n}! ¡Y vivo al lado!')],
    ],
    gloom: [
      [Page('Mi camiseta era verde. Creo. ¡Trae los colores, porfa!')],
      [Page('Oí un ruido en la plaza, al lado de la fuente. Hacía «miau». Yo no fui.')],
    ],
    victory: [
      [Page('Gracias por ir a buscarme. Mi patito también te da las gracias. Dice «cuac».')],
      [Page('Vale, sí, me faltaba algo. ¡Pero era MUY importante! ¡Se llama Capitán Cuac!')],
    ],
  ),
};
