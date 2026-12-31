// Bloques: datos por trozos de 16³, mallas con caras ocultas y sombra de contacto horneada, rayos y colisiones.
import { BufferAttribute, BufferGeometry, Group, Mesh, MeshStandardMaterial, Vector3 } from 'three';
import { BLOCKS, GRID, LOT, MAX_BLOCKS, blockCode } from '../data/build';
import type { BlockCell, Collider, IVoxels, Rot, VoxelHit } from '../types';
import { blockAtlas, faceTiles, tileCanvas, tileUV } from './blockTextures';

const S = 16, P = S + 2;
const NX = GRID.x1 - GRID.x0, NY = GRID.y1 - GRID.y0, NZ = GRID.z1 - GRID.z0;
const CX = Math.ceil(NX / S), CY = Math.ceil(NY / S), CZ = Math.ceil(NZ / S);
/** Tiempo por frame para lotes grandes; las ediciones sueltas se rehacen siempre en el mismo frame. */
const BUDGET_MS = 4, EDIT_MAX = 8, POP_TIME = 0.2;

// ------------------------------------------------------------------ formas (en medias celdas, 0..2)
type V3 = [number, number, number];
type Box = [number, number, number, number, number, number];
type Side = 'top' | 'side' | 'bottom';
interface Quad {
  normal: V3; face: Side; pos: V3[]; uv: [number, number][];
  /** Subceldas que tapan la cara: [desplazamiento de celda, bit]. */
  cover: [number, number][];
  /** Por esquina, tres subceldas que la oscurecen: lado, lado y diagonal. */
  ao: [number, number][][];
  /** Celda vecina, para vidrio contra vidrio. */
  out: number;
}
/** normal, derecha y arriba vistas desde fuera. */
const DIRS: [V3, V3, V3][] = [
  [[0, 0, 1], [1, 0, 0], [0, 1, 0]], [[0, 0, -1], [-1, 0, 0], [0, 1, 0]], [[1, 0, 0], [0, 0, -1], [0, 1, 0]],
  [[-1, 0, 0], [0, 0, 1], [0, 1, 0]], [[0, 1, 0], [1, 0, 0], [0, 0, -1]], [[0, -1, 0], [1, 0, 0], [0, 0, 1]],
];
const spin = (v: V3, rot: number, c: number): V3 => { let [x, y, z] = v; for (let i = 0; i < rot; i++) [x, z] = [z, c * 2 - x]; return [x, y, z]; };
const cellStep = (dx: number, dy: number, dz: number) => dx + dz * P + dy * P * P;
/** Punto en medias celdas → [desplazamiento de celda, bit de la subcelda]. */
function sub(p: V3): [number, number] {
  const c = p.map(v => Math.floor(v / 2)), s = p.map((v, i) => Math.floor(v - c[i] * 2));
  return [cellStep(c[0], c[1], c[2]), 1 << (s[0] | (s[1] << 1) | (s[2] << 2))];
}
/** Cara de la dirección d en el plano `at` (distancia desde el lado opuesto), rectángulo a0..a1 × b0..b1. */
function quad(d: number, at: number, a0: number, a1: number, b0: number, b1: number, rot: number): Quad {
  const [n, r, u] = DIRS[d];
  const point = (a: number, b: number, o = 0): V3 => spin([0, 1, 2].map(i => {
    if (n[i]) return n[i] > 0 ? at + o : 2 - at - o;
    const k = r[i] ? a * r[i] : b * u[i];
    return r[i] + u[i] > 0 ? k : 2 + k;
  }) as V3, rot, 1);
  const cs: [number, number, number, number][] = [[a0, b0, -1, -1], [a1, b0, 1, -1], [a1, b1, 1, 1], [a0, b1, -1, 1]];
  const cover: [number, number][] = [];
  if (at === 2) for (let a = a0; a < a1; a++) for (let b = b0; b < b1; b++) cover.push(sub(point(a + 0.5, b + 0.5, 0.5)));
  return {
    normal: spin(n, rot, 0), face: d === 4 ? 'top' : d === 5 ? 'bottom' : 'side', cover, out: at === 2 ? cover[0][0] : 0,
    pos: cs.map(c => point(c[0], c[1]).map(v => v / 2) as V3), uv: cs.map(c => [c[0] / 2, c[1] / 2]),
    ao: cs.map(([a, b, i, j]) => [sub(point(a + i / 2, b - j / 2, 0.5)), sub(point(a - i / 2, b + j / 2, 0.5)), sub(point(a + i / 2, b + j / 2, 0.5))]),
  };
}
function shapeQuads(shape: string, r: number): Quad[] {
  if (shape === 'cube') return DIRS.map((_, d) => quad(d, 2, 0, 2, 0, 2, r));
  if (shape === 'slab') return DIRS.map((_, d) => d < 4 ? quad(d, 2, 0, 2, 0, 1, r) : quad(d, d === 4 ? 1 : 2, 0, 2, 0, 2, r));
  return [
    quad(5, 2, 0, 2, 0, 2, r), quad(1, 2, 0, 2, 0, 2, r), quad(0, 2, 0, 2, 0, 1, r), quad(0, 1, 0, 2, 1, 2, r), // base, espalda y dos frentes
    quad(4, 1, 0, 2, 0, 1, r), quad(4, 2, 0, 2, 1, 2, r), // huellas
    quad(2, 2, 0, 2, 0, 1, r), quad(2, 2, 1, 2, 1, 2, r), quad(3, 2, 0, 2, 0, 1, r), quad(3, 2, 0, 1, 1, 2, r), // costados en L
  ];
}
function shapeBoxes(shape: string, rot: number): Box[] {
  if (shape === 'cube') return [[0, 0, 0, 1, 1, 1]];
  const low: Box = [0, 0, 0, 1, 0.5, 1];
  if (shape === 'slab') return [low];
  return [low, ([[0, 0.5, 0, 1, 1, 0.5], [0, 0.5, 0, 0.5, 1, 1], [0, 0.5, 0.5, 1, 1, 1], [0.5, 0.5, 0, 1, 1, 1]] as Box[])[rot]];
}

