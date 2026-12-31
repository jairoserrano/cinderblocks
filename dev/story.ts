// Visor de la historia. ?npc=lia[&back=1] | ?shot=0&k=0.5 (sin k: vuela) | ?pose=sit|lie[&side=1] | ?cam=x,y,z&at=x,y,z
// Extras: lights=7 (colores del arco), party=1 (fiesta con fuegos), done=1 (todo hecho), hud=0, t=segundos previos
import { BoxGeometry, Mesh, MeshStandardMaterial, NeutralToneMapping, PCFShadowMap, PerspectiveCamera, Scene, Vector3, WebGLRenderer } from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { Avatar, loadAvatarAssets } from '../src/avatar/Avatar';
import { DEFAULT_LOOK, SKINS } from '../src/data/catalog';
import { NPCS } from '../src/data/npcs';
import { INTRO, createStory } from '../src/story/Story';
import { groundY } from '../src/world/layout';
import { createWorld } from '../src/world/World';

const q = new URLSearchParams(location.search), num = (k: string, d: number) => Number(q.get(k) ?? d);
const vec = (k: string, d: string) => new Vector3(...((q.get(k) ?? d).split(',').map(Number) as [number, number, number]));
const r = new WebGLRenderer({ canvas: document.querySelector<HTMLCanvasElement>('#c')!, antialias: true, powerPreference: 'high-performance' });
r.toneMapping = NeutralToneMapping;
r.toneMappingExposure = 0.85;
r.shadowMap.enabled = true;
r.shadowMap.type = PCFShadowMap;
const scene = new Scene(), cam = new PerspectiveCamera(55, 1, 0.1, 600), orbit = new OrbitControls(cam, r.domElement);
const [world] = await Promise.all([createWorld(scene), loadAvatarAssets()]);
const story = createStory(scene, () => 'Iris');
story.starFinder = p => world.nearestStar(p);
const hero = new Avatar(DEFAULT_LOOK);
const player = new Vector3(0, 0, -9.5), crowd: ((dt: number) => void)[] = [];
let focus: Vector3 | undefined, shot = -1;
const see = (from: Vector3, to: Vector3) => { cam.position.copy(from); orbit.target.copy(to); orbit.update(); };

const LIGHTS = ['casa', 'muebles', 'playa', 'bosque', 'torre', 'cerro', 'fiesta'];
const base = ['inicio', 'parcela'], n = q.has('done') || q.has('party') ? 6 : num('lights', 0);
if (n || q.has('party')) story.load({ done: [...base, ...LIGHTS.slice(0, n), ...(q.has('done') || num('lights', 0) > 6 ? ['fiesta'] : [])] });

if (q.has('npc')) {
  const d = NPCS.find(o => o.id === q.get('npc'))!, a = (d.yaw * Math.PI) / 180, y = groundY(d.x, d.z);
  player.set(d.x + Math.sin(a) * 2.1, y, d.z + Math.cos(a) * 2.1);
  hero.object.rotation.y = a + Math.PI;
  scene.add(hero.object);
  const s = Math.sin(a + 0.35), c = Math.cos(a + 0.35);
  see(new Vector3(d.x + s * 6, y + 2.7, d.z + c * 6), new Vector3(d.x, y + 1.45, d.z));
} else if (q.has('shot')) {
  shot = num('shot', 0);
  orbit.enabled = false;
} else if (q.has('pose')) {
  // Muestrario en la parcela: asiento a 0.35 m y colchón a 0.5 m
  const pose = q.get('pose') as 'sit' | 'lie', looks = [DEFAULT_LOOK, ...SKINS.map(s => ({ ...DEFAULT_LOOK, ...s.look }))].slice(0, 7);
  looks.forEach((l, i) => {
    const av = new Avatar(l), x = -91 + i * 1.8, z = 0;
    const m = new Mesh(pose === 'sit' ? new BoxGeometry(0.9, 0.35, 0.7) : new BoxGeometry(1.1, 0.5, 2.1), new MeshStandardMaterial({ color: '#f3dfb6' }));
    m.position.set(x, pose === 'sit' ? 0.175 : 0.25, z);
    m.castShadow = m.receiveShadow = true;
    av.object.position.set(x, pose === 'sit' ? 0 : 0.5, z);
    av.setPose(pose);
    scene.add(m, av.object);
    let undo = num('undo', -1), t = 0;
    crowd.push(dt => { t += dt; av.update(dt); if (undo > 0 && t > undo) { undo = -1; av.setPose('none'); av.playEmote('wave'); } });
  });
  player.set(-85, 0, 5);
  if (q.has('cam')) see(vec('cam', ''), vec('at', '')); else see(q.has('side') ? new Vector3(-94.5, 1.7, 3.2) : new Vector3(-85.6, 3.4, 8.6), new Vector3(-85.6, 0.6, 0));
} else {
  if (q.has('player')) { player.copy(vec('player', '0,0,0')); scene.add(hero.object); }
  see(vec('cam', '-3,3,-13'), vec('at', '-3.7,1.4,-5.4'));
  focus = q.has('player') ? player : orbit.target;
}
hero.object.position.copy(player);
function step(dt: number) {
  world.update(dt, null, focus ?? player);
  story.update(dt, player);
  hero.update(dt);
  for (const f of crowd) f(dt);
}
let shotTime = 0;
function fly(dt: number) {
  const s = INTRO[shot];
  shotTime = Math.min(s.seconds, shotTime + dt);
  const t = q.has('k') ? num('k', 0) : shotTime / s.seconds, k = t * t * (3 - 2 * t);
  cam.position.set(...s.from).lerp(new Vector3(...s.to), k);
  const at = new Vector3(...s.lookFrom).lerp(new Vector3(...s.lookTo), k);
  cam.lookAt(at);
  focus = at;
  if (!q.has('k') && shotTime >= s.seconds) { shot = (shot + 1) % INTRO.length; shotTime = 0; }
}
if (q.has('party')) { player.copy(vec('player', '-74,0,-2')); hero.object.position.copy(player); scene.add(hero.object); world.celebrate(new Vector3(-80, 6, -2)); }
const hud = document.querySelector<HTMLElement>('#i')!;
if (q.get('hud') === '0') hud.style.display = 'none';
for (let t = num('t', 1.2); t > 0; t -= 1 / 30) step(1 / 30);
let last = performance.now(), frames = 0;
r.info.autoReset = false;
r.setAnimationLoop(now => {
  const dt = Math.min(0.05, (now - last) / 1000);
  last = now;
  const w = innerWidth, h = innerHeight;
  if (r.domElement.width !== w || r.domElement.height !== h) { r.setSize(w, h, false); cam.aspect = w / h; cam.updateProjectionMatrix(); }
  if (shot >= 0) fly(dt);
  step(dt);
  r.info.reset();
  r.render(scene, cam);
  frames++;
  hud.textContent = `${r.info.render.calls} draw calls  ${(r.info.render.triangles / 1000).toFixed(0)}k tri`;
  Object.assign(window, { frames, calls: r.info.render.calls, story, world, scene });
});
