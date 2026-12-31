// Lógica de misiones y conversaciones. Sin Three.js ni DOM, para simular partidas completas con Node.
import type { DialogueNode, GameFact, QuestView, StoryEvent } from '../types';
import { FURNITURE } from '../data/build';
import { NPC_BY_ID, type NpcId } from '../data/npcs';
import { FRIENDS, LIA, PIXEL, TITLES, TOMAS, type FriendId, type Page, type QuestId, type Talk } from './script';

export const BLOCK_GOAL = 30, STAR_GOAL = 8, POT_GOAL = 3;
const FRIEND_IDS: FriendId[] = ['playa', 'bosque', 'cerro', 'torre'];
export const GIVER: Record<FriendId, NpcId> = { playa: 'coral', bosque: 'musgo', cerro: 'ambar', torre: 'nube' };
const ORDER: QuestId[] = ['inicio', 'parcela', 'casa', 'muebles', 'playa', 'bosque', 'cerro', 'torre', 'fiesta', 'estrellas'];
const BEDS = ['bed_single', 'bed_double', 'bunk_bed', 'cloud_bed'], LIGHTS = ['floor_lamp', 'table_lamp', 'fireplace', 'shell_lamp'];
const PLACE: Record<FriendId, string> = { playa: 'Coral, en Playa Sol', bosque: 'el Profe Musgo, en Bosque Seta', cerro: 'la abuela Ámbar, en el Cerro de Cristal', torre: 'el Capitán Nube, al pie de la Torre de Nubes' };

/** Destino de la flecha: un vecino, la parcela, la estrella más cercana o la bandera 1 de la torre. */
export type Target = { npc: NpcId } | 'parcela' | 'estrella' | 'bandera' | null;

const isId = (v: unknown): v is QuestId => ORDER.includes(v as QuestId);
const count = (v: unknown, max = 1e6) => (typeof v === 'number' && Number.isFinite(v) ? Math.max(0, Math.min(max, Math.floor(v))) : 0);
const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? (v as Record<string, unknown>) : {});
const list = (v: unknown): unknown[] => (Array.isArray(v) ? v : []);

export class QuestLog {
  readonly done = new Set<QuestId>();
  readonly unlocked = new Set<string>();
  /** Vecinos cuyo encargo ya se escuchó. */
  private readonly met = new Set<NpcId>();
  private readonly used = new Set<string>();
  private readonly talks = new Map<NpcId, number>();
  private furniture: Record<string, number> = {};
  private blocks = 0;
  private stars = 0;
  private starsTotal = 32;
  private checkpoint = -1;
  private visited = false;
  private here: string | null = null;
  private focus: FriendId = 'playa';
  private events: StoryEvent[] = [];
  private speaker: NpcId | null = null;
  private pages: Page[] = [];
  private views: { quest: QuestView | null; quests: QuestView[] } | null = null;
  private readonly heroName: () => string;
  /** La fiesta sigue mientras no se vayan de la parcela. */
  party = false;

  constructor(heroName: () => string) { this.heroName = heroName; }

  // ---------------------------------------------------------------- hechos
  fact(f: GameFact) {
    if (f.type === 'zone') {
      this.here = f.id;
      if (f.id === 'parcela') this.visited = true;
    } else if (f.type === 'star') {
      this.stars = Math.max(this.stars, count(f.collected));
      this.starsTotal = count(f.total) || this.starsTotal;
    } else if (f.type === 'checkpoint') this.checkpoint = Math.max(this.checkpoint, f.index);
    else if (f.type === 'home') {
      this.blocks = count(f.blocks);
      this.furniture = { ...f.furniture };
    } else this.used.add(f.furniture);
    this.advance();
  }

  /** El jugador pisa el islote (aunque el aviso de zona no se repita). */
  arrive() {
    if (this.here === 'parcela' && !(this.open('fiesta') && !this.done.has('fiesta'))) return;
    this.fact({ type: 'zone', id: 'parcela' });
  }

