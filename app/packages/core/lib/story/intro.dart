import '../geom.dart';

/// Una toma de la introducción: la cámara va de [from] a [to] mirando de [lookFrom] a [lookTo].
class IntroShot {
  const IntroShot(this.title, this.text, {required this.from, required this.to, required this.lookFrom, required this.lookTo, required this.seconds});
  final String title, text;
  final Spot from, to, lookFrom, lookTo;
  final double seconds;
}

const introShots = <IntroShot>[
  IntroShot(
    'Bienvenida a Cinderblocks',
    'Una isla de bloques en medio del mar. Aquí cada vecino tenía una casa, un color favorito y demasiada energía.',
    from: Spot(72, 58, -88),
    to: Spot(44, 38, -66),
    lookFrom: Spot(0, 0, 6),
    lookTo: Spot(-4, 0, 6),
    seconds: 8,
  ),
  IntroShot(
    'La noche del Gran Viento',
    'Una noche, el travieso Gran Viento sopló con todas sus fuerzas. Regó las 32 estrellas por la isla y apagó el Arco Arcoíris.',
    from: Spot(9, 3.2, 1.5),
    to: Spot(-6.5, 4.6, 3.5),
    lookFrom: Spot(0, 3.6, 14),
    lookTo: Spot(0, 4, 14),
    seconds: 8.5,
  ),
  IntroShot(
    'Una isla sin ganas',
    'Los vecinos se desanimaron. Ya nadie canta, nadie planta y nadie surfea.',
    from: Spot(-22, 5.4, 3.4),
    to: Spot(-29.5, 4.4, 0.4),
    lookFrom: Spot(-40, 2, -6),
    lookTo: Spot(-40, 2, -8.5),
    seconds: 7,
  ),
  IntroShot(
    'Aquí entras tú',
    'Esta parcela vacía es tuya. Construye tu casa, llénala de cosas lindas y ayuda a tus vecinos: así volverán los colores.',
    from: Spot(-46, 13, -24),
    to: Spot(-58, 9, -15),
    lookFrom: Spot(-84, 0, -2),
    lookTo: Spot(-86, 0, -1),
    seconds: 9,
  ),
  IntroShot(
    'Tu primera misión',
    'Habla con Lía, la alcaldesa de gafas rojas. Está en la plaza, junto a la fuente. Acércate a ella y usa el botón de hablar.',
    from: Spot(-1.2, 3, -14.5),
    to: Spot(-4.7, 2.1, -11),
    lookFrom: Spot(-2.4, 1.2, -4),
    lookTo: Spot(-3.4, 0.95, -5.4),
    seconds: 8,
  ),
];
