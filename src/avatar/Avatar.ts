import { BufferAttribute, type BufferGeometry, Color, Group, MathUtils, Mesh, MeshBasicMaterial, MeshStandardMaterial, type Material, type Object3D } from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import type { AvatarLook, EmoteId, IAvatar } from '../types';
import { ShirtTexture, faceTexture } from './textures';

let body: Object3D | null = null;
const accessories = new Map<string, Object3D>();
let loading: Promise<void> | null = null;

export function loadAvatarAssets(): Promise<void> {
  return loading ??= (async () => {
    const loader = new GLTFLoader(), base = `${import.meta.env.BASE_URL}models/`;
    const [a, b] = await Promise.all([loader.loadAsync(`${base}avatar.glb`), loader.loadAsync(`${base}accessories.glb`)]);
    const root = a.scene.getObjectByName('Avatar');
    if (!root) throw new Error('avatar.glb no contiene el nodo Avatar');
    for (const n of [...b.scene.children]) accessories.set(n.name, n);
    body = root;
  })().catch(e => { loading = null; throw e; });
}

/** Qué versión del pelo se usa con cada sombrero (por defecto 'free'). */
const HAIR_FIT: Record<string, string> = {
  hat_cap: 'cover', hat_beanie: 'cover', hat_wizard: 'cover', hat_pirate: 'cover', hat_helmet: 'helmet',
  hat_crown: 'band', hat_cat: 'band', hat_bunny: 'band', hat_headphones: 'band', hat_flowers: 'band', hat_unicorn: 'band',
};

type Slot = 'hair' | 'hat' | 'glasses' | 'back';
interface Equipped { key: string; object: Object3D | null; materials: Map<string, Material>; color: string }

/** Clona materiales por nombre (la geometría se comparte con el .glb cargado). */
function own(root: Object3D, mats: Map<string, Material>) {
  root.traverse(o => {
    if (!(o instanceof Mesh)) return;
    const src = o.material as MeshStandardMaterial;
    let m = mats.get(src.name);
    if (!m) {
      if (src.name === 'Flame') m = new MeshBasicMaterial({ color: '#ffb43a', toneMapped: false });
      else m = src.clone();
      m.name = src.name;
      if (src.name === 'Glass') { m.transparent = true; m.depthWrite = false; }
      mats.set(src.name, m);
    }
    o.material = m;
    const see = src.name === 'Glass' || src.name === 'Flame' || src.name === 'Face';
    o.castShadow = !see;
    o.receiveShadow = !see;
    if (src.name === 'Glass') o.renderOrder = 2;
    if (src.name === 'Face') o.renderOrder = 1;
  });
}

const JOINTS = ['Torso', 'Head', 'ArmL', 'ArmR', 'LegL', 'LegR'] as const;
type Joint = typeof JOINTS[number];
type Pose = Record<Joint, [number, number, number]> & { y: number; yaw: number; squash: number };
const emptyPose = (): Pose => ({ Torso: [0, 0, 0], Head: [0, 0, 0], ArmL: [0, 0, 0], ArmR: [0, 0, 0], LegL: [0, 0, 0], LegR: [0, 0, 0], y: 0, yaw: 0, squash: 0 });
const EMOTE_TIME: Record<EmoteId, number> = { wave: 2.4, dance: 4.8, jump: 1.0, spin: 1.1 };
const TAU = Math.PI * 2;
const TMP = new Color();

export class Avatar implements IAvatar {
  readonly object = new Group();
  private readonly rig: Object3D;
  private readonly joints: Record<Joint, Object3D>;
  private readonly mats = new Map<string, Material>();
  private readonly shirt = new ShirtTexture();
  private readonly slots: Record<Slot, Equipped> = { hair: blank(), hat: blank(), glasses: blank(), back: blank() };
  private readonly pose = emptyPose();
  private readonly target = emptyPose();
  private face = { id: 'smile', dark: false };
  private blinkIn = 2 + Math.random() * 3;
  private blinking = false;
  private motion = { speed: 0, grounded: true, vy: 0 };
  private speed = 0; private air = 0; private phase = 0; private time = Math.random() * 10; private land = 0; private capeAngle = .05;
  private emote: { id: EmoteId; t: number } | null = null;
  private posture: 'none' | 'sit' | 'lie' = 'none';
  /** Mezcla 0..1 de cada postura. */
  private sit = 0; private lie = 0; private lieTime = 0;

