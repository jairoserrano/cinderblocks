// Casas listas para usar. Coordenadas relativas a la esquina mínima; el frente mira a +X, por donde llega el puente.
export type Rot = 0 | 1 | 2 | 3;
export interface Prefab {
  id: string; label: string; description: string; size: [number, number, number];
  blocks: { x: number; y: number; z: number; id: string; rot?: Rot }[];
  furniture: { id: string; x: number; y: number; z: number; rot: Rot; color?: string }[];
}
/** Ancho, alto y fondo en metros de cada mueble; los da el catálogo del juego. */
let sizes: Record<string, number[]> = {};

type Wall = '-x' | '+x' | '-z' | '+z';

/** Mesa de dibujo: los últimos bloques reemplazan a los anteriores; las cajas incluyen ambos extremos. */
class Kit {
  readonly cells = new Map<string, Prefab['blocks'][number]>();
  readonly furniture: Prefab['furniture'] = [];

  set(x: number, y: number, z: number, id: string | null, rot: Rot = 0) {
    if (id) this.cells.set(`${x},${y},${z}`, { x, y, z, id, ...(rot && { rot }) }); else this.cells.delete(`${x},${y},${z}`);
  }
  box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, id: string | null, rot: Rot = 0) {
    for (let y = y0; y <= y1; y++) for (let z = z0; z <= z1; z++) for (let x = x0; x <= x1; x++) this.set(x, y, z, id, rot);
  }
  /** Solo el contorno vertical. */
  walls(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, id: string) {
    this.box(x0, y0, z0, x0, y1, z1, id); this.box(x1, y0, z0, x1, y1, z1, id);
    this.box(x0, y0, z0, x1, y1, z0, id); this.box(x0, y0, z1, x1, y1, z1, id);
  }
  /** Tejado a dos aguas con cumbrera a lo largo de `axis`; el alero va un bloque por fuera, a la altura y. `lining` cierra las juntas por dentro. */
  gable(axis: 'x' | 'z', a0: number, a1: number, y: number, b0: number, b1: number, id: string, lining: string, ridge: string, cap?: string) {
    const put = (a: number, h: number, b: number, t: string, r: Rot = 0) => axis === 'x' ? this.set(a, h, b, t, r) : this.set(b, h, a, t, r);
    const [up, down]: Rot[] = axis === 'x' ? [2, 0] : [3, 1];
    for (let a = a0; a <= a1; a++) for (let k = 0; b0 + k <= b1 - k; k++) {
      const l = b0 + k, r = b1 - k, h = y + k;
      if (l === r) { put(a, h - 1, l, ridge); if (cap) put(a, h, l, cap); break; }
      put(a, h, l, id, up); put(a, h, r, id, down);
      if (k) { put(a, h - 1, l, lining); put(a, h - 1, r, lining); }
    }
  }
  /** Tejado a cuatro aguas sobre el rectángulo (alero incluido). */
  hip(x0: number, z0: number, x1: number, z1: number, y: number, id: string, lining: string, tip: string) {
    for (let k = 0; x0 + k <= x1 - k && z0 + k <= z1 - k; k++) {
      const [a, b, c, d, h] = [x0 + k, z0 + k, x1 - k, z1 - k, y + k];
      if (k) this.walls(a, h - 1, b, c, h - 1, d, lining);
      if (a === c || b === d) { this.box(a, h - 1, b, c, h - 1, d, lining); this.box(a, h, b, c, h, d, tip); break; }
      for (let z = b; z <= d; z++) { this.set(a, h, z, id, 3); this.set(c, h, z, id, 1); }
      for (let x = a + 1; x < c; x++) { this.set(x, h, b, id, 2); this.set(x, h, d, id, 0); }
    }
  }
  tree(x: number, z: number, h: number, leaf = 'leaves') {
    this.box(x - 1, h - 1, z - 1, x + 1, h, z + 1, leaf);
    this.box(x - 2, h - 1, z, x + 2, h - 1, z, leaf);
    this.box(x, h - 1, z - 2, x, h - 1, z + 2, leaf);
    this.set(x, h + 1, z, leaf);
    this.box(x, 0, z, x, h - 1, z, 'log');
  }

  /** Mueble por el centro de su huella. */
  put(id: string, x: number, y: number, z: number, rot: Rot = 0, color?: string) {
    this.furniture.push({ id, x, y, z, rot, ...(color && { color }) });
  }
  /** Mueble de espaldas a un muro: `plane` es la cara del muro y `along` el centro a lo largo. */
  against(id: string, wall: Wall, plane: number, along: number, y: number, color?: string) {
    const d = sizes[id][2] / 2;
    if (wall === '-x') this.put(id, plane + d, y, along, 1, color);
    else if (wall === '+x') this.put(id, plane - d, y, along, 3, color);
    else if (wall === '-z') this.put(id, along, y, plane + d, 0, color);
    else this.put(id, along, y, plane - d, 2, color);
  }
  /** Hueco de 1×2 con su puerta. `normal` es el eje que cruza el muro. */
  door(x: number, y: number, z: number, normal: 'x' | 'z', color?: string) {
    this.box(x, y, z, x, y + 1, z, null);
    this.put('door', x + 0.5, y, z + 0.5, normal === 'x' ? 1 : 0, color);
  }
  /** Cerca de z0 a z1 (celdas) mirando a +X, o de x0 a x1 mirando a +Z. */
  fenceZ(x: number, y: number, z0: number, z1: number, color?: string) { for (let z = z0; z <= z1; z++) this.put('fence', x, y, z + 0.5, 1, color); }
  fenceX(z: number, y: number, x0: number, x1: number, color?: string) { for (let x = x0; x <= x1; x++) this.put('fence', x + 0.5, y, z, 0, color); }

  done(id: string, label: string, description: string, size: [number, number, number]): Prefab {
    return { id, label, description, size, blocks: [...this.cells.values()], furniture: this.furniture };
  }
}

