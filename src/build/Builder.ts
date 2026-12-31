import { BoxGeometry, EdgesGeometry, Group, LineBasicMaterial, LineSegments, Mesh, MeshBasicMaterial, Raycaster, Vector2, Vector3, type PerspectiveCamera } from 'three';
import { BLOCKS, FURNITURE_BY_ID, LOT, MAX_BLOCKS, MAX_FURNITURE, type BlockShape } from '../data/build';
import type { BlockCell, BuildSelection, Collider, IFurniture, IVoxels, IWorld, Placed, Prefab, Rot } from '../types';

type Op =
  | { t: 'block'; x: number; y: number; z: number; before: BlockCell | null; after: BlockCell | null }
  | { t: 'add' | 'remove'; p: Placed };
type Hit = { point: Vector3; normal: Vector3; distance: number; block?: { x: number; y: number; z: number }; uid?: number };
type Plan =
  | { kind: 'block'; x: number; y: number; z: number; cell: BlockCell; error: string | null }
  | { kind: 'furniture'; p: Omit<Placed, 'uid'>; error: string | null }
  | { kind: 'remove'; hit: Hit }
  | null;

const REACH = 8, EPS = 0.02, SNAP = 0.5;
const SHAPES = new Map<string, BlockShape>(BLOCKS.map(b => [b.id, b.shape]));
const inLot = (x: number, z: number) => x >= LOT.x0 && x < LOT.x1 && z >= LOT.z0 && z < LOT.z1;
export const quarter = (angle: number) => ((Math.round(angle / (Math.PI / 2)) % 4) + 4) % 4 as Rot;

/** Apunta, muestra la vista previa y coloca o quita bloques y muebles, con historial para deshacer. */
export class Builder {
  readonly object = new Group();
  selection: BuildSelection = { tool: 'block', id: 'planks' };
  /** Avisa de cada cambio en lo construido. */
  onChange: () => void = () => {};
  private turn = 0;
  private history: Op[][] = [];
  private readonly ray = new Raycaster();
  private readonly ndc = new Vector2();
  private readonly boxes: Collider[] = [];
  private readonly a = new Vector3();
  private readonly b = new Vector3();
  private readonly fill: Record<BlockShape, Group>;
  private readonly okMat = new MeshBasicMaterial({ color: '#7dffb0', transparent: true, opacity: 0.4, depthWrite: false });
  private readonly badMat = new MeshBasicMaterial({ color: '#ff4d5e', transparent: true, opacity: 0.4, depthWrite: false });
  private readonly outline = new LineSegments(new EdgesGeometry(new BoxGeometry(1, 1, 1)), new LineBasicMaterial({ color: '#ff2d4a' }));
  private ghost: { key: string; model: ReturnType<IFurniture['createGhost']> } | null = null;

  constructor(
    private readonly camera: PerspectiveCamera, private readonly world: IWorld, private readonly voxels: IVoxels, private readonly furniture: IFurniture,
    /** Cajas que no se pueden tapar: jugador y vecinos. */
    private readonly people: () => Collider[],
  ) {
    const part = (w: number, h: number, d: number, x: number, y: number, z: number) => {
      const m = new Mesh(new BoxGeometry(w + EPS, h + EPS, d + EPS), this.okMat);
      m.position.set(x, y, z);
      m.renderOrder = 5;
      return m;
    };
    const group = (...m: Mesh[]) => { const g = new Group(); g.add(...m); this.object.add(g); return g; };
    this.fill = {
      cube: group(part(1, 1, 1, 0, 0.5, 0)),
      slab: group(part(1, 0.5, 1, 0, 0.25, 0)),
      stairs: group(part(1, 0.5, 1, 0, 0.25, 0), part(1, 0.5, 0.5, 0, 0.75, -0.25)),
    };
    this.object.add(this.outline);
    this.hide();
  }

  get canUndo() { return this.history.length > 0; }
  rotate() { this.turn = (this.turn + 1) % 4; }

  hide() {
    for (const g of Object.values(this.fill)) g.visible = false;
    this.outline.visible = false;
    if (this.ghost) this.ghost.model.object.visible = false;
  }

