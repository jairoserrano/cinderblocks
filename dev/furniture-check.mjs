// Revisión de muebles con Vite en 5184. node dev/furniture-check.mjs            -> comprobaciones de lógica
//                                       node dev/furniture-check.mjs shots [filtro] -> capturas en dev/shots/furniture-*.png
import { chromium } from 'playwright';
const URL = 'http://localhost:5184/dev/furniture.html?';
const V = {
  sala: 'cat=sala&cols=3', 'sala-on': 'cat=sala&cols=3&on=1', dorm: 'cat=dormitorio&cols=5', 'dorm-on': 'cat=dormitorio&cols=5&on=1', cocina: 'cat=cocina&cols=4&dx=2.6', 'cocina-on': 'cat=cocina&cols=4&dx=2.6&on=1',
  bano: 'cat=bano&cols=5&dx=2.4&on=1', deco: 'cat=deco&cols=5&dx=2.4', 'deco-on': 'cat=deco&cols=5&dx=2.4&on=1', exterior: 'cat=exterior&cols=3',
  seated: 'seated=1&ids=sofa,armchair,chair,toilet,garden_bench,swing,mushroom_stool,bed_single,bed_double,bunk_bed,cloud_bed,bathtub&cols=6&dx=2.7&angle=35',
  sit1: 'seated=1&ids=sofa,armchair,chair,toilet&cols=4&dx=2&angle=62&pitch=10&hud=0&at=0,.7,0', sit2: 'seated=1&ids=garden_bench,swing,mushroom_stool&cols=3&dx=2.4&angle=62&pitch=10&hud=0&at=0,.8,0',
  lie1: 'seated=1&ids=bed_single,bed_double,bunk_bed&cols=3&dx=3&angle=50&pitch=16&hud=0&at=0,.7,0', lie2: 'zoom=1.5&seated=1&ids=cloud_bed,bathtub&cols=2&dx=3&angle=40&pitch=30&hud=0&at=0,.4,0',
  near1: 'zoom=1.5&ids=fireplace,stove,fish_tank&on=1&cols=3&dx=2.2&hud=0&pitch=16&noavatar=1&angle=12&at=0,.8,0', near2: 'ids=computer,shell_lamp,crystal_ball,mushroom_stool,star_trophy,teddy&on=1&cols=6&dx=.8&hud=0&pitch=16&noavatar=1&angle=12&at=0,.4,0',
  near3: 'zoom=1.4&ids=tv,fridge,shower&on=1&cols=3&dx=2.2&hud=0&pitch=12&noavatar=1&angle=12&at=0,1,0', near4: 'ids=dog_house,mailbox,flower_pot,plant,cake,fruit_bowl&cols=6&dx=1&hud=0&pitch=16&noavatar=1&angle=12&at=0,.5,0',
  boxes: 'boxes=1&cols=10&dx=2.8&hud=0&noavatar=1', back: 'cols=10&dx=2.6&angle=180&rot=0&noavatar=1', rot: 'ids=sofa,wardrobe,door,bed_single,swing,desk&rot=1&on=1&cols=3&boxes=1',
  ghost: 'ghost=1&ids=sofa,tv,fridge,fish_tank,door,bed_double&cols=6', room: 'room=1&on=1&angle=20&pitch=14&fov=50&zoom=1.4', stress: 'stress=250&pitch=35',
};
const b = await chromium.launch({ channel: 'chrome', args: ['--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist'] });
const open = async (k, u) => {
  const p = await b.newPage({ viewport: { width: 1500, height: 850 } });
  p.on('console', m => /error|warn/i.test(m.type()) && !/favicon|404/.test(m.text()) && console.log(k, m.text().slice(0, 600)));
  p.on('pageerror', e => console.log(k, 'PAGEERROR', e.message));
  await p.goto(URL + u);
  await p.waitForFunction(() => window.frames > 5 || window.stats, null, { timeout: 45000 });
  return p;
};
let bad = 0;
if (process.argv[2] === 'shots') {
  const only = process.argv[3]?.split(',');
  await Promise.all(Object.entries(V).filter(([k]) => !only || only.includes(k)).map(async ([k, u]) => {
    const p = await open(k, u);
    await p.waitForTimeout(k === 'stress' ? 3000 : 300);
    await p.screenshot({ path: `dev/shots/furniture-${k}.png` });
    console.log(k, JSON.stringify(await p.evaluate(() => window.stats)), k === 'stress' ? await p.locator('#i').textContent() : '');
    await p.close();
  }));
} else {
  const p = await open('logic', 'ids=sofa&t=0');
  const res = await p.evaluate(() => {
    const { Furniture, THREE, FURNITURE, GRID, MAX_FURNITURE } = window, V = (x, y, z) => new THREE.Vector3(x, y, z), out = [];
    const ok = (name, c, extra) => out.push([name, !!c, extra === undefined ? '' : JSON.stringify(extra)]);
    const mk = () => new Furniture(), it = (id, x = 0, y = 0, z = 0, rot = 0, on = false) => ({ id, x, y, z, rot, color: '#ff0000', on });
    const near = (a, b, e = 0.02) => Math.abs(a - b) < e;
    let f = mk();
    ok('catálogo completo', FURNITURE.every(d => { const q = f.add(it(d.id, 0, 0, 0)); return q && f.remove(q.uid); }) && f.items.size === 0);
    // modelos dentro de su tamaño y de su huella girada
    const over = [];
    for (const d of FURNITURE) for (const rot of [0, 1, 2, 3]) {
      const q = f.add(it(d.id, 10, 2, -5, rot)), g = f.object.children.find(o => o.name === d.id); g.updateMatrixWorld(true);
      const bx = new THREE.Box3(); g.traverse(o => { if (o.isMesh && o.visible) bx.union(new THREE.Box3().setFromBufferAttribute(o.geometry.attributes.position).applyMatrix4(o.matrixWorld)); });
      const odd = rot % 2, w = d.size[odd ? 2 : 0] / 2 + 0.05, h = d.size[1] + 0.03, z = d.size[odd ? 0 : 2] / 2 + 0.05;
      if (bx.min.x < 10 - w || bx.max.x > 10 + w || bx.min.y < 1.98 || bx.max.y > 2 + h || bx.min.z < -5 - z || bx.max.z > -5 + z) over.push(d.id + rot);
      const cs = []; f.collectColliders(V(-99, -9, -99), V(99, 99, 99), cs);
      for (const c of cs) if (c.min.x < 10 - w || c.max.x > 10 + w || c.min.z < -5 - z || c.max.z > -5 + z || c.max.y > 2 + h || c.min.x >= c.max.x || c.min.z >= c.max.z) over.push('col ' + d.id + rot);
      if (!!d.soft !== (cs.length === 0)) over.push('soft ' + d.id);
      f.remove(q.uid);
    }
    ok('modelos y cajas dentro del tamaño en los 4 giros', !over.length, over);
    const none = f.toggle(999) === false && f.seat(999) === null && f.remove(999) === null;
    ok('uid inexistente no rompe', none);
    // fits
    f.add(it('sofa'));
    ok('sofá sobre sofá no', !f.fits(it('sofa', 0.5)));
    ok('sofá pegado sí', f.fits(it('sofa', 2)) && f.fits(it('sofa', 0, 0, 1)));
    ok('giro: ocupa 1×2', f.fits(it('sofa', 1.5, 0, 0, 1)) && !f.fits(it('sofa', 1, 0, 0, 1)));
    ok('alfombra bajo sofá sí', f.fits(it('rug_round')));
    f.add(it('rug_round'));
    ok('alfombra sobre alfombra no', !f.fits(it('rug_rect', 0.5)));
    ok('muebles sobre alfombra sí', f.fits(it('coffee_table', 0, 0, 1)));
    ok('oso en el asiento sí', f.fits(it('teddy', 0, 0.48, 0.1)));
    ok('oso dentro del sofá no', !f.fits(it('teddy', 0, 0.2, 0)));
    ok('cuadro sobre el sofá sí, detrás no', f.fits(it('painting', 0, 1, -0.25)) && !f.fits(it('painting', 0, 0.3, -0.25)));
    f.add(it('table', 5));
    ok('topAt mesa 0.8', near(f.topAt(5, 0.8, 0), 0.8) && near(f.topAt(5.9, 3, 0.4), 0.8));
    ok('topAt fuera/abajo null', f.topAt(5, 0.3, 0) === null && f.topAt(7, 3, 0) === null);
    ok('topAt mesa girada', (() => { const t = f.add(it('table', 9, 0, 0, 1)); const a = near(f.topAt(9, 1, 0.9), 0.8) && f.topAt(9.9, 1, 0) === null; f.remove(t.uid); return a; })());
    ok('pastel en la mesa sí', f.fits(it('cake', 5, 0.8, 0)));
    const cake = f.add(it('cake', 5, 0.8, 0));
    ok('dos pasteles juntos no; al lado sí', !f.fits(it('cake', 5.25, 0.8, 0)) && f.fits(it('cake', 5.5, 0.8, 0)));
    ok('sofá sobre la mesa no', !f.fits(it('sofa', 5, 0.8, 0)));
    ok('onTopOf', f.onTopOf([...f.items.values()].find(q => q.id === 'table').uid).join() === String(cake.uid));
    ok('límites de cuadrícula', !f.fits(it('sofa', GRID.x1)) && f.add(it('sofa', GRID.x1 - 0.5)) === null && f.add(it('sofa', NaN)) === null && f.add({ ...it('sofa'), rot: 7 }) === null && f.add(it('nada')) === null);
    // rayo
    let h = f.raycast(V(5, 5, 0.3), V(0, -1, 0), 10);
    ok('rayo a la mesa', h && near(h.distance, 4.2) && h.normal.y === 1, h);
    h = f.raycast(V(0, 0.7, -5), V(0, 0, 1), 10);
    ok('rayo a la espalda del sofá', h && near(h.distance, 4.5) && h.normal.z === -1, h);
    ok('rayo corto o al vacío', f.raycast(V(0, 0.7, -5), V(0, 0, 1), 3) === null && f.raycast(V(0, 9, 0), V(0, 1, 0), 50) === null);
    // puerta: jugador de 0.7 pasa con la puerta abierta
    for (const rot of [0, 1, 2, 3]) {
      f = mk();
      const d = f.add(it('door', 0, 0, 0, rot)), side = rot % 2, cs = [], lo = side ? V(-1, 0.01, -0.35) : V(-0.35, 0.01, -1), hi = side ? V(1, 1.8, 0.35) : V(0.35, 1.8, 1);
      f.collectColliders(lo, hi, cs); const closed = cs.length;
      f.update(0.016, side ? V(rot === 1 ? 2 : -2, 0, 0) : V(0, 0, rot === 0 ? 2 : -2));
      const st = f.toggle(d.uid); cs.length = 0; f.collectColliders(lo, hi, cs);
      const pass = cs.length === 0;
      for (let i = 0; i < 200; i++) f.update(0.02, V(side ? (rot === 1 ? 2 : -2) : 0, 0, side ? 0 : rot === 0 ? 2 : -2));
      const g = f.object.children.find(o => o.name === 'door'); g.updateMatrixWorld(true);
      const bx = new THREE.Box3(), M = new THREE.Matrix4();
      const leaf = g.children.filter(o => o.position.x !== 0); leaf.forEach(o => bx.union(new THREE.Box3().setFromBufferAttribute(o.geometry.attributes.position).applyMatrix4(M.multiplyMatrices(g.matrixWorld, o.matrix))));
      const c = bx.getCenter(V(0, 0, 0)), front = side ? c.x * (rot === 1 ? 1 : -1) : c.z * (rot === 0 ? 1 : -1);
      const lat = side ? [bx.min.z, bx.max.z] : [bx.min.x, bx.max.x], clear = lat[1] < -0.28 || lat[0] > 0.28;
      const hit = f.raycast(side ? V(c.x, 1, 3) : V(3, 1, c.z), side ? V(0, 0, -1) : V(-1, 0, 0), 9);
      ok(`puerta rot ${rot}: bloquea, abre lejos del jugador, deja paso, se puede señalar`, closed === 1 && st && pass && front < 0 && clear && hit?.uid === d.uid, { front, lat, closed });
      ok(`puerta rot ${rot}: cierra`, f.toggle(d.uid) === false && (cs.length = 0, f.collectColliders(lo, hi, cs), cs.length === 1));
    }
    // asientos: dirección y altura
    f = mk();
    const badSeats = [];
    for (const d of FURNITURE) for (const rot of [0, 1, 2, 3]) {
      const q = f.add(it(d.id, 3, 1, 4, rot)), s = f.seat(q.uid), want = d.action === 'sit' || d.action === 'lie';
      if (!!s !== want) badSeats.push(d.id);
      if (s) {
        const y = s.position.y + (s.pose === 'sit' ? 0.5 : 0) - 1;
        if (s.pose !== d.action || !near(s.yaw, rot * Math.PI / 2, 1e-6) || y < 0.25 || y > 0.6 || Math.hypot(s.position.x - 3, s.position.z - 4) > 0.5) badSeats.push(d.id + rot);
      }
      f.remove(q.uid);
    }
    ok('asientos', !badSeats.length, badSeats);
    const sofa = f.add(it('sofa', 0, 0, 0, 1)); f.update(1, V(1, 0, 0.5)); let s = f.seat(sofa.uid);
    ok('sofá girado: puesto cercano', s.position.z > 0.3 && s.position.x > 0, s.position);
    const sw = f.add(it('swing', 6)); let lo = 9, hi = -9;
    for (let i = 0; i < 600; i++) { f.update(1 / 60, V(6, 0, 1)); s = f.seat(sw.uid); lo = Math.min(lo, s.position.z); hi = Math.max(hi, s.position.z); }
    ok('columpio se mece', hi > 0.4 && lo < -0.4, [lo, hi]);
    // guardar y cargar
    f = mk();
    FURNITURE.forEach((d, i) => f.add(it(d.id, i * 2 - 50, 0, 0, i % 4, i % 2 === 0)));
    const js = JSON.stringify(f.serialize()), g = mk(); g.load(JSON.parse(js));
    ok('ida y vuelta', JSON.stringify(g.serialize()) === js && g.items.size === 50, js.length + ' bytes');
    const junk = [null, undefined, 5, 'x', {}, [], [null], [[]], [['sofa']], [['sofa', 'a', 0, 0, 0]], [['__proto__', 0, 0, 0, 0, '#ffffff', 1]], [['sofa', 1e9, 0, 0, 0, '#ffffff', 0]], [['sofa', 0, 0, 0, 1.5, '#ffffff', 0]], [['sofa', Infinity, 0, 0, 0]]];
    ok('basura → vacío', junk.every(j => { g.load(j); return g.items.size === 0; }));
    g.load([['sofa', 0, 0, 0, 0, 'url(x)', 'si'], ['tv', 4, 0, 0, 2, '#ABCDEF', 1], 7]);
    ok('color inválido → por defecto', g.items.size === 2 && [...g.items.values()][0].color === '#ff6fb5' && [...g.items.values()][1].color === '#abcdef' && [...g.items.values()][1].on === true);
    g.load(Array.from({ length: 900 }, (_, i) => ['cake', i % 60, i / 100, 0, 0, '#ffffff', 0]));
    ok('límite MAX_FURNITURE', g.items.size === MAX_FURNITURE && g.add(it('cake')) === null);
    g.load(null);
    const lightsBefore = g.object.children.filter(o => o.isLight).length;
    ok('todo liberado', g.mats.size === 0 && g.object.children.length === lightsBefore, g.mats.size);
    // luces: constantes y para las más cercanas
    for (let i = 0; i < 20; i++) g.add(it('floor_lamp', i * 2 - 20, 0, 0, 0, true));
    for (let i = 0; i < 300; i++) g.update(1 / 60, V(0, 0, 0));
    const L = g.object.children.filter(o => o.isLight), lit = L.filter(l => l.intensity > 1);
    ok('5 luces, a las lámparas cercanas', L.length === 5 && lit.length === 5 && lit.every(l => Math.abs(l.position.x) <= 5), lit.map(l => l.position.x));
    for (let i = 0; i < 300; i++) g.update(1 / 60, V(18, 0, 0));
    ok('las luces siguen al jugador', L.filter(l => l.intensity > 1).every(l => l.position.x >= 8), L.map(l => l.position.x));
    const re = f.add({ ...it('teddy', 0, 0, 9), uid: 777 }); ok('uid explícito', re.uid === 777 && f.add(it('teddy', 0, 0, 11)).uid === 778);
    const gh = f.createGhost('sofa', '#00ff00'); gh.setValid(false); gh.dispose(); ok('fantasma', gh.object.children.length > 0);
    return out;
  });
  for (const [n, c, x] of res) { if (!c) bad++; console.log(c ? 'ok  ' : 'FALLA', n, c ? '' : x); }
  console.log(bad ? `${bad} fallos` : `todo bien (${res.length})`);
}
await b.close();
process.exit(bad ? 1 : 0);
