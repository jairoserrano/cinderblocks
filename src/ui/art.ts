// Dibujos SVG de la interfaz. Todos los accesorios comparten un mismo muñeco de 100x150, así las miniaturas y las tarjetas coinciden.
// Los colores ya vienen validados como #rrggbb y los ids salen del catálogo: es seguro interpolarlos.
import type { AvatarLook, EmoteId } from '../types';

const INK = '#1c2340';
const RAINBOW = ['#ff4d5e', '#ff8a3d', '#ffd23f', '#8ddb4f', '#3aa0ff', '#8c5bff'];

const rgb = (hex: string) => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16));
export const luma = (hex: string) => { const [r, g, b] = rgb(hex); return (r * 299 + g * 587 + b * 114) / 255000; };
/** k > 0 aclara, k < 0 oscurece. */
export const tint = (hex: string, k: number) => '#' + rgb(hex).map(v => Math.round(k > 0 ? v + (255 - v) * k : v * (1 + k)).toString(16).padStart(2, '0')).join('');
/** Relleno con borde del mismo tono; los colores casi negros llevan borde más claro para que se lean. */
const f = (c: string, w = 1.6) => `fill="${c}" stroke="${luma(c) < 0.2 ? tint(c, 0.35) : tint(c, -0.32)}" stroke-width="${w}" stroke-linejoin="round"`;

const starPath = (cx: number, cy: number, r: number, inner = 0.5) =>
  'M' + Array.from({ length: 10 }, (_, i) => {
    const a = -Math.PI / 2 + (i * Math.PI) / 5, d = i % 2 ? r * inner : r;
    return `${(cx + Math.cos(a) * d).toFixed(1)} ${(cy + Math.sin(a) * d).toFixed(1)}`;
  }).join('L') + 'Z';
const heartPath = (cx: number, cy: number, r: number) =>
  `M${cx} ${cy + r}C${cx - r * 1.9} ${cy - r * 0.2} ${cx - r * 0.9} ${cy - r * 1.5} ${cx} ${cy - r * 0.45}C${cx + r * 0.9} ${cy - r * 1.5} ${cx + r * 1.9} ${cy - r * 0.2} ${cx} ${cy + r}Z`;

function face(l: AvatarLook) {
  const dark = luma(l.skinColor) < 0.42;
  const line = dark ? '#fff1e6' : INK;
  const s = `fill="none" stroke="${line}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"`;
  const eye = (x: number, r = 3.6) => `<ellipse cx="${x}" cy="49" rx="${r + (dark ? 1 : 0)}" ry="${r * 1.25 + (dark ? 1 : 0)}" fill="${dark ? '#fff' : INK}"/><ellipse cx="${x}" cy="49" rx="${r}" ry="${r * 1.25}" fill="${INK}"/><circle cx="${x + 1.2}" cy="47" r="1.3" fill="#fff"/>`;
  const smile = `<path d="M43 57q7 6 14 0" ${s}/>`;
  const cheeks = `<g fill="#ff5f7e" opacity=".45"><circle cx="36" cy="56" r="3"/><circle cx="64" cy="56" r="3"/></g>`;
  switch (l.face) {
    case 'smile': return cheeks + eye(41) + eye(59) + smile;
    case 'happy': return cheeks + `<path d="M37 50q4-6 8 0M55 50q4-6 8 0" ${s}/><path d="M42 55h16q-1 8-8 8t-8-8Z" fill="#8e1f3a" stroke="${line}" stroke-width="1.5"/><path d="M46 61q4-3 8 0-4 3-8 0Z" fill="#ff8fa3"/>`;
    case 'wink': return cheeks + eye(41) + `<path d="M55 50q4-5 8 0" ${s}/>` + smile;
    case 'cool': return eye(41) + eye(59) + `<path d="M36 45h10M54 45h10M37 40l8 1M55 39l8-2M45 58q8 3 12-2" ${s}/>`;
    case 'surprised': return eye(41, 4.4) + eye(59, 4.4) + `<path d="M37 39q4-3 7-1M56 38q4-2 7 1" ${s}/><ellipse cx="50" cy="59" rx="3.4" ry="4.2" fill="#8e1f3a" stroke="${line}" stroke-width="1.4"/>`;
    case 'sleepy': return `<path d="M37 48q4 5 8 0M55 48q4 5 8 0M47 59q3 2 6 0" ${s}/><path d="M61 37h5l-5 6h5" ${s} stroke-width="1.8"/>`;
    case 'freckles': return eye(41) + eye(59) + smile + `<g fill="${dark ? '#ffc9a3' : '#a8582f'}"><circle cx="34" cy="55" r="1.3"/><circle cx="37.5" cy="57.5" r="1.3"/><circle cx="38" cy="54.2" r="1.3"/><circle cx="66" cy="55" r="1.3"/><circle cx="62.5" cy="57.5" r="1.3"/><circle cx="62" cy="54.2" r="1.3"/></g>`;
    case 'cat': return [41, 59].map(x => `<ellipse cx="${x}" cy="49" rx="4.6" ry="5" fill="#c9f36a" stroke="${INK}" stroke-width="1.6"/><ellipse cx="${x}" cy="49" rx="1.5" ry="4" fill="${INK}"/>`).join('') + `<path d="M43 58q3.500 4 7 0 3.500 4 7 0M32 55l5 1M32 60l5-1M68 55l-5 1M68 60l-5-1" ${s} stroke-width="2"/><path d="M48 55h4l-2 2.500Z" fill="#ff6fb5"/>`;
  }
}

