// Catálogo de construcción. El orden de BLOCKS define el código guardado: añadir siempre al final.

/** Parcela: suelo plano a y=0. Una celda (x,y,z) ocupa [x,x+1]×[y,y+1]×[z,z+1]. */
export const LOT = { x0: -102, z0: -18, x1: -70, z1: 14, y: 0 } as const;
/** Puente entre el pueblo y la parcela, tablero a y=0. */
export const BRIDGE = { x0: -70, x1: -54, z0: -4, z1: 0 } as const;
/** Límites absolutos de la cuadrícula (x1, y1, z1 excluidos). */
export const GRID = { x0: -104, y0: -2, z0: -72, x1: 72, y1: 30, z1: 72 } as const;
export const MAX_BLOCKS = 12000;
export const MAX_FURNITURE = 250;

export type BlockShape = 'cube' | 'slab' | 'stairs';
export type BlockCategory = 'natural' | 'casa' | 'color' | 'especial';
export interface BlockDef { id: string; label: string; cat: BlockCategory; shape: BlockShape; glass?: boolean; glow?: boolean }
const b = <T extends string>(id: T, label: string, cat: BlockCategory, o: Partial<BlockDef> = {}) => ({ id, label, cat, shape: 'cube' as BlockShape, ...o });
export const BLOCKS = [
  b('grass', 'Pasto', 'natural'), b('dirt', 'Tierra', 'natural'), b('stone', 'Piedra', 'natural'), b('sand', 'Arena', 'natural'), b('log', 'Tronco', 'natural'),
  b('leaves', 'Hojas', 'natural'), b('snow', 'Nieve', 'natural'), b('water_ice', 'Hielo', 'natural', { glass: true }),
  b('planks', 'Madera clara', 'casa'), b('planks_dark', 'Madera oscura', 'casa'), b('brick', 'Ladrillo', 'casa'), b('cobble', 'Adoquín', 'casa'), b('marble', 'Mármol', 'casa'),
  b('tiles', 'Baldosa', 'casa'), b('glass', 'Vidrio', 'casa', { glass: true }), b('roof_red', 'Teja roja', 'casa'), b('roof_blue', 'Teja azul', 'casa'),
  b('white', 'Blanco', 'color'), b('black', 'Negro', 'color'), b('red', 'Rojo', 'color'), b('orange', 'Naranja', 'color'), b('yellow', 'Amarillo', 'color'), b('green', 'Verde', 'color'),
  b('cyan', 'Turquesa', 'color'), b('blue', 'Azul', 'color'), b('purple', 'Morado', 'color'), b('pink', 'Rosa', 'color'),
  b('lamp', 'Luz cálida', 'especial', { glow: true }), b('crystal', 'Cristal', 'especial', { glass: true, glow: true }), b('rainbow', 'Arcoíris', 'especial'), b('gold', 'Oro', 'especial'), b('cloud', 'Nube', 'especial'),
  b('planks_slab', 'Losa de madera', 'casa', { shape: 'slab' }), b('stone_slab', 'Losa de piedra', 'casa', { shape: 'slab' }),
  b('planks_stairs', 'Escalera de madera', 'casa', { shape: 'stairs' }), b('stone_stairs', 'Escalera de piedra', 'casa', { shape: 'stairs' }),
  b('roof_red_stairs', 'Techo rojo inclinado', 'casa', { shape: 'stairs' }), b('roof_blue_stairs', 'Techo azul inclinado', 'casa', { shape: 'stairs' }),
];
export type BlockId = (typeof BLOCKS)[number]['id'];
export const blockCode = (id: string) => BLOCKS.findIndex(d => d.id === id);
export const BLOCK_CATS: Record<BlockCategory, string> = { natural: 'Naturaleza', casa: 'Casa', color: 'Colores', especial: 'Especiales' };

