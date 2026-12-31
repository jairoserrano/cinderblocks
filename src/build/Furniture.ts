import {
  AdditiveBlending, BufferAttribute, BufferGeometry, Float32BufferAttribute, Group, MathUtils, Mesh, MeshStandardMaterial, PointLight,
  ShaderMaterial, Uint8BufferAttribute, Vector3, type Material, type Object3D,
} from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { FURNITURE, FURNITURE_BY_ID, GRID, MAX_FURNITURE, type FurnitureDef } from '../data/build';
import type { Collider, IFurniture, Placed, Rot } from '../types';

// ------------------------------------------------------------------ formas (rot=0, relativas al origen del mueble)
/** x0,y0,z0,x1,y1,z1 */
type B = [number, number, number, number, number, number];
/** Superficie de apoyo: altura, x0,z0,x1,z1 */
type S = [number, number, number, number, number];
interface Shape {
  /** Cajas sólidas; en los 'soft', solo lo que se puede señalar. */
  boxes?: B[];
  tops?: S[];
  /** Puntos de asiento: x, altura donde se apoya, z. */
  seats?: [number, number, number][];
  /** Luz real: y, z, color, intensidad, alcance. */
  light?: [number, number, string, number, number];
}
const legs = (x: number, z: number, w: number, h: number): B[] => [[-x, 0, -z, w - x, h, w - z], [x - w, 0, -z, x, h, w - z], [-x, 0, z - w, w - x, h, z], [x - w, 0, z - w, x, h, z]];
const WARM = '#ffc27a';
const SHAPES: Record<string, Shape> = {
  door: { boxes: [[-0.5, 0, -0.1, 0.5, 2, 0.1]] },
  sofa: { boxes: [[-1, 0, -0.5, 1, 0.48, 0.5], [-1, 0.48, -0.5, 1, 0.97, -0.2], [-1, 0.48, -0.2, -0.74, 0.64, 0.5], [0.74, 0.48, -0.2, 1, 0.64, 0.5]], tops: [[0.48, -0.74, -0.2, 0.74, 0.5]], seats: [[-0.37, 0.48, 0.1], [0.37, 0.48, 0.1]] },
  armchair: { boxes: [[-0.5, 0, -0.5, 0.5, 0.48, 0.48], [-0.5, 0.48, -0.5, 0.5, 1, -0.18], [-0.5, 0.48, -0.18, -0.28, 0.61, 0.48], [0.28, 0.48, -0.18, 0.5, 0.61, 0.48]], tops: [[0.48, -0.28, -0.18, 0.28, 0.48]], seats: [[0, 0.48, 0.12]] },
  coffee_table: { boxes: [[-0.75, 0, -0.5, 0.75, 0.5, 0.5]], tops: [[0.5, -0.75, -0.5, 0.75, 0.5]] },
  tv: { boxes: [[-1, 0, -0.25, 1, 0.48, 0.25], [-0.97, 0.48, -0.1, 0.97, 1.5, 0.06]], light: [1, 0.45, '#8fc4ff', 1.6, 5] },
  bookshelf: { tops: [[2, -0.5, -0.25, 0.5, 0.25]] },
  fireplace: { boxes: [[-1, 0, -0.5, 1, 1.31, 0.35], [-1, 0, 0.35, 1, 0.1, 0.5], [-0.65, 1.31, -0.5, 0.65, 2, 0.1]], light: [0.5, 0.35, '#ff9a4a', 5, 7] },
  piano: { boxes: [[-0.75, 0, -0.5, 0.75, 1.18, -0.04], [-0.75, 0, -0.04, 0.75, 0.74, 0.23], [-0.17, 0, 0.23, 0.17, 0.48, 0.5]], tops: [[1.18, -0.75, -0.5, 0.75, -0.04]] },
  floor_lamp: { boxes: [[-0.2, 0, -0.2, 0.2, 1.8, 0.2]], light: [1.45, 0, WARM, 5, 8] },
  bed_single: { boxes: [[-0.5, 0, -1, 0.5, 0.5, 1], [-0.5, 0.5, -1, 0.5, 0.95, -0.88]], tops: [[0.5, -0.5, -0.88, 0.5, 0.92]], seats: [[0, 0.5, 0.03]] },
  bed_double: { boxes: [[-1, 0, -1, 1, 0.51, 1], [-1, 0.51, -1, 1, 1.19, -0.84]], tops: [[0.51, -1, -0.84, 1, 0.98]], seats: [[0, 0.51, 0.05]] },
  bunk_bed: { boxes: [[-0.5, 0, -1, 0.5, 0.48, 1], [-0.5, 1.16, -1, 0.5, 1.45, 1], ...legs(0.5, 1, 0.1, 1.95)], tops: [[0.48, -0.42, -0.9, 0.42, 0.9], [1.45, -0.42, -0.9, 0.42, 0.9]], seats: [[0, 0.48, 0]] },
  wardrobe: { tops: [[1.97, -0.75, -0.25, 0.75, 0.25]] },
  nightstand: { tops: [[0.5, -0.25, -0.25, 0.25, 0.25]] },
  desk: { boxes: [[-0.75, 0.74, -0.25, 0.75, 0.8, 0.25], [0.28, 0, -0.24, 0.72, 0.74, 0.24], [-0.73, 0, -0.23, -0.65, 0.74, 0.23], [-0.65, 0.45, -0.24, 0.28, 0.74, 0.1]], tops: [[0.8, -0.75, -0.25, 0.75, 0.25]] },
  computer: { boxes: [[-0.25, 0, -0.2, 0.25, 0.5, 0.15]] },
  vanity: { boxes: [[-0.5, 0, -0.25, 0.5, 0.74, 0.25], [-0.42, 0.74, -0.25, 0.42, 1.59, -0.15]], tops: [[0.74, -0.5, -0.15, 0.5, 0.25]] },
  toy_box: {},
  teddy: { boxes: [[-0.22, 0, -0.17, 0.22, 0.58, 0.25]] },
  table: { boxes: [[-1, 0.63, -0.5, 1, 0.8, 0.5], ...legs(0.88, 0.4, 0.12, 0.63)], tops: [[0.8, -1, -0.5, 1, 0.5]] },
  chair: { boxes: [[-0.25, 0, -0.25, 0.25, 0.5, 0.25], [-0.25, 0.5, -0.25, 0.25, 0.98, -0.19]], tops: [[0.5, -0.25, -0.19, 0.25, 0.25]], seats: [[0, 0.5, 0.05]] },
  stove: { boxes: [[-0.5, 0, -0.25, 0.5, 0.9, 0.25]] },
  fridge: { boxes: [[-0.5, 0, -0.25, 0.5, 1.96, 0.25]], tops: [[1.96, -0.5, -0.25, 0.5, 0.25]] },
  sink_kitchen: { boxes: [[-0.5, 0, -0.25, 0.5, 0.9, 0.25]] },
  counter: { boxes: [[-0.5, 0, -0.25, 0.5, 0.9, 0.25]], tops: [[0.9, -0.5, -0.25, 0.5, 0.25]] },
  cake: { boxes: [[-0.24, 0, -0.24, 0.24, 0.32, 0.24]] },
  fruit_bowl: { boxes: [[-0.24, 0, -0.24, 0.24, 0.26, 0.24]] },
  toilet: { boxes: [[-0.21, 0, -0.25, 0.21, 0.44, 0.25], [-0.25, 0.44, -0.25, 0.25, 0.96, -0.09]], seats: [[0, 0.44, 0.09]] },
  bathtub: { boxes: [[-0.5, 0, -1, 0.5, 0.65, 1]], seats: [[0, 0.36, -0.07]] },
  shower: { boxes: [[-0.5, 0, -0.5, 0.5, 2.18, -0.42], [-0.5, 0, -0.42, -0.46, 2, 0.42], [0.46, 0, -0.42, 0.5, 2, 0.42], [-0.5, 0, -0.42, 0.5, 0.07, 0.5]] },
  sink_bath: { boxes: [[-0.25, 0, -0.25, 0.25, 0.87, 0.25]] },
  mirror: { boxes: [[-0.25, 0, -0.25, 0.25, 0.98, -0.17]] },
  painting: { boxes: [[-0.5, 0, -0.25, 0.5, 1, -0.17]] },
  clock: { boxes: [[-0.24, 0, -0.25, 0.24, 0.5, -0.17]] },
  rug_round: { boxes: [[-0.95, 0, -0.95, 0.95, 0.045, 0.95]] },
  rug_rect: { boxes: [[-1, 0, -0.75, 1, 0.045, 0.75]] },
  plant: { boxes: [[-0.2, 0, -0.2, 0.2, 0.88, 0.2]] },
  table_lamp: { boxes: [[-0.22, 0, -0.22, 0.22, 0.6, 0.22]], light: [0.45, 0, WARM, 3.6, 6.5] },
  fish_tank: { tops: [[0.8, -0.5, -0.25, 0.5, 0.25]] },
  garden_bench: { boxes: [[-0.75, 0, -0.25, 0.75, 0.49, 0.25], [-0.75, 0.49, -0.25, 0.75, 0.98, -0.14]], tops: [[0.49, -0.66, -0.14, 0.66, 0.25]], seats: [[-0.25, 0.49, 0.06], [0.25, 0.49, 0.06]] },
  mailbox: { boxes: [[-0.18, 0, -0.23, 0.2, 1.16, 0.22]] },
  flower_pot: { boxes: [[-0.2, 0, -0.2, 0.2, 0.55, 0.2]] },
  fence: { boxes: [[-0.5, 0, -0.07, 0.5, 1, 0.07]] },
  swing: { boxes: [[-1, 0, -0.5, -0.78, 2.18, 0.5], [0.78, 0, -0.5, 1, 2.18, 0.5], [-0.78, 2.02, -0.08, 0.78, 2.18, 0.08], [-0.37, 0.42, -0.16, 0.37, 0.5, 0.16]], seats: [[0, 0.5, 0]] },
  dog_house: { boxes: [[-0.5, 0, -0.75, 0.5, 0.66, 0.75], [-0.36, 0.66, -0.74, 0.36, 0.93, 0.74], [-0.16, 0.93, -0.74, 0.16, 1.19, 0.74]] },
  shell_lamp: { boxes: [[-0.21, 0, -0.21, 0.21, 0.78, 0.22]], light: [0.4, 0.1, '#ffb0a0', 3.4, 6] },
  mushroom_stool: { boxes: [[-0.25, 0, -0.25, 0.25, 0.55, 0.25]], seats: [[0, 0.55, 0.03]] },
  crystal_ball: { boxes: [[-0.22, 0, -0.22, 0.22, 0.54, 0.22]], light: [0.4, 0, '#b48cff', 3.4, 6] },
  cloud_bed: { boxes: [[-1, 0, -1, 1, 0.5, 1], [-0.95, 0.5, -1, 0.95, 0.99, -0.8]], tops: [[0.5, -0.85, -0.8, 0.85, 0.85]], seats: [[0, 0.5, 0.03]] },
  star_trophy: { boxes: [[-0.22, 0, -0.21, 0.22, 0.97, 0.21]] },
};
/** Hoja abierta hacia ±Z, y marco: solo para señalar la puerta abierta. */
const DOOR_OPEN: B[] = [[-0.5, 0, -0.18, -0.43, 2, 0.18], [0.43, 0, -0.18, 0.5, 2, 0.18]];
const LEAF: [B, B] = [[-0.47, 0, 0.05, -0.37, 1.92, 0.84], [-0.47, 0, -0.84, -0.37, 1.92, -0.05]];

