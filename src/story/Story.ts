import { CanvasTexture, MathUtils, Sprite, SpriteMaterial, SRGBColorSpace, Vector3, type Mesh, type Object3D, type Scene } from 'three';
import { Avatar } from '../avatar/Avatar';
import { LOT } from '../data/build';
import { NPCS, type Npc } from '../data/npcs';
import type { Collider, IStory } from '../types';
import { ArchLights } from '../world/archLights';
import { COURSE, groundY } from '../world/layout';
import { QuestLog } from './quests';

export { INTRO } from './intro';

const REACH = 2.6, SHOW = 70, LABEL = 24, TAU = Math.PI * 2;

interface Neighbor {
  def: Npc;
  avatar: Avatar;
  label: Sprite;
  mark: Sprite;
  collider: Collider;
  place: 'home' | 'party';
  homeYaw: number;
  yaw: number;
  /** La cámara lo dibujó en el último frame. */
  seen: boolean;
  /** dt acumulado mientras no se anima. */
  wait: number;
  near: boolean;
  nextIdle: number;
}

/** starFinder (opcional, lo conecta el integrador): estrella pendiente más cercana, para la flecha de la misión de Coral. */
export type Story = IStory & { starFinder?: (p: Vector3) => Vector3 | null };

export function createStory(scene: Scene, heroName: () => string): Story {
  const log = new QuestLog(heroName);
  const arch = new ArchLights(scene);
  const marks = { '!': badge('!', '#ffd23f'), '?': badge('?', '#5cf0c0') };
  const colliders: Collider[] = [];
  let time = 0;
  const last = new Vector3(0, 0, -9);
  let known = false;

  const all: Neighbor[] = NPCS.map((def, i) => {
    const avatar = new Avatar(def.look);
    avatar.compact();
    const label = new Sprite(nameTag(def.name));
    label.scale.set(1.9, 0.36, 1);
    label.renderOrder = 10;
    const mark = new Sprite(marks['!']);
    mark.renderOrder = 11;
    mark.visible = false;
    const collider: Collider = { min: new Vector3(), max: new Vector3(), kind: 'solid' };
    colliders.push(collider);
    scene.add(avatar.object, label, mark);
    avatar.object.name = def.id;
    const n: Neighbor = { def, avatar, label, mark, collider, place: 'home', homeYaw: 0, yaw: 0, seen: true, wait: 0, near: false, nextIdle: 3 + i * 1.7 };
    let body: Mesh | null = null;
    avatar.object.traverse((o: Object3D) => { if (!body && (o as Mesh).isMesh) body = o as Mesh; });
    (body as Mesh | null)!.onBeforeRender = () => { n.seen = true; };
    put(n, 'home');
    avatar.update(0.1);
    return n;
  });

  function put(n: Neighbor, place: 'home' | 'party') {
    const p = place === 'home' ? n.def : n.def.party, y = groundY(p.x, p.z);
    n.place = place;
    n.homeYaw = n.yaw = place === 'home' ? MathUtils.degToRad(n.def.yaw) : -Math.PI / 2;
    n.avatar.object.position.set(p.x, y, p.z);
    n.avatar.object.rotation.y = n.yaw;
    n.collider.min.set(p.x - 0.35, y, p.z - 0.35);
    n.collider.max.set(p.x + 0.35, y + 1.8, p.z + 0.35);
    n.label.position.set(p.x, y + top(n.def), p.z);
  }

  const onPlot = (p: Vector3) => p.x < -65.5 && p.y > -1.5 && groundY(p.x, p.z) > -2;
  const flat = (x: number, z: number, p: Vector3) => Math.hypot(x - p.x, z - p.z);

  /** Van y vuelven de la fiesta cuando nadie los mira; al llegar a la parcela ya están todos. */
  function gather(p: Vector3) {
    if (log.party && p.x > -44) log.party = false;
    const want = log.party || (log.open('fiesta') && !log.done.has('fiesta')) ? 'party' : 'home';
    for (const n of all) {
      if (n.place === want || log.talkingTo === n.def.id) continue;
      const to = want === 'home' ? n.def : n.def.party, a = flat(n.avatar.object.position.x, n.avatar.object.position.z, p), b = flat(to.x, to.z, p);
      if (b < 1.4) continue;
      if (log.party || (a > SHOW && b > SHOW) || (!n.seen && a > 9 && b > 14)) put(n, want);
    }
  }

  const goal = new Vector3();
  const story: Story = {
    colliders,
    update(dt, p) {
      time += dt;
      known = !!p;
      if (p) {
        last.copy(p);
        if (onPlot(p)) log.arrive();
        gather(p);
        const talking = all.find(n => n.def.id === log.talkingTo);
        if (talking && flat(talking.avatar.object.position.x, talking.avatar.object.position.z, p) > 6) log.close();
      }
      arch.set(log.lights());
      for (const n of all) {
        const o = n.avatar.object, d = p ? o.position.distanceTo(p) : 0;
        o.visible = d < SHOW;
        const sign = p && d < SHOW ? log.mark(n.def.id) : null, talk = log.talkingTo === n.def.id;
        n.label.visible = !!p && d < LABEL && !talk;
        n.mark.visible = !!sign && !talk;
        if (sign) {
          n.mark.material = marks[sign];
          const s = 0.62 + Math.min(1, d / 40) * 0.5;
          n.mark.scale.set(s, s, 1);
          n.mark.position.set(o.position.x, n.label.position.y + 0.32 + s / 2 + Math.sin(time * 3 + o.position.x) * 0.07, o.position.z);
        }
        if (!o.visible) continue;

        const near = !!p && d < 7;
        if (near && !n.near && !talk) n.avatar.playEmote(n.def.hello);
        n.near = near || (n.near && d < 12);
        const look = talk || near || (log.party && n.place === 'party') ? Math.atan2(last.x - o.position.x, last.z - o.position.z)
          : n.homeYaw + Math.sin(time * 0.23 + n.homeYaw * 3) * 0.45;
        const diff = MathUtils.euclideanModulo(look - n.yaw + Math.PI, TAU) - Math.PI;
        n.yaw += diff * (1 - Math.exp(-5 * dt));
        o.rotation.y = n.yaw;
        n.nextIdle -= dt;
        if (n.nextIdle <= 0) {
          const party = log.party && n.place === 'party';
          n.nextIdle = party ? 2.5 + Math.random() * 3 : 8 + Math.random() * 9;
          if (!talk && (party || d > 4)) n.avatar.playEmote(party && Math.random() < 0.6 ? 'dance' : n.def.idle[Math.floor(Math.random() * n.def.idle.length)]);
        }
        // Fuera de cámara no se anima; lejos, a saltos
        n.wait += dt;
        if (!n.seen || (d > 38 && n.wait < 0.08)) continue;
        n.avatar.update(n.wait);
        n.wait = 0;
        n.seen = false;
      }
    },
    nearest(p) {
      let best: Neighbor | null = null, d = REACH;
      for (const n of all) {
        const o = n.avatar.object, q = flat(o.position.x, o.position.z, p);
        if (o.visible && q < d && Math.abs(o.position.y - p.y) < 1.7) { d = q; best = n; }
      }
      return best && { id: best.def.id, name: best.def.name };
    },
    talk(id) {
      const n = all.find(q => q.def.id === id);
      if (n) n.avatar.playEmote('wave');
      return log.talk(id);
    },
    answer: o => log.answer(o),
    fact: f => log.fact(f),
    takeEvents: () => log.takeEvents(),
    get quest() { return log.quest; },
    get quests() { return log.quests; },
    unlocked: log.unlocked,
    waypoint() {
      const t = log.target();
      if (!t) return null;
      if (t === 'parcela') return known && onPlot(last) ? null : goal.set(LOT.x1 - 2, 1, -2);
      if (t === 'estrella') return story.starFinder ? story.starFinder(last) : goal.set(-8, 0.8, -56);
      if (t === 'bandera') { const h = COURSE.filter(c => c.cp)[1]; return goal.set(h.x, h.top + 1, h.z); }
      const n = all.find(q => q.def.id === t.npc)!;
      return goal.copy(n.avatar.object.position).setY(n.avatar.object.position.y + 1.2);
    },
    serialize: () => log.serialize(),
    load(data) {
      log.load(data);
      for (const n of all) { put(n, 'home'); n.near = false; }
    },
  };
  arch.set(log.lights());
  return story;
}

