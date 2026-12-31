import { BufferGeometry, CanvasTexture, Color, Float32BufferAttribute, Mesh, MeshLambertMaterial, SRGBColorSpace } from 'three';
import { CELL, EXTRA, FLOOR, ITEMS, NX, NZ, PATHS, SIZE_X, SIZE_Z, STEP_H, X0, Z0, groundY, isVoid, kindAt, level, rnd } from './layout';

const K = 2048 / 144, W = Math.round(SIZE_X * K), H = Math.round(SIZE_Z * K); // píxeles por metro y tamaño del lienzo
const px = (x: number) => (x - X0) * K, pz = (z: number) => (z - Z0) * K;
const SKIRT: Record<string, [string, string]> = { grass: ['#3f9f33', '#52b83c'], forest: ['#2f8a3c', '#3d9f42'], sand: ['#e8c787', '#f2d79a'], rock: ['#a898d2', '#b9a9dd'] };
/** Estratos pastel de los acantilados, por altura. */
const STRATA = ['#8f86cf', '#a58fe0', '#c79ae6', '#e8a3d8', '#f2b3c6', '#f5cba8', '#cfe0a0', '#92dcc0', '#86cfe8', '#98b2f0'];
const CREAM = '#fff6e6';
const RINGS = ['#ff7488', CREAM, '#ffa552', CREAM, '#ffd84f', CREAM, '#8bdc6a', '#5cd6d6', '#74a4ff', '#b388ff'];

/** Pinta el suelo visto desde arriba: hierba, arena, caminos y oclusión suave alrededor de props y muros. */
function paint() {
  const cv = document.createElement('canvas');
  cv.width = W;
  cv.height = H;
  const g = cv.getContext('2d')!;
  g.fillStyle = '#e8c787';
  g.fillRect(0, 0, W, H);
  const c = CELL * K;
  for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
    const l = level(i, j);
    if (isVoid(l)) continue;
    const x = X0 + (i + 0.5) * CELL, z = Z0 + (j + 0.5) * CELL, k = kindAt(x, z), odd = (i + j) & 1;
    g.fillStyle = k === 'sand' ? (l <= -4 ? '#d8c48f' : l === -3 ? (odd ? '#e9cc8d' : '#e5c686') : odd ? '#fbdc92' : '#f7d486')
      : k === 'rock' ? (odd ? '#bcaee2' : '#b3a4da')
      : k === 'forest' ? (odd ? '#46ad45' : '#3fa340')
      : l >= 6 ? (odd ? '#5fcc7c' : '#56c273') : odd ? '#62c944' : '#59be3d';
    g.fillRect(i * c, j * c, c + 0.5, c + 0.5);
  }
  // Briznas y motas
  for (let n = 0; n < 12500; n++) {
    const x = X0 + rnd() * SIZE_X, z = Z0 + rnd() * SIZE_Z, k = kindAt(x, z);
    g.fillStyle = k === 'sand' ? (n & 1 ? '#ffeebd' : '#dfc07e') : k === 'rock' ? '#cdc1ee' : n & 1 ? '#86de58' : '#4aa83a';
    const s = 1 + rnd() * 2.6;
    g.globalAlpha = 0.55;
    g.fillRect(px(x), pz(z), s, s * 1.5);
  }
  g.globalAlpha = 1;
  g.lineCap = g.lineJoin = 'round';
  for (const [extra, col] of [[0.5, '#d8bd8c'], [0, '#f3dfb6']] as const) for (const { w, pts } of PATHS) {
    g.strokeStyle = col;
    g.lineWidth = (w + extra) * K;
    g.beginPath();
    pts.forEach(([x, z], i) => (i ? g.lineTo(px(x), pz(z)) : g.moveTo(px(x), pz(z))));
    g.stroke();
  }
  for (const { w, pts } of PATHS) for (let i = 1; i < pts.length; i++) {
    const [ax, az] = pts[i - 1], [bx, bz] = pts[i], L = Math.hypot(bx - ax, bz - az);
    for (let d = 0.4; d < L; d += 1.05) for (const u of [-1, 0, 1]) {
      const o = u * w * 0.31 + (rnd() - 0.5) * 0.3, t = (d + (rnd() - 0.5) * 0.4) / L, r = 0.3 + rnd() * 0.16;
      g.fillStyle = ['#e6cfa2', '#ecd3c4', '#dccbe6', '#e3d8c0'][Math.floor(rnd() * 4)];
      g.beginPath();
      g.roundRect(px(ax + (bx - ax) * t - ((bz - az) / L) * o) - r * K, pz(az + (bz - az) * t + ((bx - ax) / L) * o) - r * K, 2 * r * K, 1.7 * r * K, 5);
      g.fill();
    }
  }
  g.fillStyle = '#c9b6e4';
  g.beginPath();
  g.arc(px(0), pz(0), 13.75 * K, 0, 7);
  g.fill();
  // Sombra de contacto junto a escalones y filo claro en los bordes altos
  for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
    const l = level(i, j);
    if (isVoid(l)) continue;
    for (const [dx, dz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const m = level(i + dx, j + dz), up = m - l;
      if (!up) continue;
      const w = (up > 0 ? (up > 2 ? 1.1 : 0.45) : 0.13) * K;
      const X = i * c, Z = j * c, ex = dx > 0 ? X + c : X, ez = dz > 0 ? Z + c : Z;
      if (up > 0) {
        const gr = g.createLinearGradient(ex, ez, ex - dx * w, ez - dz * w);
        gr.addColorStop(0, `rgba(30,40,90,${up > 2 ? 0.42 : 0.25})`);
        gr.addColorStop(1, 'rgba(30,40,90,0)');
        g.fillStyle = gr;
      } else g.fillStyle = 'rgba(255,255,225,.4)';
      if (dx) g.fillRect(dx > 0 ? X + c - w : X, Z, w, c);
      else g.fillRect(X, dz > 0 ? Z + c - w : Z, c, w);
    }
  }
  const BLOB: Record<string, number> = { tree_round: 1.9, tree_teal: 1.9, tree_blossom: 1.9, tree_pine: 1.6, palm: 0.9, bush: 1.1, rock_a: 1.2, rock_b: 0.9, crystal: 1, crystal_big: 2.4, lamp: 0.5, sign: 0.4, mushroom: 0.6, mushroom_big: 1.4, umbrella: 0.4, ball: 0.5, sandcastle: 1.4, stall: 2, bench: 1.3 };
  for (const it of ITEMS) {
    const big = /house|shop/.test(it.p), r = big ? 4.9 : (BLOB[it.p] ?? 0) * it.s;
    if (!r || it.y > groundY(it.x, it.z) + 0.5) continue;
    const gr = g.createRadialGradient(px(it.x), pz(it.z), big ? 2.4 * K : 0, px(it.x), pz(it.z), r * K);
    gr.addColorStop(0, `rgba(25,45,85,${big ? 0.5 : 0.4})`);
    gr.addColorStop(1, 'rgba(25,45,85,0)');
    g.fillStyle = gr;
    g.fillRect(px(it.x - r), pz(it.z - r), 2 * r * K, 2 * r * K);
  }
  g.fillStyle = '#fff'; // esquina blanca: la usan las caras coloreadas por vértice
  g.fillRect(0, 0, 24, 24);
  const t = new CanvasTexture(cv);
  t.colorSpace = SRGBColorSpace;
  t.flipY = false;
  t.anisotropy = 8;
  return t;
}

