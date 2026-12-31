import 'dart:typed_data';

/// Malla en memoria, independiente del motor. La capa scene/ la sube a la GPU.
class MeshArrays {
  MeshArrays({required this.positions, required this.normals, required this.uvs, required this.colors, required this.indices});
  final Float32List positions, normals, uvs, colors;
  final Uint32List indices;
  bool get isEmpty => indices.isEmpty;
  int get vertexCount => positions.length ~/ 3;
}

/// Acumulador de cuadriláteros con búferes que crecen y se reutilizan entre mallas.
class QuadBuffer {
  QuadBuffer([int quads = 256]) : _pos = Float32List(quads * 12), _nor = Float32List(quads * 12), _uv = Float32List(quads * 8), _col = Float32List(quads * 16);
  Float32List _pos, _nor, _uv, _col;
  final _flip = <bool>[];
  int vertices = 0;

  int get quads => vertices ~/ 4;

  void clear() {
    vertices = 0;
    _flip.clear();
  }

  static Float32List _grown(Float32List a) => Float32List(a.length * 2)..setAll(0, a);

  /// Cuatro vértices seguidos forman un cuadrilátero en orden antihorario visto desde fuera.
  void vertex(double x, double y, double z, double nx, double ny, double nz, double u, double v, double r, double g, double b, [double a = 1]) {
    if (vertices * 3 >= _pos.length) {
      _pos = _grown(_pos);
      _nor = _grown(_nor);
      _uv = _grown(_uv);
      _col = _grown(_col);
    }
    final p = vertices * 3, t = vertices * 2, c = vertices * 4;
    _pos[p] = x;
    _pos[p + 1] = y;
    _pos[p + 2] = z;
    _nor[p] = nx;
    _nor[p + 1] = ny;
    _nor[p + 2] = nz;
    _uv[t] = u;
    _uv[t + 1] = v;
    _col[c] = r;
    _col[c + 1] = g;
    _col[c + 2] = b;
    _col[c + 3] = a;
    vertices++;
  }

  /// Cierra el cuadrilátero; [flip] cambia la diagonal para que la sombra de contacto no haga dientes.
  void close([bool flip = false]) => _flip.add(flip);

  MeshArrays build() {
    final ix = Uint32List(quads * 6);
    for (var q = 0, i = 0; q < quads; q++) {
      final b = q * 4, s = _flip[q] ? 1 : 0;
      ix[i++] = b + s;
      ix[i++] = b + 1 + s;
      ix[i++] = b + 2 + s;
      ix[i++] = b + s;
      ix[i++] = b + 2 + s;
      ix[i++] = b + (3 + s) % 4;
    }
    return MeshArrays(
      positions: Float32List.sublistView(_pos, 0, vertices * 3),
      normals: Float32List.sublistView(_nor, 0, vertices * 3),
      uvs: Float32List.sublistView(_uv, 0, vertices * 2),
      colors: Float32List.sublistView(_col, 0, vertices * 4),
      indices: ix,
    );
  }
}