const CAP = 'M28 47V37Q28 25 40 25H60Q72 25 72 37V47L67 45V41Q58 41 52 35 44 41 33 41V45Z';
function hairBack(l: AvatarLook) {
  const c = f(tint(l.hairColor, -0.14));
  switch (l.hair) {
    case 'hair_long': return `<path d="M23 38Q23 24 38 24H62Q77 24 77 38V94Q50 100 23 94Z" ${c}/>`;
    case 'hair_bob': return `<path d="M22 38Q22 24 38 24H62Q78 24 78 38V67H22Z" ${c}/>`;
    case 'hair_ponytail': return `<path d="M64 26Q90 20 90 48 91 66 82 78 78 62 74 52Z" ${c}/>`;
    case 'hair_curly': return [[27, 36], [24, 48], [27, 60], [73, 36], [76, 48], [73, 60]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="9" ${c}/>`).join('');
    default: return '';
  }
}
function hairFront(l: AvatarLook) {
  const c = f(l.hairColor), cap = `<path d="${CAP}" ${c}/>`;
  switch (l.hair) {
    case 'none': return '';
    case 'hair_short': return cap;
    case 'hair_bob': return cap + `<path d="M22 40Q22 34 32 34V65Q26 68 22 65ZM78 40Q78 34 68 34V65Q74 68 78 65Z" ${c}/>`;
    case 'hair_long': return cap + `<path d="M23 40Q23 34 32 34V88Q27 92 23 88ZM77 40Q77 34 68 34V88Q73 92 77 88Z" ${c}/>`;
    case 'hair_ponytail': return cap + `<rect x="68" y="26" width="7" height="10" rx="3" fill="#ff6fb5" stroke="#b53a78" stroke-width="1.4"/>`;
    case 'hair_buns': return `<circle cx="31" cy="22" r="9.5" ${c}/><circle cx="69" cy="22" r="9.5" ${c}/>` + cap;
    case 'hair_curly': return [[32, 33], [40, 27], [50, 25], [60, 27], [68, 33], [45, 34], [56, 34]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="7.5" ${c}/>`).join('');
    case 'hair_spiky': return `<path d="M28 46L22 34 31 32 27 18 40 24 48 10 55 23 68 14 68 29 79 32 72 46 67 42 60 36 53 42 46 35 38 42 33 40Z" ${c}/>`;
    case 'hair_braids': return cap + [25, 75].map(x => [54, 64, 74, 84].map(y => `<rect x="${x - 6}" y="${y - 5}" width="12" height="11" rx="5" ${c}/>`).join('') + `<rect x="${x - 4}" y="89" width="8" height="8" rx="2" fill="#ffd23f" stroke="#b58a10" stroke-width="1.4"/>`).join('');
  }
}

