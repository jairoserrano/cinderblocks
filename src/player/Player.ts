import { Vector3 } from 'three';
import type { Collider } from '../types';

export const WALK = 5, RUN = 8.5, JUMP = 9.5, GRAVITY = 24;
const HALF = 0.35, HEIGHT = 1.8, STEP = 0.52, EPS = 1e-3;
const COYOTE = 0.1, BUFFER = 0.13, MAX_FALL = 30;

export interface MoveCommand { x: number; z: number; run: boolean; jump: boolean; }
export type PlayerEvent = 'jump' | 'land' | 'bounce' | null;

/** Física del jugador: caja contra cajas, con escalones, plataformas móviles y margen de salto. */
export class Player {
  readonly pos = new Vector3();
  readonly vel = new Vector3();
  yaw = 0;
  grounded = false;
  private ground: Collider | null = null;
  private air = 0;
  private buffer = 0;

  teleport(p: Vector3, yaw = this.yaw) {
    this.pos.copy(p);
    this.vel.set(0, 0, 0);
    this.yaw = yaw;
    this.grounded = false;
    this.ground = null;
    this.air = COYOTE;
    this.buffer = 0;
  }

  /** Arrastre de la plataforma que pisa: llamar una vez por frame tras World.update. */
  carry(cs: Collider[]) {
    const d = this.ground?.delta;
    if (!d || !this.grounded) return;
    this.pos.y += d.y;
    this.moveAxis('x', d.x, cs, false);
    this.moveAxis('z', d.z, cs, false);
  }

  step(dt: number, cmd: MoveCommand, cs: Collider[]): PlayerEvent {
    let event: PlayerEvent = null;
    const len = Math.hypot(cmd.x, cmd.z);
    const top = (cmd.run ? RUN : WALK) * Math.min(1, len);
    const tx = len ? (cmd.x / len) * top : 0, tz = len ? (cmd.z / len) * top : 0;
    const k = 1 - Math.exp(-(this.grounded ? 14 : 6) * dt);
    this.vel.x += (tx - this.vel.x) * k;
    this.vel.z += (tz - this.vel.z) * k;
    if (len > 0.05) {
      const want = Math.atan2(cmd.x, cmd.z);
      const diff = Math.atan2(Math.sin(want - this.yaw), Math.cos(want - this.yaw));
      this.yaw += diff * (1 - Math.exp(-14 * dt));
    }

    this.air = this.grounded ? 0 : this.air + dt;
    this.buffer = cmd.jump ? BUFFER : Math.max(0, this.buffer - dt);
    if (this.buffer > 0 && this.air < COYOTE) {
      this.vel.y = JUMP;
      this.buffer = 0;
      this.air = COYOTE;
      this.grounded = false;
      this.ground = null;
      event = 'jump';
    }

    const canStep = this.grounded;
    this.moveAxis('x', this.vel.x * dt, cs, canStep);
    this.moveAxis('z', this.vel.z * dt, cs, canStep);

    const wasGrounded = this.grounded;
    const vy0 = this.vel.y;
    this.vel.y = Math.max(-MAX_FALL, vy0 - GRAVITY * dt);
    const dy = ((vy0 + this.vel.y) / 2) * dt;
    this.grounded = false;
    this.ground = null;
    const prev = this.pos.y;
    this.pos.y += dy;
    if (dy <= 0) {
      // Pegado al suelo al bajar escalones, sin rebotar por el aire.
      const reach = wasGrounded ? STEP : 0;
      let best: Collider | null = null;
      for (const c of cs) {
        if (!this.overXZ(c) || c.max.y > prev + EPS + Math.max(0, c.delta?.y ?? 0) || c.max.y < this.pos.y - reach) continue;
        if (!best || c.max.y > best.max.y) best = c;
      }
      if (best) {
        const impact = this.vel.y;
        this.pos.y = best.max.y;
        if (best.kind === 'bounce') {
          this.vel.y = best.bounce ?? 15;
          this.air = COYOTE;
          event = 'bounce';
        } else {
          this.vel.y = 0;
          this.grounded = true;
          this.ground = best;
          if (!wasGrounded && impact < -5) event = 'land';
        }
      }
    } else {
      for (const c of cs) {
        if (!this.overXZ(c)) continue;
        if (c.min.y >= prev + HEIGHT - EPS && c.min.y < this.pos.y + HEIGHT) {
          this.pos.y = c.min.y - HEIGHT;
          this.vel.y = 0;
        }
      }
    }
    return event;
  }

  private overXZ(c: Collider) {
    const p = this.pos;
    return p.x + HALF > c.min.x + EPS && p.x - HALF < c.max.x - EPS && p.z + HALF > c.min.z + EPS && p.z - HALF < c.max.z - EPS;
  }
  private overlaps(c: Collider, y = this.pos.y) {
    return this.overXZ(c) && y < c.max.y - EPS && y + HEIGHT > c.min.y + EPS;
  }

  private moveAxis(axis: 'x' | 'z', d: number, cs: Collider[], canStep: boolean) {
    if (!d) return;
    this.pos[axis] += d;
    for (const c of cs) {
      if (!this.overlaps(c)) continue;
      const rise = c.max.y - this.pos.y;
      if (canStep && rise <= STEP && !cs.some(o => o !== c && this.overlaps(o, c.max.y))) {
        this.pos.y = c.max.y;
        continue;
      }
      // Solo empuja por el lado por el que entró: evita teletransportes si ya estaba dentro.
      const pen = d > 0 ? this.pos[axis] + HALF - c.min[axis] : c.max[axis] - (this.pos[axis] - HALF);
      if (pen > Math.abs(d) + 0.12) continue;
      this.pos[axis] = d > 0 ? c.min[axis] - HALF : c.max[axis] + HALF;
      this.vel[axis] = 0;
    }
  }
}
