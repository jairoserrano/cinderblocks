// Copia el juego compilado (dist/) dentro de la app Flutter y declara sus carpetas en pubspec.yaml. Uso: npm run app:sync
import { cpSync, existsSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
const root = path.join(import.meta.dirname, '..'), dist = path.join(root, 'dist'), out = path.join(root, 'app/assets/game');
if (!existsSync(path.join(dist, 'index.html'))) throw new Error('Falta dist/: ejecuta antes npm run build');
rmSync(out, { recursive: true, force: true });
cpSync(dist, out, { recursive: true });
const dirs = ['assets/game/', ...readdirSync(out, { withFileTypes: true, recursive: true }).filter(d => d.isDirectory())
  .map(d => path.relative(path.join(root, 'app'), path.join(d.parentPath, d.name)).replaceAll('\\', '/') + '/')].sort();
const spec = path.join(root, 'app/pubspec.yaml'), text = readFileSync(spec, 'utf8');
const next = text.replace(/(# juego:inicio\r?\n)[\s\S]*?( *# juego:fin)/, (_, a, b) => a + dirs.map(d => `    - ${d}\n`).join('') + b);
if (!next.includes('- assets/game/')) throw new Error('pubspec.yaml no tiene las marcas juego:inicio / juego:fin');
writeFileSync(spec, next);
console.log('App actualizada con', dirs.length, 'carpetas');
