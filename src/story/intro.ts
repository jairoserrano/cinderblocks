// Vuelos de cámara de la introducción. dev/world-check.mjs comprueba que no atraviesen nada.
import type { IntroShot } from '../types';

export const INTRO: IntroShot[] = [
  { title: 'Bienvenida a Cinderblocks', text: 'Una isla de bloques en medio del mar. Aquí cada vecino tenía una casa, un color favorito y demasiada energía.', from: [72, 58, -88], to: [44, 38, -66], lookFrom: [0, 0, 6], lookTo: [-4, 0, 6], seconds: 8 },
  { title: 'La noche del Gran Viento', text: 'Una noche, el travieso Gran Viento sopló con todas sus fuerzas. Regó las 32 estrellas por la isla y apagó el Arco Arcoíris.', from: [9, 3.2, 1.5], to: [-6.5, 4.6, 3.5], lookFrom: [0, 3.6, 14], lookTo: [0, 4, 14], seconds: 8.5 },
  { title: 'Una isla sin ganas', text: 'Los vecinos se desanimaron. Ya nadie canta, nadie planta y nadie surfea.', from: [-22, 5.4, 3.4], to: [-29.5, 4.4, 0.4], lookFrom: [-40, 2, -6], lookTo: [-40, 2, -8.5], seconds: 7 },
  { title: 'Aquí entras tú', text: 'Esta parcela vacía es tuya. Construye tu casa, llénala de cosas lindas y ayuda a tus vecinos: así volverán los colores.', from: [-46, 13, -24], to: [-58, 9, -15], lookFrom: [-84, 0, -2], lookTo: [-86, 0, -1], seconds: 9 },
  { title: 'Tu primera misión', text: 'Habla con Lía, la alcaldesa de gafas rojas. Está en la plaza, junto a la fuente. Acércate a ella y usa la tecla E o el botón de hablar.', from: [-1.2, 3, -14.5], to: [-4.7, 2.1, -11], lookFrom: [-2.4, 1.2, -4], lookTo: [-3.4, 0.95, -5.4], seconds: 8 },
];
