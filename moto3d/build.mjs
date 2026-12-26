import { build } from 'esbuild';
import { mkdirSync, copyFileSync, statSync } from 'node:fs';

mkdirSync('../assets/moto3d', { recursive: true });
await build({
  entryPoints: ['src/main.js'],
  bundle: true,
  minify: !process.env.DEBUG_BUILD,
  format: 'iife',
  target: ['chrome80'],
  outfile: '../assets/moto3d/moto3d.js',
  legalComments: 'none',
});
copyFileSync('index.html', '../assets/moto3d/index.html');
console.log('moto3d.js', (statSync('../assets/moto3d/moto3d.js').size / 1024).toFixed(0), 'KB');
