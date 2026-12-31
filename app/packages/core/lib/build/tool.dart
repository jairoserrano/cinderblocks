/// Con qué se está construyendo.
sealed class Tool {
  const Tool();
}

class BlockTool extends Tool {
  const BlockTool(this.id);
  final String id;
  @override
  bool operator ==(Object other) => other is BlockTool && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

class FurnitureTool extends Tool {
  const FurnitureTool(this.id, this.color);
  final String id;
  final int color;
  @override
  bool operator ==(Object other) => other is FurnitureTool && other.id == id && other.color == color;
  @override
  int get hashCode => Object.hash(id, color);
}

class RemoveTool extends Tool {
  const RemoveTool();
}