function cottage(): Prefab {
  const k = new Kit();
  // Casa: x 2..14, z 4..12
  k.box(2, 0, 4, 14, 0, 12, 'cobble');
  k.box(3, 0, 5, 13, 0, 11, 'planks');
  k.box(3, 0, 9, 6, 0, 11, 'tiles');
  k.walls(2, 1, 4, 14, 3, 12, 'white');
  for (const x of [2, 7, 14]) for (const z of [4, 12]) k.box(x, 1, z, x, 3, z, 'log');
  for (const x of [2, 7, 14]) for (let i = 0; i < 3; i++) k.box(x, 4 + i, 5 + i, x, 4 + i, 11 - i, x === 7 ? 'planks' : 'white');
  k.gable('x', 1, 15, 3, 3, 13, 'roof_red_stairs', 'planks', 'roof_red', 'planks_slab');
  // Muros interiores
  k.box(7, 1, 5, 7, 3, 11, 'planks');
  k.box(3, 1, 8, 6, 3, 8, 'planks');
  k.box(3, 4, 5, 6, 4, 11, 'planks');
  k.set(4, 4, 6, 'lamp'); k.set(4, 4, 10, 'lamp');
  // Ventanas
  k.box(14, 2, 5, 14, 3, 6, 'glass'); k.box(14, 2, 10, 14, 3, 11, 'glass');
  k.box(9, 2, 4, 11, 3, 4, 'glass'); k.box(4, 2, 4, 5, 3, 4, 'glass');
  k.set(4, 3, 12, 'glass'); k.box(14, 5, 7, 14, 5, 9, 'glass'); k.box(2, 5, 7, 2, 5, 9, 'glass');
  // Viga con luz y chimenea
  k.box(11, 4, 5, 11, 4, 11, 'log'); k.set(11, 4, 8, 'lamp');
  k.box(12, 0, 12, 12, 8, 12, 'brick'); k.set(12, 9, 12, 'stone_slab');
  k.door(14, 1, 8, 'x', '#2ed3c6'); k.door(7, 1, 6, 'x', '#ffb3d1'); k.door(7, 1, 9, 'x', '#8fd6ff');
  // Sala y cocina
  k.against('fridge', '-z', 5, 8.5, 1); k.against('counter', '-z', 5, 9.5, 1); k.against('sink_kitchen', '-z', 5, 10.5, 1); k.against('stove', '-z', 5, 11.5, 1);
  k.put('table', 11, 1, 7); k.put('chair', 9.75, 1, 7, 1); k.put('chair', 12.25, 1, 7, 3, '#ff6fb5'); k.put('cake', 11, 1.8, 7);
  k.against('fireplace', '+z', 12, 12, 1); k.against('sofa', '-x', 8, 11, 1); k.put('coffee_table', 10, 1, 10.75, 1);
  k.against('painting', '-x', 8, 11, 2); k.against('clock', '-x', 8, 7.75, 2.5); k.put('floor_lamp', 13.75, 1, 11.25);
  k.put('plant', 13.75, 1, 5.25);
  // Dormitorio
  k.put('bed_double', 4, 1, 6, 0, '#ff8ac4'); k.put('nightstand', 5.25, 1, 5.25); k.put('table_lamp', 5.25, 1.5, 5.25);
  k.against('wardrobe', '+z', 8, 5.25, 1); k.put('teddy', 3.25, 1, 7.75, 1);
  // Baño
  k.put('bathtub', 4, 1, 11.5, 1); k.against('toilet', '-x', 3, 9.5, 1); k.against('sink_bath', '-z', 9, 5.25, 1); k.against('mirror', '-z', 9, 5.25, 2); k.put('plant', 6.75, 1, 11.75);
  // Jardín
  k.box(15, 0, 8, 21, 0, 8, 'stone_slab'); k.box(15, 0, 7, 15, 0, 9, 'stone_slab'); k.box(18, 0, 9, 18, 0, 10, 'stone_slab');
  for (const [a, b] of [[4, 6], [10, 12]]) k.box(15, 0, a, 15, 0, b, 'leaves');
  k.box(4, 0, 3, 11, 0, 3, 'leaves');
  k.tree(18, 3, 4);
  k.fenceZ(21.75, 0, 0, 6); k.fenceZ(21.75, 0, 10, 16); k.fenceX(0.25, 0, 14, 20); k.fenceX(16.75, 0, 14, 20);
  k.put('mailbox', 20.75, 0, 7.25, 1); k.put('garden_bench', 18, 0, 11.75, 2); k.put('dog_house', 17, 0, 14.75, 1);
  k.put('flower_pot', 16.25, 0, 6.25); k.put('flower_pot', 16.25, 0, 10.75, 0, '#8c5bff'); k.put('flower_pot', 19.5, 0, 11.75, 0, '#ff6fb5');
  return k.done('cabana', 'Cabaña acogedora', 'Techo rojo, chimenea y jardín. Perfecta para empezar.', [22, 10, 17]);
}