/** Una sola malla: tapas por celda, laterales por estratos, escaleras y mosaico de la plaza. */
export function buildTerrain() {
  const pos: number[] = [], nor: number[] = [], uv: number[] = [], col: number[] = [], ix: number[] = [];
  const cache = new Map<string, Color>();
  const C = (h: string) => cache.get(h) ?? cache.set(h, new Color(h)).get(h)!;
  /** Cuadrilátero en orden antihorario visto desde fuera; c0 colorea a,b y c1 c,d. */
  const quad = (p: number[], n: [number, number, number], c0: string, c1 = c0, mapped = false, k0 = 1, k1 = 1) => {
    const b = pos.length / 3;
    pos.push(...p);
    for (let i = 0; i < 4; i++) {
      nor.push(...n);
      if (mapped) uv.push((p[i * 3] - X0) / SIZE_X, (p[i * 3 + 2] - Z0) / SIZE_Z);
      else uv.push(0.004, 0.004);
      const c = C(i < 2 ? c0 : c1), k = i < 2 ? k0 : k1;
      col.push(c.r * k, c.g * k, c.b * k);
    }
    ix.push(b, b + 1, b + 2, b, b + 2, b + 3);
  };
  const top = (x0: number, z0: number, x1: number, z1: number, y: number, c: string, mapped = false) =>
    quad([x0, y, z1, x1, y, z1, x1, y, z0, x0, y, z0], [0, 1, 0], c, c, mapped);
  /** Pared entre dos alturas en el borde (ax,az)-(bx,bz), con normal (nx,nz). */
  const wall = (ax: number, az: number, bx: number, bz: number, y0: number, y1: number, nx: number, nz: number, c0: string, c1 = c0, k0 = 1, k1 = 1) =>
    quad([ax, y0, az, bx, y0, bz, bx, y1, bz, ax, y1, az], [nx, 0, nz], c0, c1, false, k0, k1);

  for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
    const l = level(i, j);
    if (isVoid(l)) continue;
    const x0 = X0 + i * CELL, z0 = Z0 + j * CELL, x1 = x0 + CELL, z1 = z0 + CELL, y = l * STEP_H;
    top(x0, z0, x1, z1, y, '#ffffff', true);
    const kind = kindAt((x0 + x1) / 2, (z0 + z1) / 2), [dark, light] = SKIRT[kind];
    for (const [dx, dz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const m = level(i + dx, j + dz), low = isVoid(m) ? FLOOR : m * STEP_H;
      if (low >= y) continue;
      // Extremos del borde en sentido antihorario visto desde fuera
      const [ax, az, bx, bz] = dx > 0 ? [x1, z1, x1, z0] : dx < 0 ? [x0, z0, x0, z1] : dz > 0 ? [x0, z1, x1, z1] : [x1, z0, x0, z0];
      const drop = y - low;
      if (drop < 0.5) { wall(ax, az, bx, bz, low, y, dx, dz, dark, light); continue; }
      // Reborde de hierba que sobresale un poco
      const o = 0.08, h = kind === 'rock' ? 0.12 : 0.26, tx = Math.sign(bx - ax) * o, tz = Math.sign(bz - az) * o;
      const Ax = ax + dx * o - tx, Az = az + dz * o - tz, Bx = bx + dx * o + tx, Bz = bz + dz * o + tz;
      wall(Ax, Az, Bx, Bz, y - h, y, dx, dz, dark, light);
      quad([Ax, y, Az, Bx, y, Bz, bx + tx, y, bz + tz, ax - tx, y, az - tz], [0, 1, 0], light);
      quad([ax - tx, y - h, az - tz, bx + tx, y - h, bz + tz, Bx, y - h, Bz, Ax, y - h, Az], [0, -1, 0], dark);
      for (let a = low; a < y - h - 1e-4;) {
        const s = Math.floor((a + 10) / 0.7 + 1e-4), b = Math.min(y - h, (s + 1) * 0.7 - 10);
        const c = kind === 'sand' ? '#dcb878' : STRATA[(s + ((i * 7 + j * 13) % 5 === 0 ? 1 : 0)) % STRATA.length];
        wall(ax, az, bx, bz, a, b, dx, dz, c, c, a === low && !isVoid(m) ? 0.62 : 0.92, b >= y - h - 0.01 ? 0.8 : 1);
        a = b;
      }
    }
  }
  for (const e of EXTRA) {
    const c = e.color!;
    top(e.x0, e.z0, e.x1, e.z1, e.y1, c);
    wall(e.x1, e.z1, e.x1, e.z0, e.y0, e.y1, 1, 0, c, c, 0.7, 0.9);
    wall(e.x0, e.z0, e.x0, e.z1, e.y0, e.y1, -1, 0, c, c, 0.7, 0.9);
    wall(e.x0, e.z1, e.x1, e.z1, e.y0, e.y1, 0, 1, c, c, 0.7, 0.9);
    wall(e.x1, e.z0, e.x0, e.z0, e.y0, e.y1, 0, -1, c, c, 0.7, 0.9);
  }
  // Mosaico arcoíris de la plaza, 2 cm sobre el suelo
  const Y = 0.02;
  RINGS.forEach((c, r) => {
    const a = 3.2 + r * 1.03, b = a + 0.97, n = Math.round((2 * Math.PI * a) / 1.25);
    for (let i = 0; i < n; i++) {
      const off = r % 2 ? 0.5 : 0, g0 = 0.035 / a, t0 = ((i + off) / n) * 2 * Math.PI + g0, t1 = ((i + 1 + off) / n) * 2 * Math.PI - g0;
      const s0 = Math.sin(t0), c0 = Math.cos(t0), s1 = Math.sin(t1), c1 = Math.cos(t1), k = 0.9 + ((i * 7 + r * 3) % 5) * 0.025;
      quad([s0 * a, Y, c0 * a, s0 * b, Y, c0 * b, s1 * b, Y, c1 * b, s1 * a, Y, c1 * a], [0, 1, 0], c, c, false, k, k);
    }
  });
  const geo = new BufferGeometry();
  geo.setAttribute('position', new Float32BufferAttribute(pos, 3));
  geo.setAttribute('normal', new Float32BufferAttribute(nor, 3));
  geo.setAttribute('uv', new Float32BufferAttribute(uv, 2));
  geo.setAttribute('color', new Float32BufferAttribute(col, 3));
  geo.setIndex(ix);
  const mesh = new Mesh(geo, new MeshLambertMaterial({ map: paint(), vertexColors: true }));
  mesh.name = 'terreno';
  mesh.receiveShadow = mesh.castShadow = true;
  return mesh;
}
