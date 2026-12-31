// Construcción, muebles, historia y guardado en el juego real. Requiere: npx vite --port 5180. Uso: node dev/build-test.mjs
import { chromium } from 'playwright';
import { mkdirSync } from 'node:fs';
mkdirSync('dev/shots', { recursive: true });
const b = await chromium.launch({ channel: 'chrome', args: ['--use-angle=d3d11'] });
const p = await b.newPage({ viewport: { width: 1366, height: 768 } });
const errs = []; let fails = 0;
const ok = (c, m, x = '') => { if (!c) fails++; console.log(c ? 'ok  ' : 'FALLA', m, x); };
p.on('pageerror', e => errs.push(e.message)); p.on('console', m => /error|warning/.test(m.type()) && errs.push(m.text()));
const shot = n => p.screenshot({ path: `dev/shots/build-${n}.png` });
const S = () => p.evaluate(() => ({ mode: game.mode, blocks: game.voxels.count, items: [...game.furniture.items.values()], pos: game.player.pos.toArray(), quest: game.story.quest?.id }));
const wait = ms => p.waitForTimeout(ms);
await p.goto(process.env.URL_ || 'http://localhost:5180/'); await p.waitForFunction(() => window.game?.mode === 'creator'); await wait(800);
await p.getByRole('button', { name: /jugar/i }).first().click(); await wait(900);
ok((await S()).mode === 'intro', 'la primera vez cuenta la historia'); await shot('intro');
await p.getByRole('button', { name: /saltar/i }).first().click(); await wait(500);
ok((await S()).mode === 'play', 'saltar la introducción');
// Hablar con Lía
await p.evaluate(() => { const c = game.story.waypoint(); game.player.teleport({ x: c.x, y: game.player.pos.y, z: c.z - 1.6 }, 0); game.follow.reset(game.player.pos, 0); }); await wait(600);
await p.keyboard.press('e'); await wait(500); await shot('hablar');
const prompt = () => p.getByText(/Hablar con/).first().isVisible();
for (let i = 0; i < 20 && !(await prompt()); i++) { await p.keyboard.press('Enter'); await wait(150); }
ok(await prompt(), 'la conversación termina');
ok((await S()).quest === 'parcela', 'Lía da la misión de la parcela', (await S()).quest);
// Construir a mano
const at = (x, z) => p.evaluate(([x, z]) => { game.player.teleport({ x, y: .02, z }, -Math.PI / 2); game.follow.reset(game.player.pos, -Math.PI / 2); }, [x, z]);
await at(-74, -2); await wait(500);
await p.keyboard.press('b'); await wait(300);
const c = { x: 683, y: 430 };
await p.mouse.move(c.x, c.y); await wait(200); await shot('fantasma');
await p.mouse.click(c.x, c.y); await wait(200); ok((await S()).blocks === 1, 'clic pone un bloque', (await S()).blocks);
await p.mouse.click(c.x, c.y); await wait(200); ok((await S()).blocks === 2, 'otro encima o al lado');
await p.mouse.click(c.x, c.y, { button: 'right' }); await wait(200); ok((await S()).blocks === 1, 'clic derecho quita');
await p.keyboard.press('Control+z'); await wait(200); ok((await S()).blocks === 2, 'Ctrl+Z deshace');
await p.keyboard.press('x'); await p.mouse.click(c.x, c.y); await wait(200); ok((await S()).blocks === 1, 'herramienta Quitar');
await p.keyboard.press('x'); await wait(100); ok(await p.evaluate(() => game.builder.selection.tool) !== 'remove', 'X otra vez vuelve a construir');
// Mueble y mesa con algo encima
const act = (sel, px, py) => p.evaluate(([sel, x, y]) => { game.builder.selection = sel; return game.builder.act(x, y, game.player.pos, game.follow.yaw); }, [sel, px, py]);
const r1 = await act({ tool: 'furniture', id: 'table', color: '#ffffff' }, 880, 470); ok(r1.ok, 'pone una mesa', r1.reason);
// Casa prefabricada con permiso de la interfaz
await p.keyboard.press('i'); await wait(300); await shot('inventario');
await p.keyboard.press('Escape');
await p.evaluate(() => 0);
for (const id of ['cabana', 'moderna', 'arbol', 'castillo', 'playa']) {
  const r = await p.evaluate(async id => { const { PREFABS } = await import('/src/build/prefabs.ts'); const q = PREFABS.find(x => x.id === id); const t = performance.now(); game.player.teleport({ x: -71.5, y: .02, z: -2 }, -Math.PI / 2); game.builder.prefab(q); return { ms: performance.now() - t, blocks: game.voxels.count === q.blocks.length, items: game.furniture.items.size, want: q.furniture.length }; }, id);
  ok(r.blocks && r.items === r.want, `casa ${id}`, JSON.stringify(r)); await wait(700); await shot('casa-' + id);
}
await p.evaluate(() => { game.builder.undo(); game.builder.undo(); game.builder.undo(); game.builder.undo(); }); await wait(400);
if (await p.evaluate(() => !!document.querySelector('.ib-hud') )) await p.keyboard.press('b'); await wait(200);
// Usar todos los muebles con acción de la cabaña
const uses = await p.evaluate(async () => { const { FURNITURE_BY_ID } = await import('/src/data/build.ts'); return [...game.furniture.items.values()].filter(i => FURNITURE_BY_ID.get(i.id).action).map(i => ({ uid: i.uid, id: i.id, action: FURNITURE_BY_ID.get(i.id).action })); });
const door = uses.find(u => u.action === 'door'), bed = uses.find(u => u.action === 'lie'), chair = uses.find(u => u.action === 'sit');
for (const [n, u] of [['puerta', door], ['cama', bed], ['silla', chair]]) {
  if (!u) { ok(false, 'la cabaña no tiene ' + n); continue; }
  await p.evaluate(uid => { const i = game.furniture.items.get(uid), s = game.furniture.seat(uid); const a = s ? s.yaw : 0; game.player.teleport({ x: i.x + Math.sin(a) * 1.1, y: i.y + .02, z: i.z + Math.cos(a) * 1.1 }, a + Math.PI); game.follow.reset(game.player.pos, a + Math.PI); }, u.uid);
  await wait(300); const before = await p.evaluate(uid => game.furniture.items.get(uid).on, u.uid);
  await p.keyboard.press('e'); await wait(700); await shot(n);
  const q = await p.evaluate(uid => ({ on: game.furniture.items.get(uid).on, y: game.player.pos.y, base: game.furniture.items.get(uid).y }), u.uid);
  ok(n === 'puerta' ? q.on !== before : await p.getByText('Levantarte').first().isVisible(), n + ' funciona', JSON.stringify(q));
  await p.keyboard.press('e'); await wait(300);
}
const before = await S(); await wait(1200);
await p.reload(); await p.waitForFunction(() => window.game?.mode === 'creator'); await wait(500);
const after = await S(); ok(after.blocks === before.blocks && after.items.length === before.items.length && after.quest === before.quest, 'se guarda y se recupera', `${after.blocks} bloques, ${after.items.length} muebles, misión ${after.quest}`);
await p.getByRole('button', { name: /jugar/i }).first().click(); await wait(800); ok((await S()).mode === 'play', 'la historia no se repite');
const fps = await p.evaluate(async () => { game.player.teleport({ x: -68, y: .02, z: -2 }, -Math.PI / 2); game.follow.reset(game.player.pos, -Math.PI / 2); let n = 0; const t = performance.now(); while (performance.now() - t < 2000) { n++; await new Promise(requestAnimationFrame); } return n / 2; });
console.log('fps con casa', fps, await p.evaluate(() => JSON.stringify(game.renderer.info.render)));
console.log('errores consola:', errs.length, [...new Set(errs)].slice(0, 6)); await b.close(); process.exit(fails || errs.length ? 1 : 0);