  private n(id: string) { return count(this.furniture[id]); }
  private has(ids: string[]) { return ids.some(id => this.n(id) > 0); }
  /** Muebles distintos además de una puerta, una cama y una luz. */
  private extras() {
    const all = Object.keys(this.furniture).filter(id => this.n(id) > 0).length;
    return Math.max(0, all - (this.has(['door']) ? 1 : 0) - (this.has(BEDS) ? 1 : 0) - (this.has(LIGHTS) ? 1 : 0));
  }
  private furnishSteps() { return (this.has(['door']) ? 1 : 0) + (this.has(BEDS) ? 1 : 0) + (this.has(LIGHTS) ? 1 : 0) + Math.min(3, this.extras()); }

  /** ¿Está cumplido el encargo? (falta ir a contarlo) */
  ready(id: FriendId) {
    return id === 'playa' ? this.stars >= Math.min(STAR_GOAL, this.starsTotal) : id === 'bosque' ? this.n('flower_pot') >= POT_GOAL && this.n('plant') >= 1
      : id === 'cerro' ? this.used.has('piano') : this.checkpoint >= 1;
  }

  open(id: QuestId): boolean {
    switch (id) {
      case 'inicio': case 'estrellas': return true;
      case 'parcela': return this.done.has('inicio');
      case 'casa': return this.done.has('parcela');
      case 'muebles': return this.done.has('casa');
      case 'fiesta': return FRIEND_IDS.every(q => this.done.has(q));
      default: return this.done.has('muebles');
    }
  }

  private complete(id: QuestId) {
    if (this.done.has(id)) return;
    this.done.add(id);
    this.events.push({ type: 'questDone', id, title: TITLES[id] });
    this.grant(id, true);
    if (FRIEND_IDS.includes(id as FriendId)) this.here = null; // la fiesta empieza al volver, no antes
    if (id === 'fiesta') { this.party = true; this.events.push({ type: 'finale' }); }
  }
  private grant(id: QuestId, tell: boolean) {
    for (const d of FURNITURE) if (d.unlock === id && !this.unlocked.has(d.id)) {
      this.unlocked.add(d.id);
      if (tell) this.events.push({ type: 'unlock', furniture: d.id });
    }
  }

  /** Completa lo que ya se cumple; una misión puede abrir la siguiente ya resuelta. */
  private advance() {
    this.views = null;
    const go = (id: QuestId, ok: boolean) => { if (ok && this.open(id)) this.complete(id); };
    go('parcela', this.visited || this.blocks > 0);
    go('casa', this.blocks >= BLOCK_GOAL);
    go('muebles', this.met.has('tomas') && this.furnishSteps() >= 6);
    go('fiesta', this.here === 'parcela');
    go('estrellas', this.stars >= this.starsTotal);
    if (!this.done.has('fiesta')) for (const q of FRIEND_IDS) if (this.open(q) && this.met.has(GIVER[q]) && !this.done.has(q) && this.ready(q) && !this.noticed.has(q)) { this.noticed.add(q); this.focus = q; }
  }
  /** Encargos cuya entrega ya se señaló una vez con la flecha. */
  private readonly noticed = new Set<FriendId>();

  takeEvents(): StoryEvent[] {
    if (this.speaker || !this.events.length) return []; // los avisos esperan a que termine la charla
    return this.events.splice(0);
  }

