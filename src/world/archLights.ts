import { BufferGeometry, Color, DoubleSide, Float32BufferAttribute, Mesh, MeshBasicMaterial, type InstancedMesh, type Object3D } from 'three';

const COLORS = ['#ff4b62', '#ff9130', '#ffd52e', '#6fe84a', '#2ce0e4', '#3f86ff', '#a565ff'], N = 28, OFF = '#6d7092';

/** Franjas del Arco que se encienden al avanzar la historia; apagado, el arco se ve gris azulado. */
export class ArchLights {
  private readonly mesh: Mesh;
  private readonly arch: InstancedMesh | undefined;
  private key = '';
  private readonly perBand = N * 2 * 6;
  private readonly full: number[] = [];

  constructor(scene: Object3D) {
    this.arch = scene.getObjectByName('arch') as InstancedMesh | undefined;
    const pos: number[] = [], col: number[] = [], c = new Color();
    COLORS.forEach((h, b) => {
      const ro = 5 - b * 0.27 - 0.03, ri = 5 - (b + 1) * 0.27 + 0.03, d = (1.3 - Math.abs(b - 3) * 0.12) / 2 + 0.012;
      c.set(h);
      for (const z of [d, -d]) for (let k = 0; k < N; k++) {
        const i = pos.length / 3, a0 = (Math.PI * k) / N, a1 = (Math.PI * (k + 1)) / N;
        for (const [a, r] of [[a0, ri], [a0, ro], [a1, ro], [a1, ri]]) { pos.push(Math.cos(a) * r, 1.5 + Math.sin(a) * r, z); col.push(c.r, c.g, c.b); }
        this.full.push(i, i + 1, i + 2, i, i + 2, i + 3);
      }
    });
    const g = new BufferGeometry();
    g.setAttribute('position', new Float32BufferAttribute(pos, 3));
    g.setAttribute('color', new Float32BufferAttribute(col, 3));
    g.setIndex([...this.full]);
    g.computeBoundingSphere();
    this.mesh = new Mesh(g, new MeshBasicMaterial({ vertexColors: true, toneMapped: false, side: DoubleSide }));
    this.mesh.position.set(0, 0, 14);
    this.mesh.name = 'luces del arco';
    scene.add(this.mesh);
  }

  set(on: boolean[]) {
    const key = on.join();
    if (key === this.key) return;
    this.key = key;
    const n = on.filter(Boolean).length;
    this.mesh.geometry.setIndex(this.full.filter((_, i) => on[Math.floor(i / this.perBand)]));
    this.mesh.visible = n > 0;
    if (!this.arch) return;
    this.arch.setColorAt(0, new Color(OFF).lerp(new Color('#fff'), n / COLORS.length));
    this.arch.instanceColor!.needsUpdate = true;
  }
}