// ------------------------------------------------------------------ modelos por valor de celda: ((código + 1) << 2) | rot, 0 = vacío
interface Model { quads: Quad[]; uvs: Float32Array; boxes: Box[]; glass: boolean; vary: number; code: number }
const GROUND = (BLOCKS.length + 1) << 2;
const MODELS: (Model | null)[] = new Array(GROUND + 4).fill(null);
/** Subceldas opacas de cada valor (8 bits). El suelo de la parcela oscurece como si fuera bloque. */
const MASK = new Uint8Array(GROUND + 4).fill(0);
MASK[GROUND] = 255;
BLOCKS.forEach((d, code) => {
  const tiles = faceTiles(d.id);
  for (let rot = 0; rot < 4; rot++) {
    const quads = shapeQuads(d.shape, rot), boxes = shapeBoxes(d.shape, rot), uvs = new Float32Array(quads.length * 8), v = ((code + 1) << 2) | rot;
    quads.forEach((q, i) => {
      const [u0, v0, w, h] = tileUV(tiles[q.face]);
      q.uv.forEach(([a, b], k) => { uvs[i * 8 + k * 2] = u0 + a * w; uvs[i * 8 + k * 2 + 1] = v0 + b * h; });
    });
    if (!d.glass) for (let s = 0; s < 8; s++) {
      const x = (s & 1) / 2 + 0.25, y = ((s >> 1) & 1) / 2 + 0.25, z = (s >> 2) / 2 + 0.25;
      if (boxes.some(b => x > b[0] && x < b[3] && y > b[1] && y < b[4] && z > b[2] && z < b[5])) MASK[v] |= 1 << s;
    }
    MODELS[v] = { quads, uvs, boxes, glass: !!d.glass, vary: d.glass || d.glow ? 0 : d.cat === 'color' ? 0.012 : 0.05, code };
  }
});
const codeOf = new Map<string, number>(BLOCKS.map((d, i) => [d.id, i]));
const cells = (v: number): BlockCell => ({ id: BLOCKS[(v >> 2) - 1].id, rot: (v & 3) as Rot });

