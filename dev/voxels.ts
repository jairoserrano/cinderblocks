// Visor de bloques y casas. ?prefab=cabana&cam=x,y,z&at=x,y,z&cut=y (quita lo que esté a esa altura o más) &cutx= &cutz= &hud=0 | ?thumbs=1 | ?bench=1
import { BoxGeometry, Color, DirectionalLight, Fog, HemisphereLight, Mesh, MeshStandardMaterial, NeutralToneMapping, PCFShadowMap, PerspectiveCamera, PlaneGeometry, Scene, Vector3, WebGLRenderer } from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { BLOCKS, FURNITURE_BY_ID, LOT } from '../src/data/build';
import { PREFABS, Voxels, blockThumb } from '../src/build/Voxels';
import type { Rot } from '../src/types';

const q = new URLSearchParams(location.search), num = (k: string, d: number) => Number(q.get(k) ?? d);
const vec = (k: string, d: string) => new Vector3(...((q.get(k) ?? d).split(',').map(Number) as [number, number, number]));
const r = new WebGLRenderer({ canvas: document.querySelector<HTMLCanvasElement>('#c')!, antialias: true, powerPreference: 'high-performance' });
r.toneMapping = NeutralToneMapping; r.toneMappingExposure = 0.85; r.shadowMap.enabled = true; r.shadowMap.type = PCFShadowMap;
const scene = new Scene(), cam = new PerspectiveCamera(num('fov', 50), 1, 0.1, 400);
scene.background = new Color('#9ad8ff'); scene.fog = new Fog('#bfe6ff', 90, 260);
scene.add(new HemisphereLight('#d8ecff', '#b3a6c4', 1.65));
const sun = new DirectionalLight('#fff1d8', 4.1);
sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.03;
Object.assign(sun.shadow.camera, { left: -28, right: 28, top: 28, bottom: -28, near: 1, far: 120 });
scene.add(sun, sun.target);
const O = new Vector3(LOT.x0, LOT.y, LOT.z0);
sun.target.position.copy(O).add(new Vector3(13, 0, 11)); sun.position.copy(sun.target.position).add(new Vector3(28.6, 44, -27.5));
const ground = new Mesh(new PlaneGeometry(400, 400), new MeshStandardMaterial({ color: '#79cf4a', roughness: 1 }));
ground.rotation.x = -Math.PI / 2; ground.receiveShadow = true; scene.add(ground);

const vox = new Voxels();
scene.add(vox.object);
const cut = num('cut', 99), cutx = num('cutx', 99), cutz = num('cutz', 99);
const put = (x: number, y: number, z: number, id: string, rot: Rot = 0) => { if (y < cut && x < cutx && z < cutz) vox.set(O.x + x, O.y + y, O.z + z, { id, rot }); };
const prefab = PREFABS.find(p => p.id === q.get('prefab'));
if (prefab) {
  for (const b of prefab.blocks) put(b.x, b.y, b.z, b.id, b.rot);
  for (const f of prefab.furniture) {
    const d = FURNITURE_BY_ID.get(f.id)!;
    if (f.y >= cut || f.x > cutx || f.z > cutz) continue;
    const m = new Mesh(new BoxGeometry(...d.size), new MeshStandardMaterial({ color: f.color ?? d.color, roughness: 0.8 }));
    const face = new Mesh(new BoxGeometry(d.size[0] * 0.6, d.size[1] * 0.3, 0.04), new MeshStandardMaterial({ color: '#ffffff' }));
    face.position.set(0, d.size[1] * 0.1, d.size[2] / 2); m.add(face); // marca el frente
    m.position.set(O.x + f.x, O.y + f.y + d.size[1] / 2, O.z + f.z); m.rotation.y = f.rot * Math.PI / 2; m.castShadow = m.receiveShadow = true;
    scene.add(m);
  }
} else if (q.has('house')) {
  for (let x = 0; x < 12; x++) for (let y = 0; y < 6; y++) put(x, y, 0, q.get('house')!.split(',')[(x >> 2) % q.get('house')!.split(',').length]);
} else BLOCKS.forEach((b, i) => {
  const x = (i % 8) * 3, z = Math.floor(i / 8) * 4.0;
  if (b.shape === 'stairs') for (let k = 0; k < 4; k++) put(x + (k % 2), 0, z + (k >> 1), b.id, k as Rot);
  else { put(x, 0, z, b.id); put(x + 1, 0, z, b.id); put(x, 1, z, b.id); put(x + 1, 0, z + 1, b.id); }
});
vox.flush();

