# Arquitectura de Cinderblocks

Un solo código en Dart para Android (teléfono y TV), iOS, Windows, macOS, Linux y web. Comprobado en Android y Windows; en los demás falta compilarlo y probarlo.
Motor 3D: `flutter_scene`. Las dependencias van en una sola dirección:

```
ui/  ──▶  game/  ──▶  scene/  ──▶  packages/core
widgets    une todo     dibuja       reglas (Dart puro)
```

| Carpeta | Qué contiene | Puede importar |
|---|---|---|
| `packages/core` | Simulación, reglas, catálogos, guardado. Paquete aparte sin Flutter: `dart test` tarda segundos. | Solo `dart:` |
| `lib/scene` | Dibuja el estado del núcleo con `flutter_scene`. Nunca lo modifica. | `core/`, `flutter_scene`, `dart:ui` |
| `lib/game` | Arranque, bucle, modos, entrada, sonido, guardado. | `core/`, `scene/` |
| `lib/ui` | Widgets. Lee `HudModel`, pide cosas por `GameActions` y pasa ratón y dedos a `Controls`. | `core`, `game/{hud,controls,input_mode}.dart` |
| `assets` | Contenido generado por `../tools` (Blender y `tools/content`). | |

`test/architecture_test.dart` comprueba estas reglas; las del núcleo las impone el propio compilador.

## Cómo se comunican

- **Eventos** (`packages/core/lib/events.dart`): la simulación emite (`StarTaken`, `HomeChanged`…); historia, sonido y avisos escuchan. Nadie llama a nadie directamente.
- **`Obstacle`** (`packages/core/lib/geom.dart`): isla, bloques, muebles y vecinos. Física, cámara y construcción solo conocen esa interfaz.
- **`Visual`** (`scene/visual.dart`): un nodo y un `update(dt)` por sistema.
- **`HudModel`**: `ValueNotifier` por dato. Solo se escribe cuando cambia.
- **Entrada por acciones** (`game/controls.dart`): teclado, ratón, táctil, mando y control de TV producen las mismas acciones. Con un menú abierto (`playing = false`) los mismos botones mueven la selección.
- **Sonido** (`game/sound.dart`): todo se calcula al arrancar en otro hilo, sin archivos (`core/sound`). Escucha eventos y sigue a la cámara. La música tiene su propio interruptor; con la aplicación oculta calla todo.
- **Guardado** (`game/saves.dart`): lo pide `Game` cuando ocurre algo que se conserva; como mucho una escritura por segundo.
- **Construir** (`game/build_mode.dart`): cada aparato apunta a su manera (puntero, cruz central o cursor de celda); las reglas son las mismas (`core/build/builder.dart`).

## Personajes

- Modelos en `assets/models`: `avatar.glb` (cuerpo y faldas), `hair.glb` y `accessories.glb`. Los hace `tools/blender/build_avatar.py`; con `-- cuerpo`, `-- pelo` o `-- accesorios` rehace solo una parte.
- Diez articulaciones (`Joint`, en `core/avatar/animator.dart`), con codos y rodillas. Cada parte se une en una sola malla.
- Contorno de dibujo animado: una copia hinchada y del revés dentro de la misma malla (`MeshMerger.add(swell:)`), sin llamadas de dibujo extra. En calidad baja los vecinos no lo llevan.
- Luz en dos tonos: opción `toon` de `toy.fmat` y `toy_shadow.fmat`.
- Falda: una malla de pie, que se abre con el paso, y otra sentada. Debajo siempre hay un short.
- Pelo: cada peinado tiene variantes según el sombrero (`_free`, `_band`, `_cover`, `_helmet`) y, si es largo, una melena que se mueve.
- Rasgos (`AvatarLook.features`): `Head` o `HeadMan` en `avatar.glb`, con las barbas (`beard_*`) hechas sobre la segunda; el dibujo de la cara cambia con `_Face.man`. Pelos, sombreros y gafas valen para las dos.
- Cara, estampados y brillo del pelo se pintan en una textura por personaje (`scene/avatar/avatar_painter.dart`).
- Para verlos todos juntos: `dev/personajes.dart`.

## Aventura de los mundos