// ------------------------------------------------------------------ construcción de mallas
/** Búfer reutilizable que crece según haga falta. */
class Builder {
  pos = new Float32Array(3 * 4096); nor = new Int8Array(4 * 4096); uv = new Float32Array(2 * 4096); col = new Uint8Array(4 * 4096); idx = new Uint32Array(6 * 1024);
  n = 0;
  add(m: Model, i: number, x: number, y: number, z: number, ao: number[], tint: number) {
    if (this.n + 4 > this.uv.length / 2) this.grow();
    const q = m.quads[i], b = this.n;
    for (let k = 0; k < 4; k++) {
      const v = b + k, p = q.pos[k], dark = ao[k];
      this.pos[v * 3] = x + p[0]; this.pos[v * 3 + 1] = y + p[1]; this.pos[v * 3 + 2] = z + p[2];
      this.nor[v * 4] = q.normal[0] * 127; this.nor[v * 4 + 1] = q.normal[1] * 127; this.nor[v * 4 + 2] = q.normal[2] * 127;
      this.uv[v * 2] = m.uvs[i * 8 + k * 2]; this.uv[v * 2 + 1] = m.uvs[i * 8 + k * 2 + 1];
      const c = SHADE[dark];
      this.col[v * 4] = c[0] * tint; this.col[v * 4 + 1] = c[1] * tint; this.col[v * 4 + 2] = c[2] * tint; this.col[v * 4 + 3] = 255;
    }
    // La diagonal une las esquinas más claras para que la sombra no se quiebre.
    const o = (b / 4) * 6, f = ao[0] + ao[2] > ao[1] + ao[3] ? 1 : 0;
    this.idx[o] = b + f; this.idx[o + 1] = b + 1 + f; this.idx[o + 2] = b + 2 + f;
    this.idx[o + 3] = b + f; this.idx[o + 4] = b + 2 + f; this.idx[o + 5] = b + ((3 + f) & 3);
    this.n += 4;
  }
  private grow() {
    const g = <T extends Float32Array | Int8Array | Uint8Array | Uint32Array>(a: T): T => { const b = new (a.constructor as new (n: number) => T)(a.length * 2); b.set(a); return b; };
    this.pos = g(this.pos); this.nor = g(this.nor); this.uv = g(this.uv); this.col = g(this.col); this.idx = g(this.idx);
  }
  geometry(): BufferGeometry {
    const n = this.n, g = new BufferGeometry(), idx = this.idx.subarray(0, (n / 4) * 6);
    g.setAttribute('position', new BufferAttribute(this.pos.slice(0, n * 3), 3));
    g.setAttribute('normal', new BufferAttribute(this.nor.slice(0, n * 4), 4, true));
    g.setAttribute('uv', new BufferAttribute(this.uv.slice(0, n * 2), 2));
    g.setAttribute('color', new BufferAttribute(this.col.slice(0, n * 4), 4, true));
    g.setIndex(new BufferAttribute(n > 65535 ? idx.slice() : new Uint16Array(idx), 1));
    g.computeBoundingSphere();
    return g;
  }
}
/** Sombra de contacto por nivel (0..3), con un toque lila como el resto del mundo. */
const SHADE = [[248, 248, 248], [212, 209, 224], [180, 175, 199], [150, 143, 173]];
const solid = new Builder(), clear = new Builder(), corner = [0, 0, 0, 0], NO_AO = [0, 0, 0, 0];
const pad = new Uint16Array(P * P * P);

interface Chunk { data: Uint16Array; used: number; meshes: [Mesh | null, Mesh | null] }