function modern(): Prefab {
  const k = new Kit();
  // Planta baja: x 2..15, z 3..16
  k.box(2, 0, 3, 15, 0, 16, 'stone'); k.box(3, 0, 4, 14, 0, 15, 'marble'); k.box(3, 0, 4, 6, 0, 6, 'tiles');
  k.walls(2, 1, 3, 15, 3, 16, 'white');
  k.box(2, 4, 3, 15, 4, 16, 'planks_dark'); k.box(3, 4, 4, 9, 4, 15, 'planks');
  // Planta alta: x 2..10
  k.walls(2, 5, 3, 10, 7, 16, 'white');
  k.box(1, 8, 2, 11, 8, 17, 'planks_dark'); k.box(3, 8, 4, 9, 8, 15, 'white');
  k.box(2, 9, 3, 10, 9, 16, 'stone_slab');
  for (const z of [3, 16]) k.box(10, 5, z, 10, 7, z, 'planks_dark');
  k.box(2, 1, 12, 2, 7, 12, 'planks_dark'); k.box(2, 1, 7, 2, 7, 7, 'planks_dark');
  // Escalera junto al muro del fondo
  for (let i = 0; i < 4; i++) { k.set(3, 1 + i, 11 - i, 'planks_stairs', 0); if (i) k.box(3, 1, 11 - i, 3, i, 11 - i, 'planks_dark'); }
  k.box(3, 4, 9, 3, 4, 11, null);
  k.fenceZ(4.25, 5, 9, 11);
  // Muros interiores
  k.box(7, 1, 4, 7, 3, 6, 'cyan'); k.box(3, 1, 7, 7, 3, 7, 'cyan');
  k.box(3, 5, 12, 9, 7, 12, 'pink');
  // Vidrio
  k.box(15, 1, 4, 15, 3, 7, 'glass'); k.box(15, 1, 11, 15, 3, 15, 'glass'); k.box(7, 2, 16, 11, 3, 16, 'glass'); k.box(4, 3, 3, 5, 3, 3, 'glass');
  k.box(10, 5, 4, 10, 7, 7, 'glass'); k.box(4, 6, 16, 8, 7, 16, 'glass'); k.box(2, 6, 9, 2, 7, 10, 'glass'); k.box(2, 2, 14, 2, 3, 15, 'glass'); k.box(2, 6, 14, 2, 7, 14, 'glass');
  k.box(5, 6, 3, 8, 7, 3, 'glass');
  k.box(15, 5, 3, 15, 5, 16, 'glass'); k.box(11, 5, 3, 14, 5, 3, 'glass'); k.box(11, 5, 16, 14, 5, 16, 'glass');
  for (const [x, y, z] of [[11, 4, 6], [10, 4, 12], [5, 4, 5], [5, 4, 13], [6, 8, 6], [6, 8, 14], [13, 4, 9]]) k.set(x, y, z, 'lamp');
  k.door(15, 1, 9, 'x', '#ffd23f'); k.box(16, 3, 8, 16, 3, 10, 'stone_slab');
  k.door(7, 1, 5, 'x', '#ffffff'); k.door(10, 5, 9, 'x', '#ffd23f'); k.door(9, 5, 12, 'z', '#ffffff');
  // Sala
  k.against('tv', '-z', 4, 11, 1); k.put('rug_rect', 11, 1, 6.25, 0, '#ffd23f'); k.put('coffee_table', 11.25, 1, 6.25, 0, '#ffffff'); k.put('sofa', 11, 1, 8, 2, '#2ed3c6');
  k.put('armchair', 13.5, 1, 6.5, 3, '#ff6fb5'); k.against('bookshelf', '-x', 8, 7, 1); k.put('plant', 14.75, 1, 4.25); k.put('floor_lamp', 8.25, 1, 4.25);
  // Cocina y comedor
  k.against('fridge', '+z', 16, 6.5, 1); k.against('counter', '+z', 16, 7.5, 1, '#ffffff'); k.against('sink_kitchen', '+z', 16, 8.5, 1, '#ffffff'); k.against('counter', '+z', 16, 9.5, 1, '#ffffff'); k.against('stove', '+z', 16, 10.5, 1);
  k.put('table', 11, 1, 12.5, 0, '#ffffff'); k.put('fruit_bowl', 11, 1.8, 12.5);
  for (const [x, z, r] of [[10.5, 11.75, 0], [11.5, 11.75, 0], [10.5, 13.25, 2], [11.5, 13.25, 2]] as [number, number, Rot][]) k.put('chair', x, 1, z, r, r ? '#ff8a3d' : '#3aa0ff');
  k.put('plant', 14.75, 1, 15.75);
  // Baño
  k.put('shower', 3.5, 1, 4.5, 1); k.against('toilet', '-z', 4, 5.25, 1); k.against('sink_bath', '+z', 7, 5.25, 1); k.against('mirror', '+z', 7, 5.25, 2);
  // Dormitorio principal
  k.put('bed_double', 7, 5, 5, 0, '#8c5bff'); k.put('nightstand', 5.75, 5, 4.25); k.put('table_lamp', 5.75, 5.5, 4.25); k.put('nightstand', 8.25, 5, 4.25); k.put('plant', 9.75, 5, 4.25);
  k.put('rug_round', 7, 5, 7.25); k.against('wardrobe', '+z', 12, 5.75, 5); k.against('vanity', '+z', 12, 7.5, 5);
  // Cuarto de juegos
  k.put('bunk_bed', 3.5, 5, 15, 2); k.against('desk', '+z', 16, 5.75, 5); k.put('computer', 5.75, 5.8, 15.75, 2); k.put('chair', 5.75, 5, 14.75, 0, '#2ed3c6');
  k.against('piano', '+x', 10, 15.25, 5); k.against('toy_box', '-z', 13, 5.5, 5); k.against('painting', '-z', 13, 7, 6); k.put('teddy', 7.25, 5, 15.75, 2);
  // Terraza
  k.put('garden_bench', 13, 5, 4.75, 0, '#ff6fb5'); k.put('table', 13, 5, 13.5, 0, '#ffd23f'); k.put('chair', 13, 5, 12.75, 0); k.put('chair', 13, 5, 14.25, 2);
  for (const z of [4.25, 15.75]) k.put('plant', 14.75, 5, z);
  // Jardín con piscina de hielo
  k.box(16, 0, 9, 23, 0, 9, 'stone_slab'); k.box(16, 0, 10, 23, 0, 10, 'stone_slab');
  k.box(17, 0, 13, 22, 0, 18, 'tiles'); k.box(18, 0, 14, 21, 0, 17, 'water_ice'); k.box(19, 0, 12, 20, 0, 12, 'stone_slab');
  k.box(16, 0, 3, 16, 0, 7, 'leaves'); k.box(16, 0, 12, 16, 0, 16, 'leaves'); k.tree(20, 4, 4);
  k.put('mailbox', 22.5, 0, 8.25, 1, '#2ed3c6'); k.put('garden_bench', 18, 0, 7.75, 0, '#ffd23f'); k.put('flower_pot', 17.25, 0, 11.75); k.put('flower_pot', 17.25, 0, 8.5, 0, '#8c5bff');
  return k.done('moderna', 'Casa moderna', 'Dos pisos, ventanales y una terraza para ver el atardecer.', [24, 10, 20]);
}

