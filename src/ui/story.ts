// Conversaciones, introducción, misiones, aviso de interacción y flecha del objetivo.
import type { DialogueNode, IUI, QuestView, UICallbacks } from '../types';
import { ICON, bust } from './art';
import { draw, h, icon } from './dom';

type Card = NonNullable<Parameters<IUI['showIntro']>[0]>;

const CHARS_PER_S = 48;
/** Tras completar el texto, un toque de más no elige una respuesta sin querer. */
const GUARD_MS = 220;
const calm = matchMedia('(prefers-reduced-motion: reduce)');
/** Nada de lo que se pulsa aquí llega al juego. Solo Tab y los atajos del navegador conservan su efecto. */
const swallow = (e: KeyboardEvent) => {
  e.stopPropagation();
  if (e.key !== 'Tab' && !/^F\d/.test(e.key) && !e.ctrlKey && !e.metaKey && !e.altKey) e.preventDefault();
};
const isGo = (e: KeyboardEvent) => !e.ctrlKey && !e.metaKey && !e.altKey && (e.code === 'Enter' || e.code === 'NumpadEnter' || e.code === 'Space' || e.code === 'KeyE');
/** El teclado se atiende al bajar la tecla; se anula el clic que Espacio produciría al soltarla. */
const noSpaceClick = (e: KeyboardEvent) => { if (e.code === 'Space') e.preventDefault(); };

export function createDialogue(cb: UICallbacks, click: () => void) {
  const pic = h('div', { class: 'ib-talk-pic', 'aria-hidden': 'true' });
  const name = h('strong', { class: 'ib-talk-name' }), role = h('span', { class: 'ib-talk-role' });
  const spoken = h('p', { class: 'ib-sr', id: 'ib-talk-full' });
  const shown = h('span'), rest = h('span', { class: 'ib-talk-rest' });
  const text = h('p', { class: 'ib-talk-text', 'aria-hidden': 'true' }, shown, rest);
  const opts = h('div', { class: 'ib-talk-opts' });
  const box = h('div', { class: 'ib-talk-box', role: 'dialog', 'aria-label': 'Conversación', 'aria-describedby': 'ib-talk-full', tabindex: -1 },
    pic, h('div', { class: 'ib-talk-who' }, name, role), spoken, text, opts);
  const el = h('div', { class: 'ib-talk', hidden: true, onkeyup: noSpaceClick }, box);

  let node: DialogueNode | null = null, full = '', count = 0, typing = false, readyAt = 0, raf = 0;

  function paint() {
    shown.textContent = full.slice(0, count);
    rest.textContent = full.slice(count);
  }
  function finish() {
    cancelAnimationFrame(raf);
    typing = false;
    count = full.length;
    paint();
    readyAt = performance.now() + GUARD_MS;
    box.classList.remove('typing');
    (opts.firstElementChild as HTMLElement | null)?.focus({ preventScroll: true });
  }
  function answer(i: number) {
    if (!node || performance.now() < readyAt) return;
    click();
    readyAt = Infinity; // una sola respuesta por nodo
    cb.onDialogue(i);
  }
  // Un toque en cualquier parte completa el texto; si no hay opciones, el siguiente continúa.
  el.addEventListener('click', e => {
    if (typing) { finish(); return; }
    const btn = (e.target as HTMLElement).closest<HTMLElement>('[data-opt]');
    if (btn) answer(Number(btn.dataset.opt));
    else if (node && !node.options.length) answer(0);
  });

  return {
    el,
    get open() { return !!node; },
    show(next: DialogueNode | null) {
      cancelAnimationFrame(raf);
      node = next;
      el.hidden = !next;
      if (!next) { (document.activeElement as HTMLElement | null)?.blur?.(); return; }
      draw(pic, bust(next.look));
      name.textContent = next.speaker;
      role.textContent = next.role;
      full = next.text;
      spoken.textContent = `${next.speaker}: ${full}`;
      count = 0;
      typing = true;
      box.classList.add('typing');
      const list = next.options.length ? next.options : ['Seguir'];
      opts.replaceChildren(...list.map((label, i) => h('button', { class: `ib-btn${i ? '' : ' ib-primary'}`, type: 'button', 'data-opt': i },
        next.options.length > 1 ? h('kbd', { text: i + 1, 'aria-hidden': 'true' }) : null, h('span', { text: label }))));
      opts.classList.toggle('many', list.length > 1);
      text.scrollTop = 0;
      box.focus({ preventScroll: true });
      if (calm.matches) { finish(); return; }
      paint();
      let t0 = 0;
      raf = requestAnimationFrame(function step(t) {
        t0 ||= t;
        const n = Math.min(full.length, Math.floor(((t - t0) / 1000) * CHARS_PER_S));
        if (n !== count) { count = n; paint(); }
        if (count >= full.length) finish();
        else raf = requestAnimationFrame(step);
      });
    },
    key(e: KeyboardEvent) {
      swallow(e);
      if (!node || e.repeat) return;
      const btns = [...opts.children] as HTMLElement[], at = btns.indexOf(document.activeElement as HTMLElement);
      const num = /^(?:Digit|Numpad)([1-9])$/.exec(e.code);
      const step = e.key === 'ArrowDown' || e.key === 'ArrowRight' ? 1 : e.key === 'ArrowUp' || e.key === 'ArrowLeft' ? -1 : 0;
      if (typing) { if (isGo(e) || num || e.key === 'Escape') finish(); }
      else if (isGo(e)) answer(Math.max(0, at));
      else if (num) { if (Number(num[1]) <= btns.length) answer(Number(num[1]) - 1); }
      else if (e.key === 'Escape') { if (node.options.length) answer(node.options.length - 1); }
      else if (step) btns[(Math.max(0, at) + step + btns.length) % btns.length].focus();
    },
  };
}