export class Voxels implements IVoxels {
  readonly object = new Group();
  private n = 0;
  private readonly chunks: (Chunk | null)[] = new Array(CX * CY * CZ).fill(null);
  private readonly dirty = new Set<number>();
  /** Ediciones desde el último update: pocas = inmediatas; muchas = repartidas. */
  private edits: number[] = [];
  private touched = 0;
  private readonly pops: { mesh: Mesh; t: number }[] = [];
  private readonly pool: Collider[] = [];
  private readonly mats: [MeshStandardMaterial, MeshStandardMaterial];

  constructor() {
    this.object.name = 'bloques';
    const maps = typeof document === 'undefined' ? null : blockAtlas();
    const mat = (o: ConstructorParameters<typeof MeshStandardMaterial>[0]) => new MeshStandardMaterial({ map: maps?.map ?? null, emissiveMap: maps?.emissive ?? null, emissive: '#ffffff', vertexColors: true, roughness: 0.82, ...o });
    this.mats = [mat({}), mat({ transparent: true, depthWrite: false, roughness: 0.25 })];
  }

  get count() { return this.n; }

  private value(x: number, y: number, z: number) {
    const gx = x - GRID.x0, gy = y - GRID.y0, gz = z - GRID.z0;
    if (!(gx >= 0 && gy >= 0 && gz >= 0 && gx < NX && gy < NY && gz < NZ)) return 0;
    const c = this.chunks[(gx >> 4) + ((gz >> 4) + (gy >> 4) * CZ) * CX];
    return c ? c.data[(gx & 15) | ((gz & 15) << 4) | ((gy & 15) << 8)] : 0;
  }

  get(x: number, y: number, z: number): BlockCell | null {
    const v = this.value(Math.floor(x), Math.floor(y), Math.floor(z));
    return v ? cells(v) : null;
  }

  set(x: number, y: number, z: number, cell: BlockCell | null): boolean {
    if (!Number.isInteger(x) || !Number.isInteger(y) || !Number.isInteger(z)) return false;
    if (x < GRID.x0 || y < GRID.y0 || z < GRID.z0 || x >= GRID.x1 || y >= GRID.y1 || z >= GRID.z1) return false;
    let v = 0;
    if (cell) {
      const code = codeOf.get(cell.id);
      if (code === undefined) return false;
      v = ((code + 1) << 2) | (Number.isInteger(cell.rot) ? cell.rot & 3 : 0);
    }
    const old = this.value(x, y, z);
    if (old === v) return true;
    if (!old && this.n >= MAX_BLOCKS) return false;
    const gx = x - GRID.x0, gy = y - GRID.y0, gz = z - GRID.z0, ci = (gx >> 4) + ((gz >> 4) + (gy >> 4) * CZ) * CX;
    const c = (this.chunks[ci] ??= { data: new Uint16Array(S * S * S), used: 0, meshes: [null, null] });
    c.data[(gx & 15) | ((gz & 15) << 4) | ((gy & 15) << 8)] = v;
    const d = (v ? 1 : 0) - (old ? 1 : 0);
    c.used += d;
    this.n += d;
    // También los trozos vecinos: comparten caras ocultas y sombra en las esquinas.
    for (let cy = (gy - 1) >> 4; cy <= (gy + 1) >> 4; cy++) for (let cz = (gz - 1) >> 4; cz <= (gz + 1) >> 4; cz++) for (let cx = (gx - 1) >> 4; cx <= (gx + 1) >> 4; cx++) {
      if (cx >= 0 && cy >= 0 && cz >= 0 && cx < CX && cy < CY && cz < CZ) this.mark(cx + (cz + cy * CZ) * CX);
    }
    if (++this.touched <= EDIT_MAX && v) this.edits.push(x, y, z);
    return true;
  }
  private urgent = new Set<number>();
  private mark(i: number) {
    if (!this.chunks[i]) return;
    this.dirty.add(i);
    if (this.touched < EDIT_MAX) this.urgent.add(i);
  }

