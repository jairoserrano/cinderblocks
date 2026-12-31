import 'dart:math' as math;

import '../geom.dart';
import 'worlds.dart';

/// Tipos de escalón de un reto.
enum StepKind {
  fija,

  /// Va y viene.
  movil,

  /// Aguanta un momento bajo los pies, cae y vuelve.
  fragil,

  /// Lanza hacia arriba.
  rebote,

  /// Descanso con bandera: desde aquí se vuelve a intentar.
  bandera,

  /// El final, con el premio.
  meta,
}

/// Un escalón: cuadrado, con (x, y, z) en el centro de su cara de arriba.
class CourseStep {
  CourseStep(this.kind, this.x, this.y, this.z, this.half, this.stretch, {this.by = const Spot(0, 0, 0), this.period = 1, this.phase = 0})
    : solid = Solid(x - half, y - thick, z - half, x + half, y, z + half, kind == StepKind.rebote ? bounceSpeed : 0);
  final StepKind kind;
  final double x, y, z, half;

  /// Tramo entre banderas al que pertenece.
  final int stretch;

  /// Vaivén: ±[by] con este periodo.
  final Spot by;
  final double period, phase;
  final Solid solid;
  static const thick = 0.6, bounceSpeed = 13.2;

  double swing(double time) => kind == StepKind.movil ? math.sin(time * tau / period + phase) : 0;
}

class _Level {
  const _Level(this.steps, this.gap, this.half, this.rise, this.moving, this.crumble, this.rest, this.row);
  final int steps, rest;

  /// [row] = separación entre las filas del zigzag: que ni con ayuda se tapen unas a otras.
  final double gap, half, rise, moving, crumble, row;
}

const _levels = {
  Difficulty.facil: _Level(8, 1.1, 1.45, 0.55, 0, 0, 3, 8.2),
  Difficulty.medio: _Level(12, 1.9, 1.05, 0.75, 0.3, 0.12, 4, 7.6),
  Difficulty.dificil: _Level(18, 2.6, 0.78, 0.9, 0.36, 0.26, 6, 7.4),
};

/// Hueco entre los bordes de dos cuadrados, por el camino más corto.
double gapBetween(double ax, double az, double ah, double bx, double bz, double bh) {
  final x = math.max(0.0, (ax - bx).abs() - ah - bh), z = math.max(0.0, (az - bz).abs() - ah - bh);
  return math.sqrt(x * x + z * z);
}