  // ---------------------------------------------------------------- misiones a la vista
  private current(): QuestId | null {
    for (const q of ['inicio', 'parcela', 'casa', 'muebles'] as const) if (!this.done.has(q)) return q;
    if (!this.done.has(this.focus)) return this.focus;
    return FRIEND_IDS.find(q => !this.done.has(q)) ?? (!this.done.has('fiesta') ? 'fiesta' : !this.done.has('estrellas') ? 'estrellas' : null);
  }
  private missing() {
    const m = [!this.has(['door']) && 'una puerta', !this.has(BEDS) && 'una cama', !this.has(LIGHTS) && 'una luz (lámpara o chimenea)'].filter(Boolean) as string[];
    const e = 3 - Math.min(3, this.extras());
    if (e) m.push(e === 1 ? '1 mueble diferente más' : `${e} muebles diferentes más`);
    return m.length > 1 ? `${m.slice(0, -1).join(', ')} y ${m.at(-1)}` : m[0] ?? '';
  }
  private hint(id: QuestId): string {
    const met = (q: FriendId) => this.met.has(GIVER[q]);
    if (FRIEND_IDS.includes(id as FriendId)) {
      const q = id as FriendId;
      if (!met(q)) return `Visita a ${PLACE[q]}.`;
      if (this.ready(q)) return `¡Listo! Vuelve con ${PLACE[q]}.`;
    }
    switch (id) {
      case 'inicio': return 'Habla con Lía en la plaza. Acércate y usa la tecla E o el botón de hablar.';
      case 'parcela': return 'Cruza el Pueblo Colorín y el puente de madera hasta Tu Parcela.';
      case 'casa': return 'Abre Construir (tecla B o el botón). Pon 30 bloques en tu parcela o elige una casa en Construir → Casas.';
      case 'muebles': {
        const m = this.missing();
        if (!m) return 'Cuéntale a Don Tomás, en el pueblo, que tu casa ya tiene muebles.';
        return this.met.has('tomas') ? `En Construir → Muebles, pon en tu parcela: ${m}.` : 'Habla con Don Tomás, el carpintero, frente a la tienda del pueblo.';
      }
      case 'playa': return `Junta ${STAR_GOAL} estrellas en total. Busca en la playa, la plaza y el bosque.`;
      case 'bosque': return `Pon en tu parcela ${POT_GOAL} materas (Exterior) y 1 planta (Decoración).`;
      case 'cerro': return 'Pon un piano (Sala) en tu parcela, acércate y tócalo.';
      case 'torre': return 'Salta por las plataformas de la torre hasta la bandera del punto de control 1.';
      case 'fiesta': return 'Vuelve a tu parcela. Algo raro está pasando por allá…';
      case 'estrellas': return 'Encuentra todas las estrellas de la isla. Hay en techos, islotes y hasta en las nubes.';
    }
  }
  private progress(id: QuestId): QuestView['progress'] {
    const p = (value: number, goal: number) => ({ value: Math.min(value, goal), goal });
    if (this.done.has(id)) return undefined;
    switch (id) {
      case 'casa': return p(this.blocks, BLOCK_GOAL);
      case 'muebles': return p(this.furnishSteps(), 6);
      case 'playa': return p(this.stars, Math.min(STAR_GOAL, this.starsTotal));
      case 'bosque': return p(Math.min(POT_GOAL, this.n('flower_pot')) + Math.min(1, this.n('plant')), POT_GOAL + 1);
      case 'estrellas': return p(this.stars, this.starsTotal);
    }
    return undefined;
  }
  private view(id: QuestId): QuestView {
    const progress = this.progress(id), done = this.done.has(id);
    return { id, title: TITLES[id], hint: done ? '¡Completada!' : this.hint(id), ...(progress ? { progress } : {}), done };
  }
  private refresh() {
    if (this.views) return this.views;
    const c = this.current();
    // Las secundarias aparecen al conocer a Lía; el resto, cuando se abren.
    const quests = ORDER.filter(q => this.done.has(q) || (this.open(q) && (q !== 'estrellas' || this.done.has('inicio')))).map(q => this.view(q));
    return (this.views = { quest: c && this.view(c), quests });
  }
  get quest() { return this.refresh().quest; }
  get quests() { return this.refresh().quests; }

