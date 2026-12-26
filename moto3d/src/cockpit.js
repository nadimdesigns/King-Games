import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { clamp } from './util.js';

const rb = (w, h, d, r = 0.04, seg = 3) => new RoundedBoxGeometry(w, h, d, seg, r);

/** What the rider sees of his own bike: fairing, screen, bars, gloves, mirrors and the dash. Attached to the camera. */
export class Cockpit {
  constructor(mirrorTex) {
    const g = (this.group = new THREE.Group());
    const paint = new THREE.MeshPhysicalMaterial({ color: 0x1457d6, roughness: 0.42, metalness: 0.45, clearcoat: 0.6, clearcoatRoughness: 0.25, envMapIntensity: 0.55 });
    const black = new THREE.MeshStandardMaterial({ color: 0x111317, roughness: 0.5, metalness: 0.35 });
    const metal = new THREE.MeshStandardMaterial({ color: 0xc4c9d0, roughness: 0.25, metalness: 0.95, envMapIntensity: 1.3 });
    const leather = new THREE.MeshStandardMaterial({ color: 0x1a1d27, roughness: 0.55, metalness: 0.05 });
    const accent = new THREE.MeshStandardMaterial({ color: 0xffc21a, roughness: 0.5 });
    const glassM = new THREE.MeshPhysicalMaterial({ color: 0x9fc4ff, roughness: 0.02, metalness: 0, transparent: true, opacity: 0.22, envMapIntensity: 2, depthWrite: false });

    // fairing: a swept nose in front of the rider, mostly below the sight line
    const nose = new THREE.Mesh(new THREE.SphereGeometry(1, 36, 18, 0, Math.PI * 2, 0, Math.PI / 2), paint);
    nose.scale.set(0.46, 0.3, 0.6); nose.position.set(0, -1.02, -0.9); nose.rotation.x = 0.1;
    g.add(nose);
    // tank
    const tank = new THREE.Mesh(rb(0.5, 0.22, 0.62, 0.1), paint); tank.position.set(0, -1.02, -0.5); g.add(tank);
    // windscreen
    const screen = new THREE.Mesh(new THREE.PlaneGeometry(0.62, 0.38, 1, 1), glassM);
    screen.position.set(0, -0.5, -1.05); screen.rotation.x = -0.5; screen.scale.set(0.8, 0.8, 1); g.add(screen);
        for (const sx of [-1, 1]) { const st = new THREE.Mesh(rb(0.025, 0.4, 0.03, 0.01, 1), black); st.position.set(sx * 0.25, -0.5, -1.06); st.rotation.set(-0.5, 0, sx * 0.1); st.scale.set(1, 0.8, 1); g.add(st); }

    // dash
    const dc = (this.dialCanvas = document.createElement('canvas'));
    dc.width = dc.height = 256;
    this.dialTex = new THREE.CanvasTexture(dc); this.dialTex.colorSpace = THREE.SRGBColorSpace;
    const housing = new THREE.Mesh(new THREE.CylinderGeometry(0.265, 0.285, 0.07, 36).rotateX(Math.PI / 2), black);
    housing.position.set(0, -0.6, -1.0); housing.rotation.x = -0.55; housing.scale.set(0.74, 1, 0.74); g.add(housing);
    const dial = new THREE.Mesh(new THREE.CircleGeometry(0.25, 36), new THREE.MeshBasicMaterial({ map: this.dialTex, toneMapped: false }));
    dial.position.set(0, 0, 0.036); housing.add(dial);

    // handlebar assembly (turns with the steering)
    const bars = (this.bars = new THREE.Group());
    bars.position.set(0, -0.74, -0.9);
    g.add(bars);
    const bar = new THREE.Mesh(new THREE.CylinderGeometry(0.02, 0.02, 0.8, 12).rotateZ(Math.PI / 2), metal); bars.add(bar);
    const clamp0 = new THREE.Mesh(rb(0.16, 0.06, 0.1, 0.02, 2), black); bars.add(clamp0);
    for (const sx of [-1, 1]) {
      const grip = new THREE.Mesh(new THREE.CylinderGeometry(0.036, 0.036, 0.2, 14).rotateZ(Math.PI / 2), black); grip.position.set(sx * 0.29, 0, 0); bars.add(grip);
      // glove: palm, four fingers wrapped round the grip, thumb, cuff, forearm
      const glove = new THREE.Group(); glove.position.set(sx * 0.29, 0, 0); glove.scale.setScalar(0.85); bars.add(glove);
      const palm = new THREE.Mesh(rb(0.13, 0.085, 0.11, 0.035), leather); palm.position.set(0, 0.012, 0.015); glove.add(palm);
      for (let i = 0; i < 4; i++) {
        const f = new THREE.Mesh(new THREE.CapsuleGeometry(0.0235, 0.05, 3, 8).rotateZ(Math.PI / 2), leather);
        f.position.set(sx * (-0.035 + i * 0.023) * 0 + (-0.04 + i * 0.027) * sx, -0.012, -0.065); glove.add(f);
        f.rotation.set(0, 0, 0);
        f.scale.set(0.8, 1, 1);
      }
      const knuckle = new THREE.Mesh(rb(0.115, 0.022, 0.09, 0.012, 2), new THREE.MeshStandardMaterial({ color: 0x2b2f3c, roughness: 0.5 })); knuckle.position.set(0, 0.06, 0.0); glove.add(knuckle);
      const thumb = new THREE.Mesh(new THREE.CapsuleGeometry(0.024, 0.06, 3, 8).rotateZ(Math.PI / 2 - sx * 0.5), leather); thumb.position.set(-sx * 0.055, 0.03, -0.075); glove.add(thumb);
      const cuff = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.068, 0.09, 14).rotateX(Math.PI / 2 - 0.35), leather); cuff.position.set(sx * 0.06, 0.04, 0.12); cuff.rotation.z = sx * 0.4; glove.add(cuff);
      const band = new THREE.Mesh(new THREE.TorusGeometry(0.063, 0.008, 6, 18).rotateX(Math.PI / 2 - 0.35), accent); band.position.set(sx * 0.07, 0.045, 0.15); band.rotation.z = sx * 0.4; glove.add(band);
      const arm = new THREE.Mesh(new THREE.CapsuleGeometry(0.058, 0.7, 4, 10), leather);
      arm.position.set(sx * 0.2, -0.02, 0.42); arm.rotation.set(Math.PI / 2 + 0.2, 0, sx * 0.5); glove.add(arm);
      // brake / clutch lever
      const lever = new THREE.Mesh(new THREE.CylinderGeometry(0.01, 0.01, 0.26, 6).rotateX(Math.PI / 2), metal); lever.position.set(sx * 0.27, -0.02, -0.2); lever.rotation.y = sx * 0.2; bars.add(lever);
      // switch housing
      const sw = new THREE.Mesh(rb(0.1, 0.06, 0.1, 0.02, 2), black); sw.position.set(sx * 0.2, 0.015, 0.0); bars.add(sw);
    }

    // mirrors on stalks
    this.mirrors = [];
    for (const sx of [-1, 1]) {
      const stalk = new THREE.Mesh(new THREE.CylinderGeometry(0.011, 0.014, 0.52, 8), metal);
      stalk.position.set(sx * 0.37, -0.55, -0.95); stalk.rotation.z = -sx * 0.1; stalk.scale.y = 1.0; g.add(stalk);
      const house = new THREE.Mesh(new THREE.SphereGeometry(0.15, 24, 14), black);
      house.scale.set(0.8, 0.7, 0.3); house.position.set(sx * 0.4, -0.27, -0.97); house.rotation.set(-0.12, sx * -0.3, 0); g.add(house);
      const face = new THREE.Mesh(new THREE.CircleGeometry(0.135, 28), new THREE.MeshBasicMaterial({ map: mirrorTex, toneMapped: false, side: THREE.DoubleSide }));
      face.scale.set(-1.05, 0.85, 1); face.position.z = 0.152; face.scale.multiplyScalar(1.0); house.add(face); // a mirror shows the scene the right way round
      this.mirrors.push(face);
    }
    this.group.traverse((o) => { o.frustumCulled = false; });
    this._lastDial = -1;
  }

  update(st, dt) {
    // bars follow the steering a little, lean with the bike
    this.bars.rotation.y = -st.steer * 0.32;
    this.bars.rotation.z = -st.lean * 0.05;
    this.group.rotation.z = st.lean * 0.04;
    this.group.position.x = -st.lean * 0.02 + st.shakeX;
    this.group.position.y = st.shakeY - st.brake * 0.04;
    this.group.rotation.x = st.brake * 0.025;
  }

  drawDial(st) {
    const key = Math.round(st.kmh) * 10 + st.gear + (st.brake > 0.2 ? 1000 : 0) + (st.shift ? 2000 : 0) + Math.round(st.rpm * 20) * 10000;
    if (key === this._lastDial) return;
    this._lastDial = key;
    const g = this.dialCanvas.getContext('2d'), s = 256, c = s / 2;
    g.clearRect(0, 0, s, s);
    const bg = g.createRadialGradient(c, c * 0.8, 10, c, c, c);
    bg.addColorStop(0, '#1a2230'); bg.addColorStop(1, '#05070b');
    g.fillStyle = bg; g.beginPath(); g.arc(c, c, c, 0, 7); g.fill();
    // speed arc (0..260 km/h) and rpm arc
    const a0 = Math.PI * 0.78, a1 = Math.PI * 2.22;
    const arc = (r, w, k, col) => { g.lineWidth = w; g.lineCap = 'round'; g.strokeStyle = col; g.beginPath(); g.arc(c, c, r, a0, a0 + (a1 - a0) * k); g.stroke(); };
    arc(108, 10, 1, 'rgba(255,255,255,.09)');
    const sk = clamp(st.kmh / 260, 0, 1);
    const grad = g.createLinearGradient(0, s, s, 0); grad.addColorStop(0, '#2fe08a'); grad.addColorStop(0.6, '#ffd23a'); grad.addColorStop(1, '#ff3b2f');
    arc(108, 10, sk, grad);
    arc(90, 6, 1, 'rgba(255,255,255,.07)');
    arc(90, 6, clamp(st.rpm, 0, 1), st.rpm > 0.88 ? '#ff4a3a' : '#4ab8ff');
    // ticks
    g.strokeStyle = 'rgba(255,255,255,.55)'; g.lineWidth = 2;
    for (let i = 0; i <= 13; i++) {
      const a = a0 + ((a1 - a0) * i) / 13, r0 = i % 2 ? 114 : 108, r1 = 122;
      g.beginPath(); g.moveTo(c + Math.cos(a) * r0, c + Math.sin(a) * r0); g.lineTo(c + Math.cos(a) * r1, c + Math.sin(a) * r1); g.stroke();
    }
    g.fillStyle = '#fff'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.font = '800 74px Roboto, Arial, sans-serif'; g.fillText(String(Math.round(st.kmh)), c, c - 6);
    g.font = '600 20px Roboto, Arial, sans-serif'; g.fillStyle = 'rgba(255,255,255,.65)'; g.fillText('km/h', c, c + 38);
    g.font = '900 30px Roboto, Arial, sans-serif'; g.fillStyle = st.shift ? '#ffc21a' : '#4cf0a0'; g.fillText(st.kmh < 1 ? 'N' : String(st.gear), c, c + 78);
    if (st.brake > 0.2) { g.fillStyle = '#ff3b2f'; g.beginPath(); g.arc(c - 62, c + 66, 9, 0, 7); g.fill(); }
    this.dialTex.needsUpdate = true;
  }
}
