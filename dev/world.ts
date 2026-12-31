// Visor del mundo. ?cam=x,y,z&at=x,y,z&player=x,y,z&colliders=1&t=segundos&hud=0&tm=neutral&exp=1
import { ACESFilmicToneMapping, NeutralToneMapping, BoxGeometry, CapsuleGeometry, Color, EdgesGeometry, InstancedMesh, LineBasicMaterial, LineSegments, Matrix4, Mesh, MeshBasicMaterial, MeshStandardMaterial, PCFShadowMap, PerspectiveCamera, Quaternion, Scene, Vector3, WebGLRenderer } from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { createWorld } from '../src/world/World';

const q = new URLSearchParams(location.search);
const vec = (k: string, d: string) => new Vector3(...((q.get(k) ?? d).split(',').map(Number) as [number, number, number]));
const r = new WebGLRenderer({ canvas: document.querySelector<HTMLCanvasElement>('#c')!, antialias: true, powerPreference: 'high-performance' });
r.toneMapping = q.get('tm') === 'neutral' ? NeutralToneMapping : ACESFilmicToneMapping;
r.toneMappingExposure = Number(q.get('exp') ?? 1);
r.shadowMap.enabled = true;
r.shadowMap.type = PCFShadowMap;
const scene = new Scene(), cam = new PerspectiveCamera(Number(q.get('fov') ?? 55), 1, 0.1, 600);
cam.position.copy(vec('cam', '70,60,-90'));
const orbit = new OrbitControls(cam, r.domElement);
orbit.target.copy(vec('at', '0,0,5'));
orbit.update();
const world = await createWorld(scene);
const player = q.has('player') ? vec('player', '0,0,0') : null;
if (player) {
  const m = new Mesh(new CapsuleGeometry(0.33, 1.14), new MeshStandardMaterial({ color: '#ff6fb5' }));
  m.position.copy(player).y += 0.9;
  m.castShadow = true;
  scene.add(m);
}
let wire: InstancedMesh | null = null;
if (q.has('colliders')) {
  wire = new InstancedMesh(new BoxGeometry(1, 1, 1), new MeshBasicMaterial({ transparent: true, opacity: 0.28, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1 }), world.colliders.length);
  const e = new EdgesGeometry(new BoxGeometry(1, 1, 1));
  world.colliders.forEach((c, i) => {
    const ctr = c.min.clone().add(c.max).multiplyScalar(0.5), s = c.max.clone().sub(c.min);
    wire!.setMatrixAt(i, new Matrix4().compose(ctr, new Quaternion(), s));
    wire!.setColorAt(i, new Color(c.kind === 'bounce' ? '#00ff66' : '#ff2222'));
    const l = new LineSegments(e, new LineBasicMaterial({ color: c.kind === 'bounce' ? '#00ff66' : '#c00000' }));
    l.position.copy(ctr);
    l.scale.copy(s);
    scene.add(l);
  });
  scene.add(wire);
}
const hud = document.querySelector<HTMLElement>('#i')!;
if (q.get('hud') === '0') hud.style.display = 'none';
for (let t = Number(q.get('t') ?? 3); t > 0; t -= 0.05) world.update(0.05, player);
let last = performance.now(), n = 0, acc = 0;
r.setAnimationLoop(now => {
  const dt = Math.min(0.05, (now - last) / 1000);
  acc += now - last;
  last = now;
  const w = innerWidth, h = innerHeight;
  if (r.domElement.width !== w || r.domElement.height !== h) { r.setSize(w, h, false); cam.aspect = w / h; cam.updateProjectionMatrix(); }
  world.update(dt, player);
  r.info.autoReset = false;
  r.info.reset();
  r.render(scene, cam);
  if (++n % 30 === 0) { hud.textContent = `${r.info.render.calls} draw calls  ${(r.info.render.triangles / 1000).toFixed(0)}k tri  ${(acc / 30).toFixed(1)} ms`; acc = 0; }
  Object.assign(window, { stats: { calls: r.info.render.calls, tris: r.info.render.triangles }, frames: n, world });
});
