import 'dart:math' as math;

import '../geom.dart';
import '../market/market.dart';
import '../world/box_index.dart';
import '../world/island.dart';
import 'challenge.dart';
import 'ground.dart';
import 'kittens.dart';
import 'relief.dart';
import 'worlds.dart';

/// Una chispa de color por el mundo. Con [needs], solo se consigue acompañada de ese gatito.
class Spark {
  Spark(this.x, this.y, this.z, [this.needs]);
  final double x, y, z;
  final KittenId? needs;
  bool taken = false;

  /// Momento en que se recogió, para animarla.
  double at = -1;

  /// Encendida (farol), crecida (brote) o a la vista (escondida).
  bool awake = false;
}

/// Un mundo en la partida: suelo, objetos, retos, chispas y escondites, todo calculado a partir de su definición.
class Land {
  /// El portal de vuelta mira al pueblo desde la costa.
  Land(this.def) : _port = def.at(angleOf(-def.x, -def.z), def.radius - 4.5, 1) {
    final gatesAt = [for (final c in def.challenges) def.at(c.angle, def.radius - 5, 1)];
    ground = Ground(def, [
      Spot(_port.x, _port.y, _port.z, 6.5),
      if (def.site case final s? when s.level)
        if (def.at(s.angle, s.distance, 1.5) case final p) Spot(p.x, p.y, p.z, s.radius),
      if (def.arena case final a when a.level) ...[
        if (def.at(a.angle, a.distance, 1.5) case final p) ...[
          Spot(p.x, p.y, p.z, a.radius),
          if (a.throne != null) Spot(p.x + math.sin(a.yaw ?? a.angle) * _behind, p.y, p.z + math.cos(a.yaw ?? a.angle) * _behind, 4.4),
        ],
      ],
      for (final (i, g) in gatesAt.indexed) ...[Spot(g.x, g.y, g.z, 3.6), _step(def, i)],
    ]);
    // La puerta mira hacia dentro: así se la ve al llegar.
    gates = [for (final g in gatesAt) Spot(g.x, ground.heightAt(g.x, g.z)!, g.z, g.yaw + math.pi)];
    portal = Spot(_port.x, ground.heightAt(_port.x, _port.z)!, _port.z, _port.yaw + math.pi);
    runs = [for (final (i, c) in def.challenges.indexed) ChallengeRun(def, c, i)];
    _fill();
    solids = BoxIndex(_props);
  }

  /// El suelo se alarga hacia el primer escalón de cada reto.
  static Spot _step(WorldDef def, int i) {
    final p = def.at(def.challenges[i].angle, def.radius - 1.4, 1);
    return Spot(p.x, p.y, p.z, 3);
  }

  final WorldDef def;
  late final Ground ground;

  final Spot _port;

  /// Metros del centro de la arena al trono.
  static const _behind = 13.2;

  /// Centro de la arena; mira hacia donde espera quien manda.
  late final Spot arena = _arena();
  Spot _arena() {
    final a = def.arena, p = def.at(a.angle, a.distance);
    return Spot(p.x, ground.heightAt(p.x, p.z)!, p.z, a.yaw ?? a.angle);
  }

  /// Portal de vuelta al pueblo; su frente mira hacia dentro.
  late final Spot portal;
  late final List<Spot> gates;
  late final List<ChallengeRun> runs;

  /// Modelos repetidos por el mundo.
  final props = <String, List<PropItem>>{};
  final _props = <Solid>[];
  late final BoxIndex solids;
  late final veil = BoxIndex(Portal.veil(portal));
  final sparks = <Spark>[];

  /// El brote gigante, que lanza muy alto cuando Trébol lo hace crecer.
  late final Solid sprout;

  /// El puesto de Don Caracol, cerca del portal, y las monedas del suelo.
  late final Spot stall;
  final coins = <Spot>[];

  /// Escondites, tres por gatito que juegue; y dónde espera quien pide chispas.
  final hideouts = <Spot>[];
  late final Spot corner;

  bool visited = false;
  bool get saved => runs.every((r) => r.won);
  int get wins => runs.where((r) => r.won).length;
  int get taken => sparks.where((s) => s.taken).length;

  /// Punto de entrada: delante del portal, de pie y mirando hacia dentro.
  late final Spot entrance = front(portal);

  /// Tres metros por delante de un portal.
  static Spot front(Spot p, [double d = 3]) => Spot(p.x + math.sin(p.yaw) * d, p.y + 0.02, p.z + math.cos(p.yaw) * d, p.yaw);

  /// Lo que importa del sitio especial, ya en el mundo; null si no hay sitio.
  late final Spot? mark = def.site == null ? null : _place(def.site!.mark);
  late final Spot? site = def.site == null ? null : _place(const Spot(0, 0, 0));

