// Datos puros de la isla: relieve, props, colisiones, estrellas y circuito. Sin Three.js, para poder comprobarlos con Node.
import { BRIDGE, LOT } from '../data/build';
import { NPCS } from '../data/npcs';
import type { ZoneId } from '../types';

/** Rejilla de celdas de 2 m. La isla principal está centrada en el origen; el islote de la parcela queda al oeste. */
export const CELL = 2, NX = 98, NZ = 72, X0 = -124, Z0 = -72, SIZE_X = NX * CELL, SIZE_Z = NZ * CELL;
export const STEP_H = 0.35, FLOOR = -5, WATER = -1.2, KILL_Y = -4;
const VOID = -99;

export interface Item { p: string; x: number; y: number; z: number; yaw: number; s: number; tint?: string }
export interface Box { x0: number; y0: number; z0: number; x1: number; y1: number; z1: number; bounce?: number; color?: string }
export interface Hop {
  p: 'platform' | 'cloud_platform' | 'ground' | 'tower';
  x: number; z: number; top: number; w: number; tint?: string;
  bounce?: number;
  /** Vaivén senoidal: amplitud por eje y periodo en segundos. */
  move?: { x: number; y: number; z: number; period: number };
  cp?: string;
}
export type Kind = 'grass' | 'sand' | 'rock' | 'forest';

const rad = Math.PI / 180;
let seed = 7;
export const rnd = () => {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};

// ------------------------------------------------------------------ relieve
/** Terrazas del cerro: x0, z0, x1, z1, altura en niveles. */
const HILL = [[-22, 28, 16, 54, 6], [-26, 36, -20, 50, 6], [-18, 34, 10, 54, 12], [10, 42, 14, 50, 12], [-14, 40, 6, 54, 18], [-10, 46, 2, 52, 24]];
const cells = new Int8Array(NX * NZ).fill(VOID);
const at = (i: number, j: number) => (i < 0 || j < 0 || i >= NX || j >= NZ ? VOID : cells[j * NX + i]);
const ci = (x: number) => Math.floor((x - X0) / CELL), cj = (z: number) => Math.floor((z - Z0) / CELL);
const bump = (x: number, z: number, cx: number, cz: number, h: number, w: number) => h * Math.exp(-((x - cx) ** 2 + (z - cz) ** 2) / w);

for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
  const x = X0 + (i + 0.5) * CELL, z = Z0 + (j + 0.5) * CELL;
  const a = Math.atan2(z, x), r = Math.hypot(x, z);
  const R = 57 + 2 * Math.sin(3 * a + 1) + 1.5 * Math.sin(5 * a);
  let L = VOID;
  if (r < R) L = 0;
  const bz = z + 1.5 * Math.sin(x * 0.18);
  if (L === 0 && z < -26) L = bz > -30 ? 0 : bz > -34 ? -1 : bz > -39 ? -2 : bz > -45 ? -3 : bz > -50 ? -4 : VOID;
  if (x > 30 && z > 26) L = VOID; // hueco sobre el mar para la Torre de Nubes
  if (L === 0 && Math.abs(x + 38) < 13 && Math.abs(z + 2) < 17) L = 1;
  if (L === 0) L = Math.round(bump(x, z, 47, -13, 3, 90) + bump(x, z, 30, 13, 2, 60) + bump(x, z, 27, -20, 1.6, 40) + bump(x, z, -20, -20, 1.6, 50) + bump(x, z, -32, 24, 2, 50));
  cells[j * NX + i] = L;
}
for (const [x0, z0, x1, z1, h] of HILL) for (let j = cj(z0); j < cj(z1); j++) for (let i = ci(x0); i < ci(x1); i++) cells[j * NX + i] = h;
for (let j = cj(-70); j < cj(-60); j++) for (let i = ci(16); i < ci(28); i++) if (!((i === ci(16) || i === ci(28) - 1) && (j === cj(-70) || j === cj(-60) - 1))) cells[j * NX + i] = -2; // islote
// Orilla rocosa un escalón por debajo de la hierba.
const shore: number[] = [];
for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
  const x = X0 + (i + 0.5) * CELL, z = Z0 + (j + 0.5) * CELL;
  if (at(i, j) < 0 || at(i, j) > 3 || (x > 24 && z > 20)) continue;
  if (at(i + 1, j) === VOID || at(i - 1, j) === VOID || at(i, j + 1) === VOID || at(i, j - 1) === VOID) shore.push(j * NX + i);
}
for (const k of shore) cells[k] = -2;
// Islote de la parcela: LOT plano, un borde de hierba alrededor y una orilla irregular de roca y arena.
{
  const g = { x0: LOT.x0 - 2, x1: LOT.x1 + 4, z0: LOT.z0 - 2, z1: LOT.z1 + 2 };
  for (let j = 0; j < NZ; j++) for (let i = 0; i < 32; i++) {
    const x = X0 + (i + 0.5) * CELL, z = Z0 + (j + 0.5) * CELL;
    const dx = Math.max(g.x0 - x, x - g.x1, 0), dz = Math.max(g.z0 - z, z - g.z1, 0), d = Math.hypot(dx, dz);
    const a = Math.atan2(z + 2, x + 85), wob = Math.sin(a * 5 + 1) + Math.sin(a * 9);
    if (d === 0) cells[j * NX + i] = 0;
    else if (x < -62 && d < (x > g.x1 ? 1.5 : 3.1 + wob * 1.3)) cells[j * NX + i] = z < g.z0 || x < g.x0 ? (d < 1.5 ? -2 : -3) : -2;
  }
  // Rellano del pueblo a la altura del puente
  for (let j = cj(-6); j < cj(2); j++) for (let i = ci(-54); i < ci(-50); i++) if (at(i, j) < 0) cells[j * NX + i] = 0;
  // El tablero del puente termina en LOT: bajo él, el suelo queda un escalón más abajo.
  for (let j = cj(BRIDGE.z0); j < cj(BRIDGE.z1); j++) for (let i = ci(LOT.x1); i < ci(LOT.x1 + 6); i++) if (at(i, j) !== VOID) cells[j * NX + i] = at(i, j) === 0 ? -1 : -2;
}