  /** Actualiza la vista previa bajo el puntero (px CSS). */
  preview(px: number, py: number, player: Vector3, yaw: number) {
    this.hide();
    const plan = this.plan(px, py, player, yaw);
    if (!plan) return;
    if (plan.kind === 'block') {
      const g = this.fill[SHAPES.get(plan.cell.id) ?? 'cube'];
      g.visible = true;
      g.position.set(plan.x + 0.5, plan.y, plan.z + 0.5);
      g.rotation.y = plan.cell.rot * Math.PI / 2;
      for (const m of g.children) (m as Mesh).material = plan.error ? this.badMat : this.okMat;
    } else if (plan.kind === 'furniture') {
      const key = `${plan.p.id}|${plan.p.color}`;
      if (this.ghost?.key !== key) {
        this.dropGhost();
        this.ghost = { key, model: this.furniture.createGhost(plan.p.id, plan.p.color) };
        this.object.add(this.ghost.model.object);
      }
      const o = this.ghost!.model.object;
      o.visible = true;
      o.position.set(plan.p.x, plan.p.y, plan.p.z);
      o.rotation.y = plan.p.rot * Math.PI / 2;
      this.ghost!.model.setValid(!plan.error);
    } else {
      const { min, max } = this.hitBox(plan.hit);
      this.outline.visible = true;
      this.outline.position.copy(min).add(max).multiplyScalar(0.5);
      this.outline.scale.copy(max).sub(min).addScalar(0.04);
    }
  }

  /** Actúa donde se pulsó. Devuelve un motivo si no se pudo, '' si no había nada que hacer. */
  act(px: number, py: number, player: Vector3, yaw: number, remove = false): { ok: boolean; removed: boolean; reason: string } {
    const plan = this.plan(px, py, player, yaw, remove);
    const fail = (reason: string) => ({ ok: false, removed: false, reason });
    if (!plan) return fail('');
    if (plan.kind === 'remove') {
      const { block, uid } = plan.hit;
      if (block) this.commit([this.blockOp(block.x, block.y, block.z, null)]);
      else {
        const p = this.furniture.items.get(uid!);
        if (!p) return fail('');
        // Con la mesa se va lo que tiene encima; deshacer lo devuelve todo.
        const uids = [p.uid];
        for (const u of uids) uids.push(...this.furniture.onTopOf(u).filter(v => !uids.includes(v)));
        this.commit(uids.reverse().map(u => ({ t: 'remove', p: { ...this.furniture.items.get(u)! } })));
      }
      return { ok: true, removed: true, reason: '' };
    }
    if (plan.error) return fail(plan.error);
    if (plan.kind === 'block') this.commit([this.blockOp(plan.x, plan.y, plan.z, plan.cell)]);
    else {
      const p = this.furniture.add(plan.p);
      if (!p) return fail('No cabe ahí');
      this.record([{ t: 'add', p: { ...p } }]);
    }
    return { ok: true, removed: false, reason: '' };
  }

  undo(): boolean {
    const ops = this.history.pop();
    if (!ops) return false;
    for (const o of [...ops].reverse()) this.apply(o, true);
    this.onChange();
    return true;
  }

  clearLot() {
    const ops = this.lotOps();
    if (ops.length) this.commit(ops);
  }

  prefab(p: Prefab) {
    const [w, , d] = p.size;
    // Centrada, dejando libre la entrada del puente (lado +X).
    const x0 = Math.max(LOT.x0, Math.min(LOT.x1 - 4 - w, LOT.x0 + Math.floor((LOT.x1 - LOT.x0 - w) / 2)));
    const z0 = LOT.z0 + Math.floor((LOT.z1 - LOT.z0 - d) / 2);
    this.commit([
      ...this.lotOps(),
      ...p.blocks.map((b): Op => ({ t: 'block', x: x0 + b.x, y: LOT.y + b.y, z: z0 + b.z, before: null, after: { id: b.id, rot: b.rot ?? 0 } })),
    ]);
    const last = this.history[this.history.length - 1];
    for (const f of p.furniture) {
      const q = this.furniture.add({ id: f.id, x: x0 + f.x, y: LOT.y + f.y, z: z0 + f.z, rot: f.rot, color: f.color ?? FURNITURE_BY_ID.get(f.id)?.color ?? '#ffffff', on: false });
      if (q) last.push({ t: 'add', p: { ...q } });
      else console.warn('Mueble de la casa sin sitio:', f.id, f.x, f.y, f.z);
    }
    this.onChange();
  }

  /** Recuento de lo construido en la parcela. */
  home() {
    let blocks = 0;
    this.voxels.forEach((x, _y, z) => { if (inLot(x, z)) blocks++; });
    const furniture: Record<string, number> = {};
    for (const p of this.furniture.items.values()) if (inLot(p.x, p.z)) furniture[p.id] = (furniture[p.id] ?? 0) + 1;
    return { type: 'home' as const, blocks, furniture };
  }

