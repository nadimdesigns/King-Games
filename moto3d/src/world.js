import * as THREE from 'three';
import { mergeGeometries as mg } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
const mergeGeometries = (parts) => mg(parts.map((g) => { const n = g.index ? g.toNonIndexed() : g; n.deleteAttribute('uv'); return n; }));
import { patchBend, bendDepth } from './bend.js';
import { clamp, lerp, smooth, hash, rng, ROAD_HALF } from './util.js';

// ---------------------------------------------------------------------------------------------------------- themes
const C = (h) => new THREE.Color(h);
const THEMES = [
  { name: 'meadow', top: C('#3b7fdc'), hor: C('#cfe5f6'), fog: C('#cde2f0'), grass: C('#74b84a'), tree: C('#7fc050'), sun: C('#fff0d2'), sunI: 3.2, sunEl: 0.34, hemiSky: C('#a8cdf5'), hemiGnd: C('#7a9a58'), rock: C('#8c8f94'), exposure: 1.0 },
  { name: 'desert', top: C('#3573be'), hor: C('#f6dcae'), fog: C('#efd5a8'), grass: C('#cfa65e'), tree: C('#b9a74b'), sun: C('#ffd9a0'), sunI: 3.6, sunEl: 0.42, hemiSky: C('#f0d6a8'), hemiGnd: C('#a8773c'), rock: C('#b98a55'), exposure: 1.05 },
  { name: 'snow', top: C('#6f9fd8'), hor: C('#e8f0f8'), fog: C('#e1eaf3'), grass: C('#eef3f8'), tree: C('#a9cfa0'), sun: C('#ffffff'), sunI: 2.8, sunEl: 0.3, hemiSky: C('#cfe0f5'), hemiGnd: C('#9aa8b8'), rock: C('#9aa3ad'), exposure: 1.0 },
  { name: 'sunset', top: C('#2c3a86'), hor: C('#ffb27a'), fog: C('#f0ad88'), grass: C('#6a8c48'), tree: C('#68964a'), sun: C('#ff9d58'), sunI: 3.0, sunEl: 0.12, hemiSky: C('#8f88c8'), hemiGnd: C('#4a4636'), rock: C('#7b6f6a'), exposure: 1.1 },
];
export const THEME_LEN = 650;
const cur = { top: new THREE.Color(), hor: new THREE.Color(), fog: new THREE.Color(), grass: new THREE.Color(), tree: new THREE.Color(), sun: new THREE.Color(), hemiSky: new THREE.Color(), hemiGnd: new THREE.Color(), rock: new THREE.Color(), sunI: 3, sunEl: 0.3, exposure: 1, idx: 0, next: 1, k: 0 };
export function themeAt(D) {
  const n = D / THEME_LEN;
  const i = Math.floor(n) % THEMES.length;
  const f = n - Math.floor(n);
  const k = f > 0.86 ? smooth((f - 0.86) / 0.14) : 0; // blend over the last 14%
  const a = THEMES[i], b = THEMES[(i + 1) % THEMES.length];
  for (const key of ['top', 'hor', 'fog', 'grass', 'tree', 'sun', 'hemiSky', 'hemiGnd', 'rock']) cur[key].copy(a[key]).lerp(b[key], k);
  cur.sunI = lerp(a.sunI, b.sunI, k); cur.sunEl = lerp(a.sunEl, b.sunEl, k); cur.exposure = lerp(a.exposure, b.exposure, k);
  cur.idx = i; cur.next = (i + 1) % THEMES.length; cur.k = k;
  return cur;
}
export const themeIndexAt = (s) => ((Math.floor(s / THEME_LEN) % THEMES.length) + THEMES.length) % THEMES.length;

// ---------------------------------------------------------------------------------------------------------- textures
function canvasTex(w, h, draw, { repeat = false, aniso = 8 } = {}) {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  draw(c.getContext('2d'), w, h);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = aniso;
  if (repeat) t.wrapS = t.wrapT = THREE.RepeatWrapping;
  return t;
}

