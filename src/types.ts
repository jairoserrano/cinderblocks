// Contratos compartidos entre módulos. No cambiar sin avisar al integrador.
import type { Group, Object3D, Vector3 } from 'three';
import type { HairId, HatId, GlassesId, BackId, FaceId, PatternId } from './data/catalog';

/** Apariencia completa de un personaje. Los colores son '#rrggbb'. */
export interface AvatarLook {
  name: string;
  skinColor: string;
  face: FaceId;
  hair: HairId;
  hairColor: string;
  hat: HatId;
  hatColor: string;
  glasses: GlassesId;
  glassesColor: string;
  back: BackId;
  backColor: string;
  pattern: PatternId;
  shirtColor: string;
  shirtColor2: string;
  pantsColor: string;
  shoesColor: string;
}

export type EmoteId = 'wave' | 'dance' | 'jump' | 'spin';

/** src/avatar/Avatar.ts exporta: loadAvatarAssets(): Promise<void> y class Avatar implements IAvatar (constructor(look)). */
export interface IAvatar {
  /** Origen en los pies, mira hacia +Z, altura ~1.8 sin accesorios. */
  readonly object: Group;
  applyLook(look: AvatarLook): void;
  /** speed en m/s horizontal (caminar ~4, correr ~8); vy velocidad vertical. */
  setMotion(m: { speed: number; grounded: boolean; vy: number }): void;
  playEmote(id: EmoteId): void;
  /** Postura fija: sit = caderas a 0.5 m del origen, piernas al frente; lie = boca arriba, cabeza hacia −Z, origen en el centro del cuerpo a la altura del colchón. */
  setPose(pose: 'none' | 'sit' | 'lie'): void;
  update(dt: number): void;
  dispose(): void;
}

/** Caja alineada a los ejes. Las plataformas móviles mutan min/max y publican el desplazamiento del frame en delta. */
export interface Collider {
  min: Vector3;
  max: Vector3;
  kind: 'solid' | 'bounce';
  /** Velocidad vertical al pisar un 'bounce'. */
  bounce?: number;
  delta?: Vector3;
}

export type WorldEvent =
  | { type: 'star'; id: number; collected: number; total: number }
  | { type: 'checkpoint'; index: number; label: string }
  | { type: 'zone'; id: ZoneId; label: string };

export type ZoneId = 'plaza' | 'pueblo' | 'bosque' | 'playa' | 'cerro' | 'torre' | 'parcela';

/** src/world/World.ts exporta: createWorld(scene: Scene): Promise<IWorld>. Añade también luces, cielo y niebla. */
export interface IWorld {
  readonly spawn: Vector3;
  /** Giro Y inicial del jugador (0 = mira a +Z). */
  readonly spawnYaw: number;
  /** Punto (pies) y giro donde posa el avatar en el creador, con fondo bonito y ~6 m libres delante. */
  readonly showcase: { position: Vector3; yaw: number };
  readonly colliders: Collider[];
  /** Por debajo de esta Y el jugador reaparece. */
  readonly killY: number;
  readonly starsTotal: number;
  /** Mueve plataformas, anima y detecta estrellas, checkpoints y zonas. playerPos = pies; null en el creador. */
  update(dt: number, playerPos: Vector3 | null): WorldEvent[];
  /** Último checkpoint (o spawn). */
  respawnPoint(): Vector3;
  /** Marca como recogidas (sin eventos ni animación) las estrellas de una partida guardada. */
  restoreStars(ids: number[]): void;
  starsTaken(): number[];
  /** null si se puede construir en esa celda; si no, motivo breve en español. Solo mira el mundo fijo, no los bloques. */
  canBuild(x: number, y: number, z: number): string | null;
  /** Rayo contra terreno y objetos fijos: distancia y normal, o null. */
  raycast(origin: Vector3, dir: Vector3, max: number): { distance: number; normal: Vector3 } | null;
  /** Fuegos artificiales durante unos segundos. */
  celebrate(at: Vector3): void;
}

