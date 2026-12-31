import { CanvasTexture, DirectionalLight, NeutralToneMapping, PCFShadowMap, PerspectiveCamera, Scene, Sprite, SpriteMaterial, SRGBColorSpace, Vector3, WebGLRenderer } from 'three';
import { Avatar, loadAvatarAssets } from './avatar/Avatar';
import { createWorld } from './world/World';
import { createUI } from './ui/UI';
import { sound } from './ui/sound';
import { Input } from './player/Input';
import { Player, type MoveCommand } from './player/Player';
import { FollowCamera } from './player/FollowCamera';
import { Voxels } from './build/Voxels';
import { Furniture, loadFurnitureAssets } from './build/Furniture';
import { Builder } from './build/Builder';
import { PREFABS } from './build/prefabs';
import { FURNITURE_BY_ID, LOT } from './data/build';
import { createStory, INTRO } from './story/Story';
import { autosave, loadGame } from './save';
import type { AvatarLook, Collider, EmoteId, GameFact, Placed } from './types';

const EMOTES: EmoteId[] = ['wave', 'dance', 'jump', 'spin'];
const FIXED = 1 / 120;

const canvas = document.querySelector<HTMLCanvasElement>('#game')!;
const renderer = new WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
renderer.toneMapping = NeutralToneMapping;
renderer.toneMappingExposure = 0.85;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = PCFShadowMap;
const scene = new Scene();
const camera = new PerspectiveCamera(55, 1, 0.1, 600);

let mode: 'loading' | 'creator' | 'intro' | 'play' = 'loading';
let paused = false;
let previewYaw = 0;
let avatar: Avatar | null = null;
const input = new Input(canvas);
const player = new Player();
const follow = new FollowCamera(camera);

const ui = createUI(document.querySelector<HTMLElement>('#ui')!, {
  onLookChange: look => {
    avatar?.applyLook(look);
    if (mode === 'play') drawTag(look.name);
  },
  onPreviewRotate: d => { previewYaw += d; },
  onPlay: startPlay,
  onOpenCreator: openCreator,
  onEmote: emote,
  onPause: p => {
    paused = p;
    syncInput();
  },
  onInteract: interact,
  onDialogue: i => showTalk(story.answer(i)),
  onIntroNext: () => playShot(shot + 1),
  onIntroSkip: endIntro,
  onReplayIntro: startIntro,
  onBuildToggle: setBuilding,
  onBuildSelect: sel => { builder.selection = sel; syncBuild(); },
  onBuildRotate: () => builder.rotate(),
  onBuildUndo: undo,
  onPrefab: id => {
    const p = PREFABS.find(q => q.id === id);
    if (!p) return;
    leaveLot();
    builder.prefab(p);
    sound.play('quest');
    ui.toast(`¡${p.label} lista! Entra y decórala a tu gusto.`);
  },
  onClearLot: () => { leaveLot(); builder.clearLot(); sound.play('remove'); },
});

let inLot = false;
const checkLot = () => player.pos.x > LOT.x0 && player.pos.x < LOT.x1 && player.pos.z > LOT.z0 && player.pos.z < LOT.z1;
const tmp = new Vector3(), look = new Vector3(), lo = new Vector3(), hi = new Vector3();
const near: Collider[] = [];
const way = { angle: 0, distance: 0 };
let started = false;
const saved = loadGame();
const voxels = new Voxels();
let furniture!: Furniture;

ui.setLoading(0.1);
const world = await start();
// El avatar en juego y el del creador son el mismo objeto.
const hero = avatar!;
scene.add(voxels.object, furniture.object);
const story = createStory(scene, () => ui.currentLook.name);
/** Caja del jugador, para no construir encima. */
const body: Collider = { min: new Vector3(), max: new Vector3(), kind: 'solid' };
const builder = new Builder(camera, world, voxels, furniture, () => [body, ...story.colliders]);
scene.add(builder.object);

