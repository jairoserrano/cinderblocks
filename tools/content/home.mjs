// Texturas e iconos de los bloques y casas listas para app/. Uso, desde la raíz: node tools/content/home.mjs
import { execFileSync } from 'node:child_process';
import { mkdir, writeFile } from 'node:fs/promises';
import { fromDataUrl, openPage } from './page.mjs';

const { blocks, furniture } = JSON.parse(execFileSync('dart run bin/catalog.dart', { cwd: 'app/packages/core', shell: true, encoding: 'utf8' }));
const { page, close } = await openPage('tools/content/home.ts');
const atlas = await page.evaluate(ids => content.paintAtlas(ids), blocks.map(b => b.id));
const icons = await page.evaluate(list => list.map(b => content.blockIcon(b.id, b.shape, b.glass, b.glow)), blocks);
const houses = await page.evaluate(f => content.prefabs(f), furniture);
await close();
const files = {
  'textures/blocks.webp': fromDataUrl(atlas.image),
  'world/blocks.json': JSON.stringify(atlas.faces),
  'world/prefabs.json': JSON.stringify(houses),
  ...Object.fromEntries(blocks.map((b, i) => [`thumbs/blocks/${b.id}.webp`, fromDataUrl(icons[i])])),
};
await mkdir('app/assets/thumbs/blocks', { recursive: true });
let small = 0;
for (const [name, data] of Object.entries(files)) {
  await writeFile(`app/assets/${name}`, data);
  if (name.startsWith('thumbs')) small += data.length;
  else console.log(name.padEnd(24), `${(data.length / 1024).toFixed(0)} KB`);
}
console.log(`${blocks.length} iconos`.padEnd(24), `${(small / 1024).toFixed(0)} KB`);
console.log(houses.map(h => `${h.label}: ${h.blocks.length / 5} bloques, ${h.furniture.length} muebles`).join('\n'));
