import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:cinderblocks/game/controls.dart';
import 'package:cinderblocks/game/game.dart';
import 'package:cinderblocks/game/hud.dart';
import 'package:cinderblocks/game/input_mode.dart';
import 'package:cinderblocks/game/saves.dart';
import 'package:cinderblocks/main.dart';
import 'package:cinderblocks/scene/quality.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../packages/core/test/fighter.dart';
import 'visor.dart';

typedef _K = (LogicalKeyboardKey, PhysicalKeyboardKey);
const _up = (LogicalKeyboardKey.arrowUp, PhysicalKeyboardKey.arrowUp), _down = (LogicalKeyboardKey.arrowDown, PhysicalKeyboardKey.arrowDown);
const _left = (LogicalKeyboardKey.arrowLeft, PhysicalKeyboardKey.arrowLeft), _right = (LogicalKeyboardKey.arrowRight, PhysicalKeyboardKey.arrowRight);
const _ok = (LogicalKeyboardKey.select, PhysicalKeyboardKey.select), _enter = (LogicalKeyboardKey.enter, PhysicalKeyboardKey.enter);
const _e = (LogicalKeyboardKey.keyE, PhysicalKeyboardKey.keyE), _b = (LogicalKeyboardKey.keyB, PhysicalKeyboardKey.keyB);
const _i = (LogicalKeyboardKey.keyI, PhysicalKeyboardKey.keyI), _esc = (LogicalKeyboardKey.escape, PhysicalKeyboardKey.escape);

