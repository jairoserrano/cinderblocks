import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cinderblocks/game/controls.dart';
import 'package:cinderblocks/game/hud.dart';
import 'package:cinderblocks/ui/creator.dart';
import 'package:cinderblocks/ui/widgets.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:material_ui/material_ui.dart';

class _Actions implements GameActions {
  _Actions(this.hud);
  final HudModel hud;
  @override
  void changeLook(AvatarLook look) => hud.look.value = look;
  @override
  void click() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// La pantalla del nombre, abierta como en la tele (960 × 540 puntos). Los aparatos son únicos: un [Controls] por archivo de pruebas.
class RenameTester {
  RenameTester({required bool tv}) : controls = Controls(tv: tv);
  final Controls controls;
  final hud = HudModel();

  Future<void> open(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 2;
    addTearDown(t.view.reset);
    hud.look.value = const AvatarLook().copyWith(name: 'Ana');
    await t.pumpWidget(
      MaterialApp(
        home: UiScope(
          hud: hud,
          actions: _Actions(hud),
          controls: controls,
          child: Material(child: RenameView(onClose: () {})),
        ),
      ),
    );
    await t.pumpAndSettle();
  }
}

Future<void> press(WidgetTester t, List<LogicalKeyboardKey> keys) async {
  for (final k in keys) {
    await t.sendKeyEvent(k);
    await t.pumpAndSettle();
  }
}
