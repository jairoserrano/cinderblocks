# Por dónde vamos (31-12-2026)

La versión Flutter nativa **se juega entera**: creador con nombre, historia, vecinos y misiones, construcción, muebles, casas hechas,
sentarse, música, ambiente, pasos, efectos y guardado (también el último punto de control o zona). La versión web (`../Jugar.bat`) sigue siendo la referencia hasta probar esta en la tele con una persona.

## Comprobado
- Núcleo: `cd packages/core && dart test`. Capas: `flutter test test/architecture_test.dart`.
- Partida completa en Windows con `dev/juego.dart`, que juega sola con teclas de verdad, hace 19 comprobaciones y guarda capturas.
  Con `RETOMA=1` comprueba que se continúa en la torre.
  Se pasa con teclado (calidad alta), con mando de tele (`TV=1`, baja) y con pantalla de teléfono (`PANTALLA=800x360`, media).

      flutter build windows --profile -t dev/juego.dart
      VISOR_OUT=<carpeta> CALIDAD=low TV=1 build/windows/x64/runner/Profile/cinderblocks.exe

  La partida de la prueba va en memoria: no toca la guardada.
- Personajes anime (desde la `v0.2`): las cuatro partidas automáticas pasan en calidad alta, media y baja, y se han revisado con `dev/personajes.dart` peinados, faldas, sombreros, gafas y espalda, de pie, corriendo, saltando, sentados y acostados.
  La versión anterior a este cambio es la etiqueta `v0.1`.

## Sin comprobar
- Velocidad y memoria en la tele con los personajes anime: lo medido abajo es de la `v0.1`.
- En la tele: que todo el juego se maneje bien con su control (ya se ha jugado y va fluido, ver «Medido»).
- Mando de juego con un mando real, en cualquier plataforma. Sonido: se comprueba que suena y se mide (volumen, afinación, repetición sin costura), pero nadie lo ha escuchado.
- Un teléfono de verdad. Linux, macOS e iOS no se han compilado: hacen falta esos sistemas (iPhone y Mac necesitan un Mac).

## Medido en la tele
- Teles: 192.168.88.32 y 192.168.88.3, puerto 5555; mismo modelo TCL, Android 12, armv7, 1080p.
- 31-12, juego completo en una partida real: 53 a 60 fps, un tirón de 50 ms en unos 750 fotogramas, 182 MB de memoria.
- 30-12, isla sola, plaza / casa:
- Sombreador propio sin sombras a x1 con msaa: 60 / 61 fps. Con sombras: 23 / 29 a x1; 31 / 45 a x0.75. PBR sin sombras a x0.75: 36 / 45.
- Por eso `Quality.low` (la de la tele) no lleva sombras proyectadas, solo manchas bajo los personajes.

## Para las tiendas
Nombre: Cinderblocks (antes Iriblocks). Identificador en todas: `dev.jairoserrano.cinderblocks`. Licencia MIT.
- Android, comprobado en el `.aab`: nivel 36, 64 bits, bibliotecas alineadas a 16 KB, sin permiso de internet, icono adaptable y rótulo de tele.
- Falta en Google Play: clave de publicación (`android/key.properties`), política de privacidad en una página web, capturas de teléfono y tele, textos, formularios de contenido y de público infantil, y subir `versionCode` en cada envío. Las cuentas personales nuevas necesitan una prueba cerrada con 12 personas durante 14 días.
- App Store: iconos hechos; hace falta un Mac para compilar y probar.

## Falta
1. Probar en la tele y ajustar.
2. Retirar el código web duplicado (`../src`), pasando a `../tools` lo que genera el contenido (`src/world/{layout,rules,terrain}`),
   y actualizar `../README.md`, `../Jugar.bat` y `../package.json`.
3. Compilar en Linux y Mac.
