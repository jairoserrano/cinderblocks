// Capturas de la historia. Uso: node dev/story-shots.mjs [filtro,...] (con Vite en 5182)
import { chromium } from 'playwright';
const V = { shadow: 'cam=-88.5,1.6,3.4&at=-88.3,0.2,0.4&pose=sit&t=1', sit: 'pose=sit&t=2', sitside: 'pose=sit&t=2&side=1', lie: 'pose=lie&t=3', lieside: 'pose=lie&t=3&side=1', undo: 'pose=lie&undo=1&t=2.2', party: 'party=1&lights=6&cam=-84,4.5,-4&at=-66,2,-1.5&player=-74,0,-2&t=1.6', partyfar: 'party=1&lights=6&cam=-50,10,-24&at=-78,6,-1&player=-74,0,-2&t=2.2',
  arch0: 'cam=-4,3.5,-1&at=0,3.6,14', arch3: 'cam=-4,3.5,-1&at=0,3.6,14&lights=3', arch7: 'cam=-4,3.5,-1&at=0,3.6,14&lights=7', creator: 'cam=1.5,1.45,-15&at=1.5,1.1,-9&player=1.5,0,-9' };
for (const id of ['lia', 'tomas', 'coral', 'musgo', 'ambar', 'nube', 'pixel']) V['npc-' + id] = 'npc=' + id;
for (let i = 0; i < 5; i++) for (const k of [0, 1]) V[`intro${i + 1}-${k ? 'fin' : 'inicio'}`] = `shot=${i}&k=${k}`;
const only = process.argv[2]?.split(',');
const b = await chromium.launch({ channel: 'chrome', args: ['--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist'] });
const todo = Object.entries(V).filter(([k]) => !only || only.some(o => k.startsWith(o)));
await Promise.all([0, 1, 2, 3].map(async () => {
  for (let e; (e = todo.shift());) {
    const [k, u] = e, p = await b.newPage({ viewport: { width: 1280, height: 720 } });
    p.on('console', m => /error|warn/i.test(m.type()) && !/404/.test(m.text()) && console.log(k, m.text().slice(0, 300)));
    p.on('pageerror', x => console.log(k, 'PAGEERROR', x.message));
    await p.goto(`http://localhost:5182/dev/story.html?hud=0&${u}`);
    await p.waitForFunction(() => window.frames.length === undefined && window.frames > 8, null, { timeout: 30000 }).catch(() => console.log(k, 'sin frames'));
    await p.screenshot({ path: `dev/shots/story-${k}.png` });
    console.log(k, await p.evaluate(() => window.calls));
    await p.close();
  }
}));
await b.close();
