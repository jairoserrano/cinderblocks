// Diálogos y misiones: solo texto. {n} = nombre del personaje, {pista} = qué toca hacer ahora.

/// Una página; con opciones, cada una abre su propia rama y luego sigue la conversación.
class Page {
  const Page(this.text, [this.options = const []]);
  final String text;
  final List<(String, Talk)> options;
}

typedef Talk = List<Page>;

enum QuestId {
  inicio('Una cara nueva en la isla'),
  parcela('Tu pedacito de isla'),
  casa('Manos a la obra'),
  muebles('Una casa de verdad'),
  playa('Luces en la arena'),
  bosque('Un rincón verde'),
  cerro('Una canción para el cerro'),
  torre('Más alto que el miedo'),
  fiesta('La gran inauguración'),
  estrellas('Las 32 estrellas');

  const QuestId(this.title);
  final String title;

  static final _byName = QuestId.values.asNameMap();
  static QuestId? parse(Object? name) => _byName[name];
}

/// Conversación de los vecinos que encargan algo.
class FriendLines {
  const FriendLines({
    required this.before,
    required this.early,
    required this.offer,
    required this.already,
    required this.active,
    required this.finish,
    required this.done,
    required this.party,
    required this.after,
  });

  /// Todavía no ha hablado con Lía; aún no termina su casa.
  final List<Talk> before, early;

  /// Encargo; y lo que dice si al presentarse resulta que ya está hecho.
  final Talk offer, already;
  final List<Talk> active;
  final Talk finish;
  final List<Talk> done, party, after;
}

