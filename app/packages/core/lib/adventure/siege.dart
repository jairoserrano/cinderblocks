import 'dart:math' as math;

import '../events.dart';
import '../geom.dart';
import '../story/story.dart';
import '../world/box_index.dart';
import 'battle.dart';
import 'flyer.dart';
import 'worlds.dart' show angleOf;

/// La defensa del pueblo, paso a paso.
enum SiegeStep {
  /// Aún no hace falta.
  paz,

  /// Levantar los siete tramos.
  muralla,

  /// Llamar a los vecinos.
  refugio,

  /// Todo listo: falta tocar la campana.
  campana,
  batalla,

  /// Ganada: Stella y Alba están en la plaza.
  princesa,

  /// Se llevaron a Stella.
  rescate,
}

/// Un tramo de muralla con su torre. Se levanta en tres veces.
class Rampart {
  Rampart(this.at, this.name) {
    final s = math.sin(at.yaw), c = math.cos(at.yaw);
    _solids = BoxIndex([
      for (var u = -4.5; u < 5; u += 1) Solid(at.x + c * u - 0.75, at.y - 1, at.z - s * u - 0.75, at.x + c * u + 0.75, at.y + 3.6, at.z - s * u + 0.75),
      Solid(at.x - 1.5, at.y - 1, at.z - 1.5, at.x + 1.5, at.y + 4.8, at.z + 1.5),
    ]);
  }

  /// Centro de la torre; su frente mira a la plaza.
  final Spot at;

  /// Su color del arcoíris.
  final String name;
  late final BoxIndex _solids;
  static const layers = 3;
  int bricks = 0;

  /// Lo que ya se ve levantado, 0..1.
  double raised = 0;
  bool get done => bricks >= layers;

  /// Metros a lo largo del tramo y por delante de él.
  (double, double) local(double x, double z) {
    final dx = x - at.x, dz = z - at.z, s = math.sin(at.yaw), c = math.cos(at.yaw);
    return (dx * c - dz * s, dx * s + dz * c);
  }

  Spot ahead(double d) => Spot(at.x + math.sin(at.yaw) * d, at.y + 0.02, at.z + math.cos(at.yaw) * d, at.yaw + math.pi);
}

/// Muralla, refugio, campana y batalla. Sin nada visual.
class Siege {
  Siege(this.events, this.people, this.groundY)
    : walls = [
        for (final (i, d) in _angles.indexed)
          if (d * math.pi / 180 case final a) Rampart(_at(math.sin(a) * radius, math.cos(a) * radius, groundY), _colors[i]),
      ];

  final EventBus events;
  final List<NpcState> people;
  final double Function(double x, double z) groundY;
  final List<Rampart> walls;

  /// Los tramos esquivan caminos y portales. El hueco en la vegetación está en src/world/layout.ts.
  static const _angles = [72, 131, 156, 213, 239, 301, 327], radius = 24.0;
  static const _colors = ['roja', 'naranja', 'amarilla', 'verde', 'celeste', 'azul', 'violeta'];
  static Spot _at(double x, double z, double Function(double x, double z) ground) => Spot(x, ground(x, z), z, angleOf(-x, -z));

  /// El refugio, su puerta y el sitio desde donde se toca la campana.
  late final shelter = _at(-7.5, -16.5, groundY);
  late final door = _by(0, 3.2), bell = _by(3.9, 3.0);

  /// Donde se pelea: en la explanada, delante de la fuente.
  static const arena = Spot(0, 0, -9.5);

  /// Donde Pixel dejó su patito.
  static const toy = Spot(3.6, 0, 5.4);

  Spot _by(double side, double ahead) {
    final s = math.sin(shelter.yaw), c = math.cos(shelter.yaw);
    return Spot(shelter.x + s * ahead + c * side, shelter.y + 0.02, shelter.z + c * ahead - s * side, shelter.yaw + math.pi);
  }

  late final BoxIndex _house = BoxIndex([
    for (final u in const [-2.3, -0.8, 0.8, 2.3])
      for (final v in const [-3.0, -1.6, -0.2, 1.0])
        if (_by(u, v) case final p) Solid(p.x - 0.85, p.y - 1, p.z - 0.85, p.x + 0.85, p.y + 2.9, p.z + 0.85),
    for (final u in const [3.15, 4.65])
      if (_by(u, 1.6) case final p) Solid(p.x - 0.2, p.y - 1, p.z - 0.2, p.x + 0.2, p.y + 2.6, p.z + 0.2),
  ]);

  SiegeStep step = SiegeStep.paz;

  /// 0..1: lo que ha salido el refugio, la cúpula encendida y la puerta abierta.
  double sheltered = 0, dome = 0, gate = 1;

  /// Impulso de la campana, que se va apagando.
  double ring = 0;
  Battle? battle;

  int get built => walls.where((w) => w.done).length;
  NpcState get pixel => people.firstWhere((n) => n.npc.id == 'pixel');
  Iterable<NpcState> get outside => people.where((n) => n.mode == NpcMode.libre);

  void update(double dt) {
    for (var i = 0; i < walls.length; i++) {
      final w = walls[i], want = w.bricks / Rampart.layers;
      if (w.raised != want) w.raised = (want - w.raised).abs() < 0.002 ? want : damp(w.raised, want, 7, dt);
    }
    sheltered = _toward(sheltered, step.index >= SiegeStep.refugio.index ? 1 : 0, dt / 1.6);
    dome = _toward(dome, step.index >= SiegeStep.batalla.index ? 1 : 0, dt / 2.6);
    final open = step != SiegeStep.batalla || battle?.round == Round.escolta;
    gate = _toward(gate, open ? 1 : 0, dt / 0.8);
    if (ring > 0) ring = math.max(0, ring - dt / 3.5);
  }

