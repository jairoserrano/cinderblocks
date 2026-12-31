import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../materials.dart';
import '../mesh_upload.dart';
import '../visual.dart';

/// Dibuja los bloques: una malla opaca y otra translúcida por trozo. Rehace solo los trozos que cambiaron.
class VoxelView extends Visual {
  VoxelView._(this.grid, this.mesher, this.map, this._solid, this._clear);

  final VoxelGrid grid;

  final ChunkMesher mesher;
  final Texture2D map;
  final Material _solid, _clear;
  @override
  final Node node = Node(name: 'bloques');
  final _chunks = <int, (Node, Node)>{};
  final _pops = <(Node, double)>[];
  final _clock = Stopwatch()..start();

  static const _budget = 4, _popTime = 0.22;

  static Future<VoxelView> load(VoxelGrid grid, Materials materials) async {
    final (json, map) = await (rootBundle.loadString('assets/world/blocks.json'), Texture2D.fromAsset('assets/textures/blocks.webp')).wait;
    return VoxelView._(
      grid,
      ChunkMesher(BlockAtlas.fromJson(jsonDecode(json) as Map<String, Object?>)),
      map,
      materials.matte(map: map),
      materials.matte(map: map, translucent: true),
    );
  }

  /// Trozos a la espera: mientras queden, la pantalla de carga no debería irse.
  bool get busy => grid.dirty.isNotEmpty;

  @override
  void update(double dt) {
    for (var i = _pops.length - 1; i >= 0; i--) {
      final (n, t) = _pops[i];
      final k = t + dt / _popTime;
      if (k >= 1) {
        n.detach();
        _pops.removeAt(i);
      } else {
        _pops[i] = (n, k);
        final s = 1.002 + 0.16 * math.sin(math.pi * k) * (1 - k);
        n.scale = Vector3.all(s);
      }
    }
    if (grid.dirty.isEmpty) return;
    for (final p in grid.placed) {
      _pop(p);
    }
    grid.placed.clear();
    // Lo editado a mano se ve en el mismo frame; una casa entera se reparte entre varios.
    final end = _clock.elapsedMilliseconds + _budget;
    while (grid.dirty.isNotEmpty) {
      final chunk = grid.dirty.first;
      grid.dirty.remove(chunk);
      _rebuild(chunk);
      if (_clock.elapsedMilliseconds >= end) break;
    }
  }

  void _rebuild(int chunk) {
    final (solid, clear) = mesher.build(grid, chunk);
    final nodes = _chunks[chunk] ??= _nodes(chunk);
    nodes.$1.mesh = solid.isEmpty ? null : Mesh(upload(solid), _solid);
    nodes.$2.mesh = clear.isEmpty ? null : Mesh(upload(clear), _clear);
  }

  (Node, Node) _nodes(int chunk) {
    final (x, y, z) = VoxelGrid.origin(chunk);
    final at = Vector3(x.toDouble(), y.toDouble(), z.toDouble());
    final solid = Node(name: 'trozo $chunk')..position = at, clear = Node(name: 'vidrio $chunk')..position = at;
    clear.shadowCastingMode = ShadowCastingMode.off;
    node.addAll([solid, clear]);
    return (solid, clear);
  }

  /// Copia del bloque recién puesto que se infla un instante sobre el real.
  void _pop(BlockPos p) {
    final cell = grid.get(p.x, p.y, p.z);
    if (cell == null || _pops.length > 8) return;
    final def = blocks[blockIndex(cell.id)];
    final n = Node(name: 'nuevo', mesh: Mesh(shape(def, cell.rot), def.glass ? _clear : _solid))
      ..position = Vector3(p.x + 0.5, p.y + 0.5, p.z + 0.5)
      ..shadowCastingMode = ShadowCastingMode.off;
    node.add(n);
    _pops.add((n, 0));
  }

  /// Un bloque suelto, centrado en su origen.
  MeshGeometry shape(BlockDef def, int rot) => upload(mesher.single(def, rot));
}
