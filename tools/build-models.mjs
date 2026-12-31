// Regenera los .glb: npm run models [-- avatar|world]. Usa BLENDER_PATH si Blender no está en la ruta estándar.
import { spawnSync } from 'node:child_process';
import { existsSync, readdirSync } from 'node:fs';
import path from 'node:path';
const root = 'C:/Program Files/Blender Foundation';
const found = existsSync(root) ? readdirSync(root).sort().reverse().map(d => path.join(root, d, 'blender.exe')).find(existsSync) : null;
const blender = process.env.BLENDER_PATH || found || 'blender';
const dir = path.join(import.meta.dirname, 'blender');
const only = process.argv[2];
for (const f of readdirSync(dir).filter(f => /^build_.*\.py$/.test(f) && (!only || f.includes(only)))) {
  console.log('>>', f);
  const r = spawnSync(blender, ['--background', '--factory-startup', '--python-exit-code', '1', '--python', path.join(dir, f)], { stdio: 'inherit' });
  if (r.status !== 0) process.exit(r.status ?? 1);
}
