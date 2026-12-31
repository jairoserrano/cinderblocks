# Iriblocks (Flutter)

Una isla de bloques para explorar, construir y decorar. Android TV, teléfono, Windows, Linux, macOS e iOS.

| Acción | Teclado y ratón | Mando de juego | Control de la tele | Dedo |
|---|---|---|---|---|
| Caminar | WASD o flechas | Palanca izquierda | Flechas | Lado izquierdo |
| Mirar | Arrastrar | Palanca derecha | Sigue sola | Lado derecho |
| Saltar | Espacio | A | OK | Botón |
| Hablar, sentarse, usar | E | X | OK, cerca de alguien o de un mueble | Botón amarillo |
| Construir | B | Y | Volver, Construir | Botón Construir |
| Poner / quitar | Clic / clic derecho | RT / LT | OK | Tocar |
| Todas las piezas | I | Cruceta arriba | Volver | Botón de cuadritos |
| Menú | Esc | Start | Volver | Botón de rayas |

- Instalar en las teles: `flutter build apk --profile --target-platform android-arm` y `dev/instalar-teles.sh 192.168.88.32 192.168.88.3`. No actualiza si alguien está jugando; con `--esperar`, lo hace cuando termine.
- Windows: `flutter build windows --release`; el juego queda en `build/windows/x64/runner/Release`.
- Cómo está hecho: `ARCHITECTURE.md`. Estado y pruebas: `PROGRESO.md`.
