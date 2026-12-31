// Modo construcción: barra de nueve casillas, herramientas, inventario y pistas de la primera vez.
import { PREFABS, blockThumb } from '../build/Voxels';
import { BLOCKS, BLOCK_CATS, FURNITURE, FURNITURE_BY_ID, FURNITURE_CATS, MAX_BLOCKS, MAX_FURNITURE, type FurnitureDef } from '../data/build';
import { COLORS } from '../data/catalog';
import type { BuildSelection, BuildState, UICallbacks } from '../types';
import { ICON, cube, luma } from './art';
import { BLOCK_COLORS, COLOR_NAMES } from './colors';
import { h, icon } from './dom';
import { drawPrefab } from './preview';
import { sound } from './sound';

export interface BuildKeys {
  /** Elige una casilla de la barra: 0 = tecla 1 … 8 = tecla 9 (como Input.onEmoteKey). */
  pickSlot(n: number): void;
  /** Tecla I. */
  toggleInventory(): void;
  /** Tecla X: entra o sale de "quitar" recordando la casilla. */
  toggleRemove(): void;
}
type Item = Exclude<BuildSelection, { tool: 'remove' }>;

const SLOTS = 9;
const KEY = 'iriblocks.hotbar';
const HINT_KEY = 'iriblocks.buildHints';
const START: Item[] = [
  { tool: 'block', id: 'planks' }, { tool: 'block', id: 'brick' }, { tool: 'block', id: 'white' }, { tool: 'block', id: 'glass' }, { tool: 'block', id: 'roof_red_stairs' },
  { tool: 'block', id: 'grass' }, { tool: 'block', id: 'lamp' }, { tool: 'furniture', id: 'door', color: '#ff8a3d' }, { tool: 'furniture', id: 'bed_single', color: '#8c5bff' },
];
/** Quién enseña a conseguir cada premio (id de misión → pista). */
const PRIZES: Record<string, { who: string; how: string }> = {
  playa: { who: 'Coral', how: 'Completa la misión de Coral, en la playa' },
  bosque: { who: 'Profe Musgo', how: 'Completa la misión del Profe Musgo, en el bosque' },
  cerro: { who: 'Abuela Ámbar', how: 'Completa la misión de la Abuela Ámbar, en el cerro' },
  torre: { who: 'Capitán Nube', how: 'Completa la misión del Capitán Nube, en la torre' },
  estrellas: { who: 'Todas las estrellas', how: 'Encuentra todas las estrellas de la isla' },
};
const HINTS = {
  mouse: ['Haz clic donde quieras poner tu bloque', '¿Te equivocaste? Clic derecho para quitar', 'Mantén el clic y arrastra para mirar'],
  touch: ['Toca donde quieras poner tu bloque', '¿Te equivocaste? Toca Quitar y luego el bloque', 'Arrastra el dedo para mirar'],
};
const BLOCK_BY_ID = new Map<string, (typeof BLOCKS)[number]>(BLOCKS.map(d => [d.id, d]));
const labelOf = (i: Item) => (i.tool === 'block' ? BLOCK_BY_ID.get(i.id) : FURNITURE_BY_ID.get(i.id))?.label ?? i.id;
const same = (a: BuildSelection, b: BuildSelection) => a.tool === b.tool && (a.tool === 'remove' || (a.id === (b as Item).id && (a as { color?: string }).color === (b as { color?: string }).color));
const plain = (s: string) => s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
const num = (n: number) => n.toLocaleString('es-CO');

