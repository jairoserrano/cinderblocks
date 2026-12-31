/** Teclado, ratón y rueda. El táctil lo aporta la interfaz. */
const KEYS: Record<string, string> = {
  KeyW: 'f', ArrowUp: 'f', KeyS: 'b', ArrowDown: 'b', KeyA: 'l', ArrowLeft: 'l', KeyD: 'r', ArrowRight: 'r',
  ShiftLeft: 'run', ShiftRight: 'run', Space: 'jump',
};

export class Input {
  enabled = false;
  lookX = 0;
  lookY = 0;
  zoom = 0;
  /** Teclas que no son de movimiento (e.code), con Ctrl/Cmd aparte. */
  onKey: (code: string, ctrl: boolean) => void = () => {};
  /** Clic sin arrastre, en px CSS; button 0 izquierdo, 2 derecho. */
  onClick: (x: number, y: number, button: number) => void = () => {};
  /** Última posición del ratón sobre el juego, o null. */
  pointer: { x: number; y: number } | null = null;
  private moved = 0;
  private held = new Set<string>();
  private jumpPressed = false;
  private drag: number | null = null;

  constructor(canvas: HTMLElement) {
    addEventListener('keydown', e => {
      if (!this.enabled || e.altKey) return;
      const el = e.target as HTMLElement;
      if (el.closest?.('input, textarea, select')) return;
      if (e.ctrlKey || e.metaKey) {
        if (e.code === 'KeyZ') { e.preventDefault(); this.onKey(e.code, true); }
        return;
      }
      const k = KEYS[e.code];
      if (k) {
        // Espacio activaría el último botón pulsado si conserva el foco.
        e.preventDefault();
        if (k === 'jump' && !e.repeat) this.jumpPressed = true;
        this.held.add(e.code);
      } else if (!e.repeat) this.onKey(e.code, false);
    });
    addEventListener('keyup', e => {
      if (this.enabled && e.code === 'Space' && !(e.target as HTMLElement).closest?.('input, textarea')) e.preventDefault();
      this.held.delete(e.code);
    });
    addEventListener('blur', () => this.reset());
    canvas.addEventListener('contextmenu', e => e.preventDefault());
    canvas.addEventListener('pointerdown', e => {
      if (!this.enabled || e.pointerType === 'touch') return;
      (document.activeElement as HTMLElement | null)?.blur?.();
      this.drag = e.pointerId;
      this.moved = 0;
      canvas.setPointerCapture(e.pointerId);
    });
    canvas.addEventListener('pointermove', e => {
      if (e.pointerType !== 'touch') this.pointer = { x: e.clientX, y: e.clientY };
      if (e.pointerId !== this.drag) return;
      this.moved += Math.abs(e.movementX) + Math.abs(e.movementY);
      this.lookX += e.movementX;
      this.lookY += e.movementY;
    });
    const end = (e: PointerEvent) => { if (e.pointerId === this.drag) this.drag = null; };
    canvas.addEventListener('pointerup', e => {
      if (this.enabled && e.pointerId === this.drag && this.moved < 6) this.onClick(e.clientX, e.clientY, e.button);
      end(e);
    });
    canvas.addEventListener('pointerleave', () => { this.pointer = null; });
    canvas.addEventListener('pointercancel', end);
    canvas.addEventListener('wheel', e => {
      if (!this.enabled) return;
      e.preventDefault();
      this.zoom += Math.sign(e.deltaY);
    }, { passive: false });
  }

  reset() {
    this.held.clear();
    this.jumpPressed = false;
    this.drag = null;
    this.lookX = this.lookY = this.zoom = 0;
  }

  private down(action: string) {
    for (const c of this.held) if (KEYS[c] === action) return 1;
    return 0;
  }
  get moveX() { return this.down('r') - this.down('l'); }
  get moveY() { return this.down('f') - this.down('b'); }
  get run() { return this.down('run') === 1; }
  get jumpHeld() { return this.down('jump') === 1; }
  /** Pulsación de salto pendiente; se consume al leerla. */
  takeJump() {
    const j = this.jumpPressed;
    this.jumpPressed = false;
    return j;
  }
}
