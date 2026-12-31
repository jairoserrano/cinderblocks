import '@fontsource/fredoka/latin-500.css';
import '@fontsource/fredoka/latin-600.css';
import '@fontsource/fredoka/latin-700.css';
import './ui.css';
import './game.css';
import { BACKS, COLORS, FACES, GLASSES, HAIRS, HAIR_COLORS, HATS, PATTERNS, SKINS, SKIN_COLORS } from '../data/catalog';
import type { AvatarLook, EmoteId, IUI, UICallbacks } from '../types';
import { COLOR_NAMES } from './colors';
import { EMOTE_ICON, ICON, LOGO, figure, luma, thumb } from './art';
import { createBuild, type BuildKeys } from './build';
import { draw, h, icon } from './dom';
import { NAME_MAX, cleanName, inventName, nameError, pick } from './names';
import { sound } from './sound';
import { MAX_SAVED, load, newId, onExternalChange, save, type Saved } from './storage';
import { createDialogue, createIntro, createPrompt, createQuests, createWaypoint } from './story';
import { createTouch } from './touch';

export type { BuildKeys };

type OptField = 'face' | 'hair' | 'hat' | 'glasses' | 'back' | 'pattern';
type ColorField = 'skinColor' | 'hairColor' | 'hatColor' | 'glassesColor' | 'backColor' | 'shirtColor' | 'shirtColor2' | 'pantsColor' | 'shoesColor';
type Change = Partial<AvatarLook>;

// Camiseta, segundo color, pantalón, zapatos y accesorio: combinaciones que siempre se ven bien.
const PALETTES = [
  ['#2ed3c6', '#ffd23f', '#3d5afe', '#ffffff', '#ff6fb5'], ['#ff6fb5', '#ffffff', '#8c5bff', '#ffd23f', '#d65bff'],
  ['#ff8a3d', '#ffd23f', '#8a5a3c', '#ffffff', '#1fa971'], ['#23263a', '#2ed3c6', '#5b6275', '#2ed3c6', '#ff4d5e'],
  ['#8ddb4f', '#1fa971', '#8a5a3c', '#ffd23f', '#ff8a3d'], ['#3aa0ff', '#ffffff', '#23263a', '#ff4d5e', '#ffd23f'],
  ['#ffffff', '#ff4d5e', '#3d5afe', '#ff4d5e', '#3aa0ff'], ['#8c5bff', '#ffd23f', '#23263a', '#d65bff', '#2ed3c6'],
];
const EMOTES: { id: EmoteId; label: string }[] = [
  { id: 'wave', label: 'Saludar' }, { id: 'dance', label: 'Bailar' }, { id: 'jump', label: 'Brincar' }, { id: 'spin', label: 'Girar' },
];
const HINT = 'Escribe el que quieras. Mejor no uses tu nombre completo real.';
const UNDO_LIMIT = 60;
let uid = 0;

