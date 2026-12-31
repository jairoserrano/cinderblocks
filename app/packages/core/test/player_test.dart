import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

class _Boxes implements Obstacle {
  _Boxes(this.solids);
  final List<Solid> solids;
  @override
  void collect(Box region, List<Solid> out) => out.addAll(solids.where(region.overlaps));
  @override
  void raycast(Ray ray, RayHit hit) {
    for (final s in solids) {
      hit.box(ray, s);
    }
  }
}

final _floor = Solid(-50, -1, -50, 50, 0, 50);
const _dt = 1 / 60;

({Player p, double top, List<PlayerEvent> events}) _run(
  List<Solid> solids,
  double seconds, {
  Pos? at,
  double Function(int frame, Player p)? z,
  bool run = false,
  int? jumpAt,
  double dt = _dt,
  void Function(int frame, Player p)? each,
}) {
  final p = Player()..teleport(at?.x ?? 0, at?.y ?? 0, at?.z ?? 0);
  final space = _Boxes(solids), cmd = MoveCommand()..run = run, events = <PlayerEvent>[];
  var top = -99.0;
  for (var i = 0; i < seconds / dt; i++) {
    cmd.z = z?.call(i, p) ?? 0;
    cmd.jump = i == jumpAt;
    p.update(dt, cmd, space, events.add);
    each?.call(i, p);
    if (p.pos.y > top) top = p.pos.y;
  }
  return (p: p, top: top, events: events);
}

void main() {
  test('cae y aterriza', () {
    final r = _run([_floor], 1, at: Pos(0, 3, 0));
    expect((r.p.grounded, r.p.pos.y), (true, 0));
    expect(r.events, [PlayerEvent.land]);
  });
  for (final fps in [30, 60, 144]) {
    test('salta 1.88 m también a $fps fps', () {
      final r = _run([_floor], 1.5, jumpAt: fps ~/ 4, dt: 1 / fps);
      expect(r.top, closeTo(1.88, 0.03));
      expect(r.p.grounded, isTrue);
    });
  }
  test('un muro la detiene', () {
    expect(_run([_floor, Solid(-2, 0, 3, 2, 3, 4)], 2, z: (_, _) => 1, run: true).p.pos.z, closeTo(2.65, 0.01));
  });
  final stairs = [_floor, for (var i = 0; i < 4; i++) Solid(-2, 0, 2.0 + i, 2, 0.4 * (i + 1), 20)];
  test('sube escaleras andando', () => expect(_run(stairs, 2, z: (_, _) => 1).p.pos.y, closeTo(1.6, 1e-6)));
  test('las baja sin despegarse', () {
    final r = _run(stairs, 2, at: Pos(0, 1.6, 8), z: (_, _) => -1, each: (i, p) => expect(i < 5 || p.grounded, isTrue));
    expect(r.p.pos.y, 0);
  });
  test('el trampolín la lanza', () {
    final r = _run([_floor, Solid(-2, 0, 2, 2, 0.3, 5, 16)], 2, z: (_, p) => p.pos.z < 3 ? 1 : 0);
    expect(r.events, contains(PlayerEvent.bounce));
    expect(r.top, greaterThan(5));
  });
  test('se da con el techo', () => expect(_run([_floor, Solid(-2, 2.2, -2, 2, 3, 2)], 1, jumpAt: 10).top, lessThanOrEqualTo(0.41)));
  test('viaja con la plataforma', () {
    final plat = Solid(-2, 0, -2, 2, 1, 2), p = Player()..teleport(0, 1, 0), space = _Boxes([plat]), cmd = MoveCommand();
    for (var i = 0; i < 120; i++) {
      plat
        ..dx = 0.02
        ..dy = 0.01
        ..set(plat.x0 + 0.02, plat.y0 + 0.01, plat.z0, plat.x1 + 0.02, plat.y1 + 0.01, plat.z1);
      p.update(_dt, cmd, space, (_) {});
    }
    expect(p.grounded, isTrue);
    expect(p.pos.x, closeTo(2.4, 0.1));
    expect(p.pos.y, closeTo(2.2, 1e-6));
  });

  group('cámara', () {
    test('se pone detrás y se acerca si un muro la tapa', () {
      final c = FollowCamera()..reset(Pos(), 0);
      c.update(_dt, Pos(), _Boxes([_floor]));
      expect(c.eye.z, lessThan(-5));
      c.update(_dt, Pos(), _Boxes([_floor, Solid(-5, 0, -3, 5, 9, -2)]));
      expect(c.eye.z, greaterThan(-2));
    });
    test('vuelve sola detrás del personaje', () {
      final c = FollowCamera()..reset(Pos(), 0);
      for (var i = 0; i < 180; i++) {
        c.trail(1.2, 2, _dt);
      }
      expect(c.yaw, closeTo(1.2, 0.01));
    });
  });

  group('agua', () {
    // Una piscina de bloques: borde de un bloque de alto y agua hasta arriba.
    VoxelGrid pool(int deep) {
      final g = VoxelGrid();
      for (var x = -90; x < -80; x++) {
        for (var z = -8; z < 4; z++) {
          final edge = x == -90 || x == -81 || z == -8 || z == 3;
          for (var y = 0; y < deep; y++) {
            g.set(x, y, z, BlockCell(edge ? 'tiles' : 'water_ice'));
          }
        }
      }
      return g;
    }

    for (final deep in [1, 3]) {
      test('en una piscina de $deep m se flota, se nada y se sale', () {
        final g = pool(deep),
            space = ObstacleSet([
              _Boxes([Solid(-110, -1, -30, -60, 0, 30)]),
              g,
            ]),
            p = Player()..water = g;
        final cmd = MoveCommand(), events = <PlayerEvent>[];
        p.teleport(-85, deep + 4, -5);
        void run(double seconds, [double z = 0, bool jump = false]) {
          for (var i = 0; i < seconds * 60; i++) {
            cmd
              ..z = z
              ..jump = jump && i == 0;
            p.update(1 / 60, cmd, space, events.add);
          }
        }

        run(2);
        expect(events, contains(PlayerEvent.splash));
        expect(p.swimming, isTrue);
        expect(p.pos.y, closeTo(deep - 0.95, 0.12), reason: 'la cabeza queda fuera');
        final from = p.pos.z;
        run(1, 1);
        expect(p.pos.z - from, inInclusiveRange(2.0, 3.6), reason: 'nadar es más lento que andar');
        run(3, 1);
        expect((p.swimming, p.pos.y >= -0.01, p.pos.z > 3), (false, true, true), reason: 'sale por el borde');
      });
    }

    test('el agua no para la cámara, pero se puede señalar para quitarla', () {
      final g = pool(2), ray = Ray()..set(-85.5, 6, -2.5, 0, -1, 0), hit = RayHit()..reset(20);
      g.raycast(ray, hit);
      expect((hit.found, hit.distance), (true, 4));
      hit
        ..liquids = false
        ..reset(20);
      g.raycast(ray, hit);
      expect(hit.found, isFalse);
    });
  });
}