function validItem(raw: unknown): Item | null {
  const o = raw as { tool?: unknown; id?: unknown; color?: unknown } | null;
  if (typeof o !== 'object' || !o || typeof o.id !== 'string') return null;
  if (o.tool === 'block') return BLOCK_BY_ID.has(o.id) ? { tool: 'block', id: o.id } : null;
  const d = o.tool === 'furniture' ? FURNITURE_BY_ID.get(o.id) : undefined;
  return d ? { tool: 'furniture', id: d.id, color: typeof o.color === 'string' && /^#[0-9a-f]{6}$/.test(o.color) ? o.color : d.color } : null;
}
function loadSlots(): Item[] {
  let raw: unknown = null;
  try { raw = JSON.parse(localStorage.getItem(KEY) ?? 'null'); } catch { /* dañado o sin acceso */ }
  return START.map((d, i) => (Array.isArray(raw) && validItem(raw[i])) || d);
}
const store = (key: string, v: string) => { try { localStorage.setItem(key, v); } catch { /* solo esta sesión */ } };

/** Miniatura con repuesto dibujado si la imagen falta. */
function pic(item: { tool: 'block' | 'furniture'; id: string }) {
  const el = h('span', { class: 'ib-pic' });
  const spare = () => {
    if (item.tool === 'block') el.innerHTML = cube(BLOCK_COLORS[item.id] ?? '#c9ced8');
    else { el.innerHTML = ICON.sofa; el.style.color = FURNITURE_BY_ID.get(item.id)?.color ?? '#5b6275'; el.classList.add('spare'); }
  };
  let src = '';
  try { src = item.tool === 'block' ? blockThumb(item.id) : `${import.meta.env.BASE_URL}thumbs/${item.id}.webp`; } catch { /* sin miniatura */ }
  if (!src) { spare(); return el; }
  const img = h('img', { alt: '', draggable: 'false', decoding: 'async', loading: item.tool === 'block' ? 'eager' : 'lazy', onerror: spare });
  img.src = src;
  el.append(img);
  return el;
}

export function createBuild(cb: UICallbacks, ctx: { click(): void; toast(m: string): void; /** El juego está en pantalla y nada lo tapa. */ live(): boolean; touch(): boolean; onLayout(building: boolean, open: boolean): void }) {
  const { click } = ctx;
  const slots = loadSlots();
  let cur = 0, removing = false, state: BuildState | null = null, open = false;
  let unlocked: ReadonlySet<string> = new Set();
  const isOpen = (d: FurnitureDef) => !d.unlock || unlocked.has(d.id) || unlocked.has(d.unlock);

  // ---------- Barra ----------
  const cells = slots.map((_, i) => {
    const el = h('button', { class: 'ib-slot', type: 'button', onclick: () => { click(); choose(i); } });
    return { el, shown: null as Item | null };
  });
  const hotbar = h('div', { class: 'ib-hotbar', role: 'group', 'aria-label': 'Tus casillas' }, ...cells.map(c => c.el));
  const tool = (label: string, key: string, svg: string, cls: string, fn: () => void) =>
    h('button', { class: `ib-btn ib-tool ${cls}`, type: 'button', title: `${label} (${key})`, onclick: () => { click(); fn(); } }, icon(svg), h('span', { text: label }), h('kbd', { text: key, 'aria-hidden': 'true' }));
  const invBtn = tool('Más', 'I', ICON.cube, 'ib-more', () => toggle());
  invBtn.setAttribute('aria-label', 'Abrir inventario');
  invBtn.setAttribute('aria-expanded', 'false');
  const removeBtn = tool('Quitar', 'X', ICON.remove, 'ib-remove', () => toggleRemove());
  const undoBtn = tool('Deshacer', 'Ctrl Z', ICON.undo, 'ib-undo', () => { if (state?.canUndo) cb.onBuildUndo(); });
  const bar = h('div', { class: 'ib-bb' }, hotbar, h('div', { class: 'ib-tools', role: 'group', 'aria-label': 'Herramientas' }, invBtn, removeBtn, tool('Girar', 'R', ICON.rotate, '', () => cb.onBuildRotate()), undoBtn));
  const blocksText = h('span'), furnText = h('span');
  const counter = h('div', { class: 'ib-chip ib-count', role: 'img' }, icon(ICON.cube), blocksText, icon(ICON.sofa), furnText);

  const label = h('div', { class: 'ib-item-name', 'aria-hidden': 'true' });
  let labelTimer = 0;
  function announce(text: string) {
    label.textContent = text;
    label.classList.add('on');
    clearTimeout(labelTimer);
    labelTimer = window.setTimeout(() => label.classList.remove('on'), 1600);
  }

  function syncBar() {
    cells.forEach((c, i) => {
      const it = slots[i];
      if (!c.shown || !same(c.shown, it)) {
        c.shown = it;
        const own = it.tool === 'furniture' && it.color !== FURNITURE_BY_ID.get(it.id)?.color;
        c.el.replaceChildren(pic(it), h('kbd', { text: i + 1, 'aria-hidden': 'true' }));
        if (own) c.el.append(h('i', { class: 'ib-dot', style: `background:${it.color}` }));
        c.el.title = `${labelOf(it)} (${i + 1})`;
        c.el.setAttribute('aria-label', `Casilla ${i + 1}: ${labelOf(it)}`);
      }
      c.el.setAttribute('aria-pressed', String(i === cur && !removing));
    });
    removeBtn.setAttribute('aria-pressed', String(removing));
  }
  function sync() { syncBar(); if (open) syncPanel(); }

  const selection = (): BuildSelection => (removing ? { tool: 'remove' } : { ...slots[cur] });
  function commit(name = true) {
    sync();
    if (name) announce(removing ? 'Quitar' : labelOf(slots[cur]));
    cb.onBuildSelect(selection());
  }
  function choose(i: number) {
    cur = i;
    removing = false;
    commit();
  }
  function put(item: Item) {
    slots[cur] = item;
    removing = false;
    store(KEY, JSON.stringify(slots));
    commit();
  }
  function toggleRemove() {
    removing = !removing;
    commit();
  }
  /** Acepta la selección del integrador; si es una pieza que no está en la barra, ocupa la casilla actual. */
  function adopt(sel: BuildSelection) {
    if (same(sel, selection())) return;
    removing = sel.tool === 'remove';
    if (sel.tool !== 'remove' && !same(sel, slots[cur])) {
      const i = slots.findIndex(s => same(s, sel));
      if (i >= 0) cur = i; else { slots[cur] = { ...sel }; store(KEY, JSON.stringify(slots)); }
    }
    sync();
  }

  // ---------- Pistas de la primera vez ----------
  let step = 0, hintTimer = 0;
  try { step = localStorage.getItem(HINT_KEY) ? 9 : 0; } catch { /* se muestran cada vez */ }
  const hintText = h('span');
  const hint = h('button', { class: 'ib-hint', type: 'button', hidden: true, onclick: () => { click(); nextHint(); } }, hintText, h('b', { text: 'Entendido' }));
  function nextHint() {
    step++;
    if (step >= HINTS.mouse.length) store(HINT_KEY, '1');
    syncHint();
  }
  function syncHint() {
    clearTimeout(hintTimer);
    const text = HINTS[ctx.touch() ? 'touch' : 'mouse'][step];
    hint.hidden = !state || open || !text;
    if (hint.hidden) return;
    hintText.textContent = text;
    if (step) hintTimer = window.setTimeout(nextHint, 12000);
  }

  // ---------- Inventario ----------
  interface Tile { el: HTMLElement; cat: string; words: string; sync(): void }
  let filled = false;
  const searchBox = h('input', { class: 'ib-input ib-search', type: 'search', placeholder: 'Buscar', 'aria-label': 'Buscar piezas', autocomplete: 'off', spellcheck: 'false', enterkeyhint: 'done', oninput: () => filter() });
  for (const t of ['keydown', 'keyup', 'keypress'] as const) searchBox.addEventListener(t, e => e.stopPropagation());
  searchBox.addEventListener('keydown', e => { if (e.key === 'Enter' && !e.isComposing) searchBox.blur(); });
  const empty = h('p', { class: 'ib-note ib-none', hidden: true, 'aria-live': 'polite', text: 'No hay piezas con ese nombre. Prueba con otra palabra.' });

  function section(cats: Record<string, string>) {
    let cat = '';
    const tiles: Tile[] = [];
    const grid = h('div', { class: 'ib-tiles ib-pieces' });
    const chips = [['', 'Todo'], ...Object.entries(cats)].map(([id, text]) => {
      const el = h('button', { class: 'ib-filter', type: 'button', text, 'aria-pressed': String(!id), onclick: () => { click(); cat = id; for (const c of chips) c.el.setAttribute('aria-pressed', String(c.id === id)); filter(); grid.parentElement!.scrollTop = 0; } });
      return { id, el };
    });
    return { tiles, grid, get cat() { return cat; }, chips: h('div', { class: 'ib-filters', role: 'group', 'aria-label': 'Categorías' }, ...chips.map(c => c.el)) };
  }
  const blocks = section(BLOCK_CATS), furniture = section(FURNITURE_CATS);
  const houses = h('div', { class: 'ib-houses' });

  function fill() {
    filled = true;
    for (const d of BLOCKS) {
      const el = h('button', { class: 'ib-tile', type: 'button', onclick: () => { click(); put({ tool: 'block', id: d.id }); } }, pic({ tool: 'block', id: d.id }), h('span', { class: 'ib-tile-text', text: d.label }));
      blocks.tiles.push({ el, cat: d.cat, words: plain(d.label), sync() { const s = slots[cur]; el.setAttribute('aria-pressed', String(!removing && s.tool === 'block' && s.id === d.id)); } });
    }
    for (const d of FURNITURE) {
      const prize = d.unlock ? PRIZES[d.unlock] ?? { who: 'Premio', how: 'Completa más misiones' } : null;
      const text = h('span', { class: 'ib-tile-text', text: d.label });
      const el = h('button', {
        class: 'ib-tile', type: 'button',
        onclick: () => {
          if (isOpen(d)) { click(); put({ tool: 'furniture', id: d.id, color: d.color }); return; }
          sound.play('error');
          el.classList.remove('nope');
          void el.offsetWidth;
          el.classList.add('nope');
          ctx.toast(`${d.label}: ${prize!.how[0].toLowerCase()}${prize!.how.slice(1)}.`);
        },
      }, pic({ tool: 'furniture', id: d.id }), text);
      if (prize) el.append(h('span', { class: 'ib-lock' }, icon(ICON.lock)), h('span', { class: 'ib-prize', text: prize.who }));
      furniture.tiles.push({
        el, cat: d.cat, words: plain(d.label), sync() {
          const s = slots[cur], ok = isOpen(d);
          el.setAttribute('aria-pressed', String(!removing && s.tool === 'furniture' && s.id === d.id));
          if (!prize) return;
          el.classList.toggle('locked', !ok);
          el.setAttribute('aria-disabled', String(!ok));
          el.setAttribute('aria-label', ok ? d.label : `${d.label}, bloqueado. ${prize.how}.`);
        },
      });
    }
    blocks.grid.append(...blocks.tiles.map(t => t.el));
    furniture.grid.append(...furniture.tiles.map(t => t.el));
    renderHouses();
  }

  /** Cambia el contenido de la tarjeta por una pregunta de sí o no; al responder vuelve a pintarla. */
  function ask(card: HTMLElement, text: string, yes: string, danger: boolean, fn: () => void, back: () => void) {
    const no = h('button', { class: 'ib-btn', type: 'button', text: 'Mejor no', onclick: () => { click(); back(); } });
    card.replaceChildren(h('p', { class: 'ib-ask', role: 'alert', text }), h('div', { class: 'ib-row' }, no,
      h('button', { class: `ib-btn ${danger ? 'ib-danger' : 'ib-primary'}`, type: 'button', text: yes, onclick: () => { click(); back(); close(); fn(); } })));
    no.focus();
    card.scrollIntoView({ block: 'nearest' });
  }
  function renderHouses() {
    houses.replaceChildren(
      h('p', { class: 'ib-note', text: 'Elige una casa lista y después cámbiala como quieras. Aparece en tu parcela.' }),
      ...(PREFABS.length ? PREFABS.map(p => {
        const card = h('div', { class: 'ib-house', 'data-house': p.id }), cv = h('canvas', { 'aria-hidden': 'true' });
        drawPrefab(cv, p, 180, 132);
        const paint = () => card.replaceChildren(cv, h('div', { class: 'ib-house-text' }, h('strong', { text: p.label }), h('p', { text: p.description }),
          h('span', { class: 'ib-house-size', text: `${p.size[0]} × ${p.size[2]} bloques` }),
          h('button', { class: 'ib-btn ib-use', type: 'button', text: 'Construir', 'aria-label': `Construir ${p.label}`, onclick: () => { click(); ask(card, `¿Construir «${p.label}»? Reemplaza todo lo que hay en tu parcela.`, 'Sí, construir', false, () => cb.onPrefab(p.id), paint); } })));
        paint();
        return card;
      }) : [h('p', { class: 'ib-note', text: 'Pronto habrá casas listas para elegir.' })]), clearBox());
  }
  function clearBox() {
    const box = h('div', { class: 'ib-clear' });
    const paint = () => box.replaceChildren(h('p', { class: 'ib-note', text: '¿Quieres empezar de cero?' }),
      h('button', { class: 'ib-btn', type: 'button', onclick: () => { click(); ask(box, '¿Borrar todo lo que construiste en tu parcela?', 'Sí, borrar todo', true, () => cb.onClearLot(), paint); } }, icon(ICON.trash), h('span', { text: 'Limpiar parcela' })));
    paint();
    return box;
  }

  const TABS = [
    { id: 'bloques', label: 'Bloques', ico: ICON.cube, top: blocks.chips as HTMLElement | null, kids: [blocks.grid] },
    { id: 'muebles', label: 'Muebles', ico: ICON.sofa, top: furniture.chips as HTMLElement | null, kids: [furniture.grid] },
    { id: 'casas', label: 'Casas', ico: ICON.house, top: null, kids: [houses] },
  ].map(t => ({
    ...t,
    btn: h('button', { class: 'ib-tab', type: 'button', role: 'tab', id: `ib-tab-${t.id}`, 'aria-controls': `ib-panel-${t.id}`, 'data-inv': t.id, onclick: () => { click(); show(t.id); } }, icon(t.ico), h('span', { text: t.label })),
    panel: h('div', { class: 'ib-tabpanel', role: 'tabpanel', id: `ib-panel-${t.id}`, 'aria-labelledby': `ib-tab-${t.id}` }, ...t.kids),
  }));
  let tab = 'bloques';
  const tablist = h('div', {
    class: 'ib-inv-tabs', role: 'tablist', 'aria-label': 'Inventario',
    onkeydown: (e: KeyboardEvent) => {
      const d = e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0;
      if (!d) return;
      e.preventDefault();
      e.stopPropagation();
      const t = TABS[(TABS.findIndex(o => o.id === tab) + d + TABS.length) % TABS.length];
      show(t.id);
      t.btn.focus();
    },
  }, ...TABS.map(t => t.btn));
  const finder = h('div', { class: 'ib-finder' }, h('label', { class: 'ib-find' }, icon(ICON.search), searchBox), blocks.chips, furniture.chips);

  // Color del mueble elegido
  const colorName = h('span'), swatches = h('div', { class: 'ib-swatches' });
  const colorRow = h('div', { class: 'ib-inv-colors', role: 'group', 'aria-label': 'Color del mueble', hidden: true }, colorName, swatches);
  let colorsFor = '';
  function syncColors() {
    const s = slots[cur], on = tab === 'muebles' && !removing && s.tool === 'furniture';
    colorRow.hidden = !on;
    if (!on) return;
    const d = FURNITURE_BY_ID.get(s.id)!;
    if (colorsFor !== s.id) {
      colorsFor = s.id;
      colorName.textContent = `Color: ${d.label}`;
      swatches.replaceChildren(...[d.color, ...COLORS.filter(c => c !== d.color)].map((c, i) => {
        const name = `${COLOR_NAMES[c] ?? 'Color'}${i ? '' : ' (original)'}`;
        return h('button', { class: `ib-swatch${luma(c) > 0.6 ? ' light' : ''}`, type: 'button', style: `--c:${c}`, 'data-color': c, title: name, 'aria-label': name, onclick: () => { click(); const now = slots[cur]; if (now.tool === 'furniture') put({ ...now, color: c }); } });
      }));
      swatches.scrollLeft = 0;
    }
    for (const b of swatches.children) b.setAttribute('aria-pressed', String((b as HTMLElement).dataset.color === s.color));
  }

  const panel = h('section', { class: 'ib-panel ib-inv', 'aria-label': 'Inventario', hidden: true },
    h('div', { class: 'ib-inv-head' }, tablist, h('button', { class: 'ib-btn ib-square', type: 'button', 'aria-label': 'Cerrar inventario', title: 'Cerrar (I)', onclick: () => { click(); close(); } }, icon(ICON.close))),
    finder, h('div', { class: 'ib-panels' }, ...TABS.map(t => t.panel), empty), colorRow);

  function show(id: string) {
    tab = id;
    for (const t of TABS) {
      const on = t.id === id;
      t.btn.setAttribute('aria-selected', String(on));
      t.btn.tabIndex = on ? 0 : -1;
      t.panel.hidden = !on;
      if (t.top) t.top.hidden = !on;
    }
    finder.hidden = id === 'casas';
    filter();
    syncPanel();
  }
  function filter() {
    if (tab === 'casas') { empty.hidden = true; return; }
    const s = tab === 'bloques' ? blocks : furniture, q = plain(searchBox.value.trim());
    let n = 0;
    // Al escribir se busca en todas las categorías.
    for (const t of s.tiles) { const on = q ? t.words.includes(q) : !s.cat || t.cat === s.cat; t.el.hidden = !on; if (on) n++; }
    s.chips.classList.toggle('off', !!q);
    empty.hidden = n > 0;
  }
  function syncPanel() {
    for (const t of tab === 'bloques' ? blocks.tiles : furniture.tiles) t.sync();
    syncColors();
  }
  function toggle(fromKeyboard = false) {
    if (open) { close(); return; }
    if (!state || !ctx.live()) return;
    if (!filled) fill();
    open = true;
    panel.hidden = false;
    invBtn.setAttribute('aria-expanded', 'true');
    ctx.onLayout(true, true);
    show(tab);
    syncHint();
    if (fromKeyboard) TABS.find(t => t.id === tab)!.btn.focus();
  }
  function close() {
    if (!open) return false;
    open = false;
    if (panel.contains(document.activeElement)) (document.activeElement as HTMLElement).blur();
    panel.hidden = true;
    invBtn.setAttribute('aria-expanded', 'false');
    if (searchBox.value) { searchBox.value = ''; filter(); }
    ctx.onLayout(!!state, false);
    syncHint();
    return true;
  }
  invBtn.addEventListener('keydown', e => { if (e.key === 'Enter' && !e.repeat) { e.preventDefault(); toggle(true); } });

  return {
    bar, panel, counter, label, hint, close, toggle, toggleRemove,
    get building() { return !!state; },
    get open() { return open; },
    pick(i: number) { if (state && i >= 0 && i < SLOTS && ctx.live()) choose(i); },
    canUse: () => !!state && ctx.live(),
    refreshHint: syncHint,
    setUnlocked(ids: ReadonlySet<string>) {
      unlocked = new Set(ids);
      if (open) syncPanel(); else for (const t of furniture.tiles) t.sync();
    },
    set(next: BuildState | null) {
      const prev = state;
      state = next && { ...next };
      if (!next) {
        if (!prev) return;
        close();
        label.classList.remove('on');
        ctx.onLayout(false, false);
        syncHint();
        return;
      }
      if (!prev || prev.blocks !== next.blocks || prev.furniture !== next.furniture) {
        blocksText.textContent = `${num(next.blocks)}/${num(MAX_BLOCKS)}`;
        furnText.textContent = `${num(next.furniture)}/${num(MAX_FURNITURE)}`;
        counter.setAttribute('aria-label', `${next.blocks} de ${MAX_BLOCKS} bloques y ${next.furniture} de ${MAX_FURNITURE} muebles`);
        counter.classList.toggle('full', next.blocks >= MAX_BLOCKS * 0.95 || next.furniture >= MAX_FURNITURE * 0.95);
      }
      if (prev?.canUndo !== next.canUndo) undoBtn.setAttribute('aria-disabled', String(!next.canUndo));
      if (!prev) {
        ctx.onLayout(true, false);
        syncBar();
        syncHint();
        // Al entrar manda la barra: el integrador puede no saber qué había en ella.
        if (!same(next.selection, selection())) {
          if (next.selection.tool !== 'remove' && slots.some(s => same(s, next.selection))) adopt(next.selection);
          else commit(false);
        }
        return;
      }
      const total = next.blocks + next.furniture - prev.blocks - prev.furniture;
      if ((step === 0 && total > 0) || (step === 1 && total < 0)) nextHint();
      if (!same(prev.selection, next.selection)) adopt(next.selection);
    },
  };
}
