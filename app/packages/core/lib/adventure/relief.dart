import 'dart:math' as math;

import 'worlds.dart';

/// De qué es el suelo de una casilla.
enum Stuff { earth, path, ice, lava }

/// Altura (metros sobre la base del mundo) y material en un punto local; null = mar o vacío.
typedef Relief = (double, Stuff)? Function(double x, double z);

/// Ondas suaves y siempre iguales: −1.6..1.6.
double _wob(double x, double z, double s) =>
    math.sin(x * 0.13 + s) + math.sin(z * 0.16 + s * 1.7) * 0.6 * math.cos(x * 0.05 - s) + 0.35 * math.sin((x + z) * 0.24 + s * 2.3);

/// Costa irregular: distancia al borde, positiva hacia dentro.
double _inside(double x, double z, double radius, double s) {
  final a = math.atan2(x, z);
  return radius * (0.93 + 0.05 * math.sin(3 * a + s) + 0.035 * math.sin(5 * a + s * 2.1)) - math.sqrt(x * x + z * z);
}

double _smooth(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// El relieve de cada mundo. Pendientes suaves para caminar y algún corte alto para mirar.
Relief reliefOf(WorldDef w) {
  final r = w.radius;
  return switch (w.id) {
    WorldId.arrecife => (x, z) {
      final edge = _inside(x, z, r, 1);
      if (edge < 0) return null;
      final d = math.sqrt(x * x + z * z);
      // Lagunas por las que asoma el mar.
      if (math.sin(x * 0.19 + 0.6) + math.cos(z * 0.17 + 1) > 1.35 && d > 11 && edge > 5) return null;
      if (d < 7) return (2.5, Stuff.path);
      return (0.6 + 1.1 * _smooth(2, 12, edge) * (1 + _wob(x, z, 2)) + 1.6 * _smooth(16, 7, d), Stuff.earth);
    },
    WorldId.volcan => (x, z) {
      final edge = _inside(x, z, r, 2.2);
      if (edge < 0) return null;
      final d = math.sqrt(x * x + z * z), a = math.atan2(x, z);
      if (d < 4.2) return (12.4, Stuff.lava);
      final river = [1.05, 3.6, 5.3].any((k) => (math.sin(a - k - 0.1 * math.sin(d * 0.3)) * d).abs() < 1.5 && math.cos(a - k) > 0);
      // El cono: la lava rebosa por tres sitios y baja en coladas hasta los ríos.
      if (d < 15) {
        final cone = 1.6 + (15 - d) * 1.42;
        return river ? (math.min(12.4, math.max(0.2, cone - 1)), Stuff.lava) : (math.min(15, cone), Stuff.earth);
      }
      // Dos anillos de piedra cruzan la lava.
      if (river && (d - 19).abs() > 1.6 && (d - 29).abs() > 1.6) return (0.2, Stuff.lava);
      return (1 + 1.3 * _smooth(1, 9, edge) * math.max(0, 0.7 + _wob(x, z, 5)), river ? Stuff.path : Stuff.earth);
    },
    WorldId.selva => (x, z) {
      final edge = _inside(x, z, r, 6);
      if (edge < 0) return null;
      final d = math.sqrt(x * x + z * z), trail = (x + 6 * math.sin(z * 0.13)).abs();
      if (d < 7) return (2.5, Stuff.path);
      if ((x - 17) * (x - 17) + (z + 13) * (z + 13) < 34) return null;
      final h = 1 + 2.1 * _smooth(1, 14, edge) * math.max(0, 0.9 + _wob(x, z, 11));
      return trail < 2 ? (math.min(h, 2.4), Stuff.path) : (h, Stuff.earth);
    },
    WorldId.cumbre => (x, z) {
      final edge = _inside(x, z, r, 4);
      if (edge < 0) return null;
      final px = x - 9, pz = z - 7, peak = math.sqrt(px * px + pz * pz);
      if (peak < 13) return (math.min(19, 2.5 + (13 - peak) * 1.5 + 0.8 * _wob(x * 3, z * 3, 3)), Stuff.earth);
      if ((x + 14) * (x + 14) + (z + 8) * (z + 8) < 95) return (1, Stuff.ice);
      return (1 + 1.5 * _smooth(1, 12, edge) * math.max(0, 0.8 + _wob(x, z, 8)), Stuff.earth);
    },
    WorldId.luna => (x, z) {
      final edge = _inside(x, z, r, 9);
      if (edge < 0) return null;
      final d = math.sqrt(x * x + z * z);
      if (d < 7) return (2, Stuff.path);
      var h = 1.4 + 0.8 * _wob(x, z, 14);
      for (final (cx, cz, cr) in const [(-15.0, 4.0, 5.0), (12.0, 15.0, 4.0), (9.0, -17.0, 5.5)]) {
        final c = math.sqrt((x - cx) * (x - cx) + (z - cz) * (z - cz)) / cr;
        if (c < 1.5) h += c < 1 ? 1.5 * c * c - 1.5 : 1.5 * _smooth(1.5, 1, c) * 0.6;
      }
      return (math.max(0.5, h), Stuff.earth);
    },
    WorldId.nido => (x, z) {
      final edge = _inside(x, z, r, 3);
      if (edge < 0) return null;
      final d = math.sqrt(x * x + z * z);
      if (d < 7) return (10, Stuff.path);
      // Una sola rampa que da la vuelta a la montaña como una caracola.
      if (d > r - 7.5) return (1.2, Stuff.path);
      const turns = 1.2, start = 0.4;
      final a = (math.atan2(x, z) - start) % (2 * math.pi);
      var best = 0.0, gap = 1e9;
      for (var k = 0; k < 3; k++) {
        final t = (a / (2 * math.pi) + k) / turns;
        if (t > 1.05) break;
        final g = (d - lerpD(r - 9.5, 7, math.min(1, t))).abs();
        if (g < gap) {
          gap = g;
          best = t;
        }
      }
      return (1 + 9 * math.min(1, best), gap < 2.4 ? Stuff.path : Stuff.earth);
    },
  };
}

double lerpD(double a, double b, double t) => a + (b - a) * t;
