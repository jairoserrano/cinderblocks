// Simula partidas completas de la historia sin navegador. Uso: node --experimental-strip-types dev/story-check.mjs
import { registerHooks } from 'node:module';
registerHooks({ resolve: (id, ctx, next) => next(/^\.{1,2}\//.test(id) && !/\.\w+$/.test(id) ? id + '.ts' : id, ctx) });
const { QuestLog, GIVER } = await import('../src/story/quests.ts');
const S = await import('../src/story/script.ts');
const { NPCS } = await import('../src/data/npcs.ts');
const { FURNITURE } = await import('../src/data/build.ts');

const errs = new Set(), bad = m => errs.add(m), seen = new Set();
let nodes = 0;
const fresh = () => new QuestLog(() => 'Iris');
function checkNode(n, id) {
  nodes++;
  if (!n.text?.trim() || /\{|\}|undefined|null/.test(n.text)) bad(`${id}: texto malo "${n.text}"`);
  if (n.text.length > 215) bad(`${id}: texto largo (${n.text.length}) "${n.text}"`);
  if (!n.speaker || !n.role || !n.look || n.options.length > 4 || n.options.some(o => !o.trim())) bad(`${id}: nodo incompleto`);
  seen.add(n.text);
}
/** Conversación entera, eligiendo siempre la opción pick (o la última que exista). */
function chat(q, id, pick = 0) {
  let n = q.talk(id), k = 0;
  if (q.takeEvents().length) bad('avisos en plena charla');
  while (n) { checkNode(n, id); if (++k > 12) { bad(`${id}: charla sin fin`); break; } n = q.answer(Math.min(pick, Math.max(0, n.options.length - 1))); }
}
const views = q => { for (const v of [q.quest, ...q.quests]) if (v && (!v.title || !v.hint || (v.progress && !(v.progress.value <= v.progress.goal && v.progress.goal > 0)))) bad(`misión mal ${JSON.stringify(v)}`); };
/** Ronda de saludos en el estado actual: todo vecino responde algo con cualquier opción, sin alterar la partida real. */
function gossip(q) {
  for (const n of NPCS) for (const pick of [0, 1, 2, 3]) { const c = fresh(); c.load(JSON.parse(JSON.stringify(q.serialize()))); c.party = q.party; for (let i = 0; i < 4; i++) chat(c, n.id, pick); views(c); }
}
const home = (blocks, furniture = {}) => ({ type: 'home', blocks, furniture });
const zone = id => ({ type: 'zone', id }), star = n => ({ type: 'star', collected: n, total: 32 });
const FULL = { door: 1, bed_single: 1, floor_lamp: 1, sofa: 1, table: 2, rug_round: 1 };

/** Bot que solo hace lo que piden la flecha y la misión actual: si se atasca, hay un callejón sin salida. */
function autoplay(q, log, reload) {
  let f = { ...log.furniture };
  for (let i = 0; i < 80; i++) {
    if (reload) { const c = fresh(); c.load(JSON.parse(JSON.stringify(q.serialize()))); if (norm(c) !== norm(q)) bad('guardar/cargar cambia la partida'); if (JSON.stringify(c.quest) !== JSON.stringify(q.quest)) bad(`la misión cambia al cargar: ${q.quest?.id} -> ${c.quest?.id}`); if ([...c.unlocked].sort().join() !== [...q.unlocked].sort().join()) bad('premios perdidos al cargar'); c.party = q.party; log.events.push(...q.takeEvents()); q = c; }
    views(q); gossipOnce(q, log);
    const c = q.quest; if (!c) break;
    const t = q.target();
    if (t && typeof t === 'object') { if (q.mark(t.npc) === null && c.id !== 'muebles') bad(`${t.npc} es el objetivo y no lleva señal (${c.id})`); chat(q, t.npc, i % 3); }
    else if (c.id === 'parcela' || c.id === 'fiesta') q.fact(zone('parcela'));
    else if (c.id === 'casa') q.fact(home((log.blocks = 30), f));
    else if (c.id === 'muebles') { const miss = Object.keys(FULL).find(k => !f[k]); if (!miss) { bad('muebles atascada'); break; } f = { ...f, [miss]: 1 }; q.fact(home(30, f)); }
    else if (c.id === 'playa' || c.id === 'estrellas') q.fact(star(++log.stars));
    else if (c.id === 'bosque') { f = { ...f, plant: 1, flower_pot: (f.flower_pot ?? 0) + 1 }; q.fact(home(30, f)); }
    else if (c.id === 'cerro') q.fact({ type: 'use', furniture: 'piano' });
    else if (c.id === 'torre') q.fact({ type: 'checkpoint', index: Math.min(1, ++log.cp) });
    if (t === null && c.id !== 'estrellas') bad(`${c.id} sin destino`);
    log.events.push(...q.takeEvents());
  }
  if (q.quest) bad(`atasco en ${q.quest.id}`);
  log.events.push(...q.takeEvents());
  return q;
}
const norm = q => { const s = q.serialize(); return JSON.stringify({ ...s, done: s.done.sort() }); };
const states = new Set();
function gossipOnce(q, log) { const k = [...q.done].join() + q.quest?.hint; if (!states.has(k)) { states.add(k); gossip(q); } }
function finish(q, log, name) {
  if (q.done.size !== 10) bad(`${name}: faltan misiones ${[...q.done]}`);
  const ids = log.events.filter(e => e.type === 'questDone').map(e => e.id);
  if (ids.length !== 10 || new Set(ids).size !== 10) bad(`${name}: avisos de misión ${ids}`);
  if (log.events.filter(e => e.type === 'finale').length !== 1) bad(`${name}: final`);
  const un = log.events.filter(e => e.type === 'unlock').map(e => e.furniture).sort().join(), all = FURNITURE.filter(d => d.unlock).map(d => d.id).sort().join();
  if (un !== all || [...q.unlocked].sort().join() !== all) bad(`${name}: premios ${un}`);
  if (!q.lights().every(Boolean)) bad(`${name}: arco incompleto`);
  gossip(q); q.party = false; gossip(q);
}
const mk = o => ({ events: [], stars: 0, cp: -1, blocks: 0, furniture: {}, ...o });
// 1) Siguiendo la flecha, con y sin recarga en cada paso
for (const reload of [false, true]) { const l = mk(); finish(autoplay(fresh(), l, reload), l, 'flecha' + reload); }
// 2) Los cuatro vecinos en los 24 órdenes, aceptando el encargo primero y cumpliéndolo en otro orden
const perms = a => a.length < 2 ? [a] : a.flatMap((x, i) => perms([...a.slice(0, i), ...a.slice(i + 1)]).map(p => [x, ...p]));
const TASK = { playa: star(8), bosque: home(30, { ...FULL, flower_pot: 3, plant: 1 }), cerro: { type: 'use', furniture: 'piano' }, torre: { type: 'checkpoint', index: 1 } };
for (const p of perms(['playa', 'bosque', 'cerro', 'torre'])) for (const mode of [0, 1, 2]) {
  const q = fresh(), l = mk({ stars: 8 }); chat(q, 'lia'); q.fact(zone('parcela')); q.fact(home(40)); chat(q, 'tomas'); q.fact(home(40, FULL));
  if (!q.done.has('muebles')) bad('muebles no se cumple en casa');
  if (mode === 0) for (const f of p) { chat(q, GIVER[f]); q.fact(TASK[f]); if (q.quest.id !== f || q.target().npc !== GIVER[f]) bad(`${f} lista y la flecha no vuelve`); chat(q, GIVER[f]); }
  if (mode === 1) { for (const f of p) chat(q, GIVER[f]); for (const f of [...p].reverse()) q.fact(TASK[f]); for (const f of p) chat(q, GIVER[f]); }
  if (mode === 2) { for (const f of p) q.fact(TASK[f]); for (const f of p) chat(q, GIVER[f]); }
  if (q.quest.id !== 'fiesta') bad(`orden ${p} modo ${mode}: ${q.quest.id}`);
  q.fact(zone('plaza')); l.events.push(...q.takeEvents()); finish(autoplay(q, l, false), l, `${p}/${mode}`);
}
// 3) Todo hecho antes de hablar con nadie, y vecinos visitados antes de tiempo
{ const q = fresh(), l = mk({ stars: 32, blocks: 90, furniture: FULL }); for (const f of [zone('parcela'), home(90, { ...FULL, flower_pot: 4, plant: 2, piano: 1 }), star(32), TASK.cerro, { type: 'checkpoint', index: 3 }]) q.fact(f);
  for (const n of [...NPCS].reverse()) if (n.id !== 'lia') chat(q, n.id); chat(q, 'lia');
  if (!q.done.has('casa')) bad('la casa previa no cuenta'); q.fact(zone('pueblo')); l.events.push(...q.takeEvents()); finish(autoplay(q, l, true), l, 'previo'); }
// 4) Cerrar cualquier charla a la mitad no atasca
{ const q = fresh(), l = mk(); for (let i = 0; i < 60 && q.quest; i++) { const t = q.target(); if (t && typeof t === 'object') { q.talk(t.npc); q.close(); l.events.push(...q.takeEvents()); } else { const c = q.quest.id; q.fact(c === 'parcela' || c === 'fiesta' ? zone('parcela') : c === 'casa' ? home(31) : c === 'muebles' ? home(31, FULL) : c === 'estrellas' ? star(32) : TASK[c]); if (c !== 'fiesta') q.fact(zone('plaza')); } } l.events.push(...q.takeEvents()); finish(q, l, 'a medias'); }
// 5) Quitar los muebles o derribar la casa no deshace misiones ni atasca
{ const q = fresh(); chat(q, 'lia'); q.fact(home(30, FULL)); chat(q, 'tomas'); q.fact(home(0)); if (q.quest.id !== 'playa') bad('derribar deshace misiones'); }
// 6) Datos dañados
for (const g of [null, undefined, 3, 'x', [], {}, { done: 5 }, { done: ['fiesta', 'torre', 7, null] }, { done: ['inicio', 'parcela', 'casa'], met: { a: 1 }, furniture: [1], stars: -4, checkpoint: 'z', talks: { lia: 'no', zz: 2 }, blocks: Infinity }, { met: [{}], used: [1], focus: '__proto__', furniture: { door: NaN, bed_single: -2 }, starsTotal: 'NaN' }]) {
  try { const q = fresh(); chat(q, 'lia'); q.load(g); if (q.done.has('fiesta')) bad('misión suelta aceptada'); const l = mk({ stars: 0 }); q.takeEvents(); q.fact(zone('plaza')); const e = autoplay(q, l, true); if (e.quest) bad('dato dañado atasca'); } catch (e) { bad(`carga dañada ${JSON.stringify(g)}: ${e.stack}`); }
}
// 7) Todo el guion se llega a ver
const texts = []; const walk = p => { if (typeof p === 'string') texts.push(p); else if (Array.isArray(p)) p.forEach(walk); else if (p?.t !== undefined) { texts.push(p.t); p.o.forEach(o => walk(o[1])); } else if (p && typeof p === 'object') Object.values(p).forEach(walk); };
walk(S.FRIENDS); walk(S.TOMAS); walk(S.PIXEL); walk([S.LIA.intro, S.LIA.hello, S.LIA.helloAfter, S.LIA.wind, S.LIA.windAfter, S.LIA.tips, S.LIA.bye, S.LIA.party, Object.values(S.LIA.remind)]);
const re = t => new RegExp('^' + t.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace('\\{n\\}', '.+').replace('\\{pista\\}', '.+') + '$');
const never = texts.filter(t => !(seen.has(t) || (t.includes('{') && [...seen].some(s => re(t).test(s)))));
if (never.length) console.log('sin ver en la simulación:', never);
console.log('nodos leídos', nodes, '| textos distintos', seen.size, 'de', texts.length, '| estados con ronda de saludos', states.size);
console.log(errs.size ? 'ERRORES\n' + [...errs].join('\n') : 'historia OK');
process.exit(errs.size ? 1 : 0);