  /// De las medidas del sitio, sin girar, a su lugar en el mundo.
  Spot _place(Spot p) {
    final s = def.site!, o = def.at(s.angle, s.distance);
    final (sin, cos) = _turn(s.quarter);
    return Spot(o.x + p.x * cos + p.z * sin, ground.heightAt(o.x, o.z)! + p.y, o.z - p.x * sin + p.z * cos, s.quarter * math.pi / 2 + p.yaw);
  }

  static (int, int) _turn(int quarter) => const [(0, 1), (1, 0), (0, -1), (-1, 0)][quarter];

  double flat(double x, double z) => math.sqrt((x - def.x) * (x - def.x) + (z - def.z) * (z - def.z));

  void _fill() {
    final random = math.Random(def.seed), reach = ground.reachable(portal), keep = <(double, double, double)>[];
    for (final p in [portal, entrance, ...gates]) {
      keep.add((p.x, p.z, 6));
    }
    if (def.site case final s?) {
      final at = site!;
      keep.add((at.x, at.z, s.radius * 2 + 1));
      _put(s.model, at, 1, null);
      for (final b in s.boxes.isEmpty ? caveBoxes() : s.boxes) {
        final p = _place(Spot(b.$1, b.$2, b.$3)), q = _place(Spot(b.$4, b.$5, b.$6));
        _props.add(Solid(math.min(p.x, q.x), p.y - 0.4, math.min(p.z, q.z), math.max(p.x, q.x), q.y, math.max(p.z, q.z)));
      }
    }
    _raise(keep);
    if (_landmarks[def.id] case (_, final half, _)) keep.add((def.x, def.z, half * 3 + 4));
    final cells = [
      for (var c = 0; c < reach.length; c++)
        if (reach[c] == 1 && _level(c)) c,
    ];

    /// Un sitio libre, a [apart] metros de lo ya puesto.
    Spot pick(double apart, {double from = 0, math.Random? luck, List<(double, double, double)>? among}) {
      final dice = luck ?? random, taken = among ?? keep;
      for (var tries = 0; ; tries++) {
        final c = cells[dice.nextInt(cells.length)], x = ground.centerX(c % ground.n), z = ground.centerZ(c ~/ ground.n);
        // Si está muy lleno, se conforma con menos distancia.
        final room = apart * math.max(0.2, 1 - tries / 400);
        if (flat(x, z) < from || taken.any((k) => (k.$1 - x) * (k.$1 - x) + (k.$2 - z) * (k.$2 - z) < (k.$3 * 0.5 + room) * (k.$3 * 0.5 + room))) continue;
        return Spot(x, ground.top[c], z, dice.nextDouble() * tau);
      }
    }

    void reserve(Spot s, double r) => keep.add((s.x, s.z, r));
    corner = pick(6, from: 6);
    reserve(corner, 4);
    for (var i = 0; i < 6; i++) {
      final s = pick(11);
      hideouts.add(s);
      reserve(s, 3);
    }
    const special = [KittenId.brasita, KittenId.trebol, KittenId.lucero, KittenId.lucero];
    for (var i = 0; i < 12; i++) {
      final s = pick(8), need = i < 8 ? null : special[i - 8];
      final live = need == null || kittenOf(need).world == null || worlds.any((w) => w.id == kittenOf(need).world);
      sparks.add(Spark(s.x, s.y + (live && need == KittenId.trebol ? 6.4 : 1.0), s.z, live ? need : null));
      reserve(s, 2.5);
      if (need == KittenId.trebol) sprout = Solid(s.x - 0.9, s.y, s.z - 0.9, s.x + 0.9, s.y + 0.6, s.z + 0.9, 15.5);
      if (live && need == KittenId.brasita) _put('farol', s, 1, null);
    }
    for (final s in def.scatter) {
      for (var i = 0; i < s.count; i++) {
        final scale = s.small + (s.big - s.small) * random.nextDouble(), solid = s.half > 0;
        final at = _spot(random, keep, s, solid ? s.half * scale + 1.1 : 0.4);
        if (at == null) continue;
        _put(s.model, at, scale, s.tints.isEmpty ? null : s.tints[random.nextInt(s.tints.length)]);
        if (!solid) continue;
        final h = s.half * scale;
        _props.add(Solid(at.x - h, at.y - 0.5, at.z - h, at.x + h, at.y + s.tall * scale, at.z + h));
        reserve(at, s.half * scale + 0.8);
      }
    }
    _openShop();
    _props.addAll(Portal.posts(portal));
    // Al azar aparte: lo demás del mundo se queda donde estaba.
    final luck = math.Random(def.seed * 7 + 1), busy = [...keep, (stall.x, stall.z, 9.0)];
    for (final s in [corner, ...hideouts]) {
      busy.add((s.x, s.z, 3));
    }
    for (var i = 0; i < 8; i++) {
      final s = pick(9, luck: luck, among: busy);
      coins.add(s);
      busy.add((s.x, s.z, 4));
    }
    if (_landmarks[def.id] case (final model, final half, final tall)) {
      final y = ground.heightAt(def.x, def.z)!;
      _put(model, Spot(def.x, y, def.z), 1, null);
      if (half > 0) _props.add(Solid(def.x - half, y, def.z - half, def.x + half, y + tall, def.z + half));
    }
  }

