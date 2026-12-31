import { BackSide, Color, DataTexture, LinearFilter, Mesh, PlaneGeometry, RedFormat, ShaderMaterial, SphereGeometry, Vector3 } from 'three';
import { SIZE_X, SIZE_Z, WATER, X0, Z0, groundY } from './layout';

export const HORIZON = '#d6f1ff';

export function buildSky(sun: Vector3) {
  const mat = new ShaderMaterial({
    side: BackSide, depthWrite: false, toneMapped: false,
    uniforms: { sun: { value: sun }, hor: { value: new Color(HORIZON) }, mid: { value: new Color('#7cc9ff') }, zen: { value: new Color('#2f86f0') } },
    vertexShader: 'varying vec3 d;void main(){d=position;vec4 p=projectionMatrix*vec4(mat3(viewMatrix)*position,1.);gl_Position=p.xyww;}',
    fragmentShader: `varying vec3 d;uniform vec3 sun,hor,mid,zen;
      vec3 hue(float t){return clamp(abs(mod(t*5.+vec3(0.,4.,2.),6.)-3.)-1.,0.,1.);}
      void main(){vec3 n=normalize(d);float h=max(n.y,0.);
        vec3 c=mix(hor,mid,smoothstep(0.,.28,h));c=mix(c,zen,smoothstep(.2,.95,h));
        float s=max(dot(n,sun),0.);c+=vec3(1.,.9,.65)*(pow(s,900.)*2.+pow(s,30.)*.22);
        // Arcoíris opuesto al sol
        float a=degrees(acos(clamp(dot(n,normalize(vec3(-sun.x*.6,-.12,-sun.z))),-1.,1.)));
        float r=(a-37.)/7.;if(r>0.&&r<1.)c=mix(c,hue(1.-r)*.85+.15,.34*smoothstep(0.,.2,r)*smoothstep(1.,.8,r)*smoothstep(.0,.12,n.y));
        gl_FragColor=vec4(c,1.);
        #include <colorspace_fragment>
      }`,
  });
  const m = new Mesh(new SphereGeometry(1, 32, 20), mat);
  m.frustumCulled = false;
  m.renderOrder = -10;
  m.name = 'cielo';
  return m;
}

/** Distancia (m) al borde de tierra emergida: da color de bajío y espuma. */
function shoreTexture() {
  const step = 0.5, SX = SIZE_X / step, SZ = SIZE_Z / step, MAX = 14, d = new Float32Array(SX * SZ);
  for (let j = 0; j < SZ; j++) for (let i = 0; i < SX; i++) d[j * SX + i] = groundY(X0 + (i + 0.5) * step, Z0 + (j + 0.5) * step) > WATER ? 0 : MAX;
  const relax = (k: number, i: number, j: number, a: number, b: number) => {
    const x = i + a, y = j + b;
    if (x >= 0 && y >= 0 && x < SX && y < SZ) d[k] = Math.min(d[k], d[y * SX + x] + step * Math.hypot(a, b));
  };
  for (let j = 0; j < SZ; j++) for (let i = 0; i < SX; i++) for (const [a, b] of [[-1, 0], [0, -1], [-1, -1], [1, -1]]) relax(j * SX + i, i, j, a, b);
  for (let j = SZ - 1; j >= 0; j--) for (let i = SX - 1; i >= 0; i--) for (const [a, b] of [[1, 0], [0, 1], [1, 1], [-1, 1]]) relax(j * SX + i, i, j, a, b);
  const t = new DataTexture(Uint8Array.from(d, v => Math.round((v / MAX) * 255)), SX, SZ, RedFormat);
  t.minFilter = t.magFilter = LinearFilter;
  t.needsUpdate = true;
  return t;
}

export function buildWater(time: { value: number }, sun: Vector3) {
  const mat = new ShaderMaterial({
    transparent: true, depthWrite: false, toneMapped: false,
    uniforms: { t: time, sun: { value: sun }, shore: { value: shoreTexture() }, hor: { value: new Color(HORIZON) }, c0: { value: new Color('#7df0dc') }, c1: { value: new Color('#2fc3e6') }, c2: { value: new Color('#2a8fe6') } },
    vertexShader: 'varying vec3 w;void main(){vec4 p=modelMatrix*vec4(position,1.);w=p.xyz;gl_Position=projectionMatrix*viewMatrix*p;}',
    fragmentShader: `varying vec3 w;uniform float t;uniform sampler2D shore;uniform vec3 sun,hor,c0,c1,c2;
      float wave(vec2 p){return sin(p.x*1.1+t*.9+sin(p.y*.7+t*.5)*1.3)*sin(p.y*1.3-t*.7+sin(p.x*.6-t*.4)*1.2);}
      void main(){vec2 uv=(w.xz-vec2(${X0.toFixed(1)},${Z0.toFixed(1)}))/vec2(${SIZE_X.toFixed(1)},${SIZE_Z.toFixed(1)});
        vec2 e=min(uv,1.-uv);float inside=smoothstep(0.,.03,min(e.x,e.y));
        float d=mix(14.,texture2D(shore,clamp(uv,0.,1.)).r*14.,inside);
        vec3 V=cameraPosition-w;float dist=length(V);V/=dist;
        float near=1.-smoothstep(25.,110.,dist);
        vec3 c=mix(c0,c1,smoothstep(0.,5.,d));c=mix(c,c2,smoothstep(4.,14.,d));
        float a=wave(w.xz*.75),b=wave(w.zx*1.7+9.);
        c+=near*(smoothstep(.62,.95,a*.6+b*.5)*.28+(a+b)*.018);
        vec3 n=normalize(vec3(a*.05+b*.05,1.,b*.05-a*.04));
        c+=vec3(1.,.95,.8)*pow(max(dot(reflect(-V,n),sun),0.),240.)*.9*near;
        c=mix(c,mix(hor,vec3(.45,.75,1.),.5),pow(1.-max(V.y,0.),5.)*.6);
        float edge=d+a*.12;float foam=1.-smoothstep(.28,.42,edge);
        float ring=fract(d*.42-t*.16);foam=max(foam,smoothstep(.86,.95,ring+b*.05)*(1.-smoothstep(.96,1.,ring))*(1.-smoothstep(1.,4.2,d))*.75);
        foam*=1.-smoothstep(60.,140.,dist)*.6;
        c=mix(c,vec3(1.),foam);
        c=mix(c,hor,smoothstep(90.,430.,dist));
        gl_FragColor=vec4(c,max(foam,mix(.62,.93,smoothstep(0.,7.,d))));
        #include <colorspace_fragment>
      }`,
  });
  const m = new Mesh(new PlaneGeometry(1100, 1100).rotateX(-Math.PI / 2), mat);
  m.position.y = WATER;
  m.name = 'mar';
  return m;
}