/// Juega sola pulsando teclas de verdad y guarda capturas: comprueba la partida entera, no solo una escena.
/// VISOR_OUT, CALIDAD, TV=1 (mando de la tele) y PANTALLA=800x360 (teléfono, con el dedo).
/// Con AVENTURA=1 empieza a falta de una estrella y juega la aventura: fiesta, dragón, portal, reto, gatitos y viajes.
/// Con MUNDOS=1 sigue desde el primer mundo a salvo: cruza cada portal, supera un reto, encuentra a los gatitos,
/// prueba sus poderes, se pone la armadura maldita y visita a la bruja.
/// Con ASEDIO=1 empieza con los tres mundos a salvo: levanta la muralla, llama a los vecinos, pelea y conoce a Stella.
/// Con MUNDOS=2 recorre los tres últimos mundos: luna, cumbre y gruta.
/// Con JEFES=tragamar,alba reta a cada uno, le gana, lo monta y se baja.
/// Con FINAL=luna juega del portal de plata a la gran elección; con FINAL=gruta, de ahí al final y los minijuegos. PAPELES=1 = con Stella.
/// Con RASGOS=1 se hace un chico con barba en el creador y sale a ver a los vecinos.
/// Con TIENDA=1 junta monedas, se prueba ropa, compra un pack y lo encuentra en el creador.
/// Con RED=anfitrion abre su isla y con RED=visita entra en ella: hay que lanzar las dos a la vez.
/// Con RED=mirar entra en la primera isla que encuentre, sin tocar nada, y sale: para probar con otro aparato de verdad.
/// Con RETOMA=1 solo comprueba que se continúa donde se dejó. La partida va en memoria: no toca la guardada en este equipo.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  FlutterError.onError = (d) => log('ERROR ${d.exceptionAsString()}\n${d.stack.toString().split('\n').take(12).join('\n')}');
  final resume = Platform.environment['RETOMA'] == '1';
  if (resume) await SharedPreferencesAsync().setString('partida', SaveData(introSeen: true, place: const {'checkpoint': 2}).encode());
  final adventure = Platform.environment['AVENTURA'] == '1';
  if (adventure) await SharedPreferencesAsync().setString('partida', SaveData(introSeen: true, stars: [for (var i = 1; i < 32; i++) i]).encode());
  if (Platform.environment['TIENDA'] == '1' || Platform.environment['RASGOS'] == '1') {
    await SharedPreferencesAsync().setString('partida', SaveData(introSeen: true).encode());
  }
  final net = Platform.environment['RED'], hosting = net == 'anfitrion';
  if (net != null) {
    final look = hosting
        ? const AvatarLook(name: 'Vale', hair: 'hair_long', bottom: 'skirt', hat: 'hat_crown')
        : const AvatarLook(name: 'Lucas', hair: 'hair_spiky', shirtColor: 0xFF8A3D, back: 'back_cape');
    await SharedPreferencesAsync().setString('partida', SaveData(introSeen: true, look: look).encode());
  }
  final hunt = [
    for (final b in (Platform.environment['JEFES'] ?? '').split(','))
      if (BossId.values.asNameMap()[b] case final id?) id,
  ];
  final ending = hunt.isNotEmpty ? 'jefes' : Platform.environment['FINAL'], swap = Platform.environment['PAPELES'] == '1';
  final siege = Platform.environment['ASEDIO'] == '1',
      far = Platform.environment['MUNDOS'] == '2',
      tour = Platform.environment['MUNDOS'] == '1' || far || siege || ending != null;
  if (tour) {
    final done = {
      'wins': [
        for (var i = 0; i < 3; i++) const [1, 0, 0],
      ],
    };
    await SharedPreferencesAsync().setString(
      'partida',
      SaveData(
        introSeen: true,
        stars: [for (var i = 0; i < 32; i++) i],
        adventure: {
          'chapter': 'mundos',
          'worlds': ending != null
              ? {for (final w in WorldId.values) w.name: done}
              : siege || far
              ? {'arrecife': done, 'volcan': done, 'selva': done}
              : {'arrecife': done},
          if (siege)
            'saga': {
              'armor': true,
              'blessed': true,
              'met': true,
              'beaten': ['tragamar', 'alba', 'mandrok'],
            },
          if (!siege && !far && ending == null)
            'saga': {
              'beaten': ['tragamar'],
            },
          if (far)
            'saga': {
              'armor': true,
              'blessed': true,
              'met': true,
              'beaten': ['tizon', 'tragamar', 'alba', 'mandrok', 'sisi'],
              'siege': {'step': 'rescate'},
              'finale': {'step': 'camino'},
            },
          if (ending != null)
            'saga': {
              'armor': true,
              'blessed': true,
              'met': true,
              'beaten': [
                for (final b in BossId.values)
                  if (b != BossId.malva && !hunt.contains(b) && (b != BossId.sisi || ending != 'luna')) b.name,
              ],
              'siege': {'step': 'rescate'},
              if (ending != 'luna') 'finale': {'step': 'camino', 'swapped': swap},
            },
          'kittens': {'momo': 3, 'gotin': 3, 'cuarzo': 3, if (ending != null) 'copo': 3},
          'with': 'momo',
        },
      ).encode(),
    );
  }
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
    // Con varias partidas a la vez, la ventana de atrás pierde la selección: se le devuelve.
    for (var i = 0; i < 8 && (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed || FocusManager.instance.primaryFocus == null); i++) {
      for (final s in const ['inactive', 'resumed']) {
        ui.channelBuffers.push('flutter/lifecycle', const StringCodec().encodeMessage('AppLifecycleState.$s'), (_) {});
      }
      await wait(120);
    }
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

  /// Entra en la tienda que tiene al lado, se prueba lo primero y vuelve a salir sin comprar.
  Future<void> browse(Stall s) async {
    final f = s.counter;
    game.player.teleport(f.x, f.y, f.z, f.yaw + math.pi);
    game.follow.reset(game.player.pos, f.yaw + math.pi);
    await wait(700);
    await shot('ante-tienda');
    check('aviso: ${hud.prompt.value}', hud.prompt.value == 'Tienda de Don Caracol');
    await press(tv ? _ok : _e);
    await wait(500);
    check('tienda abierta con ${hud.shop.value?.packs.length} packs', hud.mode.value == GameMode.shop && hud.shop.value!.packs.isNotEmpty);
    await shot('tienda-abierta');
  }

  if (Platform.environment['RASGOS'] == '1') {
    Rect box(Element e) {
      final b = e.findRenderObject()! as RenderBox;
      return b.localToGlobal(Offset.zero) & b.size;
    }

    Rect? selected() => FocusManager.instance.primaryFocus?.rect;

    Rect? find(String label) {
      Rect? at;
      void read(Element e) {
        if (e.widget case final Text t when t.data == label) at ??= box(e);
        if (at == null) e.visitChildren(read);
      }

      WidgetsBinding.instance.rootElement!.visitChildren(read);
      return at;
    }

    /// Va con las flechas hasta el botón que dice [label] y lo pulsa, como quien usa el control.
    Future<bool> choose(String label) async {
      for (var i = 0; i < 24; i++) {
        final to = find(label), at = selected();
        if (to == null || at == null) return false;
        if (at.contains(to.center)) {
          await press(accept);
          await wait(400);
          return true;
        }
        final d = to.center - at.center;
        await press(d.dy.abs() > 14 ? (d.dy > 0 ? _down : _up) : (d.dx > 0 ? _right : _left));
      }
      return false;
    }

    final girl = hud.look.value;
    check('con flechas se llega a «Chico»', await choose('Chico'));
    check('ahora es un chico: ${hud.look.value.hair}', hud.look.value.isMan && hud.look.value.skinColor == girl.skinColor && hud.look.value.name == girl.name);
    await shot('chico');
    check('se pone un traje', await choose('Pirata'));
    check(
      'y no le cambia los rasgos: ${hud.look.value.hat}',
      hud.look.value.isMan && hud.look.value.hat == 'hat_pirate' && !hud.look.value.bottom.startsWith('skirt'),
    );
    await shot('chico-traje');
    check('se llega a la barba', await choose('Cara') && await choose('Bigote'));
    check('lleva bigote', hud.look.value.beard == 'beard_mustache');
    await shot('chico-bigote');
    check('sale a jugar', await choose('¡Jugar!') && hud.mode.value == GameMode.play);
    await wait(600);
    await shot('chico-jugando');
    for (final id in const ['tomas', 'musgo', 'nube', 'pixel']) {
      final h = game.story.neighbors.firstWhere((n) => n.npc.id == id), yaw = h.npc.home.yaw + math.pi;
      game.player.teleport(h.pos.x - math.sin(yaw) * 2.1, h.pos.y + 0.1, h.pos.z - math.cos(yaw) * 2.1, yaw);
      game.follow.reset(game.player.pos, yaw + 0.5);
      await wait(1300);
      await shot(id);
    }
    game.suspend();
    await wait(300);
    final saved = SaveData.decode(await SharedPreferencesAsync().getString('partida'), math.Random(1)).look;
    check('queda guardado', saved.isMan && saved.beard == 'beard_mustache');
    log('FIN en ${sw.elapsedMilliseconds} ms');
    exit(0);
  }

  if (Platform.environment['TIENDA'] == '1') {
    await press(accept);
    await wait(900);
    final m = game.adventure.market, before = hud.look.value;
    for (final c in m.coins[null]!.take(6)) {
      game.player.teleport(c.x - 1.6, c.y - 0.9, c.z, math.pi / 2);
      game.follow.reset(game.player.pos, math.pi / 2);
      await wait(250);
      if (m.purse == 0) await shot('moneda');
      game.player.teleport(c.x, c.y - 0.9, c.z);
      await wait(250);
    }
    check('monedas: ${hud.coins.value}', hud.coins.value == 6);
    await browse(m.stall(null));
    // Con las flechas, cada pack se prueba al seleccionarlo.
    for (var i = 0; i < hud.shop.value!.packs.length; i++) {
      if (i > 0) await press(_down);
      if (hud.shop.value!.trying != hud.shop.value!.packs[i]) await press(accept);
      await wait(500);
      check('se prueba ${hud.shop.value!.trying?.label}', hud.shop.value!.trying == hud.shop.value!.packs[i]);
      await shot('prueba-${hud.shop.value!.trying?.id}');
    }
    check('probar no cambia nada: ${hud.coins.value} monedas', hud.look.value == before && hud.coins.value == 6);
    await press(accept);
    await press(accept);
    await wait(700);
    await shot('comprado');
    check('comprado: ${hud.owned.value}, quedan ${hud.coins.value}', hud.owned.value.contains('nube') && hud.coins.value == 0);
    await back();
    await wait(600);
    check('sale con ello puesto', hud.mode.value == GameMode.play && hud.look.value.hat == 'hat_aviator' && hud.look.value.hair == before.hair);
    await shot('puesto');
    game.openCreator();
    await wait(500);
    await shot('armario');
    game.suspend();
    await wait(300);
    final saved = SaveData.decode(await SharedPreferencesAsync().getString('partida'), math.Random(1));
    check('queda guardado: ${saved.market}', '${saved.market}'.contains('nube') && saved.look.hat == 'hat_aviator');
    log('FIN en ${sw.elapsedMilliseconds} ms');
    exit(0);
  }
  if (net != null) {
    await press(accept);
    await wait(900);
    final pos = game.player.pos, peers = game.together.peers;
    Future<bool> until(bool Function() ok, [int seconds = 30]) async {
      for (var i = 0; i < seconds * 20 && !ok(); i++) {
        await wait(50);
      }
      return ok();
    }

    Future<void> menu() async {
      await back();
      await wait(250);
      await press(_down);
      await press(_right);
      await press(accept);
      await wait(400);
    }

    /// Pone un bloque de esa clase en el césped, desde al lado.
    void put(int x, int z, String id) {
      game.player.teleport(x + 0.5, 0.02, z + 3.5, math.pi);
      game.builder
        ..tool = BlockTool(id)
        ..aimCell(x, game.builder.settle(x, 0, z), z, 0)
        ..act();
    }

    if (net == 'mirar') {
      await menu();
      check('encuentra una isla', await until(() => hud.together.value.islands.isNotEmpty, 90));
      final i = hud.together.value.islands.first;
      log('isla de ${i.players} jugando, misma versión: ${i.sameVersion}');
      await shot('encontrada');
      game.joinIsland(i.key);
      check('entra', await until(() => hud.together.value.phase == LanPhase.visiting, 10));
      await back();
      final v = peers[0]!;
      check('ve a quien invita', await until(() => v.placed, 10));
      await wait(1500);
      game.follow.reset(pos, math.atan2(v.now.x - pos.x, v.now.z - pos.z) + 0.6);
      await shot('juntos');
      game.emote(Emote.wave);
      await wait(20000);
      check('sigue dentro', hud.together.value.phase == LanPhase.visiting);
      await shot('al-rato');
      game.leaveIsland();
      await wait(800);
      check('vuelve', hud.together.value.phase == LanPhase.off);
      log('FIN en ${sw.elapsedMilliseconds} ms');
      exit(0);
    }

    String? at(int x, int y, int z) => game.voxels.get(x, y, z)?.id;
    void tell(String name) => File(
      '${Platform.environment['VISOR_OUT']}/$name.txt',
    ).writeAsStringSync('${game.voxels.serialize()} ${[for (final p in game.furniture.items.values) '${p.uid} ${p.id} ${p.x} ${p.y} ${p.z} ${p.on}']..sort()}');
    if (hosting) {
      game.placePrefab(game.prefabs.first.id);
      await wait(600);
      game.player.teleport(-76.5, 0.02, 11.5, math.pi);
      await menu();
      await shot('panel');
      await press(accept);
      check('isla abierta', await until(() => hud.together.value.phase == LanPhase.hosting, 5));
      await shot('abierta');
      await back();
      check('llega alguien', await until(() => peers[1]?.placed ?? false, 60));
      final p = peers[1]!;
      check('se llama ${p.look.name}', p.look.name == 'Lucas');
      check('aparece a mi lado', await until(() => Spot(p.now.x, p.now.y, p.now.z).flatDistance(pos.x, pos.z) < 3, 10));
      await wait(500);
      game.follow.reset(pos, math.atan2(p.now.x - pos.x, p.now.z - pos.z) + 0.6);
      await shot('visita');
      put(-74, 9, 'brick');
      check('la visita pone un bloque', await until(() => at(-73, 0, 9) == 'glass', 20));
      final door = game.furniture.items.values.firstWhere((f) => f.def.action == FurnitureAction.door);
      check('la visita abre mi puerta', await until(() => door.on, 20));
      game.follow.reset(pos, math.atan2(p.now.x - pos.x, p.now.z - pos.z) + 0.6);
      await wait(1900);
      await shot('baile');
      check('se ve que está en un menú', await until(() => p.now.has(Pose.away), 20));
      await shot('en-el-menu');
      await until(() => !p.now.has(Pose.away), 20);
      await wait(1200);
      tell('casa');
      await menu();
      await shot('panel-con-visita');
      await press(_down);
      await press(accept);
      check('las visitas solo miran', !hud.together.value.canBuild);
      await back();
      check('la visita se va', await until(() => peers[1] == null, 40));
      check('la isla sigue abierta', hud.together.value.phase == LanPhase.hosting && hud.together.value.mates.isEmpty);
      await wait(9000);
      game.leaveIsland();
      await wait(400);
      check('isla cerrada', hud.together.value.phase == LanPhase.off);
      log('FIN en ${sw.elapsedMilliseconds} ms');
      exit(0);
    }
    put(-90, 0, 'gold');
    put(-90, 0, 'planks');
    final mine = '${game.voxels.serialize()}';
    await menu();
    await shot('buscando');
    check('encuentra la isla de Vale', await until(() => hud.together.value.islands.any((i) => i.name == 'Vale'), 40));
    await shot('encontrada');
    await press(_down);
    await press(accept);
    check('entra', await until(() => hud.together.value.phase == LanPhase.visiting, 10));
    await shot('dentro');
    await back();
    final v = peers[0]!;
    check('aparece junto a ${v.look.name}', await until(() => v.placed && Spot(v.now.x, v.now.y, v.now.z).flatDistance(pos.x, pos.z) < 3, 5));
    await wait(700);
    game.follow.reset(pos, math.atan2(v.now.x - pos.x, v.now.z - pos.z) - 0.6);
    await shot('juntos');
    check('la casa es la de Vale: ${game.voxels.count} bloques, ${game.furniture.items.length} muebles', game.voxels.count > 100 && at(-90, 0, 0) != 'gold');
    check('ve el bloque que pone Vale', await until(() => at(-74, 0, 9) == 'brick', 20));
    put(-73, 9, 'glass');
    await wait(1500);
    check('el suyo se queda', at(-73, 0, 9) == 'glass');
    final door = game.furniture.items.values.firstWhere((f) => f.def.action == FurnitureAction.door);
    game.furniture.toggle(door.uid, pos);
    game.together.turned(door);
    await wait(1200);
    game.emote(Emote.dance);
    await wait(2500);
    await menu();
    await shot('panel-de-visita');
    await wait(1500);
    await back();
    await wait(2500);
    tell('casa');
    check('Vale quita el permiso', await until(() => !hud.together.value.canBuild, 20));
    game.setBuilding(true);
    check('ya no puede construir', hud.build.value == null);
    game.suspend();
    await wait(300);
    final saved = SaveData.decode(await SharedPreferencesAsync().getString('partida'), math.Random(1));
    check('de visita se guarda la casa propia', '${saved.blocks}' == mine);
    await menu();
    await press(_down);
    await press(accept);
    check('vuelve a su isla', await until(() => hud.together.value.phase == LanPhase.off || hud.together.value.phase == LanPhase.searching, 5));
    await wait(500);
    await shot('de-vuelta');
    check('vuelve a buscar y encuentra a Vale', await until(() => hud.together.value.islands.any((i) => i.name == 'Vale'), 8));
    check('su casa está como la dejó', '${game.voxels.serialize()}' == mine && game.furniture.items.isEmpty);
    log('FIN en ${sw.elapsedMilliseconds} ms');
    exit(0);
  }
  if (adventure || tour) {
    await press(accept);
    await wait(900);
    final a = game.adventure, pos = game.player.pos;
    void go(Spot s) {
      game.player.teleport(s.x, s.y + 0.02, s.z, s.yaw);
      game.follow.reset(game.player.pos, s.yaw);
    }

    Future<void> until(bool Function() ok, int seconds) async {
      for (var i = 0; i < seconds * 20 && !ok(); i++) {
        await wait(50);
      }
    }

    /// Lee y cierra lo que haya abierto.
    Future<void> read() async {
      for (var i = 0; i < 12 && hud.dialogue.value != null; i++) {
        await press(accept);
      }
    }

    /// Sube un reto escalón a escalón, con una caída a mitad.
    Future<void> climb(Land l, ChallengeRun run) async {
      var fallen = false;
      for (var i = 0; i < run.steps.length; i++) {
        final q = run.steps[i];
        game.player.teleport((q.solid.x0 + q.solid.x1) / 2, q.solid.y1 + 0.05, (q.solid.z0 + q.solid.z1) / 2);
        await wait(260);
        if (!fallen && i == run.steps.length ~/ 2) {
          fallen = true;
          await shot('en-el-reto');
          // Una caída: vuelve a la bandera.
          final flag = run.flag;
          game.player.teleport(l.def.x + (pos.x - l.def.x) * 1.5, pos.y, l.def.z + (pos.z - l.def.z) * 1.5);
          await wait(1700);
          check('tras caer vuelve al escalón ${run.last} (bandera $flag)', run.last == flag && game.player.grounded);
          i = flag;
        }
      }
      await wait(400);
    }

    /// Encuentra a un gatito y se hace su amigo, jugando a lo que pida.
    Future<void> befriend(Land l, KittenState c) async {
      final sparks = c.kitten.wish == Wish.chispas;
      for (final q in l.sparks) {
        if (!sparks || l.taken >= sparksWanted) break;
        if (q.needs != null) continue;
        game.player.teleport(q.x, q.y - 0.6, q.z);
        await wait(160);
      }
      for (var i = 0; i < (sparks ? 1 : 3); i++) {
        await until(() => !c.moving, 12);
        game.player.teleport(c.pos.x + 1.2, c.pos.y + 0.3, c.pos.z);
        await wait(500);
        if (i == 0) await shot(c.kitten.id.name);
        await press(tv ? _ok : _e);
        await wait(200);
        await read();
        await wait(300);
      }
      check('${c.kitten.name} es de la familia', c.friend && a.companion == c);
    }

    /// Cruza a pie el portal de la plaza hasta aparecer en el mundo, o el de vuelta.
    Future<void> cross(Land l, {bool home = false}) async {
      final at = home ? l.portal : a.atlas.gate(l.def.id).def.at, f = Land.front(at, 3.4);
      go(Spot(f.x, f.y, f.z, at.yaw + math.pi));
      await wait(700);
      await shot('portal-${home ? 'vuelta' : l.def.id.name}');
      send(_up, ui.KeyEventType.down);
      await until(() => home ? a.here == null : a.here == l, 6);
      await wait(100);
      send(_up, ui.KeyEventType.up);
      await shot('al-cruzar');
      check('cruza a pie: ${a.here?.def.name}', a.here == (home ? null : l));
      await wait(700);
      check('aparece de pie', game.player.grounded);
    }

    /// Se acerca a algo que tiene [mark] y pulsa usar.
    Future<void> use(Spot mark, double from, String prompt) async {
      final f = Land.front(mark, from);
      go(Spot(f.x, f.y, f.z, mark.yaw + math.pi));
      await wait(700);
      check('aviso: ${hud.prompt.value}', hud.prompt.value == prompt);
      await shot('ante-${prompt.split(' ').last.toLowerCase()}');
      await press(tv ? _ok : _e);
      await wait(200);
    }

    if (ending != null) {
      /// Ve la escena entera, toma a toma.
      Future<void> film(StoryScene s) async {
        await until(() => hud.mode.value == GameMode.intro, 5);
        check('escena ${s.name}', hud.mode.value == GameMode.intro);
        for (var i = 0; i < 9 && hud.mode.value == GameMode.intro; i++) {
          await wait(1500);
          await shot('${s.name}-$i');
          await press(accept);
        }
        await wait(500);
      }

      /// Pelea de verdad: esquiva, salta, devuelve y golpea con los mismos botones que quien juega.
      Future<void> fight(BossId id) async {
        final foe = Foe.of(id);
        check('empieza el duelo con ${foe.name}', hud.mode.value == GameMode.play && a.battle?.foe == foe);
        final b = a.battle;
        if (b == null) return;
        await _duel(game, b, wait, shot, check);
      }

      await until(() => hud.dialogue.value != null, 2);
      await read();
      if (ending == 'jefes') {
        for (final id in hunt) {
          final b = a.beast(id), l = a.landOf(id)!, name = b.foe.name;
          game.travel(l.def.id);
          await wait(900);
          await read();
          check('misión: ${hud.quest.value?.title}', hud.quest.value?.id == 'jefe-${l.def.id.name}');
          final at = l.arena;
          await use(Spot(at.x, at.y, at.z, at.yaw + math.pi), 3.4, 'Retar a $name');
          await read();
          await film(StoryScene.jefe);
          await fight(id);
          await film(StoryScene.amigo);
          await read();
          check('$name es de los nuestros', b.friend && !hud.mounts.value.firstWhere((m) => m.id == id).riding);
          await wait(600);
          await shot('amigo-$name');
          game.ride(id);
          await wait(500);
          check('va montado: ${hud.prompt.value}', a.riding == b && hud.prompt.value == 'Bajar de $name' && game.follow.hold != null);
          await shot('monta-$name');
          final from = Spot(game.player.pos.x, game.player.pos.y, game.player.pos.z);
          await press(_up, 2600);
          await shot('pasea-$name');
          await press(_left, 900);
          await press(_up, 1400);
          await shot('pasea-$name-2');
          check(
            'avanza ${from.flatDistance(game.player.pos.x, game.player.pos.z).round()} m, sube ${(game.player.pos.y - from.y).round()} m',
            from.flatDistance(game.player.pos.x, game.player.pos.z) > 5,
          );
          if (a.flying) {
            // Hasta tierra firme, y al suelo flotando.
            for (var i = 0; i < 400 && a.riding != null; i++) {
              await wait(100);
              if (i % 10 == 9) game.interact();
            }
          } else {
            await press(tv ? _ok : _e);
          }
          await until(() => game.player.grounded || game.player.swimming, 16);
          check('se baja', a.riding == null && game.follow.hold == null);
          await shot('baja-$name');
        }
        // Y desde el menú: la primera de la lista es Tizón.
        await back();
        for (var i = 0; i < 3; i++) {
          await press(_down);
        }
        await press(accept);
        await wait(500);
        await shot('monturas');
        await press(accept);
        await wait(900);
        check('Tizón viene a buscarte: ${hud.prompt.value}', a.riding?.foe.id == BossId.tizon);
        await shot('sube-a-tizon');
      } else if (ending == 'luna') {
        final l = a.atlas.land(WorldId.luna);
        check('misión: ${hud.quest.value?.title}', hud.quest.value?.id == 'rescate');
        await cross(l);
        await read();
        await shot('luna');
        check('pesa menos', game.player.weight < 0.7);
        await browse(a.market.stall(WorldId.luna));
        await press(accept);
        await wait(500);
        await shot('ropa-luna');
        await back();
        await wait(500);
        go(Land.front(Spot(l.def.x, l.def.y, l.def.z, math.pi), 15));
        game.follow.pitch = 0.05;
        await wait(700);
        await shot('observatorio');
        await use(a.ring, 0.5, 'Cantar la nana');
        await read();
        await film(StoryScene.nana);
        await fight(BossId.sisi);
        await film(StoryScene.estrella);
        await until(() => hud.dialogue.value != null, 3);
        for (var i = 0; i < 12 && hud.dialogue.value != null; i++) {
          final many = hud.dialogue.value!.options.length > 1;
          if (many) await shot('eleccion');
          if (many && swap) await press(_right);
          await press(accept);
        }
        if (swap) {
          await film(StoryScene.cambio);
          await read();
        }
        await wait(600);
        await shot('despues');
        check('papeles: ${a.swapped ? 'Stella' : a.twin.name}', a.swapped == swap && a.saga == SagaStep.camino);
        check('misión: ${hud.quest.value?.title}', hud.quest.value != null);
        await cross(l, home: true);
        await read();
        check('se encendió el portal blanco', a.atlas.gate(WorldId.cumbre).open);
        await cross(a.atlas.land(WorldId.cumbre));
        await read();
        await shot('cumbre');
      } else {
        final l = a.atlas.land(WorldId.gruta);
        game.pickKitten(KittenId.copo);
        var z = -20.0;
        while (game.world.island.groundY(0, z) > -0.6) {
          z -= 0.5;
        }
        go(Spot(0, game.world.island.groundY(0, z + 1), z + 1, math.pi));
        await press(_up, 2600);
        await shot('sobre-el-mar');
        check('con Copo se anda sobre el mar', !game.player.swimming && game.player.pos.y > game.world.island.water - 0.1 && game.player.pos.z < z - 4);
        await cross(l);
        await read();
        await shot('gruta');
        for (final id in const [WorldId.gruta, WorldId.cumbre]) {
          if (a.here?.def.id != id) game.travel(id);
          await wait(600);
          await browse(a.market.stall(id));
          for (final p in hud.shop.value!.packs) {
            game.tryOn(p);
            await wait(400);
            await shot('pack-${p.id}');
            game.turnPreview(2.6);
            await shot('pack-${p.id}-atras');
            game.turnPreview(-2.6);
          }
          await back();
          await wait(400);
        }
        game.travel(WorldId.gruta);
        await wait(900);
        final c0 = a.cave;
        await use(Spot(c0.x, c0.y, c0.z, math.pi), 2, 'Retar a Malva');
        await read();
        await film(StoryScene.bruja);
        await fight(BossId.malva);
        // Las dos últimas van seguidas.
        await film(StoryScene.espejo);
        check('final', a.free && a.here == null);
        await wait(1500);
        await shot('el-final');
        await read();
        await wait(2500);
        await shot('fiesta');
        final who = a.partner, c = who.pos;
        await use(Spot(c.x, c.y, c.z, who.homeYaw), 1.7, 'Hablar con ${who.name}');
        await shot('charla-final');
        await press(accept);
        await wait(300);
        check('lluvia de estrellas', a.game is StarRain && hud.game.value != null);
        final g = a.game;
        if (g is StarRain) {
          for (var i = 0; i < 150; i++) {
            FallingStar? best;
            for (final s in g.stars) {
              if (s.live && (best == null || s.y < best.y)) best = s;
            }
            if (best != null) game.player.teleport(best.x, 0.02, best.z, game.player.yaw);
            await wait(80);
            if (i == 60) await shot('lluvia');
          }
          check('atrapadas: ${g.score}', g.score > 5);
          g.seconds = 0.1;
        }
        await until(() => hud.dialogue.value != null, 3);
        await shot('marca');
        await read();
        await use(Adventure.den, 3.4, 'Hablar con Tizón');
        await shot('charla-tizon');
        await press(tv ? _down : _right);
        await press(tv ? _down : _right);
        await press(accept);
        await wait(400);
        check('a volar', a.game is Ride);
        await shot('despega');
        final r = a.game;
        if (r is Ride) {
          _K? turn, climb;
          void hold(_K? old, _K? now) {
            if (old == now) return;
            if (old != null) send(old, ui.KeyEventType.up);
            if (now != null) send(now, ui.KeyEventType.down);
          }

          for (var i = 0; i < 1300 && a.game == r; i++) {
            final to = r.next?.at,
                p = r.dragon.pos,
                d = to == null ? 0.0 : angleDelta(r.dragon.yaw, angleOf(to.x - p.x, to.z - p.z)),
                up = to == null ? 0.0 : to.y - p.y;
            final t = d > 0.08 ? _left : (d < -0.08 ? _right : null), u = up > 0.7 ? _up : (up < -0.7 ? _down : null);
            hold(turn, t);
            hold(climb, u);
            (turn, climb) = (t, u);
            await wait(30);
            if (i == 160 || i == 420) await shot('vuelo');
          }
          hold(turn, null);
          hold(climb, null);
          check('aros: ${r.score}', r.score == r.goal);
        }
        await until(() => hud.dialogue.value != null, 3);
        await shot('aterriza');
        await read();
        await wait(500);
        check('de pie en el suelo', game.player.grounded && game.follow.hold == null);
        game.suspend();
        await wait(300);
        final saved = SaveData.decode(await SharedPreferencesAsync().getString('partida'), math.Random(1));
        check('queda guardado', '${saved.adventure}'.contains('libre') && '${saved.adventure}'.contains('vuelo'));
      }
      log('FIN en ${sw.elapsedMilliseconds} ms');
      exit(0);
    }

    if (siege) {
      final s = a.siege;
      await until(() => hud.dialogue.value != null, 6);
      check('Lía da la alarma', s.step == SiegeStep.muralla && hud.dialogue.value != null);
      await shot('alarma');
      await read();
      for (var i = 0; i < 7; i++) {
        go(a.waypoint(game.player.pos)!);
        await wait(450);
        if (i == 0) {
          check('aviso: ${hud.prompt.value}', hud.prompt.value?.startsWith('Levantar') ?? false);
          await shot('cimiento');
        }
        for (var k = 0; k < 4 && s.built == i; k++) {
          await press(tv ? _ok : _e);
          await wait(250);
        }
        if (i == 0) await shot('torre');
      }
      check('muralla: ${s.built}', s.step == SiegeStep.refugio);
      await wait(500);
      await read();
      await shot('muralla');
      for (var i = 0; i < 7; i++) {
        final n = s.outside.first;
        go(Land.front(Spot(n.pos.x, n.pos.y, n.pos.z, n.yaw), 1.6));
        await wait(450);
        if (i == 0) check('aviso: ${hud.prompt.value}', hud.prompt.value == 'Llamar a ${n.npc.name}');
        await press(tv ? _ok : _e);
        await wait(150);
        await read();
        if (i == 0) {
          await wait(500);
          await shot('corre');
        }
      }
      check('todos avisados', s.step == SiegeStep.campana);
      await use(Spot(s.bell.x, s.bell.y, s.bell.z, s.shelter.yaw), 0.4, 'Tocar la campana');
      await read();
      await until(() => hud.mode.value == GameMode.intro, 3);
      for (final name in const ['campana', 'cupula', 'vienen']) {
        await wait(2600);
        await shot('escena-$name');
        await press(accept);
      }
      await wait(500);
      check('empieza la batalla', hud.mode.value == GameMode.play && a.battle != null);
      final b = a.battle!;
      Future<void> film(List<String> names) async {
        for (final name in names) {
          await wait(2600);
          await shot('escena-$name');
          await press(accept);
        }
        await wait(300);
      }

      await _duel(game, b, wait, shot, check, between: () => film(const ['puerta', 'pixel']));
      await until(() => hud.mode.value == GameMode.intro, 4);
      await film(const ['bocanada', 'colores', 'alba', 'stella']);
      check('Stella y Alba en la plaza', a.stella.visible && a.phoenix.visible && s.step == SiegeStep.princesa);
      await wait(400);
      await read();
      await wait(1500);
      await shot('fiesta-final');
      final at = a.stella.pos;
      await use(Spot(at.x, at.y, at.z, a.stella.homeYaw), 1.7, 'Hablar con Stella');
      await shot('stella');
      await read();
      await until(() => hud.mode.value == GameMode.intro, 3);
      await film(const ['ojos', 'bruja', 'rapto', 'pluma']);
      check('se la llevan', s.step == SiegeStep.rescate && a.caged?.$1 == a.stella && a.phoenix.visible && a.dragon.visible);
      await wait(400);
      await shot('despues');
      await read();
      await wait(600);
      check('misión: ${hud.quest.value?.title}', hud.quest.value?.id == 'luna' && hud.mode.value == GameMode.play && hud.battle.value == null);
      await shot('rescate');
      log('FIN en ${sw.elapsedMilliseconds} ms');
      exit(0);
    }
    if (tour) {
      Future<void> shop(Land l) async {
        await browse(a.market.stall(l.def.id));
        await press(tv ? _down : accept);
        await wait(500);
        await shot('tienda-${l.def.id.name}');
        await back();
        await wait(300);
        check('sale de la tienda', hud.mode.value == GameMode.play);
      }

      for (final l in far ? a.atlas.lands.skip(3) : a.atlas.lands.take(3).skip(1)) {
        final g = a.atlas.gate(l.def.id);
        if (a.here case final from? when far) await cross(from, home: true);
        await until(() => g.open && g.grown == 1, 8);
        check('portal de ${l.def.name}', g.open && g.grown == 1);
        await cross(l);
        await read();
        await shop(l);
        await shot('llega-${l.def.id.name}');
        await read();
        final run = l.runs[0];
        go(l.gates[0]);
        await wait(500);
        await press(tv ? _ok : _e);
        await press(_right);
        await press(accept);
        await wait(300);
        check('${run.def.name} en ${run.difficulty.label}', run.difficulty == Difficulty.medio);
        await climb(l, run);
        check('reto superado en ${l.def.name}: ${l.wins}', l.wins == 1);
        go(l.entrance);
        await wait(600);
        await read();
        // Con la maldición encima los gatitos no vienen: en la selva, primero la bruja.
        if (l.def.id != WorldId.selva) {
          for (final c in a.cats) {
            if (c.kitten.world == l.def.id) await befriend(l, c);
          }
          await _powers(game, l, wait, shot, check);
        }
        // Los otros dos retos se dan por hechos.
        for (final r in l.runs) {
          r.wins[0] = 1;
        }
        a.beast(l.def.boss).friend = true;
        game.pickKitten(null);
        await wait(300);
        if (l.def.id == WorldId.volcan) {
          check('lleva a la cueva: ${hud.quest.value?.title}', hud.quest.value?.id == 'cueva');
          await use(l.mark!, 1.7, 'Mirar la armadura');
          await shot('armadura');
          await press(accept);
          await wait(300);
          await shot('clonc');
          await read();
          check('se la pone y está maldita', a.armor && a.cursed);
          game.follow.yaw += math.pi;
          await shot('maldita');
          game.pickKitten(KittenId.momo);
          check('ningún gatito se acerca', a.companion == null);
          await cross(l, home: true);
          check('la flecha lleva al portal de la selva: ${hud.quest.value?.title}', hud.quest.value?.id == 'malva');
        }
        if (l.def.id == WorldId.selva) {
          await use(l.mark!, 2, 'Mirar el caldero');
          await shot('recetario');
          await read();
          check('el libro cuenta la maldición: ${hud.quest.value?.title}', hud.quest.value?.id == 'encanto');
          await until(() => hud.mode.value == GameMode.intro, 3);
          for (var i = 0; i < 3; i++) {
            await wait(1500);
            await shot('encanto-$i');
            await wait(1500);
            await press(accept);
          }
          await wait(500);
          check('maldición rota', a.blessed && hud.mode.value == GameMode.play);
          await read();
          game.pickKitten(KittenId.momo);
          check('y vuelven los gatitos', a.companion?.kitten.id == KittenId.momo);
          await cross(l, home: true);
          // En la plaza espera Lía con la noticia de la muralla.
          await until(() => hud.dialogue.value != null, 6);
          await read();
          check('Lía avisa de la muralla', a.siege.step == SiegeStep.muralla && hud.dialogue.value == null);
          game.follow.yaw += 2.6;
          game.swing();
          await wait(130);
          await shot('tajo');
          game.showGear(false);
          await shot('guardado');
          game.showGear(true);
          await back();
          await shot('menu');
          await back();
        }
        if (l.def.id == WorldId.selva) {
          for (final c in a.cats) {
            if (c.kitten.world == l.def.id) await befriend(l, c);
          }
          await _powers(game, l, wait, shot, check);
        }
      }
      log('FIN en ${sw.elapsedMilliseconds} ms');
      exit(0);
    }

    check('faltaba una estrella: ${hud.stars.value.taken}', hud.stars.value.taken == 31 && a.chapter == Chapter.calma);
    final s = game.world.island.stars[0];
    game.player.teleport(s.x, s.y - 1, s.z);
    await until(() => a.chapter == Chapter.fiesta, 3);
    check('con la última empieza la fiesta', a.chapter == Chapter.fiesta);
    go(const Spot(0, 0.05, -11));
    await wait(2500);
    await shot('fiesta');
    log('sonido: ${game.soundStatus}');
    await until(() => hud.mode.value == GameMode.intro, 32);
    check('llega el dragón', hud.mode.value == GameMode.intro);
    for (final name in const ['sombra', 'soplo', 'gris', 'portal']) {
      await wait(2600);
      await shot('escena-$name');
      await press(accept);
    }
    await wait(400);
    check('vuelve a la partida y empieza la aventura', hud.mode.value == GameMode.play && a.chapter == Chapter.mundos);
    await shot('pueblo-gris');

    final momo = a.cat(KittenId.momo);
    go(Spot(momo.pos.x - 1.2, momo.pos.y, momo.pos.z - 1.2, 0.8));
    await wait(500);
    check('aviso de Momo: ${hud.prompt.value}', hud.prompt.value == 'Saludar a Momo');
    await press(tv ? _ok : _e);
    await shot('momo');
    await read();
    check('Momo es amiga y viene', momo.mode == KittenMode.contigo);

    // El portal, a pie.
    final l = a.atlas.lands.first;
    await cross(l);
    check('cuenta dónde está', hud.dialogue.value != null);
    await shot('llega');
    await read();
    check('marcador: ${hud.adventure.value}', hud.adventure.value?.place == l.def.name);

    // Un reto: se elige en la puerta y se sube de verdad, escalón a escalón.
    final gate = l.gates[0], run = l.runs[0];
    go(gate);
    await wait(500);
    check('aviso del reto: ${hud.prompt.value}', hud.prompt.value?.startsWith('Jugar') ?? false);
    await press(tv ? _ok : _e);
    await shot('elige');
    await press(accept);
    await wait(400);
    check('nada abierto tras elegir', hud.dialogue.value == null);
    await shot('elegido');
    check('no se vuelve a ofrecer: ${hud.prompt.value}', hud.prompt.value == null);
    await climb(l, run);
    check('reto superado: ${l.wins}', l.wins == 1);
    await shot('superado');
    go(l.entrance);
    await wait(600);
    await read();

    // Escondite.
    final gotin = a.cat(KittenId.gotin);
    await befriend(l, gotin);
    check('Gotín se deja encontrar tres veces: ${gotin.found}', gotin.friend);
    for (final q in l.sparks.take(4)) {
      game.player.teleport(q.x, q.y - 0.6, q.z);
      await wait(200);
    }
    check('junta chispas: ${l.taken}', l.taken >= 4);
    await shot('chispas');

    await back();
    await shot('menu');
    await press(_down);
    await press(_right);
    await press(accept);
    await shot('gatitos');
    await back();
    await back();
    await press(_down);
    await press(_down);
    await press(accept);
    await shot('viajar');
    await back();
    await wait(100);
    check('el menú se cierra', game.controls.playing);
    game.pickKitten(KittenId.momo);
    check('cambia de compañía', a.companion?.kitten.id == KittenId.momo);
    game.suspend();
    await wait(150);
    final saved = await Saves.read(),
        again = Adventure(EventBus(), villageY: a.villageY, floorAt: a.floorAt, villageRespawn: a.villageRespawn, starsDone: () => true, zoneAt: a.zoneAt)
          ..load(saved.adventure);
    check('se guarda la aventura', again.wins == 1 && again.friends == 2 && again.restorePlace(saved.place) != null);
    game.travel(null);
    await wait(900);
    check('viaja al pueblo', a.here == null && hud.adventure.value == null);
    await shot('de-vuelta');
    game.travel(WorldId.arrecife);
    await wait(500);
    check('y al mundo', a.here == l);

    // Una piscina: se nada.
    game.travel(null);
    game.voxels.load(null);
    for (var x = -88; x < -80; x++) {
      for (var z = -6; z < 2; z++) {
        for (var y = Lot.y; y < Lot.y + 3; y++) {
          final wall = x == -88 || x == -81 || z == -6 || z == 1;
          game.voxels.set(x, y, z, BlockCell(wall ? 'planks' : 'water_ice'));
        }
      }
    }
    game.player.teleport(-84.5, Lot.y + 4.0, -2.5, 0);
    await wait(1600);
    check('nada: ${game.player.pos.y.toStringAsFixed(2)}', game.player.swimming);
    await press(_up, 500);
    await shot('nada');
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

  if (!tv && phone == null) await _pad(game, wait, shot, check);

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

/// Construir con el mando: cruz en el centro, gatillos y X.
Future<void> _pad(Game game, Future<void> Function(int) wait, Future<void> Function(String) shot, void Function(String, bool) check) async {
  final before = game.controls.mode.value;
  game.player.teleport(Lot.x0 + 3.4, Lot.y + 0.02, Lot.z0 + 3.4, 0);
  game.follow.reset(game.player.pos, 0);
  game.controls.mode.value = InputMode.gamepad;
  game.setBuilding(true);
  game.pickTool(const BlockTool('planks'));
  await wait(900);
  final start = game.voxels.count;
  await shot('mando');
  game.controls.keys.emit(PlayKey.place);
  await wait(200);
  check('RT pone un bloque: ${game.voxels.count - start}', game.voxels.count == start + 1);
  game.controls.keys.emit(PlayKey.act);
  await wait(200);
  check('X pone otro: ${game.voxels.count - start}', game.voxels.count == start + 2);
  await shot('mando-pone');
  game.controls.keys.emit(PlayKey.remove);
  await wait(200);
  check('LT quita: ${game.voxels.count - start}', game.voxels.count == start + 1);
  game.controls.commands.emit(UiCommand.toggleRemove);
  await wait(200);
  game.controls.keys.emit(PlayKey.place);
  await wait(200);
  check('el borrador también: ${game.voxels.count - start}', game.voxels.count == start);
  game.controls.commands.emit(UiCommand.toggleRemove);
  game.setBuilding(false);
  game.controls.mode.value = before;
}

/// Lo que cada compañía cambia en la partida.
Future<void> _powers(Game game, Land l, Future<void> Function(int) wait, Future<void> Function(String) shot, void Function(String, bool) check) async {
  final p = game.player;
  switch (l.def.id) {
    case WorldId.volcan:
      final c = [
        for (var c = 0; c < l.ground.stuff.length; c++)
          if (l.ground.stuff[c] == Stuff.lava.index && l.ground.top[c] < 1) c,
      ].first;
      final x = l.ground.centerX(c % l.ground.n), z = l.ground.centerZ(c ~/ l.ground.n);
      game.pickKitten(KittenId.momo);
      p.teleport(x, l.ground.top[c] + 0.3, z);
      await wait(700);
      check('la lava quema y te devuelve', l.ground.stuffAt(p.pos.x, p.pos.z) != Stuff.lava && p.grounded);
      game.pickKitten(KittenId.brasita);
      p.teleport(x, l.ground.top[c] + 0.3, z);
      await wait(700);
      check('con Brasita no quema', l.ground.stuffAt(p.pos.x, p.pos.z) == Stuff.lava);
      await shot('lava');
      final lamp = l.sparks.firstWhere((s) => s.needs == KittenId.brasita);
      p.teleport(lamp.x + 2, lamp.y, lamp.z);
      await wait(500);
      check('Brasita enciende el farol', lamp.awake);
      await shot('farol');
    case WorldId.selva:
      final s = l.sparks.firstWhere((s) => s.needs == KittenId.trebol), before = s.taken;
      game.pickKitten(KittenId.trebol);
      p.teleport(l.sprout.x0 + 2.6, l.sprout.y0 + 1, l.sprout.z0 + 0.9);
      await wait(1100);
      check('Trébol hace crecer el brote', s.awake && !before);
      await shot('brote');
      p.teleport(l.sprout.x0 + 0.9, l.sprout.y1 + 0.3, l.sprout.z0 + 0.9);
      await wait(500);
      await shot('salto-alto');
      await wait(800);
      check('y el brote llega a la chispa alta', s.taken);
      game.pickKitten(KittenId.nimbo);
      await wait(100);
      check('Nimbo da otro salto', p.airJumps == 1);
    default:
  }
}

/// Juega un duelo entero con los botones y guarda sus momentos. [between] = la escena que lo parte en dos.
Future<void> _duel(
  Game game,
  Battle b,
  Future<void> Function(int) wait,
  Future<void> Function(String) shot,
  void Function(String, bool) check, {
  Future<void> Function()? between,
}) async {
  final a = game.adventure, hud = game.hud, name = b.foe.name, bot = Fighter(b, game.player, 0.85, swing: game.swing, jump: game.controls.touchJump);
  final sw = Stopwatch()..start(), seen = <String>{};
  Future<void> once(String what, bool on) async {
    if (on && seen.add(what)) await shot('$what-$name');
  }

  var last = 0;
  while (a.battle == b && b.round != Round.fin && sw.elapsed.inSeconds < 280) {
    await wait(30);
    if (hud.mode.value == GameMode.intro) {
      await between?.call();
      last = sw.elapsedMilliseconds;
      continue;
    }
    final now = sw.elapsedMilliseconds;
    bot.act(math.min(0.08, (now - last) / 1000));
    last = now;
    await once('empieza', now > 3400);
    await once('bola', b.near != null);
    await once('lluvia', b.falling.any((f) => f.live && f.t > 0.7));
    await once('onda', b.shocks.any((s) => s.live && s.r > 3));
    await once('embiste', b.dash >= 0 && b.dash < 0.05);
    await once('acecha', b.ambush > 0.4);
    await once('sale', b.ambush > 1.1);
    await once('cansado', b.tired && b.close);
    await once('golpe', b.tired && b.close && bot.blows > 3 && hud.blows.value.isNotEmpty);
    await once('furioso', b.phase == 2);
    await once('escolta', b.round == Round.escolta && b.led);
  }
  check('$name se rinde en ${sw.elapsed.inSeconds} s (${b.falls} respiros, ${bot.blows} golpes, momentos: ${seen.length})', b.round == Round.fin);
}