world.restoreStars(saved.stars);
voxels.load(saved.blocks);
furniture.load(saved.furniture);
story.load(saved.story);
story.starFinder = p => world.nearestStar(p);
let introSeen = saved.introSeen;
const save = autosave(
  () => ({ blocks: voxels.serialize(), furniture: furniture.serialize(), story: story.serialize(), stars: world.starsTaken(), introSeen }),
  () => ui.toast('No se pudo guardar: el navegador no tiene espacio.'),
);
let building = false;
let talking = false;
let shot = 0, shotTime = 0;
/** Mueble en el que está sentada y sitio al que vuelve al levantarse. */
let seated: { back: Vector3; uid: number } | null = null;
builder.onChange = () => { tell(builder.home()); syncBuild(); };
// Luz suave de frente para que en el creador se vean bien la cara y los colores elegidos.
const fill = new DirectionalLight('#fff4e8', 0);
scene.add(fill, fill.target);
const tag = new Sprite(new SpriteMaterial({ transparent: true, depthWrite: false }));
tag.visible = false;
tag.renderOrder = 10; // por encima del agua y las nubes transparentes
scene.add(tag);
if (import.meta.env.DEV) Object.assign(window, { game: { player, world, voxels, furniture, builder, story, follow, renderer, scene, camera, hero, get mode() { return mode; } } });

ui.setStars(world.starsTaken().length, world.starsTotal);
ui.setUnlocked(story.unlocked);
tell({ type: 'star', collected: world.starsTaken().length, total: world.starsTotal });
tell(builder.home());
ui.setLoading(1, true);
openCreator();
resize();
addEventListener('resize', resize);
input.onKey = (code, ctrl) => {
  const digit = /^Digit([1-9])$/.exec(code);
  if (ctrl) { if (building) undo(); }
  else if (code === 'KeyB') setBuilding(!building);
  else if (code === 'KeyE') interact();
  else if (building && code === 'KeyI') ui.keys.toggleInventory();
  else if (building && code === 'KeyR') builder.rotate();
  else if (building && code === 'KeyX') ui.keys.toggleRemove();
  else if (digit && building) ui.keys.pickSlot(Number(digit[1]) - 1);
  else if (digit && Number(digit[1]) <= EMOTES.length) emote(EMOTES[Number(digit[1]) - 1]);
};
input.onClick = (x, y, button) => { if (building && button !== 1) buildAt(x, y, button === 2); };

let last = performance.now();
let acc = 0;
const cmd: MoveCommand = { x: 0, z: 0, run: false, jump: false };
renderer.setAnimationLoop(now => {
  const dt = Math.min(0.05, (now - last) / 1000);
  last = now;
  if (mode === 'creator') tickCreator(dt);
  else if (mode === 'intro') tickIntro(dt);
  else if (mode === 'play' && !paused) tickPlay(dt);
  renderer.render(scene, camera);
});

async function start() {
  try {
    let done = 0;
    const track = <T,>(p: Promise<T>) => p.then(v => { ui.setLoading(0.1 + 0.3 * ++done); return v; });
    const [w] = await Promise.all([track(createWorld(scene)), track(loadAvatarAssets()), track(loadFurnitureAssets())]);
    furniture = new Furniture();
    avatar = new Avatar(ui.currentLook);
    scene.add(avatar.object);
    return w;
  } catch (e) {
    ui.toast('No se pudo cargar la isla. Recarga la página para intentarlo otra vez.');
    throw e;
  }
}

function openCreator() {
  standUp();
  setBuilding(false);
  mode = 'creator';
  paused = false;
  syncInput();
  previewYaw = 0;
  tag.visible = false;
  fill.intensity = 1.5;
  hero.object.visible = true;
  hero.object.position.copy(world.showcase.position);
  hero.setMotion({ speed: 0, grounded: true, vy: 0 });
  ui.showCreator();
}

function startPlay(look: AvatarLook) {
  hero.applyLook(look);
  drawTag(look.name);
  mode = 'play';
  fill.intensity = 0;
  paused = false;
  camera.clearViewOffset();
  // Tras cambiar de look se sigue desde donde estaba.
  if (!started) player.teleport(world.spawn, world.spawnYaw);
  started = true;
  placeHero(0);
  follow.reset(player.pos, player.yaw);
  syncInput();
  acc = 0;
  ui.showHud();
  refreshStory();
  if (!introSeen) startIntro();
}

function syncInput() {
  input.reset();
  input.enabled = mode === 'play' && !paused && !talking;
}