export const level = (i: number, j: number) => at(i, j);
export const isVoid = (l: number) => l === VOID;
/** Altura del terreno bajo un punto (FLOOR si es mar). */
export function groundY(x: number, z: number) {
  const l = at(ci(x), cj(z));
  return l === VOID ? FLOOR : l * STEP_H;
}
export function kindAt(x: number, z: number): Kind {
  const l = at(ci(x), cj(z));
  if (z < -28 && l < 0) return 'sand';
  if (x < -62 && l < 0) return z < LOT.z0 || x < LOT.x0 - 2 ? 'sand' : 'rock';
  if (l === -2) return 'rock';
  return x > 20 && z < 22 ? 'forest' : 'grass';
}

// ------------------------------------------------------------------ escaleras y cimientos (se dibujan tal cual son)
export const EXTRA: Box[] = [];
function stairs(x0: number, x1: number, z: number, base: number) {
  for (let i = 1; i <= 5; i++) EXTRA.push({ x0, x1, y0: base, y1: base + i * STEP_H, z0: z - 0.6 * (6 - i), z1: z - 0.6 * (5 - i), color: i % 2 ? '#efe6fb' : '#d9cbf2' });
}
stairs(-2, 2, 28, 0);
stairs(-14, -10, 34, 2.1);
stairs(0, 4, 40, 4.2);
stairs(-8, -4, 46, 6.3);
/** Huella de cada escalera del cerro. */
export const HILL_STAIRS = [[-2, 2, 28], [-14, -10, 34], [0, 4, 40], [-8, -4, 46]].map(([x0, x1, z]) => ({ x0, x1, z0: z - 3, z1: z }));
export const TOWER = { x: 40, z: 36, top: 25.6 };
EXTRA.push({ x0: 37.35, x1: 42.65, z0: 33.35, z1: 38.65, y0: FLOOR, y1: 0, color: '#b9a9dd' });

