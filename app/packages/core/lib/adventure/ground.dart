import 'dart:math' as math;
import 'dart:typed_data';

import '../geom.dart';
import '../mesh_data.dart';
import '../world/box_index.dart';
import 'relief.dart';
import 'worlds.dart';

/// Componente de color de 0..255 en el espacio lineal en que se pinta.
double linearOf(int c) {
  final s = c / 255;
  return s <= 0.04045 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
}

typedef Rgb = (double, double, double);
Rgb rgbOf(int hex) => (linearOf(hex >> 16 & 255), linearOf(hex >> 8 & 255), linearOf(hex & 255));

/// Suelo de un mundo: casillas de 2 m con escalones de medio metro, que se suben andando.
class Ground {
  Ground(this.def, List<Spot> flats) : n = (def.radius / cell).ceil() * 2 + 2 {
    top = Float32List(n * n)..fillRange(0, n * n, double.nan);
    stuff = Uint8List(n * n);
    final relief = reliefOf(def);
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final x = _local(i), z = _local(j), at = relief(x, z);
        var h = at?.$1, kind = at?.$2 ?? Stuff.earth;
        // Los sitios importantes van en llano, y el terreno se acerca a ellos poco a poco. yaw = radio.
        for (final f in flats) {
          final d = f.flatDistance(def.x + x, def.z + z);
          if (d > f.yaw + 9) continue;
          final want = f.y - def.y;
          if (d <= f.yaw) {
            h = want;
            kind = Stuff.path;
          } else if (h != null) {
            final t = 1 - (d - f.yaw) / 9;
            h = lerp(h, want, t * t * (3 - 2 * t));
          }
        }
        if (h == null) continue;
        top[j * n + i] = def.y + (h / step).round() * step;
        stuff[j * n + i] = kind.index;
      }
    }
    index = BoxIndex(_boxes());
  }

  static const cell = 2.0, step = 0.5;
  final WorldDef def;

  /// Casillas por lado.
  final int n;

  /// Altura de cada casilla en el mundo; NaN = no hay.
  late final Float32List top;
  late final Uint8List stuff;
  late final BoxIndex index;

  double _local(int i) => (i + 0.5 - n / 2) * cell;
  double centerX(int i) => def.x + _local(i);
  double centerZ(int j) => def.z + _local(j);

  /// Casilla bajo un punto, o -1.
  int cellAt(double x, double z) {
    final i = ((x - def.x) / cell + n / 2).floor(), j = ((z - def.z) / cell + n / 2).floor();
    return i < 0 || j < 0 || i >= n || j >= n || top[j * n + i].isNaN ? -1 : j * n + i;
  }

  /// Altura del suelo, o null si es mar o vacío.
  double? heightAt(double x, double z) {
    final c = cellAt(x, z);
    return c < 0 ? null : top[c];
  }

  Stuff stuffAt(double x, double z) {
    final c = cellAt(x, z);
    return c < 0 ? Stuff.earth : Stuff.values[stuff[c]];
  }

  /// Hasta dónde bajan los cortes: al fondo del mar o, en el cielo, a una roca que se afila.
  double bottomAt(int i, int j) {
    if (def.y == 0) return -5;
    final d = math.sqrt(_local(i) * _local(i) + _local(j) * _local(j)) / def.radius;
    return def.y - 1.5 - 13 * math.max(0, 1 - d * d) - (i * 7 + j * 13) % 3 * 0.8;
  }

  /// Cajas de choque: tiras de casillas iguales, unidas a lo ancho si coinciden.
  List<Solid> _boxes() {
    final used = Uint8List(n * n), out = <Solid>[];
    bool same(int c, int d) => used[d] == 0 && top[d] == top[c] && stuff[d] == stuff[c];
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final c = j * n + i;
        if (used[c] == 1 || top[c].isNaN) continue;
        var w = 1, h = 1;
        while (i + w < n && same(c, c + w)) {
          w++;
        }
        grow:
        while (j + h < n) {
          for (var k = 0; k < w; k++) {
            if (!same(c, c + h * n + k)) break grow;
          }
          h++;
        }
        for (var b = 0; b < h; b++) {
          used.fillRange(c + b * n, c + b * n + w, 1);
        }
        final x0 = def.x + (i - n / 2) * cell, z0 = def.z + (j - n / 2) * cell;
        out.add(Solid(x0, top[c] - 6, z0, x0 + w * cell, top[c], z0 + h * cell)..grip = Stuff.values[stuff[c]] == Stuff.ice ? 0.16 : 1);
      }
    }
    return out;
  }

  /// Casillas a las que se llega andando y saltando desde [from], sin pisar lava, y desde las que se puede volver.
  Uint8List reachable(Spot from) {
    final seen = Uint8List(n * n), first = cellAt(from.x, from.z);
    if (first < 0) return seen;
    final queue = [first];
    seen[first] = 1;
    while (queue.isNotEmpty) {
      final c = queue.removeLast(), i = c % n, j = c ~/ n;
      for (final (a, b) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final x = i + a, z = j + b, d = z * n + x;
        if (x < 0 || z < 0 || x >= n || z >= n || seen[d] == 1 || top[d].isNaN) continue;
        if (stuff[d] == Stuff.lava.index || (top[d] - top[c]).abs() > 1.05) continue;
        seen[d] = 1;
        queue.add(d);
      }
    }
    return seen;
  }

  /// La malla del suelo: una cara por casilla y los cortes entre alturas.
  MeshArrays mesh() {
    final q = QuadBuffer(n * n * 2), tops = [for (final t in def.top) (t.$1, rgbOf(t.$2))], sides = [for (final s in def.side) rgbOf(s)];
    const paths = {
      WorldId.arrecife: 0xFFF3D6,
      WorldId.volcan: 0x9A7F8E,
      WorldId.selva: 0xE8CF9A,
      WorldId.cumbre: 0xD5E2F6,
      WorldId.luna: 0xC9BCF5,
      WorldId.gruta: 0x6A6088,
    };
    final path = rgbOf(paths[def.id]!), ice = rgbOf(0x9FE4FF);
    final deep = def.y == 0 ? 3.0 : 12.0;
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final c = j * n + i, h = top[c];
        if (h.isNaN) continue;
        final x0 = def.x + (i - n / 2) * cell, z0 = def.z + (j - n / 2) * cell, x1 = x0 + cell, z1 = z0 + cell;
        final kind = Stuff.values[stuff[c]], local = h - def.y;
        if (kind != Stuff.lava) {
          final base = switch (kind) {
            Stuff.path => path,
            Stuff.ice => ice,
            _ => tops.firstWhere((t) => local <= t.$1, orElse: () => tops.last).$2,
          };
          // Un damero muy leve y algo de azar: que no parezca una mancha lisa.
          final k = 0.94 + ((i + j) & 1) * 0.045 + (i * 73 + j * 151 + def.seed) % 7 * 0.008;
          for (final (x, z) in [(x0, z1), (x1, z1), (x1, z0), (x0, z0)]) {
            q.vertex(x, h, z, 0, 1, 0, 0, 0, base.$1 * k, base.$2 * k, base.$3 * k);
          }
          q.close();
        }
        for (final (a, b) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final x = i + a, z = j + b, outside = x < 0 || z < 0 || x >= n || z >= n, d = outside ? -1 : z * n + x;
          final low = outside || top[d].isNaN ? bottomAt(i, j) : top[d];
          if (low >= h) continue;
          final p = a != 0 ? (a > 0 ? x1 : x0) : 0.0, s = b != 0 ? (b > 0 ? z1 : z0) : 0.0;
          final (ax, az, bx, bz) = a > 0
              ? (p, z1, p, z0)
              : a < 0
              ? (p, z0, p, z1)
              : b > 0
              ? (x0, s, x1, s)
              : (x1, s, x0, s);
          // Vetas horizontales: el color del corte cambia con la altura.
          var y1 = h;
          while (y1 > low + 1e-3) {
            final band = ((y1 - def.y - 1e-3) / 1.5).floor(), y0 = math.max(low, def.y + band * 1.5), col = sides[band % sides.length];
            double dark(double y) => (1 - (h - y) / (deep * 2.2)).clamp(0.45, 1.0);
            final k0 = dark(y0), k1 = dark(y1);
            q
              ..vertex(ax, y0, az, a.toDouble(), 0, b.toDouble(), 0, 0, col.$1 * k0, col.$2 * k0, col.$3 * k0)
              ..vertex(bx, y0, bz, a.toDouble(), 0, b.toDouble(), 0, 0, col.$1 * k0, col.$2 * k0, col.$3 * k0)
              ..vertex(bx, y1, bz, a.toDouble(), 0, b.toDouble(), 0, 0, col.$1 * k1, col.$2 * k1, col.$3 * k1)
              ..vertex(ax, y1, az, a.toDouble(), 0, b.toDouble(), 0, 0, col.$1 * k1, col.$2 * k1, col.$3 * k1)
              ..close();
            y1 = y0;
          }
        }
      }
    }
    // En el cielo se ve la roca por debajo.
    if (def.y > 0) {
      for (var j = 0; j < n; j++) {
        for (var i = 0; i < n; i++) {
          if (top[j * n + i].isNaN) continue;
          final y = bottomAt(i, j), x0 = def.x + (i - n / 2) * cell, z0 = def.z + (j - n / 2) * cell, col = sides[(i + j) % sides.length];
          for (final (x, z) in [(x0, z0), (x0 + cell, z0), (x0 + cell, z0 + cell), (x0, z0 + cell)]) {
            q.vertex(x, y, z, 0, -1, 0, 0, 0, col.$1 * 0.5, col.$2 * 0.5, col.$3 * 0.5);
          }
          q.close();
          for (final (a, b) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final d = (j + b) * n + i + a;
            if (i + a < 0 || j + b < 0 || i + a >= n || j + b >= n || top[d].isNaN) continue;
            final other = bottomAt(i + a, j + b);
            if (other <= y) continue;
            final p = a > 0 ? x0 + cell : x0, s = b > 0 ? z0 + cell : z0;
            final (ax, az, bx, bz) = a > 0
                ? (p, z0 + cell, p, z0)
                : a < 0
                ? (p, z0, p, z0 + cell)
                : b > 0
                ? (x0, s, x0 + cell, s)
                : (x0 + cell, s, x0, s);
            for (final (x, z, h) in [(ax, az, y), (bx, bz, y), (bx, bz, other), (ax, az, other)]) {
              q.vertex(x, h, z, a.toDouble(), 0, b.toDouble(), 0, 0, col.$1 * 0.5, col.$2 * 0.5, col.$3 * 0.5);
            }
            q.close();
          }
        }
      }
    }
    return q.build();
  }

  /// Superficies de lava (todas las casillas de ese material), o null.
  MeshArrays? lava() {
    final q = QuadBuffer(64);
    for (var c = 0; c < n * n; c++) {
      if (top[c].isNaN || stuff[c] != Stuff.lava.index) continue;
      final x0 = def.x + (c % n - n / 2) * cell, z0 = def.z + (c ~/ n - n / 2) * cell, y = top[c] + 0.12;
      for (final (x, z) in [(x0, z0 + cell), (x0 + cell, z0 + cell), (x0 + cell, z0), (x0, z0)]) {
        q.vertex(x, y, z, 0, 1, 0, x, z, 1, 1, 1);
      }
      q.close();
      // Donde cae a otra casilla de lava, una cortina.
      for (final (a, b) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final i = c % n + a, j = c ~/ n + b, d = j * n + i;
        if (i < 0 || j < 0 || i >= n || j >= n || top[d].isNaN || stuff[d] != Stuff.lava.index || top[d] >= top[c]) continue;
        const out = 0.1;
        final x1 = x0 + cell, z1 = z0 + cell, low = top[d] + 0.12;
        final (ax, az, bx, bz) = a > 0
            ? (x1 + out, z1, x1 + out, z0)
            : a < 0
            ? (x0 - out, z0, x0 - out, z1)
            : b > 0
            ? (x0, z1 + out, x1, z1 + out)
            : (x1, z0 - out, x0, z0 - out);
        for (final (x, h, z) in [(ax, low, az), (bx, low, bz), (bx, y, bz), (ax, y, az)]) {
          q.vertex(x, h, z, a.toDouble(), 0, b.toDouble(), x, z, 1, 1, 1);
        }
        q.close();
      }
    }
    return q.vertices == 0 ? null : q.build();
  }

  /// Orla de agua clara alrededor de la costa, que se desvanece mar adentro; null en el cielo.
  MeshArrays? shallows(double water) {
    if (def.y > 0) return null;
    const wide = 3.4, around = 2;
    final q = QuadBuffer(256), y = water + 0.05;
    bool land(int i, int j) => i >= 0 && j >= 0 && i < n && j < n && !top[j * n + i].isNaN;
    // Transparencia en cada esquina según lo lejos que queda la tierra: la espuma rodea los cabos sin dientes.
    double foam(int i, int j) {
      var best = wide;
      for (var b = -around - 1; b <= around; b++) {
        for (var a = -around - 1; a <= around; a++) {
          if (!land(i + a, j + b)) continue;
          final dx = (a > 0 ? a : (a < -1 ? -a - 1 : 0)) * cell, dz = (b > 0 ? b : (b < -1 ? -b - 1 : 0)) * cell;
          best = math.min(best, math.sqrt(dx * dx + dz * dz));
        }
      }
      return 0.75 * (1 - best / wide);
    }

    for (var j = -around; j < n + around; j++) {
      for (var i = -around; i < n + around; i++) {
        if (land(i, j)) continue;
        final corners = [(i, j + 1), (i + 1, j + 1), (i + 1, j), (i, j)], alphas = [for (final (a, b) in corners) foam(a, b)];
        if (alphas.every((a) => a <= 0)) continue;
        for (final (k, (a, b)) in corners.indexed) {
          q.vertex(def.x + (a - n / 2) * cell, y, def.z + (b - n / 2) * cell, 0, 1, 0, 0, 0, 0.55, 0.95, 0.9, alphas[k]);
        }
        q.close();
      }
    }
    return q.build();
  }
}
