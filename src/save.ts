/** Partida guardada en este navegador: construcción, historia y estrellas. */
const KEY = 'iriblocks.mundo.v1';
export interface SaveData { blocks: unknown; furniture: unknown; story: unknown; stars: number[]; introSeen: boolean }

export function loadGame(): SaveData {
  let d: Record<string, unknown> = {};
  try {
    const raw: unknown = JSON.parse(localStorage.getItem(KEY) ?? 'null');
    if (raw && typeof raw === 'object' && (raw as { version?: unknown }).version === 1) d = raw as Record<string, unknown>;
  } catch { /* dañada o sin acceso: se empieza de nuevo */ }
  return {
    blocks: d.blocks ?? [], furniture: d.furniture ?? [], story: d.story ?? null, introSeen: d.introSeen === true,
    stars: Array.isArray(d.stars) ? d.stars.filter((n): n is number => Number.isInteger(n) && n >= 0) : [],
  };
}

/** Agrupa los cambios y guarda como mucho una vez por segundo, y siempre al salir. */
export function autosave(collect: () => SaveData, onError: () => void) {
  let timer = 0, dirty = false, warned = false;
  const flush = () => {
    clearTimeout(timer);
    timer = 0;
    if (!dirty) return;
    dirty = false;
    try { localStorage.setItem(KEY, JSON.stringify({ version: 1, ...collect() })); } catch { if (!warned) onError(); warned = true; }
  };
  addEventListener('pagehide', flush);
  document.addEventListener('visibilitychange', () => { if (document.hidden) flush(); });
  return () => {
    dirty = true;
    if (!timer) timer = window.setTimeout(flush, 1000);
  };
}