  constructor(look: AvatarLook) {
    if (!body) throw new Error('Llama antes a loadAvatarAssets()');
    this.rig = body.clone(true);
    this.object.name = 'avatar';
    this.object.add(this.rig);
    own(this.rig, this.mats);
    this.joints = Object.fromEntries(JOINTS.map(j => {
      const o = this.rig.getObjectByName(j);
      if (!o) throw new Error(`avatar.glb no contiene ${j}`);
      return [j, o];
    })) as Record<Joint, Object3D>;
    const shirt = this.mats.get('Shirt') as MeshStandardMaterial;
    shirt.map = this.shirt.texture; shirt.color.set('#fff');
    const face = this.mats.get('Face') as MeshStandardMaterial;
    Object.assign(face, { transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
    this.applyLook(look);
  }

  applyLook(look: AvatarLook): void {
    this.tint(this.mats, 'Skin', look.skinColor);
    this.tint(this.mats, 'Pants', look.pantsColor);
    this.tint(this.mats, 'Shoes', look.shoesColor);
    this.shirt.draw(look.pattern, look.shirtColor, look.shirtColor2);
    TMP.set(look.skinColor);
    this.face = { id: look.face, dark: .2126 * TMP.r + .7152 * TMP.g + .0722 * TMP.b < .11 };
    this.updateFace();
    this.equip('hair', look.hair, look.hairColor, accessories.has(look.hat) ? HAIR_FIT[look.hat] ?? 'free' : 'free');
    this.equip('hat', look.hat, look.hatColor);
    this.equip('glasses', look.glasses, look.glassesColor);
    this.equip('back', look.back, look.backColor);
  }

  private tint(mats: Map<string, Material>, name: string, color: string, dark = 1) {
    const m = mats.get(name) as MeshStandardMaterial | undefined;
    m?.color.set(color).multiplyScalar(dark);
  }

  private updateFace() {
    const m = this.mats.get('Face') as MeshStandardMaterial, t = faceTexture(this.face.id, this.blinking, this.face.dark);
    if (m.map === t) return;
    if (!m.map) m.needsUpdate = true;
    m.map = t;
  }

  private equip(slot: Slot, id: string, color: string, fit = '') {
    const e = this.slots[slot], key = `${id}|${fit}`;
    if (e.key !== key) {
      this.unequip(e);
      e.key = key; e.color = '';
      const src = accessories.get(id), part = fit && src ? src.children.find(c => c.name === `${id}_${fit}`) : src;
      if (part) {
        e.object = part.clone(true);
        own(e.object, e.materials);
        this.joints[slot === 'back' ? 'Torso' : 'Head'].add(e.object);
      }
    }
    if (e.color !== color) {
      e.color = color;
      this.tint(e.materials, 'Tint', color);
      this.tint(e.materials, 'TintDark', color, .55);
    }
  }

  private unequip(e: Equipped) {
    e.object?.removeFromParent();
    e.object = null;
    for (const m of e.materials.values()) m.dispose();
    e.materials.clear();
  }

  setMotion(m: { speed: number; grounded: boolean; vy: number }): void {
    if (m.grounded && !this.motion.grounded) this.land = Math.min(1, Math.max(0, -this.motion.vy) / 14 + .25);
    this.motion.speed = m.speed; this.motion.grounded = m.grounded; this.motion.vy = m.vy;
  }

  playEmote(id: EmoteId): void {
    if (this.posture !== 'none' && (this.posture === 'lie' || id !== 'wave')) return; // sentada solo saluda
    if (Object.hasOwn(EMOTE_TIME, id)) this.emote = { id, t: 0 };
  }

  setPose(pose: 'none' | 'sit' | 'lie'): void {
    if (pose === this.posture) return;
    this.posture = pose;
    this.lieTime = 0;
    if (pose !== 'none') this.emote = null;
  }

  update(dt: number): void {
    dt = Math.min(dt, .1);
    this.time += dt;
    this.speed = MathUtils.damp(this.speed, this.motion.speed, 12, dt);
    this.air = MathUtils.damp(this.air, this.motion.grounded ? 0 : 1, 14, dt);
    this.land = MathUtils.damp(this.land, 0, 9, dt);
    this.phase = (this.phase + dt * (this.speed * 1.15 + 1.2 * Math.min(1, this.speed))) % TAU;

    const p = this.target;
    this.locomotion(p);
    let rate = 18;
    if (this.emote) {
      this.emote.t += dt;
      const { id, t } = this.emote;
      if (t >= EMOTE_TIME[id] || (id !== 'wave' && (this.motion.speed > .6 || !this.motion.grounded))) {
        this.emote = null;
        this.pose.yaw = MathUtils.euclideanModulo(this.pose.yaw + Math.PI, TAU) - Math.PI; // no desenrollar el giro
      } else { this.emotePose(id, t, p); rate = 22; }
    }
    this.sit = MathUtils.damp(this.sit, this.posture === 'sit' ? 1 : 0, 11, dt);
    this.lie = MathUtils.damp(this.lie, this.posture === 'lie' ? 1 : 0, 11, dt);
    if (this.posture === 'lie') this.lieTime += dt;
    if (this.sit > .002 || this.lie > .002) this.seated(p);
    this.apply(p, 1 - Math.exp(-rate * dt));
    this.animateBack(dt);
    this.blink(dt);
  }

  private locomotion(p: Pose) {
    const { sin, cos } = Math, t = this.time, s = this.speed;
    const move = Math.min(1, s / 2.5), run = MathUtils.clamp((s - 4) / 4, 0, 1), idle = 1 - move;
    const ph = this.phase, sw = sin(ph), breath = sin(t * 2.1);
    const legs = move * (.62 + .30 * run), arms = move * (.55 + .5 * run);
    set(p.LegL, sw * legs, 0, 0); set(p.LegR, -sw * legs, 0, 0);
    set(p.ArmL, -sw * arms - run * .25, 0, .07 + idle * .02 * breath + run * .10);
    set(p.ArmR, sw * arms - run * .25, 0, -.07 - idle * .02 * breath - run * .10);
    set(p.Torso, move * .04 + run * .14, sw * .07 * move, sin(t * .9) * .012 * idle);
    set(p.Head, -run * .10 + breath * .018 * idle, sin(t * .55) * .12 * idle - sw * .05 * move, sin(t * .8) * .03 * idle);
    p.y = Math.abs(cos(ph)) * (.035 + .05 * run) * move - (1 - cos(sw * legs)) * .30;
    p.yaw = 0;
    p.squash = breath * .006 * idle - this.land * .16;
    if (this.air > .01) {
      const up = MathUtils.clamp(this.motion.vy / 5, -1, 1), k = this.air, r = up * .5 + .5;
      const flap = sin(t * 17) * .16 * (1 - r);
      mix(p.LegL, k, -.75 * r - .18 * (1 - r), 0, .05); mix(p.LegR, k, .42 * r + .28 * (1 - r), 0, -.05);
      mix(p.ArmL, k, -.35 * r, 0, 2.35 * r + (1.65 + flap) * (1 - r)); mix(p.ArmR, k, .45 * r, 0, -.55 * r - (1.65 + flap) * (1 - r));
      mix(p.Torso, k, .08 * r + .05 * (1 - r), 0, 0); mix(p.Head, k, -.14 * r + .20 * (1 - r), 0, 0);
      p.y *= 1 - k; p.squash += k * .04 * r;
    }
  }

  private seated(p: Pose) {
    const t = this.time, b = Math.sin(t * 1.9), waving = this.emote?.id === 'wave';
    let k = this.sit;
    if (k > .002) {
      mix(p.LegL, k, -1.52 + .05 * Math.sin(t * 2.3), 0, .09); mix(p.LegR, k, -1.52 - .05 * Math.sin(t * 2.3), 0, -.09);
      mix(p.ArmL, k, -.62, 0, .10);
      if (!waving) mix(p.ArmR, k, -.62, 0, -.10);
      mix(p.Torso, k, -.06 + b * .008, 0, 0); mix(p.Head, k, .05 + b * .015, Math.sin(t * .5) * .22, Math.sin(t * .7) * .04);
      p.y *= 1 - k;
    }
    k = this.lie;
    if (k > .002) {
      mix(p.LegL, k, 0, 0, .06); mix(p.LegR, k, 0, 0, -.06);
      mix(p.ArmL, k, -.12, 0, .16); mix(p.ArmR, k, -.12, 0, -.16);
      mix(p.Torso, k, 0, 0, 0); mix(p.Head, k, .10, 0, Math.sin(t * .3) * .10);
      p.y *= 1 - k; p.squash = p.squash * (1 - k) + b * .008 * k;
    }
  }

  private emotePose(id: EmoteId, t: number, p: Pose) {
    const { sin, cos } = Math, dur = EMOTE_TIME[id];
    if (id === 'wave') {
      const k = Math.min(1, t * 6, (dur - t) * 5);
      mix(p.ArmR, k, -.30, 0, -2.10 + sin(t * 11) * .30);
      mix(p.Head, k, 0, 0, .12); p.Torso[2] += .05 * k;
    } else if (id === 'dance') {
      const b = t * TAU * 1.0, s = sin(b), hop = Math.abs(sin(b));
      const second = t > dur / 2;
      set(p.Torso, .04, s * .30, -s * .13); set(p.Head, .04 * cos(b * 2), -s * .22, s * .20);
      if (second) { const f = sin(b * 2); set(p.ArmL, -.3, 0, 2.35 + f * .35); set(p.ArmR, -.3, 0, -2.35 + f * .35); }
      else { set(p.ArmL, -1.15 + s * .75, 0, .22); set(p.ArmR, -1.15 - s * .75, 0, -.22); }
      set(p.LegL, Math.max(0, s) * -.65, 0, .10); set(p.LegR, Math.max(0, -s) * -.65, 0, -.10);
      p.y = hop * .07; p.squash = -(1 - hop) * .04;
      if (second) p.yaw = sin(b * .5) * .5;
    } else if (id === 'jump') {
      const u = MathUtils.clamp((t - .18) / .55, 0, 1), h = 4 * u * (1 - u), crouch = t < .18 ? sin(t / .18 * Math.PI / 2) : t > .73 ? Math.max(0, 1 - (t - .73) / .2) : 0;
      set(p.ArmL, 0, 0, .3 + h * 2.3); set(p.ArmR, 0, 0, -.3 - h * 2.3);
      set(p.LegL, -.15 * h, 0, .42 * h); set(p.LegR, -.15 * h, 0, -.42 * h); set(p.Head, -.15 * h, 0, 0);
      p.y = h * .6; p.squash = h * .05 - crouch * .16;
    } else {
      const u = MathUtils.smootherstep(t, .05, dur - .15), k = sin(Math.min(1, t / dur) * Math.PI);
      set(p.ArmL, 0, 0, .1 + 1.4 * k); set(p.ArmR, 0, 0, -.1 - 1.4 * k);
      set(p.LegR, -.6 * k, 0, 0); set(p.LegL, 0, 0, 0); set(p.Head, 0, .2 * k, 0);
      p.yaw = u * TAU; p.y = k * .05;
    }
  }

  private apply(p: Pose, k: number) {
    const c = this.pose;
    for (const j of JOINTS) {
      const a = c[j], b = p[j];
      for (let i = 0; i < 3; i++) a[i] += (b[i] - a[i]) * k;
      this.joints[j].rotation.set(a[0], a[1], a[2]);
    }
    c.y += (p.y - c.y) * k; c.squash += (p.squash - c.squash) * k;
    c.yaw += (p.yaw - c.yaw) * k;
    // Sentada: la articulación de la cadera (0.6) baja a 0.5. Acostada: gira boca arriba y se centra en el origen.
    this.rig.position.set(0, c.y - .1 * this.sit + .19 * this.lie, .9 * this.lie);
    this.rig.rotation.set(-Math.PI / 2 * this.lie, c.yaw * (1 - this.lie), 0);
    const q = 1 - c.squash * .5;
    this.rig.scale.set(q, 1 + c.squash, q);
  }

  private animateBack(dt: number) {
    const o = this.slots.back.object;
    if (!o) return;
    // Lo que atravesaría el colchón o el respaldo se guarda; la capa y las alas se quedan al sentarse.
    const bulky = /pack|guitar/.test(o.name);
    o.visible = this.lie < .35 && !(bulky && this.sit > .35);
    const t = this.time, fast = Math.min(1, this.speed / 8), air = this.air, falling = air * MathUtils.clamp(-this.motion.vy / 8, 0, 1);
    for (const c of o.children) {
      if (c.name.endsWith('_cloth')) {
        const goal = .04 + fast * .75 + falling * .8 + Math.sin(t * (2 + fast * 9)) * (.025 + fast * .06) * (1 - this.sit) - this.sit * .02;
        this.capeAngle = MathUtils.damp(this.capeAngle, goal, 7, dt);
        c.rotation.set(this.capeAngle, 0, Math.sin(t * 1.7) * .02);
      } else if (c.name.endsWith('_L') || c.name.endsWith('_R')) {
        const dragon = c.name.startsWith('back_dragon');
        const f = Math.sin(t * (2 + fast * 4 + air * 14)) * (.10 + .08 * fast + .35 * air) + .10;
        const s = c.name.endsWith('_L') ? 1 : -1;
        c.rotation.set(0, s * (f + (dragon ? .12 : .08)), s * f * .25);
      } else if (c.name.endsWith('_flame')) {
        const k = Math.max(air, fast * .7);
        c.visible = k > .05;
        c.scale.set(.8 + .2 * k, Math.max(.01, k * (1 + Math.sin(t * 43) * .18 + Math.sin(t * 71) * .12)), .8 + .2 * k);
      }
    }
  }

  private blink(dt: number) {
    if (this.lieTime > 1.2) { // dormida: ojos cerrados
      if (!this.blinking) { this.blinking = true; this.updateFace(); }
      this.blinkIn = 0;
      return;
    }
    this.blinkIn -= dt;
    if (this.blinkIn > 0) return;
    this.blinking = !this.blinking;
    this.blinkIn = this.blinking ? .12 : Math.random() < .15 ? .18 : 2.2 + Math.random() * 3.5;
    this.updateFace();
  }

  /**
   * Une en una malla con color por vértice todo lo liso de cada parte móvil: la mitad de draw calls.
   * Para personajes que ya no cambian de aspecto (vecinos): no llamar después a applyLook.
   */
  compact(): void {
    const moving = new Set<Object3D>(Object.values(this.joints));
    for (const c of this.slots.back.object?.children ?? []) if (/_(cloth|L|R|flame)$/.test(c.name)) moving.add(c);
    const groups = new Map<Object3D, Mesh[]>();
    this.rig.updateMatrixWorld(true);
    this.rig.traverse(o => {
      const m = o instanceof Mesh ? o.material as MeshStandardMaterial : null;
      if (!m?.isMeshStandardMaterial || m.map || m.transparent) return;
      let node: Object3D | null = o;
      while (node && !moving.has(node)) node = node.parent;
      if (node) groups.set(node, [...groups.get(node) ?? [], o as Mesh]);
    });
    const plain = new MeshStandardMaterial({ vertexColors: true, roughness: .7 });
    plain.name = 'Plain';
    this.mats.set('Plain', plain);
    for (const [node, meshes] of groups) {
      if (meshes.length < 2) continue;
      const parts = meshes.map(o => {
        const g = (o.geometry as BufferGeometry).clone(), m = o.material as MeshStandardMaterial, n = g.getAttribute('position').count;
        for (const k of Object.keys(g.attributes)) if (k !== 'position' && k !== 'normal' && !(k === 'color' && m.vertexColors)) g.deleteAttribute(k);
        const src = g.getAttribute('color'), c = new Float32Array(n * 3);
        for (let i = 0; i < n; i++) c.set([m.color.r * (src?.getX(i) ?? 1), m.color.g * (src?.getY(i) ?? 1), m.color.b * (src?.getZ(i) ?? 1)], i * 3);
        g.setAttribute('color', new BufferAttribute(c, 3));
        return g.applyMatrix4(node.matrixWorld.clone().invert().multiply(o.matrixWorld));
      });
      const g = mergeGeometries(parts);
      for (const p of parts) p.dispose();
      if (!g) continue;
      const one = new Mesh(g, plain);
      one.castShadow = one.receiveShadow = true;
      this.baked.push(g);
      for (const o of meshes) o.removeFromParent();
      node.add(one);
    }
  }
  private readonly baked: BufferGeometry[] = [];

  dispose(): void {
    for (const g of this.baked) g.dispose();
    for (const e of Object.values(this.slots)) this.unequip(e);
    for (const m of this.mats.values()) m.dispose();
    this.shirt.dispose();
    this.object.removeFromParent();
  }
}

function blank(): Equipped { return { key: '', object: null, materials: new Map(), color: '' }; }
function set(a: [number, number, number], x: number, y: number, z: number) { a[0] = x; a[1] = y; a[2] = z; }
function mix(a: [number, number, number], k: number, x: number, y: number, z: number) { a[0] += (x - a[0]) * k; a[1] += (y - a[1]) * k; a[2] += (z - a[2]) * k; }
