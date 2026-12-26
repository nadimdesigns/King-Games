import * as THREE from 'three';
import { roadX, roadXd, roadY, roadYd } from './util.js';

// The world is built straight and re-centred on the rider every frame. Every material bends it in the vertex shader with a
// cubic in the distance ahead, fitted each frame to the real road curve, so roads, trees, cars and shadows all follow the
// same bends and hills without any geometry being rebuilt.
export const bendU = { uCX2: { value: 0 }, uCX3: { value: 0 }, uCY2: { value: 0 }, uCY3: { value: 0 } };

const HEAD = `
uniform float uCX2, uCX3, uCY2, uCY3;
vec3 bendOff(vec3 wp) {
  float d = max(0.0, -wp.z);
  float d2 = d * d;
  return vec3(uCX2 * d2 + uCX3 * d2 * d, uCY2 * d2 + uCY3 * d2 * d, 0.0);
}
`;

const PROJECT = `
vec4 mvPosition = vec4(transformed, 1.0);
#ifdef USE_BATCHING
  mvPosition = batchingMatrix * mvPosition;
#endif
#ifdef USE_INSTANCING
  mvPosition = instanceMatrix * mvPosition;
#endif
vec4 bendWorld = modelMatrix * mvPosition;
bendWorld.xyz += bendOff(bendWorld.xyz);
mvPosition = viewMatrix * bendWorld;
gl_Position = projectionMatrix * mvPosition;
`;

export function patchBend(mat) {
  const prev = mat.onBeforeCompile;
  mat.onBeforeCompile = (shader, r) => {
    if (prev) prev(shader, r);
    Object.assign(shader.uniforms, bendU);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\n' + HEAD)
      .replace('#include <project_vertex>', PROJECT)
      .replace('#include <worldpos_vertex>', `#include <worldpos_vertex>
#if defined( USE_ENVMAP ) || defined( DISTANCE ) || defined ( USE_SHADOWMAP ) || defined ( USE_TRANSMISSION ) || NUM_SPOT_LIGHT_COORDS > 0
  worldPosition.xyz += bendOff(worldPosition.xyz);
#endif`);
  };
  mat.customProgramCacheKey = () => 'bend' + (mat.userData.key || '');
  return mat;
}

function fit(f, fd, D) {
  let A = 0, B = 0, C = 0, r1 = 0, r2 = 0;
  const f0 = f(D), d0 = fd(D);
  for (let d = 10; d <= 230; d += 16) {
    const v = f(D + d) - f0 - d0 * d;
    const d2 = d * d, d3 = d2 * d;
    A += d2 * d2; B += d2 * d3; C += d3 * d3; r1 += d2 * v; r2 += d3 * v;
  }
  const det = A * C - B * B;
  return [(r1 * C - r2 * B) / det, (A * r2 - B * r1) / det];
}

export function updateBend(D) {
  const [x2, x3] = fit(roadX, roadXd, D);
  const [y2, y3] = fit(roadY, roadYd, D);
  bendU.uCX2.value = x2; bendU.uCX3.value = x3;
  bendU.uCY2.value = y2; bendU.uCY3.value = y3;
  return { x2, x3, y2, y3 };
}

/** The sideways bend (metres) at distance d ahead, the same formula as the shader. */
export const bendX = (d) => bendU.uCX2.value * d * d + bendU.uCX3.value * d * d * d;
export const bendY = (d) => bendU.uCY2.value * d * d + bendU.uCY3.value * d * d * d;

export function bendDepth() {
  const m = new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking });
  return patchBend(m);
}
