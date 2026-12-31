import { BACKS, DEFAULT_LOOK, FACES, GLASSES, HAIRS, HATS, PATTERNS } from '../data/catalog';
import type { AvatarLook } from '../types';
import { cleanName, inventName, nameError } from './names';

const KEY = 'iriblocks.v1';
export const MAX_SAVED = 6;
export interface Saved { id: string; look: AvatarLook }
export interface Store { current: AvatarLook; saved: Saved[] }

const IDS = { face: FACES, hair: HAIRS, hat: HATS, glasses: GLASSES, back: BACKS, pattern: PATTERNS } as const;
const HEX = ['skinColor', 'hairColor', 'hatColor', 'glassesColor', 'backColor', 'shirtColor', 'shirtColor2', 'pantsColor', 'shoesColor'] as const;

const isObj = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);
export const newId = () => Date.now().toString(36) + Math.random().toString(36).slice(2, 8);

/** Conserva lo que sea válido y completa el resto con el look por defecto. */
export function sanitizeLook(raw: unknown): AvatarLook {
  const src = isObj(raw) ? raw : {};
  const out: Record<string, string> = { ...DEFAULT_LOOK };
  for (const [k, list] of Object.entries(IDS)) {
    const v = src[k];
    if (typeof v === 'string' && Object.hasOwn(list, v)) out[k] = v;
  }
  for (const k of HEX) {
    const v = src[k];
    if (typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v)) out[k] = v.toLowerCase();
  }
  const name = typeof src.name === 'string' ? cleanName(src.name) : '';
  out.name = nameError(name) ? inventName() : name;
  return out as unknown as AvatarLook;
}

export function load(): Store {
  let data: unknown = null;
  try { data = JSON.parse(localStorage.getItem(KEY) ?? 'null'); } catch { /* dañado o sin acceso */ }
  if (!isObj(data) || data.version !== 1) data = {};
  const d = data as Record<string, unknown>;
  const seen = new Set<string>();
  const saved: Saved[] = [];
  for (const s of Array.isArray(d.saved) ? d.saved : []) {
    if (saved.length === MAX_SAVED) break;
    if (!isObj(s) || !isObj(s.look)) continue;
    const id = typeof s.id === 'string' && s.id && !seen.has(s.id) ? s.id : newId();
    seen.add(id);
    saved.push({ id, look: sanitizeLook(s.look) });
  }
  return { current: sanitizeLook(d.current), saved };
}

export function save(s: Store): boolean {
  try {
    localStorage.setItem(KEY, JSON.stringify({ version: 1, current: s.current, saved: s.saved }));
    return true;
  } catch { return false; }
}

export function onExternalChange(fn: () => void) {
  addEventListener('storage', e => { if (e.key === KEY) fn(); });
}
