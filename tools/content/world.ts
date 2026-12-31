// Convierte la isla (src/world) en datos para el juego nativo. Se ejecuta en Chrome: hace falta un canvas para pintar.
import { BufferGeometry, Float32BufferAttribute, Mesh, MeshBasicMaterial, Scene, type CanvasTexture, type MeshLambertMaterial } from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import {
  BOXES, CELL, COURSE, DESCENT, EXTRA, FLOOR, ITEMS, KILL_Y, NX, NZ, SHOWCASE, SIGNS, SPAWN, STARS, STEP_H, STONES, TERRAIN, TOWER, WATER, X0, Z0, ZONES,
  groundY, hopThickness, isVoid, level, rnd, type Box, type Hop,
} from '../../src/world/layout';
import { keep } from '../../src/world/rules';
import { buildTerrain } from '../../src/world/terrain';

const r3 = (v: number) => Math.round(v * 1000) / 1000;
const packed = (b: Box) => [b.x0, b.y0, b.z0, b.x1, b.y1, b.z1, b.bounce ?? 0].map(r3);

export function island() {
  const hops = [...COURSE, ...DESCENT, ...STONES].filter(h => h.p === 'platform' || h.p === 'cloud_platform');
  const hopBox = (h: Hop) => packed({ x0: h.x - h.w / 2, y0: h.top - hopThickness(h), z0: h.z - h.w / 2, x1: h.x + h.w / 2, y1: h.top, z1: h.z + h.w / 2 });
  const hopItem = (h: Hop) => {
    const s = h.w / (h.p === 'platform' ? 3 : 3.4);
    return [h.x, h.top - (h.p === 'platform' ? 0.61 : 0.8) * s, h.z, 0, s].map(r3);
  };
  const props: Record<string, (number | string)[][]> = {};
  const add = (p: string, m: number[], tint?: string) => (props[p] ??= []).push(tint ? [...m.map(r3), tint] : m.map(r3));
  for (const it of ITEMS) add(it.p, [it.x, it.y, it.z, it.yaw, it.s], it.tint);
  for (const h of hops) if (!h.move) add(h.p, hopItem(h), h.tint);
  for (const m of [[-150, -1.5, 90, 0.4, 1.2], [70, -1.5, 190, 2, 1.5], [170, -1.5, 40, 4, 1.1], [-110, -1.5, -130, 1, 1], [-50, -1.5, 210, 5, 1.7]]) add('islet', m);
  // La torre es la zona 0 y se define por su cilindro; las demás, por celdas del terreno.
  let levels = '', zones = '';
  for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
    const l = level(i, j), x = X0 + (i + 0.5) * CELL, z = Z0 + (j + 0.5) * CELL;
    levels += String.fromCharCode(isVoid(l) ? 32 : 65 + l);
    const k = isVoid(l) ? -1 : ZONES.findIndex((q, n) => n > 0 && q.has(x, z));
    zones += k < 0 ? ' ' : String(k);
  }
  return {
    grid: { x0: X0, z0: Z0, nx: NX, nz: NZ, cell: CELL, step: STEP_H, floor: FLOOR, levels, zones },
    water: WATER, killY: KILL_Y,
    spawn: [SPAWN.x, r3(groundY(SPAWN.x, SPAWN.z) + 0.02), SPAWN.z, 0],
    showcase: [SHOWCASE.x, r3(groundY(SHOWCASE.x, SHOWCASE.z) + 0.02), SHOWCASE.z, r3(Math.PI)],
    boxes: [...TERRAIN, ...BOXES.filter(b => !EXTRA.includes(b))].map(packed).concat(hops.filter(h => !h.move).map(hopBox)),
    terrainBoxes: TERRAIN.length,
    stairs: EXTRA.map(packed),
    movers: hops.filter(h => h.move).map(h => ({ box: hopBox(h), item: hopItem(h), tint: h.tint, by: [h.move!.x, h.move!.y, h.move!.z], period: h.move!.period })),
    stars: STARS.map(s => [s.x, s.y, s.z].map(r3)),
    checkpoints: COURSE.filter(h => h.cp).map(h => {
      const o = h.p === 'ground' ? 2.6 : h.p === 'tower' ? 3.3 : h.w / 2 - 0.35;
      return {
        label: h.cp, x: h.x, y: h.top, z: h.z, w: h.w, respawn: [h.x, h.top + 0.02, h.p === 'tower' ? h.z - 2.6 : h.z].map(r3),
        flag: [h.x - o * 0.99, h.top, h.p === 'ground' ? h.z + 1.4 : h.z + (h.p === 'tower' ? -3.3 : o)].map(r3),
      };
    }),
    tower: { x: TOWER.x, z: TOWER.z, r: 18, minX: 24, minZ: 25 },
    zones: ZONES.map(z => ({ id: z.id, label: z.label, at: [z.x, (z.y ?? groundY(z.x, z.z)) + 0.02, z.z].map(r3) })),
    keep: keep.map(k => ({ box: [k.x0, k.y0, k.z0, k.x1, k.y1, k.z1].map(r3), r: k.r ?? 0, why: k.why })),
    props,
    clouds: ['cloud_a', 'cloud_b'].flatMap((p, k) => Array.from({ length: 9 }, (_, i) =>
      [k, ((i * 53 + k * 27) % 440) - 220, 44 + rnd() * 34, -190 + ((i * 97 + k * 61) % 400), 1.3 + rnd() * 1.7, 0.6 + rnd() * 0.9, (rnd() - 0.5) * 0.7].map(r3))),
  };
}

