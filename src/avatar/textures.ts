// Caras y estampados dibujados en canvas.
import { CanvasTexture, RepeatWrapping, SRGBColorSpace } from 'three';

type Ctx = CanvasRenderingContext2D;

function makeTexture(w: number, h: number): { ctx: Ctx; tex: CanvasTexture } {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  const ctx = c.getContext('2d');
  if (!ctx) throw new Error('Canvas 2D no disponible');
  const tex = new CanvasTexture(c);
  tex.colorSpace = SRGBColorSpace;
  tex.flipY = false; // convención de UV de glTF
  tex.anisotropy = 4;
  return { ctx, tex };
}

// ---------------------------------------------------------------- Caras
// Lienzo de 512x512 = 0.50 m de cara. Centros de ojos en x = 256 ± 128, y = 287 (coinciden con las gafas).
const EX = 128, EY = 287, MY = 402;

interface FaceStyle { ink: string; halo: boolean }

function line(c: Ctx, s: FaceStyle, w: number, draw: () => void) {
  c.lineCap = c.lineJoin = 'round';
  if (s.halo) { c.beginPath(); draw(); c.strokeStyle = 'rgba(255,206,170,.32)'; c.lineWidth = w + 7; c.stroke(); }
  c.beginPath(); draw(); c.strokeStyle = s.ink; c.lineWidth = w; c.stroke();
}
function ellipse(c: Ctx, x: number, y: number, rx: number, ry: number, fill: string, rot = 0) {
  c.beginPath(); c.ellipse(x, y, rx, ry, rot, 0, Math.PI * 2); c.fillStyle = fill; c.fill();
}

interface EyeOpts { iris?: string; iris2?: string; ry?: number; pupil?: 'round' | 'slit'; lid?: number; small?: boolean; droop?: boolean }

function openEye(c: Ctx, s: FaceStyle, side: number, o: EyeOpts = {}) {
  const x = 256 + side * EX, ry = o.ry ?? 56, rx = 43, ix = x - side * 3;
  c.save();
  if (s.halo) ellipse(c, x, EY, rx + 9, ry + 9, 'rgba(255,226,200,.5)');
  ellipse(c, x, EY, rx + 5, ry + 5, s.ink);
  c.beginPath(); c.ellipse(x, EY, rx, ry, 0, 0, Math.PI * 2); c.clip();
  c.fillStyle = '#fff'; c.fillRect(x - 60, EY - 70, 120, 140);
  const k = o.small ? .62 : 1;
  const g = c.createLinearGradient(0, EY - 45, 0, EY + 50);
  g.addColorStop(0, o.iris ?? '#5b3420'); g.addColorStop(1, o.iris2 ?? '#c9803f');
  c.beginPath(); c.ellipse(ix, EY + 4, 34 * k, 46 * k, 0, 0, Math.PI * 2); c.fillStyle = g; c.fill();
  ellipse(c, ix, EY + 2, o.pupil === 'slit' ? 9 : 19 * k, o.pupil === 'slit' ? 36 : 27 * k, '#170f1c');
  ellipse(c, ix + 12 * k, EY - 18 * k, 12 * k, 14 * k, '#fff');
  ellipse(c, ix - 12 * k, EY + 22 * k, 6 * k, 7 * k, 'rgba(255,255,255,.85)');
  c.restore();
  if (o.lid) { // párpado: se borra la parte alta (se ve la piel) y se traza la línea de pestañas
    const y = EY - ry + ry * 2 * o.lid, hw = (rx + 2) * Math.sqrt(1 - (1 - 2 * o.lid) ** 2);
    c.clearRect(x - 62, EY - 80, 124, y - EY + 80);
    line(c, s, 13, () => { c.moveTo(x - hw, y + 2); c.lineTo(x + hw, y + 2); c.lineTo(x + side * (hw + 16), y + (o.droop ? 14 : -8)); });
    return;
  }
  // pestañas
  line(c, s, 9, () => { for (const [a, l] of [[-.62, 20], [-.25, 17]]) {
    const px = x + side * Math.cos(a) * (rx + 3), py = EY + Math.sin(a) * (ry + 3);
    c.moveTo(px, py); c.lineTo(px + side * l, py - l * .6);
  } });
}
/** Ojo cerrado: up = alegre (arco hacia arriba), si no relajado. */
function closedEye(c: Ctx, s: FaceStyle, side: number, up: boolean) {
  const x = 256 + side * EX, y = EY + (up ? 14 : 4), k = up ? -1 : 1;
  line(c, s, 14, () => { c.moveTo(x - 42, y); c.quadraticCurveTo(x, y + 52 * k, x + 42, y); });
  if (!up) line(c, s, 9, () => { c.moveTo(x + side * 38, y + 8); c.lineTo(x + side * 55, y + 18); });
}
function brows(c: Ctx, s: FaceStyle, y: number, tilt: number, bend = 14) {
  for (const side of [-1, 1]) line(c, s, 13, () => {
    const x = 256 + side * EX;
    c.moveTo(x - side * 32, y + tilt); c.quadraticCurveTo(x, y - bend, x + side * 34, y - tilt * .5);
  });
}
function blush(c: Ctx, a = .5) {
  for (const side of [-1, 1]) {
    const x = 256 + side * 190, g = c.createRadialGradient(x, 368, 4, x, 368, 42);
    g.addColorStop(0, `rgba(255,96,120,${a})`); g.addColorStop(.6, `rgba(255,96,120,${a * .6})`); g.addColorStop(1, 'rgba(255,96,120,0)');
    c.fillStyle = g; c.fillRect(x - 50, 318, 100, 100);
  }
}
function curveMouth(c: Ctx, s: FaceStyle, w = 46, d = 34, dx = 0, tilt = 0) {
  line(c, s, 12, () => { c.moveTo(256 - w + dx, MY - 6 + tilt); c.quadraticCurveTo(256 + dx, MY - 6 + d * 1.6, 256 + w + dx, MY - 6 - tilt); });
}
function openMouth(c: Ctx, s: FaceStyle, w: number, h: number) {
  const p = () => { c.moveTo(256 - w, MY - 18); c.quadraticCurveTo(256, MY - 6, 256 + w, MY - 18); c.bezierCurveTo(256 + w, MY + h, 256 - w, MY + h, 256 - w, MY - 18); c.closePath(); };
  line(c, s, 12, p);
  c.save(); c.beginPath(); p(); c.fillStyle = '#7d1f35'; c.fill(); c.clip();
  ellipse(c, 256, MY + h * .72, w * .72, h * .42, '#ff7d8f');
  c.fillStyle = '#fff'; c.beginPath(); c.moveTo(256 - w, MY - 24); c.lineTo(256 + w, MY - 24); c.lineTo(256 + w, MY - 8); c.quadraticCurveTo(256, MY + 8, 256 - w, MY - 8); c.fill();
  c.restore();
}

