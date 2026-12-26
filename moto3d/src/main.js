import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/examples/jsm/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { Game, Obj, CAR_COLORS, GEAR_TOP } from './game.js';
import { World } from './world.js';
import { buildCar, buildTruck, buildBike } from './vehicles.js';
import { Cockpit } from './cockpit.js';
import { bendU, updateBend, bendX, patchBend } from './bend.js';
import { clamp, lerp, roadXd, roadYd, hash } from './util.js';
import { Audio3d } from './audio.js';

const Q = new URLSearchParams(location.search);
if (window.__cfg) for (const k in window.__cfg) Q.set(k, window.__cfg[k]);
const LANG = Q.get('lang') === 'bn' ? 'bn' : 'en';
const T = {
  en: { score: 'Score', tiltOn: 'Tilt ON', tiltOff: 'Tilt OFF', combo: 'COMBO', hint: 'Tilt to steer · hold the screen to brake · let go to speed up', crashed: 'Crashed!', best: 'New best score!', dist: 'Distance', bolts: 'Bolts', again: 'Play again', back: 'Back' },
  bn: { score: 'স্কোর', tiltOn: 'টিল্ট চালু', tiltOff: 'টিল্ট বন্ধ', combo: 'কম্বো', hint: 'ফোন কাত করে চালান · স্ক্রিন চেপে ধরলে ব্রেক · ছাড়লে স্পিড বাড়ে', crashed: 'ক্র্যাশ!', best: 'নতুন সেরা স্কোর!', dist: 'দূরত্ব', bolts: 'বোল্ট', again: 'আবার খেলুন', back: 'ফিরে যান' },
}[LANG];
document.documentElement.style.setProperty('--safe-top', (Number(Q.get('top')) || 0) + 'px');
const post = (o) => { try { window.Moto && window.Moto.postMessage(JSON.stringify(o)); } catch (e) { /* not inside the app */ } };

// ---------------------------------------------------------------------------------------------------- renderer
const canvas = document.getElementById('gl');
let renderer;
try {
  renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance', alpha: false, stencil: false });
} catch (e) {
  post({ t: 'nogl' });
  throw e;
}
if (!renderer.capabilities.isWebGL2) post({ t: 'nogl' });
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.0;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;

const scene = new THREE.Scene();
scene.fog = new THREE.FogExp2(0xcde2f0, 0.0058);
const camera = new THREE.PerspectiveCamera(88, 1, 0.05, 900);
scene.add(camera);

// start modestly on phones that look weak; the loop lowers it further if the frames come slowly
let quality = Number(Q.get('q') ?? ((navigator.hardwareConcurrency || 8) <= 4 || (navigator.deviceMemory || 4) <= 2 ? 1 : 2));
const world = new World(renderer, scene, quality);

// environment for reflections: a quick sky with a sun, baked once
{
  const envScene = new THREE.Scene();
  const sky = world.sky.clone();
  sky.material = world.sky.material.clone();
  sky.material.uniforms = { top: { value: new THREE.Color('#4a86d8') }, hor: { value: new THREE.Color('#e8f1fa') }, sunDir: { value: new THREE.Vector3(-0.4, 0.45, -0.85).normalize() }, sunCol: { value: new THREE.Color('#fff2d8') } };
  envScene.add(sky);
  const floor = new THREE.Mesh(new THREE.CircleGeometry(300, 24).rotateX(-Math.PI / 2).translate(0, -1, 0), new THREE.MeshBasicMaterial({ color: 0x59606a }));
  envScene.add(floor);
  const pm = new THREE.PMREMGenerator(renderer);
  scene.environment = pm.fromScene(envScene, 0.02).texture;
  scene.environmentIntensity = 0.9;
  pm.dispose();
}

// mirrors: the road behind, rendered small
const mirrorRT = new THREE.WebGLRenderTarget(192, 224, { type: THREE.UnsignedByteType, colorSpace: THREE.SRGBColorSpace });
const rearCam = new THREE.PerspectiveCamera(58, 192 / 224, 0.2, 400);
rearCam.rotation.y = Math.PI;
scene.add(rearCam);

const cockpit = new Cockpit(mirrorRT.texture);
camera.add(cockpit.group);