export interface UICallbacks {
  /** En cada cambio del creador, para la vista previa en vivo. */
  onLookChange(look: AvatarLook): void;
  /** Gira la vista previa (radianes) al arrastrar sobre ella. */
  onPreviewRotate(deltaYaw: number): void;
  onPlay(look: AvatarLook): void;
  onOpenCreator(): void;
  onEmote(id: EmoteId): void;
  onPause(paused: boolean): void;
  /** Botón o aviso de interacción (la tecla E la maneja el integrador). */
  onInteract(): void;
  /** Opción elegida del diálogo; en nodos sin opciones, 0 = continuar. */
  onDialogue(option: number): void;
  onIntroNext(): void;
  onIntroSkip(): void;
  onReplayIntro(): void;
  onBuildToggle(on: boolean): void;
  onBuildSelect(sel: BuildSelection): void;
  onBuildRotate(): void;
  onBuildUndo(): void;
  /** Construye la casa prefabricada elegida (la UI ya confirmó). */
  onPrefab(id: string): void;
  /** Borra todo lo construido en la parcela (la UI ya confirmó). */
  onClearLot(): void;
}

/** src/ui/UI.ts exporta: createUI(root: HTMLElement, cb: UICallbacks): IUI. */
export interface IUI {
  setLoading(progress: number, done?: boolean): void;
  showCreator(): void;
  showHud(): void;
  setStars(collected: number, total: number): void;
  toast(message: string): void;
  /** Zona libre de la pantalla donde se ve el avatar en el creador (px CSS). */
  previewRect(): { x: number; y: number; width: number; height: number };
  /** Controles táctiles: move en -1..1 (y positivo = adelante); look = px arrastrados desde la última lectura. */
  readTouch(): { moveX: number; moveY: number; jump: boolean; lookX: number; lookY: number; /** Toque corto sin arrastre (px CSS), para construir. */ tap: { x: number; y: number } | null };
  readonly currentLook: AvatarLook;
  /** Texto del aviso junto al botón de interacción, p. ej. "Hablar con Lía"; null lo oculta. Se llama cada frame: no tocar el DOM si no cambia. */
  setPrompt(text: string | null): void;
  /** Muestra un nodo de diálogo o cierra (null). Mientras hay diálogo se oculta el resto del HUD. */
  showDialogue(node: DialogueNode | null): void;
  /** Tarjeta narrativa de la introducción sobre el vuelo de cámara; null la cierra y devuelve el HUD. */
  showIntro(card: { title: string; text: string; index: number; total: number } | null): void;
  /** Misión actual en el HUD y lista completa para el menú "Misiones". */
  setQuests(current: QuestView | null, all: QuestView[]): void;
  /** Dirección del objetivo respecto a la cámara (radianes, 0 = al frente, + = derecha) y metros; null oculta la flecha. Se llama cada frame. */
  setWaypoint(w: { angle: number; distance: number } | null): void;
  /** null = fuera del modo construcción. */
  setBuild(state: BuildState | null): void;
  setUnlocked(ids: ReadonlySet<string>): void;
  /** Cierra inventario u otro panel de construcción; true si había algo abierto. */
  closePanels(): boolean;
}

// ------------------------------------------------------------------ construcción
export type Rot = 0 | 1 | 2 | 3;
export type BuildSelection =
  | { tool: 'block'; id: string }
  | { tool: 'furniture'; id: string; color: string }
  | { tool: 'remove' };
export interface BuildState { selection: BuildSelection; blocks: number; furniture: number; canUndo: boolean; inLot: boolean }

/** rot gira alrededor de +Y en pasos de 90°: rotation.y = rot·π/2. En las escaleras con rot=0 la parte alta está en −Z (se sube caminando hacia −Z). Las losas ocupan la mitad inferior. */
export interface BlockCell { id: string; rot: Rot }
export interface VoxelHit { x: number; y: number; z: number; normal: Vector3; distance: number }

/** src/build/Voxels.ts exporta: class Voxels implements IVoxels (constructor()), blockThumb(id): string (data URL, síncrono, con caché) y PREFABS: Prefab[] (src/build/prefabs.ts). */
export interface IVoxels {
  readonly object: Group;
  readonly count: number;
  get(x: number, y: number, z: number): BlockCell | null;
  /** false si está fuera de GRID, supera MAX_BLOCKS o el id no existe. */
  set(x: number, y: number, z: number, cell: BlockCell | null): boolean;
  /** Reconstruye mallas pendientes, repartidas entre frames. */
  update(dt: number): void;
  raycast(origin: Vector3, dir: Vector3, max: number): VoxelHit | null;
  /** Añade a out las cajas que tocan la región (reutiliza objetos: válidos hasta la siguiente llamada). */
  collectColliders(min: Vector3, max: Vector3, out: Collider[]): void;
  forEach(fn: (x: number, y: number, z: number, cell: BlockCell) => void): void;
  serialize(): number[];
  /** Tolera datos dañados. */
  load(data: unknown): void;
}
/** Coordenadas relativas a la esquina mínima; y=0 es la primera capa sobre el suelo. furniture usa x,z del centro. */
export interface Prefab {
  id: string; label: string; description: string; size: [number, number, number];
  blocks: { x: number; y: number; z: number; id: string; rot?: Rot }[];
  furniture: { id: string; x: number; y: number; z: number; rot: Rot; color?: string }[];
}

