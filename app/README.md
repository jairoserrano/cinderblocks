# Cinderblocks (Flutter)

Una isla de bloques para explorar, construir y decorar, y seis mundos de aventura. Android TV, teléfono y Windows; preparado para Linux, macOS e iOS, sin compilar todavía. Todo lo que se puede hacer está en `../README.md`.

| Acción | Teclado y ratón | Mando de juego | Control de la tele | Dedo |
|---|---|---|---|---|
| Caminar | WASD o flechas | Palanca izquierda | Flechas | Lado izquierdo |
| Mirar | Arrastrar | Palanca derecha | Sigue sola | Lado derecho |
| Saltar | Espacio | A | OK | Botón |
| Hablar, sentarse, usar | E | X | OK, cerca de alguien o de un mueble | Botón amarillo |
| Golpear con la espada, montar, bajarse | E | X | OK | Botón amarillo |
| Construir | B | Y | Volver, Construir | Botón Construir |
| Poner / quitar | Clic / clic derecho | RT / LT | OK | Tocar |
| Todas las piezas | I | Cruceta arriba | Volver | Botón de cuadritos |
| Girar la pieza / deshacer | R / Z | Pulsar palanca derecha / Select | | Botones |
| Correr | Shift | Palanca a tope | | Palanca a tope |
| Misiones | Q | Start, Misiones | Volver, Misiones | Menú, Misiones |
| Menú | Esc | Start | Volver | Botón de rayas |

En el menú están también Jugar juntos, Gatitos, Viajar y Monturas; los tres últimos aparecen según avanza la historia.

- Instalar en las teles: `flutter build apk --profile --target-platform android-arm` y `bash dev/instalar-teles.sh <ip de la tele>…`. No actualiza si alguien está jugando; con `--esperar`, lo hace cuando termine.
- Instalar en un teléfono: `flutter build apk --release --target-platform android-arm64` y `adb install -r build/app/outputs/flutter-apk/app-release.apk`. Si el teléfono no deja por cable, se copia el APK a Descargas y se abre desde su gestor de archivos.
- Para jugar juntos, todos los aparatos necesitan la misma versión y la misma red. En Windows, quien abre la isla debe aceptar el aviso del cortafuegos.
- Windows: `flutter build windows --release`; el juego queda en `build/windows/x64/runner/Release`.
- Google Play: `flutter build appbundle --release`. Se firma con la clave que indique `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`; nunca va al repositorio); sin ese archivo se firma con la de pruebas y la tienda lo rechaza. Las imágenes de la ficha están en `tienda/`.
- Iconos y rótulos: capturas de `dev/mundo.dart` con `LIENZO` y `../tools/content/icons.py`, que los hace para todas las plataformas.
- Cómo está hecho: `ARCHITECTURE.md`. Estado y pruebas: `PROGRESO.md`.
