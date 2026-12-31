import 'package:material_ui/material_ui.dart';

import '../game/controls.dart';
import '../game/hud.dart';
import 'theme.dart';

/// Acceso de cualquier widget a la partida: lo que se lee, lo que se pide y los mandos.
class UiScope extends InheritedWidget {
  const UiScope({required this.hud, required this.actions, required this.controls, required super.child, super.key});
  final HudModel hud;
  final GameActions actions;
  final Controls controls;

  static UiScope of(BuildContext c) => c.getInheritedWidgetOfExactType<UiScope>()!;
  @override
  bool updateShouldNotify(UiScope old) => false;
}

/// El único botón del juego. Funciona igual con dedo, ratón, teclado, mando y control de la tele; con estos últimos se
/// agranda y se rodea de color al tenerlo seleccionado.
class IriButton extends StatefulWidget {
  const IriButton({
    required this.onPressed,
    required this.child,
    this.selected = false,
    this.autofocus = false,
    this.focusable = true,
    this.color = IriTheme.paper,
    this.ink = IriTheme.ink,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    this.radius = 16,
    this.label,
    this.focusNode,
    this.onFocus,
    super.key,
  });
  final VoidCallback? onPressed;
  final Widget child;
  final bool selected, autofocus;

  /// Los botones de la partida no se seleccionan: las flechas son para caminar.
  final bool focusable;
  final Color color, ink;
  final EdgeInsets padding;
  final double radius;

  final FocusNode? focusNode;

  /// Al quedar seleccionado con el mando o las flechas.
  final VoidCallback? onFocus;

  /// Para lectores de pantalla cuando el contenido es solo un dibujo.
  final String? label;

  @override
  State<IriButton> createState() => _IriButtonState();
}

class _IriButtonState extends State<IriButton> {
  bool _focused = false, _hovered = false, _down = false;

  void _press() {
    if (widget.onPressed == null) return;
    UiScope.of(context).actions.click();
    widget.onPressed!();
  }

  void _focus(bool on) {
    setState(() => _focused = on);
    if (on) widget.onFocus?.call();
    if (on) Scrollable.ensureVisible(context, alignment: 0.5, duration: const Duration(milliseconds: 160));
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onPressed != null, lit = widget.selected, color = lit ? IriTheme.grape : widget.color, ink = lit ? Colors.white : widget.ink;
    return Semantics(
      button: true,
      enabled: on,
      selected: lit,
      label: widget.label,
      child: FocusableActionDetector(
        enabled: on && widget.focusable,
        autofocus: widget.autofocus,
        focusNode: widget.focusNode,
        mouseCursor: on ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: _focus,
        onShowHoverHighlight: (h) => setState(() => _hovered = h),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _press())},
        child: GestureDetector(
          onTap: on ? _press : null,
          onTapDown: (_) => setState(() => _down = true),
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          child: AnimatedScale(
            scale: _down ? 0.94 : (_focused ? 1.06 : 1),
            duration: const Duration(milliseconds: 110),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 110),
              padding: widget.padding,
              decoration: BoxDecoration(
                color: Color.alphaBlend(Color(_hovered && !lit ? 0x146C4DF6 : 0), color.withValues(alpha: on ? color.a : 0.55)),
                borderRadius: BorderRadius.circular(widget.radius),
                border: Border.all(color: _focused ? IriTheme.sun : const Color(0x142A2150), width: 3, strokeAlign: BorderSide.strokeAlignOutside),
                boxShadow: const [BoxShadow(color: Color(0x2E2A2150), offset: Offset(0, 3))],
              ),
              child: DefaultTextStyle(
                style: IriTheme.text.copyWith(color: ink.withValues(alpha: on ? 1 : 0.5), fontSize: 16),
                child: IconTheme(
                  data: IconThemeData(color: ink.withValues(alpha: on ? 1 : 0.5), size: 24),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Icono con texto al lado.
class Tagged extends StatelessWidget {
  const Tagged(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon),
      const SizedBox(width: 8),
      Flexible(child: Text(text, softWrap: false, overflow: TextOverflow.fade)),
    ],
  );
}

/// Fila de botones: en varias líneas si hay altura y, en un teléfono tumbado, en una sola que se desliza.
class ButtonStrip extends StatelessWidget {
  const ButtonStrip(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => MediaQuery.sizeOf(context).height > 480
      ? Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
          child: Wrap(spacing: 9, runSpacing: 9, children: children),
        )
      : SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
          child: Row(
            children: [for (final c in children) Padding(padding: const EdgeInsets.only(right: 9), child: c)],
          ),
        );
}

/// Círculo de color para elegir.
class Swatch extends StatelessWidget {
  const Swatch({required this.rgb, required this.selected, required this.onPressed, super.key});
  final int rgb;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IriButton(
    onPressed: onPressed,
    color: Color(0xFF000000 | rgb),
    radius: 20,
    padding: EdgeInsets.zero,
    label: 'Color',
    child: SizedBox.square(dimension: 34, child: selected ? Icon(Icons.check_rounded, color: (rgb >> 8 & 255) > 150 ? IriTheme.ink : Colors.white) : null),
  );
}

/// Ventana sobre la partida: atrapa la selección del mando mientras está abierta.
class Panel extends StatelessWidget {
  const Panel({required this.title, required this.child, this.onClose, this.width = 560, this.actions = const [], super.key});
  final String title;
  final Widget child;
  final VoidCallback? onClose;
  final double width;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => FocusScope(
    autofocus: true,
    child: Center(
      child: Container(
        width: width,
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
        decoration: const BoxDecoration(color: Color(0xFAF7F3FF), borderRadius: BorderRadius.all(Radius.circular(26))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: IriTheme.text.copyWith(fontSize: 24))),
                ...actions,
                if (onClose != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: IriButton(onPressed: onClose, padding: const EdgeInsets.all(6), label: 'Cerrar', child: const Icon(Icons.close_rounded)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(child: child),
          ],
        ),
      ),
    ),
  );
}