export function createIntro(cb: UICallbacks, click: () => void) {
  const title = h('h2', { id: 'ib-intro-title' }), text = h('p', { id: 'ib-intro-text' });
  const dots = h('div', { class: 'ib-intro-dots', role: 'img' });
  const nextText = h('span');
  const next = h('button', { class: 'ib-btn ib-primary', type: 'button', onclick: () => go(false) }, nextText, icon(ICON.play));
  const skip = h('button', { class: 'ib-btn ib-ghost', type: 'button', text: 'Saltar', onclick: () => go(true) });
  const copy = h('div', { class: 'ib-intro-copy', 'aria-live': 'polite' }, title, text);
  const el = h('div', { class: 'ib-intro', role: 'dialog', 'aria-label': 'Introducción', hidden: true, onkeyup: noSpaceClick },
    h('div', { class: 'ib-intro-bar' }),
    h('div', { class: 'ib-intro-bar low' }, copy, h('div', { class: 'ib-intro-acts' }, dots, skip, next)));
  let card: Card | null = null, readyAt = 0;
  function go(out: boolean) {
    if (!card || performance.now() < readyAt) return;
    readyAt = performance.now() + GUARD_MS;
    click();
    if (out) cb.onIntroSkip(); else cb.onIntroNext();
  }
  return {
    el,
    get open() { return !!card; },
    show(c: Card | null) {
      if (c && card && c.index === card.index && c.title === card.title && c.text === card.text) return;
      const opening = !card;
      card = c;
      el.hidden = !c;
      if (!c) { (document.activeElement as HTMLElement | null)?.blur?.(); return; }
      title.textContent = c.title;
      text.textContent = c.text;
      nextText.textContent = c.index >= c.total - 1 ? '¡A jugar!' : 'Siguiente';
      dots.setAttribute('aria-label', `Escena ${c.index + 1} de ${c.total}`);
      dots.replaceChildren(...Array.from({ length: c.total }, (_, i) => h('i', { class: i === c.index ? 'on' : i < c.index ? 'past' : '' })));
      copy.classList.remove('in');
      void copy.offsetWidth;
      copy.classList.add('in');
      if (opening) next.focus({ preventScroll: true });
    },
    key(e: KeyboardEvent) {
      swallow(e);
      if (e.repeat) return;
      if (e.key === 'Escape') go(true);
      else if (isGo(e)) go(document.activeElement === skip && e.code !== 'KeyE');
      else if (e.key === 'ArrowRight') go(false);
    },
  };
}

