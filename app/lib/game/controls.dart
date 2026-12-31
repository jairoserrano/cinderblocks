import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene_input/flutter_scene_input.dart';

import 'hud.dart';
import 'input_mode.dart';

/// Lo que se puede hacer en la partida además de moverse.
enum PlayKey { act, build, rotate, undo, place, remove }

const _move = VectorAction('mover'), _look = DeltaAction('mirar'), _zoom = DeltaAction('zoom');
const _jump = ButtonAction('saltar'), _run = ButtonAction('correr');

final class _Press extends ButtonAction {
  const _Press(super.name, this.sends);

  /// [PlayKey] o [UiCommand].
  final Object sends;
}

KeyControl _key(PhysicalKeyboardKey k) => k.control;
ButtonBinding _on(Control c) => ButtonBinding(c);

/// Teclado, ratón, mando de juego, mando de la tele y pantalla táctil reducidos a lo mismo: moverse, mirar y pulsaciones.
/// Añadir un botón es añadir una línea a [_presses]. Con un menú abierto ([playing] = false) el mismo mando mueve la selección.
class Controls {
  Controls({required this.tv}) {
    FlutterInputSources.ensure(_system);
    _system
      ..addSource(_RemoteKeys())
      ..defaultPlayer.contexts.push(_set);
    _player.addActiveDeviceListener(_deviceChanged);
    // Hasta la primera pulsación se supone lo habitual en cada aparato.
    final phone = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
    if (tv || phone) mode.value = tv ? InputMode.remote : InputMode.touch;
  }

  /// En una tele las flechas son el mando a distancia, no un teclado.
  final bool tv;
  final mode = ValueNotifier(InputMode.keyboard);
  final keys = Signal<PlayKey>();

  /// Clic o toque corto sobre el mundo: dónde (px lógicos) y si fue con el botón derecho.
  final taps = Signal<(Offset, bool)>();

  /// Ratón sobre el mundo, o null.
  Offset? pointer;

  /// Tamaño de la zona de juego en px lógicos.
  Size view = const Size(1, 1);

  /// false = hay un menú encima o no se está jugando: nada se mueve.
  bool get playing => _playing;
  set playing(bool on) {
    // La tecla que cerró el menú aún no se ha leído: ese frame no cuenta, o volvería a actuar en la partida.
    if (on && !_playing) _skip = true;
    _playing = on;
  }

  bool _playing = false, _skip = false;
  double _repeat = 0;
  final commands = Signal<UiCommand>();

  double right = 0, forward = 0, lookX = 0, lookY = 0, zoom = 1;
  bool run = false, jump = false;
  bool get oneButton => mode.value == InputMode.remote;

  final _system = InputSystem.instance;
  PlayerInput get _player => _system.defaultPlayer;
  double _touchX = 0, _touchY = 0, _dragX = 0, _dragY = 0, _pinch = 1;
  bool _touchJump = false;

