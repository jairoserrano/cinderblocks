// Pruebas de bloques y casas. Uso: node --experimental-strip-types --no-warnings dev/voxels-check.mjs
import assert from 'node:assert/strict';
import { registerHooks } from 'node:module';
import { Vector3 as V } from 'three';
registerHooks({ resolve(s, c, next) { try { return next(s, c); } catch (e) { if (s.startsWith('.')) return next(s + '.ts', c); throw e; } } });
const { Voxels } = await import('../src/build/Voxels.ts');
const { PREFABS } = await import('../src/build/prefabs.ts');
const { BLOCKS, FURNITURE_BY_ID, GRID, LOT, MAX_BLOCKS } = await import('../src/data/build.ts');
let fails = 0;
const test = (name, fn) => { try { fn(); console.log('ok   ', name); } catch (e) { fails++; console.log('FALLA', name, '\n   ', String(e.message).slice(0, 1800)); } };
const dump = v => { const o = []; v.forEach((x, y, z, c) => o.push([x, y, z, c.id, c.rot].join())); return o.sort(); };

// ------------------------------------------------------------------ datos
test('poner, leer, límites y códigos', () => {
  const v = new Voxels();
  assert.ok(v.set(0, 0, 0, { id: 'planks_stairs', rot: 3 })); assert.deepEqual(v.get(0, 0, 0), { id: 'planks_stairs', rot: 3 });
  assert.ok(v.set(0, 0, 0, { id: 'gold', rot: 0 })); assert.equal(v.count, 1);
  assert.ok(v.set(GRID.x0, GRID.y0, GRID.z0, { id: 'dirt', rot: 0 })); assert.ok(v.set(GRID.x1 - 1, GRID.y1 - 1, GRID.z1 - 1, { id: 'dirt', rot: 0 })); assert.equal(v.count, 3);
  for (const p of [[GRID.x0 - 1, 0, 0], [GRID.x1, 0, 0], [0, GRID.y0 - 1, 0], [0, GRID.y1, 0], [0, 0, GRID.z0 - 1], [0, 0, GRID.z1], [0.5, 0, 0], [NaN, 0, 0]]) { assert.equal(v.set(...p, { id: 'dirt', rot: 0 }), false, p.join()); assert.equal(Number.isInteger(p[0]) ? v.get(...p) : null, null); }
  assert.equal(v.set(1, 1, 1, { id: 'nada', rot: 0 }), false); assert.equal(v.set(1, 1, 1, { id: '__proto__', rot: 0 }), false);
  assert.ok(v.set(0, 0, 0, null)); assert.equal(v.get(0, 0, 0), null); assert.equal(v.count, 2); assert.ok(v.set(5, 5, 5, null)); assert.equal(v.count, 2);
});
test('máximo de bloques', () => {
  const v = new Voxels(); let n = 0;
  for (let y = 0; y < 12; y++) for (let z = 0; z < 32; z++) for (let x = 0; x < 32; x++) n += v.set(x, y, z, { id: 'stone', rot: 0 });
  assert.equal(n, MAX_BLOCKS); assert.equal(v.count, MAX_BLOCKS); assert.ok(v.set(0, 0, 0, { id: 'dirt', rot: 0 }), 'reemplazar sigue permitido'); v.set(0, 0, 0, null); assert.ok(v.set(40, 0, 0, { id: 'dirt', rot: 0 }));
});
const big = new Voxels();
{ let s = 7; const r = () => (s = (s * 48271) % 2147483647) / 2147483647; while (big.count < 9000) big.set(LOT.x0 + Math.floor(r() * 32), Math.floor(r() * 30), LOT.z0 + Math.floor(r() * 32), { id: BLOCKS[Math.floor(r() * BLOCKS.length)].id, rot: Math.floor(r() * 4) }); }
test('guardar y cargar', () => {
  const a = JSON.parse(JSON.stringify(big.serialize())), v = new Voxels(); v.set(3, 3, 3, { id: 'gold', rot: 0 }); v.load(a);
  assert.deepEqual(dump(v), dump(big)); assert.equal(v.count, 9000); v.load(new Voxels().serialize()); assert.equal(v.count, 0);
  for (const p of PREFABS) { const w = new Voxels(); for (const b of p.blocks) w.set(b.x, b.y, b.z, { id: b.id, rot: b.rot ?? 0 }); const s = w.serialize(); v.load(s); assert.deepEqual(dump(v), dump(w)); console.log('       ', p.id, p.blocks.length, 'bloques,', p.furniture.length, 'muebles,', JSON.stringify(s).length, 'bytes'); }
});
test('datos dañados', () => {
  const v = new Voxels(), good = big.serialize(), H = good.slice(0, 7);
  for (const d of [null, undefined, 5, 'x', {}, [], [1], [2, ...good.slice(1)], [...H, 1e12, 5, 0], [...H, 0, -4, 0], [...H, NaN, 1, 1], [...H, 'a', {}, []], [1, 0, 0, 0, 1e9, 1e9, 1e9, 0, 1e9, 4], [1, 0, 0, 0, null, 3, 3, 0, 1, 4], [...H, 0, 1, 1e6], [...H, 0, 1], [...H, 0, 811008, 4]]) { v.load(d); assert.ok(v.count <= MAX_BLOCKS && Number.isInteger(v.count)); v.serialize(); }
  assert.equal(v.count, MAX_BLOCKS, 'tramo enorme se recorta al máximo');
  v.load([...H, 0, 2, 9999, 0, 2, 4]); assert.equal(v.count, 2, 'salta el código desconocido y sigue');
  v.load(good.slice(0, good.length >> 1)); assert.ok(v.count > 1000);
  for (let k = 0; k < 200; k++) { const d = good.slice(); for (let j = 0; j < 5; j++) d[Math.floor(Math.random() * d.length)] = [null, -1, 1e15, 'z', 3.5, NaN][k % 6]; v.load(d); assert.ok(v.count <= MAX_BLOCKS); }
});
// ------------------------------------------------------------------ mallas
const faces = v => v.object.children.reduce((n, m) => n + m.geometry.index.count / 6, 0);
const build = list => { const v = new Voxels(); for (const [x, y, z, id, rot = 0] of list) v.set(x, y, z, { id, rot }); v.update(0); v.update(9); return v; };
test('caras ocultas', () => {
  const B = GRID.x0 + 16 * 5; // justo en el borde entre dos trozos
  const n = (...l) => faces(build(l));
  assert.equal(n([0, 9, 0, 'stone']), 6); assert.equal(n([0, 9, 0, 'stone_slab']), 6); assert.equal(n([0, 9, 0, 'stone_stairs']), 10);
  for (const x of [3, B - 1]) { assert.equal(n([x, 9, 0, 'stone'], [x + 1, 9, 0, 'dirt']), 10); assert.equal(n([x, 9, 0, 'glass'], [x + 1, 9, 0, 'glass']), 10); assert.equal(n([x, 9, 0, 'glass'], [x + 1, 9, 0, 'water_ice']), 12); assert.equal(n([x, 9, 0, 'glass'], [x + 1, 9, 0, 'stone']), 11); assert.equal(n([x, 9, 0, 'stone_slab'], [x + 1, 9, 0, 'stone']), 11, 'la losa se tapa, el cubo no'); assert.equal(n([x, 9, 0, 'stone_slab'], [x + 1, 9, 0, 'planks_slab']), 10); }
  assert.equal(n([0, 9, 0, 'stone'], [0, 10, 0, 'stone_slab']), 10); assert.equal(n([0, 9, 0, 'stone_slab'], [0, 10, 0, 'stone']), 12);
  assert.equal(n([0, 9, 0, 'stone_stairs', 0], [0, 9, -1, 'stone']), 14, 'espalda llena'); assert.equal(n([0, 9, 0, 'stone_stairs', 0], [0, 9, 1, 'stone']), 15, 'frente a media altura'); assert.equal(n([0, 9, 0, 'stone_stairs', 3], [1, 9, 0, 'stone']), 14);
});
test('triángulos hacia fuera y dentro de la caja, UV válidas', () => {
  for (const id of ['stone', 'stone_slab', 'stone_stairs', 'glass']) for (let rot = 0; rot < 4; rot++) {
    const g = build([[0, 9, 0, id, rot]]).object.children[0].geometry, P = g.attributes.position, N = g.attributes.normal, U = g.attributes.uv, a = new V(), b = new V(), c = new V(), n = new V(); let vol = 0;
    for (let i = 0; i < g.index.count; i += 3) { const [i0, i1, i2] = [0, 1, 2].map(k => g.index.getX(i + k)); a.fromBufferAttribute(P, i0); b.fromBufferAttribute(P, i1); c.fromBufferAttribute(P, i2); n.fromBufferAttribute(N, i0); vol += a.dot(b.clone().cross(c)) / 6; assert.ok(b.clone().sub(a).cross(c.clone().sub(a)).normalize().dot(n) > 0.99, id + rot); }
    assert.ok(Math.abs(vol - { stone: 1, glass: 1, stone_slab: .5, stone_stairs: .75 }[id]) < 1e-6, `volumen cerrado ${id} ${vol}`);
    for (let i = 0; i < U.count; i++) assert.ok(U.getX(i) > 0 && U.getX(i) < 1 && U.getY(i) > 0 && U.getY(i) < 1);
  }
});
test('una edición se ve en el mismo update, también con un lote pendiente', () => {
  const v = new Voxels(); v.load(big.serialize()); assert.ok(v.pending > 0); v.update(0); v.flush(); v.update(9); const full = faces(v);
  let at; for (let x = LOT.x0; !at; x++) if (v.get(x, 20, 0)) at = [x, 20, 0];
  const cell = v.get(...at); v.set(...at, null); v.update(0); const less = faces(v); assert.notEqual(less, full); v.set(...at, cell); v.update(0); v.update(9); assert.equal(faces(v), full);
  v.load(big.serialize()); v.set(60, 5, 60, { id: 'gold', rot: 0 }); v.set(60, 5, 60, null); v.update(0); let n = 0; while (v.pending && n++ < 500) v.update(0); assert.equal(v.pending, 0); v.update(9); assert.equal(faces(v), full);
  v.load(null); v.flush(); assert.equal(v.object.children.length, 0, 'vaciar quita las mallas');
});
// ------------------------------------------------------------------ rayos y cajas contra una referencia independiente
const HIGH = [[0, -1], [-1, 0], [0, 1], [1, 0]];
function boxesOf(id, rot) {
  const s = BLOCKS.find(b => b.id === id).shape;
  if (s === 'cube') return [[0, 0, 0, 1, 1, 1]];
  const lo = [0, 0, 0, 1, .5, 1]; if (s === 'slab') return [lo];
  const [hx, hz] = HIGH[rot]; return [lo, [hx > 0 ? .5 : 0, .5, hz > 0 ? .5 : 0, hx < 0 ? .5 : 1, 1, hz < 0 ? .5 : 1]];
}
const shapes = [['stone', 0], ['stone_slab', 0], ['stone_slab', 1], ...[0, 1, 2, 3].map(r => ['planks_stairs', r])];
test('cajas de colisión por forma y giro', () => {
  for (const [id, rot] of shapes) for (const at of [[0, 0, 0], [-90, 3, -17]]) {
    const v = new Voxels(); v.set(...at, { id, rot }); const out = [{ keep: 1 }]; v.collectColliders(new V(-200, -9, -200), new V(200, 99, 200), out);
    assert.equal(out[0].keep, 1, 'añade sin borrar');
    const key = b => b.map(n => +n.toFixed(4)).join(), got = out.slice(1).map(c => key([...c.min.toArray().map((n, i) => n - at[i]), ...c.max.toArray().map((n, i) => n - at[i])])).sort();
    assert.deepEqual(got, boxesOf(id, rot).map(key).sort(), id + rot); assert.ok(out.slice(1).every(c => c.kind === 'solid'));
    const far = []; v.collectColliders(new V(at[0] + 2, 0, at[2]), new V(at[0] + 3, 9, at[2] + 1), far); assert.equal(far.length, 0);
  }
});
test('rayos: normales de cada cara', () => {
  for (const [id, rot] of shapes) { const v = new Voxels(); v.set(2, 1, -3, { id, rot });
    for (const n of [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]]) { const h = v.raycast(new V(2.3 + n[0] * 5, 1.25 + n[1] * 5, -2.7 + n[2] * 5), new V(...n).negate(), 20); assert.ok(h, id + rot + n); assert.deepEqual(h.normal.toArray().map(x => x + 0), n, id + rot); assert.deepEqual([h.x, h.y, h.z], [2, 1, -3]); } }
  const v = new Voxels(); v.set(0, 0, 0, { id: 'stone_slab', rot: 0 });
  let h = v.raycast(new V(.5, .9, .5), new V(0, -1, 0), 5); assert.ok(h && Math.abs(h.distance - .4) < 1e-9 && h.normal.y === 1, 'desde dentro de la celda');
  assert.equal(v.raycast(new V(.5, .9, .5), new V(0, 1, 0), 5), null); assert.equal(v.raycast(new V(-3, .75, .5), new V(1, 0, 0), 9), null, 'pasa por encima de la losa'); assert.equal(v.raycast(new V(-3, .25, .5), new V(1, 0, 0), 2.9), null, 'alcance');
  h = v.raycast(new V(-3, .25, .5), new V(7, 0, 0), 9); assert.ok(Math.abs(h.distance - 3) < 1e-9, 'dirección sin normalizar');
});
test('rayos al azar contra fuerza bruta', () => {
  const v = new Voxels(), all = []; let s = 11; const r = () => (s = (s * 48271) % 2147483647) / 2147483647;
  for (let i = 0; i < 160; i++) { const p = [Math.floor(r() * 9) - 4, Math.floor(r() * 6), Math.floor(r() * 9) - 4], [id, rot] = shapes[i % shapes.length]; if (!v.get(...p)) { v.set(...p, { id, rot }); for (const b of boxesOf(id, rot)) all.push([p, b]); } }
  let hits = 0;
  for (let i = 0; i < 6000; i++) {
    const o = [r() * 14 - 7, r() * 10 - 2, r() * 14 - 7], d = new V(r() - .5, r() - .5, r() - .5).normalize(), D = d.toArray(); let best = Infinity;
    for (const [p, b] of all) { let t0 = -Infinity, t1 = Infinity; for (let a = 0; a < 3; a++) { const l = (p[a] + b[a] - o[a]) / D[a], h = (p[a] + b[a + 3] - o[a]) / D[a]; t0 = Math.max(t0, Math.min(l, h)); t1 = Math.min(t1, Math.max(l, h)); } if (t0 <= t1 && t0 >= 0) best = Math.min(best, t0); }
    const h = v.raycast(new V(...o), d, 50); if (best === Infinity) assert.equal(h, null); else { hits++; assert.ok(h && Math.abs(h.distance - best) < 1e-6, `${h?.distance} ${best}`); assert.ok(h.normal.dot(d) < 0); }
  }
  assert.ok(hits > 1500);
});
// ------------------------------------------------------------------ casas
const box = (a, b) => ({ min: new V(...a), max: new V(...b), kind: 'solid' });
const footprint = f => { const d = FURNITURE_BY_ID.get(f.id), [w, h, l] = d.size, [a, b] = f.rot % 2 ? [l, w] : [w, l]; return { f, d, min: [f.x - a / 2, f.y, f.z - b / 2], max: [f.x + a / 2, f.y + h, f.z + b / 2] }; };
const hit = (a, b, e = 0.01) => [0, 1, 2].every(i => a.min[i] < b.max[i] - e && a.max[i] > b.min[i] + e);
const say = f => `${f.id}@${f.x},${f.y},${f.z}`;
const { Player } = await import('../src/player/Player.ts');
const FLOORS = { cabana: [1], moderna: [1, 5], arbol: [5], castillo: [1, 5], playa: [1] };
for (const p of PREFABS) {
  const v = new Voxels(), fs = p.furniture.map(footprint), solidF = fs.filter(b => !b.d.soft);
  for (const b of p.blocks) v.set(b.x, b.y, b.z, { id: b.id, rot: b.rot ?? 0 });
  const blockBoxes = []; v.collectColliders(new V(-9, -2, -9), new V(60, 30, 60), blockBoxes); const cubes = blockBoxes.map(c => ({ min: c.min.toArray(), max: c.max.toArray() }));
  const errs = [];
  test(`${p.id}: medidas, catálogo, apoyos y choques`, () => {
    const seen = new Set();
    for (const b of p.blocks) { const k = [b.x, b.y, b.z].join(); if (seen.has(k)) errs.push('repetido ' + k); seen.add(k); if (!BLOCKS.some(d => d.id === b.id)) errs.push('id ' + b.id); if ([b.x, b.y, b.z].some((n, i) => !Number.isInteger(n) || n < 0 || n >= p.size[i])) errs.push(`fuera ${b.id} ${k}`); }
    if (p.size[0] > 30 || p.size[2] > 30) errs.push('no cabe'); if (p.furniture.length > 250) errs.push('muebles');
    const solidAt = (x, y, z) => cubes.some(c => x >= c.min[0] && x < c.max[0] && y >= c.min[1] && y < c.max[1] && z >= c.min[2] && z < c.max[2]);
    fs.forEach((b, i) => {
      const { f, d } = b;
      if (!d) return errs.push('mueble ' + f.id); if (d.unlock) errs.push('bloqueado ' + f.id);
      if (b.min.some((n, k) => n < 0 || (k !== 1 && Math.abs(n * 4 - Math.round(n * 4)) > 1e-6)) || b.max[0] > p.size[0] || b.max[2] > p.size[2]) errs.push('rejilla/límite ' + say(f) + ' ' + b.min + ' ' + b.max);
      const c = cubes.find(c => hit(b, c)); if (c) errs.push(`${say(f)} dentro de bloque ${c.min}`);
      for (const o of fs.slice(i + 1)) if (hit(b, o) && !(/rug/.test(f.id) || /rug/.test(o.f.id))) errs.push(`${say(f)} choca ${say(o.f)}`);
      const xs = [], n = 4; for (let a = 0; a < n; a++) for (let e = 0; e < n; e++) xs.push([b.min[0] + (b.max[0] - b.min[0]) * (a + .5) / n, b.min[2] + (b.max[2] - b.min[2]) * (e + .5) / n]);
      if (d.mount !== 'wall' && f.y > 0) { const ok = ([x, z]) => solidAt(x, f.y - .02, z) || (d.mount === 'top' && fs.some(o => o !== b && Math.abs(o.max[1] - f.y) < .01 && x > o.min[0] && x < o.max[0] && z > o.min[2] && z < o.max[2])); if (!xs.every(ok)) errs.push('sin apoyo ' + say(f)); }
      if (d.mount === 'wall' || ['wardrobe', 'fridge', 'bookshelf', 'fireplace', 'mirror', 'stove', 'counter', 'sink_kitchen', 'toilet', 'sink_bath', 'tv', 'vanity'].includes(f.id)) {
        const [hx, hz] = HIGH[f.rot], w = d.size[0] / 2 - .1, g = d.size[2] / 2 + .05; for (const s of [-w, w]) for (const y of [f.y + .1, d.mount === 'wall' ? f.y + d.size[1] - .1 : f.y + .8]) if (!solidAt(f.x + hx * g + (hz ? s : 0), y, f.z + hz * g + (hx ? s : 0))) { errs.push('sin muro detrás ' + say(f)); return; }
      }
    });
    for (const b of fs.filter(b => b.f.id === 'door')) { const x = Math.floor(b.f.x), y = b.f.y, z = Math.floor(b.f.z), side = b.f.rot % 2 ? [0, 1] : [1, 0]; for (const h of [0, 1]) { if (v.get(x, y + h, z)) errs.push('puerta tapada'); for (const s of [-1, 1]) if (!v.get(x + side[0] * s, y + h, z + side[1] * s)) errs.push(`puerta sin marco ${say(b.f)}`); } if (!v.get(x, y + 2, z)) errs.push('puerta sin dintel ' + say(b.f)); if (!v.get(x, y - 1, z)) errs.push('puerta sin umbral ' + say(b.f)); }
    assert.equal(errs.length, 0, errs.join('\n    '));
  });
  test(`${p.id}: se entra desde fuera y se recorre todo`, () => {
    // Recorrido en anchura con la física real, sin saltar y con las puertas abiertas.
    const ground = box([-6, -1, -6], [p.size[0] + 6, 0, p.size[2] + 6]), F = solidF.filter(b => b.f.id !== 'door').map(b => box(b.min, b.max));
    const pl = new Player(), key = q => [Math.round(q.x * 2), Math.round(q.y * 2), Math.round(q.z * 2)].join(), seen = new Map(), start = new V(p.size[0] + 1.5, 0, p.size[2] / 2), queue = [start]; seen.set(key(start), start);
    const near = [];
    while (queue.length) {
      const q = queue.pop(); near.length = 0; near.push(ground); v.collectColliders(new V(q.x - 2, q.y - 2, q.z - 2), new V(q.x + 2, q.y + 3, q.z + 2), near); for (const f of F) if (f.min.x < q.x + 2 && f.max.x > q.x - 2 && f.min.z < q.z + 2 && f.max.z > q.z - 2) near.push(f);
      for (let a = 0; a < 8; a++) { pl.teleport(q.clone()); pl.step(1 / 120, { x: 0, z: 0, run: false, jump: false }, near);
        for (let i = 0; i < 14; i++) pl.step(1 / 60, { x: Math.sin(a * Math.PI / 4), z: Math.cos(a * Math.PI / 4), run: false, jump: false }, near);
        if (!pl.grounded || Math.min(pl.pos.x, pl.pos.z) < -4 || pl.pos.x > p.size[0] + 4 || pl.pos.z > p.size[2] + 4) continue;
        const k = key(pl.pos); if (!seen.has(k)) { const c = pl.pos.clone(); seen.set(k, c); queue.push(c); } }
    }
    const reached = [...seen.values()], missing = []; let total = 0; const levels = {};
    // En los pisos habitables, toda celda bajo techo con suelo macizo, 2 de alto libres y sin muebles debe tener un punto alcanzado.
    for (const y of FLOORS[p.id]) for (let z = 0; z < p.size[2]; z++) for (let x = 0; x < p.size[0]; x++) {
      if (!v.get(x, y - 1, z) || ['leaves', 'sand'].includes(v.get(x, y - 1, z).id) || v.get(x, y, z) || v.get(x, y + 1, z) || BLOCKS.find(b => b.id === v.get(x, y - 1, z).id).shape !== 'cube') continue;
      let roof = false; for (let h = y + 2; h < p.size[1]; h++) roof ||= !!v.get(x, h, z); if (!roof) continue;
      if (solidF.some(b => b.f.id !== 'door' && hit(b, { min: [x, y, z], max: [x + 1, y + 2, z + 1] }))) continue;
      total++; const ok = reached.some(q => Math.abs(q.x - x - .5) <= .75 && Math.abs(q.z - z - .5) <= .75 && Math.abs(q.y - y) < .1); levels[y] = (levels[y] ?? 0) + ok; if (!ok) missing.push([x, y, z].join());
    }
    console.log(`        ${total - missing.length}/${total} celdas bajo techo alcanzadas, por altura`, JSON.stringify(levels), `(${reached.length} puntos)`);
    assert.ok(total > 25 && !missing.length, 'sin alcanzar: ' + missing.join(' '));
    for (const b of fs.filter(b => b.f.id === 'door')) assert.ok(reached.some(q => Math.hypot(q.x - b.f.x, q.z - b.f.z) < .4 && Math.abs(q.y - b.f.y) < .1), 'puerta sin cruzar ' + say(b.f));
    for (const b of fs.filter(b => b.d.action && b.f.id !== 'door')) assert.ok(reached.some(q => Math.abs(q.y - b.f.y) < 1.7 && Math.hypot(Math.max(b.min[0] - q.x, 0, q.x - b.max[0]), Math.max(b.min[2] - q.z, 0, q.z - b.max[2])) < 1.3), 'mueble lejos ' + say(b.f));
  });
}
{ const t = performance.now(); for (let i = 0; i < 20; i++) big.serialize(); console.log('serialize (9000 al azar):', ((performance.now() - t) / 20).toFixed(1), 'ms'); }
console.log(fails ? `${fails} FALLAS` : 'TODO OK'); process.exit(fails ? 1 : 0);
