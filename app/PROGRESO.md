# Por dónde vamos (31-12-2026)

## 0.8: jugar juntos y monstruos nuevos
- **Jugar juntos** en la misma red, con cualquier aparato (tele, teléfono, Windows, Mac, Linux): Menú → Jugar juntos. En uno se abre la isla; en los demás aparece en la lista. Hasta 6. Quien abre la isla decide si las visitas construyen y puede sacar a alguien. Las visitas ven y cambian la casa de quien invita; la suya queda guardada aparte. Cada cual lleva su propia historia, estrellas y monedas.
- Todos los aparatos deben tener la misma versión: si no, la isla sale en la lista pero no deja entrar.
- Comprobado con dos partidas a la vez en Windows (`RED=anfitrion` y `RED=visita` en `dev/juego.dart`): 23 comprobaciones, y al final la casa es idéntica en las dos.
- Falta probarlo entre aparatos distintos (tele con computador, tele con tele, teléfono). `RED=mirar` entra en la primera isla que encuentre sin tocar nada: sirve para eso. En Windows, quien abre la isla debe aceptar el aviso del cortafuegos.
- **Tizón, el fénix y la víbora** son nuevos, más temibles: `tools/blender/build_dragon.py`, `build_phoenix.py` y `build_viper.py`. Diseños propios.

## 0.4 a 0.7: la historia completa
Portales a seis mundos, espada y escudo por pedazos, armadura maldita y bruja (0.4 y 0.5); muralla, refugio, batalla y rapto de Stella (0.6); monedas y tiendas de Don Caracol (0.6.1); duelo con el fénix, víbora y los dos finales, con minijuegos (0.7).
Los finales se repiten hablando con Stella.

- El modelo del bloque «Agua» es el que antes era hielo (`water_ice`); el hielo macizo es `ice`. Sus dibujos se retocaron directamente en `assets/textures/blocks.webp` y `assets/world/blocks.json`: antes de volver a generarlos con `tools/content/block-textures.ts`, llevarlos allí.
- Fluidez en la tele: 43 a 47 fps en el pueblo con la 0.6.1 (la meta es 50 o más). Falta medir la 0.7 y la 0.8. Las versiones de prueba lo apuntan cada medio minuto: `adb logcat -d | grep ritmo`.
- Poner y quitar bloques con el mando se corrigió en la 0.5.1; falta confirmarlo con el mando de verdad.

La versión Flutter nativa **se juega entera**: creador con nombre, historia, vecinos y misiones, construcción, muebles, casas hechas,
sentarse, música, ambiente, pasos, efectos y guardado (también el último punto de control o zona). La versión web (`../Jugar.bat`) sigue siendo la referencia hasta probar esta en la tele con una persona.

## Comprobado
- Núcleo: `cd packages/core && dart test`. Capas: `flutter test test/architecture_test.dart`.
- Partida completa en Windows con `dev/juego.dart`, que juega sola con teclas de verdad, hace 19 comprobaciones y guarda capturas.
  Otras partidas: `RETOMA=1` (continúa en la torre), `TIENDA=1`, `MUNDOS=1` y `MUNDOS=2`, `AVENTURA=1`, `ASEDIO=1`, `FINAL=luna` y `FINAL=nido`.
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
- Android, comprobado en el `.aab`: nivel 36, 64 bits, bibliotecas alineadas a 16 KB, permiso de internet solo para la red de casa (desde la 0.8), icono adaptable y rótulo de tele.
- Falta en Google Play: clave de publicación (`android/key.properties`), política de privacidad en una página web (contar que la red local lleva el nombre y el aspecto del personaje a los otros aparatos, y nada sale de casa), capturas de teléfono y tele, textos, formularios de contenido y de público infantil, y subir `versionCode` en cada envío. Las cuentas personales nuevas necesitan una prueba cerrada con 12 personas durante 14 días.
- App Store: iconos hechos; hace falta un Mac para compilar y probar.

## Falta
1. Probar en la tele y ajustar.
2. Retirar el código web duplicado (`../src`), pasando a `../tools` lo que genera el contenido (`src/world/{layout,rules,terrain}`),
   y actualizar `../README.md`, `../Jugar.bat` y `../package.json`.
3. Compilar en Linux y Mac.