  static final _presses = <_Press, Map<String, Binding>>{
    const _Press('actuar', PlayKey.act): {'keyboard': _on(_key(PhysicalKeyboardKey.keyE)), 'gamepad': _on(GamepadControl.west)},
    const _Press('construir', PlayKey.build): {'keyboard': _on(_key(PhysicalKeyboardKey.keyB)), 'gamepad': _on(GamepadControl.north)},
    const _Press('girar', PlayKey.rotate): {'keyboard': _on(_key(PhysicalKeyboardKey.keyR)), 'gamepad': _on(GamepadControl.rightStickPress)},
    const _Press('deshacer', PlayKey.undo): {'keyboard': _on(_key(PhysicalKeyboardKey.keyZ)), 'gamepad': _on(GamepadControl.select)},
    const _Press('poner', PlayKey.place): {'gamepad': _on(GamepadControl.rightTrigger)},
    const _Press('quitar', PlayKey.remove): {'gamepad': _on(GamepadControl.leftTrigger)},
    const _Press('pausa', UiCommand.pause): {'keyboard': _on(_key(PhysicalKeyboardKey.escape)), 'gamepad': _on(GamepadControl.start)},
    const _Press('volver', UiCommand.back): {'gamepad': _on(GamepadControl.east)},
    const _Press('misiones', UiCommand.quests): {'keyboard': _on(_key(PhysicalKeyboardKey.keyQ))},
    const _Press('inventario', UiCommand.inventory): {'keyboard': _on(_key(PhysicalKeyboardKey.keyI)), 'gamepad': _on(GamepadControl.dpadUp)},
    const _Press('siguiente', UiCommand.nextSlot): {'gamepad': _on(GamepadControl.rightShoulder)},
    const _Press('anterior', UiCommand.previousSlot): {'gamepad': _on(GamepadControl.leftShoulder)},
    const _Press('borrador', UiCommand.toggleRemove): {'keyboard': _on(_key(PhysicalKeyboardKey.keyX)), 'gamepad': _on(GamepadControl.dpadDown)},
    const _Press('menú arriba', UiCommand.up): {'gamepad': _on(GamepadControl.dpadUp)},
    const _Press('menú abajo', UiCommand.down): {'gamepad': _on(GamepadControl.dpadDown)},
    const _Press('menú izquierda', UiCommand.left): {'gamepad': _on(GamepadControl.dpadLeft)},
    const _Press('menú derecha', UiCommand.right): {'gamepad': _on(GamepadControl.dpadRight)},
    const _Press('aceptar', UiCommand.accept): {'gamepad': _on(GamepadControl.south)},
    for (var i = 0; i < 9; i++)
      _Press('hueco ${i + 1}', UiCommand.values[UiCommand.slot1.index + i]): {'keyboard': _on(KeyControl(PhysicalKeyboardKey.digit1.usbHidUsage + i))},
  };

  static final _set = ActionSet('partida', {
    _move: {
      'keyboard': DpadBinding(
        up: _key(PhysicalKeyboardKey.keyW),
        down: _key(PhysicalKeyboardKey.keyS),
        left: _key(PhysicalKeyboardKey.keyA),
        right: _key(PhysicalKeyboardKey.keyD),
      ),
      'arrows': DpadBinding(
        up: _key(PhysicalKeyboardKey.arrowUp),
        down: _key(PhysicalKeyboardKey.arrowDown),
        left: _key(PhysicalKeyboardKey.arrowLeft),
        right: _key(PhysicalKeyboardKey.arrowRight),
      ),
      'gamepad': const StickBinding(GamepadControl.leftStick, processors: [Deadzone(0.15)]),
    },
    // En radianes: cada píxel de rueda o cada segundo de palanca.
    _look: {
      'gamepad': const StickBinding(GamepadControl.rightStick, processors: [Deadzone(0.15), PerSecond(2.6)]),
    },
    _zoom: {'mouse': const DeltaBinding(MouseControl.scroll)},
    _jump: {'keyboard': _on(_key(PhysicalKeyboardKey.space)), 'remote': _on(_RemoteKeys.ok), 'gamepad': _on(GamepadControl.south)},
    _run: {
      'keyboard': _on(_key(PhysicalKeyboardKey.shiftLeft)),
      'right': _on(_key(PhysicalKeyboardKey.shiftRight)),
      'gamepad': _on(GamepadControl.leftStickPress),
    },
    ..._presses,
  });

  void _deviceChanged() {
    mode.value = switch (_player.activeDeviceKind) {
      DeviceKind.gamepad => InputMode.gamepad,
      DeviceKind.keyboard when tv => InputMode.remote,
      DeviceKind.keyboard || DeviceKind.mouse => InputMode.keyboard,
      _ => mode.value,
    };
  }

