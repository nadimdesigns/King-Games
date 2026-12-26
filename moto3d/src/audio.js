// A small synthesised soundscape: an engine whose pitch follows the revs, wind that rises with speed, and short effects.
export class Audio3d {
  constructor() { this.ctx = null; this.on = true; this.crashed = false; }

  _init() {
    if (this.ctx || !(window.AudioContext || window.webkitAudioContext)) return;
    try {
      const C = window.AudioContext || window.webkitAudioContext;
      const ctx = (this.ctx = new C());
      this.master = ctx.createGain(); this.master.gain.value = 0.5; this.master.connect(ctx.destination);
      // engine: two detuned saws through a low-pass, plus a sub
      this.eng = ctx.createGain(); this.eng.gain.value = 0;
      this.lp = ctx.createBiquadFilter(); this.lp.type = 'lowpass'; this.lp.frequency.value = 600; this.lp.Q.value = 1.4;
      this.o1 = ctx.createOscillator(); this.o1.type = 'sawtooth';
      this.o2 = ctx.createOscillator(); this.o2.type = 'sawtooth'; this.o2.detune.value = 14;
      this.o3 = ctx.createOscillator(); this.o3.type = 'square';
      const g3 = ctx.createGain(); g3.gain.value = 0.35;
      this.o1.connect(this.lp); this.o2.connect(this.lp); this.o3.connect(g3); g3.connect(this.lp);
      this.lp.connect(this.eng); this.eng.connect(this.master);
      this.o1.start(); this.o2.start(); this.o3.start();
      // wind: noise through a band-pass
      const len = ctx.sampleRate * 2, buf = ctx.createBuffer(1, len, ctx.sampleRate), d = buf.getChannelData(0);
      for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
      this.noiseBuf = buf;
      const src = ctx.createBufferSource(); src.buffer = buf; src.loop = true;
      this.bp = ctx.createBiquadFilter(); this.bp.type = 'bandpass'; this.bp.frequency.value = 700; this.bp.Q.value = 0.6;
      this.wind = ctx.createGain(); this.wind.gain.value = 0;
      src.connect(this.bp); this.bp.connect(this.wind); this.wind.connect(this.master); src.start();
    } catch (e) { this.ctx = null; }
  }

  resume() { this._init(); if (this.ctx && this.ctx.state === 'suspended') this.ctx.resume(); }
  setOn(v) { this.on = v; if (this.master) this.master.gain.value = v ? 0.5 : 0; }

  update(g, dt) {
    if (!this.ctx) { if (g.countdown < 2.3) this._init(); return; }
    const t = this.ctx.currentTime;
    const f = 38 + g.rpm * 95 + g.gear * 3;
    this.o1.frequency.setTargetAtTime(f, t, 0.05); this.o2.frequency.setTargetAtTime(f * 1.005, t, 0.05); this.o3.frequency.setTargetAtTime(f * 0.5, t, 0.05);
    this.lp.frequency.setTargetAtTime(300 + g.rpm * 1400 + (g.braking ? -150 : 0), t, 0.06);
    this.eng.gain.setTargetAtTime(g.crashed ? 0 : 0.11 + g.rpm * 0.08, t, 0.08);
    this.wind.gain.setTargetAtTime(g.crashed ? 0.02 : Math.min(0.32, (g.kmh / 245) * 0.34), t, 0.15);
    this.bp.frequency.setTargetAtTime(500 + g.kmh * 5, t, 0.15);
  }

  _noise(dur, freq, gain, type = 'bandpass') {
    if (!this.ctx || !this.on) return;
    const ctx = this.ctx, src = ctx.createBufferSource(); src.buffer = this.noiseBuf;
    const f = ctx.createBiquadFilter(); f.type = type; f.frequency.setValueAtTime(freq, ctx.currentTime); f.frequency.exponentialRampToValueAtTime(Math.max(60, freq * 0.25), ctx.currentTime + dur);
    const g = ctx.createGain(); g.gain.setValueAtTime(gain, ctx.currentTime); g.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + dur);
    src.connect(f); f.connect(g); g.connect(this.master); src.start(); src.stop(ctx.currentTime + dur);
  }
  blip(freq, dur) {
    if (!this.ctx || !this.on) return;
    const ctx = this.ctx, o = ctx.createOscillator(), g = ctx.createGain();
    o.type = 'triangle'; o.frequency.setValueAtTime(freq, ctx.currentTime); o.frequency.exponentialRampToValueAtTime(freq * 1.8, ctx.currentTime + dur);
    g.gain.setValueAtTime(0.25, ctx.currentTime); g.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + dur);
    o.connect(g); g.connect(this.master); o.start(); o.stop(ctx.currentTime + dur);
  }
  whoosh() { this._noise(0.35, 2200, 0.35); }
  shift() { this._noise(0.12, 1500, 0.12); }
  crash() { this._noise(0.9, 900, 0.9, 'lowpass'); this._noise(0.25, 3000, 0.5); }
}