function treehouse(): Prefab {
  const k = new Kit();
  // Copa grande primero: la casa se abre paso entre las hojas
  const clumps = [[4, 13, 9, 4.6, 3.6, 4.6], [3, 11, 4, 3.4, 3, 3.4], [3, 11, 13.5, 3.4, 3, 3.2], [8.5, 13, 5.5, 3.4, 2.4, 3.2], [8, 13.3, 12, 3.6, 2.4, 3.6], [1.6, 9.5, 8.5, 2.4, 3, 3.6]];
  for (let y = 6; y <= 16; y++) for (let z = 0; z <= 17; z++) for (let x = 0; x <= 12; x++) {
    if (clumps.some(([a, b, c, p, q, r]) => ((x - a) / p) ** 2 + ((y - b) / q) ** 2 + ((z - c) / r) ** 2 < 1)) k.set(x, y, z, 'leaves');
  }
  // Hueco de la casa y su tejado
  k.box(3, 5, 4, 11, 7, 13, null);
  for (let i = 0; i < 5; i++) k.box(2 + i, 7 + i, 4, 11 - i, 7 + i, 13, null);
  // Plataforma x 3..13, z 4..13; suelo a y=5
  k.box(3, 4, 4, 13, 4, 13, 'planks'); k.walls(3, 4, 4, 13, 4, 13, 'planks_dark');
  for (const x of [3, 13]) for (const z of [4, 13]) k.box(x, 0, z, x, 3, z, 'log');
  k.walls(3, 5, 4, 10, 7, 13, 'planks');
  for (const x of [3, 10]) for (const z of [4, 13]) k.box(x, 5, z, x, 7, z, 'log');
  for (const z of [4, 13]) for (let i = 0; i < 3; i++) k.box(4 + i, 8 + i, z, 9 - i, 8 + i, z, 'planks');
  k.gable('z', 3, 14, 7, 2, 11, 'roof_blue_stairs', 'planks_dark', 'planks_dark');
  // Tronco que atraviesa la casa
  k.box(4, 0, 8, 5, 14, 9, 'log');
  for (const [x, z] of [[3, 8], [6, 9], [4, 10], [5, 7]]) k.set(x, 0, z, 'log');
  // Escalera de entrada
  for (let i = 0; i < 5; i++) for (const z of [8, 9]) { k.set(18 - i, i, z, 'planks_stairs', 1); if (i) k.set(18 - i, i - 1, z, 'planks_dark'); }
  // Ventanas y luces
  k.box(10, 6, 5, 10, 7, 6, 'glass'); k.box(10, 6, 11, 10, 7, 12, 'glass'); k.box(5, 6, 4, 8, 7, 4, 'glass'); k.box(5, 6, 13, 6, 7, 13, 'glass'); k.box(3, 6, 5, 3, 7, 6, 'glass'); k.box(6, 9, 4, 7, 9, 4, 'glass'); k.box(6, 9, 13, 7, 9, 13, 'glass');
  k.box(4, 8, 7, 9, 8, 7, 'log'); k.set(7, 8, 7, 'lamp'); k.box(4, 8, 10, 9, 8, 10, 'log'); k.set(7, 8, 10, 'lamp');
  k.set(10, 7, 8, 'lamp'); k.set(12, 4, 6, 'lamp'); k.set(12, 4, 11, 'lamp');
  k.door(10, 5, 8, 'x', '#8c5bff');
  // Balcón
  k.fenceZ(13.75, 5, 4, 7, '#ffd23f'); k.fenceZ(13.75, 5, 10, 13, '#ffd23f'); k.fenceX(4.25, 5, 11, 12, '#ffd23f'); k.fenceX(13.75, 5, 11, 12, '#ffd23f');
  k.against('garden_bench', '-x', 11, 11.75, 5); k.put('flower_pot', 11.25, 5, 7.25); k.put('plant', 11.25, 5, 5);
  // Interior: x 4..10, z 5..13
  k.put('bunk_bed', 4.5, 5, 6, 0, '#ff6fb5'); k.against('desk', '+x', 10, 5.75, 5); k.put('computer', 9.75, 5.8, 5.75, 3); k.put('chair', 8.75, 5, 5.75, 1, '#2ed3c6');
  k.against('toy_box', '-z', 5, 6, 5); k.put('teddy', 6, 5.6, 5.25);
  k.put('rug_round', 8, 5, 8.5, 0, '#8ddb4f'); k.put('armchair', 6.5, 5, 9, 1, '#ff8a3d'); k.against('clock', '-x', 6, 9, 7);
  k.against('fridge', '+z', 13, 4.5, 5); k.against('counter', '+z', 13, 5.5, 5, '#ffd23f'); k.against('sink_kitchen', '+z', 13, 6.5, 5, '#ffd23f'); k.against('stove', '+z', 13, 7.5, 5); k.put('fruit_bowl', 5.5, 6, 12.75);
  k.put('table', 9.5, 5, 11, 1); k.put('chair', 8.75, 5, 11, 1);
  k.against('bookshelf', '-z', 5, 7.5, 5);
  // Rincón bajo la casa y jardín
  k.put('swing', 9, 0, 6, 0); k.put('garden_bench', 8, 0, 11.5, 2, '#ffd23f'); k.put('dog_house', 11.5, 0, 11.5, 1, '#8c5bff');
  k.box(19, 0, 8, 21, 0, 9, 'stone_slab');
  for (const [x, z] of [[15, 5], [16, 5], [15, 4], [16, 12], [15, 13], [2, 5], [2, 12], [6, 14], [7, 14], [12, 3]]) k.set(x, 0, z, 'leaves');
  k.put('mailbox', 20.5, 0, 7.25, 1, '#8c5bff'); k.put('flower_pot', 19.25, 0, 10.75); k.put('flower_pot', 19.25, 0, 7.25, 0, '#ff6fb5');
  return k.done('arbol', 'Casa del árbol', 'Una casita entre las hojas, con balcón y columpio.', [22, 17, 18]);
}

