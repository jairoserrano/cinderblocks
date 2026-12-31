import { defineConfig } from 'vite';

// app/ es el proyecto Flutter: Vite no debe vigilarlo ni analizar la copia del juego que lleva dentro.
export default defineConfig({
  server: { watch: { ignored: ['**/app/**', '**/dist/**', '**/dev/shots/**'] } },
  optimizeDeps: { entries: ['index.html', 'dev/*.html'] },
});