  private lotOps(): Op[] {
    const ops: Op[] = [];
    for (const p of this.furniture.items.values()) if (inLot(p.x, p.z)) ops.push({ t: 'remove', p: { ...p } });
    this.voxels.forEach((x, y, z, c) => { if (inLot(x, z)) ops.push({ t: 'block', x, y, z, before: { ...c }, after: null }); });
    return ops;
  }

  private blockOp(x: number, y: number, z: number, after: BlockCell | null): Op {
    const c = this.voxels.get(x, y, z);
    return { t: 'block', x, y, z, before: c && { ...c }, after };
  }
  private commit(ops: Op[]) {
    for (const o of ops) this.apply(o, false);
    this.record(ops);
  }
  private record(ops: Op[]) {
    this.history.push(ops);
    if (this.history.length > 200) this.history.shift();
    this.onChange();
  }
  private apply(o: Op, back: boolean) {
    if (o.t === 'block') this.voxels.set(o.x, o.y, o.z, back ? o.before : o.after);
    else if ((o.t === 'add') !== back) this.furniture.add(o.p);
    else this.furniture.remove(o.p.uid);
  }
  private dropGhost() {
    if (!this.ghost) return;
    this.object.remove(this.ghost.model.object);
    this.ghost.model.dispose();
    this.ghost = null;
  }

  private hit(px: number, py: number, player: Vector3): Hit | null {
    this.ndc.set((px / innerWidth) * 2 - 1, 1 - (py / innerHeight) * 2);
    this.camera.updateMatrixWorld();
    this.ray.setFromCamera(this.ndc, this.camera);
    const { origin, direction } = this.ray.ray;
    const eye = this.a.set(player.x, player.y + 1.4, player.z);
    const max = origin.distanceTo(eye) + REACH;
    let best: Hit | null = null;
    const at = (d: number) => new Vector3().copy(direction).multiplyScalar(d).add(origin);
    const w = this.world.raycast(origin, direction, max);
    if (w) best = { point: at(w.distance), normal: w.normal.clone(), distance: w.distance };
    const v = this.voxels.raycast(origin, direction, max);
    if (v && (!best || v.distance <= best.distance)) best = { point: at(v.distance), normal: v.normal.clone(), distance: v.distance, block: { x: v.x, y: v.y, z: v.z } };
    const f = this.furniture.raycast(origin, direction, max);
    if (f && (!best || f.distance < best.distance)) best = { point: at(f.distance), normal: f.normal.clone(), distance: f.distance, uid: f.uid };
    return best && best.point.distanceTo(eye) <= REACH ? best : null;
  }

  private plan(px: number, py: number, player: Vector3, yaw: number, remove = false): Plan {
    const hit = this.hit(px, py, player), sel = this.selection;
    if (!hit) return null;
    if (remove || sel.tool === 'remove') return hit.block || hit.uid !== undefined ? { kind: 'remove', hit } : null;
    // La pieza nueva mira a la cámara, más los giros con R.
    const rot = ((quarter(yaw + Math.PI) + this.turn) % 4) as Rot;
    return sel.tool === 'block' ? this.planBlock(hit, sel.id, rot) : this.planFurniture(hit, sel.id, sel.color, rot);
  }

  private planBlock(hit: Hit, id: string, rot: Rot): Plan {
    const n = hit.normal, p = hit.point;
    const [x, y, z] = hit.block
      ? [hit.block.x + n.x, hit.block.y + n.y, hit.block.z + n.z].map(Math.round)
      : [p.x + n.x * EPS, p.y + n.y * EPS, p.z + n.z * EPS].map(Math.floor);
    const cell: BlockCell = { id, rot: SHAPES.get(id) === 'stairs' ? rot : 0 };
    let error = this.world.canBuild(x, y, z);
    if (!error && this.voxels.get(x, y, z)) error = 'Ya hay un bloque';
    if (!error && this.voxels.count >= MAX_BLOCKS) error = 'Llegaste al máximo de bloques';
    if (!error) {
      this.a.set(x, y, z);
      this.b.set(x + 1, y + (SHAPES.get(id) === 'slab' ? 0.5 : 1), z + 1);
      // Todos los muebles cuentan, también los que se atraviesan (puertas abiertas, alfombras, cuadros).
      if ([...this.furniture.items.values()].some(f => this.touches([this.furnitureBox(f)]))) error = 'Ahí hay un mueble';
      else if (this.touches(this.people())) error = 'Hay alguien ahí';
    }
    return { kind: 'block', x, y, z, cell, error };
  }