const FACE_DRAW: Record<string, (c: Ctx, s: FaceStyle, blink: boolean) => void> = {
  smile(c, s, b) { eyes(c, s, b); brows(c, s, 196, 4); blush(c); curveMouth(c, s); },
  happy(c, s, b) { eyes(c, s, b, { iris: '#1f5f8f', iris2: '#5cc8ff' }); brows(c, s, 188, 5, 20); blush(c, .6); openMouth(c, s, 58, 66); },
  wink(c, s, b) {
    if (b) closedEye(c, s, -1, false); else openEye(c, s, -1, { iris: '#1d6b4a', iris2: '#63d68c' });
    closedEye(c, s, 1, true); brows(c, s, 194, 4, 18); blush(c, .55);
    curveMouth(c, s, 44, 32, 4, 6);
    c.beginPath(); c.moveTo(262, MY + 21); c.bezierCurveTo(262, MY + 56, 298, MY + 50, 292, MY + 11); c.closePath(); c.fillStyle = '#ff6f86'; c.fill();
    line(c, s, 7, () => { c.moveTo(262, MY + 21); c.bezierCurveTo(262, MY + 56, 298, MY + 50, 292, MY + 11); });
  },
  cool(c, s, b) { eyes(c, s, b, { iris: '#4b2f8f', iris2: '#a982ff', lid: .24 }); brows(c, s, 206, 16, 2); blush(c, .3); curveMouth(c, s, 46, 22, 10, 12); },
  surprised(c, s, b) {
    eyes(c, s, b, { small: true, ry: 60 }); brows(c, s, 176, 2, 24); blush(c, .45);
    ellipse(c, 256, MY + 8, 29, 36, s.halo ? 'rgba(255,226,200,.55)' : s.ink); ellipse(c, 256, MY + 8, 25, 32, s.ink); ellipse(c, 256, MY + 10, 20, 26, '#7d1f35'); ellipse(c, 256, MY + 24, 14, 11, '#ff7d8f');
  },
  sleepy(c, s, b) {
    if (b) eyes(c, s, true); else for (const e of [-1, 1]) openEye(c, s, e, { lid: .42, droop: true, iris: '#3b4a7a', iris2: '#8ea6e8' });
    brows(c, s, 190, -12, 20); blush(c, .5); curveMouth(c, s, 22, 16);
  },
  freckles(c, s, b) {
    eyes(c, s, b, { iris: '#1d6b4a', iris2: '#63d68c' }); brows(c, s, 194, 4, 18); blush(c, .4);
    for (const e of [-1, 1]) for (const [x, y, r] of [[72, 352, 5.5], [92, 366, 6], [112, 352, 5], [58, 370, 5], [128, 368, 5.5], [36, 356, 4.5]]) ellipse(c, 256 + e * (x + 40), y, r, r, s.halo ? '#e59a6a' : '#b5653a');
    openMouth(c, s, 46, 44);
  },
  cat(c, s, b) {
    eyes(c, s, b, { iris: '#5f8a12', iris2: '#d6f05a', pupil: 'slit' }); brows(c, s, 196, 10, 8); blush(c, .45);
    c.beginPath(); c.moveTo(238, 366); c.quadraticCurveTo(256, 358, 274, 366); c.quadraticCurveTo(268, 384, 256, 386); c.quadraticCurveTo(244, 384, 238, 366); c.fillStyle = '#ff7d9c'; c.fill();
    line(c, s, 11, () => { c.moveTo(206, MY + 2); c.quadraticCurveTo(230, MY + 34, 256, MY - 6); c.quadraticCurveTo(282, MY + 34, 306, MY + 2); });
    line(c, s, 6, () => { for (const e of [-1, 1]) for (const k of [-1, 0, 1]) { c.moveTo(256 + e * 150, 386 + k * 14); c.lineTo(256 + e * 226, 380 + k * 28); } });
  },
};
function eyes(c: Ctx, s: FaceStyle, blink: boolean, o?: EyeOpts) {
  for (const e of [-1, 1]) if (blink) closedEye(c, s, e, false); else openEye(c, s, e, o);
}

