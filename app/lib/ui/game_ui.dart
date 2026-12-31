import 'package:flutter/services.dart' show SystemNavigator;
import 'package:material_ui/material_ui.dart';

import 'package:cinderblocks_core/cinderblocks_core.dart' show Emote;

import '../game/hud.dart';
import '../game/input_mode.dart';
import 'build_panel.dart';
import 'creator.dart';
import 'hud_layer.dart';
import 'menus.dart';
import 'talk.dart';
import 'widgets.dart';

enum _Open { none, pause, quests, palette, rename }

/// Toda la interfaz: decide qué ventana se ve según el modo de la partida y reparte las órdenes de teclado y mando.
class GameUi extends StatefulWidget {
  const GameUi({super.key});
  @override
  State<GameUi> createState() => _GameUiState();
}

class _GameUiState extends State<GameUi> {
  late final _ui = UiScope.of(context);
  late final _belt = ToolBelt(_ui.actions);
  HudModel get _hud => _ui.hud;
  _Open _open = _Open.none;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ui.controls.commands.listen(_command);
      _ui.controls.mode.addListener(_modeChanged);
      _modeChanged();
    });
  }

  /// Con mando o control de la tele siempre se ve qué botón está seleccionado.
  void _modeChanged() => FocusManager.instance.highlightStrategy = switch (_ui.controls.mode.value) {
    InputMode.gamepad || InputMode.remote => FocusHighlightStrategy.alwaysTraditional,
    _ => FocusHighlightStrategy.automatic,
  };

  @override
  void dispose() {
    _ui.controls.commands.unlisten(_command);
    _ui.controls.mode.removeListener(_modeChanged);
    _belt.dispose();
    super.dispose();
  }

  void _show(_Open o) {
    setState(() => _open = o);
    if (_hud.mode.value == GameMode.play) _ui.actions.setPaused(o != _Open.none);
  }

  void _close() => _show(_Open.none);

  /// Botón Volver: cierra lo de encima; si no hay nada, abre el menú que toque. Desde el creador, el del aparato ([system]) sale.
  void _back({bool system = false}) {
    if (_open != _Open.none) return _close();
    switch (_hud.mode.value) {
      case GameMode.intro:
        _ui.actions.skipIntro();
      case GameMode.play when _hud.dialogue.value != null:
        if (_hud.dialogue.value!.options.isEmpty) _ui.actions.answer(0);
      case GameMode.play when _hud.build.value != null:
        // El control de la tele no tiene más botones: aquí están todas las herramientas.
        _ui.controls.oneButton ? _show(_Open.palette) : _ui.actions.setBuilding(false);
      case GameMode.play:
        _show(_Open.pause);
      case GameMode.creator:
        if (system) SystemNavigator.pop();
    }
  }

  void _command(UiCommand c) {
    final free = _open == _Open.none && _hud.mode.value == GameMode.play && _hud.dialogue.value == null, building = _hud.build.value;
    switch (c) {
      case UiCommand.up:
        _move(TraversalDirection.up);
      case UiCommand.down:
        _move(TraversalDirection.down);
      case UiCommand.left:
        _move(TraversalDirection.left);
      case UiCommand.right:
        _move(TraversalDirection.right);
      case UiCommand.accept:
        final at = FocusManager.instance.primaryFocus?.context;
        if (at != null) Actions.maybeInvoke(at, const ActivateIntent());
      case UiCommand.back:
        _back();
      case UiCommand.pause:
        _open != _Open.none || !free ? _back() : _show(_Open.pause);
      case UiCommand.quests when free:
        _show(_Open.quests);
      case UiCommand.inventory when free:
        if (building == null) _ui.actions.setBuilding(true);
        _show(_Open.palette);
      case UiCommand.nextSlot when free && building != null:
        _belt.step(1);
      case UiCommand.previousSlot when free && building != null:
        _belt.step(-1);
      case UiCommand.toggleRemove when free && building != null:
        _belt.toggleRemove(building.tool);
      default:
        final i = c.index - UiCommand.slot1.index;
        if (!free || i < 0) return;
        if (building != null) {
          _belt.pickSlot(i);
        } else if (i < Emote.values.length) {
          _ui.actions.emote(Emote.values[i]);
        }
    }
  }

  void _move(TraversalDirection d) => FocusManager.instance.primaryFocus?.focusInDirection(d);

  @override
  Widget build(BuildContext context) {
    // Las teles recortan los bordes: se deja el 4 %.
    final size = MediaQuery.sizeOf(context);
    final margin = _ui.controls.tv ? EdgeInsets.symmetric(horizontal: size.width * 0.04, vertical: size.height * 0.04) : const EdgeInsets.all(12);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => _back(system: true),
      child: ListenableBuilder(
        listenable: Listenable.merge([_hud.mode, _hud.dialogue, _hud.intro]),
        builder: (_, _) => Stack(
          fit: StackFit.expand,
          children: [
            _inside(margin, _under()),
            if (_open != _Open.none) const ModalBarrier(color: Color(0x662A2150), dismissible: false),
            if (_window() case final window?) _inside(margin, window),
          ],
        ),
      ),
    );
  }

  Widget _inside(EdgeInsets margin, Widget child) => SafeArea(
    child: Padding(padding: margin, child: child),
  );

  Widget _under() => switch (_hud.mode.value) {
    GameMode.creator => ExcludeFocus(
      excluding: _open != _Open.none,
      child: CreatorView(onRename: () => _show(_Open.rename)),
    ),
    GameMode.intro => switch (_hud.intro.value) {
      final card? => IntroView(card: card),
      _ => const SizedBox.shrink(),
    },
    GameMode.play => switch (_hud.dialogue.value) {
      final node? => DialogueView(node: node),
      _ => ExcludeFocus(
        excluding: _open != _Open.none,
        child: HudLayer(belt: _belt, onPause: () => _show(_Open.pause), onQuests: () => _show(_Open.quests), onPalette: () => _show(_Open.palette)),
      ),
    },
  };

  Widget? _window() => switch (_open) {
    _Open.none => null,
    _Open.pause => PausePanel(onClose: _close, onQuests: () => _show(_Open.quests), onRename: () => _show(_Open.rename)),
    _Open.quests => QuestsPanel(onClose: _close),
    _Open.palette => PalettePanel(belt: _belt, onClose: _close),
    _Open.rename => RenameView(onClose: _close),
  };
}