const friendLines = <QuestId, FriendLines>{
  QuestId.playa: FriendLines(
    before: [
      [Page('¡Hola, cara nueva! Soy Coral. Lía te está buscando en la plaza. Es la de las gafas rojas y el lápiz en la oreja.')],
      [Page('Primero pasa por la plaza, con Lía. Las olas y yo no nos vamos a ningún lado.')],
    ],
    early: [
      [Page('¡Así que tú te quedaste con la parcela del puente! Termina tu casa y vuelve. Te voy a necesitar para algo brillante.')],
      [Page('Una casa sin muebles es como una tabla sin ola: linda, pero no te lleva a ninguna parte. ¡Acaba la tuya y hablamos!')],
    ],
    offer: [
      Page('¡Ya tienes casa! Me alegro. Yo casi me mudo de la isla, ¿sabes? De noche el mar quedó tan oscuro que ya no surfeo.'),
      Page('Antes las estrellas alumbraban la orilla. El Gran Viento las tiró por todos lados.', [
        ('¿Cuántas necesitas?', [Page('Con 8 me basta para ver las olas. Las que ya juntaste también cuentan.')]),
        (
          'Cuéntame más',
          [
            Page(
              'Hay una al final del muelle, otra en la barca y otra en el islote de enfrente. Al islote se llega saltando piedras. Si te mojas, no pasa nada: el mar te devuelve.',
            ),
          ],
        ),
      ]),
      Page('¿Me ayudas? Junta 8 estrellas en total y ven a contármelo.'),
    ],
    already: [
      Page('¡Ya tienes casa! Y espera... ¿eso que brilla en tu mochila son estrellas? ¿Ocho o más?'),
      Page('Yo iba a pedirte justo eso. ¡Me ahorraste el discurso! Con esa luz hoy vuelvo a surfear.'),
      Page('Toma: una Lámpara caracola. Si te la acercas al oído, suena a mar. Ya está en Construir → Muebles.'),
    ],
    active: [
      [Page('Busca en el muelle, en la barca y en la plaza. Y mira hacia arriba: algunas se esconden sobre los techos.')],
      [Page('¿Vas por el islote? Salta de piedra en piedra. Si caes, sales a flote y con el pelo fabuloso.')],
      [Page('Necesito 8 en total. No tienen que ser de la playa: una estrella es una estrella.')],
    ],
    finish: [
      Page('¡Mira esa luz! ¡Se ven las olas, se ve la espuma, se ve... mi sándwich de ayer! Mejor eso no.'),
      Page('Ya no me mudo. Me quedo, y hoy surfeo hasta tarde. En el Arco volvió a brillar el amarillo.'),
      Page('Esto es para tu casa: una Lámpara caracola. Está en Construir → Muebles.'),
    ],
    done: [
      [Page('Anoche surfeé con luz de estrellas. Me caí tres veces. ¡Fue perfecto!')],
      [Page('¿Ya pusiste la Lámpara caracola? Queda genial junto a la cama.')],
      [Page('Si te aburres, corre hasta el final del muelle y salta. No sirve para nada. Es buenísimo.')],
    ],
    party: [
      [Page('¡Qué fiesta! Yo traje las olas. Bueno, el sonido de las olas. Bueno... traje una caracola.')],
    ],
    after: [
      [Page('El Gran Viento ahora me hace olas a pedido. Le digo "más alta" y exagera.')],
      [Page('¿Sabes qué es lo mejor de tener casa? Que siempre hay a dónde volver con los pies llenos de arena.')],
      [Page('Hoy hay buen mar. Todos los días hay buen mar, pero hoy lo digo con más ganas.')],
    ],
  ),
  QuestId.bosque: FriendLines(
    before: [
      [Page('Shhh. Este hongo está durmiendo. Tú debes de ser la persona nueva. Lía te espera en la plaza.')],
      [Page('Habla primero con Lía, en la plaza. Yo te anoto en mi libreta: "especie nueva, muy simpática".')],
    ],
    early: [
      [Page('Observo que tu casa aún no está lista. Lo sé porque me lo contó un caracol. Vuelve cuando la termines.')],
      [Page('Las casas crecen como los árboles: primero la raíz, después las hojas y al final los cojines. ¡Ánimo con la tuya!')],
    ],
    offer: [
      Page('Soy el Profe Musgo. Estudio hongos, hojas y silencios. Desde el Gran Viento, las semillas no saben dónde caer.'),
      Page('Si alguien plantara un jardín junto a su casa, las semillas lo seguirían.', [
        ('¿Qué tengo que plantar?', [Page('Tres materas con flores y una planta. Dentro o fuera de la casa, donde te guste.')]),
        ('Cuéntame más', [Page('Las flores de esta isla son curiosas. Si ven un jardín cuidado, quieren ser sus vecinas. Está en mi libreta, página 212.')]),
      ]),
      Page('Pon en tu parcela 3 materas y 1 planta. Las encuentras en Construir → Muebles.'),
    ],
    already: [
      Page('Soy el Profe Musgo. Iba a pedirte 3 materas y una planta para tu parcela, pero... un momento.'),
      Page('El caracol me dice que ya las tienes. ¡Un jardín, y sin que nadie te lo pida! Voy a necesitar otra libreta.'),
      Page('Llévate un Hongo asiento. Tranquilo todo el mundo: sentarse no lo despierta. Está en Construir → Muebles.'),
    ],
    active: [
      [Page('Recuerda: 3 materas y 1 planta en tu parcela. Las materas están en Exterior y la planta en Decoración.')],
      [Page('Mientras plantas, háblales. Yo les cuento chistes. Las rosas no se ríen, pero lo disfrutan.')],
    ],
    finish: [
      Page('¡Lo sentí! Un viento chiquito trajo olor a flores desde tu parcela. Las semillas ya saben a dónde ir.'),
      Page('Escribo: "Hoy volvió el verde del Arco". Y abajo dibujo una carita feliz. Es muy científico.'),
      Page('Te ganaste un Hongo asiento. Es blandito y no se queja. Está en Construir → Muebles.'),
    ],
    done: [
      [Page('Hoy conté cuarenta y siete setas. Una me contó a mí. Quedamos empatados.')],
      [Page('¿Cómo va tu jardín? Si una hoja se cae, no te preocupes: está explorando.')],
      [Page('Los hongos morados son excelentes trampolines. Lo descubrí sin querer. Dos veces.')],
    ],
    party: [
      [Page('Traje de regalo una piedra que parece una papa. O una papa que parece una piedra. Aún investigo.')],
    ],
    after: [
      [Page('El Gran Viento ahora reparte semillas por la mañana. Llega puntual, como un cartero despeinado.')],
      [Page('Capítulo nuevo de mi libreta: "Vecinos que florecen". Tú sales en la primera página.')],
      [Page('Shhh. Escucha. ¿Oyes? Es el bosque contento. Suena a nada, pero a una nada muy linda.')],
    ],
  ),
  QuestId.cerro: FriendLines(
    before: [
      [Page('Ven, acércate. Soy Ámbar. Las historias empiezan por el principio, y el tuyo está en la plaza, con Lía.')],
      [Page('Lía tiene algo para ti en la plaza. Después sube otra vez, que yo guardo los finales.')],
    ],
    early: [
      [Page('Desde aquí veo tu parcela. Cada casa que se levanta es una ventana más con luz. Termina la tuya y vuelve.')],
      [Page('No hay prisa. Una casa se hace como un cuento: palabra por palabra, bloque por bloque.')],
    ],
    offer: [
      Page('Ven, siéntate donde quieras. Soy la abuela Ámbar y cuento historias. Pero me falta una canción.'),
      Page('Estos cristales cantaban cuando había música en la isla. Llevan mucho tiempo callados.', [
        ('¿Cómo los despierto?', [Page('Con un piano. Ponlo en tu casa y tócalo. El sonido sube hasta aquí, ya verás.')]),
        (
          'Cuéntame del Gran Viento',
          [
            Page(
              'Todos dicen que es malo. Yo creo que nadie le ha preguntado cómo está. El que sopla tan fuerte, a veces solo quiere que alguien abra la puerta.',
            ),
          ],
        ),
      ]),
      Page('Pon un piano en tu parcela, acércate y tócalo. Yo te escucho desde el cerro.'),
    ],
    already: [
      Page('Soy la abuela Ámbar. Dime una cosa: ¿eres tú quien tocó el piano? ¡Los cristales no paran de tararear!'),
      Page('Iba a pedirte una canción y ya me la habías regalado. Así empiezan las mejores amistades.'),
      Page('Guarda esta Bola de cristal. No dice el futuro, pero lo ilumina bonito. Está en Construir → Muebles.'),
    ],
    active: [
      [Page('El piano está en Construir → Muebles, en Sala. Ponlo en tu parcela y tócalo con el botón de interactuar.')],
      [Page('No hace falta tocar perfecto. Los cristales prefieren las canciones con un poquito de error.')],
    ],
    finish: [
      Page('¿Oíste eso? Tocaste allá abajo y aquí arriba los cristales cantaron. ¡Uno hasta hizo la segunda voz!'),
      Page('Volvió el morado del Arco. Y a mí me volvieron las ganas de contar historias. Empezaré por la tuya.'),
      Page('Toma, una Bola de cristal. No dice el futuro, pero lo ilumina bonito. Está en Construir → Muebles.'),
    ],
    done: [
      [Page('Los cristales aprendieron tu canción. La cantan al revés, pero con mucho cariño.')],
      [Page('¿Has subido hasta la cima? Desde el banco se ve toda la isla. También tu casa.')],
      [
        Page('¿Quieres un cuento cortito?', [
          ('¡Sí!', [Page('Había una vez una nube que quería ser piedra. Se quedó quieta tanto tiempo que le salió una torre encima. Fin.')]),
          ('Ahora no', [Page('Está bien. Los cuentos saben esperar.')]),
        ]),
      ],
    ],
    party: [
      [Page('Mira hacia el puente. ¿Sientes esa brisa suave? Es él. El Gran Viento vino a tu fiesta. Solo quería que lo invitaran.')],
    ],
    after: [
      [Page('El Gran Viento vive ahora entre los cristales. De noche les pide que canten bajito. Es muy educado.')],
      [Page('Ya sé cómo termina tu historia: no termina. Solo cambia de página.')],
      [Page('Una casa no es donde guardas tus cosas. Es donde alguien nota si llegas tarde a cenar.')],
    ],
  ),
  QuestId.torre: FriendLines(
    before: [
      [Page('¡Alto ahí! Ah, eres tú. Capitán Nube, a la orden. La alcaldesa Lía te espera en la plaza. ¡Cambio!')],
      [Page('Primero la plaza, con Lía. Es una orden. Bueno, una sugerencia. ¡Cambio y fuera!')],
    ],
    early: [
      [Page('Todo piloto necesita una base. Termina tu casa y tendrás la tuya. ¡Cambio!')],
      [Page('¿Tu casa ya tiene cama? Ningún piloto despega sin dormir bien. Termínala y vuelve, ¡cambio!')],
    ],
    offer: [
      Page('Capitán Nube, el mejor piloto de la isla. Te cuento un secreto si prometes no reírte.'),
      Page('Me dan miedo las alturas. Mucho. Ese día el Gran Viento me subió a la torre y bajé abrazado a un poste.', [
        ('No me río', [Page('Gracias. No estoy llorando. Es que se me empañó el casco.')]),
        ('Me río un poquito', [Page('Je. Bueno, sí. Fue bastante gracioso. El poste también se rio.')]),
      ]),
      Page('Si alguien sube y me demuestra que se puede, yo lo intento. Llega hasta la primera bandera de la torre, el punto de control 1.'),
    ],
    already: [
      Page('Capitán Nube, a la orden. Te vi en la torre. ¡Llegaste hasta la bandera! ¡Y sin abrazar ningún poste!'),
      Page('A mí me dan miedo las alturas, ¿sabes? Quería pedirte que me mostraras que se puede. Y ya lo hiciste.'),
      Page('Te mereces una Cama de nube. Vuela a medio metro del suelo: mi altura favorita. Está en Construir → Muebles.'),
    ],
    active: [
      [Page('Salta por las plataformas de colores hasta la primera bandera. Corre un poco antes de cada salto. ¡Cambio!')],
      [Page('Si te caes, no pasa nada. Yo me caigo de la silla todos los días. ¡Cambio!')],
    ],
    finish: [
      Page('¡Llegaste a la bandera! ¡Lo vi con un solo ojo, porque el otro me lo tapé! ¡Fue increíble!'),
      Page('Ayer subí un escalón. Hoy voy por el segundo. Y mira el Arco: volvió el azul, el color del cielo.'),
      Page('Te mereces una Cama de nube. Vuela a medio metro del suelo: mi altura favorita. Está en Construir → Muebles.'),
    ],
    done: [
      [Page('Ya subí tres escalones. Desde ahí arriba todo se ve pequeño. Bueno, todo se ve igual, pero yo me veo más alto.')],
      [Page('En la cima hay un trofeo. Dicen que brilla. ¿Me cuentas cómo es? Con detalles, pero sin decir "alto".')],
      [Page('Consejo de piloto: mira la plataforma, no el agua. Consejo de amigo: respira. ¡Cambio!')],
    ],
    party: [
      [Page('¡Atención, torre de control! ¡Subí a la baranda del puente! ¡Medio metro! ¡Nuevo récord mundial!')],
    ],
    after: [
      [Page('El Gran Viento se ofreció a llevarme a volar. Le dije que sí. Mañana. O pasado. ¡Pero le dije que sí!')],
      [Page('Ayer llegué a la primera plataforma. Grité un poco. Los vecinos pensaron que era la sirena. ¡Cambio!')],
      [Page('Desde tu casa se ve la torre y desde la torre se ve tu casa. Eso me da valor. ¡Cambio y abrazo!')],
    ],
  ),
};