  update(dt: number) {
    for (let i = this.pops.length - 1; i >= 0; i--) {
      const p = this.pops[i];
      p.t += dt / POP_TIME;
      if (p.t >= 1) { this.object.remove(p.mesh); p.mesh.geometry.dispose(); this.pops.splice(i, 1); } else p.mesh.scale.setScalar(1.002 + 0.16 * Math.sin(Math.PI * p.t) * (1 - p.t));
    }
    if (!this.dirty.size) { this.touched = 0; this.edits.length = 0; return; }
    if (this.touched <= EDIT_MAX) {
      for (const i of this.urgent) this.rebuild(i);
      if (this.touched <= 2) for (let i = 0; i < this.edits.length; i += 3) this.pop(this.edits[i], this.edits[i + 1], this.edits[i + 2]);
    }
    this.urgent.clear();
    this.touched = 0;
    this.edits.length = 0;
    const end = performance.now() + BUDGET_MS;
    for (const i of this.dirty) {
      if (performance.now() >= end) break;
      this.rebuild(i);
    }
  }

  /** Construye ya todo lo pendiente (pantallas de carga). */
  flush() {
    for (const i of this.dirty) this.rebuild(i);
    this.urgent.clear();
    this.touched = 0;
    this.edits.length = 0;
  }
  /** Trozos a la espera de reconstruirse. */
  get pending() { return this.dirty.size; }

  private rebuild(ci: number) {
    this.dirty.delete(ci);
    const c = this.chunks[ci];
    if (!c) return;
    solid.n = clear.n = 0;
    const cx = ci % CX, cz = Math.floor(ci / CX) % CZ, cy = Math.floor(ci / (CX * CZ)), ox = GRID.x0 + cx * S, oy = GRID.y0 + cy * S, oz = GRID.z0 + cz * S;
    if (c.used) {
      this.fillPad(c, ox, oy, oz);
      for (let i = 0; i < c.data.length; i++) {
        const v = c.data[i];
        if (!v) continue;
        const m = MODELS[v]!, x = i & 15, z = (i >> 4) & 15, y = i >> 8, at = cellStep(x + 1, y + 1, z + 1), to = m.glass ? clear : solid;
        const h = Math.imul(ox + x, 73856093) ^ Math.imul(oy + y, 19349663) ^ Math.imul(oz + z, 83492791), tint = 1 + (((h ^ (h >>> 13)) & 255) / 255 - 0.5) * m.vary;
        for (let k = 0; k < m.quads.length; k++) {
          const q = m.quads[k];
          if (q.cover.length) {
            if (m.glass && (pad[at + q.out] >> 2) - 1 === m.code) continue;
            let hidden = true;
            for (const [o, bit] of q.cover) if (!(MASK[pad[at + o]] & bit)) { hidden = false; break; }
            if (hidden) continue;
          }
          if (!m.glass) for (let j = 0; j < 4; j++) {
            const a = q.ao[j], s1 = MASK[pad[at + a[0][0]]] & a[0][1] ? 1 : 0, s2 = MASK[pad[at + a[1][0]]] & a[1][1] ? 1 : 0;
            corner[j] = s1 && s2 ? 3 : s1 + s2 + (MASK[pad[at + a[2][0]]] & a[2][1] ? 1 : 0);
          }
          to.add(m, k, x, y, z, m.glass ? NO_AO : corner, tint);
        }
      }
    }
    for (const [k, b] of [solid, clear].entries()) {
      let mesh = c.meshes[k];
      mesh?.geometry.dispose();
      if (!b.n) {
        if (mesh) this.object.remove(mesh);
        c.meshes[k] = null;
        continue;
      }
      if (!mesh) {
        mesh = c.meshes[k] = new Mesh(undefined, this.mats[k]);
        mesh.position.set(ox, oy, oz);
        mesh.castShadow = k === 0;
        mesh.receiveShadow = true;
        mesh.matrixAutoUpdate = false;
        mesh.updateMatrix();
        this.object.add(mesh);
      }
      mesh.geometry = b.geometry();
    }
  }