/** Altura del nombre según el sombrero. */
function top(n: Npc) {
  return /wizard|bunny|unicorn/.test(n.look.hat) ? 2.85 : n.look.hat !== 'none' || n.look.hair === 'hair_spiky' ? 2.42 : 2.32;
}

function sprite(cv: HTMLCanvasElement) {
  const map = new CanvasTexture(cv);
  map.colorSpace = SRGBColorSpace;
  return new SpriteMaterial({ map, transparent: true, depthWrite: false, fog: false, toneMapped: false });
}
function nameTag(name: string) {
  const cv = document.createElement('canvas');
  cv.width = 512;
  cv.height = 96;
  const g = cv.getContext('2d')!;
  g.font = '600 54px Fredoka, "Trebuchet MS", sans-serif';
  g.textAlign = 'center';
  g.textBaseline = 'middle';
  g.lineJoin = 'round';
  g.lineWidth = 13;
  g.strokeStyle = '#4a2f7c';
  g.strokeText(name, 256, 50, 480);
  g.fillStyle = '#fff3c9';
  g.fillText(name, 256, 50, 480);
  return sprite(cv);
}
function badge(sign: string, color: string) {
  const cv = document.createElement('canvas');
  cv.width = cv.height = 128;
  const g = cv.getContext('2d')!;
  g.lineJoin = 'round';
  g.beginPath();
  g.roundRect(14, 8, 100, 92, 26);
  g.moveTo(48, 98); g.lineTo(64, 120); g.lineTo(80, 98);
  g.lineWidth = 12;
  g.strokeStyle = '#23263a';
  g.stroke();
  g.fillStyle = color;
  g.fill();
  g.fillStyle = '#23263a';
  g.font = '700 82px Fredoka, "Trebuchet MS", sans-serif';
  g.textAlign = 'center';
  g.textBaseline = 'middle';
  g.fillText(sign, 64, 58);
  return sprite(cv);
}