const faceCache = new Map<string, CanvasTexture>();
/** Texturas compartidas por todos los avatares (como mucho caras x 2 x 2); no se liberan por avatar. */
export function faceTexture(face: string, blink: boolean, darkSkin: boolean): CanvasTexture {
  const id = Object.hasOwn(FACE_DRAW, face) ? face : 'smile';
  const key = `${id}|${blink}|${darkSkin}`;
  let t = faceCache.get(key);
  if (!t) {
    const m = makeTexture(512, 512);
    FACE_DRAW[id](m.ctx, { ink: darkSkin ? '#1c0e10' : '#33202b', halo: darkSkin }, blink);
    faceCache.set(key, t = m.tex);
  }
  return t;
}

// ---------------------------------------------------------------- Estampados
// El lienzo envuelve el torso: x = perímetro (centro = pecho, bordes = espalda), y = altura.
const W = 1024, H = 320, PX = W / 1.84; // píxeles por metro
const FRONT = W / 2;

function star(c: Ctx, x: number, y: number, R: number, r = R * .5, rot = 0) {
  c.beginPath();
  for (let i = 0; i < 10; i++) { const a = rot - Math.PI / 2 + i * Math.PI / 5, q = i % 2 ? r : R; c.lineTo(x + Math.cos(a) * q, y + Math.sin(a) * q); }
  c.closePath();
}
function heart(c: Ctx, x: number, y: number, s: number) {
  c.beginPath(); c.moveTo(x, y + s * .95);
  c.bezierCurveTo(x - s * 1.5, y - s * .1, x - s * .8, y - s * 1.15, x, y - s * .4);
  c.bezierCurveTo(x + s * .8, y - s * 1.15, x + s * 1.5, y - s * .1, x, y + s * .95); c.closePath();
}
/** Dibujo grande en el pecho y pequeño en la espalda. */
function badge(c: Ctx, color: string, path: (x: number, y: number, s: number) => void) {
  c.fillStyle = color; c.strokeStyle = color; c.lineJoin = 'round'; c.lineWidth = 12;
  for (const [x, s] of [[FRONT, 78], [0, 50], [W, 50]]) { path(x, 168, s); c.fill(); c.stroke(); }
}

