import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';

import '../game/controls.dart';
import '../game/hud.dart';
import '../game/input_mode.dart';
import 'adventure_panels.dart';
import 'build_panel.dart';
import 'shop.dart';
import 'theme.dart';
import 'widgets.dart';

/// Lo que se ve encima del mundo durante la partida. Ninguno de sus botones se puede seleccionar: las flechas son para caminar.
class HudLayer extends StatelessWidget {
  const HudLayer({required this.belt, required this.onPause, required this.onQuests, required this.onPalette, super.key});
  final ToolBelt belt;
  final VoidCallback onPause, onQuests, onPalette;

  @override
  Widget build(BuildContext context) {
    final ui = UiScope.of(context), hud = ui.hud;
    return ValueListenableBuilder(
      valueListenable: ui.controls.mode,
      builder: (_, mode, _) => ValueListenableBuilder(
        valueListenable: hud.build,
        builder: (_, build, _) => Stack(
          children: [
            Positioned.fill(child: Blows(hud.blows)),
            Align(
              alignment: Alignment.topLeft,
              // Con un jefe delante, solo importa la pelea.
              child: _Calm(
                hud.battle,
                child: _Status(onQuests: onQuests, compact: build != null),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BattlePill(hud.battle),
                  GamePill(hud.game),
                  _Together(hud.together),
                  _Calm(hud.battle, child: _Compass(hud: hud)),
                ],
              ),
            ),
            ValueListenableBuilder(
              valueListenable: hud.battle,
              // En un teléfono tumbado, por debajo de la tarjeta de la misión; en una pelea, a los pies: arriba está el jefe.
              builder: (_, b, toasts) =>
                  Align(alignment: Alignment(0, b != null ? 0.62 : (MediaQuery.sizeOf(context).height > 480 ? -0.62 : -0.2)), child: toasts),
              child: Toasts(queue: hud.toasts),
            ),
            if (mode != InputMode.remote && mode != InputMode.gamepad)
              Align(
                alignment: Alignment.topRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (build == null)
                      _Calm(
                        hud.battle,
                        child: IriButton(
                          focusable: false,
                          onPressed: () => ui.actions.setBuilding(true),
                          child: const Tagged(Icons.construction_rounded, 'Construir'),
                        ),
                      ),
                    const SizedBox(width: 10),
                    IriButton(focusable: false, onPressed: onPause, padding: const EdgeInsets.all(8), label: 'Menú', child: const Icon(Icons.menu_rounded)),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: build != null
                  ? BuildBar(view: build, belt: belt, onOpenAll: onPalette)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _Prompt(mode: mode),
                        const SizedBox(height: 10),
                        _Help(controls: ui.controls),
                      ],
                    ),
            ),
            if (build != null && mode == InputMode.gamepad)
              const Center(
                child: Icon(Icons.add_rounded, color: Colors.white, size: 34, shadows: [Shadow(blurRadius: 3)]),
              ),
            if (mode == InputMode.touch)
              Align(
                alignment: Alignment(1, build == null ? 1 : 0.35),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (build == null)
                      ValueListenableBuilder(
                        valueListenable: hud.gear,
                        builder: (_, g, _) => g.sword && g.shown
                            ? Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _Thumb(icon: Icons.auto_fix_high_rounded, size: 66, onDown: ui.actions.swing),
                              )
                            : const SizedBox.shrink(),
                      ),
                    _Thumb(icon: Icons.keyboard_double_arrow_up_rounded, size: 84, onDown: ui.controls.touchJump),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// De quién es la isla y cuánta gente hay, mientras se juega con más gente.
class _Together extends StatelessWidget {
  const _Together(this.view);
  final ValueNotifier<TogetherView> view;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: view,
    builder: (_, t, _) => !t.active
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Pill(
              child: Tagged(
                Icons.groups_rounded,
                t.phase == LanPhase.visiting
                    ? 'Isla de ${t.host ?? ''}'
                    : t.mates.isEmpty
                    ? 'Isla abierta'
                    : 'Isla abierta · ${t.mates.length + 1}',
              ),
            ),
          ),
  );
}

/// Botón redondo para el pulgar: responde al tocar, no al soltar.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.icon, required this.size, required this.onDown});
  final IconData icon;
  final double size;
  final VoidCallback onDown;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => onDown(),
    child: Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(color: IriTheme.paper, shape: BoxShape.circle),
      child: Icon(icon, size: size * 0.55, color: IriTheme.grape),
    ),
  );
}