function castle(): Prefab {
  const k = new Kit(), towers = [[4, 4], [16, 4], [4, 18], [16, 18]];
  // Cuerpo: x 4..16, z 4..18
  k.box(4, 0, 4, 16, 0, 18, 'cobble'); k.box(5, 0, 5, 15, 0, 17, 'marble');
  k.walls(4, 1, 4, 16, 3, 18, 'stone'); k.walls(4, 1, 4, 16, 1, 18, 'cobble');
  k.box(4, 4, 4, 16, 4, 18, 'planks'); k.walls(4, 4, 4, 16, 4, 18, 'pink'); k.box(11, 4, 5, 15, 4, 17, 'tiles');
  // Almenas de la terraza y aposento real detrás
  for (let z = 4; z <= 18; z++) k.box(16, 5, z, 16, z % 2 ? 6 : 5, z, 'stone');
  for (let x = 11; x <= 16; x++) for (const z of [4, 18]) k.box(x, 5, z, x, x % 2 ? 6 : 5, z, 'stone');
  k.walls(4, 5, 4, 10, 7, 18, 'stone'); k.box(4, 8, 4, 10, 8, 18, 'pink'); k.box(5, 8, 5, 9, 8, 17, 'planks');
  for (let z = 7; z <= 15; z += 2) for (const x of [4, 10]) k.set(x, 9, z, 'stone');
  // Torres con cono azul
  for (const [x, z] of towers) {
    k.box(x - 2, 0, z - 2, x + 2, 0, z + 2, 'cobble'); k.box(x - 1, 0, z - 1, x + 1, 0, z + 1, 'tiles');
    k.box(x - 1, 1, z - 1, x + 1, 8, z + 1, null); k.walls(x - 2, 1, z - 2, x + 2, 8, z + 2, 'stone'); k.walls(x - 2, 1, z - 2, x + 2, 1, z + 2, 'cobble');
    k.box(x - 1, 4, z - 1, x + 1, 4, z + 1, 'planks'); k.walls(x - 2, 4, z - 2, x + 2, 4, z + 2, 'pink'); k.walls(x - 2, 8, z - 2, x + 2, 8, z + 2, 'marble');
    k.hip(x - 3, z - 3, x + 3, z + 3, 9, 'roof_blue_stairs', 'planks', 'gold');
    k.set(x, 4, z, 'lamp'); k.set(x, 11, z, 'lamp');
    const sx = x < 10 ? 1 : -1, sz = z < 10 ? 1 : -1;
    for (const y of [1, 5]) k.box(x + 2 * sx, y, z + sz, x + 2 * sx, y + 1, z + sz, null);
    for (const y of [2, 6]) { k.box(x - 2 * sx, y, z, x - 2 * sx, y + 1, z, 'glass'); k.box(x, y, z - 2 * sz, x, y + 1, z - 2 * sz, 'glass'); }
  }
  // Escalera al aposento
  for (let i = 0; i < 4; i++) { k.set(5, 1 + i, 13 - i, 'stone_stairs', 0); if (i) k.box(5, 1, 13 - i, 5, i, 13 - i, 'stone'); }
  k.box(5, 4, 11, 5, 4, 13, null);
  k.fenceZ(6.25, 5, 11, 13, '#ffd23f'); k.fenceX(14.25, 5, 5, 5, '#ffd23f');
  // Portón, ventanas y luces
  for (const z of [10, 12]) k.box(16, 1, z, 16, 3, z, 'marble');
  k.box(16, 3, 11, 16, 3, 11, 'gold'); k.door(16, 1, 11, 'x', '#8c5bff'); k.door(10, 5, 11, 'x', '#8c5bff');
  for (const z of [8, 14]) k.box(16, 2, z, 16, 3, z, 'glass');
  for (const x of [8, 12]) { k.box(x, 2, 4, x, 3, 4, 'glass'); k.box(x, 2, 18, x, 3, 18, 'glass'); }
  k.box(4, 6, 8, 4, 7, 9, 'glass'); k.box(4, 6, 14, 4, 7, 14, 'glass'); k.box(10, 6, 8, 10, 7, 8, 'glass'); k.box(10, 6, 14, 10, 7, 14, 'glass'); k.box(8, 6, 4, 8, 7, 4, 'glass'); k.box(8, 6, 18, 8, 7, 18, 'glass');
  for (const [x, y, z] of [[9, 4, 8], [9, 4, 14], [13, 4, 8], [13, 4, 14], [7, 8, 8], [7, 8, 14]]) k.set(x, y, z, 'lamp');
  // Gran salón
  for (const x of [15, 13, 11]) k.put('rug_rect', x, 1, 11.5, 0, '#ff4d5e');
  k.put('table', 11, 1, 9, 0); k.put('table', 13, 1, 9, 0); k.put('cake', 11, 1.8, 9); k.put('fruit_bowl', 13, 1.8, 9);
  for (const x of [10.5, 11.5, 12.5, 13.5]) k.put('chair', x, 1, 8.25, 0, '#8c5bff');
  k.against('fireplace', '-z', 5, 10, 1); k.against('painting', '-z', 5, 11.5, 2, '#ff6fb5');
  k.put('armchair', 7.5, 1, 11.5, 1, '#ffd23f');
  k.against('counter', '+z', 18, 8.5, 1); k.against('stove', '+z', 18, 9.5, 1); k.against('sink_kitchen', '+z', 18, 10.5, 1); k.against('counter', '+z', 18, 11.5, 1); k.against('fridge', '+z', 18, 12.5, 1);
  // Torres abajo: baño, biblioteca, música y juegos
  k.put('bathtub', 3.5, 1, 4, 0); k.against('toilet', '-z', 3, 5.75, 1); k.against('sink_bath', '-z', 3, 4.75, 1);
  k.against('bookshelf', '-x', 3, 17.5, 1); k.against('bookshelf', '+z', 20, 5.5, 1); k.put('plant', 3.25, 1, 19.75);
  k.against('piano', '-z', 3, 16.25, 1); k.put('plant', 17.75, 1, 5.75);
  k.against('toy_box', '+z', 20, 16.5, 1); k.put('teddy', 17.75, 1, 19.75, 2);
  // Aposento real y torres altas
  k.put('bed_double', 9, 5, 8, 3, '#ff6fb5'); k.against('nightstand', '+x', 10, 6.75, 5, '#ffd23f'); k.put('table_lamp', 9.75, 5.5, 6.75);
  k.put('rug_round', 8, 5, 11.5, 0, '#8c5bff'); k.against('wardrobe', '+x', 10, 13.25, 5); k.against('sofa', '+z', 18, 9, 5, '#8c5bff');
  k.against('vanity', '-x', 3, 4.5, 5); k.put('rug_round', 5, 5, 5); k.put('fish_tank', 4.5, 5, 19.75, 2); k.put('plant', 3.25, 5, 17.25);
  k.put('armchair', 17.5, 5, 3.5, 3, '#2ed3c6'); k.put('desk', 16.25, 5, 19.75, 2); k.put('chair', 16.25, 5, 18.75, 0, '#ff6fb5');
  k.against('garden_bench', '-x', 11, 8.75, 5); k.against('garden_bench', '-x', 11, 14.25, 5); k.put('flower_pot', 15.75, 5, 9.25); k.put('flower_pot', 15.75, 5, 13.75, 0, '#8c5bff');
  // Camino con setos y banderas
  k.box(17, 0, 10, 24, 0, 12, 'stone_slab');
  for (const z of [8, 14]) { for (const x of [20, 22, 24]) k.box(x, 0, z, x, 0, z, 'leaves'); k.box(18, 0, z, 18, 2, z, 'marble'); k.set(18, 3, z, 'lamp'); }
  for (const z of [8, 14]) for (const x of [19.5, 21.5, 23.5]) k.put('flower_pot', x, 0, z + 0.5, 0, x === 21.5 ? '#ffd23f' : '#ff6fb5');
  k.put('mailbox', 23.5, 0, 9.25, 1, '#8c5bff');
  return k.done('castillo', 'Castillo de cuento', 'Cuatro torres azules, gran salón y terraza con almenas.', [25, 14, 23]);
}