export type FurnitureCategory = 'sala' | 'dormitorio' | 'cocina' | 'bano' | 'deco' | 'exterior';
/** sit/lie: el personaje se acomoda; toggle: enciende o apaga; door: abre; play: suena o anima. */
export type FurnitureAction = 'sit' | 'lie' | 'toggle' | 'door' | 'play';
export interface FurnitureDef {
  id: string; label: string; cat: FurnitureCategory;
  /** Ancho (X), alto, fondo (Z) en metros; ancho y fondo múltiplos de 0.5. Con rot=0 el frente mira a +Z. */
  size: [number, number, number];
  /** floor: apoya en suelo o bloque. wall: espalda (−Z) contra un muro, y = base del objeto. top: cabe también sobre muebles. */
  mount: 'floor' | 'wall' | 'top';
  /** Sin colisión (alfombras, cuadros). */
  soft?: boolean;
  action?: FurnitureAction;
  /** Color por defecto del material "Tint". */
  color: string;
  /** Se desbloquea al completar esta misión. */
  unlock?: string;
}
const f = (id: string, label: string, cat: FurnitureCategory, size: [number, number, number], color: string, o: Partial<FurnitureDef> = {}): FurnitureDef => ({ id, label, cat, size, mount: 'floor', color, ...o });
export const FURNITURE: FurnitureDef[] = [
  f('door', 'Puerta', 'sala', [1, 2, 0.5], '#ff8a3d', { action: 'door' }),
  f('sofa', 'Sofá', 'sala', [2, 1, 1], '#ff6fb5', { action: 'sit' }),
  f('armchair', 'Sillón', 'sala', [1, 1, 1], '#2ed3c6', { action: 'sit' }),
  f('coffee_table', 'Mesa de centro', 'sala', [1.5, 0.5, 1], '#8a5a3c'),
  f('tv', 'Televisor', 'sala', [2, 1.5, 0.5], '#5b6275', { action: 'toggle' }),
  f('bookshelf', 'Librero', 'sala', [1, 2, 0.5], '#8a5a3c'),
  f('fireplace', 'Chimenea', 'sala', [2, 2, 1], '#c9ced8', { action: 'toggle' }),
  f('piano', 'Piano', 'sala', [1.5, 1.2, 1], '#23263a', { action: 'play' }),
  f('floor_lamp', 'Lámpara de pie', 'sala', [0.5, 1.8, 0.5], '#ffd23f', { action: 'toggle' }),
  f('bed_single', 'Cama', 'dormitorio', [1, 1, 2], '#8c5bff', { action: 'lie' }),
  f('bed_double', 'Cama grande', 'dormitorio', [2, 1.2, 2], '#3aa0ff', { action: 'lie' }),
  f('bunk_bed', 'Litera', 'dormitorio', [1, 2, 2], '#ff8a3d', { action: 'lie' }),
  f('wardrobe', 'Ropero', 'dormitorio', [1.5, 2, 0.5], '#d5b3ff', { action: 'toggle' }),
  f('nightstand', 'Mesa de noche', 'dormitorio', [0.5, 0.5, 0.5], '#d5b3ff'),
  f('desk', 'Escritorio', 'dormitorio', [1.5, 0.8, 0.5], '#ffffff'),
  f('computer', 'Computador', 'dormitorio', [0.5, 0.5, 0.5], '#23263a', { mount: 'top', action: 'toggle' }),
  f('vanity', 'Tocador', 'dormitorio', [1, 1.6, 0.5], '#ffb3d1'),
  f('toy_box', 'Baúl de juguetes', 'dormitorio', [1, 0.6, 0.5], '#ff4d5e', { action: 'toggle' }),
  f('teddy', 'Oso de peluche', 'dormitorio', [0.5, 0.6, 0.5], '#b5763a', { mount: 'top' }),
  f('table', 'Mesa de comedor', 'cocina', [2, 0.8, 1], '#b5763a'),
  f('chair', 'Silla', 'cocina', [0.5, 1, 0.5], '#ffd23f', { action: 'sit' }),
  f('stove', 'Estufa', 'cocina', [1, 1, 0.5], '#ffffff', { action: 'toggle' }),
  f('fridge', 'Nevera', 'cocina', [1, 2, 0.5], '#8fd6ff', { action: 'toggle' }),
  f('sink_kitchen', 'Lavaplatos', 'cocina', [1, 1, 0.5], '#2ed3c6', { action: 'toggle' }),
  f('counter', 'Mesón', 'cocina', [1, 1, 0.5], '#2ed3c6'),
  f('cake', 'Pastel', 'cocina', [0.5, 0.4, 0.5], '#ff6fb5', { mount: 'top' }),
  f('fruit_bowl', 'Frutero', 'cocina', [0.5, 0.3, 0.5], '#ffffff', { mount: 'top' }),
  f('toilet', 'Inodoro', 'bano', [0.5, 1, 0.5], '#ffffff', { action: 'sit' }),
  f('bathtub', 'Tina', 'bano', [1, 0.7, 2], '#ffffff', { action: 'lie' }),
  f('shower', 'Ducha', 'bano', [1, 2.2, 1], '#8fd6ff', { action: 'toggle', soft: true }),
  f('sink_bath', 'Lavamanos', 'bano', [0.5, 1, 0.5], '#ffffff', { action: 'toggle' }),
  f('mirror', 'Espejo', 'bano', [0.5, 1, 0.5], '#ffd23f', { mount: 'wall', soft: true }),
  f('rug_round', 'Alfombra redonda', 'deco', [2, 0.05, 2], '#ff6fb5', { soft: true }),
  f('rug_rect', 'Alfombra', 'deco', [2, 0.05, 1.5], '#3aa0ff', { soft: true }),
  f('plant', 'Planta', 'deco', [0.5, 1, 0.5], '#ffffff', { mount: 'top' }),
  f('painting', 'Cuadro', 'deco', [1, 1, 0.5], '#ffd23f', { mount: 'wall', soft: true }),
  f('clock', 'Reloj', 'deco', [0.5, 0.5, 0.5], '#ff4d5e', { mount: 'wall', soft: true }),
  f('table_lamp', 'Lámpara de mesa', 'deco', [0.5, 0.6, 0.5], '#ffd23f', { mount: 'top', action: 'toggle' }),
  f('fish_tank', 'Acuario', 'deco', [1, 0.8, 0.5], '#23263a', { mount: 'top' }),
  f('garden_bench', 'Banca', 'exterior', [1.5, 1, 0.5], '#8ddb4f', { action: 'sit' }),
  f('mailbox', 'Buzón', 'exterior', [0.5, 1.2, 0.5], '#ff4d5e'),
  f('flower_pot', 'Matera', 'exterior', [0.5, 0.6, 0.5], '#d9532c', { mount: 'top' }),
  f('fence', 'Cerca', 'exterior', [1, 1, 0.5], '#ffffff'),
  f('swing', 'Columpio', 'exterior', [2, 2.2, 1], '#ff4d5e', { action: 'sit' }),
  f('dog_house', 'Casita de perro', 'exterior', [1, 1.2, 1.5], '#ff8a3d'),
  // Premios de los vecinos
  f('shell_lamp', 'Lámpara caracola', 'deco', [0.5, 0.8, 0.5], '#ffb3d1', { mount: 'top', action: 'toggle', unlock: 'playa' }),
  f('mushroom_stool', 'Hongo asiento', 'deco', [0.5, 0.6, 0.5], '#ff4d5e', { action: 'sit', unlock: 'bosque' }),
  f('crystal_ball', 'Bola de cristal', 'deco', [0.5, 0.6, 0.5], '#8c5bff', { mount: 'top', action: 'toggle', unlock: 'cerro' }),
  f('cloud_bed', 'Cama de nube', 'dormitorio', [2, 1, 2], '#8fd6ff', { action: 'lie', unlock: 'torre' }),
  f('star_trophy', 'Trofeo estelar', 'deco', [0.5, 1, 0.5], '#ffd23f', { mount: 'top', unlock: 'estrellas' }),
];
export const FURNITURE_BY_ID = new Map(FURNITURE.map(d => [d.id, d]));
export const FURNITURE_CATS: Record<FurnitureCategory, string> = { sala: 'Sala', dormitorio: 'Dormitorio', cocina: 'Cocina', bano: 'Baño', deco: 'Decoración', exterior: 'Exterior' };