// ---------------------------------------------------------------------------------------------------- post-processing
const fxShader = {
  uniforms: { tDiffuse: { value: null }, uBlur: { value: 0 }, uVig: { value: 0.3 }, uFlash: { value: 0 }, uRed: { value: 0 }, uCA: { value: 0 }, uTime: { value: 0 }, uCenter: { value: new THREE.Vector2(0.5, 0.42) } },
  vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }',
  fragmentShader: `
    uniform sampler2D tDiffuse; uniform float uBlur, uVig, uFlash, uRed, uCA, uTime; uniform vec2 uCenter; varying vec2 vUv;
    float rnd(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453); }
    void main(){
      vec2 dir = vUv - uCenter;
      float r = length(dir);
      vec3 col = vec3(0.0);
      float k = uBlur * smoothstep(0.08, 0.7, r);
      const int N = 7;
      float jitter = rnd(vUv * 91.7 + uTime) * 0.5;
      for (int i = 0; i < N; i++) {
        float t = (float(i) + jitter) / float(N);
        vec2 uv = vUv - dir * k * 0.16 * t;
        vec3 s;
        s.r = texture2D(tDiffuse, uv + dir * uCA * 0.012).r;
        s.g = texture2D(tDiffuse, uv).g;
        s.b = texture2D(tDiffuse, uv - dir * uCA * 0.012).b;
        col += s;
      }
      col /= float(N);
      float vig = smoothstep(0.35, 0.95, r * 1.25);
      col *= 1.0 - vig * uVig;
      col = mix(col, col * vec3(1.0, 0.25, 0.2), vig * uRed);
      col += vec3(1.0) * uFlash;
      col += (rnd(vUv * 700.0 + uTime) - 0.5) * 0.018; // a little film grain
      gl_FragColor = vec4(col, 1.0);
    }`,
};
let composer, fxPass, bloom;
function buildComposer() {
  const size = renderer.getSize(new THREE.Vector2());
  const hdr = renderer.extensions.has('EXT_color_buffer_half_float') || renderer.extensions.has('EXT_color_buffer_float');
  const rt = new THREE.WebGLRenderTarget(size.x, size.y, { type: hdr ? THREE.HalfFloatType : THREE.UnsignedByteType, samples: quality >= 2 ? 2 : 0 });
  if (composer) composer.dispose?.();
  composer = new EffectComposer(renderer, rt);
  composer.setPixelRatio(renderer.getPixelRatio());
  composer.addPass(new RenderPass(scene, camera));
  bloom = new UnrealBloomPass(new THREE.Vector2(size.x / 2, size.y / 2), 0.32, 0.6, 0.95);
  composer.addPass(bloom);
  fxPass = new ShaderPass(fxShader);
  composer.addPass(fxPass);
  composer.addPass(new OutputPass());
}

// Pixel budgets (million device pixels) per quality tier; a dynamic scale on top keeps the frame rate at the display's refresh rate.
const BUDGET = [0.42, 0.7, 1.05];
let resScale = 1, composerSamples = -1;
function applyQuality() {
  const css = window.innerWidth * window.innerHeight;
  const dpr = window.devicePixelRatio || 1;
  const base = Math.min(dpr, Math.sqrt((BUDGET[quality] * 1e6) / css));
  const pr = Math.max(0.5, Math.min(dpr, base * resScale));
  renderer.setPixelRatio(pr);
  renderer.setSize(window.innerWidth, window.innerHeight, false);
  world.sun.castShadow = quality >= 2;
  renderer.shadowMap.enabled = quality >= 2;
  renderer.shadowMap.autoUpdate = false; // refreshed every other frame by hand
  const samples = quality >= 2 ? 2 : 0;
  if (quality >= 1) {
    if (!composer || samples !== composerSamples) { composerSamples = samples; buildComposer(); }
    else { composer.setPixelRatio(pr); composer.setSize(window.innerWidth, window.innerHeight); }
    bloom.strength = quality >= 2 ? 0.32 : 0.22;
  } else composer = null;
  const fx = document.getElementById('fx');
  fx.width = Math.round(window.innerWidth / 3); fx.height = Math.round(window.innerHeight / 3);
}
function resize() {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  applyQuality();
}
window.addEventListener('resize', resize);