function beach(): Prefab {
  const k = new Kit();
  // Tarima x 2..18, z 2..17; casa x 3..12, z 3..16
  k.box(2, 0, 2, 18, 0, 17, 'planks'); k.walls(2, 0, 2, 18, 0, 17, 'planks_dark');
  k.box(4, 0, 4, 11, 0, 15, 'planks'); k.box(10, 0, 12, 11, 0, 15, 'tiles');
  k.walls(3, 1, 3, 12, 4, 16, 'white');
  for (let z = 3; z <= 16; z++) if (z % 2) for (const x of [3, 12]) k.box(x, 1, z, x, 4, z, 'cyan');
  for (let x = 3; x <= 12; x++) if (x % 2) for (const z of [3, 16]) k.box(x, 1, z, x, 4, z, 'cyan');
  for (const x of [3, 12]) for (const z of [3, 16]) k.box(x, 1, z, x, 4, z, 'white');
  k.hip(2, 2, 13, 17, 4, 'planks_stairs', 'planks_dark', 'planks');
  // Muros interiores
  k.box(4, 1, 11, 11, 4, 11, 'yellow'); k.box(9, 1, 12, 9, 4, 15, 'yellow');
  // Ventanas y luces
  k.box(12, 2, 4, 12, 3, 7, 'glass'); k.box(12, 2, 13, 12, 3, 14, 'glass'); k.box(5, 2, 3, 9, 3, 3, 'glass'); k.box(3, 2, 6, 3, 3, 8, 'glass'); k.box(5, 2, 16, 7, 3, 16, 'glass'); k.box(3, 2, 13, 3, 3, 14, 'glass');
  k.box(4, 5, 8, 11, 5, 8, 'log'); k.set(8, 5, 8, 'lamp'); k.box(4, 5, 13, 11, 5, 13, 'log'); k.set(6, 5, 13, 'lamp'); k.set(10, 5, 13, 'lamp');
  k.door(12, 1, 9, 'x', '#ff8a3d'); k.door(7, 1, 11, 'z', '#ff6fb5'); k.door(10, 1, 11, 'z', '#8fd6ff');
  // Sala y cocina: x 4..12, z 4..11
  k.against('stove', '-x', 4, 4.5, 1); k.against('sink_kitchen', '-x', 4, 5.5, 1, '#ff8a3d'); k.against('counter', '-x', 4, 6.5, 1, '#ff8a3d'); k.against('counter', '-x', 4, 7.5, 1, '#ff8a3d'); k.against('fridge', '-x', 4, 9.5, 1, '#ffd23f'); k.put('fruit_bowl', 4.25, 2, 7.5, 1);
  k.put('sofa', 8, 1, 4.5, 0, '#ff8a3d'); k.put('rug_rect', 8, 1, 6.25); k.put('coffee_table', 7.75, 1, 6, 0, '#ffffff'); k.put('armchair', 10.5, 1, 6, 3, '#ffd23f'); k.put('plant', 11.75, 1, 4.25);
  k.against('tv', '+z', 11, 6, 1); k.against('clock', '+z', 11, 9, 2.5);
  k.put('floor_lamp', 11.75, 1, 10.75);
  // Dormitorio x 4..9 y baño x 10..12, z 12..16
  k.put('bed_single', 4.5, 1, 15, 2, '#2ed3c6'); k.put('bed_single', 8.5, 1, 15, 2, '#ff6fb5'); k.put('nightstand', 5.25, 1, 15.75, 2); k.put('table_lamp', 5.25, 1.5, 15.75); k.put('rug_round', 6.5, 1, 14, 0, '#ffd23f'); k.against('wardrobe', '-z', 12, 4.75, 1, '#8fd6ff'); k.put('teddy', 6.75, 1, 15.75, 2);
  k.put('shower', 10.5, 1, 15.5, 2); k.against('toilet', '+x', 12, 14.25, 1); k.against('sink_bath', '+x', 12, 12.75, 1);
  // Terraza: sombrilla y piscina
  k.box(14, 0, 11, 17, 0, 16, 'tiles'); k.box(15, 0, 12, 16, 0, 15, 'water_ice');
  k.box(16, 1, 5, 16, 2, 5, 'planks_dark');
  for (let x = 15; x <= 17; x++) for (let z = 4; z <= 6; z++) k.set(x, 3, z, (x + z) % 2 ? 'white' : 'red');
  k.set(16, 4, 5, 'red');
  k.put('garden_bench', 14.5, 1, 3.5, 0, '#ffd23f'); k.put('chair', 15.25, 1, 5.5, 3, '#ff8a3d'); k.put('chair', 17.25, 1, 5.5, 1, '#2ed3c6');
  k.fenceZ(18.75, 1, 2, 7); k.fenceZ(18.75, 1, 11, 17); k.put('flower_pot', 13.25, 1, 8.25); k.put('flower_pot', 13.25, 1, 10.75, 0, '#ff6fb5');
  // Escalones, arena y palmeras
  for (const z of [9, 10]) k.set(19, 0, z, 'planks_stairs', 1);
  k.box(20, 0, 9, 25, 0, 10, 'planks_slab');
  k.box(21, 0, 2, 23, 0, 4, 'sand'); k.box(20, 0, 15, 23, 0, 17, 'sand'); k.set(20, 0, 3, 'sand'); k.set(24, 0, 16, 'sand');
  for (const [x, z, h] of [[22, 3, 5], [21, 16, 6]]) {
    k.box(x, 1, z, x, 3, z, 'log'); k.box(x + 1, 3, z, x + 1, h, z, 'log');
    const p = x + 1;
    k.set(p, h + 1, z, 'leaves');
    for (const [dx, dz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { k.set(p + dx, h + 1, z + dz, 'leaves'); k.set(p + dx * 2, h + 1, z + dz * 2, 'leaves'); k.set(p + dx * 3, h, z + dz * 3, 'leaves'); }
    k.set(x, h, z + 1, 'orange');
  }
  k.put('mailbox', 24.5, 0, 8.25, 1, '#ff8a3d'); k.put('flower_pot', 20.5, 0, 8.25); k.put('flower_pot', 20.5, 0, 11.75, 0, '#8c5bff');
  return k.done('playa', 'Casa de playa', 'Tarima al sol, sombrilla, piscina y dos palmeras.', [27, 11, 20]);
}

/** Las casas en el formato compacto que lee Prefab.listFromJson. */
export function prefabs(furniture: Record<string, number[]>) {
  sizes = furniture;
  return [cottage(), modern(), treehouse(), castle(), beach()].map(p => {
    const names = [...new Set(p.blocks.map(b => b.id))];
    return {
      id: p.id, label: p.label, desc: p.description, w: p.size[0], h: p.size[1], d: p.size[2], names,
      blocks: p.blocks.flatMap(b => [b.x, b.y, b.z, names.indexOf(b.id), b.rot ?? 0]),
      furniture: p.furniture.map(f => [f.id, f.x, f.y, f.z, f.rot, ...(f.color ? [parseInt(f.color.slice(1), 16)] : [])]),
    };
  });
}
