import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'rename_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final screen = RenameTester(tv: false);
  const left = LogicalKeyboardKey.arrowLeft;

  testWidgets('con teclado las flechas mueven el cursor del campo', (t) async {
    await screen.open(t);
    final field = t.widget<TextField>(find.byType(TextField)).controller!;
    field.selection = const TextSelection.collapsed(offset: 3);
    await t.pump();
    await press(t, [left, left]);
    expect(field.selection.extentOffset, 1);
    await press(t, [LogicalKeyboardKey.delete]);
    expect(field.text, 'Aa');
  });
}
