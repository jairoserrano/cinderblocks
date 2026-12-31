# Cinderblocks (Flutter)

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
- Google Play: `flutter build appbundle --release`. Se firma con la clave que indique `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`; nunca va al repositorio); sin ese archivo se firma con la de pruebas y la tienda lo rechaza. Las imágenes de la ficha están en `tienda/`.
- Iconos y rótulos: capturas de `dev/mundo.dart` con `LIENZO` y `../tools/content/icons.py`, que los hace para todas las plataformas.
- Cómo está hecho: `ARCHITECTURE.md`. Estado y pruebas: `PROGRESO.md`.
