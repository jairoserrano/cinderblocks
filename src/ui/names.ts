// Validación, filtro y generador de nombres.
export const NAME_MIN = 2;
export const NAME_MAX = 14;

// Solo se rechazan como palabra completa: "Penélope", "Vergara", "computadora" o "vehículo" son válidos.
const WORDS = new Set((
  'puta puto putas putos putita putito culo culos culero culera pene penes verga vergas mierda mierdas teta tetas coño coños polla pollas ' +
  'marica maricas maricon maricona joder jodete follar carajo pinche mamada mamadas mamon huevon guevon hpta hdp pajero pajera sexo semen ' +
  'vagina porno nazi zorra perra puton putona ojete chocha concha idiota tonta tonto ' +
  'shit shitty ass arse cock dick dicks cunt cum tits boobs penis sex slut whore rape rapist fag nude nudes damn pussy bastard'
).split(' '));
// Estas no aparecen dentro de palabras inocentes.
const PARTS = ['mierda', 'pendej', 'cabron', 'putamadre', 'hijueput', 'hijoput', 'hijodeput', 'malparid', 'gonorrea', 'gilipoll', 'chingad', 'chingar',
  'estupid', 'imbecil', 'maricon', 'prostitu', 'fuck', 'fck', 'bitch', 'nigger', 'nigga', 'asshole', 'bullshit', 'hitler', 'pornhub', 'whore'];

const DIGITS: Record<string, string> = { 0: 'o', 3: 'e', 4: 'a', 5: 's', 7: 't', 8: 'b', 9: 'g' };

function plain(s: string) {
  // La ñ se conserva: "cono" y "coño" no son lo mismo.
  return s.toLowerCase().replace(/ñ/g, '\u0001').normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/\u0001/g, 'ñ');
}

function variants(token: string): string[] {
  const set = new Set<string>();
  for (const t of [token, token.replace(/^\d+|\d+$/g, '')])
    for (const one of ['i', 'l']) {
      const v = t.replace(/\d/g, d => (d === '1' ? one : DIGITS[d] ?? d));
      set.add(v);
      set.add(v.replace(/(.)\1{2,}/g, '$1'));
    }
  return [...set];
}

export function isBlocked(name: string): boolean {
  const camel = name.replace(/(\p{Ll})(\p{Lu})/gu, '$1 $2');
  const split = (s: string) => plain(s).split(/[\s_-]+/).filter(Boolean);
  const tokens = split(name);
  // Letras o trozos separados: "p u t a", "mier-da".
  const joined = tokens.join('');
  if (variants(joined).some(v => WORDS.has(v))) return true;
  const all = tokens.every(t => t.length === 1) ? [...tokens, joined] : tokens;
  return [...all, ...split(camel)].some(t => variants(t).some(v => WORDS.has(v) || PARTS.some(p => v.includes(p))));
}

export const cleanName = (raw: string) => raw.normalize('NFC').trim().replace(/\s+/g, ' ');

/** Mensaje de error, o '' si el nombre (ya limpio) sirve. */
export function nameError(name: string): string {
  if (!name) return 'Ponle un nombre a tu personaje.';
  if (!/^[A-Za-zÀ-ÖØ-öø-ÿ0-9 _-]*$/.test(name)) return 'Usa solo letras, números, espacios, _ y -.';
  if (!/[A-Za-zÀ-ÖØ-öø-ÿ0-9]/.test(name)) return 'Agrega alguna letra o número.';
  if (name.length < NAME_MIN) return `Muy corto: usa al menos ${NAME_MIN} letras.`;
  if (name.length > NAME_MAX) return `Muy largo: máximo ${NAME_MAX} letras.`;
  if (isBlocked(name)) return 'Ese nombre no se puede usar. ¡Prueba con otro!';
  return '';
}

const A = ['Chispa', 'Nube', 'Pixel', 'Kiwi', 'Cometa', 'Mango', 'Prisma', 'Bruma', 'Tinta', 'Menta', 'Panda', 'Rayo', 'Cubo', 'Nutria', 'Eco', 'Zafiro', 'Colibrí', 'Lince'];
const B = ['Turbo', 'Lila', 'Veloz', 'Zum', 'Pop', 'Nova', 'Bum', 'Azul', 'Zen', 'Ninja', 'Pirata', 'Lunar', 'Feroz', 'Ámbar', 'Max'];

export const pick = <T,>(list: readonly T[]): T => list[Math.floor(Math.random() * list.length)];

export function inventName(not = ''): string {
  for (;;) {
    const n = `${pick(A)} ${pick(B)}`;
    if (n.length <= NAME_MAX && n !== not) return n;
  }
}
