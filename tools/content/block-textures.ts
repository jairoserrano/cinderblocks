// Texturas originales de los bloques, pintadas en canvas y reunidas en un atlas con bordes extendidos (sin sangrado entre mosaicos).
// Bloque nuevo: su línea en app/packages/core/lib/catalog/blocks.dart y su pintor en PAINTERS (y en FACES si sus caras son distintas).

type Ctx = CanvasRenderingContext2D;
type Rnd = () => number;
type Painter = (g: Ctx, r: Rnd) => void;

/** Los pintores trabajan en 64×64 unidades; cada mosaico se guarda a 128 px con 16 px de margen. */
const U = 64, TILE = 128, PAD = 16, CELL = TILE + PAD * 2, COLS = 8;

const rng = (seed: number): Rnd => () => {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const fill = (g: Ctx, c: string | CanvasGradient, x = 0, y = 0, w = U, h = U) => { g.fillStyle = c; g.fillRect(x, y, w, h); };
const poly = (g: Ctx, c: string, p: number[]) => {
  g.fillStyle = c;
  g.beginPath();
  for (let i = 0; i < p.length; i += 2) g.lineTo(p[i], p[i + 1]);
  g.closePath();
  g.fill();
};
const round = (g: Ctx, c: string | CanvasGradient, x: number, y: number, w: number, h: number, r: number) => {
  g.fillStyle = c;
  g.beginPath();
  g.roundRect(x, y, w, h, r);
  g.fill();
};
const dot = (g: Ctx, c: string, x: number, y: number, rx: number, ry = rx, a = 0) => {
  g.fillStyle = c;
  g.beginPath();
  g.ellipse(x, y, rx, ry, a, 0, Math.PI * 2);
  g.fill();
};
const grad = (g: Ctx, stops: string[], x0 = 0, y0 = 0, x1 = 0, y1 = U) => {
  const q = g.createLinearGradient(x0, y0, x1, y1);
  stops.forEach((c, i) => q.addColorStop(i / (stops.length - 1), c));
  return q;
};
/** Borde biselado: luz arriba e izquierda, sombra abajo y derecha. */
function bevel(g: Ctx, x = 0, y = 0, w = U, h = U, k = 1, s = 2.6) {
  const X = x + w, Y = y + h;
  poly(g, `rgba(255,255,255,${0.42 * k})`, [x, y, X, y, X - s, y + s, x + s, y + s]);
  poly(g, `rgba(255,255,255,${0.2 * k})`, [x, y, x + s, y + s, x + s, Y - s, x, Y]);
  poly(g, `rgba(45,25,80,${0.2 * k})`, [x, Y, x + s, Y - s, X - s, Y - s, X, Y]);
  poly(g, `rgba(45,25,80,${0.11 * k})`, [X, y, X, Y, X - s, Y - s, X - s, y + s]);
}
const blobs = (g: Ctx, r: Rnd, cs: string[], n: number, a: number, b: number) => {
  for (let i = 0; i < n; i++) dot(g, cs[i % cs.length], 6 + r() * 52, 6 + r() * 52, a + r() * (b - a), (a + r() * (b - a)) * 0.7, r() * 3);
};

const DIRT = '#c58e66', GRASS = '#7fd44f';
const dirt: Painter = (g, r) => {
  fill(g, DIRT);
  blobs(g, r, ['#b57f57', '#d4a17a'], 9, 3, 7);
  blobs(g, r, ['#e6bd97', '#a26f4b'], 7, 1.2, 2.4);
};
const planks = (base: string, dark: string, light: string): Painter => (g, r) => {
  for (let i = 0; i < 4; i++) {
    const y = i * 16;
    fill(g, base, 0, y, U, 16);
    fill(g, i % 2 ? dark : light, 0, y, U, 16);
    g.lineWidth = 1;
    g.lineCap = 'round';
    for (let k = 0; k < 4; k++) {
      const yy = y + 4 + k * 3 + r(), x = r() * 34;
      g.strokeStyle = k % 2 ? 'rgba(90,40,20,.16)' : 'rgba(255,255,255,.16)';
      g.beginPath();
      g.moveTo(x + 3, yy);
      g.bezierCurveTo(x + 10, yy - 1.2, x + 16, yy + 1.2, x + 24, yy);
      g.stroke();
    }
    bevel(g, 0, y, U, 16, 0.7, 1.7);
    const s = i % 2 ? 18 : 46;
    fill(g, 'rgba(90,40,20,.24)', s, y, 1.4, 16);
    dot(g, 'rgba(90,40,20,.35)', s + 5.4, y + 8, 1.3);
  }
};
const roof = (base: string, dark: string, light: string): Painter => g => {
  fill(g, dark);
  // Dos hileras de tejas grandes y redondeadas; cada mitad del mosaico sirve sola en las escaleras.
  for (const row of [1, 0]) {
    const y = row * 32, w = U / 3;
    for (let i = -1; i < 4; i++) {
      const x = i * w + (row ? w / 2 : 0);
      round(g, 'rgba(60,15,80,.25)', x + 0.4, y - 14, w - 0.8, 46, 10);
      round(g, grad(g, [base, base, light], 0, y, 0, y + 30), x + 0.9, y - 14, w - 1.8, 43.4, 9.6);
      g.strokeStyle = 'rgba(255,255,255,.4)';
      g.lineWidth = 1.7;
      g.lineCap = 'round';
      g.beginPath();
      g.arc(x + w / 2, y + 19.5, 7, 0.65, Math.PI - 0.65);
      g.stroke();
    }
  }
  // Cada hilera arranca en la sombra de la anterior.
  for (const y of [0, 32]) fill(g, grad(g, ['rgba(70,15,90,.26)', 'rgba(70,15,90,0)'], 0, y, 0, y + 8), 0, y, U, 8);
};
const stone: Painter = (g, r) => {
  fill(g, '#cdd0df');
  for (let i = 0; i < 9; i++) dot(g, i % 2 ? '#d5d8e4' : '#c6cadb', 8 + (i % 3) * 24 + r() * 6 - 3, 8 + Math.floor(i / 3) * 24 + r() * 6 - 3, 9 + r() * 4, 7 + r() * 3, r() * 3);
  blobs(g, r, ['#e4e6ef', '#b4b8cd'], 12, 1, 2.3);
};
const sand: Painter = (g, r) => {
  fill(g, '#f7dfa0');
  g.lineWidth = 2;
  for (let i = 0; i < 5; i++) {
    const y = 8 + i * 12;
    g.strokeStyle = i % 2 ? 'rgba(226,184,112,.55)' : 'rgba(255,246,214,.75)';
    g.beginPath();
    g.moveTo(3, y);
    g.bezierCurveTo(20, y - 6, 40, y + 6, 61, y);
    g.stroke();
  }
  blobs(g, r, ['#e4bd79', '#fff6da', '#f0c8a0'], 16, 0.7, 1.5);
};
const bark: Painter = (g, r) => {
  fill(g, '#b27a4c');
  for (let i = 0; i < 6; i++) {
    const x = i * 10.67;
    round(g, i % 2 ? '#c08a59' : '#ab7346', x + 0.6, -4, 9.4, 72, 4);
    round(g, 'rgba(255,220,170,.2)', x + 2, 3 + r() * 14, 1.8, 16 + r() * 24, 1);
    round(g, 'rgba(80,35,20,.2)', x + 6, 6 + r() * 30, 1.6, 10 + r() * 14, 1);
  }
  dot(g, '#935d38', 38, 38, 6.4, 8);
  dot(g, '#cf9a68', 38, 38, 4.2, 5.6);
  dot(g, '#a36c42', 38, 38, 2, 2.8);
};
const rings: Painter = g => {
  fill(g, '#a96f43');
  round(g, '#f0ca95', 5, 5, 54, 54, 15);
  g.lineWidth = 2;
  for (let i = 0; i < 4; i++) {
    g.strokeStyle = i % 2 ? '#d59f66' : '#c88f58';
    g.beginPath();
    g.roundRect(10 + i * 5.5, 10 + i * 5.4, 44 - i * 11, 44 - i * 11, 13 - i * 2.6);
    g.stroke();
  }
  dot(g, '#b97d49', 32, 32, 3);
};
const leaves: Painter = (g, r) => {
  fill(g, '#55bd50');
  const cs = ['#4bb14a', '#66cc58', '#7bd863', '#93e574'];
  for (let i = 0; i < 26; i++) {
    const a = r() * 6.3, x = 7 + r() * 50, y = 7 + r() * 50;
    dot(g, 'rgba(20,100,70,.2)', x + 0.8, y + 1.8, 8.4, 5.2, a);
    dot(g, cs[Math.floor(i / 7)], x, y, 8.4, 5, a);
    dot(g, 'rgba(255,255,255,.16)', x - 1, y - 1.2, 4.6, 1.6, a);
  }
  for (const [x, y] of [[17, 21], [45, 43]]) {
    for (let k = 0; k < 5; k++) dot(g, '#ffa3d3', x + Math.cos(k * 1.257) * 3.4, y + Math.sin(k * 1.257) * 3.4, 2.7);
    dot(g, '#ffdf6b', x, y, 2.2);
  }
};
const snow: Painter = (g, r) => {
  fill(g, grad(g, ['#ffffff', '#eaf4ff']));
  blobs(g, r, ['rgba(196,220,250,.5)', '#ffffff'], 12, 4, 9);
  g.strokeStyle = '#bcd9f7';
  g.lineWidth = 1.2;
  for (const [x, y, s] of [[16, 18, 4], [46, 34, 5], [22, 50, 3.4]]) for (let k = 0; k < 3; k++) {
    const c = Math.cos(k * 1.047) * s, q = Math.sin(k * 1.047) * s;
    g.beginPath(); g.moveTo(x - c, y - q); g.lineTo(x + c, y + q); g.stroke();
  }
};
const brick: Painter = (g, r) => {
  fill(g, '#f0dccb');
  const cs = ['#e2705a', '#d9614f', '#ec7f66', '#dd6a58'];
  for (let row = 0; row < 4; row++) for (let i = -1; i < 2; i++) {
    const x = i * 32 + (row % 2 ? 16 : 0), y = row * 16, w = 32;
    g.save();
    g.beginPath(); g.rect(0, 0, U, U); g.clip();
    round(g, cs[(row * 2 + (i + 2) % 2 + (row % 2)) % 4], x + 1.2, y + 1.2, w - 2.4, 13.6, 2.6);
    round(g, 'rgba(255,255,255,.28)', x + 3, y + 2.4, w - 6, 2, 1);
    round(g, 'rgba(80,10,40,.16)', x + 3, y + 12, w - 6, 2, 1);
    for (let k = 0; k < 3; k++) dot(g, 'rgba(120,30,30,.18)', x + 5 + r() * 22, y + 5 + r() * 6, 1.1);
    g.restore();
  }
};
const cobble: Painter = (g, r) => {
  fill(g, '#8489a3');
  const st = [[2, 2, 19, 17], [23, 2, 22, 14], [47, 2, 15, 20], [2, 21, 14, 21], [18, 21, 25, 19], [45, 24, 17, 17], [2, 44, 22, 18], [26, 42, 17, 20], [45, 43, 17, 19]];
  const cs = ['#bcc1d1', '#aeb4c8', '#c9c6d8', '#b3bdd0'];
  st.forEach(([x, y, w, h], i) => {
    round(g, cs[i % 4], x, y, w, h, 6);
    round(g, 'rgba(255,255,255,.4)', x + 3, y + 1.8, w - 7, 2.4, 1.2);
    round(g, 'rgba(60,55,100,.18)', x + 3, y + h - 4, w - 6, 2.6, 1.3);
    dot(g, 'rgba(110,112,140,.4)', x + 5 + r() * (w - 10), y + h / 2, 1.2);
  });
};
const marble: Painter = g => {
  fill(g, grad(g, ['#ffffff', '#f1eef8'], 0, 0, U, U));
  g.lineCap = 'round';
  for (const [c, w, p] of [['rgba(186,176,214,.55)', 2.2, [4, 48, 20, 30, 34, 44, 60, 14]], ['rgba(205,196,228,.6)', 1.3, [8, 14, 22, 22, 28, 8, 46, 6]], ['rgba(230,190,215,.6)', 1.2, [26, 60, 38, 48, 46, 56, 60, 40]]] as [string, number, number[]][]) {
    g.strokeStyle = c; g.lineWidth = w;
    g.beginPath(); g.moveTo(p[0], p[1]); g.bezierCurveTo(p[2], p[3], p[4], p[5], p[6], p[7]); g.stroke();
  }
};
const tiles: Painter = g => {
  fill(g, '#cdd6ea');
  for (let i = 0; i < 4; i++) {
    const x = (i % 2) * 32, y = (i >> 1) * 32, alt = i === 1 || i === 2;
    round(g, alt ? '#bfeae6' : '#fdfcff', x + 1, y + 1, 30, 30, 3);
    poly(g, alt ? '#8fd9d3' : '#e6e3f4', [x + 16, y + 8, x + 24, y + 16, x + 16, y + 24, x + 8, y + 16]);
    bevel(g, x + 1, y + 1, 30, 30, 0.6, 1.6);
  }
};
const glass: Painter = g => {
  fill(g, 'rgba(190,235,255,.2)');
  poly(g, 'rgba(255,255,255,.38)', [10, 34, 34, 10, 42, 10, 10, 42]);
  poly(g, 'rgba(255,255,255,.24)', [28, 54, 54, 28, 54, 33, 33, 54]);
  g.strokeStyle = '#f4fbff'; g.lineWidth = 5; g.strokeRect(2.5, 2.5, 59, 59);
  g.strokeStyle = 'rgba(120,175,215,.65)'; g.lineWidth = 1.2; g.strokeRect(5.4, 5.4, 53.2, 53.2);
};
const ice: Painter = g => {
  fill(g, grad(g, ['rgba(176,232,255,.78)', 'rgba(110,196,248,.78)'], 0, 0, U, U));
  poly(g, 'rgba(255,255,255,.5)', [8, 26, 26, 8, 36, 8, 8, 36]);
  poly(g, 'rgba(255,255,255,.32)', [30, 56, 56, 30, 56, 38, 38, 56]);
  g.strokeStyle = 'rgba(255,255,255,.7)'; g.lineWidth = 1.2;
  g.beginPath(); g.moveTo(38, 14); g.lineTo(45, 24); g.lineTo(55, 20); g.moveTo(45, 24); g.lineTo(43, 34); g.stroke();
  for (const [x, y, s] of [[18, 48, 2], [25, 42, 1.3], [14, 40, 1]]) dot(g, 'rgba(255,255,255,.75)', x, y, s);
};
const paint = (c: string): Painter => g => {
  fill(g, c);
  fill(g, grad(g, ['rgba(255,255,255,.12)', 'rgba(255,255,255,0)', 'rgba(50,20,90,.07)']));
  // Panel interior suave: aspecto de pieza de juguete.
  g.strokeStyle = 'rgba(255,255,255,.16)'; g.lineWidth = 1.6;
  g.beginPath(); g.roundRect(8, 8.8, 48, 48, 8); g.stroke();
  g.strokeStyle = 'rgba(50,20,90,.07)';
  g.beginPath(); g.roundRect(8, 7.4, 48, 48, 8); g.stroke();
};
const lamp: Painter = g => {
  fill(g, '#c98a4e');
  const q = g.createRadialGradient(32, 32, 3, 32, 32, 34);
  q.addColorStop(0, '#fffbe0'); q.addColorStop(0.55, '#ffe08a'); q.addColorStop(1, '#ffb84d');
  round(g, q, 6, 6, 52, 52, 8);
  fill(g, '#c98a4e', 30, 6, 4, 52);
  fill(g, '#c98a4e', 6, 30, 52, 4);
  round(g, '#d99c5e', 24, 24, 16, 16, 5);
  round(g, '#fffbe0', 27.5, 27.5, 9, 9, 3);
};
const star = (g: Ctx, c: string, x: number, y: number, s: number) => {
  g.fillStyle = c; g.beginPath();
  for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4, k = i % 2 ? s * 0.32 : s; g.lineTo(x + Math.cos(a) * k, y + Math.sin(a) * k); }
  g.closePath(); g.fill();
};
const crystal: Painter = (g, r) => {
  g.globalAlpha = 0.84;
  fill(g, grad(g, ['#5b3fd6', '#a34df0', '#ff6fc8', '#5fd8ff'], 0, 0, U, U));
  g.globalAlpha = 1;
  poly(g, 'rgba(255,255,255,.16)', [0, 0, 32, 20, 20, 44, 0, 64]);
  poly(g, 'rgba(255,255,255,.24)', [0, 0, 64, 0, 32, 20]);
  poly(g, 'rgba(40,10,110,.2)', [64, 0, 64, 64, 46, 40, 32, 20]);
  poly(g, 'rgba(255,255,255,.1)', [20, 44, 46, 40, 64, 64, 0, 64]);
  for (let i = 0; i < 16; i++) dot(g, 'rgba(255,255,255,.8)', 5 + r() * 54, 5 + r() * 54, 0.5 + r() * 0.6);
  star(g, '#ffffff', 18, 16, 5.5); star(g, '#fff3b8', 47, 30, 4.5); star(g, '#ffffff', 28, 52, 4);
};
const BANDS = ['#ff5c6c', '#ff9a45', '#ffd84a', '#7ddc5a', '#3fd0cf', '#4aa3ff', '#9a6bff', '#ff7cc0'];
const rainbow: Painter = g => BANDS.forEach((c, i) => { fill(g, c, 0, i * 8, U, 8.5); fill(g, 'rgba(255,255,255,.22)', 0, i * 8, U, 1.6); });
const rainbowTop: Painter = g => BANDS.forEach((c, i) => { round(g, c, i * 4, i * 4, U - i * 8, U - i * 8, i ? 9 - i * 0.8 : 0); });
const gold: Painter = g => {
  fill(g, grad(g, ['#ffe680', '#ffc92e', '#f5a81c'], 0, 0, U, U));
  round(g, 'rgba(190,110,0,.35)', 9, 9, 46, 46, 8);
  round(g, grad(g, ['#ffd84a', '#ffe98f', '#ffc22a'], 0, 0, U, U), 10, 11, 44, 43, 7);
  star(g, 'rgba(214,135,8,.5)', 32, 34, 15);
  star(g, '#fff4b8', 32, 32.5, 14);
  star(g, '#ffffff', 49, 15, 5);
};
const cloud: Painter = (g, r) => {
  fill(g, '#f3f6ff');
  for (let i = 0; i < 14; i++) {
    const x = 9 + r() * 46, y = 9 + r() * 46, s = 7 + r() * 5;
    dot(g, 'rgba(190,200,240,.35)', x, y + 1.8, s);
    dot(g, i % 5 === 0 ? '#fdeaf6' : '#ffffff', x, y, s);
  }
};
const drape = (c: string, light: string, dark: string): Painter => g => {
  const n = 5, w = U / n, len = [17, 23, 15, 25, 19];
  for (let i = 0; i < n; i++) round(g, 'rgba(60,25,20,.22)', i * w - 0.4, -10, w + 0.8, len[i] + 12.5, w / 2);
  for (let i = 0; i < n; i++) round(g, dark, i * w - 0.4, -10, w + 0.8, len[i] + 10.4, w / 2);
  fill(g, c, 0, 0, U, 12);
  for (let i = 0; i < n; i++) round(g, c, i * w - 0.4, -10, w + 0.8, len[i] + 8.4, w / 2);
  fill(g, light, 0, 0, U, 3.6);
};
const over = (...ps: Painter[]): Painter => (g, r) => ps.forEach(p => p(g, r));
const edged = (p: Painter, k = 1, s?: number) => over(p, g => bevel(g, 0, 0, U, U, k, s));
/** Dos piezas de media altura: lados de losas y todas las caras de escaleras. */
const halves = (p: Painter) => over(p, g => { bevel(g, 0, 0, U, 32); bevel(g, 0, 32, U, 32); });