const size = prefab?.size ?? [24, 3, 20];
cam.position.copy(O).add(vec('cam', `${size[0] + 9},${size[1] + 5},${size[2] + 7}`));
const orbit = new OrbitControls(cam, r.domElement);
orbit.target.copy(O).add(vec('at', `${size[0] / 2 - 1},${Math.min(4, size[1] / 3)},${size[2] / 2}`)); orbit.update();
const hud = document.querySelector<HTMLElement>('#i')!;
if (q.get('hud') === '0') hud.style.display = 'none';
if (q.has('thumbs')) {
  const t = document.querySelector<HTMLElement>('#t')!; t.style.display = 'flex';
  for (const b of BLOCKS) { const d = document.createElement('div'), im = new Image(); im.src = blockThumb(b.id); d.append(im, document.createElement('br'), b.label); t.append(d); }
}
let n = 0, last = performance.now();
const draw = () => {
  const w = innerWidth, h = innerHeight;
  if (r.domElement.width !== w || r.domElement.height !== h) { r.setSize(w, h, false); cam.aspect = w / h; cam.updateProjectionMatrix(); }
  r.info.autoReset = false; r.info.reset(); r.render(scene, cam);
};
/** 12000 bloques: carga completa, por frames y ediciones sueltas. */
async function bench() {
  const g = r.getContext(), sync = () => g.readPixels(0, 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, new Uint8Array(4)), out: Record<string, number> = {}, f = (v: number) => +v.toFixed(2);
  const pct = (a: number[], p: number) => f(a.sort((x, y) => x - y)[Math.floor((a.length - 1) * p)]);
  for (const kind of ['casas', 'azar']) {
    const src = new Voxels();
    let s = 5; const rnd = () => (s = (s * 48271) % 2147483647) / 2147483647;
    if (kind === 'azar') while (src.count < 12000) src.set(LOT.x0 + Math.floor(rnd() * 32), Math.floor(rnd() * 28), LOT.z0 + Math.floor(rnd() * 32), { id: BLOCKS[Math.floor(rnd() * BLOCKS.length)].id, rot: Math.floor(rnd() * 4) as Rot });
    else for (let y = 0; src.count < 12000; y += 14) for (const p of PREFABS) for (const b of p.blocks) { src.set(LOT.x0 + b.x, y + b.y, LOT.z0 + b.z, { id: b.id, rot: b.rot ?? 0 }); if (y > 14) src.set(LOT.x0 + b.z, (y + b.y * 3) % 30, LOT.z0 + b.x, { id: b.id, rot: b.rot ?? 0 }); }
    const data = src.serialize(); let t = performance.now();
    vox.load(data); out[kind + '_bloques'] = vox.count; out[kind + '_load_ms'] = f(performance.now() - t);
    const ups: number[] = []; let total = performance.now();
    while (vox.pending) { t = performance.now(); vox.update(1 / 60); ups.push(performance.now() - t); draw(); await new Promise(requestAnimationFrame); }
    out[kind + '_frames'] = ups.length; out[kind + '_update_max_ms'] = f(Math.max(...ups)); out[kind + '_mallas_ms'] = f(ups.reduce((a, b) => a + b, 0)); out[kind + '_total_ms'] = f(performance.now() - total);
    // Deja sitio para poder añadir.
    for (let k = 0; vox.count > 11700; k++) vox.set(LOT.x0 + (k % 32), Math.floor(k / 1024) % 28, LOT.z0 + (Math.floor(k / 32) % 32), null);
    vox.flush();
    const ed: number[] = [];
    for (let k = 0; k < 200; k++) {
      const x = LOT.x0 + Math.floor(rnd() * 32), y = Math.floor(rnd() * 28), z = LOT.z0 + Math.floor(rnd() * 32), was = vox.get(x, y, z);
      t = performance.now();
      const ok = vox.set(x, y, z, was ? null : { id: 'brick', rot: 0 }); vox.update(0.3); ed.push(performance.now() - t);
      if (!ok) throw new Error('edición rechazada');
      vox.set(x, y, z, was); vox.update(0.3);
    }
    out[kind + '_edit_p50_ms'] = pct(ed, 0.5); out[kind + '_edit_p95_ms'] = pct(ed, 0.95); out[kind + '_edit_max_ms'] = pct(ed, 1);
    draw(); sync(); t = performance.now(); for (let k = 0; k < 60; k++) { orbit.object.position.x += 0.01; draw(); } sync(); out[kind + '_render_ms'] = f((performance.now() - t) / 60);
    out[kind + '_calls'] = r.info.render.calls; out[kind + '_tris'] = r.info.render.triangles;
    t = performance.now(); for (let k = 0; k < 2000; k++) vox.raycast(cam.position, new Vector3(rnd() - 0.9, rnd() - 0.8, rnd() - 0.9), 60); out[kind + '_raycast_us'] = f((performance.now() - t) / 2);
  }
  Object.assign(window, { benchResult: out });
}
const go = q.has('bench') ? bench() : Promise.resolve();
void go.then(() => r.setAnimationLoop(now => {
  const dt = Math.min(0.05, (now - last) / 1000); last = now;
  vox.update(dt); draw();
  if (++n % 30 === 0) hud.textContent = `${vox.count} bloques  ${r.info.render.calls} llamadas  ${(r.info.render.triangles / 1000).toFixed(0)}k tri`;
  Object.assign(window, { frames: n, vox, O });
}));
