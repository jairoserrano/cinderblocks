// ?bar muestra botones para cada estado; ?s=build,blocks (ver STATES) abre estados al cargar.
// Banco de pruebas de la interfaz: un muñeco plano ocupa el lugar del avatar 3D y los callbacks quedan en window.log.
import { figure } from '../src/ui/art';
import { isBlocked, nameError } from '../src/ui/names';
import { createUI } from '../src/ui/UI';
import { SKINS, DEFAULT_LOOK } from '../src/data/catalog';
import type { AvatarLook, BuildState, DialogueNode, QuestView } from '../src/types';

const log: unknown[][] = [];
const stand = document.querySelector<HTMLElement>('#stand')!;
const canvas = document.querySelector<HTMLElement>('#game')!;
canvas.addEventListener('pointerdown', () => note('canvas'));
addEventListener('keydown', e => note('key', e.code));
let yaw = 0;
const note = (...a: unknown[]) => { log.push(a); console.log(...a); };
const paint = (l: AvatarLook) => { stand.innerHTML = figure(l); };

const ui = createUI(document.querySelector<HTMLElement>('#ui')!, {
  onLookChange: l => { note('look', l); paint(l); },
  onPreviewRotate: d => { yaw += d; note('rotate', d); },
  onPlay: l => { note('play', l); ui.showHud(); },
  onOpenCreator: () => { note('creator'); ui.showCreator(); },
  onEmote: id => note('emote', id),
  onPause: p => note('pause', p),
  onInteract: () => note('interact'),
  onDialogue: o => { note('dialogue', o); talk(++line < TALK.length ? TALK[line] : null); },
  onIntroNext: () => { note('introNext'); scene(shot + 1); },
  onIntroSkip: () => { note('introSkip'); scene(99); },
  onReplayIntro: () => { note('replay'); scene(0); },
  onBuildToggle: on => { note('build', on); setBuild(on); },
  onBuildSelect: sel => { note('select', sel); if (build) push({ selection: sel }); },
  onBuildRotate: () => note('rotatePiece'),
  onBuildUndo: () => { note('undo'); push({ blocks: Math.max(0, build!.blocks - 1), canUndo: false }); },
  onPrefab: id => { note('prefab', id); push({ blocks: 640, furniture: 22, canUndo: true }); },
  onClearLot: () => { note('clear'); push({ blocks: 0, furniture: 0 }); },
});

