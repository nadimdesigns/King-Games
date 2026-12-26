import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { patchBend } from './bend.js';
import { hash } from './util.js';

// Every vehicle drives away from the camera: its front is at -z and the rear (the part we see) at +z.
const rb = (w, h, d, r = 0.12, seg = 3) => new RoundedBoxGeometry(w, h, d, seg, r);
function colored(geo, r, g, b) {
  const n = geo.attributes.position.count, a = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) { a[i * 3] = r; a[i * 3 + 1] = g; a[i * 3 + 2] = b; }
  geo.setAttribute('color', new THREE.BufferAttribute(a, 3));
  return geo;
}
const place = (geo, x, y, z, rx = 0, ry = 0, rz = 0) => {
  if (rx) geo.rotateX(rx); if (ry) geo.rotateY(ry); if (rz) geo.rotateZ(rz);
  return geo.translate(x, y, z);
};
function wheelParts(trim, x, y, z, r = 0.34, w = 0.24) {
  const tire = colored(new THREE.CylinderGeometry(r, r, w, 18).rotateZ(Math.PI / 2), 0.04, 0.04, 0.045);
  const hub = colored(new THREE.CylinderGeometry(r * 0.62, r * 0.62, w + 0.02, 14).rotateZ(Math.PI / 2), 0.62, 0.64, 0.68);
  const cap = colored(new THREE.CylinderGeometry(r * 0.22, r * 0.22, w + 0.035, 8).rotateZ(Math.PI / 2), 0.2, 0.2, 0.22);
  for (const g of [tire, hub, cap]) { g.translate(x, y, z); trim.push(g); }
}

const matCache = new Map();
function mat(key, make) {
  let m = matCache.get(key);
  if (!m) { m = patchBend(make()); m.userData.key = key; matCache.set(key, m); }
  return m;
}
const glassMat = () => mat('glass', () => new THREE.MeshStandardMaterial({ color: 0x0b1420, roughness: 0.06, metalness: 0.9, envMapIntensity: 1.6 }));
const trimMat = () => mat('trim', () => new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.55, metalness: 0.25 }));
const lightMat = () => mat('tail', () => new THREE.MeshStandardMaterial({ color: 0x300404, emissive: 0xff1a10, emissiveIntensity: 3.2, roughness: 0.3 }));
const paintMat = (hex, metal = 0.55) => mat('paint' + hex + metal, () => new THREE.MeshPhysicalMaterial({ color: hex, roughness: 0.3, metalness: metal, clearcoat: 0.9, clearcoatRoughness: 0.08, envMapIntensity: 1.25 }));
const plainMat = (hex, rough = 0.6, metal = 0.1) => mat('plain' + hex + rough + metal, () => new THREE.MeshStandardMaterial({ color: hex, roughness: rough, metalness: metal }));

