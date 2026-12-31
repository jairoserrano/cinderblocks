import { MathUtils, PerspectiveCamera, Vector3 } from 'three';
import type { Collider } from '../types';

/** Cámara en tercera persona que se acerca cuando algo tapa al personaje. */
export class FollowCamera {
  yaw = 0;
  pitch = 0.32;
  private dist = 6;
  private shown = 6;
  private readonly focus = new Vector3();
  private readonly dir = new Vector3();

  constructor(private readonly cam: PerspectiveCamera) {}

  /** Con el zoom al máximo se ve desde los ojos: útil para construir en interiores. */
  get firstPerson() { return this.dist < 1.7; }

  /** playerYaw: la cámara se coloca detrás. */
  reset(pos: Vector3, playerYaw: number) {
    this.yaw = playerYaw;
    this.pitch = 0.32;
    this.shown = this.dist;
    this.focus.set(pos.x, pos.y + 1.5, pos.z);
  }

  rotate(dx: number, dy: number, zoom = 0) {
    this.yaw -= dx * 0.005;
    this.pitch = MathUtils.clamp(this.pitch + dy * 0.004, this.firstPerson ? -1.3 : -0.35, 1.3);
    this.dist = MathUtils.clamp(this.dist * Math.pow(1.12, zoom), 1.4, 14);
    if (!this.firstPerson) this.pitch = Math.max(this.pitch, -0.35);
  }

  /** clear: distancia libre desde un punto en una dirección (bloques construidos). */
  update(dt: number, pos: Vector3, cs: Collider[], clear?: (from: Vector3, dir: Vector3, max: number) => number) {
    const f = this.focus;
    f.x = pos.x;
    f.z = pos.z;
    f.y += (pos.y + 1.5 - f.y) * (1 - Math.exp(-12 * dt));
    const c = Math.cos(this.pitch);
    this.dir.set(-Math.sin(this.yaw) * c, Math.sin(this.pitch), -Math.cos(this.yaw) * c);
    let hit = this.dist;
    for (const b of cs) hit = Math.min(hit, this.ray(b, hit));
    if (clear) hit = Math.min(hit, clear(f, this.dir, hit));
    const want = this.firstPerson ? 0.05 : Math.max(0.6, hit - 0.25);
    this.shown = want < this.shown ? want : this.shown + (want - this.shown) * (1 - Math.exp(-5 * dt));
    this.cam.position.copy(f).addScaledVector(this.dir, this.shown);
    this.cam.lookAt(f);
  }

  private ray(b: Collider, max: number) {
    let t0 = 0, t1 = max;
    for (const a of ['x', 'y', 'z'] as const) {
      const o = this.focus[a], d = this.dir[a];
      if (Math.abs(d) < 1e-6) {
        if (o < b.min[a] || o > b.max[a]) return max;
        continue;
      }
      const p = (b.min[a] - o) / d, q = (b.max[a] - o) / d;
      t0 = Math.max(t0, Math.min(p, q));
      t1 = Math.min(t1, Math.max(p, q));
      if (t0 > t1) return max;
    }
    return t0 > 0 ? t0 : max;
  }
}
