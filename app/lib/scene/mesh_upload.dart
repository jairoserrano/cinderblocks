import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:flutter_scene/scene.dart';
import 'package:iriblocks_core/iriblocks_core.dart';
import 'package:vector_math/vector_math.dart';

/// Sube a la GPU una malla del núcleo. No conserva copia en memoria: lo construido no se lee después.
MeshGeometry upload(MeshArrays m) =>
    MeshGeometry.fromArrays(positions: m.positions, normals: m.normals, texCoords: m.uvs, colors: m.colors, indices: m.indices, retainCpuData: false);

typedef UvMap = Offset Function(double u, double v);
typedef _Part = ({MeshData data, Vector4 color, UvMap? uv, double x, double y, double z, int rot});

/// Une varias mallas en una sola con el color pintado en los vértices: muchas piezas, una llamada de dibujo.
class MeshMerger {
  final _parts = <_Part>[];
  int _vertices = 0, _indices = 0;
  bool _textured = false;

  /// [color] multiplica el de los vértices. [uv] reubica las coordenadas de textura. La pieza gira [rot] cuartos de
  /// vuelta y se lleva a (x, y, z).
  void add(MeshData data, Vector4 color, {UvMap? uv, double x = 0, double y = 0, double z = 0, int rot = 0}) {
    _parts.add((data: data, color: color, uv: uv, x: x, y: y, z: z, rot: rot));
    _vertices += data.vertexCount;
    _indices += data.indices?.length ?? data.vertexCount;
    _textured |= uv != null;
  }

  /// null si no se añadió nada.
  MeshGeometry? build() {
    if (_vertices == 0) return null;
    final pos = Float32List(_vertices * 3), nor = Float32List(_vertices * 3), col = Float32List(_vertices * 4), ix = Uint32List(_indices);
    final uv = _textured ? Float32List(_vertices * 2) : null;
    var v = 0, i = 0;
    for (final p in _parts) {
      final d = p.data, count = d.vertexCount, from = d.indices;
      _turned(d.positions, pos, v * 3, count, p.rot, p.x, p.y, p.z);
      _turned(d.normals!, nor, v * 3, count, p.rot, 0, 0, 0);
      _painted(d.colors, p.color, col, v * 4, count);
      if (uv != null && p.uv != null) {
        final tex = d.texCoords, map = p.uv!;
        for (var k = 0; k < count; k++) {
          final at = map(tex?[k * 2] ?? 0, tex?[k * 2 + 1] ?? 0);
          uv[(v + k) * 2] = at.dx;
          uv[(v + k) * 2 + 1] = at.dy;
        }
      }
      for (var k = 0; k < (from?.length ?? count); k++) {
        ix[i++] = v + (from?[k] ?? k);
      }
      v += count;
    }
    return MeshGeometry.fromArrays(positions: pos, normals: nor, texCoords: uv, colors: col, indices: ix, retainCpuData: false);
  }

  static void _turned(Float32List from, Float32List to, int at, int count, int rot, double x, double y, double z) {
    // Coseno y seno de los cuartos de vuelta: exactos y sin trigonometría.
    final c = const [1.0, 0.0, -1.0, 0.0][rot], s = const [0.0, 1.0, 0.0, -1.0][rot];
    for (var k = 0, o = at; k < count * 3; k += 3, o += 3) {
      final px = from[k], pz = from[k + 2];
      to[o] = px * c + pz * s + x;
      to[o + 1] = from[k + 1] + y;
      to[o + 2] = pz * c - px * s + z;
    }
  }

  static void _painted(Float32List? from, Vector4 color, Float32List to, int at, int count) {
    final r = color.x, g = color.y, b = color.z, a = color.w;
    for (var k = 0, o = at; k < count * 4; k += 4, o += 4) {
      to[o] = r * (from?[k] ?? 1);
      to[o + 1] = g * (from?[k + 1] ?? 1);
      to[o + 2] = b * (from?[k + 2] ?? 1);
      to[o + 3] = a * (from?[k + 3] ?? 1);
    }
  }
}