/// Estrellas y misión en curso.
class _Status extends StatelessWidget {
  const _Status({required this.onQuests, required this.compact});
  final VoidCallback onQuests;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final hud = UiScope.of(context).hud;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder(
              valueListenable: hud.adventure,
              builder: (_, world, stars) => world == null ? stars! : WorldPill(world),
              child: ValueListenableBuilder(
                valueListenable: hud.stars,
                builder: (_, s, _) => Pill(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, color: IriTheme.sun, size: 26),
                      const SizedBox(width: 6),
                      Text('${s.taken} / ${s.total}'),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            const CoinPill(),
          ],
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder(
          valueListenable: hud.quest,
          builder: (_, q, _) => q == null
              ? const SizedBox.shrink()
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 270),
                  child: IriButton(
                    focusable: false,
                    onPressed: onQuests,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(q.title, style: IriTheme.text.copyWith(color: IriTheme.grape, fontSize: 16)),
                        if (!compact) Text(q.hint, style: IriTheme.text.copyWith(fontSize: 13.5, fontWeight: FontWeight.w500)),
                        if (q.goal case final goal?)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: LinearProgressIndicator(
                                    value: q.value! / goal,
                                    minHeight: 8,
                                    borderRadius: IriTheme.radius,
                                    color: IriTheme.sun,
                                    backgroundColor: const Color(0x226C4DF6),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text('${q.value} / $goal', style: IriTheme.text.copyWith(fontSize: 13)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Flecha hacia el objetivo y los metros que faltan.
/// Se quita de en medio durante una pelea.
class _Calm extends StatelessWidget {
  const _Calm(this.battle, {required this.child});
  final ValueListenable<Object?> battle;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: battle,
    builder: (_, b, child) => Visibility(visible: b == null, maintainState: true, child: child!),
    child: child,
  );
}

class _Compass extends StatelessWidget {
  const _Compass({required this.hud});
  final HudModel hud;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: hud.waypoint,
    builder: (_, w, _) => w == null
        ? const SizedBox.shrink()
        : Pill(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedRotation(
                  turns: _nearest(w.angle / 6.283185307),
                  duration: const Duration(milliseconds: 100),
                  child: const Icon(Icons.navigation_rounded, color: IriTheme.rose, size: 28),
                ),
                const SizedBox(width: 8),
                Text('${w.distance} m'),
              ],
            ),
          ),
  );

  /// La vuelta más próxima a la anterior: la flecha no da un giro entero al pasar por detrás.
  static double _shown = 0;
  static double _nearest(double turns) => _shown = turns + (_shown - turns).roundToDouble();
}

/// Lo que se puede hacer aquí y con qué botón.
class _Prompt extends StatelessWidget {
  const _Prompt({required this.mode});
  final InputMode mode;

  @override
  Widget build(BuildContext context) {
    final ui = UiScope.of(context);
    return ValueListenableBuilder(
      valueListenable: ui.hud.prompt,
      builder: (_, text, _) => text == null
          ? const SizedBox.shrink()
          : IriButton(
              focusable: false,
              color: IriTheme.sun,
              onPressed: ui.actions.interact,
              child: Text(switch (mode) {
                InputMode.keyboard => 'E   ·   $text',
                InputMode.gamepad => 'X   ·   $text',
                InputMode.remote => 'OK   ·   $text',
                InputMode.touch => text,
              }),
            ),
    );
  }
}

/// Los controles del aparato en uso, unos segundos al empezar y al cambiar de aparato.
class _Help extends StatefulWidget {
  const _Help({required this.controls});
  final Controls controls;
  @override
  State<_Help> createState() => _HelpState();
}

class _HelpState extends State<_Help> {
  /// Aparatos ya explicados: volver de una charla no repite la ayuda.
  static final _known = <InputMode>{};
  Timer? _timer;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    widget.controls.mode.addListener(_show);
    _show();
  }

  void _show() {
    if (!_known.add(widget.controls.mode.value)) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 9), () => setState(() => _shown = false));
    setState(() => _shown = true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.controls.mode.removeListener(_show);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: _shown ? 1 : 0,
    duration: const Duration(milliseconds: 300),
    child: Pill(
      child: Text(switch (widget.controls.mode.value) {
        InputMode.remote => 'Flechas: caminar   ·   OK: saltar y hablar   ·   Volver: menú',
        InputMode.gamepad => 'Palancas: caminar y mirar   ·   A: saltar   ·   X: usar   ·   Y: construir   ·   Start: menú',
        InputMode.touch => 'Izquierda: caminar   ·   Derecha: mirar',
        InputMode.keyboard => 'WASD: caminar   ·   Espacio: saltar   ·   E: usar   ·   B: construir   ·   Arrastra para mirar',
      }, style: IriTheme.text.copyWith(fontSize: 15)),
    ),
  );
}

/// Avisos breves, uno detrás de otro.
class Toasts extends StatefulWidget {
  const Toasts({required this.queue, super.key});
  final ToastQueue queue;
  @override
  State<Toasts> createState() => _ToastsState();
}

class _ToastsState extends State<Toasts> {
  final _waiting = <String>[];
  String? _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.queue.addListener(_arrived);
    _arrived();
  }

  void _arrived() {
    for (final t in widget.queue.take()) {
      // Repetir el mismo motivo diez veces seguidas no ayuda.
      if (t != _now && !_waiting.contains(t)) _waiting.add(t);
    }
    if (_timer == null && _waiting.isNotEmpty) _next();
  }

  void _next() {
    setState(() => _now = _waiting.isEmpty ? null : _waiting.removeAt(0));
    _timer = _now == null ? null : Timer(const Duration(milliseconds: 2400), _next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.queue.removeListener(_arrived);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 220),
    transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
    child: _now == null ? const SizedBox.shrink() : Pill(key: ValueKey(_now), child: Text(_now!)),
  );
}