const fullBox = (d: FurnitureDef): B => [-d.size[0] / 2, 0, -d.size[2] / 2, d.size[0] / 2, d.size[1], d.size[2] / 2];
const boxesOf = (d: FurnitureDef): B[] => SHAPES[d.id]?.boxes ?? [fullBox(d)];
const isRug = (d: FurnitureDef) => d.size[1] <= 0.06;

/** Gira en pasos de 90° (rotation.y = rot·π/2) y traslada. */
function place(b: B, p: { x: number; y: number; z: number; rot: Rot }, min: Vector3, max: Vector3) {
  const [x0, y0, z0, x1, y1, z1] = b;
  if (p.rot === 0) { min.set(x0, y0, z0); max.set(x1, y1, z1); }
  else if (p.rot === 1) { min.set(z0, y0, -x1); max.set(z1, y1, -x0); }
  else if (p.rot === 2) { min.set(-x1, y0, -z1); max.set(-x0, y1, -z0); }
  else { min.set(-z1, y0, x0); max.set(-z0, y1, x1); }
  min.x += p.x; min.y += p.y; min.z += p.z;
  max.x += p.x; max.y += p.y; max.z += p.z;
}
const E = 0.02;
const hits = (a: Collider, b: Collider) => a.min.x < b.max.x - E && a.max.x > b.min.x + E && a.min.y < b.max.y - E && a.max.y > b.min.y + E && a.min.z < b.max.z - E && a.max.z > b.min.z + E;
const newBox = (): Collider => ({ min: new Vector3(), max: new Vector3(), kind: 'solid' });