const grassTop: Painter = (g, r) => {
  fill(g, GRASS);
  blobs(g, r, ['rgba(108,196,66,.6)', 'rgba(160,232,106,.55)'], 12, 5, 10);
  g.lineCap = 'round'; g.lineWidth = 1.7;
  for (let i = 0; i < 15; i++) {
    const x = 7 + r() * 50, y = 11 + r() * 46;
    g.strokeStyle = i % 2 ? '#a9ec76' : '#5fbd3f';
    g.beginPath(); g.moveTo(x - 2, y - 4); g.lineTo(x, y); g.lineTo(x + 2.4, y - 4.4); g.stroke();
  }
};
const COLORS: Record<string, string> = {
  white: '#f7f5fb', black: '#343850', red: '#fb4a5b', orange: '#ff8a3d', yellow: '#ffd23f', green: '#79d24a', cyan: '#2ed3c6', blue: '#3a97ff', purple: '#8c5bff', pink: '#ff74b9',
};
const lightWood = planks('#f6cb94', 'rgba(226,166,108,.3)', 'rgba(255,232,190,.2)');
const roofRed = roof('#ff6f5e', '#de4f4f', '#ff8d76'), roofBlue = roof('#5b9bff', '#3f74e0', '#83b8ff');
const PAINTERS: Record<string, Painter> = {
  grass_top: edged(grassTop, 0.55), grass_side: over(dirt, g => bevel(g), drape(GRASS, '#a5ea74', '#5cb53c')), dirt: edged(dirt),
  stone: edged(stone), sand: edged(sand, 0.9), log_side: edged(bark, 0.7), log_top: edged(rings, 0.6), leaves: edged(leaves, 0.6),
  snow: edged(snow, 0.8), snow_side: over(snow, g => bevel(g, 0, 0, U, U, 0.8), drape('#ffffff', '#ffffff', '#cfe2f8')), water_ice: edged(ice, 0.9),
  planks: edged(lightWood, 0.55), planks_dark: edged(planks('#b97a50', 'rgba(130,68,45,.32)', 'rgba(255,200,140,.1)'), 0.6), brick: edged(brick, 0.45, 2), cobble: edged(cobble, 0.45, 2),
  marble: edged(marble), tiles, glass, roof_red: roofRed, roof_blue: roofBlue,
  lamp: edged(lamp, 0.8), crystal: edged(crystal, 1.1), rainbow: edged(rainbow, 0.8), rainbow_top: edged(rainbowTop, 0.6), gold: edged(gold, 1.1), cloud: edged(cloud, 0.6),
  planks_half: halves(lightWood), stone_half: halves(stone),
};
for (const [k, c] of Object.entries(COLORS)) PAINTERS[k] = edged(paint(c), k === 'black' ? 0.6 : 1.05, 3);

