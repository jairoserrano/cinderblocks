// Cambiar el nombre en el creador y durante la partida. Requiere: npx vite --port 5180. Uso: node dev/name-test.mjs
import { chromium } from 'playwright';
const b = await chromium.launch({ channel: 'chrome', args: ['--use-angle=d3d11'] });
let fails = 0; const errs = [];
const ok = (c, m, x = '') => { if (!c) fails++; console.log(c ? 'ok  ' : 'FALLA', m, x); };
async function run(w, h, touch) {
  const cx = await b.newContext({ viewport: { width: w, height: h }, hasTouch: touch, isMobile: touch });
  const p = await cx.newPage(); p.on('pageerror', e => errs.push(e.message));
  const n = touch ? 'móvil' : 'pc', stored = () => p.evaluate(() => JSON.stringify(localStorage));
  await p.goto(process.env.URL_ || 'http://localhost:5180/'); await p.waitForFunction(() => window.game?.mode === 'creator'); await p.waitForTimeout(500);
  await p.click('#ib-name'); await p.keyboard.type('Irene'); await p.waitForTimeout(100);
  ok(await p.inputValue('#ib-name') === 'Irene', n + ' escribir en el creador sustituye al nombre inventado');
  await p.getByRole('button', { name: /jugar/i }).first().click(); await p.getByRole('button', { name: /saltar/i }).first().click(); await p.waitForTimeout(400);
  if (touch) { await p.getByRole('button', { name: 'Pausa' }).click(); await p.getByRole('button', { name: 'Cambiar nombre' }).last().click(); }
  else { ok(await p.locator('.ib-who').innerText() === 'Irene', 'el nombre se ve en la partida'); await p.locator('.ib-who').click(); }
  await p.waitForTimeout(250); await p.screenshot({ path: `dev/shots/name-${touch ? 'movil' : 'pc'}.png` });
  const form = p.locator('dialog[open] input'); await form.fill('x'); await p.keyboard.press('Enter'); ok(await form.isVisible(), n + ' un nombre muy corto no se acepta');
  await form.fill('Iris Luna'); await p.keyboard.press('Enter'); await p.waitForTimeout(300);
  ok((await stored()).includes('Iris Luna'), n + ' el nombre nuevo se guarda');
  if (!touch) { ok(await p.locator('.ib-who').innerText() === 'Iris Luna', 'y cambia en pantalla'); const a = await p.evaluate(() => game.player.pos.z); await p.keyboard.down('w'); await p.waitForTimeout(400); await p.keyboard.up('w'); ok(await p.evaluate(a => game.player.pos.z !== a, a), 'el juego sigue'); await p.screenshot({ path: 'dev/shots/name-despues.png' }); }
  await cx.close();
}
await Promise.all([run(1366, 768, false), run(390, 844, true)]);
console.log('errores', errs.length, errs.slice(0, 3)); await b.close(); process.exit(fails || errs.length ? 1 : 0);
