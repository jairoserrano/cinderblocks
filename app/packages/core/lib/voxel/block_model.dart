import 'dart:typed_data';

import '../catalog/blocks.dart';
import '../geom.dart';

/// Forma de un bloque ya girado, preparada para mallar deprisa. Trabaja en medias celdas (0..2) y mira a sus vecinas
/// en una copia del trozo con un borde de una celda ([pad] de lado).
class BlockQuad {
  BlockQuad._(this.nx, this.ny, this.nz, this.face, this.pos, this.uv, this.coverCells, this.coverBits, this.aoCells, this.aoBits, this.across);
  final int nx, ny, nz;

  /// 0 arriba, 1 lado, 2 abajo.
  final int face;

  /// Cuatro esquinas (x, y, z) en metros y sus (u, v) dentro de la textura de la cara.
  final Float64List pos, uv;

  /// Medias celdas vecinas que tapan la cara entera: desplazamiento de celda y bit.
  final Int32List coverCells, coverBits;

  /// Por esquina, tres medias celdas que la oscurecen: lado, lado y diagonal.
  final Int32List aoCells, aoBits;

  /// Celda de enfrente, para no dibujar vidrio contra vidrio. 0 si la cara no llega al borde.
  final int across;
}

class BlockModel {
  BlockModel._(this.code, this.def, this.quads, this.boxes, this.mask);
  final int code;
  final BlockDef def;
  final List<BlockQuad> quads;

  /// Volúmenes con los que se choca, dentro de la celda.
  final List<Box> boxes;

  /// Medias celdas opacas, un bit cada una.
  final int mask;

  /// Lado de la copia del trozo con borde.
  static const pad = 18;

  /// Valor guardado en una celda: ((código + 1) << 2) | giro. 0 = vacía.
  static int value(int code, int rot) => (code + 1) << 2 | rot & 3;

  /// Suelo de la parcela: no se dibuja, pero tapa y oscurece como un bloque.
  static final int ground = (blocks.length + 1) << 2;

  /// Modelo de cada valor de celda.
  static final List<BlockModel?> all = [for (var v = 0; v < ground + 4; v++) v < 4 || v >= ground ? null : _build((v >> 2) - 1, v & 3)];

  /// Medias celdas opacas de cada valor, aparte para leerlas sin saltos.
  static final Uint8List masks = Uint8List.fromList([for (final m in all) m?.mask ?? 0])..[ground] = 255;

  static BlockModel _build(int code, int rot) {
    final def = blocks[code], boxes = _boxes(def.shape, rot);
    var mask = 0;
    if (!def.glass) {
      for (var s = 0; s < 8; s++) {
        final x = (s & 1) / 2 + 0.25, y = (s >> 1 & 1) / 2 + 0.25, z = (s >> 2) / 2 + 0.25;
        if (boxes.any((b) => x > b.x0 && x < b.x1 && y > b.y0 && y < b.y1 && z > b.z0 && z < b.z1)) mask |= 1 << s;
      }
    }
    return BlockModel._(code, def, _shape(def.shape, rot), boxes, mask);
  }

  static List<Box> _boxes(BlockShape shape, int rot) => switch (shape) {
    BlockShape.cube => [Box(0, 0, 0, 1, 1, 1)],
    BlockShape.slab => [Box(0, 0, 0, 1, 0.5, 1)],
    BlockShape.stairs => [
      Box(0, 0, 0, 1, 0.5, 1),
      switch (rot) {
        0 => Box(0, 0.5, 0, 1, 1, 0.5),
        1 => Box(0, 0.5, 0, 0.5, 1, 1),
        2 => Box(0, 0.5, 0.5, 1, 1, 1),
        _ => Box(0.5, 0.5, 0, 1, 1, 1),
      },
    ],
  };

  /// Normal, derecha y arriba de cada cara vistas desde fuera: +z, −z, +x, −x, +y, −y.
  static const _dirs = [
    [
      [0, 0, 1],
      [1, 0, 0],
      [0, 1, 0],
    ],
    [
      [0, 0, -1],
      [-1, 0, 0],
      [0, 1, 0],
    ],
    [
      [1, 0, 0],
      [0, 0, -1],
      [0, 1, 0],
    ],
    [
      [-1, 0, 0],
      [0, 0, 1],
      [0, 1, 0],
    ],
    [
      [0, 1, 0],
      [1, 0, 0],
      [0, 0, -1],
    ],
    [
      [0, -1, 0],
      [1, 0, 0],
      [0, 0, 1],
    ],
  ];

