// Catálogo único: los ids de pelo/sombrero/gafas/espalda son también los nombres de nodo en public/models/accessories.glb.
import type { AvatarLook } from '../types';

export const HAIRS = {
  none: 'Sin pelo', hair_short: 'Corto', hair_bob: 'Melena', hair_long: 'Largo', hair_ponytail: 'Coleta',
  hair_buns: 'Moños', hair_curly: 'Rizado', hair_spiky: 'De punta', hair_braids: 'Trenzas',
} as const;
export const HATS = {
  none: 'Nada', hat_cap: 'Gorra', hat_beanie: 'Gorro', hat_crown: 'Corona', hat_cat: 'Orejas de gato', hat_bunny: 'Orejas de conejo',
  hat_wizard: 'Mago', hat_headphones: 'Audífonos', hat_helmet: 'Astronauta', hat_pirate: 'Pirata', hat_flowers: 'Flores', hat_unicorn: 'Unicornio',
} as const;
export const GLASSES = {
  none: 'Nada', glasses_round: 'Redondas', glasses_star: 'Estrellas', glasses_shades: 'De sol', glasses_heart: 'Corazones',
} as const;
export const BACKS = {
  none: 'Nada', back_backpack: 'Mochila', back_wings: 'Alas', back_dragon: 'Alas de dragón', back_cape: 'Capa', back_jetpack: 'Cohete', back_guitar: 'Guitarra',
} as const;
export const FACES = {
  smile: 'Sonrisa', happy: 'Feliz', wink: 'Guiño', cool: 'Confiada', surprised: 'Sorpresa', sleepy: 'Dormilona', freckles: 'Pecas', cat: 'Gatuna',
} as const;
export const PATTERNS = {
  plain: 'Lisa', stripes: 'Rayas', star: 'Estrella', heart: 'Corazón', rainbow: 'Arcoíris', dots: 'Lunares', checks: 'Cuadros', bolt: 'Rayo', galaxy: 'Galaxia', overall: 'Overol',
} as const;

export type HairId = keyof typeof HAIRS;
export type HatId = keyof typeof HATS;
export type GlassesId = keyof typeof GLASSES;
export type BackId = keyof typeof BACKS;
export type FaceId = keyof typeof FACES;
export type PatternId = keyof typeof PATTERNS;

export const SKIN_COLORS = ['#ffe0c7', '#f6c9a0', '#e0a878', '#c18555', '#97603a', '#6b4128', '#48291a', '#8fd6ff', '#b9f2a1', '#d5b3ff', '#ffb3d1', '#c9ced8'];
export const COLORS = ['#ffffff', '#c9ced8', '#5b6275', '#23263a', '#ff4d5e', '#ff8a3d', '#ffd23f', '#8ddb4f', '#1fa971', '#2ed3c6', '#3aa0ff', '#3d5afe', '#8c5bff', '#d65bff', '#ff6fb5', '#8a5a3c'];
export const HAIR_COLORS = ['#1d1a22', '#4a2c1d', '#7a4a2a', '#b5763a', '#f0c75e', '#d9532c', '#e9e6f2', '#ff6fb5', '#8c5bff', '#3aa0ff', '#2ed3c6', '#8ddb4f'];

const base: AvatarLook = {
  name: '', skinColor: '#f6c9a0', face: 'smile', hair: 'hair_long', hairColor: '#4a2c1d', hat: 'none', hatColor: '#ff6fb5',
  glasses: 'none', glassesColor: '#23263a', back: 'none', backColor: '#8c5bff', pattern: 'star', shirtColor: '#2ed3c6', shirtColor2: '#ffd23f',
  pantsColor: '#3d5afe', shoesColor: '#ffffff',
};
export const DEFAULT_LOOK: AvatarLook = base;

/** Skins completas. Al aplicarlas se conservan nombre y color de piel. */
export const SKINS: { id: string; label: string; look: Partial<AvatarLook> }[] = [
  { id: 'exploradora', label: 'Exploradora', look: { face: 'happy', hair: 'hair_ponytail', hairColor: '#7a4a2a', hat: 'hat_cap', hatColor: '#ff8a3d', glasses: 'none', back: 'back_backpack', backColor: '#1fa971', pattern: 'overall', shirtColor: '#ffd23f', shirtColor2: '#1fa971', pantsColor: '#1fa971', shoesColor: '#8a5a3c' } },
  { id: 'astronauta', label: 'Astronauta', look: { face: 'surprised', hair: 'hair_short', hairColor: '#1d1a22', hat: 'hat_helmet', hatColor: '#ffffff', glasses: 'none', back: 'back_jetpack', backColor: '#ff4d5e', pattern: 'stripes', shirtColor: '#ffffff', shirtColor2: '#3aa0ff', pantsColor: '#ffffff', shoesColor: '#5b6275' } },
  { id: 'maga', label: 'Magia', look: { face: 'wink', hair: 'hair_long', hairColor: '#8c5bff', hat: 'hat_wizard', hatColor: '#3d5afe', glasses: 'none', back: 'back_cape', backColor: '#8c5bff', pattern: 'galaxy', shirtColor: '#23263a', shirtColor2: '#d65bff', pantsColor: '#23263a', shoesColor: '#ffd23f' } },
  { id: 'gamer', label: 'Gamer', look: { face: 'cool', hair: 'hair_bob', hairColor: '#ff6fb5', hat: 'hat_headphones', hatColor: '#2ed3c6', glasses: 'none', back: 'back_backpack', backColor: '#23263a', pattern: 'bolt', shirtColor: '#23263a', shirtColor2: '#8ddb4f', pantsColor: '#5b6275', shoesColor: '#ff6fb5' } },
  { id: 'pirata', label: 'Pirata', look: { face: 'cool', hair: 'hair_braids', hairColor: '#d9532c', hat: 'hat_pirate', hatColor: '#23263a', glasses: 'none', back: 'back_cape', backColor: '#ff4d5e', pattern: 'stripes', shirtColor: '#ffffff', shirtColor2: '#ff4d5e', pantsColor: '#8a5a3c', shoesColor: '#23263a' } },
  { id: 'dragon', label: 'Dragón', look: { face: 'cat', hair: 'hair_spiky', hairColor: '#1fa971', hat: 'none', glasses: 'none', back: 'back_dragon', backColor: '#1fa971', pattern: 'checks', shirtColor: '#8ddb4f', shirtColor2: '#1fa971', pantsColor: '#1fa971', shoesColor: '#ffd23f' } },
  { id: 'unicornio', label: 'Unicornio', look: { face: 'freckles', hair: 'hair_curly', hairColor: '#ff6fb5', hat: 'hat_unicorn', hatColor: '#ffffff', glasses: 'none', back: 'back_wings', backColor: '#ffffff', pattern: 'rainbow', shirtColor: '#ffffff', shirtColor2: '#ff6fb5', pantsColor: '#d5b3ff', shoesColor: '#ffd23f' } },
  { id: 'rockera', label: 'Rock', look: { face: 'wink', hair: 'hair_buns', hairColor: '#3aa0ff', hat: 'none', glasses: 'glasses_star', glassesColor: '#ffd23f', back: 'back_guitar', backColor: '#ff4d5e', pattern: 'checks', shirtColor: '#ff4d5e', shirtColor2: '#23263a', pantsColor: '#23263a', shoesColor: '#ff4d5e' } },
];