  /** Copia el trozo con un borde de una celda de sus vecinos. */
  private fillPad(c: Chunk, ox: number, oy: number, oz: number) {
    for (let y = -1; y <= S; y++) for (let z = -1; z <= S; z++) {
      const o = cellStep(0, y + 1, z + 1), inside = y >= 0 && y < S && z >= 0 && z < S;
      if (inside) pad.set(c.data.subarray((z << 4) | (y << 8), ((z << 4) | (y << 8)) + S), o + 1);
      for (let x = -1; x <= S; x += inside ? S + 1 : 1) pad[o + x + 1] = this.value(ox + x, oy + y, oz + z);
      if (oy + y < LOT.y && oy + y >= LOT.y - 1 && oz + z >= LOT.z0 && oz + z < LOT.z1)
        for (let x = -1; x <= S; x++) if (!pad[o + x + 1] && ox + x >= LOT.x0 && ox + x < LOT.x1) pad[o + x + 1] = GROUND;
    }
  }

  /** Copia del bloque recién puesto que se infla un instante sobre el real. */
  private pop(x: number, y: number, z: number) {
    const v = this.value(x, y, z);
    if (!v || this.pops.length > 12) return;
    const m = MODELS[v]!, b = m.glass ? clear : solid;
    b.n = 0;
    for (let k = 0; k < m.quads.length; k++) b.add(m, k, -0.5, -0.5, -0.5, NO_AO, 1);
    const mesh = new Mesh(b.geometry(), this.mats[m.glass ? 1 : 0]);
    mesh.position.set(x + 0.5, y + 0.5, z + 0.5);
    mesh.receiveShadow = true;
    this.object.add(mesh);
    this.pops.push({ mesh, t: 0 });
  }

  raycast(origin: Vector3, dir: Vector3, max: number): VoxelHit | null {
    const len = dir.length();
    if (!this.n || !(len > 0)) return null;
    const o = [origin.x, origin.y, origin.z], d = [dir.x / len, dir.y / len, dir.z / len];
    const lo = [GRID.x0, GRID.y0, GRID.z0], hi = [GRID.x1, GRID.y1, GRID.z1];
    let t = 0, end = max;
    for (let a = 0; a < 3; a++) {
      if (Math.abs(d[a]) < 1e-12) { if (o[a] < lo[a] || o[a] >= hi[a]) return null; continue; }
      const p = (lo[a] - o[a]) / d[a], q = (hi[a] - o[a]) / d[a];
      t = Math.max(t, Math.min(p, q));
      end = Math.min(end, Math.max(p, q));
    }
    if (!(t <= end)) return null;
    const c = [0, 0, 0], next = [0, 0, 0], step = [0, 0, 0], inv = [0, 0, 0];
    for (let a = 0; a < 3; a++) {
      const p = o[a] + d[a] * t;
      c[a] = Math.min(hi[a] - 1, Math.max(lo[a], Math.floor(p)));
      step[a] = d[a] > 0 ? 1 : -1;
      inv[a] = Math.abs(d[a]) < 1e-12 ? Infinity : 1 / d[a];
      next[a] = inv[a] === Infinity ? Infinity : (c[a] + (d[a] > 0 ? 1 : 0) - o[a]) * inv[a];
    }
    while (t <= end) {
      const v = this.value(c[0], c[1], c[2]);
      if (v) {
        let best = Infinity, axis = 0;
        for (const b of MODELS[v]!.boxes) {
          let t0 = -Infinity, t1 = Infinity, ax = 0;
          for (let a = 0; a < 3; a++) {
            const l = c[a] + b[a] - o[a], h = c[a] + b[a + 3] - o[a];
            if (inv[a] === Infinity) { if (l > 0 || h <= 0) t1 = -Infinity; continue; }
            const n0 = Math.min(l * inv[a], h * inv[a]), n1 = Math.max(l * inv[a], h * inv[a]);
            if (n0 > t0) { t0 = n0; ax = a; }
            t1 = Math.min(t1, n1);
          }
          // Desde dentro de la propia pieza no cuenta: se sigue hacia fuera.
          if (t0 <= t1 && t0 >= -1e-9 && t0 < best) { best = t0; axis = ax; }
        }
        if (best <= max) {
          const normal = new Vector3();
          normal.setComponent(axis, -step[axis]);
          return { x: c[0], y: c[1], z: c[2], normal, distance: Math.max(0, best) };
        }
      }
      const a = next[0] < next[1] ? (next[0] < next[2] ? 0 : 2) : next[1] < next[2] ? 1 : 2;
      t = next[a];
      c[a] += step[a];
      if (c[a] < lo[a] || c[a] >= hi[a]) return null;
      next[a] += Math.abs(inv[a]);
    }
    return null;
  }