// ------------------------------------------------------------------ introducción
function startIntro() {
  standUp();
  setBuilding(false);
  mode = 'intro';
  paused = false;
  syncInput();
  tag.visible = false;
  playShot(0);
}
function playShot(i: number) {
  if (mode !== 'intro') return;
  if (i >= INTRO.length) return endIntro();
  shot = i;
  shotTime = 0;
  ui.showIntro({ title: INTRO[i].title, text: INTRO[i].text, index: i, total: INTRO.length });
}
function endIntro() {
  if (mode !== 'intro') return;
  mode = 'play';
  introSeen = true;
  save();
  ui.showIntro(null);
  follow.reset(player.pos, player.yaw);
  syncInput();
}
function tickIntro(dt: number) {
  const s = INTRO[shot];
  // Al acabar el vuelo la cámara espera: quien lee marca el ritmo.
  shotTime = Math.min(s.seconds, shotTime + dt);
  const t = shotTime / s.seconds, k = t * t * (3 - 2 * t);
  look.set(...s.lookFrom).lerp(tmp.set(...s.lookTo), k);
  world.update(dt, null, look);
  story.update(dt, player.pos);
  voxels.update(dt);
  furniture.update(dt, player.pos);
  hero.update(dt);
  camera.position.set(...s.from).lerp(tmp.set(...s.to), k);
  camera.lookAt(look);
}

// ------------------------------------------------------------------ historia
function tell(f: GameFact) {
  story.fact(f);
  refreshStory();
  save();
}
function refreshStory() {
  for (const e of story.takeEvents()) {
    if (e.type === 'questDone') {
      sound.play('quest');
      ui.toast(`¡Misión cumplida! ${e.title}`);
    } else if (e.type === 'unlock') {
      ui.setUnlocked(story.unlocked);
      ui.toast(`Nuevo mueble: ${FURNITURE_BY_ID.get(e.furniture)?.label ?? e.furniture}`);
    } else world.celebrate(tmp.set((LOT.x0 + LOT.x1) / 2, LOT.y + 8, (LOT.z0 + LOT.z1) / 2));
  }
  ui.setQuests(story.quest, story.quests);
}
function showTalk(node: ReturnType<typeof story.answer>) {
  talking = node !== null;
  syncInput();
  if (node) sound.play('talk');
  ui.showDialogue(node);
  refreshStory();
  save();
}

// ------------------------------------------------------------------ interacción
const USE: Record<string, string> = { sit: 'Sentarte', lie: 'Acostarte', play: 'Tocar', toggle: 'Usar' };
/** Mueble utilizable más cercano, al alcance de la mano. */
function usable(): Placed | null {
  let best: Placed | null = null, score = 1.9;
  for (const p of furniture.items.values()) {
    const def = FURNITURE_BY_ID.get(p.id)!;
    if (!def.action || p.y > player.pos.y + 1.8 || p.y + def.size[1] < player.pos.y - 0.2) continue;
    const [w, d] = p.rot % 2 ? [def.size[2], def.size[0]] : [def.size[0], def.size[2]];
    const dx = p.x - player.pos.x, dz = p.z - player.pos.z;
    const gap = Math.hypot(Math.max(0, Math.abs(dx) - w / 2), Math.max(0, Math.abs(dz) - d / 2));
    // Entre dos parecidos gana el que tiene delante.
    const s = gap - 0.5 * ((dx * Math.sin(player.yaw) + dz * Math.cos(player.yaw)) / (Math.hypot(dx, dz) || 1));
    if (gap < 1.4 && s < score) { score = s; best = p; }
  }
  return best;
}
function promptText(): string | null {
  if (seated) return 'Levantarte';
  const npc = building ? null : story.nearest(player.pos);
  if (npc) return `Hablar con ${npc.name}`;
  const p = usable();
  if (!p) return null;
  const def = FURNITURE_BY_ID.get(p.id)!;
  return def.action === 'door' ? (p.on ? 'Cerrar puerta' : 'Abrir puerta') : `${USE[def.action!]} · ${def.label}`;
}
function interact() {
  if (mode !== 'play' || paused || talking) return;
  if (seated) return standUp();
  const npc = building ? null : story.nearest(player.pos);
  if (npc) return showTalk(story.talk(npc.id));
  const p = usable();
  if (!p) return;
  const { action } = FURNITURE_BY_ID.get(p.id)!;
  const seat = action === 'sit' || action === 'lie' ? furniture.seat(p.uid) : null;
  if (seat) {
    seated = { back: player.pos.clone(), uid: p.uid };
    player.teleport(seat.position, seat.yaw);
    hero.setPose(seat.pose);
  } else {
    furniture.toggle(p.uid);
    sound.play(action === 'play' ? 'piano' : action === 'door' ? 'door' : 'click');
  }
  tell({ type: 'use', furniture: p.id });
}
function standUp() {
  if (!seated) return;
  player.teleport(seated.back);
  hero.setPose('none');
  seated = null;
}

