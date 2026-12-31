// Capturas del mundo. Uso: node dev/world-shots.mjs [filtro] (con Vite en 5182)
import { chromium } from 'playwright';
const V = {
  overview: 'cam=70,62,-92&at=2,-4,4', overview2: 'cam=-85,48,70&at=0,0,8', spawn: 'cam=0,3.4,-15.2&at=0,1.5,-9.5&player=0,0,-9.5', plaza: 'cam=-13,4,-13&at=0,2,2&player=-6,0,-7',
  showcase: 'cam=1.5,1.45,-15&at=1.5,1.1,-9&player=1.5,0,-9', village: 'cam=-20,3.2,-3&at=-40,2.2,-2&player=-26,0.35,-2', village2: 'cam=-34,3,4&at=-36,2.6,-12&player=-34,.35,-3',
  forest: 'cam=26,3,-9&at=42,1.6,-6&player=33,0,-7', beach: 'cam=2,2.6,-28&at=-6,-1,-52&player=-2,-.7,-36', beach2: 'cam=26,3,-32&at=-4,-1,-46&player=14,-.7,-37', hill: 'cam=0,3.4,13&at=-2,5,40&player=0,0,20',
  lookout: 'cam=-6,12.4,51&at=6,2,0&player=-6,8.4,47.2', tower: 'cam=21,4,22&at=38,10,36&player=27,0,29.5', course: 'cam=24,16,25&at=40,12,36&player=32,7,35.3', top: 'cam=33,29,28&at=41,25.5,37&player=38,25.6,33.4',
  colliders: 'cam=-8,20,-26&at=2,0,14&colliders=1', colliders2: 'cam=-20,16,-20&at=-40,1,-1&colliders=1', colliders3: 'cam=20,24,18&at=39,12,36&colliders=1',
};
Object.assign(V, {
  plotair: 'cam=-60,42,-48&at=-86,0,-2', plotfar: 'cam=60,55,-80&at=-30,-4,0', plotentry: 'cam=-61,2.6,-2&at=-86,1,-2&player=-66,0,-2', plotin: 'cam=-98,3,10&at=-70,1,-3&player=-92,0,6',
  bridge: 'cam=-46,3,-2.4&at=-60,0.8,-2&player=-51,0,-2', bridgeside: 'cam=-60,3.5,-16&at=-62,-0.5,0', plotwest: 'cam=-128,12,30&at=-88,0,-2',
});
for (const k in V) V[k] += '&tm=neutral&exp=0.85';
const only = process.argv[2]?.split(',');
const b = await chromium.launch({ channel: 'chrome', args: ['--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist'] });
await Promise.all(Object.entries(V).filter(([k]) => !only || only.includes(k)).map(async ([k, u]) => {
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  p.on('console', m => /error|warn/i.test(m.type()) && console.log(k, m.text().slice(0, 300)));
  p.on('pageerror', e => console.log(k, 'PAGEERROR', e.message));
  await p.goto(`http://localhost:5182/dev/world.html?hud=0&${u}`);
  await p.waitForFunction(() => window.frames > 5 || window.frames?.valueOf?.() > 5 || (window.stats && true), null, { timeout: 45000 });
  await p.waitForTimeout(300);
  await p.screenshot({ path: `dev/shots/world-${k}.png` });
  console.log(k, JSON.stringify(await p.evaluate(() => window.stats)));
  await p.close();
}));
await b.close();
