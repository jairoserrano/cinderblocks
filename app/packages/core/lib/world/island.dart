import 'dart:math' as math;
import 'dart:typed_data';

import '../geom.dart';

/// Plataforma en vaivén: su caja se mueve ±[by] con ese periodo.
class Mover {
  Mover(this.solid, this.item, this.by, this.period);
  final Solid solid;
  final PropItem item;
  final Spot by;
  final double period;

  /// Fase actual, −1..1. La vista la usa para dibujarla donde está.
  double phase = 0;
}

/// Copia de un modelo de props.glb.
class PropItem {
  const PropItem(this.x, this.y, this.z, this.yaw, this.scale, [this.tint]);
  final double x, y, z, yaw, scale;
  final String? tint;
}

class Checkpoint {
  const Checkpoint({required this.label, required this.x, required this.y, required this.z, required this.width, required this.respawn, required this.flag});
  final String label;
  final double x, y, z, width;
  final Spot respawn, flag;
}

class Zone {
  const Zone(this.id, this.label, this.at);
  final String id, label;
  final Spot at;
}

class Cloud {
  const Cloud(this.model, this.x, this.y, this.z, this.scale, this.speed, this.yaw);
  final int model;
  final double x, y, z, scale, speed, yaw;
}

/// Sitio reservado: caja, o cilindro si [radius] > 0.
class Keep {
  const Keep(this.box, this.radius, this.why);
  final Box box;
  final double radius;
  final String why;

  bool touches(int x, int y, int z) {
    if (x + 1 <= box.x0 || x >= box.x1 || z + 1 <= box.z0 || z >= box.z1 || y + 1 <= box.y0 || y >= box.y1) return false;
    if (radius == 0) return true;
    final cx = (box.x0 + box.x1) / 2, cz = (box.z0 + box.z1) / 2;
    final dx = math.max(x - cx, math.max(0, cx - x - 1)), dz = math.max(z - cz, math.max(0, cz - z - 1));
    return dx * dx + dz * dz < radius * radius;
  }
}

typedef _Json = Map<String, Object?>;

Spot _spot(Object? v) {
  final a = v as List;
  return Spot(_n(a[0]), _n(a[1]), _n(a[2]), a.length > 3 ? _n(a[3]) : 0);
}

double _n(Object? v) => (v as num).toDouble();
Solid _solid(Object? v) {
  final a = v as List;
  return Solid(_n(a[0]), _n(a[1]), _n(a[2]), _n(a[3]), _n(a[4]), _n(a[5]), a.length > 6 ? _n(a[6]) : 0);
}

PropItem _item(Object? v, [String? tint]) {
  final a = v as List;
  return PropItem(_n(a[0]), _n(a[1]), _n(a[2]), _n(a[3]), _n(a[4]), tint ?? (a.length > 5 ? a[5] as String : null));
}

List<T> _list<T>(Object? v, T Function(Object? e) make) => [for (final e in v as List) make(e)];

/// La isla como datos (assets/world/island.json, generado por tools/content). Cambiar de mundo es cambiar de archivo.
class Island {
  Island.fromJson(Map<String, Object?> json)
    : spawn = _spot(json['spawn']),
      showcase = _spot(json['showcase']),
      killY = _n(json['killY']),
      water = _n(json['water']),
      boxes = _list(json['boxes'], _solid),
      terrainBoxes = json['terrainBoxes'] as int,
      stairs = _list(json['stairs'], _solid),
      stars = _list(json['stars'], _spot),
      zones = _list(json['zones'], (z) => Zone((z as _Json)['id'] as String, z['label'] as String, _spot(z['at']))),
      keeps = _list(json['keep'], (k) => Keep(_solid((k as _Json)['box']), _n(k['r']), k['why'] as String)),
      props = (json['props'] as _Json).map((k, v) => MapEntry(k, _list(v, _item))),
      movers = _list(json['movers'], (m) => Mover(_solid((m as _Json)['box']), _item(m['item'], m['tint'] as String?), _spot(m['by']), _n(m['period']))),
      clouds = _list(json['clouds'], (c) {
        final a = c as List;
        return Cloud(a[0] as int, _n(a[1]), _n(a[2]), _n(a[3]), _n(a[4]), _n(a[5]), _n(a[6]));
      }),
      checkpoints = _list(
        json['checkpoints'],
        (c) => Checkpoint(
          label: (c as _Json)['label'] as String,
          x: _n(c['x']),
          y: _n(c['y']),
          z: _n(c['z']),
          width: _n(c['w']),
          respawn: _spot(c['respawn']),
          flag: _spot(c['flag']),
        ),
      ) {
    final g = json['grid'] as _Json;
    _x0 = _n(g['x0']);
    _z0 = _n(g['z0']);
    _nx = g['nx'] as int;
    _nz = g['nz'] as int;
    _cell = _n(g['cell']);
    _step = _n(g['step']);
    floor = _n(g['floor']);
    _levels = g['levels'] as String;
    _zones = g['zones'] as String;
    final t = json['tower'] as _Json;
    _tower = Box(_n(t['minX']), 0, _n(t['minZ']));
    _towerX = _n(t['x']);
    _towerZ = _n(t['z']);
    _towerR = _n(t['r']);
  }

