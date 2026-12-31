// Página de revisión: /dev/avatar.html?set=skins&angle=0  (angle en grados, o turn=1 para girar)
// set: skins | hairs | hats | glasses | backs | faces | patterns | skin | hairhats&hat=<id> | emotes | motion   freeze=<s> congela la animación
import * as THREE from 'three';
import { Avatar, loadAvatarAssets } from '../src/avatar/Avatar';
import * as C from '../src/data/catalog';
import type { AvatarLook, EmoteId } from '../src/types';

const q = new URLSearchParams(location.search), set = q.get('set') ?? 'skins';
const D = C.DEFAULT_LOOK, ids = (o: object) => Object.keys(o).filter(k => k !== 'none');
type Item = { label: string; look: AvatarLook; run?: (a: Avatar) => void };
const list = (o: object, f: (id: string) => Partial<AvatarLook>): Item[] => ids(o).map(id => ({ label: id, look: { ...D, ...f(id) } }));
const extra = Object.fromEntries([...q].filter(([k]) => k in D)) as Partial<AvatarLook>;
const motions: [string, { speed: number; grounded: boolean; vy: number }][] = [['idle', { speed: 0, grounded: true, vy: 0 }], ['walk', { speed: 4, grounded: true, vy: 0 }], ['run', { speed: 8, grounded: true, vy: 0 }], ['jump', { speed: 4, grounded: false, vy: 8 }], ['fall', { speed: 4, grounded: false, vy: -8 }]];
const sets: Record<string, () => Item[]> = {
  skins: () => C.SKINS.map(s => ({ label: s.label, look: { ...D, ...s.look } })),
  hairs: () => list(C.HAIRS, id => ({ hair: id as C.HairId, hairColor: q.get('hc') ?? '#b5763a' })),
  hats: () => list(C.HATS, id => ({ hat: id as C.HatId })),
  glasses: () => list(C.GLASSES, id => ({ glasses: id as C.GlassesId, glassesColor: '#ff4d5e' })),
  backs: () => list(C.BACKS, id => ({ back: id as C.BackId, hair: 'hair_short' })),
  faces: () => list(C.FACES, id => ({ face: id as C.FaceId, hair: 'hair_short' })),
  patterns: () => list(C.PATTERNS, id => ({ pattern: id as C.PatternId, hair: 'hair_short' })),
  skin: () => C.SKIN_COLORS.map((c, i) => ({ label: c, look: { ...D, skinColor: c, face: ids(C.FACES)[i % 8] as C.FaceId, hair: 'hair_short' } })),
  hairhats: () => list(C.HAIRS, id => ({ hair: id as C.HairId, hairColor: '#f0c75e', hat: (q.get('hat') ?? 'hat_cap') as C.HatId })),
  emotes: () => (['wave', 'dance', 'jump', 'spin'] as EmoteId[]).map(e => ({ label: e, look: D, run: a => a.playEmote(e) })),
  motion: () => motions.map(([label, m]) => ({ label, look: { ...D, ...C.SKINS[2].look }, run: a => a.setMotion(m) })),
};

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(devicePixelRatio);
renderer.shadowMap.enabled = true;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
document.body.append(renderer.domElement);
const scene = new THREE.Scene();
scene.background = new THREE.Color('#cfe8ff');
scene.add(new THREE.HemisphereLight('#ffffff', '#b9c4a8', 2.2));
const sun = new THREE.DirectionalLight('#fff3dc', 2.8);
sun.position.set(4, 9, 8); sun.castShadow = true; sun.shadow.mapSize.set(4096, 4096); sun.shadow.normalBias = .02;
Object.assign(sun.shadow.camera, { left: -9, right: 9, top: 6, bottom: -6 });
scene.add(sun);

await loadAvatarAssets();
const items = (sets[set] ?? sets.skins)();
const cols = Number(q.get('cols') ?? Math.min(items.length, 6)), rows = Math.ceil(items.length / cols), DX = 1.55, DY = 2.35;
const angle = Number(q.get('angle') ?? 0) * Math.PI / 180;
const camera = new THREE.PerspectiveCamera(16, 1, .1, 200);
const floorMat = new THREE.MeshStandardMaterial({ color: '#a8dba0' });
const avatars = items.map((it, i) => {
  const a = new Avatar({ ...it.look, ...extra }), r = Math.floor(i / cols), n = r === rows - 1 ? items.length - r * cols : cols;
  a.object.position.set(((i % cols) - (n - 1) / 2) * DX, -r * DY, 0);
  a.object.rotation.y = angle;
  scene.add(a.object);
  const disc = new THREE.Mesh(new THREE.CylinderGeometry(.55, .55, .06, 40), floorMat);
  disc.position.copy(a.object.position).y -= .03; disc.receiveShadow = true; scene.add(disc);
  it.run?.(a);
  const el = document.createElement('div'); el.className = 'l'; el.textContent = it.label; document.body.append(el);
  return { a, el };
});
function layout() {
  renderer.setSize(innerWidth, innerHeight);
  camera.aspect = innerWidth / innerHeight;
  const h = Math.max(rows * DY + .15, (cols * DX) / camera.aspect), cy = -((rows - 1) * DY) / 2 + 1.0;
  camera.position.set(0, cy + .9, h / 2 / Math.tan(8 * Math.PI / 180));
  camera.lookAt(0, cy, 0); camera.updateProjectionMatrix(); camera.updateMatrixWorld();
  for (const { a, el } of avatars) {
    const v = a.object.position.clone(); v.y -= .1; v.project(camera);
    el.style.left = `${(v.x + 1) / 2 * innerWidth}px`; el.style.top = `${(1 - v.y) / 2 * innerHeight}px`;
  }
}
addEventListener('resize', layout); layout();
const freeze = q.has('freeze') ? Number(q.get('freeze')) : null;
if (freeze !== null) for (let t = 0; t < freeze; t += 1 / 60) avatars.forEach(({ a }) => a.update(1 / 60));
let last = performance.now();
renderer.setAnimationLoop(now => {
  const dt = (now - last) / 1000; last = now;
  if (freeze === null) for (const { a } of avatars) { a.update(dt); if (q.get('turn')) a.object.rotation.y += dt * .8; }
  renderer.render(scene, camera);
  document.body.dataset.ready = '1';
});
Object.assign(window, { avatars: avatars.map(x => x.a), renderer, D, C });
