# Por dónde vamos (31-12-2026)

Versión actual: **0.10.0** (`v0.10` en GitHub). Se juega entera: creador, pueblo, vecinos y misiones, construcción y casa, los seis mundos con sus retos, gatitos y jefes, la historia con sus dos finales, tiendas, monturas, juego en red, música y guardado. Lo que se puede hacer, contado para quien juega, está en `../README.md`.

| Aparato | Versión | Estado |
|---|---|---|
| Dos teles TCL (Android 12, 32 bits, 1080p) | 0.10.0 | Instalada; sin abrir todavía. Con versiones anteriores ya se ha jugado |
| POCO X6 Pro (Android 16) | 0.10.0 | Instalada y abre bien |
| Galaxy A07 | 0.10.0 | Instalada y abre bien. Se instaló abriendo el APK desde «Mis archivos», porque por cable no dejaba |
| Windows 11 | 0.10.0 | Probada entera con partidas automáticas |
| Linux, macOS, iOS | | Sin compilar: hacen falta esos sistemas (iPhone y Mac necesitan un Mac) |

## Comprobado en la 0.10
- Núcleo: 122 pruebas (`cd packages/core && dart test`). Capas y arranque: 5 (`flutter test`). Sin errores ni avisos en `dart analyze lib dev packages/core`.
- 14 partidas automáticas en Windows, 240 comprobaciones, y una de dos jugadores a la vez, 23 más: al final la casa es idéntica en las dos.
- Un jugador automático bueno gana a cada jefe en 40 a 75 segundos.

## Sin comprobar
- Las peleas con una persona: si son fáciles o difíciles de más.
- Fluidez de la 0.7 en adelante en la tele y en el Galaxy A07. Las versiones de prueba lo apuntan cada medio minuto: `adb logcat -d | grep ritmo`.
- Jugar juntos entre aparatos distintos (tele con computador, tele con tele, teléfono).
- Mando de juego de verdad, en cualquier plataforma; sobre todo poner y quitar bloques, que se corrigió en la 0.5.1.

## Falta
1. Probar lo de arriba y ajustar.
2. Preparar las tiendas (más abajo).
3. Retirar el código web duplicado (`../src`), pasando a `../tools` lo que genera el contenido (`src/world/{layout,rules,terrain}`), y actualizar `../README.md`, `../Jugar.bat` y `../package.json`.
4. Compilar en Linux y Mac.

## Cómo se prueba
`dev/juego.dart` juega solo, con teclas de verdad, comprueba cada paso y guarda capturas. La partida de la prueba va en memoria: no toca la guardada.

    flutter build windows --profile -t dev/juego.dart
    VISOR_OUT=<carpeta> CALIDAD=low TV=1 build/windows/x64/runner/Profile/cinderblocks.exe

| Variable | Qué prueba |
|---|---|
| (ninguna) | El pueblo: creador, misiones, construir y casa |
| `RETOMA=1` | Continuar una partida a medias, en la torre |
| `RASGOS=1` | Un chico con barba hecho solo con las flechas, y los cuatro vecinos hombres |
| `TIENDA=1` | Monedas y tiendas |
| `AVENTURA=1`, `MUNDOS=1`, `MUNDOS=2` | Mundos, retos y gatitos |
| `ASEDIO=1` | Muralla, batalla y rapto |
| `FINAL=luna`, `FINAL=gruta` | La luna con su elección, y la cueva con el final |
| `JEFES=tragamar,alba` | Reta a esos jefes, les gana peleando, los monta y se baja |
| `RED=anfitrion`, `RED=visita` | Dos partidas a la vez. `RED=mirar` entra en la primera isla que encuentre sin tocar nada: sirve para probar con otro aparato |
| `TV=1`, `CALIDAD=low`, `PANTALLA=800x360` | Control de la tele, calidad y pantalla de teléfono; se suman a las demás |

Para mirar de cerca: `dev/personajes.dart` (personajes y ropa), `dev/aventura.dart` (mundos; con `MUNDO=jefes`, los jefes), `dev/mundo.dart` y `dev/casa.dart`.

## Medido en la tele
- 0.6.1, pueblo: 43 a 47 fps (la meta es 50 o más).
- 0.1, juego completo en una partida real: 53 a 60 fps, un tirón de 50 ms en unos 750 fotogramas, 182 MB de memoria.
- Isla sola, plaza / casa. Sombreador propio sin sombras a x1 con msaa: 60 / 61 fps. Con sombras: 23 / 29 a x1; 31 / 45 a x0.75. PBR sin sombras a x0.75: 36 / 45.
- Por eso `Quality.low` (la de la tele) no lleva sombras proyectadas, solo manchas bajo los personajes.

