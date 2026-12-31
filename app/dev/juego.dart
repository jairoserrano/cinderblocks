import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:cinderblocks/game/controls.dart';
import 'package:cinderblocks/game/game.dart';
import 'package:cinderblocks/game/hud.dart';
import 'package:cinderblocks/game/saves.dart';
import 'package:cinderblocks/main.dart';
import 'package:cinderblocks/scene/quality.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'visor.dart';

typedef _K = (LogicalKeyboardKey, PhysicalKeyboardKey);
const _up = (LogicalKeyboardKey.arrowUp, PhysicalKeyboardKey.arrowUp), _down = (LogicalKeyboardKey.arrowDown, PhysicalKeyboardKey.arrowDown);
const _left = (LogicalKeyboardKey.arrowLeft, PhysicalKeyboardKey.arrowLeft), _right = (LogicalKeyboardKey.arrowRight, PhysicalKeyboardKey.arrowRight);
const _ok = (LogicalKeyboardKey.select, PhysicalKeyboardKey.select), _enter = (LogicalKeyboardKey.enter, PhysicalKeyboardKey.enter);
const _e = (LogicalKeyboardKey.keyE, PhysicalKeyboardKey.keyE), _b = (LogicalKeyboardKey.keyB, PhysicalKeyboardKey.keyB);
const _i = (LogicalKeyboardKey.keyI, PhysicalKeyboardKey.keyI), _esc = (LogicalKeyboardKey.escape, PhysicalKeyboardKey.escape);

