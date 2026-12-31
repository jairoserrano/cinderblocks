type Props = Record<string, string | number | boolean | ((e: any) => void) | undefined>;

/** Crea un elemento. `text` usa textContent; `svg` solo recibe dibujos propios de art.ts. */
export function h<K extends keyof HTMLElementTagNameMap>(tag: K, props: Props = {}, ...kids: (Node | string | null)[]): HTMLElementTagNameMap[K] {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(props)) {
    if (v === undefined || v === false) continue;
    if (typeof v === 'function') el.addEventListener(k.slice(2), v);
    else if (k === 'text') el.textContent = String(v);
    else if (k === 'svg') el.innerHTML = String(v);
    else el.setAttribute(k, v === true ? '' : String(v));
  }
  for (const c of kids) if (c) el.append(c);
  return el;
}

export const icon = (svg: string, cls = 'ib-ico') => h('span', { class: cls, svg });

/** Reescribe un dibujo solo si cambió. */
const drawn = new WeakMap<Element, string>();
export function draw(el: Element, svg: string) {
  if (drawn.get(el) === svg) return;
  drawn.set(el, svg);
  el.innerHTML = svg;
}