  /// La arena: sus pilares, el trono y sitio libre alrededor.
  void _raise(List<(double, double, double)> keep) {
    final d = def.arena, at = arena;
    if (d.radius > 0) keep.add((at.x, at.z, d.radius * 2 + 3));
    if (d.model case final m?) {
      _put(m, at, 1, null);
      for (final p in ArenaDef.pillars) {
        final x = at.x + math.sin(at.yaw + p) * ArenaDef.ring, z = at.z + math.cos(at.yaw + p) * ArenaDef.ring;
        _props.add(Solid(x - 0.6, at.y - 1, z - 0.6, x + 0.6, at.y + 3.2, z + 0.6));
      }
    }
    if (d.throne case final m?) {
      final s = math.sin(at.yaw), c = math.cos(at.yaw), t = Spot(at.x + s * _behind, at.y, at.z + c * _behind, at.yaw + math.pi);
      _put(m, t, 1, null);
      keep.add((t.x, t.z, 13));
      // Tres gradas y el respaldo, con cajitas que siguen su giro. La escalera se sube andando.
      final ts = math.sin(t.yaw), tc = math.cos(t.yaw);
      void block(double u, double v, double half, double top) {
        final x = t.x + tc * u + ts * v, z = t.z - ts * u + tc * v;
        _props.add(Solid(x - half, t.y - 1, z - half, x + half, t.y + top, z + half));
      }

      for (var u = -4.0; u <= 4; u++) {
        for (var v = -2.5; v <= 2.5; v++) {
          final top = u.abs() < 3 && v < 0.6 ? 1.72 : (u.abs() < 3.6 && v < 1.6 ? 1.12 : 0.52);
          block(u, v, 0.62, v < -1 && u.abs() < 1.6 ? 4.6 : top);
        }
        if (u.abs() < 1.5) {
          for (var i = 0; i < 6; i++) {
            block(u, 3.5 - i * 0.42, 0.45, 0.28 * (i + 1));
          }
        }
      }
      block(-3.6, -1, 0.6, 5);
      block(3.6, -1, 0.6, 5);
    }
  }

  /// Busca junto al portal el sitio más llano para el puesto y aparta lo que estorbe.
  void _openShop() {
    Spot? best;
    var least = 1e9;
    for (final side in const [5.4, -5.4, 6.2, -6.2]) {
      for (final ahead in const [2.0, 3.0, 1.0]) {
        final c = math.cos(portal.yaw), s = math.sin(portal.yaw), x = portal.x + c * side + s * ahead, z = portal.z - s * side + c * ahead;
        // Mira a uno de los cuatro rumbos: el que más se vuelva hacia el camino de entrada.
        final to = angleOf(portal.x + s * 7 - x, portal.z + c * 7 - z), yaw = (to / (math.pi / 2)).round() * math.pi / 2;
        var low = 1e9, high = -1e9;
        for (var u = -2.0; u <= 2; u++) {
          for (var v = -2.0; v <= 7; v++) {
            final h = ground.heightAt(x + math.cos(yaw) * u + math.sin(yaw) * v, z - math.sin(yaw) * u + math.cos(yaw) * v) ?? -99;
            low = math.min(low, h);
            high = math.max(high, h);
          }
        }
        // Que se vea al llegar: si empatan en llano, gana el que mire más a la entrada.
        final cost = (high - low) * 10 + angleDelta(yaw, to).abs();
        if (cost >= least) continue;
        least = cost;
        best = Spot(x, ground.heightAt(x, z) ?? portal.y, z, yaw);
      }
    }
    stall = best!;
    final front = front3(stall);
    bool clear(double x, double z) => stall.flatDistance(x, z) > 3.6 && front.flatDistance(x, z) > 3.4;
    for (final list in props.values) {
      list.removeWhere((p) => !clear(p.x, p.z));
    }
    _props.removeWhere((s) => !clear((s.x0 + s.x1) / 2, (s.z0 + s.z1) / 2));
    _put('tienda', stall, 1, null);
    _props.addAll(Stall.solids(stall));
  }

