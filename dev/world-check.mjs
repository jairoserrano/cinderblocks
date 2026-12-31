// Comprueba el diseño de la isla con la física real. Uso: node --experimental-strip-types dev/world-check.mjs
import { registerHooks } from 'node:module';
import { Vector3 as V } from 'three';
// Los módulos del juego se importan sin extensión: se resuelven a .ts
registerHooks({ resolve: (id, ctx, next) => next(/^\.{1,2}\//.test(id) && !/\.\w+$/.test(id) ? id + '.ts' : id, ctx) });
const { Player } = await import('../src/player/Player.ts');
const L = await import('../src/world/layout.ts');
const { buildRule } = await import('../src/world/rules.ts');
const { NPCS } = await import('../src/data/npcs.ts');
const { LOT, BRIDGE } = await import('../src/data/build.ts');
const errs = [], bad = m => errs.push(m);
const cs = [...L.TERRAIN, ...L.BOXES].map(b => ({ min: new V(b.x0, b.y0, b.z0), max: new V(b.x1, b.y1, b.z1), kind: b.bounce ? 'bounce' : 'solid', bounce: b.bounce }));
const hopBox = h => { const w = h.w / 2, t = L.hopThickness(h); return { h, min: new V(h.x - w, h.top - t, h.z - w), max: new V(h.x + w, h.top, h.z + w), kind: 'solid', delta: new V(), base: h.top }; };
const plats = [...L.COURSE, ...L.DESCENT, ...L.STONES].filter(h => h.p !== 'ground' && h.p !== 'tower').map(hopBox);
// Los trampolines del circuito son cajas propias encima de su plataforma (ya incluidas en BOXES);
const all = [...cs, ...plats];
const phase = (h, t) => Math.sin((t * 2 * Math.PI) / h.move.period);
function movePlats(t, dt) {
  for (const p of plats) if (p.h.move) {
    const d = phase(p.h, t) - phase(p.h, t - dt);
    p.delta.set(p.h.move.x * d, p.h.move.y * d, p.h.move.z * d); p.min.add(p.delta); p.max.add(p.delta);
  }
}
// 1) Límites geométricos de cada salto
const at = (h, k) => ({ x: h.x + (h.move?.x ?? 0) * k, z: h.z + (h.move?.z ?? 0) * k, top: h.top + (h.move?.y ?? 0) * k, w: h.w / 2 });
const gap = (a, b) => Math.hypot(Math.max(0, Math.abs(a.x - b.x) - a.w - b.w), Math.max(0, Math.abs(a.z - b.z) - a.w - b.w));
const table = [];
function limits(list, name, maxUp) {
  for (let i = 1; i < list.length; i++) {
    const A = list[i - 1], B = list[i];
    let g0 = 9, g1 = 0, up = 99;
    for (const ka of [-1, 0, 1]) for (const kb of [-1, 0, 1]) { const a = at(A, ka), b = at(B, kb), g = gap(a, b); g0 = Math.min(g0, g); g1 = Math.max(g1, g); up = Math.min(up, b.top - a.top); }
    if (A.bounce) { const apex = A.bounce ** 2 / 48 + 0.35; if (up > apex - 0.5) bad(`${name} ${i}: trampolín corto`); } else if (up > maxUp) bad(`${name} ${i}: sube ${up.toFixed(2)}`);
    if (g0 > 3.5 || (A.p !== 'ground' && g1 > 3.6)) bad(`${name} ${i}: hueco ${g1.toFixed(2)}`);
    table.push([name + i, +up.toFixed(2), +g0.toFixed(2), +g1.toFixed(2)]);
  }
}
limits(L.COURSE, 'torre', 1.3); limits(L.DESCENT, 'bajada', 1.3); limits(L.STONES, 'piedras', 1.3);
// 2) Un robot juega el circuito: andando y corriendo, con varias fases de plataforma
const DT = 1 / 120;
function hop(list, i, run, t0) {
  const A = list[i - 1], B = list[i];
  const p = new Player(); let t = t0;
  for (const q of plats) { const k = q.h.move ? phase(q.h, t) : 0, h = at(q.h, k), th = L.hopThickness(q.h); q.min.set(h.x - h.w, h.top - th, h.z - h.w); q.max.set(h.x + h.w, h.top, h.z + h.w); }
  const boxOf = h => plats.find(q => q.h === h);
  const bA = boxOf(A), bB = boxOf(B);
  const pos = h => { const b = boxOf(h); return b ? [(b.min.x + b.max.x) / 2, (b.min.z + b.max.z) / 2, b.max.y] : [h.x, h.z, h.top]; };
  const a = pos(A);
  p.teleport(new V(a[0] - (A.bounce ? 1.5 : 0) * 0, a[2] + (A.bounce ? 0.5 : 0.02), a[1]));
  let jumped = false;
  for (let k = 0; k < 14 / DT; k++) {
    t += DT; movePlats(t, DT); p.carry(all);
    const pa = pos(A), pb = pos(B), dx = pb[0] - p.pos.x, dz = pb[1] - p.pos.z, d = Math.hypot(dx, dz);
    const edge = !bA ? 2 : A.w / 2, off = Math.max(Math.abs(p.pos.x - pa[0]), Math.abs(p.pos.z - pa[1]));
    let go = d > 0.3 ? 1 : 0, jump = false;
    if (!jumped && !A.bounce && p.grounded) {
      const ready = gap({ x: pa[0], z: pa[1], w: A.w / 2 }, { x: pb[0], z: pb[1], w: B.w / 2 }) < 3 && pb[2] - p.pos.y < 1;
      if (off > edge - 0.75 && !ready) go = 0; else if (off > edge - 0.1 && ready) { jump = true; jumped = true; }
    }
    if (A.bounce && p.vel.y > 0 && p.pos.y < pb[2] - 0.2) go = 0;
    const ev = p.step(DT, { x: (dx / d) * go, z: (dz / d) * go, run, jump }, all);
    if (ev === 'bounce' && B.bounce && Math.hypot(dx, dz) < 1.6) return true;
    if (p.grounded && Math.abs(p.pos.y - (bB ? bB.max.y : B.top)) < 0.02 && Math.abs(p.pos.x - pb[0]) < B.w / 2 + 0.35 && Math.abs(p.pos.z - pb[1]) < B.w / 2 + 0.35) return true;
    if (p.pos.y < Math.min(a[2], pb[2]) - 3) return false;
  }
  return false;
}
const rate = [];
for (const [name, list] of [['torre', L.COURSE], ['bajada', [L.COURSE.at(-1), ...L.DESCENT]], ['piedras', L.STONES]]) for (let i = 1; i < list.length; i++) for (const run of [false, true]) {
  let ok = 0; for (const t of [0, 1.3, 2.6, 3.9, 5.2]) ok += hop(list, i, run, t) ? 1 : 0;
  if (ok < 5) { rate.push(`${name}${i} ${run ? 'corriendo' : 'andando'} ${ok}/5`); if (run && ok < 5) bad(`robot falla ${name}${i} ${ok}/5`); }
}
// 2b) Del trampolín de la plaza a lo alto del arco
let archTop = false;
{
  const b = L.PADS.find(q => q.v > 17), p = new Player(); p.teleport(new V(b.x, b.y + 0.6, b.z));
  for (let k = 0; k < 6 / DT && !archTop; k++) { p.step(DT, { x: p.pos.y > 4 || p.grounded ? -Math.sign(p.pos.x) * (Math.abs(p.pos.x) > 0.1 ? 1 : 0) : 0, z: 0, run: false, jump: false }, all); archTop = p.grounded && p.pos.y > 6.3; }
  if (!archTop) bad(`arco no alcanzable, queda en ${p.pos.toArray().map(v => v.toFixed(1))}`);
}
// 3) Techo libre sobre cada plataforma del circuito
for (const p of plats) for (const q of all) if (q !== p && q.min.y > p.max.y + 0.1 && q.min.y - (p.h.move?.y ?? 0) - (q.h?.move?.y ?? 0) < p.max.y + 3.7 && q.min.x < p.max.x && q.max.x > p.min.x && q.min.z < p.max.z && q.max.z > p.min.z) bad(`techo bajo sobre plataforma top=${p.h.top}: ${(q.min.y - p.max.y).toFixed(2)}`);
// 4) Alcanzabilidad: inundación en rejilla de 0.5 m; de cada punto alcanzable hay que poder volver (o caer al mar).
const G = 0.5, MX = L.SIZE_X / G, MZ = L.SIZE_Z / G, H = 0.35, X = i => i * G + L.X0, Z = j => j * G + L.Z0, I = x => Math.round((x - L.X0) / G), J = z => Math.round((z - L.Z0) / G), statics = [...cs, ...plats.filter(p => !p.h.move)];
for (const p of plats) { const w = p.h.w / 2, th = L.hopThickness(p.h); p.min.set(p.h.x - w, p.h.top - th, p.h.z - w); p.max.set(p.h.x + w, p.h.top, p.h.z + w); }
const bucket = new Map();
for (const c of all) for (let i = Math.floor((c.min.x - H - L.X0) / G); i <= (c.max.x + H - L.X0) / G; i++) for (let j = Math.floor((c.min.z - H - L.Z0) / G); j <= (c.max.z + H - L.Z0) / G; j++) { const k = i * 1000 + j; (bucket.get(k) ?? bucket.set(k, []).get(k)).push(c); }
const nodes = new Map(), id = (i, j, y) => i * 1e6 + j * 1e3 + Math.round(y * 20) + 200;
for (let i = 1; i < MX; i++) for (let j = 1; j < MZ; j++) {
  const x = X(i), z = Z(j), near = (bucket.get(i * 1000 + j) ?? []).filter(c => x + H > c.min.x && x - H < c.max.x && z + H > c.min.z && z - H < c.max.z);
  for (const c of near) if (!near.some(o => o !== c && o.min.y < c.max.y + 1.8 && o.max.y > c.max.y + 0.001)) nodes.set(id(i, j, c.max.y), { i, j, y: c.max.y, b: near.some(o => o.kind === 'bounce' && o.max.y === c.max.y) ? near.find(o => o.kind === 'bounce').bounce : L.PADS.find(b => Math.abs(b.x - x) < 1.2 && Math.abs(b.z - z) < 1.2 && Math.abs(b.y + 0.35 - c.max.y) < 0.05)?.v ?? 0 });
}
const col = new Map(); for (const n of nodes.values()) { const k = n.i * 1000 + n.j; (col.get(k) ?? col.set(k, []).get(k)).push(n); }
const clear = (x, z, y0, y1) => !(bucket.get(x * 1000 + z) ?? []).some(c => { const px = X(x), pz = Z(z); return px + H > c.min.x && px - H < c.max.x && pz + H > c.min.z && pz - H < c.max.z && c.min.y < y1 && c.max.y > y0 + 0.001; });
function next(n) {
  const out = [], up = n.b ? n.b * n.b / 48 : 1.85;
  for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) for (const m of col.get((n.i + a) * 1000 + n.j + b) ?? []) {
    const dy = m.y - n.y; if (dy > up) continue;
    if (dy > 0.5 && !clear(n.i, n.j, m.y, m.y + 1.8)) continue;
    if (dy < 0 && !clear(n.i + a, n.j + b, m.y, n.y + 1.8)) continue;
    out.push(m);
  }
  return out;
}
const flood = (starts, adj) => { const seen = new Set(starts), q = [...starts]; while (q.length) for (const m of adj(q.pop())) if (!seen.has(m)) { seen.add(m); q.push(m); } return seen; };
const si = I(L.SPAWN.x), sj = J(L.SPAWN.z);
const islet = col.get(I(21) * 1000 + J(-62)); // el robot comprueba las piedras
const reach = flood([...col.get(si * 1000 + sj), ...islet], next);
const rev = new Map(); for (const n of nodes.values()) for (const m of next(n)) (rev.get(m) ?? rev.set(m, []).get(m)).push(n);
const back = flood(col.get(si * 1000 + sj), n => rev.get(n) ?? []);
const seaExit = n => [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([a, b]) => [1, 2, 3, 4, 5].some(k => !(col.get((n.i + a * k) * 1000 + n.j + b * k) ?? []).some(m => m.y < n.y + 1.85)));
const seaSet = flood([...nodes.values()].filter(seaExit), n => rev.get(n) ?? []);
const traps = [...reach].filter(n => !back.has(n) && !seaSet.has(n));
if (traps.length) bad(`trampas: ${traps.length} p.ej. ${traps.slice(0, 5).map(n => [X(n.i), n.y.toFixed(2), Z(n.j)])}`);
// 5) Estrellas: fuera de colisiones y cogibles desde un punto alcanzable (o plataforma del circuito, el robot ya las recorre)
const hopNodes = [...L.COURSE, ...L.DESCENT, ...L.STONES];
L.STARS.forEach((s, k) => {
  for (const c of all) if (s.x > c.min.x - 0.3 && s.x < c.max.x + 0.3 && s.y > c.min.y - 0.3 && s.y < c.max.y + 0.3 && s.z > c.min.z - 0.3 && s.z < c.max.z + 0.3) bad(`estrella ${k} dentro de colisión`);
  const from = [...reach].find(n => Math.hypot(X(n.i) - s.x, Z(n.j) - s.z) < 0.6 && s.y - (n.y + 0.9) < (n.b ? n.b * n.b / 48 : 1.5) && s.y - n.y > 0.2);
  const hopOk = hopNodes.some(h => Math.hypot(h.x - s.x, h.z - s.z) < h.w / 2 && s.y - h.top > 0.5 && s.y - h.top < 2);
  if (!from && !hopOk && !(archTop && s.x === 0 && s.z === 14)) bad(`estrella ${k} (${s.x},${s.y.toFixed(1)},${s.z}) no alcanzable`);
});
// 6) Escalones transitables: cada zona se alcanza solo andando (subidas <= 0.5)
const walk = flood(col.get(si * 1000 + sj), n => next(n).filter(m => m.y - n.y <= 0.5));
for (const [x, z, what] of [...L.ZONES.map(q => [q.x, q.z, q.label]), [-6, 48, 'mirador'], [-8, -57, 'muelle'], [-86, -2, 'centro de la parcela'], ...NPCS.map(n => [n.x + 1.5, n.z, n.name])]) { const c = col.get(I(x) * 1000 + J(z)) ?? []; if (!c.some(n => walk.has(n))) bad(`no se llega andando a ${what}`); }
L.ZONES.forEach((q, i) => { if (L.ZONES.findIndex(o => o.has(q.x, q.z)) !== i) bad(`punto de zona fuera: ${q.label}`); });
// 7) Props grandes apoyados: suelo a la misma altura en todo su contorno
for (const it of L.ITEMS) if (/house|shop|stall|fountain|arch|bench|fence|sandcastle/.test(it.p)) { const r = /house|shop/.test(it.p) ? 3 : 0.9; for (const [a, b] of [[r, r], [-r, r], [r, -r], [-r, -r]]) if (Math.abs(L.groundY(it.x + a, it.z + b) - it.y) > 0.01) { bad(`${it.p} (${it.x},${it.z}) mal apoyado`); break; } }
// 8) Parcela: plana a y=0, sin nada encima; borde por fuera
for (let x = LOT.x0 + 0.5; x < LOT.x1; x++) for (let z = LOT.z0 + 0.5; z < LOT.z1; z++) { if (L.groundY(x, z) !== 0) bad(`parcela no plana en ${x},${z}`); if (buildRule(Math.floor(x), 0, Math.floor(z), () => false)) bad(`no deja construir en ${x},${z}`); }
for (const b of [...L.BOXES]) if (b.x1 > LOT.x0 + 1e-6 && b.x0 < LOT.x1 - 1e-6 && b.z1 > LOT.z0 + 1e-6 && b.z0 < LOT.z1 - 1e-6) bad(`caja dentro de la parcela ${JSON.stringify(b)}`);
for (const it of L.ITEMS) if (it.x > LOT.x0 && it.x < LOT.x1 && it.z > LOT.z0 && it.z < LOT.z1) bad(`prop ${it.p} dentro de la parcela`);
// 9) El jugador real va y vuelve por el puente, andando y corriendo, por el centro y rozando las barandas
function go(from, to, run) {
  const p = new Player(); p.teleport(new V(...from)); let minY = 9;
  for (let k = 0; k < 40 / DT; k++) { const dx = to[0] - p.pos.x, dz = to[1] - p.pos.z; if (Math.hypot(dx, dz) < 0.4) return { ok: true, minY }; p.step(DT, { x: dx, z: dz, run, jump: false }, all); minY = Math.min(minY, p.pos.y); if (p.pos.y < L.KILL_Y) break; }
  return { ok: false, minY, at: p.pos.toArray().map(v => +v.toFixed(2)) };
}
for (const run of [false, true]) for (const z of [-3.2, -2, -0.8]) for (const [a, b] of [[[-40, 0.4, -2], [-53, z]], [[-53, 0.1, z], [-80, z]], [[-80, 0.1, z], [-50, z]], [[-60, 0.1, -2], [-60, z - 0]]]) { const q = go(a, b, run); if (!q.ok || q.minY < -0.1) bad(`puente ${a} -> ${b} ${JSON.stringify(q)}`); }
{ const q = go([L.SPAWN.x, 0.1, L.SPAWN.z], [-9, -6], true), w = go([-9, 0.1, 0.8], [-24, 0.6], true); if (!q.ok || !w.ok) bad(`plaza -> pueblo ${JSON.stringify([q, w])}`); }
// 10) Reglas de construcción y zonas
const no = () => false, must = (x, y, z, re, what) => { const m = buildRule(x, y, z, no) ?? ''; if (!re.test(m)) bad(`${what}: "${m}"`); };
must(-62, 0, -2, /puente/, 'puente'); must(-60, 3, 10, /mar/, 'mar'); must(0, 0, -10, /nueva/, 'aparición'); must(40, 8, 30, /torre/, 'torre'); must(-86, -1, 0, /suelo/, 'bajo la parcela'); must(-1, 1, 26, /escalera/, 'escalera'); must(-41, 0, -10, /puerta/, 'puerta');
for (const n of NPCS) { must(Math.floor(n.x), 1, Math.floor(n.z), /espacio|nueva/, n.name); must(Math.floor(n.party.x), 0, Math.floor(n.party.z), /visitas/, 'fiesta ' + n.name); }
for (const s of L.STARS) { const m = buildRule(Math.floor(s.x), Math.floor(s.y), Math.floor(s.z), no); if (!m) bad(`se puede tapar la estrella ${s.x},${s.z}`); }
let free = 0, land = 0; for (let x = -56; x < 56; x++) for (let z = -52; z < 54; z++) if (L.groundY(x + 0.5, z + 0.5) > L.FLOOR) { land++; if (!buildRule(x, Math.floor(L.groundY(x + 0.5, z + 0.5) + 0.01) + 0, z, () => true)) free++; }
if (free / land < 0.4) bad(`muy poco terreno libre: ${free}/${land}`);
const zoneAt = (x, z) => L.ZONES.find(q => q.has(x, z))?.id;
for (const [x, z] of [[-60, 60], [70, 70], [-62, 10], [-120, 0], [60, -60], [-10, 65]]) if (zoneAt(x, z)) bad(`zona ${zoneAt(x, z)} sobre el mar ${x},${z}`);
if (zoneAt(-86, -2) !== 'parcela' || zoneAt(-68, -2) !== 'parcela' || zoneAt(-54, -2) !== 'pueblo') bad('zonas de la parcela');
// 11) Vecinos: suelo plano y sitio libre, tanto en su puesto como en la fiesta
for (const n of NPCS) for (const [x, z] of [[n.x, n.z], [n.party.x, n.party.z]]) {
  const y = L.groundY(x, z);
  for (const [a, b] of [[0.7, 0], [-0.7, 0], [0, 0.7], [0, -0.7]]) if (Math.abs(L.groundY(x + a, z + b) - y) > 0.01) bad(`${n.name} al borde de un escalón`);
  for (const b of L.BOXES) if (x + 0.6 > b.x0 && x - 0.6 < b.x1 && z + 0.6 > b.z0 && z - 0.6 < b.z1 && b.y1 > y + 0.05 && b.y0 < y + 2) bad(`${n.name} choca con ${JSON.stringify(b)}`);
  for (const s of L.STARS) if (Math.hypot(s.x - x, s.z - z) < 1.6) bad(`${n.name} sobre una estrella`);
}
// 12) Cámara de la introducción: ni ella ni su objetivo cercano atraviesan colisiones o copas de árbol
const { INTRO } = await import('../src/story/intro.ts');
if (INTRO.length !== 5 || INTRO.some(s => s.seconds < 6 || s.seconds > 9 || !s.title || !s.text)) bad('introducción mal formada');
INTRO.forEach((s, n) => {
  for (let k = 0; k <= 1; k += 0.02) {
    const [x, y, z] = s.from.map((v, i) => v + (s.to[i] - v) * k);
    if (y < L.groundY(x, z) + 1.2) bad(`toma ${n + 1}: muy baja`);
    for (const b of all) if (x > b.min.x - 0.7 && x < b.max.x + 0.7 && y > b.min.y - 0.7 && y < b.max.y + 0.7 && z > b.min.z - 0.7 && z < b.max.z + 0.7) bad(`toma ${n + 1}: choca en ${[x, y, z].map(v => v.toFixed(1))}`);
    for (const it of L.ITEMS) if (/^(tree|palm)/.test(it.p) && Math.hypot(it.x - x, it.z - z) < 2.3 * it.s && y > it.y + 1 && y < it.y + 5.6 * it.s) bad(`toma ${n + 1}: dentro de un ${it.p}`);
  }
});
console.log('terreno libre para construir', free, 'de', land);
console.log('salto [subida, hueco min, hueco max]', JSON.stringify(table));
console.log('colisiones', all.length, '| estrellas', L.STARS.length, '| props', L.ITEMS.length, '| nodos', reach.size, '| robot imperfecto:', rate.join(', ') || 'ninguno');
console.log(errs.length ? 'ERRORES\n' + errs.join('\n') : 'mundo OK');
process.exit(errs.length ? 1 : 0);
