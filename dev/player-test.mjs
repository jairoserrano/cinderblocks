// Pruebas de física del jugador. Uso: node --experimental-strip-types dev/player-test.mjs
import assert from 'node:assert/strict';
import { Vector3 as V } from 'three';
import { Player } from '../src/player/Player.ts';
const box = (a, b, o = {}) => ({ min: new V(...a), max: new V(...b), kind: 'solid', ...o });
const floor = box([-50, -1, -50], [50, 0, 50]);
const idle = { x: 0, z: 0, run: false, jump: false }, DT = 1 / 120;
function sim(cs, secs, cmd, at = [0, 0, 0], p = new Player()) {
  p.teleport(new V(...at)); let maxY = -99; const ev = [];
  for (let i = 0; i < secs / DT; i++) { const e = p.step(DT, typeof cmd === 'function' ? cmd(i, p) : cmd, cs); if (e) ev.push(e); maxY = Math.max(maxY, p.pos.y); }
  return { p, maxY, ev };
}
let r = sim([floor], 1, idle, [0, 3, 0]); assert.ok(r.p.grounded && r.p.pos.y === 0, 'cae y aterriza'); assert.deepEqual(r.ev, ['land']);
r = sim([floor], 1.5, i => ({ ...idle, jump: i === 30 })); assert.ok(Math.abs(r.maxY - 1.88) < 0.03, 'altura de salto ' + r.maxY); assert.ok(r.p.grounded);
r = sim([floor, box([-2, 0, 3], [2, 3, 4])], 2, { ...idle, z: 1, run: true }); assert.ok(Math.abs(r.p.pos.z - 2.65) < 0.01, 'muro ' + r.p.pos.z);
const stairs = [floor, ...[0, 1, 2, 3].map(i => box([-2, 0, 2 + i], [2, 0.4 * (i + 1), 20]))];
r = sim(stairs, 2, { ...idle, z: 1 }); assert.ok(Math.abs(r.p.pos.y - 1.6) < 1e-6, 'escalera ' + r.p.pos.y);
r = sim(stairs, 2, (i, p) => { assert.ok(i < 5 || p.grounded, 'baja pegado'); return { ...idle, z: -1 }; }, [0, 1.6, 8]); assert.equal(r.p.pos.y, 0);
r = sim([floor, box([-2, 0, 2], [2, 0.3, 5], { kind: 'bounce', bounce: 16 })], 2.5, (i, p) => ({ ...idle, z: p.pos.z < 3 ? 1 : 0, jump: i === 25 })); assert.ok(r.ev.includes('bounce') && r.maxY > 4, 'trampolín ' + r.maxY);
r = sim([floor, box([-2, 2.2, -2], [2, 3, 2])], 1, i => ({ ...idle, jump: i === 10 })); assert.ok(r.maxY <= 0.41, 'techo ' + r.maxY);
r = sim([floor, box([-2, 0, 2], [2, 0.3, 5], { kind: 'bounce', bounce: 16 })], 2, (i, p) => ({ ...idle, z: p.pos.z < 3 ? 1 : 0 })); assert.ok(r.ev.includes('bounce') && r.maxY > 5, 'trampolín andando ' + r.maxY);
{ const plat = box([-2, 0, -2], [2, 1, 2], { delta: new V() }); const p = new Player(); p.teleport(new V(0, 1, 0));
  for (let i = 0; i < 120; i++) { plat.delta.set(0.02, 0.01, 0); plat.min.add(plat.delta); plat.max.add(plat.delta); p.carry([plat]); for (let k = 0; k < 2; k++) p.step(DT, idle, [plat]); }
  assert.ok(p.grounded && Math.abs(p.pos.x - 2.4) < 0.1 && Math.abs(p.pos.y - 2.2) < 1e-6, `plataforma ${p.pos.toArray()}`); }
console.log('física OK');
