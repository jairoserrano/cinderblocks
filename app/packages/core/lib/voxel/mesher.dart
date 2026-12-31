import 'dart:typed_data';

import '../catalog/blocks.dart';
import '../mesh_data.dart';
import 'block_model.dart';
import 'voxel_grid.dart';

/// Dónde está la textura de cada cara dentro de la imagen de bloques (assets/world/blocks.json, generado por tools/content).
class BlockAtlas {
  /// [rects]: u0, v0, ancho y alto de las caras arriba, lado y abajo de cada bloque, seguidos.
  BlockAtlas(this.rects) : assert(rects.length == blocks.length * 12);

  /// {"id": [arriba, lado, abajo]} con cada cara [u0, v0, ancho, alto].
  factory BlockAtlas.fromJson(Map<String, Object?> json) => BlockAtlas(
    Float64List.fromList([
      for (final b in blocks)
        for (final face in json[b.id] as List)
          for (final v in face as List) (v as num).toDouble(),
    ]),
  );
  final Float64List rects;
}

/// Convierte trozos en mallas: sin caras ocultas y con la sombra de las esquinas en el color de los vértices.
class ChunkMesher {
  ChunkMesher(this._atlas);
  final BlockAtlas _atlas;
  final _solid = QuadBuffer(2048), _clear = QuadBuffer(256);
  final _pad = Uint16List(BlockModel.pad * BlockModel.pad * BlockModel.pad);

  /// Sombra de contacto por nivel (0..3), con un toque lila como el resto del mundo. En espacio lineal.
  static const _shade = [
    [0.973, 0.973, 0.973],
    [0.831, 0.820, 0.878],
    [0.706, 0.686, 0.780],
    [0.588, 0.561, 0.678],
  ];

  /// Mallas opaca y translúcida de un trozo, con coordenadas desde su esquina mínima.
  (MeshArrays solid, MeshArrays clear) build(VoxelGrid grid, int chunk) {
    _solid.clear();
    _clear.clear();
    if (!grid.isEmpty(chunk)) {
      grid.copyPadded(chunk, _pad);
      final (ox, oy, oz) = VoxelGrid.origin(chunk);
      for (var y = 0; y < 16; y++) {
        for (var z = 0; z < 16; z++) {
          for (var x = 0; x < 16; x++) {
            final at = BlockModel.step(x + 1, y + 1, z + 1), v = _pad[at];
            // El suelo de la parcela tapa, pero no se dibuja.
            final m = v == 0 ? null : BlockModel.all[v];
            if (m != null) _block(m, at, x, y, z, _tint(m.def, ox + x, oy + y, oz + z));
          }
        }
      }
    }
    return (_solid.build(), _clear.build());
  }

  /// Un bloque suelto centrado en el origen: vista previa, animación al poner e iconos.
  MeshArrays single(BlockDef def, [int rot = 0]) {
    final m = BlockModel.all[BlockModel.value(blockIndex(def.id), rot)]!, b = def.glass ? _clear : _solid;
    b.clear();
    for (var i = 0; i < m.quads.length; i++) {
      _face(b, m, m.quads[i], -0.5, -0.5, -0.5, def.glow ? 1.45 : 1, 0, 0, 0, 0);
    }
    return b.build();
  }

  /// Variación leve de tono para que una pared no parezca una lámina.
  static double _tint(BlockDef d, int x, int y, int z) {
    if (d.glow) return 1.45;
    if (d.glass) return 1;
    final h = (x * 73856093 ^ y * 19349663 ^ z * 83492791) & 0xFFFFFFFF;
    return 1 + (((h ^ h >> 13) & 255) / 255 - 0.5) * (d.category == BlockCategory.color ? 0.012 : 0.05);
  }

  void _block(BlockModel m, int at, int x, int y, int z, double tint) {
    final glass = m.def.glass, out = glass ? _clear : _solid, masks = BlockModel.masks, quads = m.quads;
    for (var k = 0; k < quads.length; k++) {
      final q = quads[k], cover = q.coverCells;
      if (cover.isNotEmpty) {
        if (glass && (_pad[at + q.across] >> 2) - 1 == m.code) continue;
        var hidden = true;
        for (var i = 0; i < cover.length && hidden; i++) {
          hidden = masks[_pad[at + cover[i]]] & q.coverBits[i] != 0;
        }
        if (hidden) continue;
      }
      glass
          ? _face(out, m, q, x.toDouble(), y.toDouble(), z.toDouble(), tint, 0, 0, 0, 0)
          : _face(out, m, q, x.toDouble(), y.toDouble(), z.toDouble(), tint, _dark(q, at, 0), _dark(q, at, 3), _dark(q, at, 6), _dark(q, at, 9));
    }
  }

  /// Cuánto tapan los vecinos una esquina, 0..3.
  int _dark(BlockQuad q, int at, int i) {
    final masks = BlockModel.masks, c = q.aoCells, b = q.aoBits;
    final s1 = masks[_pad[at + c[i]]] & b[i] != 0, s2 = masks[_pad[at + c[i + 1]]] & b[i + 1] != 0;
    if (s1 && s2) return 3;
    return (s1 ? 1 : 0) + (s2 ? 1 : 0) + (masks[_pad[at + c[i + 2]]] & b[i + 2] != 0 ? 1 : 0);
  }

  void _face(QuadBuffer out, BlockModel m, BlockQuad q, double x, double y, double z, double tint, int d0, int d1, int d2, int d3) {
    final r = _atlas.rects, f = m.code * 12 + q.face * 4;
    for (var k = 0; k < 4; k++) {
      final c =
          _shade[k == 0
              ? d0
              : k == 1
              ? d1
              : k == 2
              ? d2
              : d3];
      out.vertex(
        x + q.pos[k * 3],
        y + q.pos[k * 3 + 1],
        z + q.pos[k * 3 + 2],
        q.nx.toDouble(),
        q.ny.toDouble(),
        q.nz.toDouble(),
        r[f] + q.uv[k * 2] * r[f + 2],
        r[f + 1] + q.uv[k * 2 + 1] * r[f + 3],
        c[0] * tint,
        c[1] * tint,
        c[2] * tint,
      );
    }
    // La diagonal une las esquinas más claras para que la sombra no se quiebre.
    out.close(d0 + d2 > d1 + d3);
  }
}