/// Juega sola pulsando teclas de verdad y guarda capturas: comprueba la partida entera, no solo una escena.
/// VISOR_OUT, CALIDAD, TV=1 (mando de la tele) y PANTALLA=800x360 (teléfono, con el dedo).
/// Con RETOMA=1 solo comprueba que se continúa donde se dejó. La partida va en memoria: no toca la guardada en este equipo.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  FlutterError.onError = (d) => log('ERROR ${d.exceptionAsString()}\n${d.stack.toString().split('\n').take(12).join('\n')}');
  final resume = Platform.environment['RETOMA'] == '1';
  if (resume) await SharedPreferencesAsync().setString('partida', SaveData(introSeen: true, place: const {'checkpoint': 2}).encode());
  final tv = Platform.environment['TV'] == '1', capture = GlobalKey(), times = <double>[];
  SchedulerBinding.instance.addTimingsCallback((ts) => times.addAll(ts.map((f) => f.buildDuration.inMicroseconds / 1000)));
  final sw = Stopwatch()..start();
  final game = Game(
    quality: Quality.of(QualityTier.values.byName(Platform.environment['CALIDAD'] ?? 'high')),
    controls: Controls(tv: tv),
    volume: 0,
  );
  final phone = Platform.environment['PANTALLA']?.split('x').map(double.parse).toList();
  Widget app = CinderblocksApp(game: game);
  if (phone != null) {
    final size = Size(phone[0], phone[1]);
    app = SizedBox.fromSize(
      size: size,
      child: MediaQuery(
        data: MediaQueryData(size: size),
        child: app,
      ),
    );
  }
  runApp(
    Center(
      child: RepaintBoundary(key: capture, child: app),
    ),
  );
  await game.load();
  final hud = game.hud;
  log('cargado en ${sw.elapsedMilliseconds} ms, error: ${hud.error.value}');

  Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
  void send(_K k, ui.KeyEventType type) => ui.PlatformDispatcher.instance.onKeyData!(
    ui.KeyData(
      type: type,
      timeStamp: Duration(microseconds: sw.elapsedMicroseconds),
      physical: k.$2.usbHidUsage,
      logical: k.$1.keyId,
      character: null,
      synthesized: true,
    ),
  );
  Future<void> press(_K k, [int hold = 60]) async {
    send(k, ui.KeyEventType.down);
    await wait(hold);
    send(k, ui.KeyEventType.up);
    await wait(90);
  }

  Future<void> back() async {
    if (!tv) return press(_esc);
    // Lo mismo que envía el sistema al pulsar Volver.
    ui.channelBuffers.push('flutter/navigation', const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')), (_) {});
    await wait(90);
  }

  var n = 0;
  Future<void> shot(String name) async {
    await wait(350);
    final p = game.player.pos;
    times.sort();
    final median = times.isEmpty ? '-' : times[times.length ~/ 2].toStringAsFixed(2), worst = times.isEmpty ? '-' : times.last.toStringAsFixed(1);
    log(
      '$name: (${p.x.toStringAsFixed(1)}, ${p.y.toStringAsFixed(1)}, ${p.z.toStringAsFixed(1)}) ${hud.mode.value.name} ui $median / peor $worst ms, foco ${FocusManager.instance.primaryFocus?.debugLabel ?? FocusManager.instance.primaryFocus?.context?.widget.runtimeType}',
    );
    final img = await (capture.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
    await File('${Platform.environment['VISOR_OUT']}/${(++n).toString().padLeft(2, '0')}-$name.png')
        .writeAsBytes((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    times.clear();
  }

  void check(String what, bool ok) => log('${ok ? 'BIEN' : 'FALLA'}: $what');
  final accept = tv ? _ok : _enter;

  while (!hud.drawn.value) {
    await wait(50);
  }
  await wait(600);
  await shot('creador');
  if (resume) {
    await press(accept);
    await wait(900);
    final flag = game.world.island.checkpoints[2].respawn, p = game.player.pos;
    await shot('retoma');
    check('empieza en la torre: ${p.y.toStringAsFixed(1)} m', flag.flatDistance(p.x, p.z) < 0.5 && (p.y - flag.y).abs() < 0.3 && game.player.grounded);
    game.player.teleport(p.x + 9, p.y, p.z);
    await wait(2600);
    check('si cae al agua o al suelo, no pierde la bandera', game.world.checkpoint == 2);
    log('FIN en ${sw.elapsedMilliseconds} ms');
    exit(0);
  }
  if (tv) {
    // Del botón de jugar al nombre, y una letra.
    for (final k in [_left, _left, _ok, _ok]) {
      await press(k);
    }
    await shot('nombre');
    await back();
    check('volver del nombre no sale del creador', hud.mode.value == GameMode.creator);
    await press(_right);
    await press(_right);
  }
  await press(_down);
  await press(accept);
  await shot('creador-pestaña');
  await press(_down);
  await press(accept);
  await shot('creador-elige');
  check('sigue en el creador', hud.mode.value == GameMode.creator);
  game.changeLook(hud.look.value.copyWith(name: 'Luna'));
  game.play();
  check('la primera vez empieza la historia', hud.mode.value == GameMode.intro);
  await wait(1200);
  await shot('intro');
  for (var i = 0; i < introShots.length && hud.mode.value == GameMode.intro; i++) {
    await press(accept);
  }
  check('la historia acaba en la partida', hud.mode.value == GameMode.play);
  await wait(500);
  check('cerrar la historia no abre nada', hud.dialogue.value == null);
  await shot('partida');
  if (phone != null) game.controls.touchMove(0, 1);
  var steps = 0;
  game.events.listen((e) => e is Footstep ? steps++ : null);
  await press(_up, 900);
  if (phone != null) game.controls.touchMove(0, 0);
  await shot('camina');
  check('se oyen los pasos: $steps', steps >= 2 && steps <= 6);

  // Suena todo, aunque con el volumen general a cero para no molestar.
  final first = game.soundStatus;
  await wait(400);
  log('sonido: ${game.soundStatus}');
  int stopped() => '(pausa)'.allMatches(game.soundStatus).length;
  check('la música avanza', first != game.soundStatus && RegExp(r'música \d+ ms;').hasMatch(game.soundStatus));
  game.setMusic(false);
  game.setMuted(true);
  check('se puede apagar todo', stopped() == 3);
  game.setMusic(true);
  game.setMuted(false);
  game.setHidden(true);
  check('si no se ve, calla', stopped() == 3);
  game.setHidden(false);
  check('al volver, suena', stopped() == 0);

  // Con la primera vecina.
  final n0 = game.story.neighbors.first;
  game.player.teleport(n0.pos.x + 1.6, n0.pos.y, n0.pos.z, -1.57);
  await wait(300);
  check('aviso al acercarse: ${hud.prompt.value}', hud.prompt.value?.startsWith('Hablar') ?? false);
  await press(tv ? _ok : _e);
  check('empieza la charla', hud.dialogue.value != null);
  await shot('charla');
  var pages = 0;
  while (hud.dialogue.value != null && pages++ < 12) {
    await press(accept);
  }
  await wait(250);
  check('la charla se cierra y no se reabre ($pages páginas)', hud.dialogue.value == null && pages < 12);
  await shot('mision');

  await back();
  await shot('pausa');
  await press(_down);
  await press(accept);
  await shot('misiones');
  await back();
  check('volver cierra el menú', game.controls.playing);

  // Construir.
  game.player.teleport((Lot.x0 + Lot.x1) / 2, Lot.y + 0.02, (Lot.z0 + Lot.z1) / 2, 0);
  await wait(300);
  if (tv) {
    game.setBuilding(true);
  } else {
    await press(_b);
  }
  check('se abre la construcción', hud.build.value != null);
  await wait(700);
  final before = game.voxels.count;
  if (tv) {
    for (final k in [_ok, _right, _ok, _right, _ok, _up, _ok, _ok]) {
      await press(k);
    }
  } else {
    final v = game.controls.view;
    for (final (x, y) in [(0.5, 0.7), (0.6, 0.7), (0.4, 0.7), (0.5, 0.6)]) {
      game.controls.taps.emit((Offset(v.width * x, v.height * y), false));
      await wait(120);
    }
    game.controls.pointer = Offset(v.width * 0.62, v.height * 0.62);
  }
  check('pone bloques: ${game.voxels.count - before}', game.voxels.count > before);
  await shot('construye');
  tv ? await back() : await press(_i);
  await shot('piezas');
  await press(_right);
  await press(accept);
  await shot('muebles');
  await press(_right);
  await press(accept);
  await shot('casas');
  await back();
  game.placePrefab(game.prefabs.first.id);
  await wait(900);
  await shot('casa');
  game.setBuilding(false);

  // Sentarse en lo primero que haya.
  for (final f in game.furniture.items.values) {
    if (f.def.action != FurnitureAction.sit) continue;
    final b = game.furniture.seat(f.uid, game.player.pos)!.spot;
    game.player.teleport(b.x, b.y, b.z, b.yaw);
    await wait(300);
    await press(tv ? _ok : _e);
    break;
  }
  check('sentada: ${hud.prompt.value}', hud.prompt.value == 'Levantarte');
  await wait(400);
  await shot('sentada');
  await press(_up, 200);
  check('caminar la levanta', hud.prompt.value != 'Levantarte');
  await wait(900);
  await shot('en-casa');

  game.suspend();
  await wait(100);
  final saved = await Saves.read();
  check(
    'se guarda la casa',
    jsonEncode([saved.blocks, saved.furniture]) == jsonEncode([game.voxels.serialize(), game.furniture.serialize()]) && game.voxels.count > 50,
  );
  check('se guarda el nombre y la historia', saved.look.name == 'Luna' && saved.introSeen);
  log('FIN en ${sw.elapsedMilliseconds} ms');
  exit(0);
}
