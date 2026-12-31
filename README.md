# Cinderblocks

Juego web 3D de bloques: crea tu personaje y explora la isla.

Hay dos versiones: la **web** (esta carpeta) y la **nativa en Flutter** (`app/`), para Android TV, teléfono, Windows, Linux y Mac.
El estado de la nativa está en `app/PROGRESO.md` y cómo está hecha, en `app/ARCHITECTURE.md`.

## Jugar a la versión web
Haz doble clic en `Jugar.bat` (requiere Node.js), o ejecuta `npm install` y `npm run dev`.

| Acción | Teclado / ratón | Táctil |
|---|---|---|
| Moverse | WASD o flechas | Palanca izquierda |
| Correr | Shift | Palanca a tope |
| Saltar | Espacio | Botón derecho |
| Mirar | Arrastrar | Arrastrar |
| Zoom | Rueda | |
| Gestos | 1 a 4 | Botones |
| Pausa | Esc | Botón |

## Desarrollo
- `src/data/catalog.ts`: skins, colores y nombres de accesorios.
- `src/avatar`, `src/world`, `src/ui`, `src/player`: módulos; sus contratos están en `src/types.ts`.
- `tools/blender/*.py`: modelos. Se regeneran con `npm run models` (Blender 5.1).
- Pruebas: `node --experimental-strip-types dev/player-test.mjs`, `node dev/world-check.mjs` y, con `npx vite --port 5180` abierto, `node dev/game-test.mjs`.
- `npm run build` genera `dist/`, que se puede publicar en cualquier hosting estático.

## Licencia
MIT (`LICENSE`). La fuente Fredoka lleva la suya, SIL Open Font License (`app/assets/fonts/OFL.txt`).