// ---------- Datos de mentira para los estados nuevos ----------
const who = (i: number, name: string): AvatarLook => ({ ...DEFAULT_LOOK, ...SKINS[i].look, name });
const coral = who(4, 'Coral'), musgo = who(5, 'Profe Musgo');
const TALK: DialogueNode[] = [
  { speaker: 'Coral', role: 'Guardiana de la playa', look: coral, text: '¡Hola! Qué bueno verte por aquí. Anoche el mar trajo unas estrellas y quedaron regadas entre las palmeras. ¿Me ayudas a encontrarlas?', options: ['¡Claro que sí!', '¿Dónde las viste?', 'Ahora no puedo'] },
  { speaker: 'Coral', role: 'Guardiana de la playa', look: coral, text: 'Mira cerca del muelle y debajo de los puentes.', options: [] },
  { speaker: 'Profe Musgo', role: 'Sabe todo sobre el bosque', look: musgo, text: 'Los hongos brillan más cuando alguien les canta. ¿Quieres probar?', options: ['Me encantaría'] },
];
const INTRO = [
  { title: 'Bienvenida a Isla Iris', text: 'Hace mucho, un arcoíris se rompió sobre el mar y cada color se volvió un pedacito de isla.' },
  { title: 'Un lugar para ti', text: 'Al otro lado del puente hay una parcela vacía. Es tuya: ahí puedes construir la casa que imagines, bloque por bloque.' },
  { title: 'Los vecinos', text: 'Coral, el Profe Musgo, la Abuela Ámbar y el Capitán Nube necesitan una mano. Si los ayudas, te regalarán cosas para tu casa.' },
  { title: 'Tu aventura empieza hoy', text: 'Habla con Lía en la plaza. Ella te dirá por dónde comenzar.' },
];
const QUESTS: QuestView[] = [
  { id: 'inicio', title: 'Conoce a Lía', hint: 'Habla con Lía en la plaza.', done: true },
  { id: 'casa', title: 'Tu primera casa', hint: 'Cruza el puente y pon 20 bloques en tu parcela.', progress: { value: 7, goal: 20 }, done: false },
  { id: 'playa', title: 'Estrellas en la arena', hint: 'Ayuda a Coral a encontrar 5 estrellas en la playa.', progress: { value: 0, goal: 5 }, done: false },
  { id: 'cerro', title: 'El eco de los cristales', hint: 'Sube al cerro y habla con la Abuela Ámbar.', done: false },
];
let line = 0, shot = 0, build: BuildState | null = null;
const talk = (n: DialogueNode | null) => ui.showDialogue(n);
const scene = (i: number) => { shot = i; ui.showIntro(i < INTRO.length ? { ...INTRO[i], index: i, total: INTRO.length } : null); };
const push = (p: Partial<BuildState>) => { if (build) ui.setBuild(build = { ...build, ...p }); };
function setBuild(on: boolean) {
  build = on ? { selection: { tool: 'block', id: 'planks' }, blocks: 128, furniture: 12, canUndo: true, inLot: true } : null;
  ui.setBuild(build);
}
const tabTo = (id: string) => { if (!build) setBuild(true); if (!document.querySelector('.ib.inv')) ui.keys.toggleInventory(); document.querySelector<HTMLElement>(`[data-inv=${id}]`)!.click(); };
const STATES: Record<string, () => void> = {
  creator: () => ui.showCreator(),
  hud: () => ui.showHud(),
  quests: () => ui.setQuests(QUESTS[1], QUESTS),
  waypoint: () => ui.setWaypoint({ angle: 0.7, distance: 42 }),
  prompt: () => ui.setPrompt('Hablar con Lía'),
  build: () => setBuild(true),
  blocks: () => tabTo('bloques'),
  furniture: () => tabTo('muebles'),
  houses: () => tabTo('casas'),
  unlock: () => ui.setUnlocked(new Set(['shell_lamp'])),
  dialogue: () => talk(TALK[line = 0]),
  line: () => talk(TALK[line = 1]),
  intro: () => scene(0),
  loading: () => ui.setLoading(0.6),
};
// Teclas que en el juego atiende el integrador.
addEventListener('keydown', e => {
  if (e.repeat || !build) return;
  if (e.code === 'KeyI') ui.keys.toggleInventory();
  if (e.code === 'KeyX') ui.keys.toggleRemove();
  const d = /^Digit([1-9])$/.exec(e.code);
  if (d) ui.keys.pickSlot(Number(d[1]) - 1);
});
paint(ui.currentLook);
Object.assign(window, { ui, log, isBlocked, nameError, push, QUESTS, state: (k: string) => STATES[k]() });
ui.setStars(0, 20);
if (location.hash === '#loading') ui.setLoading(0.6);
else {
  ui.setLoading(1, true);
  ui.showCreator();
}
const params = new URLSearchParams(location.search);
for (const k of (params.get('s') ?? '').split(',')) STATES[k]?.();
if (params.has('bar')) {
  const bar = document.createElement('div');
  bar.id = 'bar';
  for (const k of Object.keys(STATES)) bar.append(Object.assign(document.createElement('button'), { textContent: k, onclick: STATES[k] }));
  document.body.append(bar);
}
(function frame() {
  const r = ui.previewRect(), side = Math.min(r.height, r.width * 1.4);
  Object.assign(stand.style, { left: `${r.x}px`, width: `${r.width}px`, top: `${r.y + (r.height - side) / 2}px`, height: `${side}px`, transform: `scaleX(${Math.cos(yaw)})` });
  requestAnimationFrame(frame);
})();