  collectColliders(min: Vector3, max: Vector3, out: Collider[]) {
    if (!this.n) return;
    let used = 0;
    const x0 = Math.max(GRID.x0, Math.floor(min.x)), x1 = Math.min(GRID.x1 - 1, Math.floor(max.x));
    const y0 = Math.max(GRID.y0, Math.floor(min.y)), y1 = Math.min(GRID.y1 - 1, Math.floor(max.y));
    const z0 = Math.max(GRID.z0, Math.floor(min.z)), z1 = Math.min(GRID.z1 - 1, Math.floor(max.z));
    for (let y = y0; y <= y1; y++) for (let z = z0; z <= z1; z++) for (let x = x0; x <= x1; x++) {
      const v = this.value(x, y, z);
      if (!v) continue;
      for (const b of MODELS[v]!.boxes) {
        if (x + b[0] > max.x || x + b[3] < min.x || y + b[1] > max.y || y + b[4] < min.y || z + b[2] > max.z || z + b[5] < min.z) continue;
        const c = (this.pool[used++] ??= { min: new Vector3(), max: new Vector3(), kind: 'solid' });
        c.min.set(x + b[0], y + b[1], z + b[2]);
        c.max.set(x + b[3], y + b[4], z + b[5]);
        out.push(c);
      }
    }
  }

  forEach(fn: (x: number, y: number, z: number, cell: BlockCell) => void) {
    this.chunks.forEach((c, ci) => {
      if (!c?.used) return;
      const ox = GRID.x0 + (ci % CX) * S, oz = GRID.z0 + (Math.floor(ci / CX) % CZ) * S, oy = GRID.y0 + Math.floor(ci / (CX * CZ)) * S;
      for (let i = 0; i < c.data.length; i++) if (c.data[i]) fn(ox + (i & 15), oy + (i >> 8), oz + ((i >> 4) & 15), cells(c.data[i]));
    });
  }

  /**
   * [versión, x0, y0, z0, nx, ny, nz, …(vacías, iguales, valor)] recorriendo x, luego z, luego y; valor = código·4 + rot.
   * La cuadrícula va incluida: si GRID cambia, las partidas viejas siguen cargando en su sitio.
   */
  serialize(): number[] {
    const out = [1, GRID.x0, GRID.y0, GRID.z0, NX, NY, NZ];
    let skip = 0, run = 0, cur = 0;
    if (this.n) for (let y = GRID.y0; y < GRID.y1; y++) for (let z = GRID.z0; z < GRID.z1; z++) for (let x = GRID.x0; x < GRID.x1; x++) {
      const v = this.value(x, y, z);
      if (v === cur) { if (v) run++; else skip++; continue; }
      if (cur) { out.push(skip, run, cur - 4); skip = 0; }
      if (v) run = 1; else skip = 1;
      cur = v;
    }
    if (cur) out.push(skip, run, cur - 4);
    return out;
  }