const NAMES = Object.keys(PAINTERS);
export type Side = 'top' | 'side' | 'bottom';
const FACES: Record<string, Record<Side, string>> = {
  grass: { top: 'grass_top', side: 'grass_side', bottom: 'dirt' }, log: { top: 'log_top', side: 'log_side', bottom: 'log_top' },
  snow: { top: 'snow', side: 'snow_side', bottom: 'snow' }, rainbow: { top: 'rainbow_top', side: 'rainbow', bottom: 'rainbow_top' },
  planks_slab: { top: 'planks', side: 'planks_half', bottom: 'planks' }, stone_slab: { top: 'stone', side: 'stone_half', bottom: 'stone' },
  planks_stairs: { top: 'planks_half', side: 'planks_half', bottom: 'planks' }, stone_stairs: { top: 'stone_half', side: 'stone_half', bottom: 'stone' },
};
/** Mosaicos de arriba, costado y abajo de un bloque, como posiciones en el atlas. */
function faceTiles(id: string): number[] {
  const t = PAINTERS[id] ? id : id.replace(/_(slab|stairs)$/, ''), f = FACES[id] ?? { top: t, side: t, bottom: t };
  return [f.top, f.side, f.bottom].map(name => {
    const i = NAMES.indexOf(name);
    if (i < 0) throw new Error(`El bloque "${id}" no tiene dibujo: añade "${name}" a PAINTERS`);
    return i;
  });
}