// ---------------------------------------------------------------------------------------------------- vehicles
const pool = new Map();
function meshFor(o) {
  const key = `${o.kind}-${o.variant}-${o.color}`;
  let list = pool.get(key);
  if (!list) pool.set(key, (list = []));
  let m = list.pop();
  if (!m) {
    const hex = CAR_COLORS[o.color];
    m = o.kind === 1 ? buildTruck(o.variant, hex) : o.kind === 3 ? buildBike(hex, [0x1c2233, 0x7a1c1c, 0x1f3d2b, 0x3b2a55][o.variant % 4]) : buildCar(o.variant, hex);
    m.userData.key = key;
    m.traverse((c) => { c.frustumCulled = false; });
    world.root.add(m);
  }
  m.visible = true;
  return m;
}
function release(o) {
  if (!o.mesh) return;
  o.mesh.visible = false;
  o.mesh.rotation.set(0, 0, 0);
  pool.get(o.mesh.userData.key).push(o.mesh);
  o.mesh = null;
}

// bolts: golden coins
const boltGeo = new THREE.CylinderGeometry(0.55, 0.55, 0.12, 28).rotateX(Math.PI / 2);
const boltMat = new THREE.MeshStandardMaterial({ color: 0xffc21a, roughness: 0.25, metalness: 0.9, emissive: 0xff9a00, emissiveIntensity: 0.9 });
patchBend(boltMat); boltMat.userData.key = 'bolt';
const boltBolt = new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.5, 0.05), new THREE.MeshBasicMaterial({ color: 0x1b2744 }));
function boltMesh() {
  const m = new THREE.Mesh(boltGeo, boltMat);
  const b = boltBolt.clone(); b.position.z = 0.08; b.rotation.z = 0.3; m.add(b);
  m.frustumCulled = false; world.root.add(m);
  return m;
}
const boltFree = [];

// ---------------------------------------------------------------------------------------------------- state, input, HUD
const game = new Game(Number(Q.get('seed') ?? 11));
game.best = Number(Q.get('best') ?? 0);
const audio = new Audio3d();
const $ = (id) => document.getElementById(id);
const hud = { score: $('score'), tilt: $('tilt'), bolts: $('bolts'), combo: $('combo'), count: $('count'), hint: $('hint'), pops: $('pops'), result: $('result'), flash: $('flash') };
hud.hint.textContent = T.hint;
let hudFlash = 0, hintT = 0, resultShown = false, lastScoreTxt = '', soundOn = true, hudBolts = -1, hudCombo = -1, hudCount = -1, hudHint = -1;

function refreshLabels() {
  hud.tilt.textContent = game.tiltOn ? T.tiltOn : T.tiltOff;
  hud.tilt.style.color = game.tiltOn ? '#ffd25a' : '#c9d2e6';
}
refreshLabels();
hud.tilt.addEventListener('pointerdown', (e) => { e.stopPropagation(); game.tiltOn = !game.tiltOn; refreshLabels(); });
$('snd').addEventListener('pointerdown', (e) => { e.stopPropagation(); soundOn = !soundOn; audio.setOn(soundOn); $('snd').innerHTML = soundOn ? '&#128266;' : '&#128263;'; });
$('back').addEventListener('pointerdown', (e) => { e.stopPropagation(); post({ t: 'exit' }); });
$('exit').addEventListener('pointerdown', (e) => { e.stopPropagation(); post({ t: 'exit' }); });
$('again').addEventListener('pointerdown', (e) => { e.stopPropagation(); restart(); });

