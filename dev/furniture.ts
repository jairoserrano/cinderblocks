// Galería de muebles. /dev/furniture.html?ids=sofa,tv&on=1&rot=0..3&t=3&angle=grados&pitch=grados&zoom=1&boxes=1&ghost=1&hud=0
// cat=sala|…  filtra; seated=1 sienta o acuesta un avatar en cada mueble; room=1 cuarto de prueba cerrado; stress=250 rendimiento.
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { Avatar, loadAvatarAssets } from '../src/avatar/Avatar';
import { Furniture, loadFurnitureAssets } from '../src/build/Furniture';
import { FURNITURE, FURNITURE_BY_ID, GRID, MAX_FURNITURE } from '../src/data/build';
import { DEFAULT_LOOK } from '../src/data/catalog';
import type { Collider, Rot } from '../src/types';

const q = new URLSearchParams(location.search), num = (k: string, d: number) => Number(q.get(k) ?? d), has = (k: string) => q.has(k) && q.get(k) !== '0';
const r = new THREE.WebGLRenderer({ canvas: document.querySelector<HTMLCanvasElement>('#c')!, antialias: true, powerPreference: 'high-performance' });
r.toneMapping = THREE.NeutralToneMapping;
r.toneMappingExposure = 0.85;
r.shadowMap.enabled = true;
r.shadowMap.type = THREE.PCFShadowMap;
const scene = new THREE.Scene(), cam = new THREE.PerspectiveCamera(num('fov', 28), 1, 0.1, 400);
scene.background = new THREE.Color('#a9d8f5');
// Mismas luces que World.ts
const sun = new THREE.DirectionalLight('#fff1d8', 4.1);
sun.position.set(-14, 22, 18);
sun.castShadow = true;
sun.shadow.mapSize.set(4096, 4096);
sun.shadow.normalBias = 0.03;
Object.assign(sun.shadow.camera, { left: -16, right: 16, top: 16, bottom: -16, far: 80 });
scene.add(sun, new THREE.HemisphereLight('#d8ecff', '#b3a6c4', 1.65));

