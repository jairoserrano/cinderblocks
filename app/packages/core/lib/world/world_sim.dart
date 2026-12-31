import 'dart:math' as math;

import '../catalog/lot.dart';
import '../events.dart';
import '../geom.dart';
import 'box_index.dart';
import 'island.dart';

/// La isla en marcha: plataformas móviles, estrellas, banderas y zonas. Sin nada visual; la vista lee su estado.
class WorldSim implements Obstacle {
  WorldSim(this.island, this.events)
    : _fixed = BoxIndex([...island.boxes, ...island.stairs]),
      _respawn = island.spawn,
      _objects = BoxIndex(island.boxes.sublist(island.terrainBoxes)),
      takenAt = List.filled(island.stars.length, -1);
  final Island island;
  final EventBus events;
  final BoxIndex _fixed, _objects;

  /// Segundos de simulación; la vista lo usa para animar en fase con las colisiones.
  double time = 0;

  /// Momento en que se recogió cada estrella; -1 = pendiente.
  final List<double> takenAt;
  int collected = 0;

  /// Última bandera tocada, o -1.
  int checkpoint = -1;
  Spot _respawn;
  int _zone = -1, _candidate = -1;

  /// Zona en cuya entrada se reaparece, o -1.
  int _home = -1;
  double _held = 0;
  final _cell = Box();
  final _touching = <Solid>[];

  /// [player] = pies; null en el creador y la introducción. Emite StarTaken, CheckpointReached y ZoneEntered.
  void update(double dt, Pos? player) {
    time += dt;
    for (var i = 0; i < island.movers.length; i++) {
      final m = island.movers[i], s = m.solid, phase = math.sin(time * tau / m.period), d = phase - m.phase;
      m.phase = phase;
      s.dx = m.by.x * d;
      s.dy = m.by.y * d;
      s.dz = m.by.z * d;
      s.set(s.x0 + s.dx, s.y0 + s.dy, s.z0 + s.dz, s.x1 + s.dx, s.y1 + s.dy, s.z1 + s.dz);
    }
    if (player == null) return;
    _trackStars(player);
    _trackCheckpoints(player);
    _trackZone(player, dt);
  }

  void _trackStars(Pos p) {
    for (var i = 0; i < takenAt.length; i++) {
      if (takenAt[i] >= 0) continue;
      final s = island.stars[i], dx = s.x - p.x, dz = s.z - p.z;
      // Medio metro de margen vertical: el cuerpo es más alto que ancho.
      final dy = math.max(0, (s.y - p.y - 0.9).abs() - 0.5);
      if (dx * dx + dy * dy + dz * dz > 1.21) continue;
      takenAt[i] = time;
      events.emit(StarTaken(i, ++collected, starsTotal));
    }
  }

  void _trackCheckpoints(Pos p) {
    for (var i = checkpoint + 1; i < island.checkpoints.length; i++) {
      final c = island.checkpoints[i], w = c.width / 2 + 0.3;
      if ((p.x - c.x).abs() > w || (p.z - c.z).abs() > w || p.y < c.y - 0.1 || p.y > c.y + 1.2) continue;
      checkpoint = i;
      _respawn = c.respawn;
      events.emit(CheckpointReached(i, c.label));
    }
  }

  void _trackZone(Pos p, double dt) {
    final z = island.zoneAt(p.x, p.y, p.z);
    _held = z == _candidate ? _held + dt : 0;
    _candidate = z;
    // Un instante de margen para que el borde entre dos zonas no avise sin parar.
    if (z < 0 || z == _zone || _held < 0.3) return;
    _zone = z;
    // Fuera de la torre se reaparece en la entrada de la zona; en la torre mandan las banderas.
    if (z != 0 || checkpoint < 0) _respawn = island.zones[_home = z].at;
    if (z != 0) checkpoint = -1;
    events.emit(ZoneEntered(island.zones[z].id, island.zones[z].label));
  }

  /// Último punto de control.
  Spot get respawn => _respawn;

  /// Dónde continuar la próxima vez: la última bandera de la torre o, fuera de ella, la última zona. null = desde el principio.
  Object? get place => checkpoint >= 0 ? {'checkpoint': checkpoint} : (_home < 0 ? null : {'zone': island.zones[_home].id});

  void restorePlace(Object? json) {
    if (json is! Map) return;
    final c = json['checkpoint'], z = island.zones.indexWhere((zone) => zone.id == json['zone']);
    if (c is int && c >= 0 && c < island.checkpoints.length) {
      checkpoint = c;
      _respawn = island.checkpoints[c].respawn;
    } else if (z >= 0) {
      _respawn = island.zones[_home = z].at;
    }
  }

  int get starsTotal => takenAt.length;
  List<int> get starsTaken => [
    for (var i = 0; i < takenAt.length; i++)
      if (takenAt[i] >= 0) i,
  ];

  void restoreStars(Iterable<int> ids) {
    for (final i in ids) {
      if (i < 0 || i >= takenAt.length || takenAt[i] >= 0) continue;
      takenAt[i] = 0;
      collected++;
    }
  }

  /// Estrella pendiente más cercana.
  Spot? nearestStar(double x, double z) {
    Spot? best;
    var d = double.infinity;
    for (var i = 0; i < takenAt.length; i++) {
      if (takenAt[i] >= 0) continue;
      final q = island.stars[i].flatDistance(x, z);
      if (q >= d) continue;
      d = q;
      best = island.stars[i];
    }
    return best;
  }

  /// null si se puede construir en esa celda; si no, un motivo breve. Solo mira el mundo fijo.
  String? canBuild(int x, int y, int z) {
    if (Lot.contains(x, z)) return y >= Lot.y ? null : 'Ahí abajo ya hay suelo.';
    for (var i = 0; i < island.keeps.length; i++) {
      if (island.keeps[i].touches(x, y, z)) return island.keeps[i].why;
    }
    var ground = double.infinity;
    for (var i = 0; i < 4; i++) {
      final g = island.groundY(x + (i.isEven ? 0.02 : 0.98), z + (i < 2 ? 0.02 : 0.98));
      if (g <= island.floor) return 'Sobre el mar no se puede construir.';
      ground = math.min(ground, g);
    }
    if (y + 1 <= ground + 0.1) return 'Ahí abajo ya hay suelo.';
    for (var i = 0; i < takenAt.length; i++) {
      final s = island.stars[i];
      if (takenAt[i] < 0 && (s.x - x - 0.5).abs() < 1.8 && (s.z - z - 0.5).abs() < 1.8 && s.y - y < 3 && s.y - y > -2) return 'Hay una estrella muy cerca.';
    }
    _cell.set(x + 0.05, y + 0.05, z + 0.05, x + 0.95, y + 0.95, z + 0.95);
    _touching.clear();
    _objects.collect(_cell, _touching);
    return _touching.isEmpty ? null : 'Ahí ya hay algo.';
  }

  @override
  void collect(Box region, List<Solid> out) {
    _fixed.collect(region, out);
    for (var i = 0; i < island.movers.length; i++) {
      final s = island.movers[i].solid;
      if (s.overlaps(region)) out.add(s);
    }
  }

  @override
  void raycast(Ray ray, RayHit hit) {
    _fixed.raycast(ray, hit);
    for (var i = 0; i < island.movers.length; i++) {
      hit.box(ray, island.movers[i].solid);
    }
  }
}