/// Inventa el recorrido de un reto. La misma semilla da siempre el mismo.
///
/// [ease] = cuánta ayuda hay en cada tramo (0, 1 o 2). Cambiarla solo mueve lo que queda por delante: los números al azar
/// se gastan igual, así que el camino ya recorrido y la bandera donde se está no se mueven.
List<CourseStep> buildCourse(WorldDef world, ChallengeDef def, Difficulty difficulty, int seed, {List<int> ease = const []}) {
  final l = _levels[difficulty]!, random = math.Random(seed * 31 + difficulty.index), out = <CourseStep>[];
  // Con poca gravedad se llega más lejos y más alto.
  final far = 1 + (1 / world.weight - 1) * 0.45;
  final shore = world.radius + 3.2, start = world.at(def.angle, shore), dx = math.sin(def.angle), dz = math.cos(def.angle), side = def.turn;
  const ring = 9.5, row = 15.0;
  final between = l.row;

  /// Punto a [s] metros del principio de la curva del reto, con un desvío lateral [j].
  (double, double) curve(double s, double j) {
    switch (def.style) {
      case CourseStyle.espiral:
        final a = def.angle + math.pi + side * s / ring, r = ring + j;
        return (start.x + dx * ring + math.sin(a) * r, start.z + dz * ring + math.cos(a) * r);
      case CourseStyle.sendero:
        final r = shore + 1.5 + math.min(s * 0.25, 4), a = def.angle + side * s / r;
        return (world.x + math.sin(a) * (r + j), world.z + math.cos(a) * (r + j));
      case CourseStyle.zigzag:
        // Filas paralelas a la costa, cada una más afuera y más arriba que la anterior.
        final lap = row + between;
        final k = (s / lap).floor(), rest = s - k * lap, along = math.min(rest, row), away = k * between + math.max(0, rest - row);
        final t = (k.isEven ? along : row - along) - row * 0.2;
        return (start.x + dz * side * t + dx * (away + j), start.z - dx * side * t + dz * (away + j));
    }
  }

  var s = 0.0, y = world.y + 1.2, stretch = 0, sinceRest = 0;
  var (px, pz) = curve(0, 0);
  out.add(CourseStep(StepKind.fija, px, y, pz, math.max(l.half, 1.3), 0));
  for (var i = 1; i <= l.steps; i++) {
    // Siempre los mismos gastos de azar por escalón, haya ayuda o no.
    final r = [for (var k = 0; k < 8; k++) random.nextDouble()];
    final help = stretch < ease.length ? ease[stretch] : 0, before = out.last;
    final last = i == l.steps, rest = !last && ++sinceRest == l.rest;
    final calm = before.kind != StepKind.movil && before.kind != StepKind.fragil;
    var kind = StepKind.fija;
    if (last) {
      kind = StepKind.meta;
    } else if (rest) {
      kind = StepKind.bandera;
    } else if (r[0] < world.bounce && calm && before.kind != StepKind.rebote) {
      kind = StepKind.rebote;
    } else if (calm && before.kind != StepKind.rebote && r[1] < l.moving) {
      kind = StepKind.movil;
    } else if (calm && r[1] < l.moving + l.crumble) {
      kind = StepKind.fragil;
    }
    // La segunda ayuda pone otra bandera a mitad de tramo.
    if (help == 2 && kind == StepKind.fija && sinceRest == (l.rest / 2).ceil()) kind = StepKind.bandera;
    final wide = 1 + 0.25 * help;
    final half = switch (kind) {
      StepKind.meta => 2.1,
      StepKind.bandera => math.max(l.half, 1.3),
      StepKind.rebote => math.max(l.half * wide, 1.1),
      _ => l.half * wide,
    };
    var gap = l.gap * (0.8 + 0.4 * r[2]) * (1 - 0.22 * help) * far, rise = l.rise * (0.55 + 0.6 * r[3]) * far;
    if (before.kind == StepKind.rebote) {
      rise = 2.2 * (0.9 + 0.2 * r[3]) * far;
      gap = math.min(gap, 1.7);
    }
    final jitter = (r[4] - 0.5) * 1.6;
    var (x, z) = (px, pz);
    while (true) {
      s += 0.05;
      (x, z) = curve(s, jitter);
      if (gapBetween(px, pz, before.half, x, z, half) >= gap) break;
    }
    y += rise;
    var by = const Spot(0, 0, 0);
    if (kind == StepKind.movil) {
      final size = (1.1 + 0.7 * r[5]) * (1 - 0.3 * help) * far, d = math.sqrt((x - px) * (x - px) + (z - pz) * (z - pz));
      by = r[6] < 0.62 ? Spot(-(z - pz) / d * size, 0, (x - px) / d * size) : Spot(0, size * 0.55, 0);
      // Un vaivén de lado no puede acabar encima de otro escalón: entonces sube y baja.
      final over = out.take(out.length - 1).any((o) => y - o.y < 4.5 && gapBetween(o.x, o.z, o.half + o.by.x.abs(), x, z, half + by.x.abs()) < 0.5);
      if (over) by = Spot(0, size * 0.4, 0);
    }
    out.add(CourseStep(kind, x, y, z, half, stretch, by: by, period: 3.8 + 1.6 * r[7] + help * 0.6, phase: r[5] * tau));
    (px, pz) = (x, z);
    if (rest) {
      stretch++;
      sinceRest = 0;
    }
  }
  return out;
}
