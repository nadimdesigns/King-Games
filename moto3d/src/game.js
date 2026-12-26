import { clamp, hash, rng, LANES } from './util.js';

export const GEAR_TOP = [0, 38, 70, 106, 146, 190, 245];
const GEAR_PULL = [0, 40, 32, 25, 19, 14, 10.5];
const LANE_SPEED = [15.5, 20.5, 26.5];
export const CAR_COLORS = [0xd93025, 0x1f5fd0, 0x1e9e4a, 0xf57c00, 0x7b2fbe, 0xe8eaee, 0x20242c, 0xb9bec7];

/** One thing on the road: a car (0), a truck (1), a bolt to collect (2) or a motorbike (3). `z` is metres ahead of the rider. */
export class Obj {
  constructor(kind, z, speed, o = {}) {
    this.kind = kind; this.z = z; this.speed = speed;
    this.lane = o.lane ?? 1; this.base = o.base ?? LANES[this.lane];
    this.color = o.color ?? 0; this.variant = o.variant ?? 0;
    this.weave = o.weave ?? 0; this.phase = o.phase ?? 0;
    this.lx = this.base; this.passed = false;
    this.hit = false; this.hitT = 0; this.hitDir = 0; this.mesh = null;
    this.scale = kind === 1 ? 1.1 : kind === 2 ? 1 : 1.15;
  }
  get hw() { return (this.kind === 1 ? 1.3 : this.kind === 2 ? 0.8 : this.kind === 3 ? 0.42 : 0.95) * this.scale; }
  get hl() { return (this.kind === 1 ? 4.9 : this.kind === 2 ? 0.8 : this.kind === 3 ? 1.1 : 2.25) * this.scale; }
  sway(t) { this.lx = this.base + (this.weave ? Math.sin(t * 1.3 + this.phase) * this.weave + Math.sin(t * 0.47 + this.phase * 2) * this.weave * 0.5 : 0); }
}

export class Game {
  constructor(seed = 7) {
    this.seed = seed;
    this.tiltOn = true;
    this.best = 0;
    this.reset();
  }

  reset() {
    this.rand = rng(this.seed + ((Math.random() * 1e6) | 0));
    this.kmh = 0; this.px = 0; this.vx = 0; this.lean = 0;
    this.D = 0; this.time = 0; this.crashT = 0; this.brakeK = 0; this.shake = 0;
    this.gear = 1; this.rpm = 0.2; this.shiftT = 0; this.countdown = 2.4;
    this.braking = false; this.bolts = 0; this.combo = 0; this.nearPts = 0; this.comboT = 0;
    this.crashed = false; this.objs = []; this.spawnT = 1.2; this.boltT = 3;
    this.events = []; this.removed = [];
    this.drag = 0; this.tilt = 0; this.tiltBase = 0; this.calT = 0.8; this.calFresh = true;
    this.rollRaw = 0; this.hasRoll = false; this.rollF = 0; this.rollD = 0; this.rollPrev = 0; this.steerS = 0; this.dragS = 0;
    this.offRoad = false; this.nearMiss = 0;
  }

  get speed() { return this.kmh / 3.6; }
  get spK() { return clamp((this.kmh - 60) / 180, 0, 1); }
  get score() { return Math.round(this.D / 2) + this.bolts * 25 + this.nearPts; }
  get steerIn() {
    return clamp(this.steerS + this.dragS, -1, 1);
  }

  /** Phone roll in degrees (positive = right edge down), already independent of how far the phone is tilted back. */
  onRoll(deg) {
    if (!Number.isFinite(deg)) return;
    if (this.countdown > 0 || this.calT > 0) {
      // while the 3-2-1 runs the player is settling in: whatever pose the phone is in then is "straight ahead"
      this.tiltBase = this.calFresh ? deg : this.tiltBase + (deg - this.tiltBase) * 0.1;
      this.calFresh = false; this.rollRaw = deg; this.rollF = 0; this.hasRoll = false;
      return;
    }
    this.rollRaw = deg - this.tiltBase; this.hasRoll = true;
  }

  /** Old entry point: accelerometer x in m/s². */
  onTilt(x) { this.onRoll(Math.asin(clamp(-x / 9.81, -1, 1)) * 57.2958); }

