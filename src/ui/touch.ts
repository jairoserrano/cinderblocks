import { ICON } from './art';
import { h, icon } from './dom';

const RADIUS = 46;
const DEAD = 0.14;
const TAP_MS = 300;
const TAP_PX = 10;

/** Palanca a la izquierda, salto a la derecha y arrastre en el resto para mirar. */
export function createTouch() {
  const knob = h('div', { class: 'ib-knob' });
  const base = h('div', { class: 'ib-stick' }, knob);
  const zone = h('div', { class: 'ib-stick-zone' }, base);
  const jumpBtn = h('button', { class: 'ib-jump', type: 'button', 'aria-label': 'Saltar' }, icon(ICON.jump));
  const el = h('div', { class: 'ib-touch' }, zone, jumpBtn);

  let stick: number | null = null, looker: number | null = null;
  let moveX = 0, moveY = 0, jump = false, lookX = 0, lookY = 0, px = 0, py = 0;
  let tap: { x: number; y: number } | null = null, downX = 0, downY = 0, downAt = 0, still = false;

  function moveStick(e: PointerEvent) {
    const r = base.getBoundingClientRect();
    let dx = (e.clientX - r.left - r.width / 2) / RADIUS, dy = (e.clientY - r.top - r.height / 2) / RADIUS;
    const len = Math.hypot(dx, dy);
    if (len > 1) { dx /= len; dy /= len; }
    knob.style.transform = `translate(${dx * RADIUS}px, ${dy * RADIUS}px)`;
    const live = len > DEAD;
    moveX = live ? dx : 0;
    moveY = live ? -dy : 0;
  }
  function releaseStick() {
    stick = null;
    moveX = moveY = 0;
    knob.style.transform = '';
    base.classList.remove('on');
  }
  function reset() {
    releaseStick();
    looker = null;
    tap = null;
    jump = false;
    lookX = lookY = 0;
    jumpBtn.classList.remove('on');
  }

  zone.addEventListener('pointerdown', e => {
    if (stick !== null) return;
    e.stopPropagation();
    stick = e.pointerId;
    zone.setPointerCapture(e.pointerId);
    base.classList.add('on');
    moveStick(e);
  });
  zone.addEventListener('pointermove', e => { if (e.pointerId === stick) moveStick(e); });
  for (const t of ['pointerup', 'pointercancel', 'lostpointercapture'] as const)
    zone.addEventListener(t, e => { if (e.pointerId === stick) releaseStick(); });

  jumpBtn.addEventListener('pointerdown', e => {
    e.stopPropagation();
    jump = true;
    jumpBtn.classList.add('on');
  });
  for (const t of ['pointerup', 'pointercancel', 'pointerleave'] as const)
    jumpBtn.addEventListener(t, () => {
      jumpBtn.classList.remove('on');
      if (t === 'pointercancel') jump = false;
    });
  // Activación con teclado o lector de pantalla (sin puntero).
  jumpBtn.addEventListener('click', e => { if (e.detail === 0) jump = true; });

  el.addEventListener('pointerdown', e => {
    if (looker !== null || e.target !== el) return;
    looker = e.pointerId;
    px = downX = e.clientX;
    py = downY = e.clientY;
    downAt = e.timeStamp;
    still = true;
    el.setPointerCapture(e.pointerId);
  });
  el.addEventListener('pointermove', e => {
    if (e.pointerId !== looker) return;
    lookX += e.clientX - px;
    lookY += e.clientY - py;
    px = e.clientX;
    py = e.clientY;
    if (Math.hypot(px - downX, py - downY) >= TAP_PX) still = false;
  });
  for (const t of ['pointerup', 'pointercancel', 'lostpointercapture'] as const)
    el.addEventListener(t, e => {
      if (e.pointerId !== looker) return;
      looker = null;
      if (t === 'pointerup' && still && e.timeStamp - downAt < TAP_MS && Math.hypot(e.clientX - downX, e.clientY - downY) < TAP_PX) tap = { x: e.clientX, y: e.clientY };
    });

  el.addEventListener('contextmenu', e => e.preventDefault());
  addEventListener('blur', reset);
  document.addEventListener('visibilitychange', () => { if (document.hidden) reset(); });

  return {
    el,
    reset,
    read() {
      const r = { moveX, moveY, jump, lookX, lookY, tap };
      jump = false;
      tap = null;
      lookX = lookY = 0;
      return r;
    },
  };
}
