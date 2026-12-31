/// Límites de la construcción. Una celda (x, y, z) ocupa [x, x+1] × [y, y+1] × [z, z+1].
abstract final class Lot {
  /// Parcela de la jugadora: suelo plano a y = 0.
  static const x0 = -102, z0 = -18, x1 = -70, z1 = 14, y = 0;
  static bool contains(num x, num z) => x >= x0 && x < x1 && z >= z0 && z < z1;
}

/// Límites absolutos de la cuadrícula (los finales, excluidos).
abstract final class Grid {
  static const x0 = -104, y0 = -2, z0 = -72, x1 = 72, y1 = 30, z1 = 72;
  static bool contains(int x, int y, int z) => x >= x0 && x < x1 && y >= y0 && y < y1 && z >= z0 && z < z1;
}

const maxBlocks = 12000;
const maxFurniture = 250;
