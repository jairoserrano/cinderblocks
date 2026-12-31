// Vecinos de la isla: datos puros (aspecto, sitio y carácter). Los diálogos están en src/story/script.ts.
import type { AvatarLook, EmoteId } from '../types';

export type NpcId = 'lia' | 'tomas' | 'coral' | 'musgo' | 'ambar' | 'nube' | 'pixel';
export interface Npc {
  id: NpcId;
  name: string;
  role: string;
  /** Sitio habitual; yaw en grados (0 = mira a +Z). */
  x: number; z: number; yaw: number;
  /** Sitio en la fiesta de inauguración, en el borde de la parcela y fuera de LOT. */
  party: { x: number; z: number };
  /** Gestos que hace de vez en cuando mientras espera. */
  idle: EmoteId[];
  /** Saludo al ver llegar al jugador. */
  hello: EmoteId;
  look: AvatarLook;
}

export const NPCS: Npc[] = [
  {
    id: 'lia', name: 'Lía', role: 'Alcaldesa y arquitecta', x: -3.7, z: -5.4, yaw: 205, party: { x: -67.6, z: -6.6 }, idle: ['wave', 'spin'], hello: 'wave',
    look: { name: 'Lía', skinColor: '#c18555', face: 'happy', hair: 'hair_bob', hairColor: '#1d1a22', hat: 'none', hatColor: '#ffd23f', glasses: 'glasses_round', glassesColor: '#ff4d5e', back: 'back_backpack', backColor: '#ffd23f', pattern: 'overall', shirtColor: '#ffffff', shirtColor2: '#3aa0ff', pantsColor: '#3aa0ff', shoesColor: '#ff4d5e' },
  },
  {
    id: 'tomas', name: 'Don Tomás', role: 'Carpintero', x: -37.4, z: -9.2, yaw: 20, party: { x: -67.6, z: -9.4 }, idle: ['jump', 'wave'], hello: 'wave',
    look: { name: 'Don Tomás', skinColor: '#e0a878', face: 'wink', hair: 'hair_short', hairColor: '#e9e6f2', hat: 'hat_beanie', hatColor: '#d9532c', glasses: 'none', glassesColor: '#23263a', back: 'none', backColor: '#8a5a3c', pattern: 'checks', shirtColor: '#ff4d5e', shirtColor2: '#23263a', pantsColor: '#8a5a3c', shoesColor: '#4a2c1d' },
  },
  {
    id: 'coral', name: 'Coral', role: 'Surfista de Playa Sol', x: -3.4, z: -36.4, yaw: -12, party: { x: -67.6, z: 2.8 }, idle: ['dance', 'spin'], hello: 'jump',
    look: { name: 'Coral', skinColor: '#97603a', face: 'cool', hair: 'hair_long', hairColor: '#2ed3c6', hat: 'hat_flowers', hatColor: '#ff6fb5', glasses: 'none', glassesColor: '#ff8a3d', back: 'none', backColor: '#ff8a3d', pattern: 'stripes', shirtColor: '#ff8a3d', shirtColor2: '#ffe0c7', pantsColor: '#2ed3c6', shoesColor: '#ffd23f' },
  },
  {
    id: 'musgo', name: 'Profe Musgo', role: 'Naturalista del bosque', x: 37.2, z: -8.4, yaw: -60, party: { x: -67.6, z: 5.6 }, idle: ['jump', 'wave'], hello: 'wave',
    look: { name: 'Profe Musgo', skinColor: '#f6c9a0', face: 'freckles', hair: 'hair_curly', hairColor: '#d9532c', hat: 'none', hatColor: '#1fa971', glasses: 'glasses_round', glassesColor: '#23263a', back: 'back_backpack', backColor: '#8a5a3c', pattern: 'dots', shirtColor: '#1fa971', shirtColor2: '#b9f2a1', pantsColor: '#8a5a3c', shoesColor: '#1fa971' },
  },
  {
    id: 'ambar', name: 'Abuela Ámbar', role: 'Contadora de historias', x: -3.6, z: 31.4, yaw: 165, party: { x: -67.6, z: 8.4 }, idle: ['wave'], hello: 'wave',
    look: { name: 'Abuela Ámbar', skinColor: '#6b4128', face: 'smile', hair: 'hair_buns', hairColor: '#e9e6f2', hat: 'none', hatColor: '#ffd23f', glasses: 'glasses_heart', glassesColor: '#ff8a3d', back: 'back_cape', backColor: '#8c5bff', pattern: 'star', shirtColor: '#8c5bff', shirtColor2: '#ffd23f', pantsColor: '#5b6275', shoesColor: '#ff8a3d' },
  },
  {
    id: 'nube', name: 'Capitán Nube', role: 'Piloto (casi siempre en tierra)', x: 25.2, z: 27.2, yaw: 215, party: { x: -67.6, z: 11.2 }, idle: ['spin', 'jump'], hello: 'wave',
    look: { name: 'Capitán Nube', skinColor: '#ffe0c7', face: 'surprised', hair: 'hair_short', hairColor: '#b5763a', hat: 'hat_helmet', hatColor: '#ffffff', glasses: 'none', glassesColor: '#23263a', back: 'back_jetpack', backColor: '#3d5afe', pattern: 'stripes', shirtColor: '#ffffff', shirtColor2: '#3aa0ff', pantsColor: '#3d5afe', shoesColor: '#ff4d5e' },
  },
  {
    id: 'pixel', name: 'Pixel', role: 'Tu vecino de al lado', x: -52, z: 1.6, yaw: 115, party: { x: -67.6, z: -12.2 }, idle: ['dance', 'jump', 'spin'], hello: 'jump',
    look: { name: 'Pixel', skinColor: '#c18555', face: 'cat', hair: 'hair_spiky', hairColor: '#8ddb4f', hat: 'hat_headphones', hatColor: '#ff6fb5', glasses: 'none', glassesColor: '#ffd23f', back: 'none', backColor: '#ff8a3d', pattern: 'bolt', shirtColor: '#8c5bff', shirtColor2: '#ffd23f', pantsColor: '#23263a', shoesColor: '#8ddb4f' },
  },
];
export const NPC_BY_ID = new Map(NPCS.map(n => [n.id as string, n]));