function paintTile(name: string): HTMLCanvasElement {
  const c = document.createElement('canvas'), g = c.getContext('2d')!;
  c.width = c.height = TILE;
  g.beginPath(); g.rect(0, 0, TILE, TILE); g.clip();
  g.scale(TILE / U, TILE / U);
  PAINTERS[name](g, rng(NAMES.indexOf(name) * 7919 + 17));
  return c;
}

/** Pinta el atlas y da, por bloque, [u, v, ancho, alto] de sus caras de arriba, lado y abajo. El alto es negativo: v crece hacia abajo. */
export function paintAtlas(ids: string[]) {
  const c = document.createElement('canvas'), g = c.getContext('2d')!, W = COLS * CELL, H = Math.ceil(NAMES.length / COLS) * CELL;
  c.width = W; c.height = H;
  NAMES.forEach((name, i) => {
    const t = paintTile(name), x = (i % COLS) * CELL, y = Math.floor(i / COLS) * CELL, e = PAD + TILE;
    // Centro y márgenes estirados desde el borde: los mipmaps nunca mezclan mosaicos vecinos.
    for (const [dx, sx, w, sw] of [[0, 0, PAD, 1], [e, TILE - 1, PAD, 1], [PAD, 0, TILE, TILE]]) for (const [dy, sy, h, sh] of [[0, 0, PAD, 1], [e, TILE - 1, PAD, 1], [PAD, 0, TILE, TILE]])
      g.drawImage(t, sx, sy, sw, sh, x + dx, y + dy, w, h);
  });
  const rect = (i: number) => [((i % COLS) * CELL + PAD) / W, (Math.floor(i / COLS) * CELL + PAD + TILE) / H, TILE / W, -TILE / H].map(v => +v.toFixed(6));
  return { image: c.toDataURL('image/webp', 0.94), faces: Object.fromEntries(ids.map(id => [id, faceTiles(id).map(rect)])) };
}