  static double _toward(double v, double to, double step) => v < to ? math.min(to, v + step) : math.max(to, v - step);

  /// El tramo sin terminar que hay delante, o null.
  Rampart? wallAt(Pos p) {
    if (step != SiegeStep.muralla) return null;
    for (var i = 0; i < walls.length; i++) {
      final w = walls[i];
      if (w.done || (w.at.x - p.x).abs() > 8 || (w.at.z - p.z).abs() > 8) continue;
      final (u, v) = w.local(p.x, p.z);
      if (u.abs() < 5.4 && v.abs() < 4.6 && (p.y - w.at.y).abs() < 2) return w;
    }
    return null;
  }

  /// Una hilada más. Con ayuda, dos de golpe.
  void raise(Rampart w, {bool helped = false}) {
    if (w.done) return;
    w.bricks = math.min(Rampart.layers, w.bricks + (helped ? 2 : 1));
    events
      ..emit(const Moment(Cue.place))
      ..emit(Sparkle(Spot(w.at.x, w.at.y + 1.2 + w.bricks, w.at.z), w.done ? 36 : 14, w.done ? 5 : 3));
    if (!w.done) return;
    events.emit(const Moment(Cue.checkpoint));
    final left = walls.length - built;
    events.emit(Notice(left == 0 ? '¡La Muralla Arcoíris está completa!' : '¡Torre ${w.name} lista! ${left == 1 ? 'Falta 1' : 'Faltan $left'}.'));
    if (left == 0) step = SiegeStep.refugio;
  }

  /// A un vecino hay que llamarlo al refugio y no charlar con él.
  bool wants(NpcState n) => step == SiegeStep.refugio && n.mode == NpcMode.libre;

  void call(NpcState n) {
    n
      ..mode = NpcMode.corre
      ..post = door;
    if (outside.isEmpty) step = SiegeStep.campana;
  }

  /// Suena la campana y empieza la batalla (la escena la cuenta la aventura).
  void toll(Flyer boss, {bool shielded = true}) {
    step = SiegeStep.batalla;
    ring = 1;
    for (final n in people) {
      n.mode = NpcMode.dentro;
    }
    battle = Battle(events, Foe.of(BossId.tizon), boss, at: arena, shielded: shielded, ward: pixel, toy: toy, door: door, groundY: groundY);
  }

  /// Se fue en mitad de la batalla: habrá que tocar la campana otra vez.
  void retreat() {
    battle = null;
    step = SiegeStep.campana;
    pixel.mode = NpcMode.dentro;
  }

  void win() {
    battle = null;
    step = SiegeStep.princesa;
    release();
  }

  /// Todos vuelven a su vida.
  void release() {
    for (final n in people) {
      n.mode = NpcMode.libre;
    }
  }

  // ---------------------------------------------------------------- choques

  static bool _around(Spot at, double x0, double z0, double x1, double z1, double r) => x0 < at.x + r && x1 > at.x - r && z0 < at.z + r && z1 > at.z - r;

  void collect(Box region, List<Solid> out) {
    if (step == SiegeStep.paz) return;
    for (var i = 0; i < walls.length; i++) {
      final w = walls[i];
      if (w.bricks > 0 && _around(w.at, region.x0, region.z0, region.x1, region.z1, 6)) w._solids.collect(region, out);
    }
    if (sheltered > 0 && _around(shelter, region.x0, region.z0, region.x1, region.z1, 7)) _house.collect(region, out);
  }

  void raycast(Ray ray, RayHit hit) {
    if (step == SiegeStep.paz) return;
    for (var i = 0; i < walls.length; i++) {
      final w = walls[i];
      if (w.bricks > 0 && _around(w.at, ray.ox, ray.oz, ray.ox, ray.oz, 20)) w._solids.raycast(ray, hit);
    }
    if (sheltered > 0 && _around(shelter, ray.ox, ray.oz, ray.ox, ray.oz, 20)) _house.raycast(ray, hit);
  }

  // ---------------------------------------------------------------- guardado

  Object serialize() => {
    'step': (step == SiegeStep.batalla ? SiegeStep.campana : step).name,
    'walls': [for (final w in walls) w.bricks],
    'safe': [
      for (final n in people)
        if (n.mode != NpcMode.libre) n.npc.id,
    ],
  };

  void load(Object? data) {
    if (data is! Map) return;
    step = SiegeStep.values.asNameMap()[data['step']] ?? SiegeStep.paz;
    if (step == SiegeStep.batalla) step = SiegeStep.campana;
    final bricks = data['walls'], safe = data['safe'], ready = step.index > SiegeStep.muralla.index;
    for (final (i, w) in walls.indexed) {
      final n = bricks is List && i < bricks.length ? bricks[i] : 0;
      w.bricks = ready ? Rampart.layers : (n is int ? n.clamp(0, Rampart.layers) : 0);
      w.raised = w.bricks / Rampart.layers;
    }
    if (step == SiegeStep.muralla && built == walls.length) step = SiegeStep.refugio;
    sheltered = ready ? 1 : 0;
    dome = step.index >= SiegeStep.princesa.index ? 1 : 0;
    for (final n in people) {
      final inside = step == SiegeStep.campana || step == SiegeStep.refugio && safe is List && safe.contains(n.npc.id);
      n.mode = inside ? NpcMode.dentro : NpcMode.libre;
    }
    if (step == SiegeStep.refugio && outside.isEmpty) step = SiegeStep.campana;
  }
}