  /** Sustituye todo. Datos ilegibles = parcela vacía; los tramos dañados se saltan. */
  load(data: unknown) {
    this.clear();
    if (!Array.isArray(data) || data[0] !== 1) return;
    const int = (v: unknown, lo: number, hi: number): v is number => Number.isInteger(v) && (v as number) >= lo && (v as number) <= hi;
    const [, x0, y0, z0, nx, ny, nz] = data;
    if (![x0, y0, z0].every(v => int(v, -4096, 4096)) || ![nx, ny, nz].every(v => int(v, 1, 1024))) return;
    const total = nx * ny * nz;
    let at = 0;
    for (let i = 7; i + 2 < data.length && at < total; i += 3) {
      const [skip, run, v] = [data[i], data[i + 1], data[i + 2]];
      if (!int(skip, 0, total) || !int(run, 1, total)) return; // sin longitudes fiables no se sabe dónde sigue
      at += skip;
      const end = Math.min(total, at + run);
      if (int(v, 0, BLOCKS.length * 4 - 1)) {
        const cell: BlockCell = { id: BLOCKS[v >> 2].id, rot: (v & 3) as Rot };
        for (; at < end && this.n < MAX_BLOCKS; at++) this.set(x0 + (at % nx), y0 + Math.floor(at / (nx * nz)), z0 + (Math.floor(at / nx) % nz), cell);
      }
      at = end;
    }
  }

  private clear() {
    for (const [i, c] of this.chunks.entries()) if (c) {
      c.data.fill(0);
      c.used = 0;
      this.dirty.add(i);
    }
    this.n = 0;
    // Cargar siempre se reparte entre frames.
    this.touched = EDIT_MAX + 1;
    this.urgent.clear();
    this.edits.length = 0;
  }

  dispose() {
    for (const c of this.chunks) c?.meshes.forEach(m => m?.geometry.dispose());
    this.pops.forEach(p => p.mesh.geometry.dispose());
    this.mats.forEach(m => m.dispose());
    this.object.clear();
  }
}

// ------------------------------------------------------------------ miniaturas
const thumbs = new Map<string, string>();
/** Vista isométrica de 96×96 px con las mismas texturas. */
export function blockThumb(id: string): string {
  const hit = thumbs.get(id);
  if (hit !== undefined) return hit;
  const code = blockCode(id);
  if (code < 0 || typeof document === 'undefined') return '';
  const c = document.createElement('canvas'), g = c.getContext('2d')!, s = 45, def = BLOCKS[code], tiles = faceTiles(id);
  c.width = c.height = 96;
  const oy = def.shape === 'slab' ? 37 : 48;
  const at = ([x, y, z]: V3) => [48 + (x - z) * 0.866 * s, oy + ((x + z - 1) * 0.5 - (y - 0.5)) * s];
  const depth = (q: Quad) => q.pos.reduce((a, p) => a + p[0] + p[1] + p[2], 0);
  for (const q of MODELS[(code + 1) << 2]!.quads.filter(q => q.normal[0] + q.normal[1] + q.normal[2] > 0).sort((a, b) => depth(a) - depth(b))) {
    const t = tileCanvas(tiles[q.face]), T = t.width, [a, b, d] = [at(q.pos[3]), at(q.pos[2]), at(q.pos[0])], [u0, v1] = q.uv[3], w = (q.uv[2][0] - u0) * T, h = (v1 - q.uv[0][1]) * T;
    g.setTransform((b[0] - a[0]) / w, (b[1] - a[1]) / w, (d[0] - a[0]) / h, (d[1] - a[1]) / h, a[0], a[1]);
    g.drawImage(t, u0 * T, (1 - v1) * T, w, h, -0.6, -0.6, w + 1.2, h + 1.2);
    const dark = q.normal[1] ? 0 : (q.normal[2] ? 0.1 : 0.24) * (def.glow ? 0.5 : 1);
    if (dark && !def.glass) { g.fillStyle = `rgba(40,20,80,${dark})`; g.fillRect(-0.6, -0.6, w + 1.2, h + 1.2); }
  }
  const url = c.toDataURL();
  thumbs.set(id, url);
  return url;
}

export { PREFABS } from './prefabs';
