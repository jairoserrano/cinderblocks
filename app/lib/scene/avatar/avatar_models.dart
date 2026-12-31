import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:flutter_scene/scene.dart';
import 'package:iriblocks_core/iriblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../color.dart';
import '../materials.dart';
import '../mesh_upload.dart';
import 'avatar_painter.dart';

/// Trozo de un modelo que lleva un solo material.
class _Piece {
  _Piece(MeshPrimitive p)
    : data = p.geometry.extractMeshData(),
      material = p.material.name,
      color = p.material is PhysicallyBasedMaterial ? (p.material as PhysicallyBasedMaterial).baseColorFactor : Vector4.all(1);
  final MeshData data;
  final String material;
  final Vector4 color;
}

/// Accesorio: trozos fijos y, en los de la espalda, partes que se mueven colgadas de un punto.
class Accessory {
  Accessory._(this._still, this.moving);
  final List<_Piece> _still;
  final List<MovingPart> moving;
}

class MovingPart {
  MovingPart._(this.name, this.at, this._pieces);

  /// cloth (capa), L y R (alas) o flame (llama).
  final String name;
  final Vector3 at;
  final List<_Piece> _pieces;
}

/// Junta los trozos de una parte del cuerpo: lo opaco en una malla y los cristales en otra.
class PieceMerger {
  final _solid = MeshMerger(), _glass = MeshMerger();

  void _add(List<_Piece> pieces, Vector4? Function(String material) paint) {
    for (final p in pieces) {
      if (p.material == 'Face') continue;
      (p.material == 'Glass' ? _glass : _solid).add(p.data, paint(p.material) ?? p.color, uv: p.material == 'Shirt' ? AvatarSheet.shirtUv : _white);
    }
  }

  static Offset _white(double u, double v) => AvatarSheet.white;

  /// Añade un accesorio con su color de tinte.
  void add(Accessory? a, int rgb) {
    if (a != null) _add(a._still, tinted(rgb));
  }

  void addMoving(MovingPart part, int rgb) => _add(part._pieces, tinted(rgb));

  static Vector4? Function(String) tinted(int rgb) {
    final c = rgbLinear(rgb), dark = Vector4(c.x * 0.55, c.y * 0.55, c.z * 0.55, 1);
    return (m) => switch (m) {
      'Tint' => c,
      'TintDark' => dark,
      _ => null,
    };
  }

  MeshGeometry? get solid => _solid.build();
  MeshGeometry? get glass => _glass.build();
}

/// Modelos del personaje, cargados una vez y compartidos por todos los que hay en la isla.
class AvatarModels {
  AvatarModels._(this._materials, this._body, this.pivots, this._accessories, this.faceOpen, this.faceClosed)
    : glass = _materials.matte(translucent: true),
      flame = _materials.matte(glow: 1);

  static const _nodes = {Joint.torso: 'Torso', Joint.head: 'Head', Joint.armL: 'ArmL', Joint.armR: 'ArmR', Joint.legL: 'LegL', Joint.legR: 'LegR'};

  /// Versión del pelo que cabe bajo cada sombrero; sin sombrero, 'free'.
  static const _hairUnder = {
    'hat_cap': 'cover',
    'hat_beanie': 'cover',
    'hat_wizard': 'cover',
    'hat_pirate': 'cover',
    'hat_helmet': 'helmet',
    'hat_crown': 'band',
    'hat_cat': 'band',
    'hat_bunny': 'band',
    'hat_headphones': 'band',
    'hat_flowers': 'band',
    'hat_unicorn': 'band',
  };

  final Materials _materials;
  final Map<Joint, List<_Piece>> _body;

  /// Punto de giro de cada parte, respecto a su padre (la cadera o el torso).
  final Map<Joint, Vector3> pivots;
  final Map<String, Accessory> _accessories;

  /// La cara es la misma malla con dos encuadres de la hoja: ojos abiertos y cerrados.
  final MeshGeometry faceOpen, faceClosed;
  final Material glass, flame;

  static Future<AvatarModels> load(Materials materials) async {
    final (avatar, extras) = await (loadScene('assets/models/avatar.glb'), loadScene('assets/models/accessories.glb')).wait;
    final nodes = {for (final e in _nodes.entries) e.key: avatar.getChildByName(e.value)!};
    final face = nodes[Joint.head]!.mesh!.primitives.firstWhere((p) => p.material.name == 'Face').geometry.extractMeshData();
    return AvatarModels._(
      materials,
      nodes.map((j, n) => MapEntry(j, _pieces(n))),
      nodes.map((j, n) => MapEntry(j, n.position.clone())),
      {for (final n in _tops(extras)) ..._accessory(n)},
      _face(face, closed: false),
      _face(face, closed: true),
    );
  }

  /// El cargador puede envolver los nodos raíz: baja hasta donde están los accesorios.
  static Iterable<Node> _tops(Node n) => n.children.length == 1 ? _tops(n.children.first) : n.children;

  static List<_Piece> _pieces(Node n) => [for (final p in n.mesh?.primitives ?? const <MeshPrimitive>[]) _Piece(p)];

  static Map<String, Accessory> _accessory(Node top) {
    // El pelo trae una versión por tipo de sombrero; el resto es un accesorio con partes.
    if (top.name.startsWith('hair_')) return {for (final n in top.children) n.name: Accessory._(_pieces(n), const [])};
    final still = [..._pieces(top)], moving = <MovingPart>[];
    for (final n in top.children) {
      final kind = n.name.substring(n.name.lastIndexOf('_') + 1);
      if (const {'cloth', 'L', 'R', 'flame'}.contains(kind)) {
        moving.add(MovingPart._(kind, n.position.clone(), _pieces(n)));
      } else {
        still.addAll(_pieces(n));
      }
    }
    return {top.name: Accessory._(still, moving)};
  }

  static MeshGeometry _face(MeshData d, {required bool closed}) {
    final uv = Float32List(d.vertexCount * 2);
    for (var i = 0; i < d.vertexCount; i++) {
      final at = AvatarSheet.faceUv(d.texCoords![i * 2], d.texCoords![i * 2 + 1], closed: closed);
      uv[i * 2] = at.dx;
      uv[i * 2 + 1] = at.dy;
    }
    return MeshGeometry.fromArrays(positions: d.positions, normals: d.normals, texCoords: uv, indices: d.indices, retainCpuData: false);
  }

  Accessory? hair(AvatarLook look) => _accessories['${look.hair}_${_hairUnder[look.hat] ?? 'free'}'];
  Accessory? operator [](String id) => _accessories[id];

  /// Parte del cuerpo con sus colores, lista para añadirle accesorios.
  PieceMerger body(Joint j, AvatarLook look) {
    final skin = rgbLinear(look.skinColor), pants = rgbLinear(look.pantsColor), shoes = rgbLinear(look.shoesColor), white = Vector4.all(1);
    return PieceMerger().._add(
      _body[j]!,
      (m) => switch (m) {
        'Skin' => skin,
        'Pants' => pants,
        'Shoes' => shoes,
        'Shirt' => white,
        _ => null,
      },
    );
  }

  /// Material propio de un personaje: su hoja dibujada.
  Material sheet(Texture2D map) => _materials.matte(map: map);
  void setSheet(Material m, Texture2D map) => _materials.setMap(m, map);
}