const pct = (q: QuestView) => (q.progress && q.progress.goal > 0 ? Math.min(1, Math.max(0, q.progress.value / q.progress.goal)) : 0);
const meter = (q: QuestView) => (q.progress && q.progress.goal > 1
  ? h('span', { class: 'ib-meter' }, h('span', { class: 'ib-meter-bar' }, h('i', { style: `transform:scaleX(${pct(q)})` })), h('b', { text: `${Math.min(q.progress.value, q.progress.goal)}/${q.progress.goal}` }))
  : null);

export function createQuests(openList: () => void) {
  const body = h('span', { class: 'ib-quest-body' });
  const card = h('button', { class: 'ib-quest', type: 'button', hidden: true, title: 'Ver misiones', onclick: openList }, icon(ICON.flag), body);
  const list = h('ul', { class: 'ib-quests' });
  let seen = '', id = '', all: QuestView[] = [], current: QuestView | null = null;
  const replay = (cls: string) => { card.classList.remove('new', 'step'); void card.offsetWidth; card.classList.add(cls); };

  function renderList() {
    if (!all.length) { list.replaceChildren(h('li', { class: 'ib-note', text: 'Habla con los vecinos de la isla para recibir misiones.' })); return; }
    list.replaceChildren(...all.map(q => {
      const now = !q.done && q.id === current?.id;
      return h('li', { class: q.done ? 'done' : now ? 'now' : '' },
        h('span', { class: 'ib-quest-mark' }, icon(q.done ? ICON.check : ICON.flag)),
        h('div', {}, h('strong', { text: q.title }), h('span', { class: 'ib-quest-tag', text: q.done ? 'Lista' : now ? 'Ahora' : 'Pendiente' }), q.done ? null : h('p', { text: q.hint }), q.done ? null : meter(q)));
    }));
  }
  return {
    card, list,
    get summary() { return all.length ? `${all.filter(q => q.done).length}/${all.length}` : ''; },
    set(cur: QuestView | null, qs: QuestView[]) {
      const sig = JSON.stringify([cur, qs]);
      if (sig === seen) return;
      seen = sig;
      const step = current?.progress?.value !== cur?.progress?.value;
      current = cur && structuredClone(cur);
      all = qs;
      renderList();
      card.hidden = !cur;
      if (cur) {
        body.replaceChildren(h('strong', { text: cur.title }), h('span', { class: 'ib-quest-hint', text: cur.hint }));
        const m = meter(cur);
        if (m) body.append(m);
        if (cur.id !== id) replay('new'); else if (step) replay('step');
      }
      id = cur?.id ?? '';
    },
  };
}

export function createPrompt(cb: UICallbacks) {
  const label = h('span');
  const el = h('button', { class: 'ib-prompt', type: 'button', hidden: true, onclick: () => cb.onInteract() }, h('kbd', { text: 'E', 'aria-hidden': 'true' }), icon(ICON.tap), label);
  let last: string | null = null;
  return {
    el,
    set(text: string | null) {
      if (text === last) return;
      last = text;
      el.hidden = !text;
      if (text) label.textContent = text;
    },
  };
}

export function createWaypoint() {
  const needle = icon(ICON.needle, 'ib-way-needle'), meters = document.createTextNode('');
  const el = h('div', { class: 'ib-way', hidden: true, 'aria-hidden': 'true' }, needle, h('span', {}));
  el.lastElementChild!.append(meters);
  let on = false, deg = NaN, dist = -1;
  return {
    el,
    set(w: { angle: number; distance: number } | null) {
      if (!!w !== on) { on = !!w; el.hidden = !on; }
      if (!w) return;
      const d = Math.round((w.angle * 180) / Math.PI), m = Math.round(w.distance);
      if (d !== deg) { deg = d; needle.style.transform = `rotate(${d}deg)`; }
      if (m !== dist) { dist = m; meters.data = `${m} m`; }
    },
  };
}