  /// Lee los aparatos. Una vez por frame, antes de mover nada.
  void update(double dt) {
    _system.advanceFrame(dt);
    final active = _playing && !_skip;
    _skip = false;
    final f = _player, m = f.vector(_move), l = f.delta(_look), z = f.delta(_zoom).y;
    right = (m.x + _touchX).clamp(-1.0, 1.0);
    forward = (m.y + _touchY).clamp(-1.0, 1.0);
    // Palanca a fondo = correr; con teclado y ratón, Mayúsculas.
    final far = right * right + forward * forward > 0.85;
    run = f.button(_run).pressed || far && (mode.value == InputMode.gamepad || mode.value == InputMode.touch);
    jump = f.button(_jump).justPressed || _touchJump;
    lookX = l.x + _dragX;
    lookY = -l.y + _dragY;
    zoom = _pinch * (z == 0 ? 1 : (z > 0 ? 1.12 : 1 / 1.12));
    _dragX = _dragY = 0;
    _pinch = 1;
    _touchJump = false;
    final stickX = right, stickY = forward;
    if (!active) {
      right = forward = lookX = lookY = 0;
      zoom = 1;
      run = jump = false;
    }
    for (final p in _presses.keys) {
      if (!f.button(p).justPressed) continue;
      final s = p.sends;
      if (s is PlayKey) {
        if (active) keys.emit(s);
      } else if (_inMenus.contains(s) != active || s == UiCommand.back || s == UiCommand.pause) {
        commands.emit(s as UiCommand);
      }
    }
    if (!active) _stickInMenus(stickX, stickY, dt);
  }

  static const _inMenus = {UiCommand.up, UiCommand.down, UiCommand.left, UiCommand.right, UiCommand.accept};

  /// La palanca también recorre los menús, a saltos.
  void _stickInMenus(double x, double y, double dt) {
    if (mode.value != InputMode.gamepad || x.abs() < 0.6 && y.abs() < 0.6) {
      _repeat = 0;
      return;
    }
    if ((_repeat -= dt) > 0) return;
    _repeat = 0.26;
    commands.emit(x.abs() > y.abs() ? (x > 0 ? UiCommand.right : UiCommand.left) : (y > 0 ? UiCommand.up : UiCommand.down));
  }

  // Ratón y dedos, que llegan de los widgets.
  static const _perPixel = 0.0055;
  void drag(double dx, double dy, {bool touch = false}) {
    if (touch) mode.value = InputMode.touch;
    _dragX += dx * _perPixel;
    _dragY += dy * _perPixel;
  }

  void touchMove(double x, double y) {
    mode.value = InputMode.touch;
    _touchX = x;
    _touchY = y;
  }

  void touchJump() => _touchJump = true;
  void pinch(double factor) => _pinch *= factor;
}

/// El mando de la tele: sus teclas llegan con códigos físicos distintos en cada marca, así que se reconocen por lo que significan.
class _RemoteKeys extends InputSource {
  static final KeyControl ok = PhysicalKeyboardKey.select.control;
  static final _meaning = {
    LogicalKeyboardKey.select: ok,
    LogicalKeyboardKey.enter: ok,
    LogicalKeyboardKey.numpadEnter: ok,
    LogicalKeyboardKey.arrowUp: PhysicalKeyboardKey.arrowUp.control,
    LogicalKeyboardKey.arrowDown: PhysicalKeyboardKey.arrowDown.control,
    LogicalKeyboardKey.arrowLeft: PhysicalKeyboardKey.arrowLeft.control,
    LogicalKeyboardKey.arrowRight: PhysicalKeyboardKey.arrowRight.control,
  };
  InputSink? _sink;
  InputDevice? _device;

  @override
  void attach(InputSink sink) {
    _sink = sink;
    _device = sink.connectDevice(DeviceKind.keyboard, name: 'Mando a distancia');
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void detach() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _sink?.disconnectDevice(_device!);
    _sink = null;
  }

  bool _onKey(KeyEvent e) {
    final control = _meaning[e.logicalKey];
    // Las que ya traen su código normal las publica la fuente de teclado.
    if (control != null && e is! KeyRepeatEvent && control.usage != e.physicalKey.usbHidUsage) _sink?.publish(_device!, control, e is KeyDownEvent ? 1 : 0);
    return false;
  }
}