let downX = 0, down = false;
const area = document.body;
area.addEventListener('pointerdown', (e) => {
  audio.resume();
  if (e.target.closest && e.target.closest('.btn,#tilt,#result')) return;
  down = true; downX = e.clientX; game.drag = 0; game.braking = true;
});
area.addEventListener('pointermove', (e) => {
  if (!down) return;
  const dx = e.clientX - downX;
  if (Math.abs(dx) > 14) game.braking = false; // steering with a finger: the bike keeps going
  game.drag = clamp(dx / 80, -1, 1);
});
const up = () => { down = false; game.braking = false; game.drag = 0; };
area.addEventListener('pointerup', up);
area.addEventListener('pointercancel', up);
window.__tilt = (x) => game.onTilt(x);
window.__roll = (deg) => game.onRoll(deg);
window.addEventListener('keydown', (e) => { if (e.key === 'ArrowLeft') game.drag = -1; if (e.key === 'ArrowRight') game.drag = 1; if (e.key === ' ') game.braking = true; });
window.addEventListener('keyup', (e) => { if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') game.drag = 0; if (e.key === ' ') game.braking = false; });

function restart() {
  for (const o of game.objs) { release(o); if (o.bolt) { o.bolt.visible = false; boltFree.push(o.bolt); } }
  game.reset();
  resultShown = false; hud.result.style.display = 'none'; hintT = 0;
  audio.crashed = false;
}

function showResult() {
  resultShown = true;
  const sc = game.score;
  const nb = sc > game.best;
  if (nb) game.best = sc;
  $('rt').textContent = T.crashed;
  $('rnb').textContent = nb ? T.best : '';
  $('rd').innerHTML = `${T.dist} <b>${Math.round(game.D)} m</b>`;
  $('rb').innerHTML = `${T.bolts} <b>${game.bolts}</b>`;
  $('rs').innerHTML = `${T.score} <b>${sc}</b>`;
  hud.result.style.display = 'flex';
  post({ t: 'score', score: sc, dist: Math.round(game.D), bolts: game.bolts });
}

function pop(text) {
  const d = document.createElement('div');
  d.className = 'pop'; d.textContent = text; d.style.marginLeft = (Math.random() * 80 - 40) + 'px';
  hud.pops.appendChild(d);
  setTimeout(() => d.remove(), 1200);
}

function handleEvents() {
  for (const e of game.events) {
    if (e.t === 'coin') { post({ t: 'sfx', n: 'coin' }); audio.blip(880, 0.1); }
    else if (e.t === 'near') { post({ t: 'sfx', n: 'tick' }); audio.whoosh(); }
    else if (e.t === 'shift') { audio.shift(); }
    else if (e.t === 'pop') pop(e.text);
    else if (e.t === 'crash') { post({ t: 'sfx', n: 'win_small' }); post({ t: 'buzz' }); audio.crash(); flashT = 1; slowT = 0.9; }
  }
  game.events.length = 0;
}

// ---------------------------------------------------------------------------------------------------- the frame
const fxCtx = $('fx').getContext('2d');
let flashT = 0, slowT = 0, rafT = 0, avg = 0.016;
const camState = { steer: 0, lean: 0, brake: 0, shakeX: 0, shakeY: 0, kmh: 0, gear: 1, rpm: 0, shift: false };
const rearTick = { n: 0 };
const _tmp = new THREE.Vector3();

function speedLines(spK, kmh, t) {
  const w = fxCtx.canvas.width, h = fxCtx.canvas.height;
  fxCtx.clearRect(0, 0, w, h);
  const a = clamp((kmh - 90) / 170, 0, 1) * 0.22;
  if (a < 0.02 || game.crashed) return;
  const cx = w / 2, cy = h * 0.42;
  fxCtx.lineCap = 'round';
  for (let i = 0; i < 22; i++) {
    const ang = hash(i, 70) * 6.283;
    const ph = (t * (1.1 + hash(i, 71) * 1.3) + hash(i, 72)) % 1;
    const r0 = (0.22 + ph * ph * 0.9) * Math.max(w, h) * 0.5, r1 = r0 + (0.05 + ph * 0.18) * Math.max(w, h) * 0.5;
    fxCtx.strokeStyle = `rgba(255,255,255,${a * (0.15 + 0.5 * Math.sin(ph * 3.14))})`;
    fxCtx.lineWidth = 1 + ph * 2;
    fxCtx.beginPath(); fxCtx.moveTo(cx + Math.cos(ang) * r0, cy + Math.sin(ang) * r0 * 1.1); fxCtx.lineTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1 * 1.1); fxCtx.stroke();
  }
}

let refresh = 1 / 60, lastAdapt = 0, slowFrames = 0, fastFrames = 0, dtS = 1 / 60, tick = 0;
function frame(nowMs) {
  requestAnimationFrame(frame); // first, so one exception can never stop the loop
  const now = nowMs / 1000;
  let raw = now - rafT; rafT = now;
  if (!(raw > 0) || raw > 0.25) raw = dtS; // first frame, or the app was in the background
  tick++;
  // the browser's frame times jitter by a millisecond or two even when nothing is wrong: feed the game a steadier clock
  dtS += (Math.min(raw, 0.1) - dtS) * (raw > dtS * 1.6 ? 0.6 : 0.18);
  let dt = Math.min(0.05, dtS);
  if (window.__fixedDt) dt = window.__fixedDt;

  // find the display's refresh interval (the shortest steady frame seen), then keep up with it
  if (tick > 10 && raw > 0.004 && raw < refresh * 1.4) refresh = Math.min(refresh, raw * 1.04);
  refresh = Math.max(refresh, 1 / 125);
  if (tick > 60 && now - lastAdapt > 1.6 && !game.crashed) {
    avg += (raw - avg) * 0.1;
    if (avg > refresh * 1.22) { slowFrames++; fastFrames = 0; } else if (avg < refresh * 1.08) { fastFrames++; slowFrames = 0; } else { slowFrames = 0; }
    if (slowFrames > 18) {
      slowFrames = 0; lastAdapt = now;
      if (resScale > 0.62) { resScale = Math.max(0.6, resScale - 0.1); applyQuality(); }
      else if (quality > 0) { quality--; resScale = 1; applyQuality(); }
    } else if (fastFrames > 360 && resScale < 1) { fastFrames = 0; lastAdapt = now; resScale = Math.min(1, resScale + 0.05); applyQuality(); }
  } else avg += (raw - avg) * 0.1;

  let scale = 1;
  if (slowT > 0) { slowT -= dt; scale = 0.28 + 0.72 * (1 - clamp(slowT / 0.9, 0, 1)); }
  const sdt = dt * scale;
  let left = sdt;
  while (left > 1e-6) { const d = Math.min(left, 1 / 60); left -= d; game.step(d); }
  handleEvents();
  step(sdt, dt, now);
  render(now);
}

function step(sdt, dt, now) {
  const g = game;
  // retire what has passed, show what is new
  for (const o of g.removed) { release(o); if (o.bolt) { o.bolt.visible = false; boltFree.push(o.bolt); } }
  g.removed.length = 0;

  updateBend(g.D);
  world.update(g.D, now);
  world.followCamera(camera);

  const bx = (d) => bendX(d);
  for (const o of g.objs) {
    if (o.kind === 2) {
      if (!o.bolt) { o.bolt = boltFree.pop() || boltMesh(); o.bolt.visible = true; }
      const m = o.bolt;
      m.position.set(o.lx, 1.3 + Math.sin(g.time * 4 + o.z) * 0.1, -o.z);
      m.rotation.y = g.time * 3 + o.z;
      continue;
    }
    if (!o.mesh) o.mesh = meshFor(o);
    const m = o.mesh;
    let x = o.lx, y = 0, yaw = 0, roll = 0, pitch = 0;
    // road bends: turn the vehicle with the road ahead of it
    const d = Math.max(0, o.z);
    const slope = 2 * bendU.uCX2.value * d + 3 * bendU.uCX3.value * d * d;
    yaw = -Math.atan(slope);
    if (o.hit) {
      const t = o.hitT;
      x += o.hitDir * t * 5.5; yaw += o.hitDir * t * 4.2;
      y = Math.abs(Math.sin(t * 6)) * (o.kind === 3 ? 1.4 : 0.6) * Math.max(0, 1 - t * 0.5);
      roll = o.hitDir * Math.min(1.4, t * 2.8);
    } else if (o.kind === 3) roll = -Math.cos(g.time * 1.3 + o.phase) * 0.14;
    else roll = Math.sin(g.time * 2.1 + o.speed) * 0.008;
    m.position.set(x, y, -o.z);
    m.rotation.set(pitch, yaw, roll, 'YXZ');
    m.scale.setScalar(o.scale);
  }

  // ---- camera: first person, with shake, lean, a speed-dependent field of view and a crash tumble
  const spK = g.spK;
  const t = g.time;
  const intro = g.countdown > 0 ? clamp(g.countdown / 2.4, 0, 1) : 0;
  const ease = intro * intro * (3 - 2 * intro);
  const bump = Math.sin(t * 31) * 0.5 + Math.sin(t * 17.3 + 1) * 0.5;
  const sk = g.shake * 0.05 + spK * 0.006 + (g.offRoad ? 0.03 : 0);
  camState.shakeX = bump * sk * 0.5; camState.shakeY = Math.sin(t * 43) * sk * 0.5;
  const crashK = g.crashed ? clamp(g.crashT / 0.9, 0, 1) : 0;
  const ck = crashK * crashK * (3 - 2 * crashK);
  camera.position.set(g.px * 0.95 + camState.shakeX + (g.crashed ? g.crashDir() * 0.9 * ck : 0), 1.62 - ck * 0.7 + ease * 0.9 + camState.shakeY, 1.0 + ease * 2.4 - ck * 0.3);
  const slopeY = Math.atan(roadYd(g.D));
  camera.rotation.set(-0.075 - g.brakeK * 0.05 + ease * 0.12 - ck * 0.32 + slopeY * 0.4, -g.lean * 0.03 - ck * 0.35 * g.crashDir(), -g.lean * 0.1 + ck * 1.15 * g.crashDir(), 'YXZ');
  const fov = 88 + spK * 10 + ease * -8 + g.brakeK * 3 + ck * 8;
  if (Math.abs(camera.fov - fov) > 0.05) { camera.fov = lerp(camera.fov, fov, 0.2); camera.updateProjectionMatrix(); }

  camState.steer = g.steerIn; camState.lean = g.lean; camState.brake = g.brakeK; camState.kmh = g.kmh; camState.gear = g.gear; camState.rpm = g.rpm; camState.shift = g.shiftT > 0;
  cockpit.update(camState, dt);
  cockpit.drawDial(camState);
  cockpit.group.visible = !g.crashed || g.crashT < 0.5;

  // hud
  const txt = `${T.score} ${g.score}`;
  if (txt !== lastScoreTxt) { hud.score.textContent = txt; lastScoreTxt = txt; }
  if (g.bolts !== hudBolts) { hudBolts = g.bolts; hud.bolts.innerHTML = '&#9889; ' + g.bolts; }
  if (g.combo !== hudCombo) { hudCombo = g.combo; hud.combo.style.opacity = g.combo > 1 ? 1 : 0; hud.combo.textContent = `${T.combo} x${g.combo}`; }
  const cd = g.countdown > 1.6 ? 3 : g.countdown > 0.8 ? 2 : g.countdown > 0 ? 1 : 0;
  if (cd !== hudCount) { hudCount = cd; hud.count.textContent = cd || ''; hud.count.style.opacity = cd ? 1 : 0; }
  hintT += dt;
  const hintO = g.countdown <= 0 && hintT < 6.5 && !g.crashed ? Math.round(Math.min(1, (hintT - 2.4) * 2) * 10) / 10 : 0;
  if (hintO !== hudHint) { hudHint = hintO; hud.hint.style.opacity = hintO; }
  if (g.crashed && g.crashT > 1.1 && !resultShown) showResult();
  if (flashT > 0 || hudFlash > 0) { flashT = Math.max(0, flashT - dt * 2.2); hudFlash = flashT; hud.flash.style.opacity = flashT * 0.3; }
  audio.update(g, dt);
  fxState.blur = clamp((g.kmh - 90) / 170, 0, 1) * 0.3 + g.brakeK * 0.05;
  fxState.vig = 0.3 + spK * 0.22 + g.brakeK * 0.12 + ck * 0.15;
  fxState.red = ck * 0.45;
  fxState.ca = spK * 0.7 + ck * 1.2;
  fxState.flash = flashT * 0.18;
}
const fxState = { blur: 0, vig: 0.3, red: 0, ca: 0, flash: 0 };
Game.prototype.crashDir = function () { return this._cd ?? (this._cd = Math.random() < 0.5 ? -1 : 1); };

function render(now) {
  const g = game;
  if (g.crashed === false) g._cd = undefined;
  // mirrors (every other frame, and only on faster phones)
  rearTick.n++;
  if (quality >= 2 && rearTick.n % 3 === 0 || quality === 1 && rearTick.n % 5 === 0) {
    rearCam.position.set(camera.position.x, 1.5, 0.4);
    cockpit.group.visible = false;
    const prevTM = renderer.toneMapping;
    renderer.setRenderTarget(mirrorRT);
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.render(scene, rearCam);
    renderer.setRenderTarget(null);
    renderer.toneMapping = prevTM;
    cockpit.group.visible = !g.crashed || g.crashT < 0.5;
  }
  if (quality >= 2 && (rearTick.n & 1) === 0) renderer.shadowMap.needsUpdate = true;
  if (quality >= 1 && (rearTick.n & 1) === 0) speedLines(g.spK, g.kmh, now);
  if (composer) {
    fxPass.uniforms.uBlur.value = fxState.blur; fxPass.uniforms.uVig.value = fxState.vig; fxPass.uniforms.uRed.value = fxState.red;
    fxPass.uniforms.uCA.value = fxState.ca; fxPass.uniforms.uFlash.value = fxState.flash; fxPass.uniforms.uTime.value = now % 10;
    composer.render();
  } else renderer.render(scene, camera);
}

// ---------------------------------------------------------------------------------------------------- go
resize();
requestAnimationFrame(frame);
post({ t: 'ready' });

// headless helpers for the preview and the tests
window.__moto = { Obj, game, world, scene, camera, renderer, step: (dt, n = 1) => { for (let i = 0; i < n; i++) { game.step(dt); } handleEvents(); step(dt, dt, performance.now() / 1000); render(performance.now() / 1000); }, setQuality: (q) => { quality = q; applyQuality(); }, restart };
