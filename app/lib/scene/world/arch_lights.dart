import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../color.dart';
import '../materials.dart';
import '../mesh_upload.dart';

/// Franjas del Arco que se encienden al avanzar la historia; apagado, el arco se ve gris azulado.
class ArchLights {
  ArchLights(this._arch, Vector3 at, Materials materials) : _material = materials.matte(glow: 1) {
    node.position = at;
  }

  static final _colors = [
    for (final c in const ['#ff4b62', '#ff9130', '#ffd52e', '#6fe84a', '#2ce0e4', '#3f86ff', '#a565ff']) linear(c),
  ];
  static final _off = linear('#6d7092');
  static int get bands => _colors.length;

  final InstancedMesh _arch;
  final Material _material;
  final node = Node(name: 'luces del arco')..shadowCastingMode = ShadowCastingMode.off;
  int _lit = -1;

  /// [lit] = un bit por franja, la 0 es la de fuera.
  void light(int lit) {
    if (lit == _lit) return;
    _lit = lit;
    final q = QuadBuffer(bands * 56);
    var on = 0;
    for (var b = 0; b < bands; b++) {
      if (lit >> b & 1 == 0) continue;
      on++;
      _band(q, b);
    }
    node.mesh = on == 0 ? null : Mesh(upload(q.build()), _material);
    final k = on / bands;
    _arch.setInstanceColor(0, Vector4(lerp(_off.x, 1, k), lerp(_off.y, 1, k), lerp(_off.z, 1, k), 1));
  }

  static void _band(QuadBuffer q, int b) {
    const steps = 28;
    final ro = 5 - b * 0.27 - 0.03, ri = 5 - (b + 1) * 0.27 + 0.03, depth = (1.3 - (b - 3).abs() * 0.12) / 2 + 0.012, c = _colors[b];
    for (final side in const [1.0, -1.0]) {
      for (var k = 0; k < steps; k++) {
        // Por delante se recorre en un sentido y por detrás en el otro, para que ambas caras miren hacia fuera.
        final a0 = math.pi * (side > 0 ? k : k + 1) / steps, a1 = math.pi * (side > 0 ? k + 1 : k) / steps;
        for (final (a, r) in [(a0, ri), (a0, ro), (a1, ro), (a1, ri)]) {
          q.vertex(math.cos(a) * r, 1.5 + math.sin(a) * r, depth * side, 0, 0, side, 0, 0, c.x, c.y, c.z);
        }
        q.close();
      }
    }
  }
}
