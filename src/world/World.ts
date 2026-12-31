import {
  BoxGeometry, BufferGeometry, CanvasTexture, Color, DirectionalLight, DynamicDrawUsage, Euler, Float32BufferAttribute, Fog, Group,
  HemisphereLight, InstancedMesh, Matrix4, Mesh, MeshBasicMaterial, MeshLambertMaterial, MeshStandardMaterial, Quaternion, Scene, SRGBColorSpace, Vector3,
  type Material,
} from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import type { Collider, IWorld, WorldEvent } from '../types';
import {
  BOXES, COURSE, DESCENT, ITEMS, KILL_Y, SHOWCASE, SIGNS, SPAWN, STARS, STONES, TERRAIN, WATER, ZONES, groundY, hopThickness, rnd, type Hop, type Item,
} from './layout';
import { Fireworks } from './fireworks';
import { buildRule } from './rules';
import { HORIZON, buildSky, buildWater } from './sky';
import { buildTerrain } from './terrain';

const FOLIAGE = /^(tree|palm|bush|mushroom)/, PLANTS = /^(flowers|grass)/, NO_SHADOW = /^(flowers|grass|towel|cloud_[ab]|islet|balloon)/;
const RAINBOW = ['#ff5a6e', '#ff9440', '#ffd23f', '#7fdc5a', '#35cfd0', '#4b8dff', '#a06bff'];
const PIECES = 60, DROPS = 40;

type Shader = { vertexShader: string; fragmentShader: string; uniforms: Record<string, { value: unknown }> };
function patch<M extends Material>(m: M, key: string, fn: (s: Shader) => void) {
  m.onBeforeCompile = fn as M['onBeforeCompile'];
  m.customProgramCacheKey = () => key;
  return m;
}

/** Extras fuera del contrato: foco de la cámara de sombras (p. ej. en la introducción) y estrella pendiente más cercana. */
export interface World extends IWorld {
  update(dt: number, playerPos: Vector3 | null, focus?: Vector3): WorldEvent[];
  nearestStar(p: Vector3): Vector3 | null;
}

