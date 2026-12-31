import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../color.dart';
import '../mesh_upload.dart';

/// Parte de un mueble con su propio punto de giro: una hoja de puerta, un pez, el fuego… La principal no tiene nombre.
class FurniturePart {
  FurniturePart._(this.name, this.pivot, this._pieces);
  final String name;
  final Vector3 pivot;
  final List<(String material, MeshData data)> _pieces;

  /// Solo se ven con el mueble encendido.
  late final bool onlyOn = name == 'water' || name == 'fire' || name.startsWith('note');

  /// El agua no cambia de sitio (fluye en su sombreador): se funde con lo fijo.
  bool get moves => name.isNotEmpty && name != 'water';
}

/// Lo que no se mueve de un grupo de muebles, junto: a lo sumo tres llamadas de dibujo.
class StillMeshes {
  final solid = MeshMerger(), glass = MeshMerger(), water = MeshMerger();
}

/// Modelos de assets/models/furniture.glb troceados por material. Quien dibuja decide cómo juntarlos.
class FurnitureModels {
  FurnitureModels._(this._parts);
  final Map<String, List<FurniturePart>> _parts;
  final _moving = <(String, String, int), MeshGeometry>{};
  final _screens = <String, MeshGeometry?>{};

  static final _white = Vector4.all(1), _bulbOff = Vector4(0.38, 0.38, 0.38, 1), _bulbOn = Vector4(1.55, 1.55, 1.55, 1), _screenOff = linear('#10131f');

  static Future<FurnitureModels> load() async {
    final root = await loadScene('assets/models/furniture.glb');
    return FurnitureModels._({for (final f in furniture) f.id: _split(f.id, root.getChildByName(f.id)!)});
  }

  static List<FurniturePart> _split(String id, Node top) => [
    FurniturePart._('', Vector3.zero(), _pieces(top)),
    for (final n in top.children) FurniturePart._(n.name.substring(id.length + 2), n.position.clone(), _pieces(n)),
  ];

  static List<(String, MeshData)> _pieces(Node n) => [
    for (final p in n.mesh?.primitives ?? const <MeshPrimitive>[]) (p.material.name, p.geometry.extractMeshData()),
  ];

  Iterable<FurniturePart> movingParts(String id) => _parts[id]!.where((p) => p.moves);

  static Vector4 _paint(String material, Vector4 tint, bool on) => switch (material) {
    'Tint' => tint,
    'TintGlow' => on ? Vector4(tint.x * 1.55, tint.y * 1.55, tint.z * 1.55, 1) : tint,
    'Glow' => on ? _bulbOn : _bulbOff,
    'Screen' => _screenOff,
    _ => _white,
  };

  /// Añade a [out] lo que no se mueve de un mueble, ya en su sitio. Una pantalla encendida se deja fuera: se dibuja aparte.
  void addStill(Placed p, StillMeshes out, {required bool on}) {
    final tint = rgbLinear(p.color), turn = Matrix4.rotationY(p.rot * math.pi / 2);
    for (final part in _parts[p.id]!) {
      if (part.moves || part.onlyOn && !on) continue;
      final at = turn.transformed3(part.pivot);
      for (final (material, data) in part._pieces) {
        if (material == 'Screen' && on) continue;
        final into = switch (material) {
          'Glass' => out.glass,
          'Water' => out.water,
          _ => out.solid,
        };
        into.add(data, _paint(material, tint, on), x: p.x + at.x, y: p.y + at.y, z: p.z + at.z, rot: p.rot);
      }
    }
  }

  /// Malla de una parte móvil de ese color, compartida entre muebles iguales.
  MeshGeometry moving(String id, FurniturePart part, int color) => _moving.putIfAbsent((id, part.name, color), () {
    final m = MeshMerger(), tint = rgbLinear(color);
    for (final (material, data) in part._pieces) {
      m.add(data, _paint(material, tint, true));
    }
    return m.build()!;
  });

  /// Pantalla con coordenadas 0..1 desde abajo a la izquierda, o null si el mueble no tiene.
  MeshGeometry? screen(String id) => _screens.putIfAbsent(id, () {
    for (final (material, data) in _parts[id]!.first._pieces) {
      if (material == 'Screen') return _withScreenUv(data);
    }
    return null;
  });

  static MeshGeometry _withScreenUv(MeshData d) {
    final p = d.positions, uv = Float32List(d.vertexCount * 2);
    var x0 = double.infinity, x1 = double.negativeInfinity, y0 = x0, y1 = x1;
    for (var i = 0; i < d.vertexCount * 3; i += 3) {
      x0 = math.min(x0, p[i]);
      x1 = math.max(x1, p[i]);
      y0 = math.min(y0, p[i + 1]);
      y1 = math.max(y1, p[i + 1]);
    }
    for (var i = 0; i < d.vertexCount; i++) {
      uv[i * 2] = (p[i * 3] - x0) / (x1 - x0);
      uv[i * 2 + 1] = (p[i * 3 + 1] - y0) / (y1 - y0);
    }
    return MeshGeometry.fromArrays(positions: p, normals: d.normals, texCoords: uv, indices: d.indices, retainCpuData: false);
  }

  /// El mueble entero en una pieza, para la vista previa.
  MeshGeometry whole(String id, int color) {
    final m = MeshMerger(), tint = rgbLinear(color);
    for (final part in _parts[id]!) {
      if (part.onlyOn) continue;
      for (final (material, data) in part._pieces) {
        m.add(data, _paint(material, tint, false), x: part.pivot.x, y: part.pivot.y, z: part.pivot.z);
      }
    }
    return m.build()!;
  }
}
