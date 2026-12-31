import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

void main() {
  test('el rayo da en la caja más cercana y deja la normal de la cara', () {
    final ray = Ray()..set(0, 0.5, -5, 0, 0, 1);
    final hit = RayHit()..reset(20);
    expect(hit.box(ray, Box(-1, 0, 4, 1, 1, 5), 'lejos'), isTrue);
    expect(hit.box(ray, Box(-1, 0, 0, 1, 1, 1), 'cerca'), isTrue);
    expect(hit.box(ray, Box(-1, 0, 2, 1, 1, 3), 'tapada'), isFalse);
    expect((hit.target, hit.distance, hit.nz), ('cerca', 5.0, -1));
  });
  test('un rayo que nace dentro de una caja la ignora', () {
    final hit = RayHit()..reset(20);
    expect(hit.box(Ray()..set(0, 0, 0, 1, 0, 0), Box(-1, -1, -1, 1, 1, 1)), isFalse);
  });
  test('damp no depende de los fps', () {
    var a = 0.0, b = 0.0;
    for (var i = 0; i < 60; i++) {
      a = damp(a, 1, 5, 1 / 60);
    }
    for (var i = 0; i < 20; i++) {
      b = damp(b, 1, 5, 1 / 20);
    }
    expect(a, closeTo(b, 1e-9));
  });
  test('QuadBuffer crece y genera triángulos antihorarios', () {
    final q = QuadBuffer(1);
    for (var i = 0; i < 3; i++) {
      for (final (x, y) in const [(0, 0), (1, 0), (1, 1), (0, 1)]) {
        q.vertex(x + 0.0, y + 0.0, i + 0.0, 0, 0, 1, 0, 0, 1, 1, 1);
      }
      q.close(i.isOdd);
    }
    final m = q.build();
    expect((m.vertexCount, m.indices.length), (12, 18));
    expect(m.indices.sublist(6, 12), [5, 6, 7, 5, 7, 4]);
  });
}
