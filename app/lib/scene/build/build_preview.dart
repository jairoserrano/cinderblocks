import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../furniture/furniture_models.dart';
import '../materials.dart';
import '../visual.dart';
import '../voxel/voxel_view.dart';

/// Muestra qué pasaría al construir: la pieza en verde si cabe, en rojo si no, y una caja sobre lo que se quitaría.
class BuildPreview extends Visual {
  BuildPreview(this._plan, this._voxels, this._furniture, Materials materials)
    : _materials = materials,
      _block = materials.matte(map: _voxels.map, translucent: true),
      _piece = materials.matte(translucent: true),
      _erase = Node(
        name: 'quitar',
        mesh: Mesh(CuboidGeometry(Vector3.all(1)), materials.matte(translucent: true, glow: 1, color: Vector4(1, 0.08, 0.12, 0.45))),
      ) {
    node
      ..addAll([_ghost, _erase])
      ..shadowCastingMode = ShadowCastingMode.off;
    _erase.shadowCastingMode = _ghost.shadowCastingMode = ShadowCastingMode.off;
  }

  final BuildPlan _plan;
  final VoxelView _voxels;
  final FurnitureModels _furniture;
  final Materials _materials;
  final Material _block, _piece;
  final Node _ghost = Node(name: 'pieza'), _erase;
  @override
  final Node node = Node(name: 'vista previa')..visible = false;
  final _shapes = <Object, MeshGeometry>{};
  Object? _shown;
  bool? _valid;
  double _time = 0;

  static final _good = Vector4(0.55, 1.25, 0.75, 0.72), _bad = Vector4(1.5, 0.35, 0.4, 0.66);

  void hide() => node.visible = false;

  @override
  void update(double dt) {
    _time += dt;
    final p = _plan, piece = p.kind == PlanKind.block || p.kind == PlanKind.furniture;
    node.visible = p.kind != PlanKind.none;
    _ghost.visible = piece;
    _erase.visible = p.kind == PlanKind.remove;
    if (p.kind == PlanKind.remove) {
      final b = p.box, grow = 0.05 + 0.02 * math.sin(_time * 6);
      _erase.localTransform = Matrix4.diagonal3Values(b.x1 - b.x0 + grow, b.y1 - b.y0 + grow, b.z1 - b.z0 + grow)
        ..setTranslationRaw((b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, (b.z0 + b.z1) / 2);
    }
    if (!piece) return;
    final block = p.kind == PlanKind.block, key = block ? (p.id, p.rot) : (p.id, p.color);
    if (key != _shown) {
      _shown = key;
      _ghost.mesh = Mesh(_shapes[key] ??= block ? _voxels.shape(blocks[blockIndex(p.id)], p.rot) : _furniture.whole(p.id, p.color), block ? _block : _piece);
    }
    final ok = p.error == null;
    if (ok != _valid) {
      _valid = ok;
      _materials
        ..setColor(_block, ok ? _good : _bad)
        ..setColor(_piece, ok ? _good : _bad);
    }
    _ghost.localTransform = block
        ? Matrix4.translationValues(p.cell.x + 0.5, p.cell.y + 0.5, p.cell.z + 0.5)
        : (Matrix4.rotationY(p.rot * math.pi / 2)..setTranslationRaw(p.x, p.y, p.z));
  }
}