const PATTERN_DRAW: Record<string, (c: Ctx, a: string, b: string) => void> = {
  plain() {},
  stripes(c, _a, b) { c.fillStyle = b; for (let y = 24; y < H; y += 80) c.fillRect(0, y, W, 40); },
  star(c, _a, b) { badge(c, b, (x, y, s) => star(c, x, y, s, s * .5)); },
  heart(c, _a, b) { badge(c, b, (x, y, s) => heart(c, x, y, s * .82)); },
  rainbow(c) {
    const cols = ['#ff5d6c', '#ff9d45', '#ffdc4a', '#7bdc6a', '#4db8ff', '#a579ff'], h = 34, y0 = 62;
    cols.forEach((k, i) => { c.fillStyle = k; c.fillRect(0, y0 + i * h, W, h + 1); });
  },
  dots(c, _a, b) {
    c.fillStyle = b; const s = 64;
    for (let j = 0; j <= 5; j++) for (let i = 0; i <= 16; i++) { c.beginPath(); c.arc(i * s + (j % 2 ? s / 2 : 0), j * s, 17, 0, 7); c.fill(); }
  },
  checks(c, _a, b) {
    const s = 64; c.fillStyle = b;
    c.globalAlpha = .5; for (let x = 32; x < W; x += s * 2) c.fillRect(x, 0, s, H);
    for (let y = 32; y < H; y += s * 2) c.fillRect(0, y, W, s);
    c.globalAlpha = 1; for (let y = 32; y < H; y += s * 2) for (let x = 32; x < W; x += s * 2) c.fillRect(x, y, s, s);
  },
  bolt(c, _a, b) {
    badge(c, b, (x, y, s) => { c.beginPath(); for (const [u, v] of [[.25, -1.15], [-.6, .15], [-.05, .15], [-.3, 1.15], [.62, -.25], [.08, -.25]]) c.lineTo(x + u * s, y + v * s); c.closePath(); });
  },
  galaxy(c) {
    const g = c.createLinearGradient(0, 0, 0, H);
    g.addColorStop(0, '#1b1546'); g.addColorStop(.55, '#46208a'); g.addColorStop(1, '#1d3f9c');
    c.fillStyle = g; c.fillRect(0, 0, W, H);
    let n = 7; const rnd = () => (n = (n * 16807) % 2147483647) / 2147483647;
    for (const [x, y, r, k] of [[430, 120, 130, '255,90,190'], [610, 220, 140, '60,190,255'], [180, 190, 140, '255,90,190'], [860, 110, 140, '80,170,255']] as const) {
      const q = c.createRadialGradient(x, y, 0, x, y, r); q.addColorStop(0, `rgba(${k},.65)`); q.addColorStop(1, `rgba(${k},0)`); c.fillStyle = q; c.fillRect(x - r, y - r, 2 * r, 2 * r);
    }
    for (let i = 0; i < 150; i++) { c.fillStyle = i % 5 ? 'rgba(255,255,255,.9)' : '#ffe27a'; c.beginPath(); c.arc(rnd() * W, rnd() * H, 1.2 + rnd() * 2.6, 0, 7); c.fill(); }
    c.fillStyle = '#fff'; for (const [x, y, r] of [[455, 215, 20], [585, 95, 17], [90, 90, 18], [930, 230, 18], [250, 100, 14], [770, 210, 14]]) { star(c, x, y, r, r * .28); c.fill(); }
    c.save(); c.translate(FRONT + 6, 158); c.rotate(-.35); ellipse(c, 0, 0, 40, 40, '#ffb14d'); ellipse(c, -8, -9, 26, 22, 'rgba(255,226,140,.75)');
    c.strokeStyle = '#ffe9b0'; c.lineWidth = 9; c.beginPath(); c.ellipse(0, 4, 70, 16, 0, -.45, Math.PI + .45); c.stroke(); c.restore();
  },
  overall(c, a, b) {
    const top = 214, bw = .175 * PX;
    c.fillStyle = b; c.fillRect(0, top, W, H - top);
    for (const x of [FRONT, 0, W]) {
      c.beginPath(); c.roundRect(x - bw, 118, bw * 2, 120, 14); c.fill();
      for (const s of [-1, 1]) c.fillRect(x + s * bw * .78 - 19, 0, 38, 130);
    }
    c.strokeStyle = 'rgba(255,255,255,.55)'; c.lineWidth = 3; c.setLineDash([9, 7]);
    c.strokeRect(FRONT - 48, 168, 96, 66); c.beginPath(); c.moveTo(FRONT - bw + 8, 127); c.lineTo(FRONT + bw - 8, 127); c.stroke(); c.setLineDash([]);
    heart(c, FRONT, 200, 15); c.fillStyle = a; c.fill();
    for (const s of [-1, 1]) { ellipse(c, FRONT + s * bw * .78, 136, 13, 13, '#fff3c4'); ellipse(c, FRONT + s * bw * .78, 136, 8, 8, '#e8b93a'); }
  },
};

/** Camiseta de un avatar: un solo canvas que se redibuja solo cuando cambia algo. */
export class ShirtTexture {
  readonly texture: CanvasTexture;
  private readonly ctx: Ctx;
  private key = '';
  constructor() {
    const m = makeTexture(W, H);
    this.ctx = m.ctx; this.texture = m.tex;
    this.texture.wrapS = RepeatWrapping;
  }
  draw(pattern: string, a: string, b: string) {
    const key = `${pattern}|${a}|${b}`;
    if (key === this.key) return;
    this.key = key;
    const c = this.ctx;
    c.save();
    c.fillStyle = '#ffffff'; c.fillStyle = a; c.fillRect(0, 0, W, H);
    if (Object.hasOwn(PATTERN_DRAW, pattern)) PATTERN_DRAW[pattern](c, a, b);
    c.restore();
    this.texture.needsUpdate = true;
  }
  dispose() { this.texture.dispose(); }
}