- Reglas en `core/adventure`: `Adventure` lleva capítulos (calma, fiesta, mundos), puentes, retos, chispas, gatitos y dragón. No sabe nada de dibujos.
- Un mundo es una ficha en `worlds.dart` y un relieve en `relief.dart`. De ahí salen, siempre iguales, el suelo (`ground.dart`), los objetos, las chispas y los escondites (`land.dart`).
- Los recorridos de los retos se generan con una semilla y una dificultad (`course.dart`). Tres caídas en el mismo tramo acercan y agrandan sus escalones; seis añaden una bandera (`challenge.dart`). La prueba `adventure_test.dart` genera miles y hace que un jugador simulado los termine.
- `scene/adventure`: de cada mundo se ve siempre el suelo y su silueta; el resto se prepara por piezas, una por frame, al acercarse. Así no hay pantallas de carga.
- La ceniza y la fiesta son dos números (`ash`, `festive`) que leen los materiales del pueblo y el cielo.
- Escenas: `core/adventure/scenes.dart`, con las mismas tomas que la introducción. Para verlo todo de cerca: `dev/aventura.dart`.
- La historia sigue en tres partes de `Adventure`: `adventure_siege.dart` (muralla, batalla y princesa), `adventure_saga.dart` (del rapto a los finales) y `adventure_stage.dart` (qué hace cada personaje en las escenas). Los pasos son enumerados (`SiegeStep`, `SagaStep`) y es lo que se guarda.
- `battle.dart` sirve para todas las peleas: quién es, cuánto aguanta, qué ataques tiene y qué dice cada jefe está en `Foe` (`foes.dart`). No se puede perder: si faltan corazones, se respira y se sigue más despacio. `Fighter` (`test/fighter.dart`) pelea como una persona con más o menos puntería: con él se mide si un jefe es fácil o difícil.
- Cada mundo tiene su jefe (`WorldDef.boss`) y su claro para pelear (`ArenaDef`). `adventure_beasts.dart` lleva a los jefes fuera de la pelea: dónde esperan, el reto, la amistad y las monturas (`Beast`, en `rides.dart`; cómo se monta cada una, en `Foe.saddle`).
- En pantalla, un jefe es una `CreatureView`: `FlyerView` (dragón y fénix), `ViperView` y `BeastView` (piezas articuladas: mono, loba, pez, bruja y escoba). Para verlos: `MUNDO=jefes` en `dev/aventura.dart`.
- De cada objeto, lo que tiene luz propia va en un modelo aparte acabado en `_luz`, y lo que está en penumbra, en `_dentro`.
- Los minijuegos heredan de `Minigame` (`games.dart`).
- Monedas y tiendas: `core/market`. Las monedas solo se ganan jugando.
- Nadar: los bloques con `liquid` no chocan ni paran los rayos si `RayHit.liquids` es false; `Player.water` dice hasta dónde llega el agua.

## Jugar juntos

- Reglas en `core/net`, sin nada de red: mensajes con su propio formato binario (`wire.dart`, `message.dart`), cambios en la casa (`edit.dart`), los demás jugadores (`peer.dart`) y la sala (`room.dart`). Se prueba entero en `net_test.dart`, pasando los mensajes a mano.
- Una partida manda, la de quien abre la isla. Las visitas ponen el bloque al momento y lo piden; quien manda lo acepta o lo corrige, y lo repite a todos en el mismo orden. Por eso la casa acaba igual en todas partes.
- Solo se comparten la casa, los personajes, los gestos y el equipo que llevan. Historia, estrellas, monedas y gatitos son de cada cual.
- `game/lan_io.dart` es la única parte con red: pregunta por UDP (puerto 41587) quién tiene la isla abierta y juega por TCP. No acepta ni busca direcciones de fuera de la red de casa. En la web no hay (`lan_none.dart`).
- `game/together.dart` une la sala con la partida y guarda aparte la casa propia mientras se está de visita: `Together.blocks` y `furniture` son siempre los que se guardan.
- Todo lo que llega se comprueba antes de usarlo: tamaños, números, nombres, piezas que existan y permiso para construir. No hay chat.
- Si cambia el catálogo, cambia `netStamp` y las versiones distintas no se mezclan. Si cambia un mensaje, hay que subir el número de versión que lleva dentro.

## Cómo ampliar

| Para añadir… | Se toca |
|---|---|
| Un bloque | una línea al final de `packages/core/lib/catalog/blocks.dart` y su dibujo en `tools/content/block-textures.ts` |
| Un mueble | una línea en `packages/core/lib/catalog/furniture.dart` y su modelo en `tools/blender/build_furniture.py` |
| Ropa, faldas, pelo, barbas, sombreros | `packages/core/lib/catalog/looks.dart` y `tools/blender/build_avatar.py` |
| Un mundo | una ficha en `core/adventure/worlds.dart`, su relieve en `relief.dart` y su estilo de escalones en `scene/adventure/course_view.dart` |
| Un jefe | su ficha en `core/adventure/foes.dart`, su modelo en `tools/blender/build_beasts.py` y su caso en `scene/adventure/beasts_view.dart` |
| Un gatito | `core/adventure/kittens.dart`, `tools/blender/build_cats.py` y `tools/content/cat_faces.py` |
| Un vecino o misión | `packages/core/lib/catalog/npcs.dart`, `packages/core/lib/story/` |
| Algo de la casa que se comparta | una clase de `Edit` en `core/net/edit.dart` y su caso en `Builder` |
| Otra isla o casa | `tools/content/` (genera JSON y modelos; el juego no cambia) |
| Una pestaña del creador | una entrada en `_tabs` de `ui/creator.dart` |
| Un botón o tecla | una línea en `_presses` de `game/controls.dart` |
| Un sonido | un valor de `Cue` y su receta en `core/sound/synth.dart` |
| Una canción | sus acordes y su melodía en `songs`, en `core/sound/music.dart` |
| Un sonido de lugar | un valor de `Loop` y su volumen según la posición en `core/sound/ambience.dart` |
| Otro tipo de obstáculo | una clase que implemente `Obstacle`, registrada en `game/game.dart` |

## Reglas de velocidad

1. En `update` no se crean objetos: ni listas, ni closures, ni matrices, ni cadenas. Se reutilizan campos.
2. Todo lo repetido va en `InstancedMesh`; los materiales se comparten.
3. Lo que no se mueve lleva `shadowStatic = true` (en cada nodo con malla).
4. Las colisiones se piden por región (`collect`), nunca recorriendo todo.
5. La interfaz no se reconstruye por frame. Lo que cambia cada frame se dibuja con `CustomPaint(repaint:)` o `Transform` acotado.
6. Lo que depende de la potencia del aparato sale de `scene/quality.dart`.
7. Se mide en `--profile`, no en debug.