/** Los rótulos de los carteles, en una sola malla y una sola imagen. */
function signs() {
  const cv = document.createElement('canvas');
  cv.width = 384;
  cv.height = 112 * SIGNS.length;
  const g = cv.getContext('2d')!, pos: number[] = [], uv: number[] = [], ix: number[] = [];
  g.fillStyle = '#ffe9b8';
  g.fillRect(0, 0, cv.width, cv.height);
  g.font = '600 74px Fredoka';
  g.textAlign = 'center';
  g.textBaseline = 'middle';
  g.fillStyle = '#5a3a8c';
  SIGNS.forEach((s, i) => {
    g.fillText(s.text, 192, 112 * i + 60, 360);
    const y = groundY(s.x, s.z), c = Math.cos((s.yaw * Math.PI) / 180), n = Math.sin((s.yaw * Math.PI) / 180);
    const v0 = i / SIGNS.length, v1 = (i + 1) / SIGNS.length;
    for (const [z, a, b] of [[0.178, -1.02, 1], [0.022, 1, -1.02]]) {
      const k = pos.length / 3;
      for (const [x, h, u, v] of [[a, 1.25, 0, v1], [b, 1.25, 1, v1], [b, 1.87, 1, v0], [a, 1.87, 0, v0]]) { pos.push(s.x + x * c + z * n, y + h, s.z - x * n + z * c); uv.push(u, v); }
      ix.push(k, k + 1, k + 2, k, k + 2, k + 3);
    }
  });
  const geo = new BufferGeometry();
  geo.setAttribute('position', new Float32BufferAttribute(pos, 3));
  geo.setAttribute('uv', new Float32BufferAttribute(uv, 2));
  geo.setIndex(ix);
  geo.computeVertexNormals();
  return { geo, image: cv.toDataURL('image/png') };
}

/** Distancia a tierra emergida (0..14 m), en gris: da al mar su color de orilla y la espuma. */
function shore() {
  const step = 0.5, W = (NX * CELL) / step, H = (NZ * CELL) / step, max = 14, d = new Float32Array(W * H);
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) d[j * W + i] = groundY(X0 + (i + 0.5) * step, Z0 + (j + 0.5) * step) > WATER ? 0 : max;
  const relax = (i: number, j: number, near: number[][]) => {
    for (const [a, b] of near) {
      const x = i + a, y = j + b;
      if (x >= 0 && y >= 0 && x < W && y < H) d[j * W + i] = Math.min(d[j * W + i], d[y * W + x] + step * Math.hypot(a, b));
    }
  };
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) relax(i, j, [[-1, 0], [0, -1], [-1, -1], [1, -1]]);
  for (let j = H - 1; j >= 0; j--) for (let i = W - 1; i >= 0; i--) relax(i, j, [[1, 0], [0, 1], [1, 1], [-1, 1]]);
  const cv = document.createElement('canvas');
  cv.width = W;
  cv.height = H;
  const g = cv.getContext('2d')!, px = g.createImageData(W, H);
  d.forEach((v, k) => px.data.set([(v / max) * 255, (v / max) * 255, (v / max) * 255, 255], k * 4));
  g.putImageData(px, 0, 0);
  return cv.toDataURL('image/png');
}

export async function meshes() {
  const terrain = buildTerrain(), source = (terrain.material as MeshLambertMaterial).map as CanvasTexture, full = source.image as HTMLCanvasElement;
  const text = signs(), scene = new Scene();
  for (const [name, geo] of [['terreno', terrain.geometry], ['rotulos', text.geo]] as const) {
    const m = new Mesh(geo, new MeshBasicMaterial({ name }));
    m.name = name;
    scene.add(m);
  }
  const glb = await new GLTFExporter().parseAsync(scene, { binary: true }) as ArrayBuffer;
  let bin = '';
  for (const b of new Uint8Array(glb)) bin += String.fromCharCode(b);
  return { glb: btoa(bin), ground: full.toDataURL('image/jpeg', 0.9), signs: text.image, shore: shore() };
}