/** x,z = centro de la huella; y = base. La huella gira con rot (1 y 3 intercambian ancho y fondo). */
export interface Placed { uid: number; id: string; x: number; y: number; z: number; rot: Rot; color: string; on: boolean }
/** src/build/Furniture.ts exporta: loadFurnitureAssets(): Promise<void> y class Furniture implements IFurniture. Miniaturas en public/thumbs/<id>.webp (192×192, fondo transparente). */
export interface IFurniture {
  readonly object: Group;
  readonly items: ReadonlyMap<number, Placed>;
  add(p: Omit<Placed, 'uid'> & { uid?: number }): Placed | null;
  remove(uid: number): Placed | null;
  /** Muebles apoyados directamente sobre este. */
  onTopOf(uid: number): number[];
  /** Solo contra otros muebles (los bloques los mira el integrador). Las alfombras no estorban; un 'top' puede apoyar sobre la cara superior de otro. */
  fits(p: Omit<Placed, 'uid'>): boolean;
  /** Altura de apoyo del mueble bajo ese punto, o null. */
  topAt(x: number, y: number, z: number): number | null;
  raycast(origin: Vector3, dir: Vector3, max: number): { uid: number; distance: number; normal: Vector3 } | null;
  /** Interruptor o puerta; devuelve el nuevo estado. Las puertas abiertas no bloquean el paso. */
  toggle(uid: number): boolean;
  /** Dónde acomodar al personaje en muebles sit/lie. */
  seat(uid: number): { position: Vector3; yaw: number; pose: 'sit' | 'lie' } | null;
  /** Modelo translúcido para la vista previa (origen como Placed). setValid lo tiñe de verde o rojo. */
  createGhost(id: string, color: string): { object: Object3D; setValid(ok: boolean): void; dispose(): void };
  collectColliders(min: Vector3, max: Vector3, out: Collider[]): void;
  update(dt: number, playerPos: Vector3): void;
  serialize(): unknown[];
  load(data: unknown): void;
}

// ------------------------------------------------------------------ historia
export interface DialogueNode {
  speaker: string; role: string;
  /** Aspecto del vecino, para el retrato 2D (figure() de src/ui/art.ts). */
  look: AvatarLook;
  text: string;
  options: string[];
}
export interface QuestView { id: string; title: string; hint: string; progress?: { value: number; goal: number }; done: boolean }
/** Hechos del juego que hacen avanzar las misiones. home = estado actual de la parcela. */
export type GameFact =
  | { type: 'zone'; id: ZoneId }
  | { type: 'star'; collected: number; total: number }
  | { type: 'checkpoint'; index: number }
  | { type: 'home'; blocks: number; furniture: Record<string, number> }
  | { type: 'use'; furniture: string };
export type StoryEvent =
  | { type: 'questDone'; id: string; title: string }
  | { type: 'unlock'; furniture: string }
  | { type: 'finale' };
export interface IntroShot { title: string; text: string; from: [number, number, number]; to: [number, number, number]; lookFrom: [number, number, number]; lookTo: [number, number, number]; seconds: number }

/** src/story/Story.ts exporta: createStory(scene: Scene, heroName: () => string): IStory (llamar tras loadAvatarAssets) e INTRO: IntroShot[]. */
export interface IStory {
  /** Cajas de los vecinos. */
  readonly colliders: Collider[];
  update(dt: number, playerPos: Vector3 | null): void;
  /** Vecino con quien se puede hablar ahora (~2.6 m). */
  nearest(playerPos: Vector3): { id: string; name: string } | null;
  /** Abre la conversación; el vecino mira al jugador. */
  talk(id: string): DialogueNode;
  /** Responde; null = termina. Los avances de misión salen por takeEvents. */
  answer(option: number): DialogueNode | null;
  fact(f: GameFact): void;
  /** Eventos pendientes; los vacía. */
  takeEvents(): StoryEvent[];
  readonly quest: QuestView | null;
  readonly quests: QuestView[];
  readonly unlocked: ReadonlySet<string>;
  /** Punto del objetivo actual, o null. */
  waypoint(): Vector3 | null;
  serialize(): unknown;
  load(data: unknown): void;
}

