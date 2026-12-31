import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

/// Color #rrggbb del catálogo pasado al espacio lineal en que trabaja el motor.
Vector4 linear(String hex, [double alpha = 1]) {
  final v = int.parse(hex.substring(1), radix: 16);
  return Vector4(_lin(v >> 16 & 255), _lin(v >> 8 & 255), _lin(v & 255), alpha);
}

double _lin(int c) {
  final s = c / 255;
  return s <= 0.04045 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
}

/// Lo mismo para un color 0xRRGGBB del personaje.
Vector4 rgbLinear(int rgb) => Vector4(_lin(rgb >> 16 & 255), _lin(rgb >> 8 & 255), _lin(rgb & 255), 1);