export function createUI(root: HTMLElement, cb: UICallbacks): IUI & { keys: BuildKeys } {
  const store = load();
  let look: AvatarLook = store.current;
  let screen: 'loading' | 'creator' | 'hud' = 'loading';
  let warnedStorage = false;

  const click = () => sound.play('click');
  const persist = () => {
    store.current = look;
    if (!save(store) && !warnedStorage) {
      warnedStorage = true;
      toast('Este navegador no deja guardar. Tu personaje durará hasta que cierres la página.');
    }
  };

  // ---------- Cambios y deshacer ----------
  const history: Change[] = [];
  let dragKey = '';
  const styleOf = (l: AvatarLook): Change => { const { name: _, ...rest } = l; return rest; };

  /** `drag` agrupa los cambios continuos del selector de color en un solo paso de deshacer. */
  function change(patch: Change, drag = '') {
    if (!drag || drag !== dragKey) {
      // Escribir el nombre no cuenta como paso, así que solo se guarda si este cambio lo toca.
      history.push('name' in patch ? { ...look } : styleOf(look));
      if (history.length > UNDO_LIMIT) history.shift();
    }
    dragKey = drag;
    apply(patch);
  }
  function apply(patch: Change) {
    look = { ...look, ...patch };
    if (patch.name !== undefined) {
      nameInput.value = patch.name;
      showNameError('');
    }
    refresh();
    persist();
    cb.onLookChange({ ...look });
  }
  function undo() {
    const prev = history.pop();
    dragKey = '';
    if (prev) apply(prev);
  }

  // ---------- Diálogos ----------
  const dialogs: { el: HTMLDialogElement; from: Element | null }[] = [];
  let paused = false;

  function dialog(title: string, cls: string, ...kids: Node[]) {
    const id = `ib-dlg-${++uid}`;
    const el = h('dialog', { class: `ib-dialog ${cls}`, 'aria-labelledby': id },
      h('div', { class: 'ib-dialog-head' },
        h('h2', { id, text: title, tabindex: -1 }),
        h('button', { class: 'ib-btn ib-square', type: 'button', 'aria-label': 'Cerrar', onclick: () => { click(); closeDialog(el); } }, icon(ICON.close))),
      h('div', { class: 'ib-dialog-body' }, ...kids));
    el.addEventListener('cancel', e => { if (e.target !== el) return; e.preventDefault(); closeDialog(el); });
    // Tocar fuera del cuadro lo cierra.
    el.addEventListener('pointerdown', e => {
      if (e.target !== el) return;
      const r = el.getBoundingClientRect();
      if (e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom) closeDialog(el);
    });
    return el;
  }
  function openDialog(el: HTMLDialogElement, focus?: HTMLElement) {
    if (el.open) return;
    dialogs.push({ el, from: document.activeElement });
    el.showModal();
    (focus ?? el.querySelector<HTMLElement>('h2'))?.focus();
    syncPause();
  }
  function closeDialog(el: HTMLDialogElement) {
    const i = dialogs.findIndex(d => d.el === el);
    if (i < 0) return;
    const [d] = dialogs.splice(i, 1);
    releaseToasts();
    el.close();
    if (screen === 'hud' && !dialogs.length) (document.activeElement as HTMLElement | null)?.blur();
    else (d.from as HTMLElement | null)?.focus?.({ preventScroll: true });
    syncPause();
  }
  function closeAll() {
    releaseToasts();
    for (const d of dialogs.splice(0)) d.el.close();
    paused = false;
  }
  function syncPause() {
    const p = screen === 'hud' && dialogs.length > 0;
    if (p === paused) return;
    paused = p;
    touch.reset();
    cb.onPause(p);
  }
  addEventListener('keydown', e => {
    if (!dialogs.length && talk.open) { talk.key(e); return; }
    if (!dialogs.length && intro.open) { intro.key(e); return; }
    if (e.key !== 'Escape' || e.repeat || (e.target as HTMLElement).closest?.('[data-own-esc]')) return;
    const top = dialogs.at(-1);
    if (top) {
      e.preventDefault();
      closeDialog(top.el);
    } else if (screen === 'hud') {
      e.preventDefault();
      if (build.close()) return;
      openDialog(pauseDlg, resumeBtn);
    }
  }, true);

  // ---------- Carga ----------
  const bar = h('div', { class: 'ib-bar-fill' });
  const barWrap = h('div', { class: 'ib-bar', role: 'progressbar', 'aria-label': 'Cargando', 'aria-valuemin': 0, 'aria-valuemax': 100, 'aria-valuenow': 0 }, bar);
  const loading = h('div', { class: 'ib-loading' },
    icon(LOGO, 'ib-loading-logo'), h('h1', { text: 'Cinderblocks' }), barWrap, h('p', { text: 'Armando la isla, bloque por bloque…' }));

  // ---------- Creador: nombre ----------
  const nameMsg = h('p', { class: 'ib-name-msg', id: 'ib-name-msg', 'aria-live': 'polite', text: HINT });
  const nameInput = h('input', {
    class: 'ib-input', id: 'ib-name', type: 'text', maxlength: 24, placeholder: 'Escribe tu nombre', autocomplete: 'off', autocapitalize: 'words', spellcheck: 'false', enterkeyhint: 'done',
    'aria-describedby': 'ib-name-msg',
    oninput: () => {
      const name = cleanName(nameInput.value), err = nameError(name);
      // Mientras escribe no molesta por "muy corto"; eso se avisa al salir del campo o al jugar.
      showNameError(name.length < 2 && !/[^A-Za-zÀ-ÖØ-öø-ÿ0-9 _-]/.test(name) ? '' : err);
      if (err || name === look.name) return;
      look = { ...look, name };
      persist();
      cb.onLookChange({ ...look });
    },
    onfocus: () => nameInput.select(),
    onblur: () => showNameError(nameError(cleanName(nameInput.value))),
  });
  nameInput.value = look.name;
  isolateKeys(nameInput);
  nameInput.addEventListener('keydown', e => { if (e.key === 'Enter' && !e.isComposing) nameInput.blur(); });

  function isolateKeys(el: HTMLElement) {
    for (const t of ['keydown', 'keyup', 'keypress']) el.addEventListener(t, e => e.stopPropagation());
  }
  function showNameError(err: string) {
    const text = err || HINT;
    if (nameMsg.textContent !== text) nameMsg.textContent = text;
    nameMsg.classList.toggle('bad', !!err);
    nameInput.setAttribute('aria-invalid', String(!!err));
  }
  /** Comprueba el campo antes de jugar o guardar. */
  function nameReady() {
    const err = nameError(cleanName(nameInput.value));
    showNameError(err);
    if (!err) return true;
    nameInput.focus();
    nameInput.classList.remove('shake');
    void nameInput.offsetWidth;
    nameInput.classList.add('shake');
    return false;
  }

  // ---------- Creador: opciones ----------
  function options(field: OptField, title: string, list: Record<string, string>) {
    const tiles = Object.entries(list).map(([id, label]) => {
      const input = h('input', { type: 'radio', name: `ib-${field}`, value: id, onchange: () => { click(); change({ [field]: id }); } });
      const pic = h('span', { class: 'ib-pic' });
      return { id, input, pic, el: h('label', { class: 'ib-tile' }, input, pic, h('span', { class: 'ib-tile-text', text: label })) };
    });
    return {
      el: h('fieldset', { class: 'ib-group', role: 'radiogroup' }, h('legend', { text: title }), h('div', { class: 'ib-tiles' }, ...tiles.map(t => t.el))),
      sync() {
        for (const t of tiles) {
          t.input.checked = look[field] === t.id;
          draw(t.pic, thumb(field, t.id, look));
        }
      },
    };
  }
  function colors(field: ColorField, title: string, list: string[], when?: () => boolean) {
    const swatches = list.map(c => {
      const input = h('input', { type: 'radio', name: `ib-${field}`, value: c, 'aria-label': COLOR_NAMES[c] ?? c, onchange: () => { click(); change({ [field]: c }); } });
      return { c, input, el: h('label', { class: `ib-swatch${luma(c) > 0.6 ? ' light' : ''}`, style: `--c:${c}`, title: COLOR_NAMES[c] ?? c }, input) };
    });
    const picker = h('input', {
      type: 'color', 'aria-label': `${title}: elegir otro color`,
      oninput: () => change({ [field]: picker.value }, field),
      onchange: () => { dragKey = ''; },
    });
    const custom = h('label', { class: 'ib-swatch ib-custom', title: 'Otro color' }, picker, icon(ICON.plus));
    const el = h('fieldset', { class: 'ib-group', role: 'radiogroup' }, h('legend', { text: title }), h('div', { class: 'ib-swatches' }, ...swatches.map(s => s.el), custom));
    return {
      el,
      sync() {
        const v = look[field];
        el.hidden = when ? !when() : false;
        for (const s of swatches) s.input.checked = s.c === v;
        const own = !list.includes(v);
        custom.classList.toggle('on', own);
        custom.classList.toggle('light', luma(v) > 0.6);
        custom.style.setProperty('--c', v);
        if (picker.value !== v) picker.value = v;
      },
    };
  }
  function skinCards() {
    const cards = SKINS.map(s => {
      const pic = h('span', { class: 'ib-pic' });
      const el = h('button', {
        class: 'ib-tile ib-skin', type: 'button',
        onclick: () => {
          click();
          const { name: _n, skinColor: _s, ...patch } = s.look;
          change(patch);
        },
      }, pic, h('span', { class: 'ib-tile-text', text: s.label }));
      return { s, pic, el };
    });
    return {
      el: h('div', { class: 'ib-group' }, h('p', { class: 'ib-note', text: 'Cambia todo el traje. Tu nombre y tu piel se quedan igual.' }), h('div', { class: 'ib-tiles ib-skins' }, ...cards.map(c => c.el))),
      sync() {
        for (const { s, pic, el } of cards) {
          draw(pic, figure({ ...look, ...s.look, skinColor: look.skinColor }));
          el.setAttribute('aria-pressed', String(Object.entries(s.look).every(([k, v]) => k === 'name' || k === 'skinColor' || look[k as keyof AvatarLook] === v)));
        }
      },
    };
  }

  const TABS = [
    { id: 'skins', label: 'Skins', ico: ICON.skins, parts: [skinCards()] },
    { id: 'face', label: 'Cara', ico: ICON.face, parts: [options('face', 'Cara', FACES), colors('skinColor', 'Color de piel', SKIN_COLORS)] },
    { id: 'hair', label: 'Pelo', ico: ICON.hair, parts: [options('hair', 'Peinado', HAIRS), colors('hairColor', 'Color de pelo', HAIR_COLORS, () => look.hair !== 'none')] },
    { id: 'clothes', label: 'Ropa', ico: ICON.clothes, parts: [options('pattern', 'Diseño', PATTERNS), colors('shirtColor', 'Color de camiseta', COLORS), colors('shirtColor2', 'Color del diseño', COLORS, () => look.pattern !== 'plain'), colors('pantsColor', 'Pantalón', COLORS), colors('shoesColor', 'Zapatos', COLORS)] },
    { id: 'extras', label: 'Accesorios', ico: ICON.extras, parts: [options('hat', 'En la cabeza', HATS), colors('hatColor', 'Color de cabeza', COLORS, () => look.hat !== 'none'), options('glasses', 'Gafas', GLASSES), colors('glassesColor', 'Color de gafas', COLORS, () => look.glasses !== 'none'), options('back', 'En la espalda', BACKS), colors('backColor', 'Color de espalda', COLORS, () => look.back !== 'none')] },
  ].map(t => ({
    ...t,
    btn: h('button', { class: 'ib-tab', type: 'button', role: 'tab', id: `ib-tab-${t.id}`, 'aria-controls': `ib-panel-${t.id}`, 'data-tab': t.id }, icon(t.ico), h('span', { text: t.label })),
    panel: h('div', { class: 'ib-tabpanel', role: 'tabpanel', id: `ib-panel-${t.id}`, 'aria-labelledby': `ib-tab-${t.id}`, 'data-tab': t.id }, ...t.parts.map(p => p.el)),
  }));
  let tab = TABS[0];
  function selectTab(t: (typeof TABS)[number]) {
    tab = t;
    for (const o of TABS) {
      const on = o === t;
      o.btn.setAttribute('aria-selected', String(on));
      o.btn.tabIndex = on ? 0 : -1;
      o.panel.hidden = !on;
    }
    refresh();
  }
  const tablist = h('div', {
    class: 'ib-tabs', role: 'tablist', 'aria-label': 'Partes del personaje',
    onkeydown: (e: KeyboardEvent) => {
      const i = TABS.indexOf(tab), n = TABS.length;
      const to = e.key === 'ArrowRight' ? (i + 1) % n : e.key === 'ArrowLeft' ? (i + n - 1) % n : e.key === 'Home' ? 0 : e.key === 'End' ? n - 1 : -1;
      if (to < 0) return;
      e.preventDefault();
      selectTab(TABS[to]);
      tab.btn.focus();
    },
  }, ...TABS.map(t => { t.btn.addEventListener('click', () => { click(); selectTab(t); }); return t.btn; }));

  const undoBtn = h('button', { class: 'ib-btn ib-square', type: 'button', 'aria-label': 'Deshacer', title: 'Deshacer', onclick: () => { click(); undo(); } }, icon(ICON.undo));
  function refresh() {
    for (const p of tab.parts) p.sync();
    // aria-disabled en vez de disabled: así no pierde el foco al agotar los pasos.
    undoBtn.setAttribute('aria-disabled', String(!history.length));
  }

  function surprise() {
    const [shirtColor, shirtColor2, pantsColor, shoesColor, accent] = pick(PALETTES);
    const keys = <T extends object>(o: T) => Object.keys(o) as (keyof T)[];
    const maybe = <T extends object>(o: T, p: number) => (Math.random() < p ? pick(keys(o)) : 'none' as keyof T);
    change({
      face: pick(keys(FACES)), hair: pick(keys(HAIRS).filter(k => k !== 'none')), hairColor: pick(HAIR_COLORS), pattern: pick(keys(PATTERNS)),
      shirtColor, shirtColor2, pantsColor, shoesColor,
      hat: maybe(HATS, 0.7), hatColor: accent, glasses: maybe(GLASSES, 0.35), glassesColor: pick(['#23263a', accent]), back: maybe(BACKS, 0.65), backColor: pick([accent, shirtColor2]),
    });
  }

  // ---------- Creador: vista previa ----------
  const preview = h('div', {
    class: 'ib-preview', tabindex: 0, role: 'group', 'aria-label': 'Vista previa. Usa las flechas izquierda y derecha para girar a tu personaje.',
    onkeydown: (e: KeyboardEvent) => {
      if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;
      e.preventDefault();
      cb.onPreviewRotate(e.key === 'ArrowLeft' ? -0.25 : 0.25);
    },
  });
  let turning: number | null = null, turnX = 0;
  preview.addEventListener('pointerdown', e => {
    if (turning !== null) return;
    turning = e.pointerId;
    turnX = e.clientX;
    preview.setPointerCapture(e.pointerId);
  });
  preview.addEventListener('pointermove', e => {
    if (e.pointerId !== turning) return;
    cb.onPreviewRotate((e.clientX - turnX) * 0.012);
    turnX = e.clientX;
  });
  for (const t of ['pointerup', 'pointercancel', 'lostpointercapture'] as const) preview.addEventListener(t, () => { turning = null; });
  const stage = h('div', { class: 'ib-stage' });

  const creator = h('div', { class: 'ib-creator', hidden: true },
    preview, stage,
    h('div', { class: 'ib-top' },
      h('div', { class: 'ib-brand' }, icon(LOGO, 'ib-brand-logo'), h('span', { text: 'Cinderblocks' })),
      h('button', { class: 'ib-btn', type: 'button', onclick: () => { click(); renderSaved(); openDialog(savedDlg); } }, icon(ICON.people), h('span', { text: 'Mis personajes' }))),
    h('p', { class: 'ib-turn', 'aria-hidden': 'true' }, icon(ICON.turn), 'Arrastra para girar'),
    h('section', { class: 'ib-panel', 'aria-label': 'Crea tu personaje' },
      h('div', { class: 'ib-name' },
        h('label', { for: 'ib-name', text: 'Nombre' }), nameInput,
        h('button', { class: 'ib-btn ib-square', type: 'button', 'aria-label': 'Inventar un nombre', title: 'Inventar un nombre', onclick: () => { click(); change({ name: inventName(look.name) }); } }, icon(ICON.dice)),
        nameMsg),
      tablist,
      h('div', { class: 'ib-panels' }, ...TABS.map(t => t.panel)),
      h('div', { class: 'ib-actions' },
        undoBtn,
        h('button', { class: 'ib-btn ib-magic', type: 'button', onclick: () => { click(); surprise(); } }, icon(ICON.magic), h('span', { text: 'Sorpréndeme' })),
        h('button', { class: 'ib-btn ib-play', type: 'button', onclick: () => { if (!nameReady()) return; click(); cb.onPlay({ ...look }); } }, icon(ICON.play), h('span', { text: 'Jugar' })))));

  let rect = { x: 0, y: 0, width: innerWidth, height: innerHeight };
  const measure = () => {
    const r = stage.getBoundingClientRect();
    if (r.width && r.height) rect = { x: r.x, y: r.y, width: r.width, height: r.height };
  };
  new ResizeObserver(measure).observe(stage);
  addEventListener('resize', measure);

  // ---------- Mis personajes ----------
  const savedList = h('div', { class: 'ib-saved' });
  const savedNote = h('p', { class: 'ib-note', 'aria-live': 'polite' });
  const saveBtn = h('button', {
    class: 'ib-btn ib-primary', type: 'button',
    onclick: () => {
      if (saveBtn.getAttribute('aria-disabled') === 'true') return;
      if (nameError(cleanName(nameInput.value))) {
        closeDialog(savedDlg);
        nameReady();
        return;
      }
      click();
      store.saved.push({ id: newId(), look: { ...look } });
      persist();
      renderSaved();
      savedList.children[store.saved.length - 1]?.scrollIntoView({ block: 'nearest' });
    },
  }, icon(ICON.save), h('span', { text: 'Guardar el de ahora' }));
  const savedDlg = dialog('Mis personajes', 'ib-wide', h('div', { class: 'ib-saved-top' }, saveBtn, savedNote), savedList);

  function renderSaved(focus?: { id: string; act: string }) {
    const n = store.saved.length;
    saveBtn.setAttribute('aria-disabled', String(n >= MAX_SAVED));
    savedNote.textContent = n >= MAX_SAVED ? `Tienes ${n} de ${MAX_SAVED}. Borra uno para guardar otro.` : `${n} de ${MAX_SAVED} guardados`;
    savedList.replaceChildren(...store.saved.map(savedCard), ...Array.from({ length: MAX_SAVED - n }, () => h('div', { class: 'ib-card ib-empty', 'aria-hidden': 'true' }, icon(LOGO), h('span', { text: 'Espacio libre' }))));
    if (focus) (savedList.querySelector<HTMLElement>(`[data-id="${CSS.escape(focus.id)}"] [data-act="${focus.act}"]`) ?? savedDlg.querySelector('h2'))?.focus();
  }
  function savedCard(s: Saved) {
    const name = h('strong', { class: 'ib-card-name', text: s.look.name });
    const act = (key: string, label: string, svg: string, fn: () => void) =>
      h('button', { class: 'ib-btn ib-square', type: 'button', 'data-act': key, 'aria-label': `${label} a ${s.look.name}`, title: label, onclick: () => { click(); fn(); } }, icon(svg));
    const card = h('div', { class: 'ib-card', 'data-id': s.id, role: 'group', 'aria-label': s.look.name },
      h('div', { class: 'ib-card-pic', svg: figure(s.look) }), name,
      h('div', { class: 'ib-card-acts' },
        h('button', {
          class: 'ib-btn ib-use', type: 'button', text: 'Usar', 'aria-label': `Usar a ${s.look.name}`,
          onclick: () => { click(); change({ ...s.look }); closeDialog(savedDlg); toast(`¡Hola, ${s.look.name}!`); },
        }),
        act('rename', 'Cambiar nombre', ICON.pencil, () => rename(s, card)),
        act('copy', 'Duplicar', ICON.copy, () => {
          if (store.saved.length >= MAX_SAVED) { toast(`Solo caben ${MAX_SAVED}. Borra uno primero.`); return; }
          const c = { id: newId(), look: { ...s.look, name: copyName(s.look.name) } };
          store.saved.splice(store.saved.indexOf(s) + 1, 0, c);
          persist();
          renderSaved({ id: c.id, act: 'copy' });
        }),
        act('delete', 'Borrar', ICON.trash, () => confirmDelete(s, card))));
    return card;
  }
  function copyName(name: string) {
    const base = name.replace(/ \d$/, '');
    for (let i = 2; ; i++) {
      const n = `${base.slice(0, NAME_MAX - 2).trim()} ${i}`;
      if (i > 8 || !store.saved.some(s => s.look.name === n)) return n;
    }
  }
  /** Formulario para escribir un nombre; done recibe el nombre ya revisado. */
  function nameForm(current: string, done: (name: string) => void, back: () => void) {
    const msg = h('p', { class: 'ib-name-msg bad', id: `ib-re-${++uid}`, 'aria-live': 'polite' });
    const input = h('input', { class: 'ib-input', type: 'text', maxlength: 24, autocomplete: 'off', autocapitalize: 'words', spellcheck: 'false', enterkeyhint: 'done', 'aria-label': `Nuevo nombre para ${current}`, 'aria-describedby': msg.id, 'data-own-esc': true });
    input.value = current;
    isolateKeys(input);
    input.addEventListener('keydown', e => { if (e.key === 'Escape') { e.preventDefault(); back(); } });
    const el = h('form', {
      class: 'ib-card-form',
      onsubmit: (e: Event) => {
        e.preventDefault();
        const name = cleanName(input.value);
        msg.textContent = nameError(name);
        if (msg.textContent) { input.setAttribute('aria-invalid', 'true'); input.focus(); return; }
        click();
        done(name);
      },
    }, input, msg, h('div', { class: 'ib-row' }, h('button', { class: 'ib-btn ib-primary', type: 'submit', text: 'Listo' }), h('button', { class: 'ib-btn', type: 'button', text: 'Cancelar', onclick: back })));
    return { el, input };
  }
  function rename(s: Saved, card: HTMLElement) {
    const back = () => renderSaved({ id: s.id, act: 'rename' });
    const form = nameForm(s.look.name, name => { s.look = { ...s.look, name }; persist(); back(); }, back);
    card.replaceChildren(card.firstElementChild!, form.el);
    form.input.select();
    form.input.focus();
  }
  /** Cambia el nombre sin salir de la partida. */
  function renameHero() {
    click();
    const form = nameForm(look.name, name => {
      closeDialog(nameDlg);
      if (name === look.name) return;
      apply({ name });
      hudName.lastElementChild!.textContent = name;
      toast(`¡Ahora te llamas ${name}!`);
    }, () => closeDialog(nameDlg));
    nameDlg.querySelector('.ib-dialog-body')!.replaceChildren(h('p', { class: 'ib-note', text: HINT }), form.el);
    openDialog(nameDlg, form.input);
    form.input.select();
  }
  const nameDlg = dialog('Cambia tu nombre', '');
  function confirmDelete(s: Saved, card: HTMLElement) {
    const no = h('button', { class: 'ib-btn', type: 'button', text: 'No', 'aria-label': 'No, conservar', onclick: () => { click(); renderSaved({ id: s.id, act: 'delete' }); } });
    card.replaceChildren(card.firstElementChild!, h('p', { class: 'ib-card-ask', role: 'alert', text: `¿Borrar a ${s.look.name}?` }),
      h('div', { class: 'ib-row' }, h('button', {
        class: 'ib-btn ib-danger', type: 'button', text: 'Sí, borrar',
        onclick: () => {
          click();
          const i = store.saved.indexOf(s);
          if (i >= 0) store.saved.splice(i, 1);
          persist();
          renderSaved();
          savedDlg.querySelector('h2')!.focus();
        },
      }), no));
    no.focus();
  }
  // Otra pestaña del juego guardó o borró personajes: no pisar sus cambios.
  onExternalChange(() => {
    store.saved = load().saved;
    if (savedDlg.open) renderSaved();
  });

  // ---------- HUD ----------
  const touch = createTouch();
  const starText = h('span', { text: '0/0' });
  const starChip = h('div', { class: 'ib-chip ib-stars', role: 'status', 'aria-label': 'Estrellas' }, icon(ICON.star), starText);
  const hudName = h('button', { class: 'ib-chip ib-who', type: 'button', title: 'Cambiar nombre', onclick: renameHero }, icon(ICON.pencil), h('span'));
  const goCreator = () => { click(); closeAll(); cb.onOpenCreator(); };
  const hudBtn = (label: string, svg: string, fn: () => void) => h('button', { class: 'ib-btn ib-square', type: 'button', 'aria-label': label, title: label, onclick: fn }, icon(svg));
  // Orden de Esc: ventana abierta, conversación o introducción, inventario y, por último, pausa.
  const talk = createDialogue(cb, click);
  const intro = createIntro(cb, click);
  const prompt = createPrompt(cb);
  const waypoint = createWaypoint();
  const openQuests = () => { click(); questsCount.textContent = quests.summary; openDialog(questsDlg); };
  const quests = createQuests(openQuests);
  const build = createBuild(cb, {
    click,
    toast: m => toast(m),
    live: () => screen === 'hud' && !dialogs.length && !talk.open && !intro.open,
    touch: () => coarse.matches,
    onLayout: (on, open) => {
      el.classList.toggle('building', on);
      if (el.classList.toggle('inv', open)) touch.reset();
    },
  });
  /** La conversación y la introducción esconden el HUD y sueltan los controles táctiles. */
  function syncCover() {
    const cover = talk.open || intro.open;
    creator.hidden = screen !== 'creator' || intro.open;
    hud.hidden = screen !== 'hud' || cover;
    if (cover) { build.close(); touch.reset(); }
  }
  const bigBtn = (cls: string, label: string, svg: string, on: boolean) => h('button', { class: `ib-btn ${cls}`, type: 'button', title: `${label} (B)`, onclick: () => { click(); cb.onBuildToggle(on); } }, icon(svg), h('span', { text: label }), h('kbd', { text: 'B', 'aria-hidden': 'true' }));
  const buildBtn = bigBtn('ib-primary ib-build', 'Construir', ICON.build, true);
  const doneBtn = bigBtn('ib-primary ib-done', 'Terminar', ICON.check, false);
  const emoteBar = h('div', { class: 'ib-emotes', role: 'group', 'aria-label': 'Gestos' }, ...EMOTES.map((m, i) =>
    h('button', { class: 'ib-btn ib-emote', type: 'button', 'aria-label': m.label, title: `${m.label} (${i + 1})`, onclick: () => { click(); cb.onEmote(m.id); } }, icon(EMOTE_ICON[m.id]), h('kbd', { text: i + 1, 'aria-hidden': 'true' }))));
  const hud = h('div', { class: 'ib-hud', hidden: true },
    touch.el,
    h('div', { class: 'ib-hud-top' },
      h('div', { class: 'ib-left' }, h('div', { class: 'ib-chips' }, starChip, hudName, build.counter), quests.card),
      h('div', { class: 'ib-hud-btns' }, doneBtn,
        hudBtn('Cambiar look', ICON.clothes, goCreator),
        hudBtn('Ayuda', ICON.help, () => { click(); openDialog(helpDlg); }),
        hudBtn('Pausa', ICON.pause, () => { click(); openDialog(pauseDlg, resumeBtn); }))),
    waypoint.el, emoteBar, buildBtn, build.bar,
    h('div', { class: 'ib-low' }, build.hint, prompt.el, build.label),
    build.panel);
  // Con el ratón los botones no toman el foco, para que Espacio siga siendo saltar.
  hud.addEventListener('mousedown', e => {
    if ((e.target as HTMLElement).closest('input, .ib-find')) return;
    e.preventDefault();
    if (document.activeElement instanceof HTMLInputElement) document.activeElement.blur();
  });
  // Con teclado, Espacio sobre un botón lo pulsa y no llega al juego.
  for (const t of ['keydown', 'keyup'] as const) hud.addEventListener(t, e => { if (e.code === 'Space') e.stopPropagation(); });

  const key = (...k: string[]) => h('span', { class: 'ib-keys' }, ...k.map(t => h('kbd', { text: t })));
  const helpRow = (what: string, ...how: Node[]) => h('div', { class: 'ib-help-row' }, h('dt', { text: what }), h('dd', {}, ...how));
  const say = (text: string) => h('span', { text });
  const helpPart = (title: string, ...rows: Node[]) => h('div', { class: 'ib-help-part' }, h('h3', { text: title }), h('dl', { class: 'ib-help' }, ...rows));
  const helpDlg = dialog('Cómo se juega', 'ib-wide',
    h('p', { class: 'ib-help-goal', text: 'Explora la isla, ayuda a tus vecinos y construye la casa de tus sueños.' }),
    h('div', { class: 'ib-help-cols ib-help-keys' },
      helpPart('Explorar',
        helpRow('Moverte', key('W', 'A', 'S', 'D'), say('o flechas')),
        helpRow('Mirar', say('Arrastra con el ratón')),
        helpRow('Acercar', say('Rueda del ratón')),
        helpRow('Correr', key('Shift')),
        helpRow('Saltar', key('Espacio')),
        helpRow('Hablar o usar', key('E')),
        helpRow('Gestos', key('1', '2', '3', '4')),
        helpRow('Pausa', key('Esc'))),
      helpPart('Construir',
        helpRow('Empezar o terminar', key('B')),
        helpRow('Poner', say('Clic')),
        helpRow('Quitar', say('Clic derecho o'), key('X')),
        helpRow('Girar la pieza', key('R')),
        helpRow('Elegir casilla', key('1'), say('a'), key('9')),
        helpRow('Más piezas y casas', key('I')),
        helpRow('Deshacer', key('Ctrl', 'Z')))),
    h('div', { class: 'ib-help-cols ib-help-touch' },
      helpPart('Explorar',
        helpRow('Moverte', say('Palanca de la izquierda')),
        helpRow('Correr', say('Palanca hasta el borde')),
        helpRow('Mirar', say('Arrastra el dedo')),
        helpRow('Saltar', say('Botón de la flecha')),
        helpRow('Hablar o usar', say('Toca el aviso con la mano')),
        helpRow('Gestos', say('Los cuatro muñequitos'))),
      helpPart('Construir',
        helpRow('Empezar', say('Botón Construir')),
        helpRow('Poner', say('Toque corto')),
        helpRow('Quitar', say('Botón Quitar y toca la pieza')),
        helpRow('Girar la pieza', say('Botón Girar')),
        helpRow('Más piezas y casas', say('Botón Más')))));

  const questsCount = h('p', { class: 'ib-note' });
  const questsDlg = dialog('Misiones', '', quests.list);
  questsDlg.querySelector('.ib-dialog-head h2')!.after(questsCount);
  const replayIntro = () => { click(); while (dialogs.length) closeDialog(dialogs.at(-1)!.el); cb.onReplayIntro(); };

  const resumeBtn = h('button', { class: 'ib-btn ib-primary', type: 'button', onclick: () => { click(); closeDialog(pauseDlg); } }, icon(ICON.play), h('span', { text: 'Seguir jugando' }));
  const muteIcon = icon(ICON.sound), muteText = h('span');
  const muteBtn = h('button', { class: 'ib-btn', type: 'button', onclick: () => { sound.muted = !sound.muted; syncMute(); click(); } }, muteIcon, muteText);
  const syncMute = () => {
    draw(muteIcon, sound.muted ? ICON.mute : ICON.sound);
    muteText.textContent = sound.muted ? 'Activar sonido' : 'Silenciar sonido';
  };
  syncMute();
  const fullText = h('span', { text: 'Pantalla completa' });
  const fullBtn = h('button', {
    class: 'ib-btn', type: 'button', hidden: !document.fullscreenEnabled,
    onclick: () => {
      click();
      const p = document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen();
      p.catch(() => toast('No se pudo cambiar a pantalla completa.'));
    },
  }, icon(ICON.full), fullText);
  document.addEventListener('fullscreenchange', () => {
    fullText.textContent = document.fullscreenElement ? 'Salir de pantalla completa' : 'Pantalla completa';
    // La página entra en la capa superior por encima de los diálogos ya abiertos: se vuelven a poner arriba.
    const f = document.activeElement as HTMLElement | null;
    for (const d of dialogs) { d.el.close(); d.el.showModal(); }
    if (dialogs.length) f?.focus();
  });
  const pauseDlg = dialog('Pausa', 'ib-pause', h('div', { class: 'ib-menu' },
    resumeBtn,
    h('button', { class: 'ib-btn', type: 'button', onclick: openQuests }, icon(ICON.flag), h('span', { text: 'Misiones' })),
    h('button', { class: 'ib-btn', type: 'button', onclick: goCreator }, icon(ICON.clothes), h('span', { text: 'Cambiar look' })),
    h('button', { class: 'ib-btn', type: 'button', onclick: renameHero }, icon(ICON.pencil), h('span', { text: 'Cambiar nombre' })),
    h('button', { class: 'ib-btn', type: 'button', onclick: () => { click(); openDialog(helpDlg); } }, icon(ICON.help), h('span', { text: 'Ayuda' })),
    h('button', { class: 'ib-btn', type: 'button', onclick: replayIntro }, icon(ICON.book), h('span', { text: 'Ver la historia otra vez' })),
    fullBtn, muteBtn));

  // ---------- Avisos ----------
  const toasts = h('div', { class: 'ib-toasts', role: 'status', 'aria-live': 'polite' });
  /** Un diálogo modal tapa todo lo demás, así que los avisos se mudan dentro mientras está abierto. */
  function releaseToasts() { if (toasts.parentElement !== el) el.append(toasts); }
  function toast(message: string) {
    const host = dialogs.at(-1)?.el ?? el;
    if (toasts.parentElement !== host) host.append(toasts);
    while (toasts.children.length >= 3) toasts.firstElementChild!.remove();
    const t = h('div', { class: 'ib-toast', text: message });
    toasts.append(t);
    // Durante la carga el aviso es un error: se queda.
    if (screen !== 'loading') setTimeout(() => t.remove(), 2600 + message.length * 35);
  }

  const el = h('div', { class: 'ib' }, creator, hud, talk.el, intro.el, loading, savedDlg, pauseDlg, helpDlg, questsDlg, nameDlg, toasts);
  root.append(el);
  const coarse = matchMedia('(pointer: coarse)');
  const syncCoarse = () => { el.classList.toggle('touch', coarse.matches); touch.reset(); build.refreshHint(); };
  coarse.addEventListener('change', syncCoarse);
  syncCoarse();
  selectTab(tab);

  function show(next: 'creator' | 'hud') {
    const from = screen;
    closeAll();
    touch.reset();
    screen = next;
    loading.hidden = true;
    if (next === 'creator') { talk.show(null); intro.show(null); build.close(); }
    syncCover();
    return from;
  }

  return {
    setLoading(progress, done = false) {
      const p = done ? 1 : Math.min(1, Math.max(0, progress || 0));
      bar.style.transform = `scaleX(${p})`;
      barWrap.setAttribute('aria-valuenow', String(Math.round(p * 100)));
      loading.hidden = done;
      if (!done && screen !== 'loading') loading.hidden = false;
    },
    showCreator() {
      const from = show('creator');
      if (from === 'creator') return;
      refresh();
      measure();
      if (from === 'hud') tab.btn.focus({ preventScroll: true });
    },
    showHud() {
      show('hud');
      (document.activeElement as HTMLElement | null)?.blur();
      hudName.lastElementChild!.textContent = look.name;
    },
    setStars(collected, total) {
      const text = `${collected}/${total}`;
      if (starText.textContent === text) return;
      starText.textContent = text;
      if (collected > 0) {
        starChip.classList.remove('pop');
        void starChip.offsetWidth;
        starChip.classList.add('pop');
      }
    },
    toast,
    previewRect: () => ({ ...rect }),
    readTouch: touch.read,
    setPrompt: prompt.set,
    setWaypoint: waypoint.set,
    setQuests: quests.set,
    showDialogue(node) { talk.show(node); syncCover(); },
    showIntro(card) { intro.show(card); syncCover(); },
    setBuild: build.set,
    setUnlocked: build.setUnlocked,
    closePanels: build.close,
    keys: { pickSlot: build.pick, toggleInventory: () => build.toggle(), toggleRemove: () => { if (build.canUse()) build.toggleRemove(); } },
    get currentLook() { return { ...look }; },
  };
}