export async function createWorld(scene: Scene): Promise<World> {
  const [gltf] = await Promise.all([
    new GLTFLoader().loadAsync(`${import.meta.env.BASE_URL}models/props.glb`),
    document.fonts.load('600 48px Fredoka').catch(() => []),
  ]);
  const root = new Group();
  root.name = 'mundo';
  scene.add(root);

  // ---------------------------------------------------------------- luz, cielo y mar
  const time = { value: 0 };
  const sunDir = new Vector3(0.52, 0.8, -0.5).normalize();
  scene.background = new Color(HORIZON);
  scene.fog = new Fog(HORIZON, 90, 480);
  const sun = new DirectionalLight('#fff1d8', 4.1);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  const cam = sun.shadow.camera;
  cam.left = cam.bottom = -32;
  cam.right = cam.top = 32;
  cam.near = 1;
  cam.far = 170;
  sun.shadow.bias = -0.0002; // 3 cm: con más, los bloques puestos en el suelo parecen flotar
  sun.shadow.normalBias = 0.05;
  sun.shadow.radius = 2;
  root.add(sun, sun.target, new HemisphereLight('#d8ecff', '#b3a6c4', 1.65), buildSky(sunDir), buildWater(time, sunDir), buildTerrain());

  // ---------------------------------------------------------------- materiales (el color va en los vértices)
  const sway = (k: number, m: Material) => patch(m, 'sway' + k, s => {
    s.uniforms.uT = time;
    s.vertexShader = 'uniform float uT;\n' + s.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>
      { float ph = instanceMatrix[3].x * .35 + instanceMatrix[3].z * .27, a = position.y * position.y * ${k};
        transformed.x += sin(uT * 1.5 + ph) * a; transformed.z += cos(uT * 1.1 + ph * 1.7) * a * .7; }`);
  });
  const glow = (k: number, m: MeshStandardMaterial) => patch(m, 'glow' + k, s => {
    s.fragmentShader = s.fragmentShader.replace('#include <emissivemap_fragment>', `totalEmissiveRadiance += diffuseColor.rgb * ${k.toFixed(2)};`);
  });
  const mBase = new MeshStandardMaterial({ vertexColors: true, roughness: 0.72 });
  const mTree = sway(0.004, new MeshLambertMaterial({ vertexColors: true }));
  const mPlant = sway(0.18, new MeshLambertMaterial({ vertexColors: true }));
  const mCloud = new MeshStandardMaterial({ vertexColors: true, roughness: 1, emissive: '#8fb4ff', emissiveIntensity: 0.42 });
  const mGold = glow(0.35, new MeshStandardMaterial({ vertexColors: true, roughness: 0.3 }));
  const mCrystal = patch(new MeshStandardMaterial({ vertexColors: true, roughness: 0.18 }), 'crystal', s => {
    s.fragmentShader = s.fragmentShader.replace('#include <emissivemap_fragment>', `{
      vec3 vn = normalize(vNormal); float f = 1. - abs(dot(vn, normalize(vViewPosition)));
      vec3 iri = .5 + .5 * cos(6.2831 * (f * 1.1 + vn.y * .35 + vec3(0., .33, .67)));
      totalEmissiveRadiance += diffuseColor.rgb * .16 + iri * (.08 + .34 * f * f); }`);
  });
  const materialFor = (p: string) => FOLIAGE.test(p) ? mTree : PLANTS.test(p) ? mPlant : p.startsWith('cloud') ? mCloud : p.startsWith('crystal') ? mCrystal : p === 'star' || p === 'trophy' ? mGold : mBase;
  const geometry = (p: string) => {
    const o = gltf.scene.getObjectByName(p) as Mesh | undefined;
    if (!o?.isMesh) throw new Error(`Falta el modelo ${p} en props.glb`);
    return o.geometry as BufferGeometry;
  };

  // ---------------------------------------------------------------- instancias
  const M = new Matrix4(), Q = new Quaternion(), P = new Vector3(), S = new Vector3(), E = new Euler(), tint = new Color();
  const compose = (x: number, y: number, z: number, yaw: number, sx: number, sy = sx, sz = sx, rx = 0, rz = 0) =>
    M.compose(P.set(x, y, z), Q.setFromEuler(E.set(rx, yaw, rz)), S.set(sx, sy, sz));
  const instances = (p: string, items: Item[], dynamic = false) => {
    const m = new InstancedMesh(geometry(p), materialFor(p), items.length);
    items.forEach((it, i) => {
      m.setMatrixAt(i, compose(it.x, it.y, it.z, it.yaw, it.s));
      if (items.some(o => o.tint)) m.setColorAt(i, tint.set(it.tint ?? '#ffffff'));
    });
    if (dynamic) { m.instanceMatrix.setUsage(DynamicDrawUsage); m.frustumCulled = false; }
    m.castShadow = !NO_SHADOW.test(p);
    m.receiveShadow = !/^(cloud_[ab]|islet|balloon|star)/.test(p);
    m.name = p;
    root.add(m);
    return m;
  };
  const byProp = new Map<string, Item[]>();
  const list = (p: string) => byProp.get(p) ?? byProp.set(p, []).get(p)!;
  for (const it of ITEMS) list(it.p).push(it);
  const hopItem = (h: Hop): Item => {
    const s = h.w / (h.p === 'platform' ? 3 : 3.4);
    return { p: h.p, x: h.x, y: h.top - (h.p === 'platform' ? 0.61 : 0.8) * s, z: h.z, yaw: 0, s, tint: h.tint };
  };
  const hops = [...COURSE, ...DESCENT, ...STONES].filter(h => h.p === 'platform' || h.p === 'cloud_platform');
  const moving = hops.filter(h => h.move);
  for (const h of hops) if (!h.move) list(h.p).push(hopItem(h));
  for (const [x, y, z, yaw, s] of [[-150, -1.5, 90, 0.4, 1.2], [70, -1.5, 190, 2, 1.5], [170, -1.5, 40, 4, 1.1], [-110, -1.5, -130, 1, 1], [-50, -1.5, 210, 5, 1.7]]) list('islet').push({ p: 'islet', x, y, z, yaw, s });
  for (const [p, items] of byProp) instances(p, items);

  // ---------------------------------------------------------------- colisiones
  const colliders: Collider[] = [];
  const box = (x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, bounce?: number): Collider => {
    const c: Collider = { min: new Vector3(x0, y0, z0), max: new Vector3(x1, y1, z1), kind: bounce ? 'bounce' : 'solid', bounce };
    colliders.push(c);
    return c;
  };
  for (const b of TERRAIN) box(b.x0, b.y0, b.z0, b.x1, b.y1, b.z1);
  for (const b of BOXES) box(b.x0, b.y0, b.z0, b.x1, b.y1, b.z1, b.bounce);
  const hopBox = (h: Hop) => box(h.x - h.w / 2, h.top - hopThickness(h), h.z - h.w / 2, h.x + h.w / 2, h.top, h.z + h.w / 2);
  for (const h of hops) if (!h.move) hopBox(h);
  const movers = moving.map(h => {
    const c = hopBox(h);
    c.delta = new Vector3();
    return { h, c, item: hopItem(h), k: 0 };
  });
  const mMoving = instances('platform', movers.map(m => m.item), true);

  // ---------------------------------------------------------------- señales
  {
    const cv = document.createElement('canvas');
    cv.width = 384;
    cv.height = 112 * SIGNS.length;
    const g = cv.getContext('2d')!, pos: number[] = [], uv: number[] = [], ix: number[] = [];
    g.fillStyle = '#ffe9b8';
    g.fillRect(0, 0, cv.width, cv.height);
    g.font = '600 74px Fredoka, "Trebuchet MS", sans-serif';
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.fillStyle = '#5a3a8c';
    SIGNS.forEach((s, i) => {
      g.fillText(s.text, 192, 112 * i + 60, 360);
      const y = groundY(s.x, s.z), c = Math.cos((s.yaw * Math.PI) / 180), n = Math.sin((s.yaw * Math.PI) / 180);
      const v0 = 1 - i / SIGNS.length, v1 = 1 - (i + 1) / SIGNS.length;
      for (const [z, a, b] of [[0.178, -1.02, 1], [0.022, 1, -1.02]]) {
        const k = pos.length / 3;
        for (const [x, h, u, v] of [[a, 1.25, 0, v1], [b, 1.25, 1, v1], [b, 1.87, 1, v0], [a, 1.87, 0, v0]]) { pos.push(s.x + x * c + z * n, y + h, s.z - x * n + z * c); uv.push(u, v); }
        ix.push(k, k + 1, k + 2, k, k + 2, k + 3);
      }
    });
    const t = new CanvasTexture(cv);
    t.colorSpace = SRGBColorSpace;
    t.anisotropy = 4;
    const geo = new BufferGeometry();
    geo.setAttribute('position', new Float32BufferAttribute(pos, 3));
    geo.setAttribute('uv', new Float32BufferAttribute(uv, 2));
    geo.setIndex(ix);
    geo.computeVertexNormals();
    const m = new Mesh(geo, new MeshLambertMaterial({ map: t }));
    m.receiveShadow = true;
    m.name = 'textos';
    root.add(m);
  }

  // ---------------------------------------------------------------- piezas animadas
  const clouds = ['cloud_a', 'cloud_b'].map((p, k) => {
    const data = Array.from({ length: 9 }, (_, i) => ({ x: ((i * 53 + k * 27) % 440) - 220, y: 44 + rnd() * 34, z: -190 + ((i * 97 + k * 61) % 400), s: 1.3 + rnd() * 1.7, v: 0.6 + rnd() * 0.9, yaw: (rnd() - 0.5) * 0.7 }));
    return { data, mesh: instances(p, data.map(d => ({ p, ...d })), true) };
  });
  const balloons = instances('balloon', [0, 1].map(() => ({ p: 'balloon', x: 0, y: 0, z: 0, yaw: 0, s: 1 })), true);
  const stars = instances('star', STARS.map(s => ({ p: 'star', x: s.x, y: s.y, z: s.z, yaw: 0, s: 1 })), true);
  /** -1 = pendiente; si no, segundos desde que se recogió. */
  const taken = new Float32Array(STARS.length).fill(-1);
  let collected = 0;

  const cps = COURSE.filter(h => h.cp).map(h => ({ h, pos: new Vector3(h.x, h.top + 0.02, h.p === 'tower' ? h.z - 2.6 : h.z) }));
  const flagAt = cps.map(({ h }) => {
    const o = h.p === 'ground' ? 2.6 : h.p === 'tower' ? 3.3 : h.w / 2 - 0.35;
    return { p: 'flag', x: h.x - o * 0.99, y: h.top, z: h.p === 'ground' ? h.z + 1.4 : h.z + (h.p === 'tower' ? -3.3 : o), yaw: Math.PI, s: 1, tint: '#aab6d6' };
  });
  const flags = instances('flag', flagAt);
  const pieces = new InstancedMesh(new BoxGeometry(0.13, 0.13, 0.13), new MeshBasicMaterial({ toneMapped: false }), PIECES);
  const drops = new InstancedMesh(new BoxGeometry(0.09, 0.2, 0.09), new MeshBasicMaterial({ color: '#d4f8ff', toneMapped: false }), DROPS);
  for (const m of [pieces, drops]) {
    m.instanceMatrix.setUsage(DynamicDrawUsage);
    m.frustumCulled = false;
    root.add(m);
  }
  const part = Array.from({ length: PIECES }, (_, i) => {
    pieces.setColorAt(i, tint.set(RAINBOW[i % 7]));
    pieces.setMatrixAt(i, compose(0, -50, 0, 0, 0));
    return { x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, life: 0 };
  });
  let nextPiece = 0, alive = 0;
  const burst = (x: number, y: number, z: number, n: number, v: number) => {
    for (let i = 0; i < n; i++) {
      const p = part[nextPiece], a = (i / n) * Math.PI * 2, up = 0.4 + (i % 3) * 0.5;
      nextPiece = (nextPiece + 1) % PIECES;
      p.x = x; p.y = y; p.z = z;
      p.vx = Math.cos(a) * v; p.vz = Math.sin(a) * v; p.vy = up * v + 1.5;
      p.life = 0.8;
    }
    alive = 1;
  };

  // ---------------------------------------------------------------- estado
  const spawn = new Vector3(SPAWN.x, groundY(SPAWN.x, SPAWN.z) + 0.02, SPAWN.z);
  const showcase = { position: new Vector3(SHOWCASE.x, groundY(SHOWCASE.x, SHOWCASE.z) + 0.02, SHOWCASE.z), yaw: Math.PI };
  const zonePoints = ZONES.map(z => new Vector3(z.x, (z.y ?? groundY(z.x, z.z)) + 0.02, z.z));
  zonePoints[ZONES.length - 1].copy(spawn);
  const respawn = spawn.clone();
  const events: WorldEvent[] = [];
  let zone = -1, candidate = -1, held = 0, cpIndex = -1;

  // Base de la cámara de sombras, para moverla a saltos de un téxel y que no tiemble
  const right = new Vector3(0, 1, 0).cross(sunDir).normalize(), up = new Vector3().copy(sunDir).cross(right).normalize();
  const TEXEL = 64 / 2048;
  function followShadow(p: Vector3) {
    const a = Math.round(p.dot(right) / TEXEL) * TEXEL, b = Math.round(p.dot(up) / TEXEL) * TEXEL, c = p.dot(sunDir);
    sun.target.position.set(0, 0, 0).addScaledVector(right, a).addScaledVector(up, b).addScaledVector(sunDir, c);
    sun.position.copy(sun.target.position).addScaledVector(sunDir, 85);
    sun.target.updateMatrixWorld();
  }

  function movePlatforms() {
    for (let i = 0; i < movers.length; i++) {
      const { h, c, item } = movers[i], mv = h.move!, k = Math.sin((time.value * 2 * Math.PI) / mv.period), d = k - movers[i].k;
      movers[i].k = k;
      c.delta!.set(mv.x * d, mv.y * d, mv.z * d);
      c.min.add(c.delta!);
      c.max.add(c.delta!);
      mMoving.setMatrixAt(i, compose(item.x + mv.x * k, item.y + mv.y * k, item.z + mv.z * k, 0, item.s));
    }
    mMoving.instanceMatrix.needsUpdate = true;
  }

  function animate(dt: number) {
    const t = time.value;
    for (let k = 0; k < clouds.length; k++) {
      const { data, mesh } = clouds[k];
      for (let i = 0; i < data.length; i++) {
        const d = data[i];
        d.x += d.v * dt;
        if (d.x > 230) d.x = -230;
        // Crecen y encogen al cruzar el límite para no aparecer de golpe
        const e = Math.min(1, (230 - Math.abs(d.x)) / 30);
        mesh.setMatrixAt(i, compose(d.x, d.y, d.z, d.yaw, Math.max(0.001, d.s * e)));
      }
      mesh.instanceMatrix.needsUpdate = true;
    }
    for (let i = 0; i < 2; i++) {
      const a = t * 0.02 + i * 2.6 + 1.9, r = i ? 95 : 66;
      balloons.setMatrixAt(i, compose(Math.cos(a) * r, 27 + i * 8 + Math.sin(t * 0.5 + i) * 1.2, Math.sin(a) * r, t * 0.08, 1.1));
    }
    balloons.instanceMatrix.needsUpdate = true;
    for (let i = 0; i < STARS.length; i++) {
      const s = STARS[i];
      let k = 1.15, lift = Math.sin(t * 2.2 + i) * 0.09;
      if (taken[i] >= 0) {
        taken[i] += dt;
        const u = taken[i] / 0.35;
        k = u < 1 ? 1.15 * (1 + u) * (1 - u) * 1.4 : 0;
        lift += Math.min(u, 1) * 0.9;
      }
      stars.setMatrixAt(i, compose(s.x, s.y - 0.5 * k + lift, s.z, t * (taken[i] >= 0 ? 14 : 1.8) + i, k));
    }
    stars.instanceMatrix.needsUpdate = true;
    for (let i = 0; i < DROPS; i++) {
      const u = (t * 0.95 + i * 0.618) % 1, a = ((i % 8) + 0.5) * (Math.PI / 4), r = 1.42 + 0.7 * u;
      drops.setMatrixAt(i, compose(Math.sin(a) * r, 2.2 + 0.35 * u - 1.95 * u * u, Math.cos(a) * r, a, 1));
    }
    drops.instanceMatrix.needsUpdate = true;
    if (alive) {
      alive = 0;
      for (let i = 0; i < PIECES; i++) {
        const p = part[i];
        if (p.life > 0) {
          p.life -= dt;
          p.vy -= 11 * dt;
          p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
          alive++;
        }
        pieces.setMatrixAt(i, compose(p.x, p.y, p.z, p.life * 9, p.life > 0 ? Math.min(1, p.life * 2.5) : 0, undefined, undefined, p.life * 7));
      }
      pieces.instanceMatrix.needsUpdate = true;
    }
  }

  function track(p: Vector3, dt: number) {
    for (let i = 0; i < STARS.length; i++) {
      if (taken[i] >= 0) continue;
      const s = STARS[i], dx = s.x - p.x, dy = s.y - p.y - 0.9, dz = s.z - p.z;
      // Cápsula: medio metro de margen vertical porque el cuerpo es más alto que ancho
      const v = Math.max(0, Math.abs(dy) - 0.5);
      if (dx * dx + v * v + dz * dz > 1.21) continue;
      taken[i] = 0;
      collected++;
      burst(s.x, s.y, s.z, 10, 2.6);
      events.push({ type: 'star', id: i, collected, total: STARS.length });
    }
    for (let i = cpIndex + 1; i < cps.length; i++) {
      const c = cps[i], w = c.h.w / 2 + 0.3;
      if (Math.abs(p.x - c.h.x) > w || Math.abs(p.z - c.h.z) > w || p.y < c.h.top - 0.1 || p.y > c.h.top + 1.2) continue;
      cpIndex = i;
      respawn.copy(c.pos);
      for (let k = 0; k <= i; k++) flags.setColorAt(k, tint.set(RAINBOW[(k * 2) % 7]));
      flags.instanceColor!.needsUpdate = true;
      burst(flagAt[i].x, c.h.top + 2.4, flagAt[i].z, i === cps.length - 1 ? 40 : 16, i === cps.length - 1 ? 5 : 3);
      events.push({ type: 'checkpoint', index: i, label: c.h.cp! });
    }
    let z = -1;
    for (let i = 0; i < ZONES.length && z < 0; i++) if (p.y > WATER && ZONES[i].has(p.x, p.z) && (i === 0 ? p.y > -0.8 : ZONES[i].id === 'parcela' || p.y < groundY(p.x, p.z) + 3)) z = i;
    held = z === candidate ? held + dt : 0;
    candidate = z;
    if (z < 0 || z === zone || held < 0.3) return;
    zone = z;
    // Al volver a la isla el punto de reaparición es la entrada de la zona; en la torre mandan las banderas.
    if (z !== 0 || cpIndex < 0) respawn.copy(zonePoints[z]);
    if (z !== 0) cpIndex = -1;
    events.push({ type: 'zone', id: ZONES[z].id, label: ZONES[z].label });
  }

  const fireworks = new Fireworks();
  root.add(fireworks.mesh);
  // Rayo por losas sobre un arreglo plano (min xyz, max xyz): se llama cada frame. Las plataformas móviles van al final.
  const boxes = new Float64Array(colliders.length * 6), firstMover = colliders.length - movers.length;
  const pack = (i: number) => { const { min: a, max: b } = colliders[i]; boxes[i * 6] = a.x; boxes[i * 6 + 1] = a.y; boxes[i * 6 + 2] = a.z; boxes[i * 6 + 3] = b.x; boxes[i * 6 + 4] = b.y; boxes[i * 6 + 5] = b.z; };
  colliders.forEach((_, i) => pack(i));
  const starPoints = STARS.map(s => new Vector3(s.x, s.y, s.z));
  function cast(o: Vector3, d: Vector3, max: number) {
    for (let i = firstMover; i < colliders.length; i++) pack(i);
    // Un eje casi nulo se inclina una pizca para no dividir entre cero
    const ix = 1 / (d.x || 1e-12), iy = 1 / (d.y || 1e-12), iz = 1 / (d.z || 1e-12);
    let best = max, axis = -1;
    for (let k = 0; k < boxes.length; k += 6) {
      const ax = (boxes[k] - o.x) * ix, bx = (boxes[k + 3] - o.x) * ix, nx = Math.min(ax, bx), fx = Math.max(ax, bx);
      if (fx <= 0 || nx >= best) continue;
      const az = (boxes[k + 2] - o.z) * iz, bz = (boxes[k + 5] - o.z) * iz, nz = Math.min(az, bz), fz = Math.max(az, bz);
      if (fz <= 0 || nz >= best || nx >= fz || nz >= fx) continue;
      const ay = (boxes[k + 1] - o.y) * iy, by = (boxes[k + 4] - o.y) * iy, ny = Math.min(ay, by), fy = Math.max(ay, by);
      const t = Math.max(nx, ny, nz);
      if (t < 0 || t >= best || t >= Math.min(fx, fy, fz)) continue; // t < 0: el origen está dentro
      best = t;
      axis = t === nx ? 0 : t === ny ? 1 : 2;
    }
    if (axis < 0) return null;
    const s = (v: number) => (v > 0 ? -1 : 1);
    return { distance: best, normal: new Vector3(axis === 0 ? s(d.x) : 0, axis === 1 ? s(d.y) : 0, axis === 2 ? s(d.z) : 0) };
  }

  const world: World = {
    spawn, spawnYaw: 0, showcase, colliders, killY: KILL_Y, starsTotal: STARS.length,
    update(dt, playerPos, focus) {
      events.length = 0;
      time.value += dt;
      movePlatforms();
      if (playerPos) track(playerPos, dt);
      animate(dt);
      fireworks.update(dt);
      followShadow(focus ?? playerPos ?? showcase.position);
      return events;
    },
    respawnPoint: () => respawn,
    restoreStars(ids) {
      for (const i of ids) if (Number.isInteger(i) && i >= 0 && i < STARS.length && taken[i] < 0) { taken[i] = 9; collected++; }
    },
    starsTaken: () => STARS.flatMap((_, i) => (taken[i] >= 0 ? [i] : [])),
    canBuild: (x, y, z) => buildRule(x, y, z, i => taken[i] >= 0),
    raycast: cast,
    celebrate: at => fireworks.start(at),
    nearestStar(p) {
      let best: Vector3 | null = null, d = Infinity;
      STARS.forEach((s, i) => {
        const q = Math.hypot(s.x - p.x, s.z - p.z);
        if (taken[i] < 0 && q < d) { d = q; best = starPoints[i]; }
      });
      return best;
    },
  };
  world.update(0, null);
  return world;
}