await Promise.all([loadFurnitureAssets(), loadAvatarAssets()]);
const F = new Furniture();
scene.add(F.object);
const avatars: { a: Avatar; uid: number }[] = [];
const person = (x: number, y: number, z: number, yaw = 0, uid = 0) => {
  const a = new Avatar(DEFAULT_LOOK);
  a.object.position.set(x, y, z); a.object.rotation.y = yaw;
  scene.add(a.object); avatars.push({ a, uid });
  return a;
};
const on = has('on'), rot = num('rot', 0) as Rot, labels: { el: HTMLElement; p: THREE.Vector3 }[] = [];
let span = 6, center = new THREE.Vector3(0, 0.8, 0);
const player = new THREE.Vector3(0, 0, 4);
const box = (w: number, h: number, d: number, x: number, y: number, z: number, c: string) => {
  const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({ color: c }));
  m.position.set(x, y + h / 2, z); m.castShadow = m.receiveShadow = true; scene.add(m);
};
const put = (id: string, x: number, y: number, z: number, ro: number = 0, o = on, color?: string) => F.add({ id, x, y, z, rot: ro as Rot, color: color ?? FURNITURE_BY_ID.get(id)!.color, on: o })!;
if (has('room')) {
  box(10, 0.2, 8, 0, -0.2, 0, '#d9a86c'); box(10, 3, 0.5, 0, 0, -4.25, '#ffe9d2'); box(0.5, 3, 8, -5.25, 0, 0, '#cdeee6'); box(11, 0.3, 9, 0, 3, 0, '#ffffff');
  put('sofa', -3, 0, 1.5, 2); put('rug_round', -3, 0, 0); put('coffee_table', -3, 0, 0); put('tv', -3, 0, -3.75, 0, on); put('fireplace', 0, 0, -3.5); put('piano', 2.75, 0, -3.5);
  put('floor_lamp', -4.75, 0, -3.75); put('bed_double', 4, 0, 0, 3); put('nightstand', 4.75, 0, 1.25, 3); put('table_lamp', 4.75, 0.5, 1.25, 3); put('bookshelf', -4.75, 0, -1, 1);
  put('painting', 0, 2, -3.75); put('cake', -3.3, 0.5, 0); put('fish_tank', 0, 0, 1); put('teddy', -3.4, 0.48, 1.4, 2);
  span = 9; center.set(0, 1.1, -0.5);
} else if (q.has('stress')) {
  box(80, 0.2, 80, 0, -0.2, 0, '#8fd672');
  for (let i = 0; i < num('stress', 250); i++) put(FURNITURE[i % 50].id, (i % 16) * 2.5 - 19, 0, Math.floor(i / 16) * 2.5 - 19, i % 4, true);
  span = 40;
} else {
  const ids = q.has('ids') ? q.get('ids')!.split(',') : FURNITURE.filter(d => !q.has('cat') || d.cat === q.get('cat')).map(d => d.id);
  const cols = num('cols', Math.ceil(Math.sqrt(ids.length * 1.9))), DX = num('dx', 3), DZ = num('dz', 3.4), rows = Math.ceil(ids.length / cols);
  box(cols * DX + 4, 0.2, rows * DZ + 3, 0, -0.2, 0, '#e8d8c4');
  ids.forEach((id, i) => {
    const x = (i % cols - (cols - 1) / 2) * DX, z = (Math.floor(i / cols) - (rows - 1) / 2) * DZ, d = FURNITURE_BY_ID.get(id)!;
    const y = d.mount === 'wall' ? 0.6 : 0;
    if (has('ghost')) {
      const g = F.createGhost(id, d.color); g.object.position.set(x, y, z); g.object.rotation.y = rot * Math.PI / 2; g.setValid(i % 2 === 0); scene.add(g.object);
    } else {
      const p = put(id, x, y, z, rot, on, q.has('color') ? '#' + q.get('color') : undefined), s = has('seated') ? F.seat(p.uid) : null;
      if (d.action === 'play' && on) F.toggle(p.uid);
      if (s) { const a = person(0, 0, 0, 0, p.uid); a.setPose?.(s.pose); }
    }
    const el = document.createElement('div'); el.className = 'l'; el.textContent = id; if (q.get('hud') !== '0') document.body.append(el);
    labels.push({ el, p: new THREE.Vector3(x, -0.1, z + 1.25) });
  });
  if (!has('seated') && !has('noavatar')) person(-(cols * DX) / 2 - 0.3, 0, (rows - 1) * DZ / 2);
  span = Math.max(cols * DX + 1.5, 4);
}
if (has('boxes')) {
  const out: Collider[] = [];
  F.collectColliders(new THREE.Vector3(-99, -9, -99), new THREE.Vector3(99, 99, 99), out);
  for (const c of out) scene.add(new THREE.Box3Helper(new THREE.Box3(c.min, c.max), new THREE.Color('#ff0000')));
}
const yaw = num('angle', 0) * Math.PI / 180, pitch = num('pitch', 28) * Math.PI / 180;
const orbit = new OrbitControls(cam, r.domElement);
const frame = () => {
  const w = innerWidth, h = innerHeight;
  r.setSize(w, h, false); cam.aspect = w / h; cam.updateProjectionMatrix();
  const D = span / num('zoom', 1) / 2 / Math.tan(cam.fov * Math.PI / 360) / cam.aspect;
  if (q.has('at')) center = new THREE.Vector3(...q.get('at')!.split(',').map(Number) as [number, number, number]);
  orbit.target.copy(center);
  cam.position.set(center.x + Math.sin(yaw) * Math.cos(pitch) * D, center.y + Math.sin(pitch) * D, center.z + Math.cos(yaw) * Math.cos(pitch) * D);
  orbit.update(); cam.updateMatrixWorld();
};
addEventListener('resize', frame); frame();
const tick = (dt: number) => {
  F.update(dt, player);
  for (const { a, uid } of avatars) {
    const s = uid ? F.seat(uid) : null;
    if (s) { a.object.position.copy(s.position); a.object.rotation.y = s.yaw; }
    a.update(dt);
  }
};
for (let t = num('t', 2); t > 0; t -= 1 / 30) tick(1 / 30);
let last = performance.now(), n = 0, acc = 0;
const hud = document.querySelector<HTMLElement>('#i')!;
if (q.get('hud') === '0') hud.style.display = 'none';
const v = new THREE.Vector3();
r.info.autoReset = false;
r.setAnimationLoop(now => {
  acc += now - last;
  if (!has('freeze')) tick(Math.min(0.05, (now - last) / 1000));
  last = now;
  r.info.reset();
  r.render(scene, cam);
  for (const { el, p } of labels) { v.copy(p).project(cam); el.style.left = `${(v.x + 1) / 2 * innerWidth}px`; el.style.top = `${(1 - v.y) / 2 * innerHeight}px`; }
  if (++n % 30 === 0) { hud.textContent = `${r.info.render.calls} llamadas  ${(r.info.render.triangles / 1000).toFixed(0)}k tri  ${(acc / 30).toFixed(1)} ms  ${r.info.programs?.length} programas`; acc = 0; }
  Object.assign(window, { frames: n, stats: { calls: r.info.render.calls, tris: r.info.render.triangles, programs: r.info.programs?.length } });
});
Object.assign(window, { F, Furniture, THREE, FURNITURE, GRID, MAX_FURNITURE, player, tick });