function asphaltTexture() {
  return canvasTex(512, 512, (g, w, h) => {
    g.fillStyle = '#3a3d44'; g.fillRect(0, 0, w, h);
    const r = rng(7);
    for (let i = 0; i < 16000; i++) {
      const v = 40 + r() * 70;
      g.fillStyle = `rgba(${v},${v},${v + 4},${0.06 + r() * 0.2})`;
      g.fillRect(r() * w, r() * h, 1 + r() * 2, 1 + r() * 2);
    }
    const px = (x) => ((x + ROAD_HALF) / (2 * ROAD_HALF)) * w;
    // worn tracks in each lane
    for (const c of [-3.6, 0, 3.6]) for (const o of [-0.85, 0.85]) {
      const x0 = px(c + o - 0.4), x1 = px(c + o + 0.4);
      const gr = g.createLinearGradient(x0, 0, x1, 0);
      gr.addColorStop(0, 'rgba(0,0,0,0)'); gr.addColorStop(0.5, 'rgba(0,0,0,.26)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
      g.fillStyle = gr; g.fillRect(x0, 0, x1 - x0, h);
    }
    // oil stains and patches
    for (let i = 0; i < 6; i++) {
      g.fillStyle = `rgba(0,0,0,${0.07 + r() * 0.08})`;
      g.beginPath(); g.ellipse(r() * w, r() * h, 6 + r() * 16, 14 + r() * 38, 0, 0, 7); g.fill();
    }
    // cracks
    g.strokeStyle = 'rgba(15,15,18,.5)'; g.lineWidth = 1;
    for (let i = 0; i < 8; i++) {
      let x = r() * w, y = r() * h; g.beginPath(); g.moveTo(x, y);
      for (let k = 0; k < 5; k++) { x += (r() - 0.5) * 30; y += 8 + r() * 24; g.lineTo(x, y); }
      g.stroke();
    }
    // markings: dashed lane lines (3 m dash in a 12 m tile), solid edge lines
    const dash = (x, wm) => { g.fillStyle = 'rgba(240,240,236,.92)'; g.fillRect(px(x - wm / 2), 0, px(x + wm / 2) - px(x - wm / 2), (3 / 12) * h); };
    dash(-1.8, 0.16); dash(1.8, 0.16);
    g.fillStyle = 'rgba(244,244,240,.9)'; g.fillRect(px(5.45), 0, px(5.62) - px(5.45), h);
    g.fillStyle = 'rgba(232,178,36,.92)'; g.fillRect(px(-5.62), 0, px(-5.45) - px(-5.62), h);
    // wear on the paint
    for (let i = 0; i < 1200; i++) {
      g.fillStyle = `rgba(58,61,68,${0.25 + r() * 0.4})`;
      g.fillRect(r() * w, r() * h, 1 + r() * 3, 1 + r() * 3);
    }
  }, { repeat: false });
}

function noiseTexture(size, base, spread, seed) {
  return canvasTex(size, size, (g, w, h) => {
    const r = rng(seed);
    g.fillStyle = `rgb(${base},${base},${base})`; g.fillRect(0, 0, w, h);
    for (let i = 0; i < 9000; i++) {
      const v = base + (r() - 0.5) * spread;
      g.fillStyle = `rgba(${v},${v},${v},${0.2 + r() * 0.5})`;
      g.fillRect(r() * w, r() * h, 1 + r() * 3, 1 + r() * 3);
    }
    for (let i = 0; i < 60; i++) {
      const v = base + (r() - 0.5) * spread * 1.2;
      g.fillStyle = `rgba(${v},${v},${v},.10)`;
      g.beginPath(); g.arc(r() * w, r() * h, 8 + r() * 24, 0, 7); g.fill();
    }
  }, { repeat: true });
}

function glowTexture(inner = 'rgba(255,255,255,1)', outer = 'rgba(255,255,255,0)') {
  return canvasTex(128, 128, (g) => {
    const gr = g.createRadialGradient(64, 64, 0, 64, 64, 64);
    gr.addColorStop(0, inner); gr.addColorStop(1, outer);
    g.fillStyle = gr; g.fillRect(0, 0, 128, 128);
  }, { aniso: 1 });
}

function cloudTexture(seed) {
  return canvasTex(256, 128, (g, w, h) => {
    const r = rng(seed);
    for (let i = 0; i < 26; i++) {
      const x = w * (0.18 + r() * 0.64), y = h * (0.42 + r() * 0.22), rad = 14 + r() * 30;
      const gr = g.createRadialGradient(x, y - rad * 0.2, 1, x, y, rad);
      gr.addColorStop(0, 'rgba(255,255,255,.9)'); gr.addColorStop(0.6, 'rgba(250,252,255,.5)'); gr.addColorStop(1, 'rgba(240,245,255,0)');
      g.fillStyle = gr; g.beginPath(); g.arc(x, y, rad, 0, 7); g.fill();
    }
    const sh = g.createLinearGradient(0, h * 0.4, 0, h * 0.8);
    sh.addColorStop(0, 'rgba(120,140,180,0)'); sh.addColorStop(1, 'rgba(120,140,180,.35)');
    g.globalCompositeOperation = 'source-atop'; g.fillStyle = sh; g.fillRect(0, 0, w, h);
  }, { aniso: 1 });
}

function billboardTexture() {
  return canvasTex(512, 170, (g, w, h) => {
    const gr = g.createLinearGradient(0, 0, w, h);
    gr.addColorStop(0, '#0e2a6a'); gr.addColorStop(1, '#6a1fb0');
    g.fillStyle = gr; g.fillRect(0, 0, w, h);
    g.strokeStyle = '#ffd25a'; g.lineWidth = 8; g.strokeRect(6, 6, w - 12, h - 12);
    g.fillStyle = '#ffd25a'; g.font = '900 78px Roboto, Arial, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillText('OLIMPIN', w / 2, h * 0.42);
    g.fillStyle = '#fff'; g.font = '700 30px Roboto, Arial, sans-serif'; g.fillText('PLAY  •  RACE  •  WIN', w / 2, h * 0.78);
  }, { aniso: 4 });
}

function signTexture(txt) {
  return canvasTex(512, 128, (g, w, h) => {
    g.fillStyle = '#0c6b3a'; g.fillRect(0, 0, w, h);
    g.strokeStyle = '#fff'; g.lineWidth = 6; g.strokeRect(5, 5, w - 10, h - 10);
    g.fillStyle = '#fff'; g.font = '800 54px Roboto, Arial, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillText(txt, w / 2, h / 2 + 3);
  }, { aniso: 4 });
}

// ---------------------------------------------------------------------------------------------------------- geometry helpers
function paintVerts(geo, fn) {
  const p = geo.attributes.position, col = new Float32Array(p.count * 3);
  for (let i = 0; i < p.count; i++) {
    const c = fn(p.getX(i), p.getY(i), p.getZ(i), i);
    col[i * 3] = c[0]; col[i * 3 + 1] = c[1]; col[i * 3 + 2] = c[2];
  }
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  return geo;
}
function wobble(geo, amp, seed) {
  const p = geo.attributes.position;
  const map = new Map();
  for (let i = 0; i < p.count; i++) {
    const key = `${p.getX(i).toFixed(3)},${p.getY(i).toFixed(3)},${p.getZ(i).toFixed(3)}`;
    let o = map.get(key);
    if (!o) { o = [hash(i + seed, 1) - 0.5, hash(i + seed, 2) - 0.5, hash(i + seed, 3) - 0.5]; map.set(key, o); }
    p.setXYZ(i, p.getX(i) * (1 + o[0] * amp), p.getY(i) * (1 + o[1] * amp * 0.6), p.getZ(i) * (1 + o[2] * amp));
  }
  geo.computeVertexNormals();
  return geo;
}
const tint = (c, k) => [c[0] * k, c[1] * k, c[2] * k];

function treeGeometry() {
  const trunk = new THREE.CylinderGeometry(0.2, 0.32, 2.8, 7).translate(0, 1.4, 0);
  paintVerts(trunk, () => [0.33, 0.22, 0.13]);
  const blobs = [[0, 4.0, 0, 2.1], [1.1, 3.3, 0.4, 1.4], [-1.0, 3.5, -0.3, 1.5], [0.2, 5.0, -0.2, 1.3]].map(([x, y, z, r], i) => {
    const g = wobble(new THREE.IcosahedronGeometry(r, 2), 0.28, i * 11).translate(x, y, z);
    return paintVerts(g, (px, py) => tint([0.95, 1, 0.9], 0.55 + clamp((py - 2.4) / 3.4, 0, 1) * 0.6));
  });
  return mergeGeometries([trunk, ...blobs]);
}
function pineGeometry() {
  const parts = [paintVerts(new THREE.CylinderGeometry(0.16, 0.26, 1.6, 6).translate(0, 0.8, 0), () => [0.3, 0.2, 0.12])];
  const levels = [[1.2, 2.0, 1.9], [2.6, 1.7, 1.7], [3.9, 1.35, 1.5], [5.0, 0.95, 1.3]];
  levels.forEach(([y, r, h], i) => parts.push(paintVerts(wobble(new THREE.ConeGeometry(r, h, 9, 1), 0.12, i * 5).translate(0, y + h / 2 - 0.2, 0), (px, py) => tint([0.7, 1, 0.8], 0.5 + clamp((py - 1) / 5, 0, 1) * 0.5))));
  return mergeGeometries(parts);
}
function bushGeometry() {
  return paintVerts(wobble(new THREE.IcosahedronGeometry(0.9, 2), 0.35, 3).translate(0, 0.55, 0).scale(1.2, 0.8, 1.1), (x, y) => tint([0.9, 1, 0.85], 0.55 + clamp(y / 1.2, 0, 1) * 0.55));
}
function rockGeometry() {
  return paintVerts(wobble(new THREE.DodecahedronGeometry(1.1, 1), 0.5, 9).translate(0, 0.5, 0).scale(1.3, 0.85, 1.0), (x, y) => tint([1, 1, 1], 0.6 + clamp(y / 1.4, 0, 1) * 0.5));
}
function poleGeometry() {
  const parts = [
    new THREE.CylinderGeometry(0.1, 0.14, 8, 8).translate(0, 4, 0),
    new THREE.BoxGeometry(2.2, 0.12, 0.12).translate(0, 7.4, 0),
    new THREE.BoxGeometry(1.4, 0.1, 0.1).translate(0, 6.7, 0),
  ];
  for (const x of [-1, -0.45, 0.45, 1]) parts.push(new THREE.CylinderGeometry(0.05, 0.05, 0.3, 6).translate(x, 7.58, 0));
  return paintVerts(mergeGeometries(parts), () => [0.42, 0.34, 0.26]);
}

// ---------------------------------------------------------------------------------------------------------- the world
export class World {
  constructor(renderer, scene, quality) {
    this.scene = scene;
    this.root = new THREE.Group();
    scene.add(this.root);
    this.depth = bendDepth();
    this.quality = quality;
    this.theme = themeAt(0);

    // ---- sky dome (not bent)
    this.skyU = { top: { value: new THREE.Color() }, hor: { value: new THREE.Color() }, sunDir: { value: new THREE.Vector3(-0.35, 0.3, -0.89).normalize() }, sunCol: { value: new THREE.Color() } };
    const sky = new THREE.Mesh(new THREE.SphereGeometry(600, 32, 16), new THREE.ShaderMaterial({
      side: THREE.BackSide, depthWrite: false, fog: false,
      uniforms: this.skyU,
      vertexShader: 'varying vec3 vD; void main(){ vD = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }',
      fragmentShader: `
        uniform vec3 top, hor, sunDir, sunCol; varying vec3 vD;
        void main(){
          vec3 d = normalize(vD);
          float h = clamp(d.y, -0.05, 1.0);
          vec3 c = mix(hor, top, pow(max(h, 0.0), 0.55));
          c = mix(c, hor * 0.92, smoothstep(0.0, -0.05, d.y));
          float s = max(dot(d, sunDir), 0.0);
          c += sunCol * (pow(s, 6.0) * 0.28 + pow(s, 60.0) * 0.8 + smoothstep(0.9993, 0.9998, s) * 9.0);
          gl_FragColor = vec4(c, 1.0);
        }`,
    }));
    sky.renderOrder = -10; sky.frustumCulled = false;
    this.sky = sky; scene.add(sky);

    // ---- clouds
    this.clouds = [];
    for (let i = 0; i < 9; i++) {
      const m = new THREE.Sprite(new THREE.SpriteMaterial({ map: cloudTexture(i + 3), transparent: true, depthWrite: false, fog: false, opacity: 0.92 }));
      const a = (hash(i, 1) - 0.5) * 2.2;
      m.position.set(Math.sin(a) * 420, 70 + hash(i, 2) * 110, -Math.cos(a) * 420);
      m.scale.set(180 + hash(i, 3) * 170, 90 + hash(i, 3) * 80, 1);
      m.renderOrder = -9;
      scene.add(m); this.clouds.push(m);
    }

    // ---- mountains (two hazy layers, not bent)
    this.mount = [];
    for (let layer = 0; layer < 2; layer++) {
      const mat = new THREE.MeshBasicMaterial({ fog: false, vertexColors: true });
      mat.userData.haze = layer === 0 ? 0.5 : 0.72;
      for (let i = 0; i < 8; i++) {
        const r = 70 + hash(i, layer) * 110, h = 55 + hash(i, layer + 5) * 100;
        const g = wobble(new THREE.ConeGeometry(r, h, 6 + (i % 3), 3), 0.3, i + layer * 20);
        paintVerts(g, (x, y) => (y > h * 0.18 ? [0.94, 0.96, 1.0] : [0.55, 0.6, 0.66]).map((v, j) => v * (0.82 + hash(Math.round(x * 3 + y), j) * 0.18)));
        const m = new THREE.Mesh(g, mat);
        m.position.set(-520 + (i / 7) * 1040 + (hash(i, layer + 9) - 0.5) * 120, h / 2 - 8, -(layer === 0 ? 440 : 520));
        m.frustumCulled = false;
        scene.add(m); this.mount.push(m);
      }
    }

    // ---- lights
    this.hemi = new THREE.HemisphereLight(0xffffff, 0x445533, 0.7);
    scene.add(this.hemi);
    this.sun = new THREE.DirectionalLight(0xffffff, 3);
    this.sunTarget = new THREE.Object3D();
    scene.add(this.sun, this.sunTarget);
    this.sun.target = this.sunTarget;
    this.sun.castShadow = quality >= 2;
    const sc = this.sun.shadow.camera;
    sc.left = -22; sc.right = 22; sc.top = 40; sc.bottom = -12; sc.near = 1; sc.far = 160;
    this.sun.shadow.mapSize.set(1024, 1024);
    this.sun.shadow.bias = -0.0006; this.sun.shadow.normalBias = 0.03;

    // ---- road, ground, shoulders
    const asphalt = asphaltTexture();
    asphalt.wrapT = THREE.RepeatWrapping; asphalt.repeat.set(1, 340 / 12);
    this.asphalt = asphalt;
    const roadGeo = new THREE.PlaneGeometry(2 * ROAD_HALF, 340, 1, 170).rotateX(-Math.PI / 2).translate(0, 0, -150);
    this.road = new THREE.Mesh(roadGeo, patchBend(new THREE.MeshStandardMaterial({ map: asphalt, roughness: 0.62, metalness: 0.0, envMapIntensity: 0.9 })));
    this.road.receiveShadow = true; this.road.frustumCulled = false; this.root.add(this.road);

    const grassTex = noiseTexture(256, 190, 90, 11);
    grassTex.repeat.set(60, 24); this.grassTex = grassTex;
    this.groundMat = patchBend(new THREE.MeshStandardMaterial({ map: grassTex, color: 0x5aa33f, roughness: 1, metalness: 0 }));
    const ground = new THREE.Mesh(new THREE.PlaneGeometry(1000, 340, 1, 170).rotateX(-Math.PI / 2).translate(0, -0.04, -150), this.groundMat);
    ground.receiveShadow = true; ground.frustumCulled = false; this.root.add(ground);
    this.ground = ground;

    const gravelTex = noiseTexture(128, 150, 70, 21);
    gravelTex.repeat.set(1, 30);
    const gravel = patchBend(new THREE.MeshStandardMaterial({ map: gravelTex, color: 0x9a9388, roughness: 1 }));
    for (const sd of [-1, 1]) {
      const m = new THREE.Mesh(new THREE.PlaneGeometry(2.4, 340, 1, 170).rotateX(-Math.PI / 2).translate(sd * (ROAD_HALF + 1.2), -0.01, -150), gravel);
      m.receiveShadow = true; m.frustumCulled = false; this.root.add(m);
    }

    // ---- guard rails: one long galvanised beam per side, posts instanced
    const railMat = patchBend(new THREE.MeshStandardMaterial({ color: 0xc9ced6, roughness: 0.32, metalness: 0.85, envMapIntensity: 1.2 }));
    railMat.userData.key = 'rail';
    for (const sd of [-1, 1]) {
      const geo = new THREE.BoxGeometry(0.1, 0.34, 340, 1, 1, 170).translate(sd * 6.85, 0.62, -150);
      const m = new THREE.Mesh(geo, railMat); m.frustumCulled = false; m.castShadow = true; m.customDepthMaterial = this.depth; this.root.add(m);
      const lip = new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.06, 340, 1, 1, 170).translate(sd * 6.85, 0.8, -150), railMat); lip.frustumCulled = false; this.root.add(lip);
    }
    this.POST_N = 140;
    const postMat = patchBend(new THREE.MeshStandardMaterial({ color: 0x8d949c, roughness: 0.5, metalness: 0.6 }));
    postMat.userData.key = 'post';
    this.posts = new THREE.InstancedMesh(new THREE.BoxGeometry(0.1, 0.8, 0.1).translate(0, 0.4, 0), postMat, this.POST_N * 2);
    this.posts.frustumCulled = false; this.posts.castShadow = true; this.posts.customDepthMaterial = this.depth; this.root.add(this.posts);
    const delMat = patchBend(new THREE.MeshStandardMaterial({ color: 0xff8a1f, emissive: 0xff7a10, emissiveIntensity: 1.2, roughness: 0.4 }));
    delMat.userData.key = 'del';
    this.del = new THREE.InstancedMesh(new THREE.BoxGeometry(0.12, 0.16, 0.04).translate(0, 0.72, 0.06), delMat, 40 * 2);
    this.del.frustumCulled = false; this.root.add(this.del);

    // ---- props
    const propMat = patchBend(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.9, metalness: 0 }));
    propMat.userData.key = 'prop';
    const mk = (geo, n) => {
      const m = new THREE.InstancedMesh(geo, propMat, n);
      m.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(n * 3), 3);
      m.frustumCulled = false; m.castShadow = true; m.receiveShadow = false; m.customDepthMaterial = this.depth;
      this.root.add(m); return m;
    };
    this.trees = mk(treeGeometry(), 70);
    this.pines = mk(pineGeometry(), 70);
    this.bushes = mk(bushGeometry(), 70);
    this.rocks = mk(rockGeometry(), 50);
    this.poles = mk(poleGeometry(), 12);
    this.dummy = new THREE.Object3D();
    this.tmpC = new THREE.Color();

    // ---- billboards and overhead signs (pooled)
    const bt = billboardTexture();
    const frameMat = patchBend(new THREE.MeshStandardMaterial({ color: 0x30343c, roughness: 0.6, metalness: 0.5 })); frameMat.userData.key = 'frame';
    this.boards = [];
    for (let i = 0; i < 3; i++) {
      const g = new THREE.Group();
      for (const x of [-3.6, 3.6]) g.add(new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.16, 7, 8).translate(x, 3.5, 0), frameMat));
      const face = new THREE.Mesh(new THREE.PlaneGeometry(9.6, 3.2), patchBend(new THREE.MeshStandardMaterial({ map: bt, roughness: 0.5, emissive: 0xffffff, emissiveMap: bt, emissiveIntensity: 0.35 })));
      face.material.userData.key = 'bb'; face.position.set(0, 6.4, 0.05);
      g.add(face);
      g.add(new THREE.Mesh(new THREE.BoxGeometry(9.9, 3.5, 0.14).translate(0, 6.4, -0.05), frameMat));
      g.visible = false; g.traverse((o) => { o.frustumCulled = false; }); this.root.add(g); this.boards.push(g);
    }
    this.gantries = [];
    for (let i = 0; i < 2; i++) {
      const g = new THREE.Group();
      for (const x of [-7.6, 7.6]) g.add(new THREE.Mesh(new THREE.BoxGeometry(0.4, 7, 0.4).translate(x, 3.5, 0), frameMat));
      g.add(new THREE.Mesh(new THREE.BoxGeometry(16, 0.5, 0.5).translate(0, 7, 0), frameMat));
      for (let k = 0; k < 2; k++) {
        const sm = patchBend(new THREE.MeshStandardMaterial({ map: signTexture(k ? 'SPEED  ▸' : 'OLIMPIN  ▸  12 km'), roughness: 0.4, emissive: 0xffffff, emissiveIntensity: 0.25 }));
        sm.emissiveMap = sm.map; sm.userData.key = 'sg' + k;
        const p = new THREE.Mesh(new THREE.PlaneGeometry(5, 1.25), sm); p.position.set(k ? 3.2 : -3.2, 5.9, 0.28); g.add(p);
      }
      g.visible = false; g.traverse((o) => { o.frustumCulled = false; }); this.root.add(g); this.gantries.push(g);
    }
  }

  update(D, t) {
    const th = this.theme = themeAt(D);
    // sky and light
    const sunDir = this.skyU.sunDir.value.set(-0.4, th.sunEl * 1.4, -0.85).normalize();
    this.skyU.top.value.copy(th.top); this.skyU.hor.value.copy(th.hor); this.skyU.sunCol.value.copy(th.sun);
    this.scene.fog.color.copy(th.fog);
    this.hemi.color.copy(th.hemiSky); this.hemi.groundColor.copy(th.hemiGnd); this.hemi.intensity = 0.6;
    this.sun.color.copy(th.sun); this.sun.intensity = th.sunI;
    this.sun.position.copy(sunDir).multiplyScalar(80).add(new THREE.Vector3(0, 0, -20));
    this.sunTarget.position.set(0, 0, -20);
    this.sunTarget.updateMatrixWorld();
    this.groundMat.color.copy(th.grass);
    // mountains take the haze colour of the day
    for (const m of this.mount) {
      m.material.color.copy(th.rock).multiplyScalar(1.25).lerp(th.fog, m.material.userData.haze);
    }
    for (const c of this.clouds) {
      c.position.x += 0.4 * 0.016;
      if (c.position.x > 520) c.position.x = -520;
      c.material.color.copy(th.hor).lerp(new THREE.Color(1, 1, 1), 0.65);
    }
    // the road and the ground slide towards the rider
    this.asphalt.offset.y = (D / 12) % 1;
    this.grassTex.offset.y = (D / 14) % 1;

    this._props(D);
    this._rails(D);
    this._signs(D);
  }

  _slot(mesh, i, x, y, z, sc, ry, tintC) {
    const d = this.dummy;
    d.position.set(x, y, z); d.scale.set(sc, sc * (0.9 + hash(i, 7) * 0.3), sc); d.rotation.set(0, ry, 0);
    d.updateMatrix();
    mesh.setMatrixAt(i, d.matrix);
    mesh.setColorAt(i, tintC);
  }

  _props(D) {
    const th = this.theme;
    const cnt = { tree: 0, pine: 0, bush: 0, rock: 0, pole: 0 };
    const S = 11;
    const k0 = Math.floor((D - 60) / S), k1 = Math.floor((D + 240) / S);
    let boardI = 0;
    for (const b of this.boards) b.visible = false;
    for (let k = k0; k <= k1; k++) {
      const s = k * S;
      const z = -(s - D);
      const ti = themeIndexAt(s);
      for (const side of [-1, 1]) {
        for (let row = 0; row < 2; row++) {
          const h = hash(k * 13 + side * 5 + row * 3, 4);
          const off = row === 0 ? 8.6 + hash(k + side * 40, 9) * 9 : 21 + hash(k * 3 + side, 6) * 26;
          const x = side * off;
          const sc = 0.8 + hash(k + row * 17, 8) * 0.8;
          const ry = hash(k, 12 + row) * 6.28;
          const v = 0.85 + hash(k * 7 + row, 13) * 0.3;
          let type = 'none';
          // weights by place
          const w = [[0.46, 0.12, 0.18, 0.03], [0.07, 0.0, 0.22, 0.3], [0.04, 0.5, 0.08, 0.12], [0.4, 0.2, 0.15, 0.05]][ti];
          if (h < w[0]) type = 'tree'; else if (h < w[0] + w[1]) type = 'pine'; else if (h < w[0] + w[1] + w[2]) type = 'bush'; else if (h < w[0] + w[1] + w[2] + w[3]) type = 'rock';
          if (type === 'none') continue;
          const idx = cnt[type]++;
          const mesh = type === 'tree' ? this.trees : type === 'pine' ? this.pines : type === 'bush' ? this.bushes : this.rocks;
          if (idx >= mesh.instanceMatrix.count) { cnt[type]--; continue; }
          const c = type === 'rock' ? this.tmpC.copy(th.rock) : this.tmpC.copy(th.tree);
          c.multiplyScalar(v);
          if (type === 'pine' && ti === 2) c.lerp(new THREE.Color(0.95, 0.97, 1), 0.55);
          this._slot(mesh, idx, x, 0, z, type === 'rock' ? sc * 0.9 : sc, ry, c);
        }
      }
      if (k % 4 === 0 && cnt.pole < 12) {
        const idx = cnt.pole++;
        this._slot(this.poles, idx, -8.4, 0, z, 1, 0, this.tmpC.setRGB(1, 1, 1));
      }
      if (k % 19 === 6 && boardI < this.boards.length) {
        const b = this.boards[boardI++];
        b.visible = true; b.position.set(14, 0, z); b.rotation.y = -0.25;
      }
    }
    for (const [key, mesh] of [['tree', this.trees], ['pine', this.pines], ['bush', this.bushes], ['rock', this.rocks], ['pole', this.poles]]) {
      mesh.count = cnt[key];
      mesh.instanceMatrix.needsUpdate = true;
      if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
    }
  }

  _rails(D) {
    const d = this.dummy;
    d.rotation.set(0, 0, 0); d.scale.set(1, 1, 1);
    const first = Math.ceil((D - 24) / 4) * 4;
    let n = 0, dn = 0;
    for (let i = 0; i < this.POST_N; i++) {
      const s = first + i * 4, z = -(s - D);
      for (const sd of [-1, 1]) {
        d.position.set(sd * 6.85, 0, z); d.updateMatrix(); this.posts.setMatrixAt(n++, d.matrix);
        if (i % 4 === 0 && dn < this.del.count) { d.position.set(sd * 6.85, 0, z); d.rotation.y = sd > 0 ? 0 : Math.PI; d.updateMatrix(); this.del.setMatrixAt(dn++, d.matrix); d.rotation.y = 0; }
      }
    }
    this.posts.count = n; this.posts.instanceMatrix.needsUpdate = true;
    this.del.count = dn; this.del.instanceMatrix.needsUpdate = true;
  }

  _signs(D) {
    let gi = 0;
    for (const g of this.gantries) g.visible = false;
    const P = 420;
    const k0 = Math.floor((D - 30) / P), k1 = Math.floor((D + 240) / P);
    for (let k = k0; k <= k1 + 1; k++) {
      const s = k * P + 260, z = -(s - D);
      if (z > 30 || z < -250 || gi >= this.gantries.length) continue;
      const g = this.gantries[gi++]; g.visible = true; g.position.set(0, 0, z);
    }
  }

  /** Placed under the camera each frame so the sky never moves relative to the rider. */
  followCamera(cam) {
    this.sky.position.copy(cam.position);
    this.sky.position.y = 0;
  }
}