const flower = (x: number, y: number, c: string) => [0, 72, 144, 216, 288].map(a => `<circle cx="${(x + 4 * Math.sin(a * Math.PI / 180)).toFixed(1)}" cy="${(y - 4 * Math.cos(a * Math.PI / 180)).toFixed(1)}" r="3.4" ${f(c, 0.9)}/>`).join('') + `<circle cx="${x}" cy="${y}" r="2.6" fill="#ffd23f" stroke="#b58a10" stroke-width=".8"/>`;
function hat(l: AvatarLook) {
  const h = l.hatColor, c = f(h), lite = f(tint(h, 0.35)), band = `<path d="M27 38Q28 24 50 24T73 38" fill="none" stroke="${tint(h, -0.3)}" stroke-width="5"/><path d="M27 38Q28 24 50 24T73 38" fill="none" stroke="${h}" stroke-width="3"/>`;
  switch (l.hat) {
    case 'none': return '';
    case 'hat_cap': return `<path d="M28 35Q28 13 50 13T72 35Z" ${c}/><path d="M50 13V34" stroke="${tint(h, -0.25)}" stroke-width="1.5"/><path d="M27 33H73Q80 38 77 41 50 36 23 41 20 38 27 33Z" ${lite}/><circle cx="50" cy="13" r="2.5" ${lite}/>`;
    case 'hat_beanie': return `<circle cx="50" cy="11" r="6.5" ${lite}/><path d="M28 34Q28 14 50 14T72 34Z" ${c}/><rect x="25" y="29" width="50" height="10" rx="5" ${lite}/>`;
    case 'hat_crown': return `<path d="M29 34V14L39 23 50 8 61 23 71 14V34Z" ${c}/><rect x="28" y="30" width="44" height="6" rx="2" ${lite}/><path d="M50 18l4 5-4 5-4-5Z" fill="#ff4d8d"/><circle cx="37" cy="33" r="1.8" fill="#3aa0ff"/><circle cx="63" cy="33" r="1.8" fill="#3aa0ff"/>`;
    case 'hat_cat': return band + `<path d="M27 29L29 7 46 23ZM73 29L71 7 54 23Z" ${c}/><path d="M31 24L32 14 40 22ZM69 24L68 14 60 22Z" fill="#ff9cc6"/>`;
    case 'hat_bunny': return band + `<g ${c}><ellipse cx="39" cy="13" rx="7" ry="15" transform="rotate(-8 39 13)"/><ellipse cx="61" cy="13" rx="7" ry="15" transform="rotate(8 61 13)"/></g><g fill="#ff9cc6"><ellipse cx="39" cy="14" rx="3.2" ry="10" transform="rotate(-8 39 14)"/><ellipse cx="61" cy="14" rx="3.2" ry="10" transform="rotate(8 61 14)"/></g>`;
    case 'hat_wizard': return `<path d="M31 33Q42 20 46 3 50-3 62 6 55 6 56 11 60 24 69 33Z" ${c}/><ellipse cx="50" cy="34" rx="31" ry="6" ${lite}/><path d="${starPath(50, 22, 5.5)}" fill="#ffd23f"/>`;
    case 'hat_headphones': return `<path d="M25 48V40Q25 20 50 20T75 40V48" fill="none" stroke="${tint(h, -0.35)}" stroke-width="7"/><path d="M25 48V40Q25 20 50 20T75 40V48" fill="none" stroke="${h}" stroke-width="4"/><rect x="18" y="41" width="12" height="19" rx="5" ${c}/><rect x="70" y="41" width="12" height="19" rx="5" ${c}/>`;
    case 'hat_helmet': return `<path fill-rule="evenodd" d="M38 14H62Q83 14 83 36V52Q83 73 62 73H38Q17 73 17 52V36Q17 14 38 14ZM39 26Q28 26 28 37V53Q28 65 39 65H61Q72 65 72 53V37Q72 26 61 26Z" ${c}/><rect x="28" y="26" width="44" height="39" rx="11" fill="#7fd4ff" opacity=".28"/><path d="M34 40Q34 32 42 32" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round"/><rect x="13" y="38" width="7" height="13" rx="3" fill="#ff4d5e"/><rect x="80" y="38" width="7" height="13" rx="3" fill="#ff4d5e"/>`;
    case 'hat_pirate': return `<path d="M17 33Q24 8 50 8T83 33Q66 28 50 37 34 28 17 33Z" ${c}/><g fill="#fff"><circle cx="50" cy="20" r="5.5"/><rect x="47" y="23" width="6" height="5" rx="1"/></g><g fill="${INK}"><circle cx="48" cy="20" r="1.4"/><circle cx="52" cy="20" r="1.4"/></g>`;
    case 'hat_flowers': return `<path d="M28 34Q38 24 50 24T72 34" fill="none" stroke="#1fa971" stroke-width="4"/>` + flower(30, 33, h) + flower(40, 26, tint(h, 0.45)) + flower(50, 23, h) + flower(60, 26, tint(h, 0.45)) + flower(70, 33, h);
    case 'hat_unicorn': return band + `<path d="M28 28L27 12 40 23ZM72 28L73 12 60 23Z" ${c}/><path d="M44 25L50 0 56 25Z" ${f('#ffd23f')}/><path d="M45.500 19l8-4M47 12l5-3" stroke="#ff6fb5" stroke-width="2.4"/>`;
  }
}