abstract final class LiaLines {
  static const intro = <Page>[
    Page('¡Por fin! Tú eres {n}, ¿verdad? Soy Lía, alcaldesa y arquitecta. Te esperaba. Y también buscaba mi lápiz.', [
      ('Lo tienes en la oreja', [Page('¡Aquí estaba! Contigo ya empezó a mejorar el día.')]),
      ('¿Qué le pasó a la isla?', [Page('Pasó el Gran Viento. Sopló una noche entera y no se disculpó con nadie.')]),
    ]),
    Page('El viento se llevó las 32 estrellas y apagó el Arco Arcoíris. Desde entonces los vecinos andan sin ganas de nada.'),
    Page('Pero descubrí algo: el Arco no se enciende con cables. Se enciende cuando alguien tiene un hogar y vecinos que lo quieren.'),
    Page('Por eso te guardé una parcela vacía. Construye tu casa, ayuda a los vecinos y los colores volverán uno por uno.'),
    Page('Tu parcela está al oeste: cruza el pueblo y luego el puente de madera. ¡Sigue la flecha! Yo estaré aquí si me necesitas.'),
  ];

  /// Recordatorio según la misión actual; sin misión, [free].
  static const remind = <QuestId, String>{
    QuestId.parcela: '¿Todavía por aquí? Tu parcela te espera: cruza el pueblo y el puente de madera.',
    QuestId.casa: 'Abre Construir con la tecla B o con su botón. Pon 30 bloques en tu parcela o elige una casa ya diseñada en Construir → Casas.',
    QuestId.muebles: 'Tu casa quedó preciosa. Ahora faltan los muebles. Don Tomás, el carpintero del pueblo, es el que más sabe de eso.',
    QuestId.playa: 'Coral, en la playa, necesita estrellas. Con 8 en total la haces feliz.',
    QuestId.bosque: 'El Profe Musgo, en el bosque, sueña con un jardín en tu parcela: 3 materas y 1 planta.',
    QuestId.cerro: 'La abuela Ámbar, en el cerro, quiere música. Pon un piano en tu casa y tócalo.',
    QuestId.torre: 'El Capitán Nube está al pie de la torre. Necesita ver a alguien valiente llegar a la primera bandera.',
    QuestId.fiesta: '¿Yo? No sé nada de ninguna sorpresa. Nada. Tú solo... vuelve a tu parcela, ¿sí?',
    QuestId.estrellas: 'La isla ya brilla. Si quieres más aventura, busca las 32 estrellas. Dicen que hay un trofeo.',
  };
  static const free = '¡Lo hiciste todo! Ahora la isla es tuya para construir lo que imagines. Yo voy tomando apuntes.';
  static const hello = [
    '¡Hola, {n}! Estoy midiendo la plaza. Sigue midiendo lo mismo que ayer.',
    '¡Qué bueno verte! ¿Cómo va todo?',
    '¡Justo a tiempo! Iba a hablar sola otra vez.',
  ];
  static const helloAfter = [
    '¡Llegó mi persona favorita! No se lo digas a los otros.',
    '¡Hola, {n}! Mira el Arco. Los siete colores. A veces vengo solo para verlo.',
    'Ya perdí otro lápiz. Eso significa que todo volvió a la normalidad.',
  ];
  static const wind = <Page>[
    Page('Llegó una noche, sin avisar. Sopló las estrellas, los techos y hasta mi bigote falso. No preguntes por el bigote.'),
    Page('La abuela Ámbar dice que no es malo, que solo está solo. Yo digo que podría aprender a tocar la puerta.'),
  ];
  static const windAfter = <Page>[Page('Resulta que el Gran Viento solo quería compañía. Ahora viene los martes y mueve las cometas. ¡Y toca la puerta!')];
  static const tips = <Talk>[
    [Page('Haz primero el piso, luego las paredes y deja un hueco de dos bloques para la puerta. ¡Las puertas son importantes! Me ha pasado.')],
    [Page('Mezcla dos o tres materiales. Madera con piedra nunca falla. Y pon ventanas: la luz es gratis.')],
    [Page('Si te equivocas, hay un botón para deshacer. Ojalá los puentes de verdad lo tuvieran.')],
    [Page('Las escaleras también sirven de techo. Es el truco más viejo del oficio.')],
  ];
  static const bye = <Page>[Page('¡Eso me alegra! Vuelve cuando quieras. Mi oficina es la plaza entera.')];
  static const party = <Page>[
    Page('¡SORPRESA! Bienvenida oficial a tu hogar, {n}. ¡Mira el Arco: volvieron los siete colores!'),
    Page('Tú pusiste los bloques, pero también nos juntaste a nosotros. Eso no se puede construir con planos.'),
  ];
  static const askNow = '¿Qué hago ahora?', askWind = 'Cuéntame del Gran Viento', askTip = 'Dame un consejo para construir', askBye = 'Solo pasaba a saludar';
}

