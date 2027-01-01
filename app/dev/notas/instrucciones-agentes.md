# Cinderblocks nativo: instrucciones comunes

> Notas de cuando el juego se pasó de la web a Flutter (antes de la 0.1). Se guardan como recuerdo; lo vigente está en `../../ARCHITECTURE.md` y `../../PROGRESO.md`.

Juego de bloques original (tipo Roblox/Minecraft) para una niña de 11 años. Ya existe completo en web (TypeScript + Three.js, en `src`): es la **especificación** de reglas, textos y aspecto. Lo pasamos a Flutter nativo con `flutter_scene`, un solo código para Android (teléfono y TV), iOS, Windows, macOS, Linux y web. El usuario pide: sin código repetido, muy rápido, y una arquitectura que se amplíe sin perder velocidad.

Lee primero `app/ARCHITECTURE.md` y los contratos de tu módulo. Los contratos (clases con `throw UnimplementedError()`) son de otros también: conserva nombres y firmas públicas. Puedes añadir miembros públicos si hacen falta (dilo en tu informe). Si algo del contrato no sirve, resuélvelo de la forma menos invasiva y dilo.

## Aparato más débil: la tele real del usuario
TCL con Android 12, **32 bits (armv7), 2 GB de RAM con ~160 MB libres, Mali-G57, 1080p**, mando a distancia. Medido ahí con la isla entera: calidad de PC 12 fps; sin sombras proyectadas y al 70 % de resolución, 45-61 fps. Manda el coste por píxel: materiales sencillos, poca transparencia superpuesta, nada de efectos de pantalla. El hilo de interfaz también cuenta: 8 personajes animados suman unos 15 ms de CPU por frame, así que cuantos menos nodos y piezas por personaje, mejor. Lo que dependa de potencia sale de `Quality` (`app/lib/scene/quality.dart`).

## Entorno
- Windows, Git Bash. Flutter 3.50.4 / Dart 3.14.4 en el PATH. `package:flutter/material.dart` está retirado: se usa `package:material_ui/material_ui.dart`.
- No es un repositorio git. No hagas commits ni crees repositorios.
- Un hook reescribe algunos comandos de shell. Si te niegan uno que contiene `ls`, reenvía una vez exactamente la versión reescrita; si se vuelve a negar, usa Glob/Read/Grep o `find`.
- No uses `python - <<EOF` en Git Bash (se cuelga). Usa node para scripts cortos.
- Motor: fuente en `<caché de pub>/flutter_scene-0.25.1/lib`, guías en `SCRATCH/fs/skills/*`. Ejemplo que ya funciona (instancias, terreno, sombras, niebla): `SCRATCH/spike/lib/main.dart`. SCRATCH = una carpeta temporal.

## Cómo se comprueba
- Núcleo: `cd app/packages/core && dart test test/tu_archivo_test.dart` y `dart analyze` (segundos). Pruebas concretas de comportamiento, incluido datos dañados al cargar.
- Vista: tienes un **laboratorio** propio, `SCRATCH/lab-<nombre>`: proyecto Flutter para Windows cuyas carpetas lib, assets, dev y packages son enlaces a las del proyecto real. Escribe un visor en `app/dev/<nombre>.dart` y compila ahí: `cd SCRATCH/lab-<nombre> && flutter build windows --profile -t dev/<nombre>.dart`. La primera compilación tarda unos 5 minutos (compila shaders); lánzala pronto y en segundo plano, y las siguientes son rápidas. Ejecutable: `build/windows/x64/runner/Profile/spike.exe`. Que el visor guarde capturas PNG en una carpeta de SCRATCH (mira cómo lo hace el spike con `out_io.dart`), escriba tiempos y se cierre solo. **Mira las capturas** con Read y compáralas con el juego web; no des por bueno lo que no has visto.
- No borres la carpeta de un laboratorio de forma recursiva: contiene enlaces a los archivos reales.
- El ordenador es compartido con otros agentes: una sola compilación tuya a la vez, nada de bucles largos, scripts de alrededor de un minuto. Parte lo lento en trozos independientes y lánzalos juntos en una misma llamada.
- Para solo los procesos que tú inicies, por su id.
- No toques la tele del usuario ni emuladores: de eso me encargo yo.

## Reglas
- Edita solo los archivos de tu módulo. Si necesitas algo de otro, dilo en el informe.
- No borres nada que no hayas creado sin mirarlo; si contiene algo que no se haya mencionado, no lo borres y dilo.
- Textos del juego en español, cálidos y claros para una niña de 11 años. Comentarios en español, solo donde expliquen un porqué. Nada de comentarios que repitan el código.
- Código compacto y legible, sin capas de adorno ni opciones que nadie usa. `dart format` (ancho 160).
- En `update`: sin listas, closures, matrices ni cadenas nuevas. En datos: tipos simples y búferes reutilizados.
- No envíes a ningún servicio externo datos del usuario ni del proyecto.
- No lances otros agentes.

## Motor: lo que ya sabemos
**Los materiales se piden siempre a `app/lib/scene/materials.dart`** (`matte`, `adopt`, `tinted`, `setColor`) y los colores a `scene/color.dart`; nunca construyas un `PhysicallyBasedMaterial` ni leas sus campos por tu cuenta: por dentro cambiarán a un sombreador más barato. Colores en lineal (hay que convertir sRGB). `package:vector_math/vector_math.dart` (32 bits). Triángulos antihorarios; los modelos miran a +Z. Asigna transformaciones enteras (`node.localTransform = m`, `node.position = v`), mutar el valor devuelto no surte efecto; `mutateLocalTransform` evita crear matrices. `clone()` comparte materiales: para cambiar color por personaje hay que darle materiales propios. `InstancedMesh(geometry:, material:)..addInstance(matrix, color:)` en un `InstancedMeshComponent`. `node.shadowStatic = true` en cada nodo con malla que no se mueva. `MeshGeometry.fromArrays(positions, normals, texCoords, colors, indices, storage)`. `depthLayer` para calcomanías. `scene.toImage(w, h)` para retratos. `loadScene('assets/models/x.glb')`: los `.glb` se compilan en `hook/build.dart`. Texturas: `Texture2D.fromImage/fromPixels/fromAsset`.

## Informe final
Breve: qué hiciste, qué añadiste al contrato, qué comprobaste de verdad (con números y qué capturas viste), y qué quedó mal, dudoso o sin comprobar. Sin adornos.