// ------------------------------------------------------------------ caminos (se pintan en el suelo)
export const PATHS: { w: number; pts: [number, number][] }[] = [
  { w: 4.4, pts: [[0, 6], [0, 26]] },
  { w: 3.6, pts: [[-6, 0], [-18, 1.5], [-27, -1], [-42, -2]] },
  { w: 3.6, pts: [[0, -6], [1, -18], [-3, -27], [-8, -35]] },
  { w: 3.4, pts: [[6, 0], [17, -1.5], [28, -7], [40, -6], [48, -12]] },
  { w: 3.4, pts: [[7, 7], [15, 15], [21, 23], [27, 30]] },
  { w: 2.6, pts: [[-36, -10], [-36, 7]] },
];
export function pathDist(x: number, z: number) {
  let d = 1e9;
  for (const { w, pts } of PATHS) for (let i = 1; i < pts.length; i++) {
    const [ax, az] = pts[i - 1], [bx, bz] = pts[i];
    const t = Math.max(0, Math.min(1, ((x - ax) * (bx - ax) + (z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2)));
    d = Math.min(d, Math.hypot(x - ax - t * (bx - ax), z - az - t * (bz - az)) - w / 2);
  }
  return d;
}

// ------------------------------------------------------------------ circuito
const TINTS = ['#ff7d8c', '#ffa85c', '#ffd95e', '#97e27a', '#5cdcdc', '#74a6ff', '#b78aff'];
export const COURSE: Hop[] = [{ p: 'ground', x: 28, z: 30, top: 0, w: 4, cp: 'Torre de Nubes: ¡a saltar!' }];
{
  const ring = (deg: number, top: number, p: 'platform' | 'cloud_platform', o: Partial<Hop> = {}) => COURSE.push({
    p, x: TOWER.x + 8 * Math.cos(deg * rad), z: TOWER.z + 8 * Math.sin(deg * rad), top, w: p === 'platform' ? 3 : 3.4,
    tint: p === 'platform' ? TINTS[(COURSE.length - 1) % 7] : undefined, ...o,
  });
  const tan = (deg: number, a: number, period: number) => ({ x: -Math.sin(deg * rad) * a, y: 0, z: Math.cos(deg * rad) * a, period });
  ring(225, 0.8, 'platform');
  ring(265, 1.6, 'platform');
  ring(305, 2.4, 'platform');
  ring(345, 3.2, 'cloud_platform');
  ring(25, 4, 'platform');
  ring(65, 4.8, 'cloud_platform');
  ring(105, 5.6, 'platform');
  ring(145, 6.4, 'platform');
  ring(185, 7, 'cloud_platform', { w: 4.2, cp: '¡Punto de control 1!' });
  ring(225, 7.4, 'platform', { bounce: 15.5 });
  ring(262, 11, 'cloud_platform');
  ring(303, 11.6, 'platform', { move: tan(303, 1.4, 6) });
  ring(345, 12.2, 'platform');
  ring(25, 13, 'cloud_platform');
  ring(65, 14.9, 'platform', { move: { x: 0, y: 1.7, z: 0, period: 7 } });
  ring(105, 17, 'platform');
  ring(145, 17.7, 'cloud_platform');
  ring(185, 18.4, 'cloud_platform', { w: 4.2, cp: '¡Punto de control 2!' });
  ring(225, 19.2, 'platform');
  ring(265, 20, 'cloud_platform');
  ring(305, 20.7, 'platform', { move: tan(305, 1.3, 6.5) });
  ring(345, 21.4, 'platform');
  ring(25, 22, 'platform', { bounce: 16 });
  COURSE.push({ p: 'tower', x: TOWER.x, z: TOWER.z, top: TOWER.top, w: 8, cp: '¡Cima de la Torre de Nubes!' });
}
/** Regreso: nubes en bajada desde la cima sobre el camino de la torre. */
export const DESCENT = [[32.6, 41], [27.2, 39], [22.6, 35.4], [19.4, 30.6], [17.2, 25.2], [15, 19.8]].map(([x, z], i): Hop => ({ p: 'cloud_platform', x, z, top: 22.6 - 3.3 * i, w: 3.4 }));
/** Piedras hasta el islote. */
export const STONES: Hop[] = [
  { p: 'ground', x: 20, z: -47, top: groundY(20, -47), w: 2 },
  ...[[20, -50.5], [22, -54], [21, -57.6]].map(([x, z], i): Hop => ({ p: 'platform', x, z, top: -0.6, w: 2.1, tint: TINTS[i * 2] })),
  { p: 'ground', x: 21, z: -62, top: groundY(21, -62), w: 4 },
];

// ------------------------------------------------------------------ props
export const ITEMS: Item[] = [];
const put = (p: string, x: number, z: number, yaw = 0, s = 1, tint?: string, y?: number) => {
  const r = 0.35 * s;
  const gy = y ?? Math.min(groundY(x - r, z - r), groundY(x + r, z - r), groundY(x - r, z + r), groundY(x + r, z + r));
  const it: Item = { p, x, y: gy, z, yaw: yaw * rad, s, tint };
  ITEMS.push(it);
  return it;
};
// Plaza
put('fountain', 0, 0);
put('arch', 0, 14, 0, 1, '#ffffff'); // con tinte propio: la historia lo apaga y lo enciende
for (const [x, z] of [[-9, 8.8], [9, 8.8], [-9, -8.8], [9, -8.8], [-3.6, 21], [3.6, 21]]) put('lamp', x, z);
put('bench', -7, 10.4, 180); put('bench', 7, 10.4, 180); put('bench', -11, -5.4, 90); put('bench', 11, -5.4, -90);
for (const [x, z, s] of [[-12, 13, 1.15], [12.4, 13, 1.1], [-15.5, 7.5, 0.95], [16, 7, 1], [-14.9, -13.6, 1.05], [10.6, -13.4, 1.1], [-8.5, 19, 0.95], [8.8, 19.6, 1]]) put('tree_blossom', x, z, x * 31, s);
/** Señales con texto; la flecha apunta hacia +X local. */
export const SIGNS: { x: number; z: number; yaw: number; text: string }[] = [
  { x: -11.5, z: 3.6, yaw: 180, text: 'Pueblo' }, { x: 11.5, z: 2.8, yaw: 0, text: 'Bosque' }, { x: 3.4, z: 10.6, yaw: -70, text: 'Cerro' },
  { x: -2.4, z: -17.5, yaw: 90, text: 'Playa' }, { x: 11.6, z: 8.2, yaw: -45, text: 'Torre' },
];
for (const s of SIGNS) put('sign', s.x, s.z, s.yaw);
// Pueblo
put('house_gable', -44.5, -9.5, 90); put('house_dome', -45.5, 3.2, 90); put('house_tower', -37.5, 10.4, 180); put('shop', -35, -14.4, 0);
put('stall', -28.6, 8, 180);
for (const [x, z] of [[-39.5, -5], [-32.5, 2.4], [-28, -4], [-39.8, 6]]) put('lamp', x, z);
put('bench', -31.6, -5, 180); put('bench', -33, 6.2, 180);
for (const [x, z] of [[-26, -12], [-27.5, 13], [-49, 13], [-49.5, -17]]) put('tree_blossom', x, z, x * 17, 1);
for (let i = 0; i < 4; i++) put('fence', -40.6, -16.6 + i * 1.5, 90);
for (let i = 0; i < 5; i++) put('fence', -27, 3.4 + i * 1.5, 90);
put('ball', -31, 9.6, 40);
// Bosque
put('mushroom_big', 37.4, -1.2, 0, 0.75); put('mushroom_big', 44.6, -15, 0, 0.75);
for (let i = 0; i < 9; i++) put('mushroom', 41 + Math.cos(i * 0.7) * 3.6, -6 + Math.sin(i * 0.7) * 3.2, i * 50, 0.7 + (i % 3) * 0.25);
// Playa
for (const [x, z, y, s] of [[-24, -33, 20, 1], [-19, -37, 150, 1.1], [-29, -36, 260, 0.9], [12, -35, 200, 1.1], [24, -33, 80, 1], [30, -36, 330, 1.05], [2, -32, 60, 0.95], [18, -66, 120, 1]]) put('palm', x, z, y, s);
for (const [x, z] of [[-15, -38.5], [8, -39.5], [20, -38]]) { put('umbrella', x, z, x * 9); put('towel', x + 1.7, z - 0.4, 12); put('towel', x - 1.7, z - 0.2, -8); }
put('sandcastle', 14.5, -41.4, 0); put('ball', 4.4, -38.5, 0); put('sandcastle', 24, -62.5, 0, 0.9);
for (let i = 0; i < 4; i++) put('dock', -8, -39 - i * 6, 0, 1, undefined, -0.55);
put('boat', -4.8, -54, 0, 1, undefined, WATER - 0.05);
// Cerro
const CR = ['#ff8fd0', '#9d8bff', '#6fe3ff', '#8dffd0', '#ffd98a', '#c79bff'];
put('crystal_big', -4, 50.2, 20, 1.15, '#a99aff'); put('crystal_big', 11.5, 47, 80, 0.75, '#7fe4ff'); put('crystal_big', -20.5, 45, 200, 0.7, '#ff9bd6');
for (const [x, z, s] of [[-6, 29.6, 1.1], [5, 29.4, 0.9], [13.5, 31, 1.5], [-19.5, 31.5, 1.4], [-4.5, 35.6, 1.1], [7.6, 36.4, 1.4], [-16.4, 39, 1.2], [-11.5, 42, 1.3], [4.6, 44, 1.1], [-9, 47, 0.8], [1, 47, 0.8], [-24, 38.5, 1.2], [13, 52, 1.4], [-3.6, 26.6, 0.8], [3.7, 26.4, 0.9]]) put('crystal', x, z, x * 40, s, CR[Math.abs(Math.round(x * 3)) % 6]);
for (const [x, z] of [[10, 33], [-17, 35.9], [8, 41.5], [-12.4, 51.6]]) put('tree_blossom', x, z, x * 20, 0.85);
put('bench', -8.4, 49.5, 90);
// Torre
put('tower', TOWER.x, TOWER.z, 0, 1, undefined, 0);
put('trophy', TOWER.x, TOWER.z, 180, 1.2, undefined, TOWER.top);

/** Trampolines sueltos: x, z, impulso. */
export const PADS: { x: number; z: number; y: number; v: number }[] = [[-29.9, -13, 15], [6.4, 14, 17.2], [19, 30.5, 15]].map(([x, z, v]) => ({ x, z, y: groundY(x, z), v }));
for (const h of COURSE) if (h.bounce) PADS.push({ x: h.x, z: h.z, y: h.top, v: h.bounce });
for (const b of PADS) ITEMS.push({ p: 'bounce_pad', x: b.x, y: b.y, z: b.z, yaw: 0, s: 1 });

// ------------------------------------------------------------------ estrellas (centro)
export const STARS: { x: number; y: number; z: number }[] = [];
const star = (x: number, z: number, h = 1.1, y?: number) => STARS.push({ x, z, y: y ?? groundY(x, z) + h });
star(-6.5, -6.5); star(6.5, 4.5); star(0, 14, 0, 7.6); star(-10.2, 5.4); star(0, 23);
star(-35, -14.4, 0, 0.35 + 3.8 + 1); star(-42.5, 9.6); star(-49.6, -3); star(-28.6, 10.6);
star(37.4, -1.2, 5); star(44.6, -15, 5); star(41, -6); star(52, 2); star(30, 16); star(27, -21);
star(-8, -58.6, 0, 0.75); star(-4.8, -54.8, 0, 0.2); star(24, -66); star(-26, -40.5);
star(13.8, 34, 1.1); star(-24, 47.5); star(-8, 37); star(2.6, 52.6); star(-4, 47.4);
for (const i of [4, 7, 11, 14, 17, 21]) { const h = COURSE[i]; star(h.x, h.z, 0, h.top + 1.1); }
star(TOWER.x - 2.6, TOWER.z + 2.4, 0, TOWER.top + 1.1); star(DESCENT[3].x, DESCENT[3].z, 0, DESCENT[3].top + 1.1);

// ------------------------------------------------------------------ vegetación
// Vegetación repartida con semilla fija
const solidR: Record<string, number> = { house_gable: 5, house_dome: 5, house_tower: 5, shop: 5.4, stall: 2.6, fountain: 13.6, arch: 6.5, crystal_big: 3, bounce_pad: 2, lamp: 1.2, bench: 2, sign: 1.8, mushroom_big: 2.6, umbrella: 3, dock: 4 };
const flat = (x: number, z: number, r: number) => {
  const y = groundY(x, z);
  return [[r, 0], [-r, 0], [0, r], [0, -r]].every(([a, b]) => Math.abs(groundY(x + a, z + b) - y) < 0.36);
};
function scatter(names: string[], count: number, box: [number, number, number, number], gap: number, path: number, r: number, ok: (x: number, z: number) => boolean, s0 = 0.8, s1 = 1.25) {
  for (let n = 0, tries = 0; n < count && tries < count * 40; tries++) {
    const x = box[0] + rnd() * (box[2] - box[0]), z = box[1] + rnd() * (box[3] - box[1]);
    const name = names[Math.floor(rnd() * names.length)], s = s0 + rnd() * (s1 - s0), yaw = rnd() * 360;
    if (!ok(x, z) || pathDist(x, z) < path || !flat(x, z, r)) continue;
    if (STARS.some(o => Math.hypot(o.x - x, o.z - z) < 1.2)) continue;
    if (EXTRA.some(e => x > e.x0 - 1.5 && x < e.x1 + 1.5 && z > e.z0 - 1.5 && z < e.z1 + 1.5)) continue;
    if (ITEMS.some(o => Math.hypot(o.x - x, o.z - z) < Math.max(gap, o.p.startsWith('tree') ? Math.min(gap, 1.4) : 0, solidR[o.p] ?? 0))) continue;
    put(name, x, z, yaw, s);
    n++;
  }
}
const grassy = (x: number, z: number) => { const k = kindAt(x, z); return (k === 'grass' || k === 'forest') && groundY(x, z) > -0.1; };
const wood = (x: number, z: number) => kindAt(x, z) === 'forest' && Math.hypot(x - 41, z + 6) > 6.5 && groundY(x, z) > -0.1;
scatter(['tree_pine', 'tree_pine', 'tree_round', 'tree_teal'], 46, [21, -30, 56, 21], 4, 1.8, 0.8, wood, 0.85, 1.35);
scatter(['tree_round', 'tree_teal', 'tree_pine'], 16, [-34, 17, -8, 36], 4.4, 2.4, 0.8, (x, z) => grassy(x, z) && z < 34 && groundY(x, z) < 1.5);
scatter(['tree_round', 'tree_teal', 'tree_round'], 14, [-30, -29, 20, -15], 5, 2.4, 0.8, grassy);
scatter(['rock_a', 'rock_b'], 14, [-54, -30, 54, 54], 5, 1.4, 0.8, grassy, 0.7, 1.4);
scatter(['rock_a', 'rock_b'], 10, [-36, -47, 38, -32], 6, 1.5, 0.8, (x, z) => kindAt(x, z) === 'sand', 0.7, 1.3);
scatter(['bush'], 34, [-54, -30, 56, 54], 2.4, 0.9, 0.7, grassy, 0.8, 1.3);
scatter(['flowers_pink', 'flowers_sun', 'flowers_blue'], 72, [-54, -30, 56, 54], 1.1, 0.35, 0.5, grassy, 0.9, 1.4);
scatter(['mushroom'], 14, [22, -28, 54, 20], 1.4, 0.4, 0.5, wood, 0.5, 1.1);
scatter(['grass_tuft'], 220, [-54, -30, 56, 54], 0.7, 0.25, 0.4, grassy, 0.8, 1.6);

// ------------------------------------------------------------------ parcela, puente y rincones de los vecinos
// Va después de la vegetación para no alterar su reparto: aquí solo se despeja lo que estorba.
{
  const lane: [number, number][] = [[-42, -2], [-55, -2]];
  PATHS.push({ w: 3.4, pts: lane });
  const extra = [{ x: -53.4, z: -5.4, yaw: 180, text: 'Tu Parcela' }, { x: -41.7, z: 0.9, yaw: 180, text: 'Tu Parcela' }];
  SIGNS.push(...extra);
  const loose = /^(bush|flowers|grass|rock|mushroom$|tree_(round|teal|pine))/;
  for (let i = ITEMS.length - 1; i >= 0; i--) {
    const o = ITEMS[i], big = /^(rock|tree|bush)/.test(o.p);
    if (!loose.test(o.p)) continue;
    const onLane = o.x < -40 && o.x > -57 && Math.abs(o.z + 2) < (big ? 3.2 : 2.1);
    if (onLane || extra.some(s => Math.hypot(s.x - o.x, s.z - o.z) < 1.6) || NPCS.some(n => Math.hypot(n.x - o.x, n.z - o.z) < (big ? 2.2 : 1.1))) ITEMS.splice(i, 1);
  }
  for (const s of extra) put('sign', s.x, s.z, s.yaw);
  put('bridge', (BRIDGE.x0 + BRIDGE.x1) / 2, (BRIDGE.z0 + BRIDGE.z1) / 2, 0, 1, undefined, LOT.y);
  const { x0, x1, z0, z1 } = LOT, e = 0.95;
  // Esquinas con cerquitas en L y flores a lo largo del borde, siempre por fuera de LOT
  for (const [x, z, sx, sz] of [[x0 - e, z0 - e, 1, 1], [x1 + e, z0 - e, -1, 1], [x0 - e, z1 + e, 1, -1], [x1 + e, z1 + e, -1, -1]]) {
    put('fence', x + sx * 0.8, z, 0); put('fence', x, z + sz * 0.8, 90);
  }
  const F = ['flowers_pink', 'flowers_sun', 'flowers_blue'];
  let n = 0;
  const edge = (x: number, z: number) => { n++; if (n % 5 === 0) put('grass_tuft', x, z, n * 50, 1.3); else put(F[n % 3], x, z, n * 70, 1.05); };
  for (let x = x0 + 2.6; x < x1 - 2; x += 1.75) { edge(x, z0 - 0.8); edge(x, z1 + 0.8); }
  for (let z = z0 + 2.6; z < z1 - 2; z += 1.75) { edge(x0 - 0.8, z); if (z < BRIDGE.z0 - 1.6 || z > BRIDGE.z1 + 1.6) edge(x1 + 0.7, z); }
  for (const z of [BRIDGE.z0 - 1.2, BRIDGE.z1 + 1.2]) put('lamp', x1 + 0.8, z);
  for (const [x, z, yaw, s] of [[-106.6, -8, 190, 1], [-106.4, 9, 170, 0.9], [-94, -21.7, 100, 1.05], [-76, -21.4, 80, 0.9]]) put('palm', x, z, yaw, s);
  put('rock_a', -106.2, 1, 40, 0.9); put('rock_b', -84, -21.6, 10, 1.1); put('rock_b', -90, 17.4, 80, 1.1); put('rock_a', -77, 17.4, 200, 0.8);
}

// ------------------------------------------------------------------ sitio para la muralla y el refugio de la aventura
// Los tramos están en app/packages/core/lib/adventure/siege.dart: aquí solo se quita lo que los atravesaría.
{
  const spots: [number, number, number, number][] = [72, 131, 156, 213, 239, 301, 327].map(d => [Math.sin(d * Math.PI / 180) * 24, Math.cos(d * Math.PI / 180) * 24, 5.2, 1.6]);
  spots.push([-7.5, -16.5, 4.6, 3.6]);
  for (let i = ITEMS.length - 1; i >= 0; i--) {
    const o = ITEMS[i], r = o.p.startsWith('tree') ? 1.5 : /^(bush|rock)/.test(o.p) ? 0.9 : 0.2;
    if (!/^(bush|flowers|grass|rock|mushroom$|tree_(round|teal|pine))/.test(o.p)) continue;
    if (spots.some(([x, z, w, d]) => {
      const a = Math.atan2(-x, -z), dx = o.x - x, dz = o.z - z;
      return Math.abs(dx * Math.cos(a) - dz * Math.sin(a)) < w + r && Math.abs(dx * Math.sin(a) + dz * Math.cos(a)) < d + r;
    })) ITEMS.splice(i, 1);
  }
}

// ------------------------------------------------------------------ colisiones por prop: cajas locales x0,y0,z0,x1,y1,z1
type B6 = [number, number, number, number, number, number];
const sym = (w: number, y0: number, y1: number, d = w): B6 => [-w, y0, -d, w, y1, d];
const archBoxes: B6[] = [];
for (const s of [-1, 1]) {
  const side = (a: number, b: number, y0: number, y1: number, d: number) => archBoxes.push([s > 0 ? a : -b, y0, -d, s > 0 ? b : -a, y1, d]);
  side(2.8, 5.3, 0, 0.75, 0.95);
  side(3.11, 5, 0, 1.6, 0.6);
  for (let y = 0.1; y < 5; y += 0.4) {
    const h = Math.min(4.97, y + 0.2), out = Math.sqrt(25 - h * h), inn = h < 3.11 ? Math.sqrt(3.11 * 3.11 - h * h) : 0;
    side(inn, out, 1.5 + y, Math.min(6.5, 1.9 + y), 0.6);
  }
}
const SOLID: Record<string, B6[]> = {
  tree_round: [sym(0.3, 0, 2.6)], tree_teal: [sym(0.3, 0, 2.6)], tree_blossom: [sym(0.3, 0, 2.6)], tree_pine: [sym(0.28, 0, 1.6)], palm: [sym(0.27, 0, 1.6)],
  rock_a: [sym(0.72, 0, 1.02, 0.6)], rock_b: [sym(0.45, 0, 0.7)], crystal: [sym(0.42, 0, 1.3)], crystal_big: [sym(1.25, 0, 2.6), [-0.95, 2.6, -0.95, 0.8, 5.6, 0.95]],
  lamp: [sym(0.22, 0, 2.85), sym(0.34, 2.85, 3.75)], bench: [[-1, 0, -0.35, 1, 0.5, 0.29], [-1, 0.5, -0.42, 1, 1.05, -0.25]], fence: [[-0.8, 0, -0.09, 0.8, 0.95, 0.07]], sign: [sym(0.14, 0, 1.95)],
  umbrella: [sym(0.09, 0, 2.2)], sandcastle: [sym(0.8, 0, 0.45), sym(0.37, 0.45, 0.95)], ball: [sym(0.28, 0, 0.75)], mushroom_big: [],
  stall: [sym(1.4, 0, 1.04, 0.65), sym(1.5, 2.3, 2.7, 0.95)],
  fountain: [sym(2.75, 0, 0.62, 1.15), sym(1.15, 0, 0.62, 2.75), sym(1.95, 0, 0.62), sym(0.45, 0.62, 1.7), sym(1.3, 1.7, 2.15), sym(0.3, 2.15, 3.8)],
  arch: archBoxes,
  bridge: [[-8, -0.25, -2, 8, 0, 2], [-7.05, 0, 1.63, 7.05, 1.12, 2.05], [-7.05, 0, -2.05, 7.05, 1.12, -1.63]],
  dock: [[-1.5, -0.1, -3, 1.5, 0.2, 3]],
  boat: [[-1.1, -0.4, -2.2, 1.1, 0.31, 1.8], [-1.22, -0.4, -2.2, -1.02, 0.66, 1.2], [1.02, -0.4, -2.2, 1.22, 0.66, 1.2], [-1.1, -0.4, -2.3, 1.1, 0.66, -2.1], [-0.75, -0.4, 1.75, 0.75, 0.66, 2.3], [-0.1, 0.3, 0.5, 0.1, 4.3, 0.7]],
  house_gable: [sym(3.1, 0, 3.1, 2.6), ...[2.95, 2.36, 1.77, 1.18, 0.59].map((d, i): B6 => sym(3.45, 2.75, 3.12 + i * 0.5, d)), [-2.35, 4, -1.45, -1.45, 6.17, -0.55]],
  house_tower: [sym(2.6, 0, 4.3), ...[6.1, 5, 3.9, 2.8, 1.7].map((w, i): B6 => sym(w * 0.46, 4.35 + i * 0.75, 5.14 + i * 0.75))],
  house_dome: [sym(2.9, 0, 2.9, 2.6), sym(3.25, 2.85, 4.08, 2.95), sym(2.65, 4.08, 4.98, 2.35), sym(1.7, 4.98, 5.63, 1.5)],
  shop: [sym(3.3, 0, 3.4, 2.6), sym(3.42, 3.35, 3.8, 2.72), [-1.7, 3.8, 2.15, 1.7, 5.25, 2.45], [-3.2, 2.3, 2.6, 3.2, 2.75, 3.8]],
  tower: [sym(2.6, 0, 23.8), sym(3, 23.8, 24.4), sym(4, 24.4, 25.6)],
  trophy: [sym(0.75, 0, 0.4), sym(0.55, 0.4, 0.75), sym(0.25, 0.75, 1.4), sym(0.75, 1.4, 2.42)],
};
export const BOXES: Box[] = [];
for (const it of ITEMS) {
  const k = Math.round(it.yaw / (Math.PI / 2)), c = [1, 0, -1, 0][((k % 4) + 4) % 4], s = [0, 1, 0, -1][((k % 4) + 4) % 4];
  const add = (b: B6, bounce?: number) => {
    const X = [b[0] * c + b[2] * s, b[3] * c + b[5] * s], Z = [-b[0] * s + b[2] * c, -b[3] * s + b[5] * c];
    BOXES.push({ x0: it.x + Math.min(...X) * it.s, x1: it.x + Math.max(...X) * it.s, z0: it.z + Math.min(...Z) * it.s, z1: it.z + Math.max(...Z) * it.s, y0: it.y + b[1] * it.s, y1: it.y + b[4] * it.s, bounce });
  };
  if (it.p === 'mushroom_big') add(sym(1.0, 0, 2.05), 14);
  else for (const b of SOLID[it.p] ?? []) add(b);
}
for (const b of PADS) BOXES.push({ x0: b.x - 0.95, x1: b.x + 0.95, z0: b.z - 0.95, z1: b.z + 0.95, y0: b.y, y1: b.y + 0.35, bounce: b.v });
BOXES.push(...EXTRA);

/** Une celdas de igual altura en rectángulos grandes. */
export const TERRAIN: Box[] = [];
{
  const used = new Uint8Array(NX * NZ);
  for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
    const l = at(i, j);
    if (l === VOID || used[j * NX + i]) continue;
    let w = 1, h = 1;
    while (i + w < NX && at(i + w, j) === l && !used[j * NX + i + w]) w++;
    grow: while (j + h < NZ) {
      for (let k = 0; k < w; k++) if (at(i + k, j + h) !== l || used[(j + h) * NX + i + k]) break grow;
      h++;
    }
    for (let b = 0; b < h; b++) for (let a = 0; a < w; a++) used[(j + b) * NX + i + a] = 1;
    TERRAIN.push({ x0: X0 + i * CELL, x1: X0 + (i + w) * CELL, z0: Z0 + j * CELL, z1: Z0 + (j + h) * CELL, y0: FLOOR, y1: l * STEP_H });
  }
}
/** Grosor de colisión de cada plataforma, igual que el modelo. */
export const hopThickness = (h: Hop) => (h.p === 'platform' ? 0.6 * (h.w / 3) : 0.75 * (h.w / 3.4));