  final Spot spawn;

  /// Dónde posa el personaje en el creador.
  final Spot showcase;
  final double killY, water;

  /// Todo lo fijo con lo que se choca: primero [terrainBoxes] cajas de terreno. Las escaleras van aparte.
  final List<Solid> boxes, stairs;
  final int terrainBoxes;
  final List<Mover> movers;
  final List<Spot> stars;
  final List<Checkpoint> checkpoints;
  final List<Zone> zones;
  final List<Keep> keeps;
  final Map<String, List<PropItem>> props;
  final List<Cloud> clouds;

  /// Altura que se da al mar.
  late final double floor;
  late final double _x0, _z0, _cell, _step, _towerX, _towerZ, _towerR;
  late final int _nx, _nz;
  late final String _levels, _zones;
  late final Box _tower;

  int _index(double x, double z) {
    final i = ((x - _x0) / _cell).floor(), j = ((z - _z0) / _cell).floor();
    return i < 0 || j < 0 || i >= _nx || j >= _nz ? -1 : j * _nx + i;
  }

  /// Altura del terreno bajo un punto; [floor] si es mar.
  double groundY(double x, double z) {
    final i = _index(x, z);
    if (i < 0) return floor;
    final c = _levels.codeUnitAt(i);
    return c == 32 ? floor : (c - 65) * _step;
  }

  /// Metros hasta el mar más cercano; 0 = sobre el mar.
  double shoreDistance(double x, double z) {
    final i = _index(x, z);
    return i < 0 ? 0 : _shore[i] * _cell;
  }

  /// En casillas: dos pasadas, una hacia abajo y otra hacia arriba.
  late final Float32List _shore = () {
    final d = Float32List(_nx * _nz);
    for (var i = 0; i < d.length; i++) {
      final c = _levels.codeUnitAt(i);
      d[i] = c == 32 || (c - 65) * _step < water + 0.2 ? 0 : 1e3;
    }
    void relax(int i, int j, int di, int dj, double cost) {
      final a = i + di, b = j + dj, n = j * _nx + i;
      d[n] = math.min(d[n], a < 0 || b < 0 || a >= _nx || b >= _nz ? cost : d[b * _nx + a] + cost);
    }

    for (var j = 0; j < _nz; j++) {
      for (var i = 0; i < _nx; i++) {
        relax(i, j, -1, 0, 1);
        relax(i, j, 0, -1, 1);
        relax(i, j, -1, -1, 1.414);
        relax(i, j, 1, -1, 1.414);
      }
    }
    for (var j = _nz - 1; j >= 0; j--) {
      for (var i = _nx - 1; i >= 0; i--) {
        relax(i, j, 1, 0, 1);
        relax(i, j, 0, 1, 1);
        relax(i, j, 1, 1, 1.414);
        relax(i, j, -1, 1, 1.414);
      }
    }
    return d;
  }();

  /// Zona en la que se está, o -1. La 0 es la torre e incluye el aire alrededor de las plataformas.
  int zoneAt(double x, double y, double z) {
    if (y <= water) return -1;
    final dx = x - _towerX, dz = z - _towerZ;
    if (y > -0.8 && x > _tower.x0 && z > _tower.z0 && dx * dx + dz * dz < _towerR * _towerR) return 0;
    final i = _index(x, z);
    if (i < 0) return -1;
    final c = _zones.codeUnitAt(i);
    if (c == 32) return -1;
    final zone = c - 48;
    return zones[zone].id == 'parcela' || y < groundY(x, z) + 3 ? zone : -1;
  }
}