// ------------------------------------------------------------------ construcción
function setBuilding(on: boolean) {
  if (on && (mode !== 'play' || talking)) return;
  if (on) standUp();
  building = on;
  if (!on) builder.hide();
  syncBuild();
}
function syncBuild() {
  inLot = checkLot();
  ui.setBuild(building ? { selection: builder.selection, blocks: voxels.count, furniture: furniture.items.size, canUndo: builder.canUndo, inLot } : null);
}
function undo() {
  if (seated) standUp();
  if (builder.undo()) sound.play('remove');
}
function buildAt(x: number, y: number, remove: boolean) {
  const r = builder.act(x, y, player.pos, follow.yaw, remove);
  if (r.ok) sound.play(r.removed ? 'remove' : 'place');
  else if (r.reason) {
    sound.play('error');
    ui.toast(r.reason);
  }
}
/** Saca a la jugadora a la entrada antes de cambiar toda la parcela. */
function leaveLot() {
  standUp();
  if (!checkLot()) return;
  player.teleport(tmp.set(LOT.x1 - 1.5, LOT.y + 0.02, -2), -Math.PI / 2);
  follow.reset(player.pos, player.yaw);
}

function emote(id: EmoteId) {
  if (mode === 'play' && !paused) hero.playEmote(id);
}

function tickCreator(dt: number) {
  world.update(dt, null);
  const { position, yaw } = world.showcase;
  hero.object.rotation.y = yaw + previewYaw;
  hero.update(dt);
  // Encuadra al personaje dentro del hueco que deja el panel.
  const r = ui.previewRect(), w = innerWidth, h = innerHeight;
  const half = Math.tan((camera.fov * Math.PI) / 360);
  const dist = Math.max((2.9 / 2 / half) * (h / Math.max(r.height, 1)), (2.4 / 2 / half) * (h / Math.max(r.width, 1)));
  camera.position.set(position.x + Math.sin(yaw) * dist, position.y + 1.45, position.z + Math.cos(yaw) * dist);
  camera.lookAt(position.x, position.y + 1.1, position.z);
  fill.position.copy(camera.position);
  fill.target.position.copy(position);
  camera.setViewOffset(w, h, w / 2 - (r.x + r.width / 2), h / 2 - (r.y + r.height / 2), w, h);
}

