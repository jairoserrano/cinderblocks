// Caídas al mar: se vuelve a la última bandera de la torre, siempre en suelo firme. Requiere Vite en 5180.
import { chromium } from 'playwright';
import { COURSE } from '../src/world/layout.ts';
const b = await chromium.launch({ channel: 'chrome', args: ['--use-angle=d3d11'] }); const p = await b.newPage();
await p.goto('http://localhost:5180/'); await p.waitForFunction(() => window.game?.mode === 'creator');
await p.screenshot({ path: 'dev/shots/game-luz.png' });
await p.getByRole('button', { name: /jugar/i }).first().click(); await p.waitForTimeout(400);
let bad = 0, flags = 0; const go = v => p.evaluate(v => game.player.teleport(game.player.pos.clone().set(...v)), v);
const state = () => p.evaluate(() => ({ r: game.world.respawnPoint().toArray(), pos: game.player.pos.toArray(), g: game.player.grounded, yaw: game.follow.yaw }));
console.log('ejemplo', JSON.stringify(COURSE[0]));
let prev = (await state()).r;
for (const c of COURSE) {
  const top = c.top ?? c.y; await go([c.x, top + 0.3, c.z]); await p.waitForTimeout(250);
  const { r } = await state(); if (r.join() === prev.join() || r[1] < 1) continue; prev = r; flags++;
  await go([c.x + 9, top, c.z + 9]); // salta fuera de la torre
  await p.waitForFunction(() => game.player.grounded, null, { timeout: 6000 }).catch(() => {}); await p.waitForTimeout(200);
  const s = await state(); const near = Math.hypot(s.pos[0] - r[0], s.pos[1] - r[1], s.pos[2] - r[2]) < 1.5;
  console.log('bandera', r.map(v => v.toFixed(1)).join(), 'cae y queda en', s.pos.map(v => v.toFixed(1)).join(), near ? 'vuelve' : 'otro sitio', s.g); if (!s.g) bad++;
}
console.log('banderas', flags); await b.close(); process.exit(bad || !flags ? 1 : 0);
