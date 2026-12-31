import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cinderblocks/ui/letter_board.dart';
import 'package:cinderblocks/ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'rename_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final screen = RenameTester(tv: true);
  const ok = LogicalKeyboardKey.select, left = LogicalKeyboardKey.arrowLeft, right = LogicalKeyboardKey.arrowRight;
  const up = LogicalKeyboardKey.arrowUp, down = LogicalKeyboardKey.arrowDown;

  testWidgets('con el control de la tele se escribe, se mueve el cursor, se borra y se acepta', (t) async {
    await screen.open(t);
    expect(find.byType(TextField), findsNothing);
    String written() {
      final v = t.widget<LetterBoard>(find.byType(LetterBoard)).text.value;
      return v.text.replaceRange(v.selection.extentOffset, v.selection.extentOffset, '|');
    }

    // Empieza en la Q; W y E están a su derecha.
    await press(t, [ok, right, ok]);
    expect(written(), 'Anaqw|');
    // Abajo del todo: borrar es la última tecla.
    await press(t, [down, down, down]);
    for (var i = 0; i < 9; i++) {
      await press(t, [right]);
    }
    await press(t, [ok]);
    expect(written(), 'Anaq|');
    // Cursor dos a la izquierda y borrar la "n".
    await press(t, [left, left, ok, ok, right, right, ok]);
    expect(written(), 'A|aq');
    await press(t, [down, down]);
    final listo = find.ancestor(of: find.text('Listo'), matching: find.byType(IriButton));
    expect(listo, findsOneWidget);
    await press(t, [right, ok]);
    expect(screen.hud.look.value.name, 'Aaq');
  });

  testWidgets('todas las teclas se alcanzan con flechas y caben en la pantalla', (t) async {
    await screen.open(t);
    final seen = <Rect>{};
    void look() => seen.add(FocusManager.instance.primaryFocus!.rect);
    await press(t, [up]);
    for (var row = 0; row < 5; row++) {
      for (var k = 0; k < 10; k++) {
        look();
        await press(t, [row.isEven ? right : left]);
      }
      await press(t, [down]);
    }
    expect(seen.length, greaterThanOrEqualTo(47));
    for (final r in seen) {
      expect(r.top >= 0 && r.bottom <= 540 && r.left >= 0 && r.right <= 960, isTrue, reason: '$r se sale');
    }
  });
}