function glasses(l: AvatarLook) {
  const g = l.glassesColor, c = f(g);
  const line = luma(g) > 0.8 ? tint(g, -0.3) : g;
  const arms = `<path d="M30 48H34M66 48H70M47 48H53" stroke="${line}" stroke-width="2.6"/>`;
  switch (l.glasses) {
    case 'none': return '';
    case 'glasses_round': return arms + `<g fill="#bfeaff" fill-opacity=".45" stroke="${line}" stroke-width="2.8"><circle cx="40.5" cy="49" r="7"/><circle cx="59.5" cy="49" r="7"/></g>`;
    case 'glasses_star': return arms + `<path d="${starPath(40, 49, 10, 0.55)}${starPath(60, 49, 10, 0.55)}" ${c}/>`;
    case 'glasses_shades': return arms + `<path d="M32 43H48V50Q46 56 40 56T32 50ZM52 43H68V50Q66 56 60 56T52 50Z" ${c}/><path d="M35 46l5 0M55 46l5 0" stroke="#fff" stroke-opacity=".7" stroke-width="2" stroke-linecap="round"/>`;
    case 'glasses_heart': return arms + `<path d="${heartPath(40, 49, 8)}${heartPath(60, 49, 8)}" ${c}/>`;
  }
}

function back(l: AvatarLook) {
  const b = l.backColor, c = f(b), lite = f(tint(b, 0.35)), dk = f(tint(b, -0.2));
  const both = (d: string, a: string) => `<path d="${d}" ${a}/><path d="${d}" ${a} transform="matrix(-1 0 0 1 100 0)"/>`;
  switch (l.back) {
    case 'none': return '';
    case 'back_backpack': return `<path d="M42 66V60Q42 56 50 56T58 60V66" fill="none" stroke="${tint(b, -0.3)}" stroke-width="4"/><rect x="24" y="64" width="52" height="50" rx="13" ${c}/><rect x="31" y="88" width="38" height="21" rx="6" ${lite}/><path d="M31 80H69" stroke="${tint(b, -0.3)}" stroke-width="3" stroke-linecap="round"/><rect x="46" y="86" width="8" height="7" rx="2" fill="#ffd23f"/>`;
    case 'back_wings': return both('M48 78Q34 46 10 50-2 54 3 66 0 76 9 82 9 92 19 95 26 106 36 102 46 98 48 88Z', c) + both('M42 82Q28 62 12 62M42 88Q26 78 14 80M43 93Q32 90 24 93', `fill="none" stroke="${tint(b, -0.22)}" stroke-width="2" stroke-linecap="round"`);
    case 'back_dragon': return both('M48 80L30 46 24 52 4 56 1 90 15 82 22 98 34 88 48 98Z', c) + both('M30 47L15 82M30 47L34 88M30 47L3 62', `fill="none" stroke="${tint(b, -0.4)}" stroke-width="2"`);
    case 'back_cape': return `<path d="M30 66H70L85 130Q74 124 67 131 58 124 50 131 42 124 33 131 26 124 15 130Z" ${c}/><path d="M40 70L34 126M60 70L66 126" stroke="${tint(b, -0.25)}" stroke-width="2"/><rect x="29" y="62" width="42" height="8" rx="4" fill="#ffd23f" stroke="#b58a10" stroke-width="1.4"/>`;
    case 'back_jetpack': return [34, 66].map(x => `<path d="M${x - 8} 112Q${x} 146 ${x + 8} 112Z" fill="#ff8a3d"/><path d="M${x - 4} 112Q${x} 132 ${x + 4} 112Z" fill="#ffe14d"/><path d="M${x - 12} 76Q${x} 50 ${x + 12} 76V106H${x - 12}Z" ${c}/><rect x="${x - 12}" y="80" width="24" height="7" ${lite}/><path d="M${x - 9} 106H${x + 9}L${x + 11} 113H${x - 11}Z" ${f('#5b6275')}/>`).join('') + `<rect x="44" y="82" width="12" height="16" ${dk}/>`;
    case 'back_guitar': return `<g transform="rotate(38 50 92)"><rect x="46" y="28" width="8" height="58" ${f('#8a5a3c')}/><rect x="43" y="18" width="14" height="13" rx="3" ${dk}/><path d="M50 78Q62 72 66 82 67 88 64 93 74 102 68 114 62 123 50 123T32 114Q26 102 36 93 33 88 34 82 38 72 50 78Z" ${c}/><circle cx="50" cy="96" r="6.5" fill="${INK}"/><path d="M49 30V108M51.500 30V108" stroke="#fff" stroke-width=".9"/><rect x="43" y="107" width="14" height="4" rx="1" fill="${INK}"/></g>`;
  }
}

