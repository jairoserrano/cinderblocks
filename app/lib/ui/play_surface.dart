import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_scene_input/flutter_scene_input.dart';
import 'package:material_ui/material_ui.dart';

import '../game/controls.dart';

/// Ratón y dedos sobre el mundo. Con el dedo, la mitad izquierda es una palanca que nace donde se toca y el resto mueve la cámara.
class PlaySurface extends StatefulWidget {
  const PlaySurface({required this.controls, required this.child, super.key});
  final Controls controls;
  final Widget child;

  @override
  State<PlaySurface> createState() => _PlaySurfaceState();
}

class _PlaySurfaceState extends State<PlaySurface> {
  static const _reach = 56.0;
  int? _stick;
  final _others = <int, Offset>{};

  /// Centro y punta de la palanca mientras se usa.
  final _knob = ValueNotifier<(Offset, Offset)?>(null);
  Controls get _controls => widget.controls;

  /// Dónde y cuándo empezó cada pulsación, para distinguir un toque de un arrastre.
  final _began = <int, (Offset, Duration, int)>{};

  void _down(PointerDownEvent e) {
    _began[e.pointer] = (e.localPosition, e.timeStamp, e.buttons);
    if (e.kind != PointerDeviceKind.touch) return;
    if (_stick == null && e.localPosition.dx < context.size!.width * 0.45) {
      _stick = e.pointer;
      _knob.value = (e.localPosition, e.localPosition);
      _controls.touchMove(0, 0);
    } else {
      _others[e.pointer] = e.localPosition;
    }
  }

  void _hover(PointerEvent e) => _controls.pointer = e.kind == PointerDeviceKind.mouse ? e.localPosition : null;

  void _move(PointerMoveEvent e) {
    _hover(e);
    if (e.kind == PointerDeviceKind.mouse) return _controls.drag(e.delta.dx, e.delta.dy);
    if (e.pointer == _stick) {
      final center = _knob.value!.$1, d = e.localPosition - center, k = math.min(1.0, d.distance / _reach);
      final dir = d.distance == 0 ? Offset.zero : d / d.distance;
      _knob.value = (center, center + dir * (k * _reach));
      return _controls.touchMove(dir.dx * k, -dir.dy * k);
    }
    final before = _others[e.pointer];
    if (before == null) return;
    if (_others.length == 2) {
      final other = _others.entries.firstWhere((o) => o.key != e.pointer).value;
      final was = (before - other).distance, now = (e.localPosition - other).distance;
      if (was > 10 && now > 10) _controls.pinch(was / now);
    } else {
      _controls.drag(e.delta.dx, e.delta.dy, touch: true);
    }
    _others[e.pointer] = e.localPosition;
  }

  void _up(PointerEvent e) {
    if (_began.remove(e.pointer) case (final at, final since, final buttons) when e is PointerUpEvent) {
      final short = (e.localPosition - at).distance < 9 && e.timeStamp - since < const Duration(milliseconds: 350);
      if (short) _controls.taps.emit((e.localPosition, buttons & kSecondaryMouseButton != 0));
    }
    _others.remove(e.pointer);
    if (e.pointer != _stick) return;
    _stick = null;
    _knob.value = null;
    _controls.touchMove(0, 0);
  }

  @override
  void dispose() {
    _knob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      _controls.view = box.biggest;
      return _surface();
    },
  );

  Widget _surface() => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerHover: _hover,
    onPointerUp: _up,
    onPointerCancel: _up,
    child: Stack(
      fit: StackFit.expand,
      children: [
        InputListener(child: widget.child),
        ValueListenableBuilder(
          valueListenable: _knob,
          builder: (_, k, _) => k == null ? const SizedBox.shrink() : CustomPaint(painter: _KnobPainter(k.$1, k.$2)),
        ),
      ],
    ),
  );
}

class _KnobPainter extends CustomPainter {
  const _KnobPainter(this.center, this.tip);
  final Offset center, tip;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawCircle(center, 62, Paint()..color = const Color(0x40FFFFFF))
      ..drawCircle(tip, 27, Paint()..color = const Color(0xD9FFFFFF));
  }

  @override
  bool shouldRepaint(_KnobPainter old) => old.center != center || old.tip != tip;
}
