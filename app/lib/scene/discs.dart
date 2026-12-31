import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import 'materials.dart';

/// Manchas redondas que se desvanecen hacia el borde, pegadas al suelo: sombras de personajes y charcos de luz.
/// Una sola malla repetida para todas.
class Discs {
  Discs(Materials materials, this.count, {double opacity = 0.5})
    : _mesh = InstancedMesh(geometry: _disc(opacity), material: materials.matte(translucent: true, glow: 1)) {
    for (var i = 0; i < count; i++) {
      _mesh.addInstance(Matrix4.zero());
    }
    node = Node(name: 'manchas')
      ..addComponent(InstancedMeshComponent(_mesh))
      ..shadowCastingMode = ShadowCastingMode.off;
  }

  final int count;
  final InstancedMesh _mesh;
  final _m = Matrix4.zero();
  late final Node node;

  void set(int i, double x, double y, double z, double radius) =>
      _mesh.setInstanceTransform(i, _m..setValues(radius, 0, 0, 0, 0, 1, 0, 0, 0, 0, radius, 0, x, y, z, 1));
  void tint(int i, Vector4 color) => _mesh.setInstanceColor(i, color);
  void hide(int i) => _mesh.setInstanceTransform(i, _m..setZero());

  static MeshGeometry _disc(double opacity) {
    const sides = 20;
    final pos = Float32List((sides + 1) * 3),
        nor = Float32List((sides + 1) * 3),
        col = Float32List((sides + 1) * 4)..fillRange(0, (sides + 1) * 4, 1),
        ix = <int>[];
    for (var i = 0; i <= sides; i++) {
      nor[i * 3 + 1] = 1;
      if (i == sides) continue;
      final a = i / sides * math.pi * 2;
      pos[i * 3] = math.cos(a);
      pos[i * 3 + 2] = math.sin(a);
      col[i * 4 + 3] = 0;
      ix.addAll([sides, (i + 1) % sides, i]);
    }
    col[sides * 4 + 3] = opacity;
    return MeshGeometry.fromArrays(positions: pos, normals: nor, colors: col, indices: ix);
  }
}

/// Sombra redonda bajo los personajes, para los aparatos sin sombras proyectadas.
class BlobShadows extends Discs {
  BlobShadows(super.materials, super.count) {
    for (var i = 0; i < count; i++) {
      tint(i, Vector4(0, 0, 0, 1));
    }
  }

  /// [height] = metros entre los pies y el suelo: cuanto más alto, más pequeña.
  void cast(int i, double x, double ground, double z, double height) => set(i, x, ground + 0.03, z, (0.62 - height * 0.07).clamp(0.0, 0.62));
}