// ------------------------------------------------------------------ materiales
const time = { value: 0 };
/** aKind = (matiz, emite, brillo, se apaga). El nivel de encendido viaja en emissiveIntensity, así todo comparte un programa. */
function furnitureMaterial(color: string, on: boolean): MeshStandardMaterial {
  const m = new MeshStandardMaterial({ color, vertexColors: true, roughness: 0.72, emissive: '#ffffff', emissiveIntensity: on ? 1 : 0 });
  m.onBeforeCompile = s => {
    s.vertexShader = 'attribute vec4 aKind;\nvarying vec4 vKind;\n' + s.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\nvKind = aKind;');
    s.fragmentShader = 'varying vec4 vKind;\n' + s.fragmentShader
      .replace('#include <color_fragment>', `vec3 base = vColor.rgb * mix(vec3(1.), diffuse, vKind.x);
        // Encendido: menos difusa, para que el color no se lave; apagado: los fuegos y bombillos se ven oscuros.
        diffuseColor.rgb = base * mix(1. - .62 * vKind.w, 1. - .7 * vKind.y, emissive.r);`)
      .replace('#include <roughnessmap_fragment>', '#include <roughnessmap_fragment>\nroughnessFactor = mix(roughnessFactor, .24, vKind.z);')
      .replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance *= base * vKind.y * .9;');
  };
  m.customProgramCacheKey = () => 'furniture';
  return m;
}
function ghostMaterial(color: string): MeshStandardMaterial {
  const m = new MeshStandardMaterial({ color, vertexColors: true, roughness: 0.8, transparent: true, opacity: 0.62, emissive: '#45e07a' });
  m.onBeforeCompile = s => {
    s.vertexShader = 'attribute vec4 aKind;\nvarying vec4 vKind;\n' + s.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\nvKind = aKind;');
    s.fragmentShader = 'varying vec4 vKind;\n' + s.fragmentShader
      .replace('#include <color_fragment>', 'diffuseColor.rgb = mix(vColor.rgb * mix(vec3(1.), diffuse, vKind.x), emissive, .45);')
      .replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance *= .28;');
  };
  m.customProgramCacheKey = () => 'furniture-ghost';
  return m;
}