function tickPlay(dt: number) {
  const t = ui.readTouch();
  follow.rotate(input.lookX + t.lookX, input.lookY + t.lookY, input.zoom);
  input.lookX = input.lookY = input.zoom = 0;
  const mx = input.moveX + t.moveX, my = input.moveY + t.moveY;
  const s = Math.sin(follow.yaw), c = Math.cos(follow.yaw);
  cmd.x = s * my - c * mx;
  cmd.z = c * my + s * mx;
  cmd.run = input.run || Math.hypot(t.moveX, t.moveY) > 0.92;
  cmd.jump = input.takeJump() || t.jump || cmd.jump;
  if (talking) cmd.x = cmd.z = 0, cmd.jump = false;
  if (building && t.tap) buildAt(t.tap.x, t.tap.y, false);
  if (seated && (cmd.jump || Math.hypot(cmd.x, cmd.z) > 0.3 || !furniture.items.has(seated.uid))) {
    standUp();
    cmd.jump = false;
  }

  for (const e of world.update(dt, player.pos)) {
    if (e.type === 'star') {
      ui.setStars(e.collected, e.total);
      sound.play('star');
      tell({ type: 'star', collected: e.collected, total: e.total });
      if (e.collected === e.total) ui.toast('¡Encontraste todas las estrellas!');
    } else if (e.type === 'checkpoint') {
      sound.play('checkpoint');
      ui.toast(e.label);
      tell({ type: 'checkpoint', index: e.index });
    } else {
      ui.toast(e.label);
      tell({ type: 'zone', id: e.id });
    }
  }
  story.update(dt, player.pos);
  voxels.update(dt);
  furniture.update(dt, player.pos);

  // Colisiones: mundo fijo, vecinos y lo construido alrededor.
  near.length = 0;
  for (const k of world.colliders) near.push(k);
  for (const k of story.colliders) near.push(k);
  lo.copy(player.pos).addScalar(-2.5);
  hi.copy(player.pos).addScalar(2.5).setY(player.pos.y + 4);
  voxels.collectColliders(lo, hi, near);
  furniture.collectColliders(lo, hi, near);
  player.carry(near);
  if (seated) acc = 0;
  else acc += dt;
  while (acc >= FIXED) {
    acc -= FIXED;
    const ev = player.step(FIXED, cmd, near);
    cmd.jump = false;
    if (ev) sound.play(ev === 'land' ? 'land' : 'jump');
  }
  if (player.pos.y < world.killY) {
    player.teleport(world.respawnPoint());
    follow.reset(player.pos, follow.yaw);
    ui.toast('¡Al agua! Vuelves al último punto de control.');
  }
  placeHero(dt);
  follow.update(dt, player.pos, world.colliders, clearView);
  hero.object.visible = camera.position.distanceTo(tmp.copy(player.pos).setY(player.pos.y + 1.4)) > 1.3;
  tag.visible = hero.object.visible;
  tag.position.set(player.pos.x, player.pos.y + 2.6, player.pos.z);

  if (building) {
    if (checkLot() !== inLot) syncBuild();
    if (input.pointer) builder.preview(input.pointer.x, input.pointer.y, player.pos, follow.yaw);
    else builder.hide();
  }
  ui.setPrompt(talking ? null : promptText());
  const goal = talking || building ? null : story.waypoint();
  if (goal) {
    const dx = goal.x - player.pos.x, dz = goal.z - player.pos.z, d = Math.hypot(dx, dz);
    way.angle = Math.atan2(dz * s - dx * c, dx * s + dz * c);
    way.distance = d;
    ui.setWaypoint(d > 4 ? way : null);
  } else ui.setWaypoint(null);
}
const clearView = (from: Vector3, dir: Vector3, max: number) => voxels.raycast(from, dir, max)?.distance ?? max;

function placeHero(dt: number) {
  hero.object.position.copy(player.pos);
  hero.object.rotation.y = player.yaw;
  hero.setMotion({ speed: seated ? 0 : Math.hypot(player.vel.x, player.vel.z), grounded: seated !== null || player.grounded, vy: seated ? 0 : player.vel.y });
  hero.update(dt);
  body.min.set(player.pos.x - 0.35, player.pos.y, player.pos.z - 0.35);
  body.max.set(player.pos.x + 0.35, player.pos.y + 1.8, player.pos.z + 0.35);
}

function drawTag(name: string) {
  const cv = document.createElement('canvas');
  cv.width = 512;
  cv.height = 96;
  const g = cv.getContext('2d')!;
  g.font = '600 52px Fredoka, sans-serif';
  g.textAlign = 'center';
  g.textBaseline = 'middle';
  g.lineJoin = 'round';
  g.lineWidth = 12;
  g.strokeStyle = '#23263a';
  g.strokeText(name, 256, 50, 480);
  g.fillStyle = '#fff';
  g.fillText(name, 256, 50, 480);
  tag.material.map?.dispose();
  tag.material.map = new CanvasTexture(cv);
  tag.material.map.colorSpace = SRGBColorSpace;
  tag.material.needsUpdate = true;
  tag.scale.set(1.75, 0.33, 1);
}

function resize() {
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
  renderer.setSize(innerWidth, innerHeight, false);
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
}