  target(): Target {
    const c = this.current();
    if (!c || c === 'estrellas') return null;
    if (c === 'inicio') return { npc: 'lia' };
    if (c === 'parcela' || c === 'casa' || c === 'fiesta') return 'parcela';
    if (c === 'muebles') return this.met.has('tomas') && this.missing() ? 'parcela' : { npc: 'tomas' };
    const q = c as FriendId;
    if (!this.met.has(GIVER[q]) || this.ready(q)) return { npc: GIVER[q] };
    return q === 'playa' ? 'estrella' : q === 'torre' ? 'bandera' : 'parcela';
  }

  /** '!' = tiene un encargo nuevo; '?' = espera noticias tuyas y ya las tienes. */
  mark(id: NpcId): '!' | '?' | null {
    if (id === 'lia') return this.done.has('inicio') ? null : '!';
    if (id === 'tomas') return !this.open('muebles') || this.done.has('muebles') || this.met.has('tomas') ? null : this.missing() ? '!' : '?';
    const q = FRIEND_IDS.find(f => GIVER[f] === id);
    if (!q || !this.open(q) || this.done.has(q)) return null;
    return this.met.has(id) ? (this.ready(q) ? '?' : null) : '!';
  }

  // ---------------------------------------------------------------- conversación
  get talkingTo() { return this.speaker; }

  talk(id: string): DialogueNode {
    const npc = NPC_BY_ID.has(id) ? (id as NpcId) : 'lia';
    this.speaker = npc;
    const k = this.talks.get(npc) ?? 0;
    this.talks.set(npc, k + 1);
    this.pages = [...this.choose(npc, k)];
    this.advance();
    return this.node()!;
  }

  answer(option: number): DialogueNode | null {
    if (!this.speaker) return null;
    const p = this.pages.shift();
    if (p && typeof p !== 'string') this.pages.unshift(...(p.o[option] ?? p.o[0])[1]);
    const next = this.node();
    if (!next) this.close();
    return next;
  }
  close() { this.speaker = null; this.pages = []; }

  private node(): DialogueNode | null {
    const p = this.pages[0], npc = NPC_BY_ID.get(this.speaker!);
    if (p === undefined || !npc) return null;
    const text = (typeof p === 'string' ? p : p.t).replaceAll('{n}', this.heroName().trim() || 'tú').replaceAll('{pista}', this.pista);
    return { speaker: npc.name, role: npc.role, look: npc.look, text, options: typeof p === 'string' ? [] : p.o.map(o => o[0]) };
  }
  private pista = '';
  /** Lía ya dio la bienvenida en la fiesta. */
  private toasted = false;

  /** Elige qué dice y aplica de inmediato el avance: cerrar a medias nunca deja una misión a medias. */
  private choose(npc: NpcId, k: number): Talk {
    const pick = (a: Talk[]) => a[k % a.length];
    if (npc === 'lia') return this.lia(k);
    if (npc === 'tomas') {
      if (this.party) return pick(TOMAS.party);
      if (!this.done.has('inicio')) return pick(TOMAS.before);
      if (!this.open('muebles')) return pick(TOMAS.early);
      if (this.done.has('muebles')) return pick(this.done.has('fiesta') ? TOMAS.after : TOMAS.done);
      const m = this.missing(), first = !this.met.has('tomas');
      this.met.add('tomas');
      this.pista = `Pon ${m}.`;
      return !m ? TOMAS.finish : first ? TOMAS.offer : pick(TOMAS.active);
    }
    if (npc === 'pixel') {
      if (this.party) return pick(PIXEL.party);
      if (this.done.has('fiesta')) return pick(PIXEL.after);
      const c = this.current();
      return pick(c === 'inicio' ? PIXEL.before : c === 'parcela' ? PIXEL.parcela : c === 'casa' ? PIXEL.casa : c === 'muebles' ? PIXEL.muebles : c === 'fiesta' ? PIXEL.fiesta : PIXEL.vecinos);
    }
    const q = FRIEND_IDS.find(f => GIVER[f] === npc)!, T = FRIENDS[q];
    if (this.party) return pick(T.party);
    if (!this.done.has('inicio')) return pick(T.before);
    if (!this.open(q)) return pick(T.early);
    if (this.done.has(q)) return pick(this.done.has('fiesta') ? T.after : T.done);
    const first = !this.met.has(npc);
    this.met.add(npc);
    this.focus = q;
    if (this.ready(q)) { this.complete(q); return first ? T.already : T.finish; }
    return first ? T.offer : pick(T.active);
  }

