// Vista previa isométrica de una casa prefabricada: cajas de colores pintadas de atrás hacia delante.
import { BLOCKS, FURNITURE_BY_ID } from '../data/build';
import type { Prefab } from '../types';
import { tint } from './art';
import { BLOCK_COLORS } from './colors';

const DEFS = new Map<string, (typeof BLOCKS)[number]>(BLOCKS.map(d => [d.id, d]));
type Box = [x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, color: string, alpha: number];
/** Mitad alta de una escalera según rot (x0, z0, x1, z1): con rot=0 queda en −Z. */
const HIGH = [[0, 0, 1, 0.5], [0, 0, 0.5, 1], [0, 0.5, 1, 1], [0.5, 0, 1, 1]];

export function drawPrefab(cv: HTMLCanvasElement, p: Prefab, w: number, h: number) {
  const scale = Math.min(2, devicePixelRatio || 1);
  cv.width = w * scale;
  cv.height = h * scale;
  const g = cv.getContext('2d');
  if (!g) return;
  const key = (x: number, y: number, z: number) => `${x},${y},${z}`;
  const full = new Set(p.blocks.filter(b => { const d = DEFS.get(b.id); return d?.shape === 'cube' && !d.glass; }).map(b => key(b.x, b.y, b.z)));
  const boxes: Box[] = [];
  for (const { x, y, z, id, rot = 0 } of p.blocks) {
    // La cámara mira desde +X +Y +Z: lo que queda tapado por esos tres lados no se ve.
    if (full.has(key(x + 1, y, z)) && full.has(key(x, y + 1, z)) && full.has(key(x, y, z + 1))) continue;
    const d = DEFS.get(id), c = BLOCK_COLORS[id] ?? '#c9ced8', a = d?.glass ? 0.6 : 1;
    if (d?.shape === 'cube' || !d) boxes.push([x, y, z, x + 1, y + 1, z + 1, c, a]);
    else {
      boxes.push([x, y, z, x + 1, y + 0.5, z + 1, c, a]);
      if (d.shape === 'stairs') { const [hx, hz, kx, kz] = HIGH[rot]; boxes.push([x + hx, y + 0.5, z + hz, x + kx, y + 1, z + kz, c, a]); }
    }
  }
  for (const f of p.furniture) {
    const d = FURNITURE_BY_ID.get(f.id);
    if (!d) continue;
    const [sx, sy, sz] = f.rot % 2 ? [d.size[2], d.size[1], d.size[0]] : d.size;
    boxes.push([f.x - sx / 2, f.y, f.z - sz / 2, f.x + sx / 2, f.y + sy, f.z + sz / 2, f.color ?? d.color, 1]);
  }
  if (!boxes.length) return;
  const depth = (b: Box) => b[0] + b[3] + b[1] + b[4] + b[2] + b[5];
  boxes.sort((a, b) => depth(a) - depth(b));
  const X = (x: number, z: number) => (x - z) * 0.866, Y = (x: number, y: number, z: number) => (x + z) * 0.5 - y;
  let l = Infinity, r = -Infinity, t = Infinity, b = -Infinity;
  for (const [x0, y0, z0, x1, y1, z1] of boxes) {
    l = Math.min(l, X(x0, z1)); r = Math.max(r, X(x1, z0)); t = Math.min(t, Y(x0, y1, z0)); b = Math.max(b, Y(x1, y0, z1));
  }
  const k = Math.min((w - 12) / (r - l), (h - 12) / (b - t));
  g.setTransform(scale * k, 0, 0, scale * k, scale * (w / 2 - (k * (l + r)) / 2), scale * (h / 2 - (k * (t + b)) / 2));
  g.lineWidth = 0.6 / k;
  g.lineJoin = 'round';
  const quad = (c: string, ...pts: number[]) => {
    g.beginPath();
    for (let i = 0; i < pts.length; i += 3) g.lineTo(X(pts[i], pts[i + 2]), Y(pts[i], pts[i + 1], pts[i + 2]));
    g.closePath();
    g.fillStyle = g.strokeStyle = c;
    g.fill();
    g.stroke();
  };
  for (const [x0, y0, z0, x1, y1, z1, c, a] of boxes) {
    g.globalAlpha = a;
    quad(tint(c, 0.16), x0, y1, z0, x1, y1, z0, x1, y1, z1, x0, y1, z1);
    quad(tint(c, -0.08), x0, y0, z1, x1, y0, z1, x1, y1, z1, x0, y1, z1);
    quad(tint(c, -0.26), x1, y0, z0, x1, y0, z1, x1, y1, z1, x1, y1, z0);
  }
}