  /** Adaptive low-pass (1-Euro): steady when the phone is still, immediate when it moves. Runs once per step so it is frame-rate independent. */
  _filterRoll(dt) {
    const alpha = (fc) => { const tau = 1 / (6.2832 * fc); return 1 / (1 + tau / dt); };
    const dRaw = (this.rollRaw - this.rollPrev) / dt;
    this.rollPrev = this.rollRaw;
    this.rollD += (dRaw - this.rollD) * alpha(1.5);
    const fc = 1.6 + 0.12 * Math.abs(this.rollD);
    this.rollF += (this.rollRaw - this.rollF) * alpha(fc);
  }

  _steerInput(dt) {
    let t = 0;
    if (this.tiltOn && this.hasRoll) {
      this._filterRoll(dt);
      // a bike is steered by leaning: a small dead band, then close to proportional up to about 17 degrees
      const a = Math.abs(this.rollF), k = clamp((a - 1.8) / 15, 0, 1);
      t = Math.sign(this.rollF) * Math.min(1, k * (0.55 + 0.45 * k));
    }
    this.steerS = t;
    this.dragS += (clamp(this.drag, -1, 1) - this.dragS) * Math.min(1, dt * 14);
  }

  gearFor(v) { for (let g = 1; g < 6; g++) if (v < GEAR_TOP[g]) return g; return 6; }

  step(dt) {
    this.time += dt;
    this.calT -= dt;
    if (this.crashed) {
      this.crashT += dt;
      this.kmh = Math.max(0, this.kmh - 90 * dt);
      this.D += this.speed * dt;
      for (const o of this.objs) {
        o.z += (o.speed - this.speed) * dt;
        if (o.hit) { o.hitT += dt; o.z += 46 * dt * Math.max(0, 1 - o.hitT * 0.9); }
      }
      this.shake = Math.max(0, 1 - this.crashT / 1.6);
      return;
    }
    if (this.countdown > 0) {
      this.countdown -= dt;
      this.rpm = 0.25 + 0.08 * Math.sin(this.time * 30) + (this.countdown < 0.5 ? 0.3 : 0);
      return;
    }
    this._drive(dt);
    this._traffic(dt);
  }

  _drive(dt) {
    this.brakeK += ((this.braking ? 1 : 0) - this.brakeK) * Math.min(1, dt * (this.braking ? 7 : 5));
    this.shiftT = Math.max(0, this.shiftT - dt);
    this.offRoad = Math.abs(this.px) > 5.05;
    if (this.brakeK > 0.05) {
      this.kmh = Math.max(0, this.kmh - (62 + 28 * clamp(this.kmh / 200, 0, 1)) * this.brakeK * dt);
      const g = this.gearFor(this.kmh);
      if (g < this.gear) this.gear = g;
    } else if (this.shiftT <= 0) {
      const frac = clamp((this.kmh - GEAR_TOP[this.gear - 1]) / (GEAR_TOP[this.gear] - GEAR_TOP[this.gear - 1]), 0, 1);
      this.kmh += GEAR_PULL[this.gear] * (1 - 0.3 * frac) * dt;
      if (this.kmh >= GEAR_TOP[this.gear] && this.gear < 6) {
        this.gear++; this.shiftT = 0.22; this.shake = Math.max(this.shake, 0.25);
        this.events.push({ t: 'shift' });
      }
    }
    if (this.offRoad) this.kmh = Math.max(25, this.kmh - 45 * dt);
    this.kmh = Math.min(this.kmh, GEAR_TOP[6]);
    const lo = GEAR_TOP[this.gear - 1], hi = GEAR_TOP[this.gear];
    const target = this.shiftT > 0 ? 0.35 : 0.4 + 0.6 * clamp((this.kmh - lo) / (hi - lo), 0, 1);
    this.rpm += (target - this.rpm) * Math.min(1, dt * 10);

    this._steerInput(dt);
    const grip = clamp(this.speed / 8, 0, 1);
    const maxLat = 5.4 - 2.1 * clamp(this.kmh / 220, 0, 1);
    const tvx = this.steerIn * maxLat * grip;
    this.vx += (tvx - this.vx) * (1 - Math.exp(-dt * 7.5));
    this.px = clamp(this.px + this.vx * dt, -5.25, 5.25);
    this.lean += (clamp(this.vx / 4.6, -1, 1) - this.lean) * (1 - Math.exp(-dt * 6.5));
    this.D += this.speed * dt;
    this.shake = Math.max(this.shake * Math.pow(0.02, dt), this.offRoad ? 0.35 : 0);
    this.comboT -= dt;
    if (this.comboT <= 0) this.combo = 0;
  }