/** Icono isométrico de 96×96 con las mismas texturas. */
export function blockIcon(id: string, shape: string, glass: boolean, glow: boolean): string {
  const c = document.createElement('canvas'), g = c.getContext('2d')!, S = 45, [top, side] = faceTiles(id).map(i => paintTile(NAMES[i]));
  c.width = c.height = 96;
  const oy = shape === 'slab' ? 37 : 48;
  const at = (x: number, y: number, z: number) => [48 + (x - z) * 0.866 * S, oy + ((x + z - 1) * 0.5 - (y - 0.5)) * S];
  /** Cara desde la esquina superior izquierda p, con los lados u (ancho) y v (alto) en metros. */
  const face = (t: HTMLCanvasElement, p: number[], u: number[], v: number[], tx: number, ty: number, dark: number) => {
    const [x, y, z] = p, o = at(x, y, z), a = at(x + u[0], y + u[1], z + u[2]), b = at(x + v[0], y + v[1], z + v[2]);
    const w = Math.hypot(...u) * TILE, h = Math.hypot(...v) * TILE;
    g.setTransform((a[0] - o[0]) / w, (a[1] - o[1]) / w, (b[0] - o[0]) / h, (b[1] - o[1]) / h, o[0], o[1]);
    g.drawImage(t, tx * TILE, ty * TILE, w, h, -0.6, -0.6, w + 1.2, h + 1.2);
    if (dark && !glass) { g.fillStyle = `rgba(40,20,80,${glow ? dark / 2 : dark})`; g.fillRect(-0.6, -0.6, w + 1.2, h + 1.2); }
  };
  /** Tapa, frente (+z) y costado (+x) de una caja de 1 de ancho entre y0..y1 y z0..z1. */
  const box = (y0: number, y1: number, z0: number, z1: number) => {
    face(top, [0, y1, z0], [1, 0, 0], [0, 0, z1 - z0], 0, z0, 0);
    face(side, [0, y1, z1], [1, 0, 0], [0, y0 - y1, 0], 0, 1 - y1, 0.1);
    face(side, [1, y1, z1], [0, 0, z0 - z1], [0, y0 - y1, 0], 1 - z1, 1 - y1, 0.24);
  };
  if (shape === 'stairs') { box(0.5, 1, 0, 0.5); box(0, 0.5, 0.5, 1); face(side, [1, 0.5, 0.5], [0, 0, -0.5], [0, -0.5, 0], 0.5, 0.5, 0.24); }
  else box(0, shape === 'slab' ? 0.5 : 1, 0, 1);
  return c.toDataURL('image/webp', 0.9);
}
