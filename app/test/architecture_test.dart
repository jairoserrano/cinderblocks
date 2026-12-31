import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Cada capa solo puede importar lo que dice ARCHITECTURE.md.
void main() {
  final rules = <String, bool Function(String)>{
    'scene': (i) => i.startsWith('dart:') || _packages(i, ['flutter_scene', 'vector_math', 'flutter', 'cinderblocks_core']) || i.startsWith('scene/'),
    'ui': (i) =>
        i.startsWith('dart:') ||
        i.startsWith('package:') && !i.startsWith('package:flutter_scene/') ||
        i.startsWith('ui/') ||
        i == 'game/hud.dart' ||
        i == 'game/controls.dart' ||
        i == 'game/input_mode.dart',
  };
  rules.forEach((layer, allowed) {
    test('lib/$layer respeta sus dependencias', () {
      final bad = <String>[];
      for (final f in Directory('lib/$layer').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final dir = f.absolute.parent.uri;
        for (final m in RegExp(r'''^(?:import|export) '([^']+)'(?: if \([^)]*\) '[^']+')*''', multiLine: true).allMatches(f.readAsStringSync())) {
          var target = m[1]!;
          if (!target.contains(':')) target = dir.resolve(target).path.split('/lib/').last;
          if (!allowed(target)) bad.add('${f.path}: ${m[1]}');
        }
      }
      expect(bad, isEmpty);
    });
  });
}

bool _packages(String i, List<String> names) => names.any((n) => i.startsWith('package:$n/'));