  _traffic(dt) {
    const v = this.speed, r = this.rand;
    for (const o of this.objs) { o.z += (o.speed - v) * dt; o.sway(this.time); }
    if (v > 3) {
      this.spawnT -= dt;
      if (this.spawnT <= 0) {
        this.spawnT = clamp(26 / Math.max(v, 14), 0.2, 1.1) * (0.6 + r() * 0.8);
        if (r() < 0.34) {
          const lane = Math.floor(r() * 3);
          const bx = LANES[lane] + (r() < 0.5 ? 0 : r() < 0.5 ? 1.7 : -1.7);
          if (Math.abs(bx) < 4.6 && !this.objs.some((o) => o.kind !== 2 && Math.abs(o.z - 170) < 26 && Math.abs(o.lx - bx) < 1.6)) {
            this.objs.push(new Obj(3, 170 + r() * 8, 21 + r() * 9, { lane, base: bx, weave: 0.35 + r() * 0.3, phase: r() * 6.3, color: Math.floor(r() * CAR_COLORS.length), variant: Math.floor(r() * 3) }));
          }
        } else {
          const lane = Math.floor(r() * 3);
          const busy = new Set(this.objs.filter((o) => o.kind !== 2 && o.kind !== 3 && Math.abs(o.z - 175) < 40).map((o) => o.lane));
          if (!busy.has(lane) && busy.size < 2) {
            const truck = lane === 0 && r() < 0.28;
            const sp = LANE_SPEED[lane] * (truck ? 0.8 : 1) + (r() - 0.5) * 0.5;
            this.objs.push(new Obj(truck ? 1 : 0, 175 + r() * 10, sp, { lane, color: Math.floor(r() * CAR_COLORS.length), variant: Math.floor(r() * (truck ? 2 : 3)) }));
          }
        }
      }
      this.boltT -= dt;
      if (this.boltT <= 0) {
        this.boltT = 2.2 + r() * 2.6;
        const lane = Math.floor(r() * 3);
        if (!this.objs.some((o) => o.lane === lane && Math.abs(o.z - 170) < 40)) this.objs.push(new Obj(2, 170, 0, { lane }));
      }
    }
    const keep = [];
    for (const o of this.objs) {
      if (o.z < -90) { o.dead = true; continue; }
      const dx = Math.abs(o.lx - this.px);
      if (o.kind === 2) {
        if (Math.abs(o.z) < 1.6 && dx < 1.3) { this.bolts++; this.events.push({ t: 'coin' }, { t: 'pop', text: '+25' }); o.dead = true; continue; }
        if (o.z < -4) { o.dead = true; continue; }
        keep.push(o); continue;
      }
      if (Math.abs(o.z) < o.hl + 0.9 && dx < o.hw + 0.34) {
        this.crashed = true; this.crashT = 0; o.hit = true; o.hitDir = o.lx === this.px ? 1 : Math.sign(o.lx - this.px);
        this.events.push({ t: 'crash' });
        keep.push(o); continue;
      }
      if (!o.passed && o.z < 0) {
        o.passed = true;
        const gap = dx - o.hw - 0.34;
        if (gap < 1.0 && this.kmh > 40) {
          this.combo = Math.min(this.combo + 1, 5); this.comboT = 4;
          const pts = 40 * this.combo; this.nearPts += pts;
          this.events.push({ t: 'pop', text: '+' + pts }, { t: 'near' });
        }
      }
      keep.push(o);
    }
    for (const o of this.objs) if (o.dead) this.removed.push(o);
    this.objs = keep;
  }
}
