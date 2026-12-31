// Genera los datos y la malla de la isla para app/. Uso, desde la raíz: node tools/content/world.mjs
import { writeFile } from 'node:fs/promises';
import { fromDataUrl, openPage } from './page.mjs';

const { page, close } = await openPage('tools/content/world.ts');
const [island, mesh] = [await page.evaluate(() => content.island()), await page.evaluate(() => content.meshes())];
await close();
const files = {
  'world/island.json': JSON.stringify(island),
  'models/terrain.glb': Buffer.from(mesh.glb, 'base64'),
  'textures/ground.jpg': fromDataUrl(mesh.ground),
  'textures/shore.png': fromDataUrl(mesh.shore),
  'textures/signs.png': fromDataUrl(mesh.signs),
};
for (const [name, data] of Object.entries(files)) {
  await writeFile(`app/assets/${name}`, data);
  console.log(name.padEnd(26), `${(data.length / 1024).toFixed(0)} KB`);
}