const SCREEN_V = 'varying vec2 vUv;\nvoid main() { vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }';
const NOISE = 'float h1(float n) { return fract(sin(n * 91.7) * 4375.5); }\nfloat box(vec2 p, vec2 c, vec2 s) { vec2 d = abs(p - c) - s; return 1. - step(0., max(d.x, d.y)); }\n';
/** Dibujos animados: un cubito que salta por las colinas, y cada 8 s una lluvia de estrellas. */
const TV_F = `uniform float t; varying vec2 vUv; ${NOISE}
void main() {
  vec2 p = vec2(vUv.x * 1.83, vUv.y);
  float scene = mod(floor(t / 8.), 2.);
  vec3 c;
  if (scene < .5) {
    c = mix(vec3(1., .82, .62), vec3(.3, .68, 1.), smoothstep(.3, 1., p.y));
    c = mix(vec3(1., .86, .25), c, smoothstep(.095, .1, distance(p, vec2(1.45, .78))));
    float r = distance(p, vec2(.75, .2)); float k = floor((.63 - r) / .035);
    if (r > .42 && r < .63) c = .5 + .5 * cos(6.28 * (k / 7.2 + vec3(0., .67, .33)));
    c = mix(c, vec3(.36, .8, .55), step(p.y, .33 + .07 * sin(p.x * 4. + t * .5)));
    c = mix(c, vec3(.3, .7, .28), step(p.y, .22 + .035 * sin(p.x * 7. + t * 1.4)));
    float bx = fract((p.x + t * .7) / .5); float id = floor((p.x + t * .7) / .5);
    c = mix(c, h1(id) > .5 ? vec3(1., .45, .7) : vec3(1., .82, .25), box(vec2(bx, p.y), vec2(.5, .26), vec2(.09, .045)));
    float j = abs(sin(t * 4.4)) * .2; vec2 q = p - vec2(.7, .36 + j);
    c = mix(c, vec3(.55, .36, 1.), box(q, vec2(0.), vec2(.085, .08)));
    c = mix(c, vec3(1.), max(box(q, vec2(-.005, .02), vec2(.022, .026)), box(q, vec2(.052, .02), vec2(.022, .026))));
    c = mix(c, vec3(.05), max(box(q, vec2(.002, .016), vec2(.01, .014)), box(q, vec2(.059, .016), vec2(.01, .014))));
  } else {
    c = mix(vec3(.34, .16, .6), vec3(.08, .08, .3), p.y);
    for (int i = 0; i < 9; i++) {
      float f = float(i); float s = .1 + .12 * h1(f);
      vec2 q = p - vec2(h1(f + 3.) * 2.2 - .2 - fract(t * s + h1(f)) * .3, 1.1 - fract(t * s + h1(f)) * 1.25);
      float a = atan(q.x, q.y); float d = length(q) * (1. + .45 * cos(a * 5.));
      c = mix(c, .6 + .4 * cos(6.28 * (h1(f + 9.) + vec3(0., .33, .67))), 1. - smoothstep(.05, .055, d));
    }
    c = mix(c, vec3(1., .5, .75), step(p.y, .13 + .05 * abs(sin(p.x * 6. + t * 3.))));
  }
  gl_FragColor = vec4(pow(c, vec3(2.2)), 1.);
  #include <colorspace_fragment>
}`;
/** Juego de bloques en el computador: piezas que caen y un marcador. */
const PC_F = `uniform float t; varying vec2 vUv; ${NOISE}
void main() {
  vec2 p = vUv; vec3 c = mix(vec3(.16, .15, .36), vec3(.24, .3, .62), p.y);
  vec2 g = vec2(floor(p.x * 14.), floor(p.y * 9.)); vec2 f = fract(p * vec2(14., 9.));
  float edge = step(.08, f.x) * step(.08, f.y) * step(f.x, .94) * step(f.y, .94);
  float height = floor(h1(g.x + floor(t / 12.)) * 4. * fract(t / 12.) + 1.);
  if (g.x < 9.) {
    if (g.y < height) c = mix(c, .62 + .38 * cos(6.28 * (h1(g.x * 3. + g.y) + vec3(0., .33, .67))), edge);
    float col = floor(h1(floor(t / 1.4)) * 8.); float y = floor(9. - fract(t / 1.4) * 8.);
    if ((g.x == col || g.x == col + 1.) && g.y == y) c = mix(c, vec3(1., .82, .25), edge);
  } else {
    c = mix(vec3(1., .5, .74), vec3(.6, .42, 1.), p.y);
    c = mix(c, vec3(1.), max(box(p, vec2(.83, .82), vec2(.1, .045)), box(p, vec2(.79 + .02 * sin(t * 2.), .66), vec2(.06, .02))));
    float d = distance(p * vec2(1.6, 1.), vec2(1.33, .33 + .03 * sin(t * 3.))); c = mix(vec3(1., .86, .3), c, smoothstep(.12, .125, d));
    c = mix(c, vec3(.15), max(box(p, vec2(.81, .36 + .03 * sin(t * 3.)), vec2(.009, .025)), box(p, vec2(.855, .36 + .03 * sin(t * 3.)), vec2(.009, .025))));
  }
  gl_FragColor = vec4(pow(c, vec3(2.2)), 1.);
  #include <colorspace_fragment>
}`;
let shared: { glass: Material; water: Material; off: Material; tv: Material; pc: Material } | null = null;
/** Materiales comunes a todas las instancias; viven tanto como los modelos. */
function common() {
  if (shared) return shared;
  const water = new MeshStandardMaterial({ vertexColors: true, roughness: 0.2, transparent: true, depthWrite: false, opacity: 0.75, emissive: '#3aa8d8', emissiveIntensity: 0.25 });
  water.onBeforeCompile = s => {
    s.uniforms.t = time;
    s.vertexShader = 'varying vec4 vW;\n' + s.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\nvW = vec4(position, abs(normal.y));');
    s.fragmentShader = 'uniform float t;\nvarying vec4 vW;\n' + s.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
      float drop = fract(vW.y * 2.6 + t * 3.2 + sin(vW.x * 71. + vW.z * 53.) * 2.);
      float ripple = .85 + .15 * sin(length(vW.xz) * 34. - t * 5.);
      diffuseColor.a *= mix(.35 + .65 * step(.35, drop), ripple, step(.7, vW.w));`);
  };
  water.customProgramCacheKey = () => 'furniture-water';
  const screen = (fragmentShader: string) => new ShaderMaterial({ uniforms: { t: time }, vertexShader: SCREEN_V, fragmentShader, toneMapped: false });
  return shared = {
    glass: new MeshStandardMaterial({ color: '#cdf1ff', roughness: 0.08, transparent: true, opacity: 0.12, depthWrite: false, emissive: '#7fd0f0', emissiveIntensity: 0.3, blending: AdditiveBlending }),
    water, off: new MeshStandardMaterial({ color: '#10131f', roughness: 0.18 }), tv: screen(TV_F), pc: screen(PC_F),
  };
}

// ------------------------------------------------------------------ modelos
type Kind = 'main' | 'glass' | 'water' | 'screen';
interface Part { name: string; kind: Kind; geo: BufferGeometry; pivot: Vector3 }
const templates = new Map<string, Part[]>();
let loading: Promise<void> | null = null;
/** matiz, emite, brillo, se apaga */
const KINDS: Record<string, [number, number, number, number]> = { Color: [0, 0, 0, 0], Tint: [255, 0, 0, 0], TintGlow: [255, 255, 0, 0], Glow: [0, 255, 0, 255], Gloss: [0, 0, 255, 0] };

export function loadFurnitureAssets(): Promise<void> {
  return loading ??= (async () => {
    const gltf = await new GLTFLoader().loadAsync(`${import.meta.env.BASE_URL}models/furniture.glb`);
    for (const def of FURNITURE) {
      const root = gltf.scene.children.find(o => o.name === def.id);
      if (!root) throw new Error(`furniture.glb no contiene ${def.id}`);
      const parts: Part[] = [], prefix = `${def.id}__`;
      collect(root, '', new Vector3(), prefix, parts);
      for (const c of root.children) if (c.name.startsWith(prefix)) collect(c, c.name.slice(prefix.length), c.position.clone(), prefix, parts);
      templates.set(def.id, parts);
    }
    gltf.scene.traverse(o => { if (o instanceof Mesh) { o.geometry.dispose(); (o.material as Material).dispose(); } });
  })().catch(e => { loading = null; templates.clear(); throw e; });
}

/** Funde por tipo las primitivas de un nodo: una malla opaca y, si acaso, cristal, agua o pantalla. */
function collect(node: Object3D, name: string, pivot: Vector3, prefix: string, out: Part[]) {
  const geos: Record<Kind, BufferGeometry[]> = { main: [], glass: [], water: [], screen: [] };
  for (const o of [node, ...node.children]) {
    if (!(o instanceof Mesh) || (o !== node && o.name.startsWith(prefix))) continue;
    const mat = (o.material as Material).name;
    const kind: Kind = mat === 'Glass' ? 'glass' : mat === 'Water' ? 'water' : mat === 'Screen' ? 'screen' : 'main';
    geos[kind].push(clean(o.geometry, KINDS[mat] ?? KINDS.Color, kind === 'screen'));
  }
  for (const kind of Object.keys(geos) as Kind[]) {
    if (!geos[kind].length) continue;
    const geo = mergeGeometries(geos[kind]);
    if (!geo) throw new Error(`No se pudo unir ${prefix}${name}`);
    geo.computeBoundingSphere();
    out.push({ name, kind, geo, pivot });
  }
}
function clean(src: BufferGeometry, k: [number, number, number, number], uv: boolean): BufferGeometry {
  const g = new BufferGeometry(), pos = src.getAttribute('position'), nor = src.getAttribute('normal'), col = src.getAttribute('color'), n = pos.count;
  const P = new Float32Array(n * 3), N = new Float32Array(n * 3), C = new Float32Array(n * 3).fill(1), K = new Uint8Array(n * 4);
  for (let i = 0; i < n; i++) {
    P[i * 3] = pos.getX(i); P[i * 3 + 1] = pos.getY(i); P[i * 3 + 2] = pos.getZ(i);
    N[i * 3] = nor.getX(i); N[i * 3 + 1] = nor.getY(i); N[i * 3 + 2] = nor.getZ(i);
    if (col) { C[i * 3] = col.getX(i); C[i * 3 + 1] = col.getY(i); C[i * 3 + 2] = col.getZ(i); }
    K.set(k, i * 4);
  }
  g.setAttribute('position', new BufferAttribute(P, 3));
  g.setAttribute('normal', new BufferAttribute(N, 3));
  g.setAttribute('color', new BufferAttribute(C, 3));
  g.setAttribute('aKind', new Uint8BufferAttribute(K, 4, true));
  if (uv) {
    g.computeBoundingBox();
    const { min, max } = g.boundingBox!, U = new Float32Array(n * 2);
    for (let i = 0; i < n; i++) { U[i * 2] = (P[i * 3] - min.x) / (max.x - min.x); U[i * 2 + 1] = (P[i * 3 + 1] - min.y) / (max.y - min.y); }
    g.setAttribute('uv', new Float32BufferAttribute(U, 2));
  }
  const ix = src.getIndex(), I = new Uint16Array(ix ? ix.count : n);
  for (let i = 0; i < I.length; i++) I[i] = ix ? ix.getX(i) : i;
  g.setIndex(new BufferAttribute(I, 1));
  return g;
}
/** Visibles solo con el mueble encendido. */
const ONLY_ON = /^(water|fire|note\d)$/;

// ------------------------------------------------------------------ piezas colocadas
interface Item {
  p: Placed; def: FurnitureDef; root: Group; main: Mesh[]; screen: Mesh | null;
  parts: Map<string, Object3D>;
  colliders: Collider[]; full: Collider; pick: Collider[]; leaf: [Collider, Collider] | null;
  /** 0 cerrado, 1 abierto. */
  open: number; swingSide: 1 | -1;
  phase: number; amp: number; playing: number; second: number; seatUsed: number; seatIndex: number;
  seat: { position: Vector3; yaw: number; pose: 'sit' | 'lie' } | null;
  matKey: string;
}
interface Slot { light: PointLight; item: Item | null; level: number }
const LIGHTS = 5, PLAY_TIME = 3.6;
const HEX = /^#[0-9a-f]{6}$/i;
const finite = (v: unknown): v is number => typeof v === 'number' && Number.isFinite(v);
const damp = (a: number, b: number, l: number, dt: number) => { const v = MathUtils.damp(a, b, l, dt); return Math.abs(v - b) < 1e-4 ? b : v; };

export class Furniture implements IFurniture {
  readonly object = new Group();
  readonly items = new Map<number, Placed>();
  private readonly list = new Map<number, Item>();
  private readonly mats = new Map<string, { m: MeshStandardMaterial; n: number }>();
  private readonly slots: Slot[] = [];
  private readonly player = new Vector3();
  private nextUid = 1;
  private time = 0;
  private lightIn = 0;
  private readonly tmp: Collider[] = [];
  private readonly tmpFull = newBox();
  private readonly tmpTop = newBox();
  private readonly near: (Item | null)[] = Array(LIGHTS).fill(null);
  private readonly nearD: number[] = Array(LIGHTS).fill(Infinity);

  constructor() {
    if (!templates.size) throw new Error('Llama antes a loadFurnitureAssets()');
    this.object.name = 'furniture';
    // Siempre presentes: cambiar el número de luces obligaría a recompilar todos los materiales.
    for (let i = 0; i < LIGHTS; i++) {
      const light = new PointLight(WARM, 0, 7, 1.7);
      light.name = 'furniture-light';
      this.object.add(light);
      this.slots.push({ light, item: null, level: 0 });
    }
  }

  private material(color: string, on: boolean) {
    const key = `${color}${on ? '|1' : ''}`;
    let e = this.mats.get(key);
    if (!e) this.mats.set(key, e = { m: furnitureMaterial(color, on), n: 0 });
    e.n++;
    return { key, m: e.m };
  }
  private release(key: string) {
    const e = this.mats.get(key);
    if (e && --e.n <= 0) { e.m.dispose(); this.mats.delete(key); }
  }

  /** Comprueba catálogo, cuadrícula y límite; para solapes está fits(). */
  add(p: Omit<Placed, 'uid'> & { uid?: number }): Placed | null {
    const def = FURNITURE_BY_ID.get(p.id), parts = templates.get(p.id);
    if (!def || !parts || this.items.size >= MAX_FURNITURE || !this.inGrid(p, def)) return null;
    const uid = Number.isSafeInteger(p.uid) && p.uid! > 0 && !this.items.has(p.uid!) ? p.uid! : this.nextUid;
    this.nextUid = Math.max(this.nextUid, uid + 1);
    const placed: Placed = { uid, id: p.id, x: p.x, y: p.y, z: p.z, rot: p.rot, color: HEX.test(p.color) ? p.color.toLowerCase() : def.color, on: def.action === 'play' ? false : !!p.on && (def.action === 'toggle' || def.action === 'door') };
    const root = new Group();
    root.position.set(p.x, p.y, p.z);
    root.rotation.y = p.rot * Math.PI / 2;
    root.name = p.id;
    const it: Item = {
      p: placed, def, root, main: [], screen: null, parts: new Map(), colliders: [], full: newBox(), pick: [], leaf: null,
      open: placed.on ? 1 : 0, swingSide: 1, phase: uid * 1.7, amp: 0.05, playing: 0, second: 0, seatUsed: -9, seatIndex: 0, seat: null, matKey: '',
    };
    const c = common();
    for (const part of parts) {
      const m = new Mesh(part.geo, part.kind === 'glass' ? c.glass : part.kind === 'water' ? c.water : c.off);
      m.position.copy(part.pivot);
      m.castShadow = part.kind === 'main' && !isRug(def) && part.name !== 'fire' && !part.name.startsWith('note');
      m.receiveShadow = part.kind === 'main';
      if (part.kind === 'main') it.main.push(m);
      else if (part.kind === 'screen') it.screen = m;
      else m.renderOrder = part.kind === 'glass' ? 2 : 1;
      m.matrixAutoUpdate = false;
      m.updateMatrix();
      if (part.name) it.parts.set(part.name, m);
      root.add(m);
    }
    place(fullBox(def), placed, it.full.min, it.full.max);
    for (const b of boxesOf(def)) {
      const w = newBox();
      place(b, placed, w.min, w.max);
      it.pick.push(w);
    }
    if (!def.soft) it.colliders = it.pick;
    if (def.id === 'door') {
      it.leaf = [newBox(), newBox()];
      LEAF.forEach((b, i) => place(b, placed, it.leaf![i].min, it.leaf![i].max));
      this.shapeDoor(it);
    }
    root.matrixAutoUpdate = false;
    root.updateMatrix();
    this.list.set(uid, it);
    this.items.set(uid, placed);
    this.dress(it);
    this.animate(it, 0, true);
    this.object.add(root);
    this.lightIn = 0;
    return placed;
  }

  private inGrid(p: Omit<Placed, 'uid'>, def: FurnitureDef) {
    if (!finite(p.x) || !finite(p.y) || !finite(p.z) || !(p.rot === 0 || p.rot === 1 || p.rot === 2 || p.rot === 3)) return false;
    const odd = p.rot % 2 === 1, w = def.size[odd ? 2 : 0] / 2, d = def.size[odd ? 0 : 2] / 2;
    return p.x - w >= GRID.x0 && p.x + w <= GRID.x1 && p.z - d >= GRID.z0 && p.z + d <= GRID.z1 && p.y >= GRID.y0 && p.y + def.size[1] <= GRID.y1 + 0.5;
  }

  /** Material y partes visibles según color y encendido. */
  private dress(it: Item) {
    const on = it.def.id === 'fish_tank' || it.playing > 0 || (it.p.on && it.def.action === 'toggle'), old = it.matKey;
    const { key, m } = this.material(it.p.color, on);
    it.matKey = key;
    for (const mesh of it.main) mesh.material = m;
    if (old) this.release(old);
    if (it.screen) it.screen.material = on ? (it.p.id === 'tv' ? common().tv : common().pc) : common().off;
    for (const [name, o] of it.parts) if (ONLY_ON.test(name)) o.visible = on;
  }

  private shapeDoor(it: Item) {
    const { p } = it;
    it.pick = (p.on ? DOOR_OPEN : boxesOf(it.def)).map(b => { const w = newBox(); place(b, p, w.min, w.max); return w; });
    it.colliders = p.on ? [] : it.pick;
    if (p.on) it.pick.push(it.leaf![it.swingSide > 0 ? 0 : 1]);
  }

  remove(uid: number): Placed | null {
    const it = this.list.get(uid);
    if (!it) return null;
    it.root.removeFromParent();
    this.release(it.matKey);
    this.list.delete(uid);
    this.items.delete(uid);
    for (const s of this.slots) if (s.item === it) { s.item = null; s.level = 0; s.light.intensity = 0; }
    this.lightIn = 0;
    return it.p;
  }

  fits(p: Omit<Placed, 'uid'>): boolean {
    const def = FURNITURE_BY_ID.get(p.id);
    if (!def || !this.inGrid(p, def)) return false;
    const mine = boxesOf(def), rug = isRug(def), fine = def.mount !== 'floor';
    place(fullBox(def), p, this.tmpFull.min, this.tmpFull.max);
    while (this.tmp.length < mine.length) this.tmp.push(newBox());
    for (let i = 0; i < mine.length; i++) place(mine[i], p, this.tmp[i].min, this.tmp[i].max);
    for (const it of this.list.values()) {
      if (rug !== isRug(it.def)) continue;
      if (rug) { if (hitsFlat(this.tmpFull, it.full) && Math.abs(it.p.y - p.y) < 0.04) return false; continue; }
      if (fine || it.def.mount !== 'floor') {
        // Objetos pequeños o de pared: cuentan las formas reales (un oso cabe en el sofá, un cuadro sobre la cama).
        if (!hits(this.tmpFull, it.full)) continue;
        const theirs = it.leaf ? 1 : it.pick.length;
        for (let i = 0; i < mine.length; i++) for (let j = 0; j < theirs; j++) if (hits(this.tmp[i], it.leaf ? it.full : it.pick[j])) return false;
        continue;
      }
      if (hits(this.tmpFull, it.full)) return false;
      // Un mueble grande no se sube encima de otro.
      if (!def.soft && !it.def.soft && Math.abs(p.y - it.full.max.y) < 0.06 && hitsFlat(this.tmpFull, it.full)) return false;
    }
    return true;
  }

  topAt(x: number, y: number, z: number): number | null {
    let best: number | null = null;
    for (const it of this.list.values()) {
      const tops = SHAPES[it.p.id]?.tops;
      if (!tops || x < it.full.min.x || x > it.full.max.x || z < it.full.min.z || z > it.full.max.z) continue;
      for (const s of tops) {
        const h = it.p.y + s[0];
        if (h > y + 0.05 || (best !== null && h <= best)) continue;
        place([s[1], 0, s[2], s[3], 0, s[4]], it.p, this.tmpTop.min, this.tmpTop.max);
        if (x >= this.tmpTop.min.x && x <= this.tmpTop.max.x && z >= this.tmpTop.min.z && z <= this.tmpTop.max.z) best = h;
      }
    }
    return best;
  }

  /** Muebles apoyados sobre este (para moverlos o retirarlos con él). */
  onTopOf(uid: number): number[] {
    const it = this.list.get(uid), tops = it && SHAPES[it.p.id]?.tops;
    if (!it || !tops) return [];
    return [...this.list.values()].filter(o => o !== it && hitsFlat(o.full, it.full) && tops.some(s => Math.abs(it.p.y + s[0] - o.p.y) < 0.04)).map(o => o.p.uid);
  }

  raycast(origin: Vector3, dir: Vector3, max: number): { uid: number; distance: number; normal: Vector3 } | null {
    let best = max, uid = 0, axis = 0;
    for (const it of this.list.values()) for (let i = 0; i < it.pick.length; i++) {
      const b = it.pick[i];
      let t0 = 0, t1 = best, ax = -1;
      for (let a = 0; a < 3 && t0 <= t1; a++) {
        const o = origin.getComponent(a), d = dir.getComponent(a), lo = b.min.getComponent(a), hi = b.max.getComponent(a);
        if (Math.abs(d) < 1e-9) { if (o < lo || o > hi) t0 = Infinity; continue; }
        const u = (lo - o) / d, v = (hi - o) / d, n = Math.min(u, v);
        if (n > t0) { t0 = n; ax = a; }
        t1 = Math.min(t1, Math.max(u, v));
      }
      // ax<0: el origen está dentro de la caja; no cuenta (la cámara puede rozar un mueble).
      if (ax >= 0 && t0 <= t1 && t0 < best) { best = t0; uid = it.p.uid; axis = ax; }
    }
    if (!uid) return null;
    const normal = new Vector3();
    normal.setComponent(axis, dir.getComponent(axis) > 0 ? -1 : 1);
    return { uid, distance: best, normal };
  }

  toggle(uid: number): boolean {
    const it = this.list.get(uid);
    if (!it) return false;
    if (it.def.action === 'play') {
      it.playing = PLAY_TIME;
      this.dress(it);
      return true;
    }
    if (it.def.action !== 'toggle' && it.def.action !== 'door') return false;
    it.p.on = !it.p.on;
    if (it.leaf) {
      if (it.p.on) { // se abre alejándose del jugador
        const a = it.p.rot * Math.PI / 2, front = (this.player.x - it.p.x) * Math.sin(a) + (this.player.z - it.p.z) * Math.cos(a);
        it.swingSide = front > 0 ? -1 : 1;
      }
      this.shapeDoor(it);
    } else this.dress(it);
    this.lightIn = 0;
    return it.p.on;
  }

  /** Objeto propio de cada mueble, reutilizado: en el columpio conviene llamarla en cada frame para seguir el vaivén. */
  seat(uid: number): { position: Vector3; yaw: number; pose: 'sit' | 'lie' } | null {
    const it = this.list.get(uid), seats = it && SHAPES[it.p.id]?.seats;
    if (!it || !seats || (it.def.action !== 'sit' && it.def.action !== 'lie')) return null;
    const a = it.p.rot * Math.PI / 2, s = Math.sin(a), c = Math.cos(a);
    if (this.time - it.seatUsed > 0.5) { // al sentarse, el puesto más cercano
      let d = Infinity;
      seats.forEach(([x, , z], i) => {
        const e = Math.hypot(it.p.x + x * c + z * s - this.player.x, it.p.z - x * s + z * c - this.player.z);
        if (e < d - 1e-6) { d = e; it.seatIndex = i; }
      });
    }
    it.seatUsed = this.time;
    const q = seats[it.seatIndex];
    let y = q[1], z = q[2];
    if (it.def.id === 'swing') { const r = it.parts.get('seat')!.rotation.x; y = 2.1 - 1.6 * Math.cos(r); z = -1.6 * Math.sin(r); }
    const lie = it.def.action === 'lie';
    const out = it.seat ??= { position: new Vector3(), yaw: a, pose: lie ? 'lie' : 'sit' };
    out.position.set(it.p.x + q[0] * c + z * s, it.p.y + y - (lie ? 0 : 0.5), it.p.z - q[0] * s + z * c);
    return out;
  }

  createGhost(id: string, color: string): { object: Object3D; setValid(ok: boolean): void; dispose(): void } {
    const def = FURNITURE_BY_ID.get(id), object = new Group();
    const m = ghostMaterial(HEX.test(color) ? color : def?.color ?? '#ffffff');
    for (const part of templates.get(id) ?? []) {
      if (ONLY_ON.test(part.name)) continue;
      const mesh = new Mesh(part.geo, m);
      mesh.position.copy(part.pivot);
      mesh.renderOrder = 3;
      object.add(mesh);
    }
    return {
      object,
      setValid: ok => { m.emissive.set(ok ? '#45e07a' : '#ff3b4e'); },
      dispose: () => { object.removeFromParent(); m.dispose(); },
    };
  }

  collectColliders(min: Vector3, max: Vector3, out: Collider[]): void {
    for (const it of this.list.values()) {
      const f = it.full;
      if (f.max.x < min.x || f.min.x > max.x || f.max.y < min.y || f.min.y > max.y || f.max.z < min.z || f.min.z > max.z) continue;
      for (let i = 0; i < it.colliders.length; i++) {
        const b = it.colliders[i];
        if (b.max.x >= min.x && b.min.x <= max.x && b.max.y >= min.y && b.min.y <= max.y && b.max.z >= min.z && b.min.z <= max.z) out.push(b);
      }
    }
  }

  // ---------------------------------------------------------------- animación
  update(dt: number, playerPos: Vector3): void {
    dt = Math.min(dt, 0.1);
    this.time += dt;
    time.value = (time.value + dt) % 3600;
    this.player.copy(playerPos);
    for (const it of this.list.values()) this.animate(it, dt, false);
    this.updateLights(dt);
  }

  private animate(it: Item, dt: number, force: boolean) {
    if (it.parts.size === 0) return;
    const { p, parts } = it, t = this.time + it.phase, goal = p.on ? 1 : 0;
    const swinging = it.def.action === 'door' || p.id === 'wardrobe' || p.id === 'fridge' || p.id === 'toy_box';
    if (swinging) {
      if (it.open === goal && !force) return;
      it.open = force ? goal : damp(it.open, goal, 7, dt);
      const o = it.open;
      if (p.id === 'door') turn(parts.get('leaf'), 1, -it.swingSide * o * 1.62);
      else if (p.id === 'wardrobe') { turn(parts.get('doorL'), 1, -o * 1.9); turn(parts.get('doorR'), 1, o * 1.9); }
      else if (p.id === 'fridge') { turn(parts.get('doorB'), 1, -o * 1.95); turn(parts.get('doorT'), 1, -Math.max(0, o * 1.35 - 0.35) * 1.95); }
      else turn(parts.get('lid'), 0, -o * 1.75);
      return;
    }
    const near = this.player.distanceToSquared(it.root.position) < 40 * 40;
    if (!near && !force) return;
    switch (p.id) {
      case 'fireplace': {
        if (!p.on) break;
        const f = parts.get('fire')!;
        f.scale.set(1 + Math.sin(t * 9) * 0.05, 1 + Math.sin(t * 13) * 0.09 + Math.sin(t * 29) * 0.06, 1 + Math.sin(t * 11) * 0.05);
        f.rotation.z = Math.sin(t * 7) * 0.04;
        f.updateMatrix();
        break;
      }
      case 'clock': {
        const s = Math.floor(Date.now() / 1000);
        if (it.second === s) break;
        it.second = s;
        const d = new Date(s * 1000), min = d.getMinutes() + d.getSeconds() / 60;
        turn(parts.get('minute'), 2, -min / 60 * Math.PI * 2);
        turn(parts.get('hour'), 2, -(d.getHours() % 12 + min / 60) / 12 * Math.PI * 2);
        break;
      }
      case 'fish_tank': {
        for (let i = 0; i < 3; i++) {
          const f = parts.get(FISH[i])!, w = 0.5 + i * 0.13, a = t * w * (i === 1 ? -1 : 1) + i * 2.1;
          const vx = -Math.sin(a) * (i === 1 ? -1 : 1), vz = Math.cos(a) * (i === 1 ? -1 : 1);
          f.position.set(Math.cos(a) * 0.33, [0.5, 0.6, 0.37][i] + Math.sin(t * 1.3 + i) * 0.025, 0.045 + Math.sin(a) * 0.085);
          f.rotation.y = Math.atan2(-vz * 0.26, vx) + Math.sin(t * 9 + i) * 0.12;
          f.updateMatrix();
        }
        const b = parts.get('bubbles')!;
        b.position.y = 0.2 + (t * 0.13) % 0.135;
        b.position.x = 0.36 + Math.sin(t * 3) * 0.008;
        b.updateMatrix();
        break;
      }
      case 'piano': {
        if (it.playing <= 0) break;
        it.playing -= dt;
        if (it.playing <= 0) { this.dress(it); break; }
        const k = PLAY_TIME - it.playing;
        for (let i = 0; i < 3; i++) {
          const n = parts.get(NOTES[i])!, u = (k * 0.85 + i / 3) % 1, s = Math.sin(u * Math.PI) * 1.3;
          n.position.set(-0.42 + i * 0.42 + Math.sin(k * 4 + i * 2) * 0.07, 0.85 + u * 0.95, 0.1 + u * 0.12);
          n.scale.setScalar(Math.max(0.01, s));
          n.rotation.z = Math.sin(k * 5 + i) * 0.25;
          n.updateMatrix();
        }
        break;
      }
      case 'crystal_ball': turn(parts.get('orbit'), 1, t * (p.on ? 1.4 : 0.15)); break;
      case 'swing': {
        const used = this.time - it.seatUsed < 0.25 && it.seatUsed > 0;
        it.amp = damp(it.amp, used ? 0.42 : 0.035, used ? 0.7 : 1.1, dt);
        turn(parts.get('seat'), 0, Math.sin(t * 2.4) * it.amp);
        break;
      }
    }
  }

  private updateLights(dt: number) {
    if ((this.lightIn -= dt) <= 0) {
      this.lightIn = 0.3;
      const { near, nearD } = this;
      near.fill(null); nearD.fill(Infinity);
      for (const it of this.list.values()) {
        if (!it.p.on || !SHAPES[it.p.id]?.light) continue;
        let d = this.player.distanceToSquared(it.root.position), cur: Item | null = it;
        if (d > 45 * 45) continue;
        for (let i = 0; i < LIGHTS && cur; i++) if (d < nearD[i]) {
          const o: Item | null = near[i], od = nearD[i];
          near[i] = cur; nearD[i] = d; cur = o; d = od;
        }
      }
    }
    for (const s of this.slots) {
      const wanted = s.item !== null && this.near.includes(s.item) && s.item.p.on;
      if (!wanted && s.level <= 0.01) {
        s.item = null;
        for (const it of this.near) if (it && it.p.on && !this.slots.some(o => o.item === it)) { this.assign(s, it); break; }
      }
      s.level = damp(s.level, wanted ? 1 : 0, 12, dt);
      if (!s.item) { s.light.intensity = 0; continue; }
      const L = SHAPES[s.item.p.id].light!, t = this.time;
      const wob = s.item.p.id === 'fireplace' ? 1 + Math.sin(t * 11) * 0.1 + Math.sin(t * 27) * 0.08 : s.item.p.id === 'tv' ? 0.85 + 0.15 * Math.sin(t * 5) : 1;
      s.light.intensity = L[3] * s.level * wob;
    }
  }
  private assign(s: Slot, it: Item) {
    const L = SHAPES[it.p.id].light!, a = it.p.rot * Math.PI / 2;
    s.item = it;
    s.light.color.set(L[2]);
    s.light.distance = L[4];
    s.light.position.set(it.p.x + L[1] * Math.sin(a), it.p.y + L[0], it.p.z + L[1] * Math.cos(a));
  }

  // ---------------------------------------------------------------- guardado
  /** Cada mueble: [id, x, y, z, rot, color, encendido]. */
  serialize(): unknown[] {
    const r = (v: number) => Math.round(v * 1000) / 1000;
    return [...this.items.values()].map(p => [p.id, r(p.x), r(p.y), r(p.z), p.rot, p.color, p.on ? 1 : 0]);
  }

  load(data: unknown): void {
    for (const uid of [...this.items.keys()]) this.remove(uid);
    if (!Array.isArray(data)) return;
    for (const e of data) {
      if (this.items.size >= MAX_FURNITURE) break;
      if (!Array.isArray(e)) continue;
      const [id, x, y, z, rot, color, on] = e as unknown[];
      if (typeof id !== 'string' || !finite(x) || !finite(y) || !finite(z)) continue;
      this.add({ id, x, y, z, rot: rot as Rot, color: typeof color === 'string' ? color : '', on: on === 1 || on === true });
    }
  }

  dispose(): void {
    for (const uid of [...this.items.keys()]) this.remove(uid);
    for (const s of this.slots) s.light.dispose();
    this.object.removeFromParent();
  }
}

const FISH = ['fish1', 'fish2', 'fish3'], NOTES = ['note1', 'note2', 'note3'];
const hitsFlat = (a: Collider, b: Collider) => a.min.x < b.max.x - E && a.max.x > b.min.x + E && a.min.z < b.max.z - E && a.max.z > b.min.z + E;
function turn(o: Object3D | undefined, axis: 0 | 1 | 2, a: number) {
  if (!o) return;
  o.rotation.set(axis === 0 ? a : 0, axis === 1 ? a : 0, axis === 2 ? a : 0);
  o.updateMatrix();
}
