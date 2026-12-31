import 'dart:math' as math;

import '../geom.dart';
import 'course.dart';
import 'worlds.dart';

enum RunState { listo, corriendo, terminado }

/// Lo que acaba de pasar en un reto.
enum RunEvent { nada, empieza, bandera, cae, llega }

/// Un reto en marcha: sus escalones, los que se mueven y caen, las banderas y las caídas.
class ChallengeRun implements Obstacle {
  ChallengeRun(this.world, this.def, this.number) {
    choose(Difficulty.facil);
  }

  final WorldDef world;
  final ChallengeDef def;
  final int number;

  Difficulty difficulty = Difficulty.facil;
  RunState state = RunState.listo;
  List<CourseStep> steps = const [];

  /// Segundos desde que se pisó cada escalón frágil; -1 = entero.
  List<double> cracked = const [];

  /// Veces superado con cada dificultad.
  final wins = [0, 0, 0];

  /// Cambia cada vez que cambian los escalones: la vista los vuelve a dibujar.
  int version = 0;

  /// Última bandera pisada (o el principio) y último escalón pisado.
  int flag = 0, last = 0;
  double time = 0, _floor = 0;
  int _falls = 0;
  List<int> _ease = [];

  static const _hold = 0.95, _gone = 2.6;
  bool get won => wins.any((w) => w > 0);

  /// Caídas en el tramo actual.
  int get falls => _falls;

  /// Cuánto aguanta un escalón frágil.
  double holdOf(CourseStep s) => _hold + (s.stretch < _ease.length ? _ease[s.stretch] * 0.35 : 0);

  int get _seed => world.seed * 1000 + number * 97 + (wins[0] + wins[1] + wins[2]) * 13;

  /// Prepara un recorrido nuevo con esa dificultad.
  void choose(Difficulty d) {
    difficulty = d;
    _ease = List.filled(6, 0);
    _falls = flag = last = 0;
    state = RunState.listo;
    _build();
  }

  void _build() {
    steps = buildCourse(world, def, difficulty, _seed, ease: _ease);
    cracked = List.filled(steps.length, -1);
    version++;
    _measure();
    _move();
  }

  /// Por debajo de esta altura ya no hay salvación: no hace falta esperar a llegar al agua.
  void _measure() {
    var low = double.infinity;
    for (var i = flag; i < steps.length && steps[i].stretch <= steps[flag].stretch + 1; i++) {
      low = math.min(low, steps[i].y);
    }
    _floor = low - 3.2;
  }

  void _move() {
    for (var i = 0; i < steps.length; i++) {
      final s = steps[i], b = s.solid;
      final broken = cracked[i] > holdOf(s);
      if (s.kind != StepKind.movil && !broken && b.y1 == s.y) {
        b.dx = b.dy = b.dz = 0;
        continue;
      }
      final k = s.swing(time), x = s.x + s.by.x * k, y = broken ? -999.0 : s.y + s.by.y * k, z = s.z + s.by.z * k, h = s.half;
      final jump = broken || b.y1 < -100;
      b.dx = jump ? 0 : x - h - b.x0;
      b.dy = jump ? 0 : y - b.y1;
      b.dz = jump ? 0 : z - h - b.z0;
      b.set(x - h, y - CourseStep.thick, z - h, x + h, y, z + h);
    }
  }

  /// Escalón bajo los pies, o -1.
  int stepUnder(Pos p) {
    for (var i = 0; i < steps.length; i++) {
      final b = steps[i].solid;
      if ((p.y - b.y1).abs() < 0.12 && p.x > b.x0 - 0.4 && p.x < b.x1 + 0.4 && p.z > b.z0 - 0.4 && p.z < b.z1 + 0.4) return i;
    }
    return -1;
  }

  /// Avanza plataformas y, si [player] no es null, mira por dónde va.
  RunEvent update(double dt, Pos? player, {bool grounded = false}) {
    time += dt;
    for (var i = 0; i < steps.length; i++) {
      if (cracked[i] < 0) continue;
      cracked[i] += dt;
      if (cracked[i] > holdOf(steps[i]) + _gone) cracked[i] = -1;
    }
    _move();
    if (player == null) return RunEvent.nada;
    final on = stepUnder(player), running = state == RunState.corriendo;
    if (on >= 0) {
      if (steps[on].kind == StepKind.fragil && cracked[on] < 0) cracked[on] = 0;
      last = on;
      if (state == RunState.listo) {
        state = RunState.corriendo;
        flag = 0;
        _falls = 0;
        _measure();
        return RunEvent.empieza;
      }
      if (!running) return RunEvent.nada;
      if (steps[on].kind == StepKind.meta) {
        state = RunState.terminado;
        return RunEvent.llega;
      }
      if (steps[on].kind == StepKind.bandera && on > flag) {
        flag = on;
        _falls = 0;
        _measure();
        return RunEvent.bandera;
      }
      return RunEvent.nada;
    }
    if (running && player.y < _floor) return RunEvent.cae;
    return RunEvent.nada;
  }

  /// Apunta una caída y, si van muchas, ayuda sin decirlo. Devuelve dónde reaparecer.
  Spot fall() {
    _falls++;
    final stretch = steps[flag].kind == StepKind.bandera || flag == 0 ? _nextStretch : steps[flag].stretch;
    if (_falls == 3 || _falls == 6) {
      _ease[stretch] = _falls ~/ 3;
      _build();
    }
    return spot(flag);
  }

  int get _nextStretch => flag + 1 < steps.length ? steps[flag + 1].stretch : steps[flag].stretch;

  /// De pie en un escalón, mirando al siguiente.
  Spot spot(int i) {
    final s = steps[i], b = s.solid, n = steps[math.min(i + 1, steps.length - 1)];
    final y = b.y1 < -100 ? s.y : b.y1;
    return Spot((b.x0 + b.x1) / 2, y + 0.02, (b.z0 + b.z1) / 2, angleOf(n.x - s.x, n.z - s.z));
  }

  /// Se fue del reto: la próxima vez se empieza desde abajo.
  void leave() {
    if (state == RunState.terminado) return choose(difficulty);
    state = RunState.listo;
    flag = last = _falls = 0;
  }

  @override
  void collect(Box region, List<Solid> out) {
    for (var i = 0; i < steps.length; i++) {
      if (steps[i].solid.overlaps(region)) out.add(steps[i].solid);
    }
  }

  @override
  void raycast(Ray ray, RayHit hit) {
    for (var i = 0; i < steps.length; i++) {
      hit.box(ray, steps[i].solid);
    }
  }
}