/// Don Tomás, el carpintero.
abstract final class TomasLines {
  static const before = <Talk>[
    [Page('¡Buenas! Don Tomás, carpintero. ¿Ya hablaste con Lía? Está en la plaza. Sin permiso de Lía no muevo ni un clavo.')],
    [Page('Pasa primero por la plaza y habla con Lía. Yo mientras lijo esta silla. Es una silla muy paciente.')],
  ];
  static const early = <Talk>[
    [Page('¿Muebles sin casa? Se te van a mojar. Construye primero en tu parcela y luego hablamos de sillones.')],
    [Page('Cuando tengas paredes, ven a verme. Un sofá en medio del pasto solo le gusta a las vacas. Y no tenemos vacas.')],
  ];
  static const offer = <Page>[
    Page('¡Vi tu casa desde aquí! Buenas paredes. Pero ahora mismo suena a eco. Eco, eco. ¿Ves? Le faltan muebles.'),
    Page('Una casa de verdad necesita puerta, cama y una luz. Y al menos tres muebles diferentes para que se sienta tuya.', [
      ('¿Dónde los consigo?', [Page('Abre Construir y busca Muebles. Todo sale de mi taller. Invita la casa. ¡Tu casa!')]),
      ('¿Qué luz me sirve?', [Page('Lámpara de pie, lámpara de mesa o chimenea. La que más te guste. La chimenea además sirve para mirarla y no hacer nada.')]),
      ('¿Me cuentas un chiste?', [Page('¿Qué le dijo la mesa a la silla? "Contigo sí me siento bien". Lo inventé yo. Se nota, ¿verdad?')]),
    ]),
    Page('Entonces: puerta, cama, luz y 3 muebles más. Cuando los pongas en tu parcela, lo sabré. Tengo olfato para la madera.'),
  ];
  static const finish = <Page>[
    Page('¡Ya me contaron! Puerta, cama, luz y muebles bonitos. Eso ya no es una caja con techo: ¡es un hogar!'),
    Page('Sentí un calorcito y miré el Arco: ¡se encendió el naranja! Ahora ve a conocer a los demás vecinos. Te van a querer.'),
  ];
  static const active = <Talk>[
    [Page('¡Vas muy bien! {pista} Todo está en Construir → Muebles.')],
    [Page('Mide dos veces y coloca una. Y si queda chueco, dices que es moderno. {pista}')],
  ];
  static const done = <Talk>[
    [Page('¿Cómo están mis muebles? Si una silla cruje, no está rota: está conversando.')],
    [Page('¿Sabes por qué el ropero es tan tranquilo? Porque se lo guarda todo.')],
    [Page('Puedes cambiar los muebles de lugar cuando quieras. Yo muevo mi sofá cada lunes. El sofá ya se marea.')],
  ];
  static const party = <Talk>[
    [Page('¡Qué orgullo de casa! Traje un regalo, pero es una mesa y no pasó por el puente. Te la debo.')],
  ];
  static const after = <Talk>[
    [Page('El Gran Viento me pidió una silla. ¡Una silla! Le hice una mecedora. No para de moverse, claro.')],
    [Page('Con tanto vecino contento tengo más pedidos que nunca. Dormí en una cama de exhibición. Excelente cama.')],
    [Page('Las mejores casas nunca se terminan. Siempre cabe una repisa más.')],
  ];
}

