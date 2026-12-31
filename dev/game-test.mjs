// Partida integrada en Chrome. Requiere: npx vite --port 5180. Uso: node dev/game-test.mjs
import { chromium } from 'playwright';
import { mkdirSync } from 'node:fs';
mkdirSync('dev/shots', { recursive: true });
const URL_ = process.env.URL_ || 'http://localhost:5180/';
const b = await chromium.launch({ channel: 'chrome', args: ['--use-angle=d3d11'] });
const errs = []; let fails = 0;
const ok = (c, m, x = '') => { if (!c) fails++; console.log(c ? 'ok  ' : 'FALLA', m, x); };
const watch = (p, n) => { p.on('pageerror', e => errs.push(n + ' ' + e.message)); p.on('console', m => /error|warning/.test(m.type()) && errs.push(n + ' ' + m.text())); p.on('request', r => { if (!/^(http:\/\/localhost|data:|blob:)/.test(r.url())) errs.push('externa ' + r.url()); }); };
const shot = (p, n) => p.screenshot({ path: `dev/shots/game-${n}.png` });
const play = p => p.getByRole('button', { name: /jugar/i }).first();
const skip = p => p.getByRole('button', { name: /saltar/i }).first().click();
async function desktop() {
  const p = await b.newPage({ viewport: { width: 1366, height: 768 } }); watch(p, 'pc');
  await p.goto(URL_); await p.waitForFunction(() => window.game?.mode === 'creator'); await p.waitForTimeout(1200);
  await shot(p, 'creador');
  await p.getByText('Unicornio', { exact: true }).first().click(); await p.waitForTimeout(600); await shot(p, 'unicornio');
  await play(p).click(); await skip(p); await p.waitForTimeout(1500);
  ok(await p.evaluate(() => game.mode) === 'play', 'entra a jugar'); await shot(p, 'inicio');
  const pos = () => p.evaluate(() => game.player.pos.toArray());
  const cam = await p.evaluate(() => game.follow.yaw), a = await pos();
  await p.keyboard.down('w'); await p.waitForTimeout(700); await shot(p, 'camina'); await p.keyboard.up('w');
  let c = await pos(); const fwd = (c[0] - a[0]) * Math.sin(cam) + (c[2] - a[2]) * Math.cos(cam);
  ok(fwd > 1.5, 'W avanza', fwd.toFixed(2)); await p.waitForTimeout(300);
  const d0 = await pos(); await p.keyboard.down('d'); await p.waitForTimeout(500); await p.keyboard.up('d'); const d1 = await pos();
  const right = await p.evaluate(([a, b]) => { const r = game.camera.matrixWorld.elements; return (b[0] - a[0]) * r[0] + (b[2] - a[2]) * r[2]; }, [d0, d1]);
  ok(right > 0.8, 'D va a la derecha de la pantalla', right.toFixed(2));
  await p.waitForTimeout(300); const y0 = (await pos())[1]; await p.keyboard.press('Space');
  const top = await p.evaluate(async () => { let m = -99; const t = performance.now(); while (performance.now() - t < 700) { m = Math.max(m, game.player.pos.y); await new Promise(requestAnimationFrame); } return m; });
  ok(top - y0 > 1.6 && top - y0 < 2, 'salto', (top - y0).toFixed(2));
  await p.mouse.move(600, 500); await p.mouse.down(); await p.mouse.move(800, 480, { steps: 5 }); await p.mouse.up();
  ok(await p.evaluate(c => Math.abs(game.follow.yaw - c) > 0.5, cam), 'arrastrar gira la cámara');
  await p.keyboard.press('2'); await p.waitForTimeout(700); await shot(p, 'baile');
  const fps = await p.evaluate(async () => { let n = 0; const t = performance.now(); while (performance.now() - t < 2000) { n++; await new Promise(requestAnimationFrame); } return n / 2; });
  console.log('fps', fps, await p.evaluate(() => JSON.stringify(game.renderer.info.render)));
  await p.keyboard.press('Escape'); await p.waitForTimeout(300); await shot(p, 'pausa');
  const q0 = await pos(); await p.keyboard.down('w'); await p.waitForTimeout(400); await p.keyboard.up('w'); const q1 = await pos();
  ok(q0.join() === q1.join(), 'pausa detiene el juego');
  await p.keyboard.press('Escape'); await p.waitForTimeout(200);
  await p.keyboard.down('s'); await p.waitForTimeout(500); await p.keyboard.up('s');
  ok((await pos()).join() !== q1.join(), 'reanuda');
  await p.evaluate(() => { game.player.pos.set(300, 2, 300); }); await p.waitForTimeout(1500);
  const r = await pos(); ok(Math.hypot(r[0], r[2]) < 150 && r[1] > -0.5, 'reaparece al caer', r.map(v => v.toFixed(1)).join());
  await p.getByRole('button', { name: /look|personaje/i }).first().click(); await p.waitForTimeout(500);
  ok(await p.evaluate(() => game.mode) === 'creator', 'vuelve al creador');
  await p.reload(); await p.waitForFunction(() => window.game?.mode === 'creator'); await p.waitForTimeout(800); await shot(p, 'recarga');
  await p.close();
}
async function phone(w, h, n) {
  const cx = await b.newContext({ viewport: { width: w, height: h }, hasTouch: true, isMobile: true, deviceScaleFactor: 2 }); const p = await cx.newPage(); watch(p, n);
  await p.goto(URL_); await p.waitForFunction(() => window.game?.mode === 'creator'); await p.waitForTimeout(1200); await shot(p, n + '-creador');
  await play(p).tap(); await skip(p); await p.waitForTimeout(1200);
  const s = await cx.newCDPSession(p), a = await p.evaluate(() => game.player.pos.toArray()); const x = 90, y = h - 110;
  await s.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
  await s.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x, y: y - 60 }] }); await p.waitForTimeout(700); await shot(p, n + '-juego');
  await s.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  const c = await p.evaluate(() => game.player.pos.toArray()); ok(Math.hypot(c[0] - a[0], c[2] - a[2]) > 1.5, n + ' joystick mueve'); await cx.close();
}
const res = await Promise.allSettled([desktop(), phone(390, 844, 'vertical'), phone(844, 390, 'horizontal')]);
for (const r of res) if (r.status === 'rejected') { fails++; console.log('EXCEPCIÓN', r.reason.message.slice(0, 600)); }
console.log('errores consola:', errs.length, [...new Set(errs)].slice(0, 8)); await b.close(); process.exit(fails || errs.length ? 1 : 0);
