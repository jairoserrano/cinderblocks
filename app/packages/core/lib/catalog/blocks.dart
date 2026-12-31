/// Bloques para construir. El orden define el código guardado: añadir siempre al final.
enum BlockShape { cube, slab, stairs }

enum BlockCategory {
  natural('Naturaleza'),
  casa('Casa'),
  color('Colores'),
  especial('Especiales');

  const BlockCategory(this.label);
  final String label;
}

class BlockDef {
  const BlockDef(this.id, this.label, this.category, {this.shape = BlockShape.cube, this.glass = false, this.glow = false, this.liquid = false});
  final String id, label;
  final BlockCategory category;
  final BlockShape shape;

  /// Transparente: no tapa las caras de sus vecinos.
  final bool glass;

  /// Brilla con luz propia.
  final bool glow;

  /// No se pisa: se nada.
  final bool liquid;
}

const blocks = <BlockDef>[
  BlockDef('grass', 'Pasto', BlockCategory.natural),
  BlockDef('dirt', 'Tierra', BlockCategory.natural),
  BlockDef('stone', 'Piedra', BlockCategory.natural),
  BlockDef('sand', 'Arena', BlockCategory.natural),
  BlockDef('log', 'Tronco', BlockCategory.natural),
  BlockDef('leaves', 'Hojas', BlockCategory.natural),
  BlockDef('snow', 'Nieve', BlockCategory.natural),
  BlockDef('water_ice', 'Agua', BlockCategory.natural, glass: true, liquid: true),
  BlockDef('planks', 'Madera clara', BlockCategory.casa),
  BlockDef('planks_dark', 'Madera oscura', BlockCategory.casa),
  BlockDef('brick', 'Ladrillo', BlockCategory.casa),
  BlockDef('cobble', 'Adoquín', BlockCategory.casa),
  BlockDef('marble', 'Mármol', BlockCategory.casa),
  BlockDef('tiles', 'Baldosa', BlockCategory.casa),
  BlockDef('glass', 'Vidrio', BlockCategory.casa, glass: true),
  BlockDef('roof_red', 'Teja roja', BlockCategory.casa),
  BlockDef('roof_blue', 'Teja azul', BlockCategory.casa),
  BlockDef('white', 'Blanco', BlockCategory.color),
  BlockDef('black', 'Negro', BlockCategory.color),
  BlockDef('red', 'Rojo', BlockCategory.color),
  BlockDef('orange', 'Naranja', BlockCategory.color),
  BlockDef('yellow', 'Amarillo', BlockCategory.color),
  BlockDef('green', 'Verde', BlockCategory.color),
  BlockDef('cyan', 'Turquesa', BlockCategory.color),
  BlockDef('blue', 'Azul', BlockCategory.color),
  BlockDef('purple', 'Morado', BlockCategory.color),
  BlockDef('pink', 'Rosa', BlockCategory.color),
  BlockDef('lamp', 'Luz cálida', BlockCategory.especial, glow: true),
  BlockDef('crystal', 'Cristal', BlockCategory.especial, glass: true, glow: true),
  BlockDef('rainbow', 'Arcoíris', BlockCategory.especial),
  BlockDef('gold', 'Oro', BlockCategory.especial),
  BlockDef('cloud', 'Nube', BlockCategory.especial),
  BlockDef('planks_slab', 'Losa de madera', BlockCategory.casa, shape: BlockShape.slab),
  BlockDef('stone_slab', 'Losa de piedra', BlockCategory.casa, shape: BlockShape.slab),
  BlockDef('planks_stairs', 'Escalera de madera', BlockCategory.casa, shape: BlockShape.stairs),
  BlockDef('stone_stairs', 'Escalera de piedra', BlockCategory.casa, shape: BlockShape.stairs),
  BlockDef('roof_red_stairs', 'Techo rojo inclinado', BlockCategory.casa, shape: BlockShape.stairs),
  BlockDef('roof_blue_stairs', 'Techo azul inclinado', BlockCategory.casa, shape: BlockShape.stairs),
  BlockDef('ice', 'Hielo', BlockCategory.natural, glass: true),
];

/// Posición en [blocks], o -1.
int blockIndex(String id) => _index[id] ?? -1;
final _index = {for (var i = 0; i < blocks.length; i++) blocks[i].id: i};

BlockShape? blockShape(String? id) => switch (_index[id]) {
  final i? => blocks[i].shape,
  null => null,
};