## Para las tiendas
Nombre: Cinderblocks (antes Iriblocks). Identificador en todas: `dev.jairoserrano.cinderblocks`. Licencia MIT.
- Android, comprobado en el `.aab`: nivel 36, 64 bits, bibliotecas alineadas a 16 KB, permiso de internet solo para la red de casa (desde la 0.8), icono adaptable y rótulo de tele.
- Falta en Google Play: clave de publicación (`android/key.properties`), política de privacidad en una página web (contar que la red local lleva el nombre y el aspecto del personaje a los otros aparatos, y nada sale de casa), capturas de teléfono y tele (los textos están en `tienda/ficha.md`), formularios de contenido y de público infantil, y subir `versionCode` en cada envío. Las cuentas personales nuevas necesitan una prueba cerrada con 12 personas durante 14 días.
- App Store: iconos hechos; hace falta un Mac para compilar y probar.

# Versión por versión

## 0.10: un jefe en cada mundo, y a pasear con ellos
- Siete jefes: **Tizón** (el pueblo), **Tragamar** (arrecife), **Alba** (volcán), **Mandrok** (selva, un mono terrorífico), **Sisi** (luna), **Ventisca** (cumbre) y **Malva**, la bruja, en su cueva (el mundo que hasta la 0.9 era el nido de Tizón).
- Barra de salud arriba, y cada golpe quita una cantidad al azar que se ve saltar sobre el jefe. Tras tres a cinco ataques se cansa: ahí se le pega. Los ataques avisan en rojo en el suelo; las ondas se saltan. Cuatro corazones; si se acaban, se respira y se sigue.
- Hay que ganarle al jefe de un mundo para que se abra el portal siguiente. Luego se hace amigo: se le puede **montar** (hablándole, o Menú → Monturas) y retarlo otra vez. Vuelan Tizón, Alba, Sisi y la escoba de Malva; Tragamar nada; Mandrok y Ventisca corren y saltan.
- La selva es más selva: ceibas gigantes, lianas, helechos, bambú, ruinas y un trono de piedra. La cueva de la bruja es una cara por fuera y su casa por dentro.
- Los hombres tienen la barbilla más corta y redondeada.
- Partidas guardadas de antes: conservan a los amigos que ya tenían; quien ya había terminado vuelve al último mundo con la bruja por vencer.
- La 0.10 no juega en red con versiones anteriores.

## 0.9: rasgos de chico y el fénix de leyenda
- **Chica o Chico** arriba del todo en el creador. El chico tiene otra cabeza (mandíbula, barbilla, ceja y nariz), ojos más bajos sin pestañas, cejas gruesas y sin rubor; puede llevar bigote, perilla o barba. Dos peinados nuevos: «Muy corto» y «Tupé».
- Don Tomás, el Profe Musgo, el Capitán Nube y Pixel ya tienen rasgos de hombre. Las partidas guardadas siguen como estaban: quien no trae rasgos, es chica.
- Los trajes y la ropa de la tienda no cambian los rasgos ni la barba; a un chico tampoco el pelo, y donde había falda le ponen pantalón.
- **Alba** es nueva: cabeza de águila, plumas una a una de granate a oro y una cola larga que ondea al volar y descansa al posarse (`tools/blender/build_phoenix.py`).
- La 0.9 no juega en red con la 0.8: el aspecto lleva datos nuevos. Hay que actualizar todos los aparatos.

## 0.8: jugar juntos y monstruos nuevos
- **Jugar juntos** en la misma red, con cualquier aparato (tele, teléfono, Windows, Mac, Linux): Menú → Jugar juntos. En uno se abre la isla; en los demás aparece en la lista. Hasta 6. Quien abre la isla decide si las visitas construyen y puede sacar a alguien. Las visitas ven y cambian la casa de quien invita; la suya queda guardada aparte. Cada cual lleva su propia historia, estrellas y monedas.
- Todos los aparatos deben tener la misma versión: si no, la isla sale en la lista pero no deja entrar.
- **Tizón, el fénix y la víbora** son nuevos, más temibles: `tools/blender/build_dragon.py`, `build_phoenix.py` y `build_viper.py`. Diseños propios.

## 0.4 a 0.7: la historia completa
- Portales a seis mundos, espada y escudo por pedazos, armadura maldita y bruja (0.4 y 0.5); muralla, refugio, batalla y rapto de Stella (0.6); monedas y tiendas de Don Caracol (0.6.1); duelo con el fénix, víbora y los dos finales, con minijuegos (0.7). Los finales se repiten hablando con Stella.
- El modelo del bloque «Agua» es el que antes era hielo (`water_ice`); el hielo macizo es `ice`. Sus dibujos se retocaron directamente en `assets/textures/blocks.webp` y `assets/world/blocks.json`: antes de volver a generarlos con `tools/content/block-textures.ts`, llevarlos allí.

## 0.1 a 0.2
- La 0.1 pasó el juego de la web a Flutter. La 0.2 trajo los personajes anime, las faldas y el nombre Cinderblocks.
