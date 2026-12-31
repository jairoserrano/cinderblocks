import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Guarda la partida en el aparato: como mucho una vez por segundo, y al salir.
class Saves {
  Saves(this._collect, this._onError);
  final SaveData Function() _collect;
  final VoidCallback _onError;
  final _store = SharedPreferencesAsync();
  Timer? _timer;
  bool _dirty = false, _warned = false;
  static const _key = 'partida';

  static Future<SaveData> read() async {
    String? text;
    try {
      text = await SharedPreferencesAsync().getString(_key);
    } catch (e) {
      debugPrint('No se pudo leer la partida: $e');
    }
    return SaveData.decode(text, math.Random());
  }

  void touch() {
    _dirty = true;
    _timer ??= Timer(const Duration(seconds: 1), flush);
  }

  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    if (!_dirty) return;
    _dirty = false;
    try {
      await _store.setString(_key, _collect().encode());
    } catch (e) {
      debugPrint('No se pudo guardar la partida: $e');
      if (!_warned) _onError();
      _warned = true;
    }
  }
}