  static List<BlockQuad> _shape(BlockShape shape, int r) => switch (shape) {
    BlockShape.cube => [for (var d = 0; d < 6; d++) _quad(d, 2, 0, 2, 0, 2, r)],
    BlockShape.slab => [for (var d = 0; d < 6; d++) d < 4 ? _quad(d, 2, 0, 2, 0, 1, r) : _quad(d, d == 4 ? 1 : 2, 0, 2, 0, 2, r)],
    BlockShape.stairs => [
      // Base, espalda y los dos frentes.
      _quad(5, 2, 0, 2, 0, 2, r), _quad(1, 2, 0, 2, 0, 2, r), _quad(0, 2, 0, 2, 0, 1, r), _quad(0, 1, 0, 2, 1, 2, r),
      // Huellas.
      _quad(4, 1, 0, 2, 0, 1, r), _quad(4, 2, 0, 2, 1, 2, r),
      // Costados en L.
      _quad(2, 2, 0, 2, 0, 1, r), _quad(2, 2, 1, 2, 1, 2, r), _quad(3, 2, 0, 2, 0, 1, r), _quad(3, 2, 0, 1, 1, 2, r),
    ],
  };

  /// Gira [v] en cuartos alrededor de +Y; [c] es el centro (1 para puntos, 0 para direcciones).
  static List<double> _spin(List<double> v, int rot, double c) {
    var x = v[0], z = v[2];
    for (var i = 0; i < rot; i++) {
      (x, z) = (z, c * 2 - x);
    }
    return [x, v[1], z];
  }

  static int step(int dx, int dy, int dz) => dx + dz * pad + dy * pad * pad;

  /// Punto en medias celdas → (desplazamiento de celda, bit de la media celda).
  static (int, int) _sub(List<double> p) {
    final c = [for (final v in p) (v / 2).floor()], s = [for (var i = 0; i < 3; i++) (p[i] - c[i] * 2).floor()];
    return (step(c[0], c[1], c[2]), 1 << (s[0] | s[1] << 1 | s[2] << 2));
  }

  /// Cara hacia [d] en el plano [at] (medido desde el lado opuesto), rectángulo a0..a1 × b0..b1.
  static BlockQuad _quad(int d, double at, double a0, double a1, double b0, double b1, int rot) {
    final [n, r, u] = _dirs[d];
    List<double> point(double a, double b, [double out = 0]) => _spin(
      [
        for (var i = 0; i < 3; i++)
          if (n[i] != 0) n[i] > 0 ? at + out : 2 - at - out else (r[i] + u[i] > 0 ? 0 : 2) + (r[i] != 0 ? a * r[i] : b * u[i]),
      ],
      rot,
      1,
    );

    final cover = <(int, int)>[
      if (at == 2)
        for (var a = a0; a < a1; a++)
          for (var b = b0; b < b1; b++) _sub(point(a + 0.5, b + 0.5, 0.5)),
    ];
    final corners = [(a0, b0, -1, -1), (a1, b0, 1, -1), (a1, b1, 1, 1), (a0, b1, -1, 1)];
    final ao = [
      for (final (a, b, i, j) in corners) ...[
        _sub(point(a + i / 2, b - j / 2, 0.5)),
        _sub(point(a - i / 2, b + j / 2, 0.5)),
        _sub(point(a + i / 2, b + j / 2, 0.5)),
      ],
    ];
    final normal = _spin([for (final v in n) v.toDouble()], rot, 0);
    return BlockQuad._(
      normal[0].round(),
      normal[1].round(),
      normal[2].round(),
      d == 4
          ? 0
          : d == 5
          ? 2
          : 1,
      Float64List.fromList([
        for (final (a, b, _, _) in corners)
          for (final v in point(a, b)) v / 2,
      ]),
      Float64List.fromList([
        for (final (a, b, _, _) in corners) ...[a / 2, b / 2],
      ]),
      Int32List.fromList([for (final (c, _) in cover) c]),
      Int32List.fromList([for (final (_, b) in cover) b]),
      Int32List.fromList([for (final (c, _) in ao) c]),
      Int32List.fromList([for (final (_, b) in ao) b]),
      cover.isEmpty ? 0 : cover.first.$1,
    );
  }
}