  private planFurniture(hit: Hit, id: string, color: string, rot: Rot): Plan {
    const def = FURNITURE_BY_ID.get(id);
    if (!def) return null;
    const n = hit.normal, p = hit.point.clone(), wall = Math.abs(n.y) < 0.5;
    let error: string | null = null;
    if (def.mount === 'wall') {
      if (wall) rot = quarter(Math.atan2(n.x, n.z));
      if (!wall || hit.uid !== undefined) error = 'Apunta a una pared';
    }
    const [w, d] = rot % 2 ? [def.size[2], def.size[0]] : [def.size[0], def.size[2]], h = def.size[1];
    if (def.mount === 'wall') {
      p.addScaledVector(n, def.size[2] / 2);
      p.y = Math.max(Math.round((p.y - h / 2) / SNAP) * SNAP, 0);
      if (Math.abs(n.x) < 0.5) p.x = snap(p.x, w);
      if (Math.abs(n.z) < 0.5) p.z = snap(p.z, d);
    } else {
      // Contra un muro: se separa lo justo y baja hasta el suelo.
      if (wall) p.x += n.x * (w / 2 + EPS), p.z += n.z * (d / 2 + EPS);
      if (id === 'door') p.x = Math.floor(p.x) + 0.5, p.z = Math.floor(p.z) + 0.5;
      else p.x = snap(p.x, w), p.z = snap(p.z, d);
      if (n.y < 0.5) p.y = this.floorBelow(p.x, p.y + 0.05, p.z);
      if (hit.uid !== undefined && def.mount !== 'top') error = 'Ponlo en el suelo';
      if (hit.uid !== undefined && def.mount === 'top' && !wall) p.y = this.furniture.topAt(p.x, p.y + 0.05, p.z) ?? p.y;
    }
    const placed = { id, x: p.x, y: p.y, z: p.z, rot, color, on: false };
    error ??= this.world.canBuild(Math.floor(p.x), Math.floor(p.y + EPS), Math.floor(p.z));
    if (!error && this.furniture.items.size >= MAX_FURNITURE) error = 'Llegaste al máximo de muebles';
    if (!error) {
      this.a.set(p.x - w / 2 + EPS, p.y + EPS * 2, p.z - d / 2 + EPS);
      this.b.set(p.x + w / 2 - EPS, p.y + Math.max(h, 0.1) - EPS, p.z + d / 2 - EPS);
      this.boxes.length = 0;
      this.voxels.collectColliders(this.a, this.b, this.boxes);
      if (this.touches(this.boxes) || this.touches(this.world.colliders) || !this.furniture.fits(placed)) error = 'No cabe ahí';
      else if (!def.soft && this.touches(this.people())) error = 'Hay alguien ahí';
    }
    return { kind: 'furniture', p: placed, error };
  }

  /** Suelo bajo un punto: bloque, mueble o terreno. */
  private floorBelow(x: number, y: number, z: number) {
    const from = this.a.set(x, y, z), down = this.b.set(0, -1, 0);
    const d = Math.min(this.world.raycast(from, down, 6)?.distance ?? 6, this.voxels.raycast(from, down, 6)?.distance ?? 6);
    return y - d;
  }
  private touches(cs: Collider[]) {
    const { a, b } = this;
    return cs.some(c => c.min.x < b.x - EPS && c.max.x > a.x + EPS && c.min.y < b.y - EPS && c.max.y > a.y + EPS && c.min.z < b.z - EPS && c.max.z > a.z + EPS);
  }
  private hitBox(hit: Hit) {
    if (hit.block) {
      const { x, y, z } = hit.block, slab = SHAPES.get(this.voxels.get(x, y, z)?.id ?? '') === 'slab';
      return { min: new Vector3(x, y, z), max: new Vector3(x + 1, y + (slab ? 0.5 : 1), z + 1) };
    }
    return this.furnitureBox(this.furniture.items.get(hit.uid!)!);
  }
  private furnitureBox(p: Placed): Collider {
    const s = FURNITURE_BY_ID.get(p.id)!.size;
    const [w, d] = p.rot % 2 ? [s[2], s[0]] : [s[0], s[2]];
    return { min: new Vector3(p.x - w / 2, p.y, p.z - d / 2), max: new Vector3(p.x + w / 2, p.y + s[1], p.z + d / 2), kind: 'solid' };
  }
}
/** Ajusta el centro para que los bordes caigan en la cuadrícula de medio metro. */
const snap = (c: number, size: number) => Math.round((c - size / 2) / SNAP) * SNAP + size / 2;
