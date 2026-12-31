import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'widgets.dart';

/// Teclado en pantalla para el control de la tele y el mando. El del aparato no sirve: en Android TV las flechas no llegan a él.
class LetterBoard extends StatelessWidget {
  const LetterBoard({required this.text, required this.maxLength, required this.onChanged, super.key});
  final TextEditingController text;
  final int maxLength;
  final VoidCallback onChanged;

  static const _rows = ['1234567890', 'QWERTYUIOP', 'ASDFGHJKLÑ', 'ZXCVBNMÁÉÍ'];

  int get _at => text.selection.isValid ? text.selection.extentOffset : text.text.length;

  void _set(String value, int at) {
    text.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: at),
    );
    onChanged();
  }

  /// Mayúscula al empezar cada palabra; el resto, minúsculas.
  void _type(String key) {
    final t = text.text, i = _at;
    if (t.length >= maxLength) return;
    final starts = i == 0 || t[i - 1] == ' ';
    _set(t.replaceRange(i, i, starts ? key.toUpperCase() : key.toLowerCase()), i + 1);
  }

  void _erase() {
    final i = _at;
    if (i > 0) _set(text.text.replaceRange(i - 1, i, ''), i - 1);
  }

  void _move(int by) => _set(text.text, (_at + by).clamp(0, text.text.length));

  /// Un teclado de verdad conectado a la tele también escribe.
  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _erase();
      return KeyEventResult.handled;
    }
    final c = e.character;
    if (c == null || c.length != 1 || c.codeUnitAt(0) <= 32) return KeyEventResult.ignored;
    _type(c);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: Column(
      children: [
        ListenableBuilder(listenable: text, builder: (_, _) => _field()),
        const SizedBox(height: 10),
        for (final (i, row) in _rows.indexed)
          Row(children: [for (final (k, letter) in row.split('').indexed) _key(Text(letter), () => _type(letter), first: i == 1 && k == 0)]),
        Row(
          children: [
            _key(const Text('Ó'), () => _type('Ó')),
            _key(const Text('Ú'), () => _type('Ú')),
            _key(const Text('-'), () => _type('-')),
            _key(const Text('espacio'), () => _type(' '), wide: 3),
            _key(const Icon(Icons.arrow_left_rounded, size: 30), () => _move(-1), label: 'Mover a la izquierda'),
            _key(const Icon(Icons.arrow_right_rounded, size: 30), () => _move(1), label: 'Mover a la derecha'),
            _key(const Icon(Icons.backspace_rounded, size: 20), _erase, wide: 2, label: 'Borrar'),
          ],
        ),
      ],
    ),
  );

  Widget _key(Widget child, VoidCallback onPressed, {int wide = 1, bool first = false, String? label}) => Expanded(
    flex: wide,
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: IriButton(
        autofocus: first,
        onPressed: onPressed,
        radius: 11,
        padding: EdgeInsets.zero,
        label: label,
        child: SizedBox(height: 36, child: Center(child: child)),
      ),
    ),
  );

  /// Lo escrito, con el cursor en su sitio.
  Widget _field() {
    final style = IriTheme.text.copyWith(fontSize: 24);
    return Container(
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: IriTheme.radius,
        border: Border.all(color: IriTheme.grape, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text.text.substring(0, _at), style: style),
          Container(width: 3, height: 28, color: IriTheme.rose),
          Text(text.text.substring(_at), style: style),
        ],
      ),
    );
  }
}