  private lia(k: number): Talk {
    if (!this.done.has('inicio')) { this.complete('inicio'); return LIA.intro; }
    if (this.party && !this.toasted) { this.toasted = true; return LIA.party; }
    const after = this.done.has('fiesta'), hello = after ? LIA.helloAfter : LIA.hello, c = this.current(), now = LIA.remind[c ?? 'libre'];
    const v = c && this.view(c), extra = v && v.hint !== now && c !== 'fiesta' && c !== 'estrellas' ? [v.hint] : [];
    return [{ t: hello[k % hello.length], o: [
      [LIA.ask.now, [now, ...extra]],
      [LIA.ask.wind, after ? LIA.windAfter : LIA.wind],
      [LIA.ask.tip, LIA.tips[k % LIA.tips.length]],
      [LIA.ask.bye, LIA.bye],
    ] }];
  }

  // ---------------------------------------------------------------- guardado
  /** Colores encendidos del Arco, en el orden rojo, naranja, amarillo, verde, celeste, azul, morado. */
  lights() { return (['casa', 'muebles', 'playa', 'bosque', 'fiesta', 'torre', 'cerro'] as QuestId[]).map(q => this.done.has(q)); }

  serialize() {
    return {
      v: 1, done: [...this.done], met: [...this.met], used: [...this.used], talks: Object.fromEntries(this.talks), noticed: [...this.noticed],
      blocks: this.blocks, furniture: this.furniture, stars: this.stars, starsTotal: this.starsTotal, checkpoint: this.checkpoint, visited: this.visited, focus: this.focus,
    };
  }

  /** Reemplaza el estado; lo que no se entienda se ignora y las misiones sueltas sin sus previas se descartan. */
  load(data: unknown) {
    const d = obj(data), done = new Set(list(d.done).filter(isId));
    this.done.clear(); this.unlocked.clear(); this.met.clear(); this.used.clear(); this.talks.clear(); this.noticed.clear();
    this.close();
    this.events = [];
    this.party = false;
    this.here = null;
    this.views = null;
    for (const v of list(d.met)) if (NPC_BY_ID.has(v as string)) this.met.add(v as NpcId);
    for (const v of list(d.used)) if (typeof v === 'string') this.used.add(v);
    for (const v of list(d.noticed)) if (FRIEND_IDS.includes(v as FriendId)) this.noticed.add(v as FriendId);
    for (const [id, v] of Object.entries(obj(d.talks))) if (NPC_BY_ID.has(id)) this.talks.set(id as NpcId, count(v));
    this.furniture = Object.fromEntries(Object.entries(obj(d.furniture)).map(([id, v]) => [id, count(v)]).filter(([, v]) => v));
    this.blocks = count(d.blocks);
    this.starsTotal = count(d.starsTotal) || 32;
    this.stars = Math.min(count(d.stars), this.starsTotal);
    this.checkpoint = typeof d.checkpoint === 'number' && Number.isInteger(d.checkpoint) ? Math.max(-1, Math.min(3, d.checkpoint)) : -1;
    this.visited = d.visited === true;
    this.focus = FRIEND_IDS.includes(d.focus as FriendId) ? (d.focus as FriendId) : 'playa';
    for (const q of ORDER) if (done.has(q) && this.open(q)) { this.done.add(q); this.grant(q, false); }
  }
}
