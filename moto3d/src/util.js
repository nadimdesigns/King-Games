export const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (t) => t * t * (3 - 2 * t);
export function hash(i, k = 0) {
  const x = Math.sin(i * 127.1 + k * 311.7) * 43758.5453;
  return x - Math.floor(x);
}
export function rng(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// The road: its centre line wanders sideways and rises and falls with the distance travelled. Purely visual: the bike always
// steers relative to the road, so the curves never push it off.
export const roadX = (s) => 60 * Math.sin(s / 300) + 14 * Math.sin(s / 120 + 1.3);
export const roadXd = (s) => (60 / 300) * Math.cos(s / 300) + (14 / 120) * Math.cos(s / 120 + 1.3);
export const roadY = (s) => 5 * Math.sin(s / 180) + 2.2 * Math.sin(s / 75 + 0.7);
export const roadYd = (s) => (5 / 180) * Math.cos(s / 180) + (2.2 / 75) * Math.cos(s / 75 + 0.7);

export const LANES = [-3.6, 0, 3.6];
export const ROAD_HALF = 5.9;
