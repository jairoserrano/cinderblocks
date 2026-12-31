// Dónde se puede construir. Sin Three.js, para comprobarlo con Node.
import { BRIDGE, LOT } from '../data/build';
import { NPCS } from '../data/npcs';
import { BOXES, COURSE, DESCENT, EXTRA, FLOOR, HILL_STAIRS, ITEMS, PADS, SHOWCASE, SPAWN, STARS, STONES, TOWER, ZONES, groundY, type Box } from './layout';

/** Zonas reservadas: cilindro o caja en planta, entre dos alturas. */
export interface Keep { x0: number; x1: number; z0: number; z1: number; r?: number; y0: number; y1: number; why: string }
export const keep: Keep[] = [];
const disc = (x: number, z: number, r: number, why: string, y0 = -9, y1 = 99) => keep.push({ x0: x - r, x1: x + r, z0: z - r, z1: z + r, r, y0, y1, why });
const rect = (x0: number, z0: number, x1: number, z1: number, why: string, y0 = -9, y1 = 99) => keep.push({ x0, x1, z0, z1, y0, y1, why });

rect(BRIDGE.x0, BRIDGE.z0 - 1, BRIDGE.x1 + 1.5, BRIDGE.z1 + 1, 'El puente debe quedar libre.');
rect(LOT.x1, LOT.z0, LOT.x1 + 4, LOT.z1, 'Esta entrada es para tus visitas.');
disc(SPAWN.x, SPAWN.z, 4, 'Por aquí llega la gente nueva.');
rect(SHOWCASE.x - 3, SHOWCASE.z - 7, SHOWCASE.x + 3, SHOWCASE.z + 3, 'Por aquí llega la gente nueva.');
for (const n of NPCS) disc(n.x, n.z, 2.4, `Deja espacio para ${n.name}.`);
for (const s of HILL_STAIRS) rect(s.x0 - 0.5, s.z0 - 2, s.x1 + 0.5, s.z1 + 2, 'Aquí taparías la escalera.');
disc(TOWER.x, TOWER.z, 13, 'La ruta de la torre debe quedar libre.');
disc(COURSE[0].x, COURSE[0].z, 4, 'La ruta de la torre debe quedar libre.');
for (const h of DESCENT) disc(h.x, h.z, 3, 'Las nubes necesitan este espacio.', h.top - 3, h.top + 6);
for (const h of STONES) disc(h.x, h.z, 2.5, 'Aquí se salta hacia el islote.');
for (const b of PADS) disc(b.x, b.z, 2.2, 'Aquí se rebota. ¡Déjalo libre!');
for (const z of ZONES) if (z.id !== 'parcela') disc(z.x, z.z, 2.2, 'Este es un punto de llegada.', (z.y ?? groundY(z.x, z.z)) - 1, (z.y ?? groundY(z.x, z.z)) + 5);
// Frente de cada casa: 3 m delante de la fachada (+Z local)
for (const it of ITEMS) {
  const front = it.p === 'shop' ? 6 : it.p.startsWith('house') ? 5.6 : it.p === 'stall' ? 3 : 0;
  if (!front) continue;
  const s = Math.round(Math.sin(it.yaw)), c = Math.round(Math.cos(it.yaw)), w = it.p === 'shop' ? 3.4 : it.p === 'stall' ? 1.5 : 2.4;
  const ax = it.x - w * Math.abs(c), bx = it.x + w * Math.abs(c), az = it.z - w * Math.abs(s), bz = it.z + w * Math.abs(s);
  rect(Math.min(ax, it.x + front * s), Math.min(az, it.z + front * c), Math.max(bx, it.x + front * s), Math.max(bz, it.z + front * c), 'Taparías la puerta.');
}
const stairs = new Set<Box>(EXTRA);

const hits = (k: Keep, x: number, y: number, z: number) => {
  if (x + 1 <= k.x0 || x >= k.x1 || z + 1 <= k.z0 || z >= k.z1 || y + 1 <= k.y0 || y >= k.y1) return false;
  if (!k.r) return true;
  const cx = (k.x0 + k.x1) / 2, cz = (k.z0 + k.z1) / 2;
  return Math.hypot(Math.max(x - cx, 0, cx - x - 1), Math.max(z - cz, 0, cz - z - 1)) < k.r;
};

/** Motivo por el que no se puede construir en la celda, o null. */
export function buildRule(x: number, y: number, z: number, starTaken: (i: number) => boolean): string | null {
  if (x >= LOT.x0 && x < LOT.x1 && z >= LOT.z0 && z < LOT.z1) return y >= LOT.y ? null : 'Ahí abajo ya hay suelo.';
  for (const k of keep) if (hits(k, x, y, z)) return k.why;
  let ground = Infinity;
  for (const [a, b] of [[0.02, 0.02], [0.98, 0.02], [0.02, 0.98], [0.98, 0.98]]) {
    const g = groundY(x + a, z + b);
    if (g <= FLOOR) return 'Sobre el mar no se puede construir.';
    ground = Math.min(ground, g);
  }
  if (y + 1 <= ground + 0.1) return 'Ahí abajo ya hay suelo.';
  for (let i = 0; i < STARS.length; i++) {
    const s = STARS[i];
    if (!starTaken(i) && Math.abs(s.x - x - 0.5) < 1.8 && Math.abs(s.z - z - 0.5) < 1.8 && s.y - y < 3 && s.y - y > -2) return 'Hay una estrella muy cerca.';
  }
  for (const b of BOXES) if (!stairs.has(b) && x + 0.95 > b.x0 && x + 0.05 < b.x1 && y + 0.95 > b.y0 && y + 0.05 < b.y1 && z + 0.95 > b.z0 && z + 0.05 < b.z1) return 'Ahí ya hay algo.';
  return null;
}