// a soft dark patch under every vehicle (cheap contact shadow)
let shadowTex;
const shadowGeo = new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2);
function shadowMat() {
  if (!shadowTex) {
    const c = document.createElement('canvas'); c.width = c.height = 128;
    const g = c.getContext('2d');
    const gr = g.createRadialGradient(64, 64, 6, 64, 64, 64);
    gr.addColorStop(0, 'rgba(0,0,0,.85)'); gr.addColorStop(0.6, 'rgba(0,0,0,.35)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
    g.fillStyle = gr; g.fillRect(0, 0, 128, 128);
    shadowTex = new THREE.CanvasTexture(c);
  }
  return mat('blob', () => new THREE.MeshBasicMaterial({ map: shadowTex, transparent: true, depthWrite: false, opacity: 0.8, polygonOffset: true, polygonOffsetFactor: -2 }));
}
function blob(w, l) {
  const m = new THREE.Mesh(shadowGeo, shadowMat());
  m.scale.set(w, 1, l); m.position.y = 0.02; m.renderOrder = 1; m.frustumCulled = false;
  return m;
}

function finish(group, paint, trim, glass, lights, extra) {
  const mk = (parts, material, cast = true) => {
    if (!parts.length) return;
    const m = new THREE.Mesh(mergeGeometries(parts.map((p) => p.index ? p : p), false), material);
    m.castShadow = cast; m.frustumCulled = false; group.add(m);
  };
  mk(paint, extra.paintMat);
  mk(trim, trimMat());
  mk(glass, glassMat());
  mk(lights, lightMat(), false);
}
const stripUV = (g) => { g.deleteAttribute('uv'); return g; };
const ni = (g) => (g.index ? g.toNonIndexed() : g);

export function buildCar(variant, hex) {
  const group = new THREE.Group();
  const paint = [], trim = [], glass = [], lights = [];
  const L = variant === 1 ? 4.5 : 4.3;
  // lower body
  paint.push(place(rb(1.84, 0.62, L, 0.2), 0, 0.64, 0));
  // cabin: sedan has it set back, SUV is long and tall, hatch is short
  const cab = [{ w: 1.6, h: 0.52, d: 2.0, y: 1.2, z: 0.25 }, { w: 1.68, h: 0.66, d: 2.7, y: 1.28, z: 0.45 }, { w: 1.6, h: 0.5, d: 1.9, y: 1.18, z: 0.45 }][variant];
  glass.push(place(rb(cab.w, cab.h, cab.d, 0.17), 0, cab.y, cab.z));
  paint.push(place(rb(cab.w - 0.1, 0.07, cab.d - 0.25, 0.03, 2), 0, cab.y + cab.h / 2 + 0.01, cab.z));
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) paint.push(place(rb(0.08, cab.h, 0.1, 0.02, 2), sx * (cab.w / 2 - 0.02), cab.y, cab.z + sz * (cab.d / 2 - 0.05)));
  // bonnet and boot lines
  paint.push(place(rb(1.7, 0.07, 1.15, 0.03, 2), 0, 0.97, -L / 2 + 0.85));
  // bumpers, plate, lights, exhaust
  trim.push(colored(place(rb(1.82, 0.22, 0.14, 0.06, 2), 0, 0.42, L / 2 - 0.02), 0.06, 0.06, 0.07));
  trim.push(colored(place(rb(1.82, 0.22, 0.14, 0.06, 2), 0, 0.42, -L / 2 + 0.02), 0.06, 0.06, 0.07));
  trim.push(colored(place(rb(0.55, 0.14, 0.03, 0.01, 1), 0, 0.5, L / 2 + 0.065), 0.93, 0.93, 0.86)); // number plate
  trim.push(colored(place(new THREE.CylinderGeometry(0.045, 0.05, 0.12, 8).rotateX(Math.PI / 2), 0.55, 0.32, L / 2 + 0.07), 0.55, 0.57, 0.6));
  for (const sx of [-1, 1]) {
    lights.push(place(rb(0.46, 0.15, 0.05, 0.03, 2), sx * 0.64, 0.82, L / 2 + 0.005));
    lights.push(place(rb(0.1, 0.1, 0.05, 0.02, 2), sx * 0.34, 0.82, L / 2 + 0.003));
    trim.push(colored(place(rb(0.18, 0.1, 0.12, 0.03, 2), sx * 1.0, 1.0, -0.35), 0.05, 0.05, 0.06)); // mirrors
  }
  if (variant === 1) lights.push(place(rb(1.3, 0.05, 0.04, 0.015, 1), 0, 0.82, L / 2 + 0.004));
  // wheels
  for (const sx of [-1, 1]) for (const z of [-L / 2 + 0.85, L / 2 - 0.85]) wheelParts(trim, sx * 0.9, 0.34, z);
  // under body
  trim.push(colored(place(rb(1.7, 0.2, L - 0.3, 0.05, 1), 0, 0.3, 0), 0.03, 0.03, 0.035));
  finish(group, paint.map(ni).map(stripUV), trim.map(ni).map(stripUV), glass.map(ni).map(stripUV), lights.map(ni).map(stripUV), { paintMat: paintMat(hex) });
  group.add(blob(2.6, L + 1.3));
  return group;
}

export function buildTruck(variant, hex) {
  const group = new THREE.Group();
  const paint = [], trim = [], glass = [], lights = [], box = [];
  // cab in front (-z), trailer behind
  paint.push(place(rb(2.4, 2.1, 2.3, 0.22), 0, 1.65, -3.7));
  glass.push(place(rb(2.3, 0.75, 0.1, 0.05, 2), 0, 2.2, -4.82));
  trim.push(colored(place(rb(2.45, 0.35, 0.2, 0.08, 2), 0, 0.72, -4.9), 0.05, 0.05, 0.06));
  trim.push(colored(place(rb(2.3, 0.3, 8.2, 0.05, 1), 0, 0.72, 0.5), 0.05, 0.05, 0.06)); // chassis
  const trailerHex = variant === 0 ? [0xe7e9ec, 0x2f6fc4, 0xd7a31d][Math.floor(hash(hex, 3) * 3)] : 0xc7ccd3;
  if (variant === 0) {
    box.push(place(rb(2.52, 2.7, 7.4, 0.1, 2), 0, 2.15, 1.0));
    trim.push(colored(place(rb(2.4, 2.5, 0.06, 0.02, 1), 0, 2.15, 4.72), 0.62, 0.64, 0.68)); // doors
    trim.push(colored(place(rb(0.05, 2.4, 0.07, 0.01, 1), 0, 2.15, 4.74), 0.2, 0.2, 0.22));
  } else {
    box.push(place(new THREE.CylinderGeometry(1.2, 1.2, 7.2, 22).rotateX(Math.PI / 2), 0, 2.1, 1.0));
    trim.push(colored(place(new THREE.CylinderGeometry(0.4, 0.4, 0.15, 12), 0, 3.35, 0.2), 0.3, 0.3, 0.32));
  }
  for (const sx of [-1, 1]) {
    lights.push(place(rb(0.34, 0.2, 0.06, 0.03, 2), sx * 0.95, 0.95, 4.74));
    trim.push(colored(place(rb(0.22, 0.12, 0.1, 0.03, 2), sx * 1.4, 2.0, -3.8), 0.05, 0.05, 0.06));
  }
  trim.push(colored(place(rb(0.55, 0.14, 0.03, 0.01, 1), 0, 0.82, 4.76), 0.93, 0.93, 0.86));
  for (const [x, z] of [[-1, -3.7], [1, -3.7], [-1, 2.6], [1, 2.6], [-1, 3.7], [1, 3.7]]) wheelParts(trim, x * 1.12, 0.5, z, 0.5, 0.34);
  finish(group, paint.map(ni).map(stripUV), trim.map(ni).map(stripUV), glass.map(ni).map(stripUV), lights.map(ni).map(stripUV), { paintMat: paintMat(hex, 0.3) });
  // the trailer is a second paint job
  const tm = new THREE.Mesh(mergeGeometries(box.map(ni).map(stripUV)), paintMat(trailerHex, 0.25));
  tm.castShadow = true; tm.frustumCulled = false; group.add(tm);
  group.add(blob(3.4, 10.8));
  return group;
}

