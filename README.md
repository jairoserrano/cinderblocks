# Cinderblocks

**El juego que estoy haciendo con mi hija.**

![La isla de Cinderblocks](app/tienda/grafico-1024x500.png)

Cinderblocks nació de mirar juntos los juegos que más le gustan de su teléfono y preguntarnos cómo sería uno que reuniera lo mejor de todos, hecho a su manera: crear un personaje con su propio estilo, tener una casa y decorarla, construir lo que se le ocurra y recorrer una isla llena de color sin que nadie la apure.

Es un proyecto de **vibecoding**: contamos con nuestras palabras lo que imaginamos, una inteligencia artificial nos ayuda a convertirlo en código, lo probamos en la tele de la casa y volvemos a empezar. Ella manda en lo divertido; yo me encargo de que funcione.

Como papá, tenía claras tres cosas: sin anuncios, sin compras y sin chat con desconocidos. Lo demás lo decidimos jugando.

Lo comparto con licencia abierta por si a otra familia le sirve para inventar el suyo. Ha sido nuestra manera de pasar tiempo juntos y de descubrir que los juegos no solo se juegan: también se hacen.

## El proyecto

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
