import { BoxGeometry, Color, DynamicDrawUsage, InstancedMesh, Matrix4, MeshBasicMaterial, Vector3 } from 'three';

const SHELLS = 6, PER = 56, SECONDS = 6.4, LIFE = 1.7;
const COLORS = ['#ff5a6e', '#ff9440', '#ffd23f', '#7fdc5a', '#35cfd0', '#4b8dff', '#a06bff', '#ff8fd0'];

/** Cohetes de cubitos: se reserva todo una vez y solo se dibuja mientras dura la fiesta. */
export class Fireworks {
  readonly mesh = new InstancedMesh(new BoxGeometry(1, 1, 1), new MeshBasicMaterial({ toneMapped: false }), SHELLS * PER);
  private readonly at = new Vector3();
  private readonly dirs: Float32Array;
  private readonly shells = Array.from({ length: SHELLS }, () => ({ t: 0, x: 0, y: 0, z: 0, rise: 0.8, size: 1, go: false }));
  private left = 0;
  private n = 0;
  private readonly m = new Matrix4();
  private readonly c = new Color();

  constructor() {
    this.mesh.instanceMatrix.setUsage(DynamicDrawUsage);
    this.mesh.frustumCulled = false;
    this.mesh.visible = false;
    this.mesh.name = 'fuegos';
    this.dirs = new Float32Array(PER * 3);
    for (let i = 0; i < PER; i++) { // esfera de Fibonacci
      const y = 1 - (2 * (i + 0.5)) / PER, r = Math.sqrt(1 - y * y), a = i * 2.39996;
      this.dirs.set([Math.cos(a) * r, y, Math.sin(a) * r], i * 3);
      for (let s = 0; s < SHELLS; s++) this.mesh.setColorAt(s * PER + i, this.c.set('#fff'));
    }
  }

  start(at: Vector3) {
    this.at.copy(at);
    this.left = SECONDS;
    this.shells.forEach((s, i) => this.launch(s, i, -i * 0.42));
    this.mesh.visible = true;
  }

  private launch(s: Fireworks['shells'][number], i: number, delay: number) {
    const k = this.n++, a = k * 2.4, r = 3 + ((k * 5) % 7);
    s.t = delay; s.go = true;
    s.x = this.at.x + Math.cos(a) * r; s.z = this.at.z + Math.sin(a) * r; s.y = this.at.y + 7 + ((k * 3) % 5) * 1.3;
    s.size = 5 + (k % 3) * 1.4;
    for (let j = 0; j < PER; j++) this.mesh.setColorAt(i * PER + j, this.c.set(j % 4 ? COLORS[k % 8] : COLORS[(k * 3 + 2) % 8]));
    this.mesh.instanceColor!.needsUpdate = true;
  }

  update(dt: number) {
    if (!this.mesh.visible) return;
    this.left -= dt;
    let alive = false;
    this.shells.forEach((s, i) => {
      s.t += dt;
      if (s.t > s.rise + LIFE) {
        s.go = false;
        if (this.left > LIFE) this.launch(s, i, -0.1 - (i % 3) * 0.15);
      }
      alive ||= s.go;
      for (let j = 0; j < PER; j++) {
        let k = 0, x = s.x, y = s.y, z = s.z;
        if (s.go && s.t > 0 && s.t < s.rise) { // subida con estela corta
          const u = Math.max(0, s.t / s.rise - (j % 14) * 0.018);
          k = j < 14 ? 0.3 * (1 - j / 16) : 0;
          y = this.at.y + (s.y - this.at.y) * (1 - (1 - u) * (1 - u));
        } else if (s.go && s.t >= s.rise) {
          const v = s.t - s.rise, e = 1 - Math.exp(-3.2 * v);
          x += this.dirs[j * 3] * s.size * e; y += this.dirs[j * 3 + 1] * s.size * e - 1.1 * v * v; z += this.dirs[j * 3 + 2] * s.size * e;
          k = 0.52 * Math.max(0, 1 - v / LIFE) * (0.8 + 0.2 * Math.sin(v * 30 + j));
        }
        this.mesh.setMatrixAt(i * PER + j, this.m.makeScale(k, k, k).setPosition(x, y, z));
      }
    });
    this.mesh.instanceMatrix.needsUpdate = true;
    if (!alive && this.left <= 0) this.mesh.visible = false;
  }
}