export function buildBike(hex, riderHex = 0x1c2233) {
  const group = new THREE.Group();
  const paint = [], trim = [], lights = [], rider = [], riderPaint = [];
  // wheels: front at -z
  for (const z of [-0.78, 0.78]) {
    trim.push(colored(new THREE.CylinderGeometry(0.34, 0.34, 0.15, 18).rotateZ(Math.PI / 2).translate(0, 0.34, z), 0.04, 0.04, 0.045));
    trim.push(colored(new THREE.CylinderGeometry(0.22, 0.22, 0.17, 12).rotateZ(Math.PI / 2).translate(0, 0.34, z), 0.62, 0.64, 0.68));
  }
  trim.push(colored(place(rb(0.1, 0.1, 1.5, 0.03, 1), 0, 0.42, 0.1), 0.1, 0.1, 0.12));
  paint.push(place(rb(0.34, 0.3, 0.7, 0.09, 2), 0, 0.88, -0.28)); // tank
  paint.push(place(rb(0.3, 0.14, 0.75, 0.05, 2), 0, 0.82, 0.62)); // tail
  trim.push(colored(place(rb(0.26, 0.08, 0.6, 0.03, 2), 0, 0.78, 0.18), 0.04, 0.04, 0.05)); // seat
  trim.push(colored(place(new THREE.CylinderGeometry(0.06, 0.06, 0.62, 8).rotateZ(Math.PI / 2), 0, 1.02, -0.7), 0.5, 0.52, 0.56)); // bars
  trim.push(colored(place(new THREE.CylinderGeometry(0.05, 0.05, 0.72, 8).rotateX(-0.2), 0, 0.68, -0.77), 0.6, 0.62, 0.66)); // fork
  trim.push(colored(place(new THREE.CylinderGeometry(0.065, 0.07, 0.8, 10).rotateX(Math.PI / 2), 0.18, 0.4, 0.55), 0.55, 0.57, 0.6)); // exhaust
  lights.push(place(rb(0.26, 0.07, 0.04, 0.02, 2), 0, 0.84, 1.02));
  // the rider: leaning forward, helmet, jacket
  const jacket = riderHex;
  riderPaint.push(place(new THREE.CapsuleGeometry(0.22, 0.42, 4, 10).rotateX(0.95), 0, 1.22, 0.14)); // torso
  for (const sx of [-1, 1]) {
    riderPaint.push(place(new THREE.CapsuleGeometry(0.075, 0.5, 3, 8).rotateX(1.15).rotateZ(sx * 0.35), sx * 0.3, 1.14, -0.28)); // arms
    riderPaint.push(place(new THREE.CapsuleGeometry(0.1, 0.5, 3, 8).rotateX(-1.0).rotateZ(sx * 0.18), sx * 0.2, 0.72, 0.1)); // legs
  }
  rider.push(colored(new THREE.SphereGeometry(0.19, 16, 12).translate(0, 1.62, -0.14), 1, 1, 1)); // helmet
  const g = new THREE.Group();
  const mk = (parts, material, cast = true) => {
    const m = new THREE.Mesh(mergeGeometries(parts.map(ni).map(stripUV)), material);
    m.castShadow = cast; m.frustumCulled = false; g.add(m);
  };
  mk(paint, paintMat(hex)); mk(trim, trimMat()); mk(lights, lightMat(), false);
  mk(riderPaint, plainMat(jacket, 0.65, 0.05)); mk(rider.map((p) => p), paintMat(hash(hex, 8) > 0.5 ? 0xf2f2f2 : 0xffc21a, 0.2));
  g.position.y = 0;
  group.add(g);
  group.userData.body = g;
  group.add(blob(1.1, 3.0));
  return group;
}
