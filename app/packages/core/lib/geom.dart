import 'dart:math' as math;

/// Caja alineada a los ejes. Mutable a propósito: en el bucle de juego se reutiliza en vez de crear objetos.
class Box {
  Box([this.x0 = 0, this.y0 = 0, this.z0 = 0, this.x1 = 0, this.y1 = 0, this.z1 = 0]);
  double x0, y0, z0, x1, y1, z1;

  void set(double x0, double y0, double z0, double x1, double y1, double z1) {
    this.x0 = x0;
    this.y0 = y0;
    this.z0 = z0;
    this.x1 = x1;
    this.y1 = y1;
    this.z1 = z1;
  }

  void setFrom(Box o) => set(o.x0, o.y0, o.z0, o.x1, o.y1, o.z1);

  /// Se tocan con un solape mayor que [eps] en los tres ejes.
  bool overlaps(Box o, [double eps = 0]) => x0 < o.x1 - eps && x1 > o.x0 + eps && y0 < o.y1 - eps && y1 > o.y0 + eps && z0 < o.z1 - eps && z1 > o.z0 + eps;

  bool overlapsXZ(Box o, [double eps = 0]) => x0 < o.x1 - eps && x1 > o.x0 + eps && z0 < o.z1 - eps && z1 > o.z0 + eps;
}

/// Punto mutable. Para un jugador o un vecino son sus pies.
class Pos {
  Pos([this.x = 0, this.y = 0, this.z = 0]);
  double x, y, z;

  void set(double x, double y, double z) {
    this.x = x;
    this.y = y;
    this.z = z;
  }
}

/// Volumen con el que se choca. Las plataformas móviles mueven la caja y dejan en [dx], [dy], [dz] lo avanzado en el frame.
class Solid extends Box {
  Solid([super.x0, super.y0, super.z0, super.x1, super.y1, super.z1, this.bounce = 0]);

  /// Velocidad vertical al pisarlo; 0 = suelo normal.
  double bounce;
  double dx = 0, dy = 0, dz = 0;

  /// Agarre al caminar: 1 = normal, cerca de 0 = hielo.
  double grip = 1;
}

/// Rayo reutilizable. La dirección debe venir normalizada.
class Ray {
  double ox = 0, oy = 0, oz = 0, dx = 0, dy = 0, dz = 1;

  void set(double ox, double oy, double oz, double dx, double dy, double dz) {
    this.ox = ox;
    this.oy = oy;
    this.oz = oz;
    this.dx = dx;
    this.dy = dy;
    this.dz = dz;
  }

  double x(double t) => ox + dx * t;
  double y(double t) => oy + dy * t;
  double z(double t) => oz + dz * t;
}

/// Impacto más cercano hasta ahora. Se inicia con [reset] y cada obstáculo lo mejora si da antes.
class RayHit {
  double distance = double.infinity;
  int nx = 0, ny = 0, nz = 0;

  /// Qué se tocó: null = mundo fijo; [BlockPos], uid de mueble (int)…
  Object? target;
  bool found = false;

  /// false = el agua no lo para (cámara y sombras); al construir sí se apunta a ella.
  bool liquids = true;

  void reset(double max) {
    distance = max;
    nx = ny = nz = 0;
    target = null;
    found = false;
  }

  /// Prueba una caja y se queda con ella si está más cerca. Ignora las que contienen el origen del rayo.
  bool box(Ray r, Box b, [Object? target]) {
    var t0 = 0.0, t1 = distance;
    var axis = -1;
    for (var k = 0; k < 3; k++) {
      final o = k == 0
              ? r.ox
              : k == 1
              ? r.oy
              : r.oz,
          d = k == 0
              ? r.dx
              : k == 1
              ? r.dy
              : r.dz;
      final a = k == 0
              ? b.x0
              : k == 1
              ? b.y0
              : b.z0,
          c = k == 0
              ? b.x1
              : k == 1
              ? b.y1
              : b.z1;
      if (d.abs() < 1e-9) {
        if (o <= a || o >= c) return false;
        continue;
      }
      final p = (a - o) / d, q = (c - o) / d, lo = math.min(p, q), hi = math.max(p, q);
      if (lo > t0) {
        t0 = lo;
        axis = k;
      }
      if (hi < t1) t1 = hi;
      if (t0 >= t1) return false;
    }
    if (axis < 0) return false;
    accept(t0, axis == 0 ? (r.dx > 0 ? -1 : 1) : 0, axis == 1 ? (r.dy > 0 ? -1 : 1) : 0, axis == 2 ? (r.dz > 0 ? -1 : 1) : 0, target);
    return true;
  }

  void accept(double distance, int nx, int ny, int nz, [Object? target]) {
    this.distance = distance;
    this.nx = nx;
    this.ny = ny;
    this.nz = nz;
    this.target = target;
    found = true;
  }
}

/// Todo lo que ocupa sitio (isla, bloques, muebles, vecinos). Física, cámara y construcción solo conocen esta interfaz,
/// así que añadir un tipo nuevo de obstáculo no obliga a tocarlas.
abstract interface class Obstacle {
  /// Añade a [out] los volúmenes que tocan [region]. No crea objetos: son válidos hasta la siguiente llamada.
  void collect(Box region, List<Solid> out);

  /// Mejora [hit] si el rayo da antes en este obstáculo.
  void raycast(Ray ray, RayHit hit);
}

/// Sitios donde se nada.
abstract interface class Water {
  /// Altura de la superficie si el punto está dentro del agua; NaN si no.
  double surfaceAt(double x, double y, double z);
}

/// Celda de la cuadrícula de construcción (1 m).
class BlockPos {
  const BlockPos(this.x, this.y, this.z);
  final int x, y, z;
  @override
  bool operator ==(Object other) => other is BlockPos && other.x == x && other.y == y && other.z == z;
  @override
  int get hashCode => Object.hash(x, y, z);
  @override
  String toString() => '($x, $y, $z)';
}

/// Un punto (pies) y hacia dónde mira. yaw 0 = +Z.
class Spot {
  const Spot(this.x, this.y, this.z, [this.yaw = 0]);
  final double x, y, z, yaw;
  double flatDistance(double px, double pz) => math.sqrt((x - px) * (x - px) + (z - pz) * (z - pz));
}

const tau = math.pi * 2;

/// Acercamiento exponencial independiente de los fps.
double damp(double from, double to, double rate, double dt) => to + (from - to) * math.exp(-rate * dt);
double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);
double lerp(double a, double b, double t) => a + (b - a) * t;

/// Diferencia de ángulos por el camino corto, en (−π, π].
double angleDelta(double from, double to) => math.atan2(math.sin(to - from), math.cos(to - from));

/// Cuarto de vuelta más cercano, 0..3.
int quarterTurn(double angle) => ((angle / (math.pi / 2)).round() % 4 + 4) % 4;

/// Varios obstáculos tratados como uno.
class ObstacleSet implements Obstacle {
  ObstacleSet(this.parts);
  final List<Obstacle> parts;

  @override
  void collect(Box region, List<Solid> out) {
    for (var i = 0; i < parts.length; i++) {
      parts[i].collect(region, out);
    }
  }

  @override
  void raycast(Ray ray, RayHit hit) {
    for (var i = 0; i < parts.length; i++) {
      parts[i].raycast(ray, hit);
    }
  }
}