function pattern(l: AvatarLook) {
  const a = l.shirtColor, b = l.shirtColor2, r = (x: number, y: number, w: number, h: number, c = b) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${c}"/>`;
  let s = '';
  switch (l.pattern) {
    case 'plain': break;
    case 'stripes': s = r(0, 6, 44, 6) + r(0, 18, 44, 6) + r(0, 30, 44, 6); break;
    case 'star': s = `<path d="${starPath(22, 21, 13)}" fill="${b}"/>`; break;
    case 'heart': s = `<path d="${heartPath(22, 20, 11)}" fill="${b}"/>`; break;
    case 'rainbow': s = RAINBOW.map((c, i) => `<circle cx="22" cy="31" r="${19 - i * 2.6}" fill="none" stroke="${c}" stroke-width="2.7"/>`).join('') + r(0, 31, 44, 9, a); break;
    case 'dots': s = [[7, 7], [22, 7], [37, 7], [14.5, 20], [29.5, 20], [7, 33], [22, 33], [37, 33]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="4" fill="${b}"/>`).join(''); break;
    case 'checks': for (let y = 0; y < 4; y++) for (let x = 0; x < 4; x++) if ((x + y) % 2) s += r(x * 11, y * 10, 11, 10); break;
    case 'bolt': s = `<path d="M26 4L11 23H20L17 37 33 17H24Z" fill="${b}"/>`; break;
    case 'galaxy': s = `<ellipse cx="22" cy="20" rx="17" ry="5" fill="none" stroke="${tint(b, 0.45)}" stroke-width="2" transform="rotate(-22 22 20)"/><circle cx="22" cy="20" r="8" fill="${b}"/>` + [[7, 7], [36, 8], [38, 31], [9, 32], [22, 5]].map(([x, y]) => `<path d="${starPath(x, y, 3.2, 0.4)}" fill="#fff"/>`).join(''); break;
    case 'overall': s = r(8, 0, 6, 16) + r(30, 0, 6, 16) + r(8, 13, 28, 27) + r(0, 28, 44, 12) + r(16, 18, 12, 8, tint(b, -0.18)) + `<circle cx="11" cy="16" r="2" fill="#ffd23f"/><circle cx="33" cy="16" r="2" fill="#ffd23f"/>`; break;
  }
  return `<svg x="28" y="68" width="44" height="40" viewBox="0 0 44 40">${r(0, 0, 44, 40, a)}${s}</svg><rect x="28" y="68" width="44" height="40" rx="2" fill="none" stroke="${luma(a) < 0.2 ? tint(a, 0.35) : tint(a, -0.32)}" stroke-width="1.6"/>`;
}

const head = (l: AvatarLook) => `<rect x="30" y="30" width="40" height="36" rx="7" ${f(l.skinColor)}/>`;
function body(l: AvatarLook) {
  const arms = [14, 73].map(x => `<rect x="${x}" y="68" width="13" height="38" rx="4" ${f(l.skinColor)}/><rect x="${x}" y="68" width="13" height="16" rx="4" ${f(l.shirtColor)}/>`).join('');
  const legs = [29, 51].map(x => `<rect x="${x}" y="108" width="20" height="30" rx="3" ${f(l.pantsColor)}/><rect x="${x - 1}" y="136" width="22" height="11" rx="4" ${f(l.shoesColor)}/>`).join('');
  return arms + legs + pattern(l) + (l.back === 'back_backpack' ? `<path d="M34 68V96M66 68V96" stroke="${l.backColor}" stroke-width="5"/>` : '');
}

const svg = (box: string, inner: string) => `<svg viewBox="${box}" aria-hidden="true" focusable="false">${inner}</svg>`;
const NONE = svg('0 0 48 48', '<circle cx="24" cy="24" r="14" fill="none" stroke="#8793ad" stroke-width="4"/><path d="M14.500 33.500l19-19" stroke="#8793ad" stroke-width="4"/>');

export const figure = (l: AvatarLook) => svg('-2 -6 104 156', back(l) + hairBack(l) + body(l) + head(l) + face(l) + hairFront(l) + glasses(l) + hat(l));

/** Retrato para los diálogos: cabeza y hombros. */
export const bust = (l: AvatarLook) => svg('6 -7 88 96', back(l) + hairBack(l) + body(l) + head(l) + face(l) + hairFront(l) + glasses(l) + hat(l));
/** Cubo isométrico liso, para cuando no hay miniatura del bloque. */
export const cube = (c: string) => svg('0 0 64 64', `<path d="M32 5 58 18.500 32 32 6 18.500Z" fill="${tint(c, 0.25)}"/><path d="M6 18.500 32 32V60L6 46.500Z" fill="${c}"/><path d="M58 18.500 32 32V60L58 46.500Z" fill="${tint(c, -0.2)}"/>`);

export function thumb(field: 'face' | 'hair' | 'hat' | 'glasses' | 'back' | 'pattern', id: string, look: AvatarLook): string {
  const l = { ...look, [field]: id } as AvatarLook;
  if (id === 'none' && field !== 'hair') return NONE;
  switch (field) {
    case 'face': return svg('26 26 48 44', head(l) + face(l));
    case 'hair': return svg(id === 'hair_long' || id === 'hair_braids' ? '8 14 84 84' : '14 8 72 68', hairBack(l) + head(l) + face({ ...l, face: 'smile' }) + hairFront(l));
    case 'hat': return svg('12 -4 76 78', head(l) + face({ ...l, face: 'smile' }) + hat(l));
    case 'glasses': return svg('26 26 48 44', head(l) + `<path d="M45 60q5 3 10 0" fill="none" stroke="${luma(l.skinColor) < 0.42 ? '#fff1e6' : INK}" stroke-width="2.4" stroke-linecap="round"/>` + glasses(l));
    case 'back': return svg('-4 40 108 104', back(l));
    case 'pattern': return svg('10 64 80 48', [14, 73].map(x => `<rect x="${x}" y="68" width="13" height="20" rx="4" ${f(l.shirtColor)}/>`).join('') + pattern(l));
  }
}

export const LOGO = svg('0 0 64 64', '<path fill="#ff6fb5" d="M32 3l26 14-26 14L6 17z"/><path fill="#ffb1d6" d="M32 3l26 14H32z"/><path fill="#3aa0ff" d="M6 17l26 14v30L6 47z"/><path fill="#2ed3c6" d="M6 17l26 44L6 47z"/><path fill="#ffd23f" d="M58 17L32 31v30l26-14z"/><path fill="#ff8a3d" d="M58 17v30L32 61z"/>');

const stroke = (d: string, extra = '') => svg('0 0 24 24', `<path d="${d}" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>${extra}`);
const fill = (inner: string) => svg('0 0 24 24', `<g fill="currentColor">${inner}</g>`);
export const ICON = {
  skins: fill('<rect x="8" y="1.5" width="8" height="7" rx="2"/><rect x="7" y="10" width="10" height="7" rx="1.5"/><rect x="2.5" y="10" width="3.5" height="7" rx="1.5"/><rect x="18" y="10" width="3.5" height="7" rx="1.5"/><rect x="7" y="18" width="4.5" height="5" rx="1"/><rect x="12.5" y="18" width="4.5" height="5" rx="1"/>'),
  face: stroke('M6 3h12a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3ZM8.500 9v1M15.500 9v1M8 14.500q4 3.500 8 0'),
  hair: fill('<path d="M3 21V11Q3 2 12 2t9 9v10h-4.500v-9q-4 0-6-3-1.500 3-3 3v9Z"/>'),
  clothes: fill('<path d="M8 2 1.500 6 4 11l2.500-1V21.500h11V10l2.500 1 2.500-5L16 2q-4 4-8 0Z"/>'),
  extras: fill('<path d="M2 19V6l5.500 5L12 3l4.500 8L22 6v13Z"/>'),
  dice: stroke('M6 3h12a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3Z', '<g fill="currentColor"><circle cx="8" cy="8" r="1.8"/><circle cx="16" cy="8" r="1.8"/><circle cx="12" cy="12" r="1.8"/><circle cx="8" cy="16" r="1.8"/><circle cx="16" cy="16" r="1.8"/></g>'),
  magic: fill('<path d="M10 3l2.200 6.300L18.500 11.500l-6.300 2.200L10 20l-2.200-6.300L1.500 11.500l6.300-2.200ZM19 1.500l1 2.700 2.700 1-2.700 1-1 2.700-1-2.700-2.700-1 2.700-1ZM19 16l.9 2.300 2.300.9-2.300.9L19 22.400l-.9-2.300-2.300-.9 2.300-.9Z"/>'),
  undo: stroke('M8 4 3.500 8.500 8 13M4 8.500h10a5.500 5.500 0 0 1 0 11H8'),
  play: fill('<path d="M6 3.500q0-2 2-1l12 8q1.500 1.500 0 3l-12 8q-2 1-2-1Z"/>'),
  people: fill('<rect x="4.5" y="3" width="8" height="8" rx="2"/><path d="M1.500 21v-4.500a4 4 0 0 1 4-4h6a4 4 0 0 1 4 4V21Z"/><rect x="15" y="5" width="6" height="6" rx="1.8"/><path d="M17.500 21h5v-4.500a4 4 0 0 0-4-4h-1.300q.8 1.500.8 3.500Z"/>'),
  help: stroke('M8 8.500a4 4 0 1 1 5.800 3.600Q12 13 12 15', '<circle cx="12" cy="19.5" r="1.8" fill="currentColor"/>'),
  pause: fill('<rect x="5" y="4" width="5" height="16" rx="1.5"/><rect x="14" y="4" width="5" height="16" rx="1.5"/>'),
  star: svg('0 0 24 24', `<path d="${starPath(12, 12.5, 11, 0.55)}" fill="#ffd23f" stroke="#b27500" stroke-width="1.5" stroke-linejoin="round"/>`),
  save: stroke('M12 3v11M7.500 10 12 14.500 16.500 10M4 16v4h16v-4'),
  pencil: stroke('M4 20l1-4.500L16 4.500l3.500 3.500-11 11ZM13.500 7l3.500 3.500'),
  copy: stroke('M9 8h11v12H9ZM5 15.500H4V4h11.500v1'),
  trash: stroke('M4 6.500h16M9 6V3.500h6V6M6 6.500 7 20.500h10l1-14M10 10.500v6M14 10.500v6'),
  close: stroke('M6 6l12 12M18 6 6 18'),
  sound: stroke('M15.500 8.500q3 3.500 0 7M18.500 5.500q5.500 6.500 0 13', '<path d="M2.500 9h4L12 4.500v15L6.500 15h-4Z" fill="currentColor"/>'),
  mute: stroke('M16 9.500l5 5M21 9.500l-5 5', '<path d="M2.500 9h4L12 4.500v15L6.500 15h-4Z" fill="currentColor"/>'),
  full: stroke('M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5'),
  jump: stroke('M12 20V5M5 11.500 12 4.500l7 7'),
  turn: stroke('M4 12a8 4 0 1 0 3-3.100M7.500 5 6.500 9l4 1'),
  plus: stroke('M12 5v14M5 12h14'),
  build: fill('<path d="M5.500 8.500Q8 3 14 3l-1 1.500q-.8 1.500.5 2.800l1 1 4.500-1 2.500 4-3.500 3.500-3.500-3-1-1.300L6.300 21a2.200 2.200 0 0 1-3.300-3L11 10 9 8Z"/>'),
  cube: stroke('M12 2.500 20.500 7v10L12 21.500 3.500 17V7ZM3.500 7 12 11.500 20.500 7M12 11.500v10'),
  sofa: fill('<path d="M5 10V7.500A3.500 3.500 0 0 1 8.500 4h7A3.500 3.500 0 0 1 19 7.500V10q-2.500.5-2.500 3v1h-9v-1q0-2.500-2.500-3Z"/><path d="M3.700 11.500a2 2 0 0 1 2.300 2V16h12v-2.500a2 2 0 1 1 3.500 1.300V19H19.500v2H17v-2H7v2H4.500v-2H2.500v-4.200a2 2 0 0 1 1.200-3.300Z"/>'),
  house: stroke('M2.500 11.500 12 3.500l9.500 8M5 9.500V20.500h14V9.500M10 20.500v-6h4v6'),
  rotate: stroke('M19.500 13a7.500 7.500 0 1 1-2.500-6.600M18 2.500v4.500h-4.500'),
  remove: stroke('M6 3h12a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3ZM8.500 8.500l7 7M15.500 8.500l-7 7'),
  check: stroke('M4.500 12.500 10 18 19.500 7'),
  lock: stroke('M8 11V7.500a4 4 0 0 1 8 0V11', '<rect x="4.500" y="10.500" width="15" height="11" rx="2.500" fill="currentColor"/>'),
  flag: stroke('M5 21.500V3.500', '<path d="M5 3.500h14.500L16 9l3.500 5.500H5Z" fill="currentColor" stroke="currentColor" stroke-width="1.500" stroke-linejoin="round"/>'),
  book: stroke('M12 6.500Q8.500 4 3 4.500v14q5.500-.5 9 2 3.500-2.500 9-2v-14Q15.500 4 12 6.500ZM12 6.500v14'),
  tap: stroke('M9 13V5a2 2 0 0 1 4 0v5.500l4.500 1.200q2.300.7 1.900 3L18.300 21H10l-5-6q-1-2 1-2.500Z'),
  search: stroke('M10.500 4a6.500 6.500 0 1 0 0 13 6.500 6.500 0 0 0 0-13ZM15.500 15.500l5 5'),
  needle: svg('0 0 24 24', '<path d="M12 2 20.500 21 12 16.500 3.500 21Z" fill="#ffd23f" stroke="#fff" stroke-width="1.500" stroke-linejoin="round"/>'),
};

const pose = (limbs: string, extra = '', y = 0) => svg('0 0 32 32', `<g transform="translate(0 ${y})"><rect x="12" y="4" width="8" height="7.5" rx="2" fill="currentColor"/><path d="${limbs}" fill="none" stroke="currentColor" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/></g><path d="${extra}" fill="none" stroke="var(--spark)" stroke-width="2.4" stroke-linecap="round"/>`);
export const EMOTE_ICON: Record<EmoteId, string> = {
  wave: pose('M16 14v7M16 15l-6 4M16 15l7-5M16 21l-3 7M16 21l3 7', 'M24 3q3 1 4 4M22 5.500q2 .5 2.500 2.500'),
  dance: pose('M16 14l1 7M16 15l-6-4M16 15l6 3 3-4M17 21l-5 2 1 5M17 21l4 7', 'M4 6v7M4 6l4-1M27 21v6'),
  jump: pose('M16 14v6M16 15l-7-5M16 15l7-5M16 20l-5 3 1 3M16 20l5 3-1 3', 'M10 30.500h12', -2),
  spin: pose('M16 14v7M9 15h14M16 21l-2 7M16 21l2 7', 'M4 20q2 5 7 6M28 20q-2 5-7 6M28 20l1 4M28 20l-3.500 1.500'),
};