  static Spot front3(Spot s) => front(s, 4.6);

  /// Lo que se ve desde lejos de cada mundo: modelo, medio ancho y alto con los que se choca.
  static const _landmarks = <WorldId, (String, double, double)>{
    WorldId.arrecife: ('caracola', 3.6, 14),
    WorldId.selva: ('ceiba', 2.2, 20),
    WorldId.luna: ('observatorio', 3.4, 12),
  };
  static String? landmarkOf(WorldId id) => _landmarks[id]?.$1;

  void _put(String model, Spot s, double scale, String? tint) => (props[model] ??= []).add(PropItem(s.x, s.y, s.z, s.yaw, scale, tint));

  /// Con sus cuatro vecinas a una altura parecida: nada queda asomado a un corte.
  bool _level(int c) {
    final n = ground.n, i = c % n, j = c ~/ n;
    if (i == 0 || j == 0 || i == n - 1 || j == n - 1 || ground.stuff[c] == Stuff.lava.index) return false;
    for (final d in [c - 1, c + 1, c - n, c + n]) {
      if (ground.top[d].isNaN || (ground.top[d] - ground.top[c]).abs() > 0.6 || ground.stuff[d] == Stuff.lava.index) return false;
    }
    return true;
  }

  Spot? _spot(math.Random random, List<(double, double, double)> keep, Scatter s, double room) {
    for (var tries = 0; tries < 60; tries++) {
      final a = random.nextDouble() * tau, r = def.radius * math.sqrt(random.nextDouble()), x = def.x + math.sin(a) * r, z = def.z + math.cos(a) * r;
      final c = ground.cellAt(x, z);
      if (c < 0 || ground.stuff[c] == Stuff.lava.index || ground.stuff[c] == Stuff.ice.index) continue;
      final y = ground.top[c], h = y - def.y;
      if (h < s.low || h > s.high) continue;
      if (keep.any((k) => (k.$1 - x) * (k.$1 - x) + (k.$2 - z) * (k.$2 - z) < (k.$3 * 0.6 + room) * (k.$3 * 0.6 + room))) continue;
      return Spot(x, y, z, random.nextDouble() * tau);
    }
    return null;
  }
}

/// Un portal de la plaza y su pareja en el mundo.
class Portal {
  Portal(this.def, this.land);
  final PortalDef def;
  final Land land;
  bool open = false;

  /// 0..1: cuánto se ha encendido.
  double grown = 0;

  /// Dónde se aparece al salir por el lado del pueblo.
  Spot get front => Land.front(def.at);

  static const half = 1.25;

  /// Si [p] está cruzando el portal que hay en [at].
  static bool crossing(Spot at, Pos p) {
    if (p.y < at.y - 0.6 || p.y > at.y + 2.6) return false;
    final dx = p.x - at.x, dz = p.z - at.z, s = math.sin(at.yaw), c = math.cos(at.yaw);
    return (dx * s + dz * c).abs() < 0.45 && (dx * c - dz * s).abs() < half;
  }

  /// El remolino, solo para la cámara: al salir del portal se queda delante de él y no detrás.
  static List<Solid> veil(Spot at) => [
    for (var side = -1.2; side < 1.3; side += 0.6)
      if ((at.x + math.cos(at.yaw) * side, at.z - math.sin(at.yaw) * side) case (final x, final z))
        Solid(x - 0.32, at.y, z - 0.32, x + 0.32, at.y + 3.8, z + 0.32),
  ];

  /// Los pies del arco, para chocar con ellos.
  static List<Solid> posts(Spot at) => [
    for (final side in const [-1.62, 1.62])
      if ((at.x + math.cos(at.yaw) * side, at.z - math.sin(at.yaw) * side) case (final x, final z))
        Solid(x - 0.3, at.y - 1, z - 0.3, x + 0.3, at.y + 3, z + 0.3),
  ];
}

/// Suelos y portales listos para usar; se calculan aparte porque tardan un poco.
class Atlas {
  Atlas() {
    for (final p in portals) {
      final l = Land(worldOf(p.to));
      lands.add(l);
      gates.add(Portal(p, l));
    }
    posts = BoxIndex([for (final p in gates) ...Portal.posts(p.def.at)]);
    veils = BoxIndex([for (final p in gates) ...Portal.veil(p.def.at)]);
  }
  final lands = <Land>[];

  /// En el mismo orden que [lands].
  final gates = <Portal>[];

  /// Los arcos de la plaza están todos, encendidos o no.
  late final BoxIndex posts, veils;
  Land land(WorldId id) => lands.firstWhere((l) => l.def.id == id);
  Portal gate(WorldId id) => gates.firstWhere((p) => p.def.to == id);
}