/// Pixel no encarga nada: comenta la misión en curso.
abstract final class PixelLines {
  static const before = <Talk>[
    [Page('¡Hola, hola, hola! ¿Eres la persona nueva? ¡Somos vecinos! Ve con Lía a la plaza y luego vuelves y me cuentas TODO.')],
    [Page('¿Ya hablaste con Lía? ¿Y ahora? ¿Y ahora? Está en la plaza. ¿Y ahora?')],
  ];
  static const parcela = <Talk>[
    [Page('¡Tu parcela está cruzando el puente! Mide 32 pasos de lado. Los conté. Bueno, conté hasta 32 y me aburrí.')],
  ];
  static const casa = <Talk>[
    [Page('¿Vas a hacer un castillo? ¿Una nave? ¿Un castillo-nave? Con la tecla B o el botón Construir empiezas. ¡Haz un castillo-nave!')],
    [Page('Truco: si no sabes por dónde empezar, en Construir → Casas hay casas listas. Después les cambias lo que quieras.')],
  ];
  static const muebles = <Talk>[
    [Page('Pon una cama y te acuestas. Pon una chimenea y la prendes. Pon otra cama. ¡Yo pondría siete camas!')],
    [Page('Don Tomás hace los muebles y también los chistes. Los muebles le salen mejor.')],
  ];
  static const vecinos = <Talk>[
    [Page('Coral está en la playa, Musgo en el bosque, Ámbar en el cerro y el Capitán en la torre. ¡Ve en el orden que quieras!')],
    [Page('¿Sabías que el Capitán Nube se marea subiendo un banquito? Pero no se lo digas. Es súper valiente en el suelo.')],
    [Page('¡Te echo una carrera por el puente! En sus marcas, listos... ay, me dio hambre.')],
  ];
  static const fiesta = <Talk>[
    [Page('No te puedo contar nada de la sorpr... ¡de nada! ¡No hay nada en tu parcela! ¡Ve a ver la nada!')],
  ];
  static const party = <Talk>[
    [Page('¡SORPRESA! ¿Te sorprendiste? ¡Casi lo cuento ONCE veces! ¡Baila conmigo!')],
  ];
  static const after = <Talk>[
    [Page('Le enseñé al Gran Viento a jugar al escondite. Se esconde fatal: siempre se le oye respirar.')],
    [Page('¿Ya tienes todas las estrellas? Yo encontré una. Era una galleta. Pero con forma de estrella.')],
    [Page('¡Construye algo raro hoy! Un hongo gigante. Un pato de oro. ¡Un pato gigante de oro!')],
  ];
}
