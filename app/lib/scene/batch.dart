import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

/// Copias de una malla que se colocan de una en una sin reservar memoria: una sola llamada de dibujo.
class Batch {
  Batch(this.name, Geometry geometry, Material material, {bool shadows = true, bool still = false})
    : _mesh = InstancedMesh(geometry: geometry, material: material) {
    node = Node(name: name)
      ..addComponent(InstancedMeshComponent(_mesh))
      ..shadowStatic = still;
    if (!shadows) node.shadowCastingMode = ShadowCastingMode.off;
  }

  final String name;
  final InstancedMesh _mesh;
  final _m = Matrix4.zero();
  late final Node node;
  int get length => _mesh.instanceCount;

  int add(double x, double y, double z, {double yaw = 0, double sx = 1, double? sy, double? sz, Vector4? color}) =>
      _mesh.addInstance(_set(x, y, z, yaw, sx, sy ?? sx, sz ?? sx).clone(), color: color);

  void place(int i, double x, double y, double z, {double yaw = 0, double sx = 1, double? sy, double? sz}) =>
      _mesh.setInstanceTransform(i, _set(x, y, z, yaw, sx, sy ?? sx, sz ?? sx));

  void hide(int i) => _mesh.setInstanceTransform(i, _m..setZero());
  void tint(int i, Vector4 color) => _mesh.setInstanceColor(i, color);
  void clear() => _mesh.clearInstances();

  Matrix4 _set(double x, double y, double z, double yaw, double sx, double sy, double sz) {
    final c = math.cos(yaw), s = math.sin(yaw);
    return _m..setValues(c * sx, 0, -s * sx, 0, 0, sy, 0, 0, s * sz, 0, c * sz, 0, x, y, z, 1);
  }
}
