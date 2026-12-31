// Efectos cortos sintetizados con WebAudio; no hay archivos ni música.
export type SoundId = 'click' | 'star' | 'jump' | 'land' | 'checkpoint' | 'place' | 'remove' | 'talk' | 'quest' | 'error' | 'door' | 'piano';

const KEY = 'iriblocks.muted';
let muted = false;
try { muted = localStorage.getItem(KEY) === '1'; } catch { /* sin almacenamiento */ }

let ctx: AudioContext | null = null;
let out: GainNode;

function audio(): AudioContext | null {
  // Antes del primer gesto el navegador bloquea el audio y se queja en consola.
  if (!ctx && navigator.userActivation && !navigator.userActivation.hasBeenActive) return null;
  if (!ctx) {
    ctx = new AudioContext();
    out = ctx.createGain();
    out.gain.value = 0.35;
    out.connect(ctx.destination);
  }
  if (ctx.state !== 'running') void ctx.resume().catch(() => {});
  return ctx;
}

function tone(ac: AudioContext, type: OscillatorType, from: number, to: number, delay: number, dur: number, vol: number) {
  const t = ac.currentTime + delay;
  const osc = ac.createOscillator();
  const g = ac.createGain();
  osc.type = type;
  osc.frequency.setValueAtTime(from, t);
  osc.frequency.exponentialRampToValueAtTime(to, t + dur);
  g.gain.setValueAtTime(0.0001, t);
  g.gain.exponentialRampToValueAtTime(vol, t + 0.008);
  g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  osc.connect(g).connect(out);
  osc.start(t);
  osc.stop(t + dur + 0.02);
}

const FX: Record<SoundId, (ac: AudioContext) => void> = {
  click: a => tone(a, 'triangle', 620, 880, 0, 0.07, 0.35),
  star: a => [988, 1319, 1976].forEach((f, i) => tone(a, 'sine', f, f, i * 0.07, 0.28, 0.5)),
  jump: a => tone(a, 'square', 260, 620, 0, 0.16, 0.16),
  land: a => tone(a, 'sine', 170, 60, 0, 0.12, 0.6),
  checkpoint: a => [523, 659, 784, 1047].forEach((f, i) => tone(a, 'triangle', f, f, i * 0.09, 0.32, 0.5)),
  place: a => { tone(a, 'triangle', 300, 190, 0, 0.09, 0.6); tone(a, 'square', 900, 500, 0, 0.03, 0.1); },
  remove: a => { tone(a, 'triangle', 240, 420, 0, 0.08, 0.45); tone(a, 'square', 500, 180, 0.03, 0.07, 0.1); },
  talk: a => [430, 540, 480].forEach((f, i) => tone(a, 'triangle', f, f * 1.12, i * 0.065, 0.06, 0.28)),
  quest: a => { [587, 740, 880, 1175].forEach((f, i) => tone(a, 'triangle', f, f, i * 0.1, 0.3, 0.45)); [740, 880, 1480].forEach(f => tone(a, 'sine', f, f, 0.42, 0.6, 0.25)); },
  error: a => [230, 185].forEach((f, i) => tone(a, 'triangle', f, f * 0.94, i * 0.1, 0.11, 0.45)),
  door: a => { tone(a, 'sawtooth', 150, 250, 0, 0.2, 0.07); tone(a, 'triangle', 170, 95, 0.2, 0.1, 0.6); },
  // Melodía propia: [semitonos desde do central, inicio en corcheas, duración en corcheas].
  piano: a => ([[7, 0, 1], [9, 1, 1], [12, 2, 2], [16, 4, 1], [14, 5, 1], [12, 6, 1], [9, 7, 1], [14, 8, 2], [7, 10, 1], [12, 11, 4], [-12, 0, 4], [-5, 4, 4], [-7, 8, 3], [-12, 11, 5], [4, 11, 4]] as const).forEach(([n, at, len]) => {
    const f = 261.63 * 2 ** (n / 12);
    tone(a, 'triangle', f, f, at * 0.17, len * 0.17 + 0.35, n < 0 ? 0.3 : 0.4);
    tone(a, 'sine', f * 2, f * 2, at * 0.17, len * 0.1 + 0.12, 0.1);
  }),
};

export const sound = {
  play(id: SoundId) {
    if (muted) return;
    try {
      const ac = audio();
      if (ac) FX[id](ac);
    } catch { /* el juego sigue sin sonido */ }
  },
  get muted() { return muted; },
  set muted(v: boolean) {
    muted = v;
    try { localStorage.setItem(KEY, v ? '1' : '0'); } catch { /* solo esta sesión */ }
  },
};