// ------------------------------------------------------------------ zonas
export interface Zone { id: ZoneId; label: string; x: number; z: number; /** Altura del punto si no es la del terreno. */ y?: number; has(x: number, z: number): boolean }
const land = (x: number, z: number) => groundY(x, z) > FLOOR;
/** La primera es la torre: su zona incluye el aire alrededor de las plataformas. Las demás exigen tierra debajo. */
export const ZONES: Zone[] = [
  { id: 'torre', label: 'Torre de Nubes', x: 28, z: 30, has: (x, z) => x > 24 && z > 25 && Math.hypot(x - TOWER.x, z - TOWER.z) < 18 },
  { id: 'parcela', label: 'Tu Parcela', x: LOT.x1 + 2, z: (BRIDGE.z0 + BRIDGE.z1) / 2, y: LOT.y, has: (x, z) => x < -65.5 && land(x, z) },
  { id: 'cerro', label: 'Cerro de Cristal', x: 0, z: 22, has: (x, z) => z > 21 && x < 17 && land(x, z) },
  { id: 'playa', label: 'Playa Sol', x: 0, z: -30, has: (x, z) => z < -29.5 && land(x, z) },
  { id: 'pueblo', label: 'Pueblo Colorín', x: -29, z: -1, has: (x, z) => x < -25 && Math.abs(z + 2) < 17 && land(x, z) },
  { id: 'bosque', label: 'Bosque Seta', x: 25, z: -5, has: (x, z) => x > 21.5 && z < 21 && land(x, z) },
  { id: 'plaza', label: 'Plaza Arcoíris', x: 0, z: -9, has: (x, z) => x * x + z * z < 196 },
];
export const SPAWN = { x: 0, z: -9.5 };
export const SHOWCASE = { x: 1.5, z: -9 };
