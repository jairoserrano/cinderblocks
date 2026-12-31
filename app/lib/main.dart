import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' hide Material;
import 'package:material_ui/material_ui.dart';

import 'game/controls.dart';
import 'game/game.dart';
import 'game/hud.dart';
import 'scene/quality.dart';
import 'ui/game_ui.dart';
import 'ui/play_surface.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

/// Android pasa 'tv' cuando el aparato es una tele (MainActivity.kt).
void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final tv = args.contains('tv');
  final phone = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  final quality = tv
      ? Quality.low
      : phone || kIsWeb
      ? Quality.medium
      : Quality.high;
  final game = Game(
    quality: quality,
    controls: Controls(tv: tv),
  )..load();
  runApp(CinderblocksApp(game: game));
}

class CinderblocksApp extends StatelessWidget {
  const CinderblocksApp({required this.game, super.key});
  final Game game;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Cinderblocks',
    debugShowCheckedModeBanner: false,
    theme: IriTheme.theme,
    // La isla se monta debajo de la portada, que se va con el primer frame dibujado: nunca se ve la pantalla vacía.
    home: ListenableBuilder(
      listenable: Listenable.merge([game.hud.loaded, game.hud.drawn]),
      builder: (_, _) => Stack(
        fit: StackFit.expand,
        children: [
          if (game.hud.loaded.value) _Play(key: const ValueKey('isla'), game: game),
          if (!game.hud.drawn.value) _Loading(hud: game.hud),
        ],
      ),
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading({required this.hud});
  final HudModel hud;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF7CC9FF),
    child: Center(
      child: ValueListenableBuilder(
        valueListenable: hud.error,
        builder: (_, error, _) => error != null
            ? Pill(child: Text('No se pudo cargar la isla.\n$error'))
            : SizedBox(
                width: 260,
                child: ValueListenableBuilder(
                  valueListenable: hud.progress,
                  builder: (_, p, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Cinderblocks', style: IriTheme.text.copyWith(fontSize: 46, color: const Color(0xFFFFFFFF))),
                      const SizedBox(height: 18),
                      LinearProgressIndicator(
                        value: p,
                        minHeight: 12,
                        borderRadius: IriTheme.radius,
                        color: IriTheme.sun,
                        backgroundColor: const Color(0x66FFFFFF),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    ),
  );
}

class _Play extends StatefulWidget {
  const _Play({required this.game, super.key});
  final Game game;
  @override
  State<_Play> createState() => _PlayState();
}

class _PlayState extends State<_Play> {
  Duration _last = Duration.zero;
  late final _life = AppLifecycleListener(
    onInactive: widget.game.suspend,
    onHide: () => widget.game.setHidden(true),
    onShow: () => widget.game.setHidden(false),
  );

  @override
  void initState() {
    super.initState();
    _life;
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed, double _) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    widget.game.tick(dt);
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      PlaySurface(
        controls: widget.game.controls,
        child: RepaintBoundary(
          child: SceneView(
            widget.game.scene,
            warmUp: true,
            pixelRatio: widget.game.quality.maxPixelRatio < MediaQuery.devicePixelRatioOf(context) ? widget.game.quality.maxPixelRatio : null,
            onTick: _tick,
            cameraBuilder: (_) => widget.game.camera,
          ),
        ),
      ),
      UiScope(
        hud: widget.game.hud,
        actions: widget.game,
        controls: widget.game.controls,
        child: const RepaintBoundary(
          child: Material(type: MaterialType.transparency, child: GameUi()),
        ),
      ),
    ],
  );
}
