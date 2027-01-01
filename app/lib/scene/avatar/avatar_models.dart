import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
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

  /// Normales suavizadas para la luz, calculadas la primera vez que hacen falta.
  Float32List? calm;
}

/// Accesorio: trozos fijos y partes que se mueven colgadas de un punto (alas, capa, melena).
class Accessory {
  Accessory._(this._still, this.moving);
  final List<_Piece> _still;
  final List<MovingPart> moving;
}

class MovingPart {
  MovingPart._(this.name, this.at, this._pieces);

  /// cloth (capa), L y R (alas), flame (llama) o mane (melena).
  final String name;
  final Vector3 at;
  final List<_Piece> _pieces;
}

/// Junta los trozos de una parte del cuerpo: lo opaco en una malla, con su contorno, y los cristales en otra.
class PieceMerger {
  PieceMerger({this.outline = true});

  /// Contorno de dibujo: dobla los triángulos, así que los vecinos de los aparatos modestos no lo llevan.
  final bool outline;
  static const _line = 0.0042;
  final _solid = MeshMerger(), _glass = MeshMerger();

  void _add(List<_Piece> pieces, Vector4? Function(String material) paint, {Float32List? Function(_Piece)? normals}) {
    for (final p in pieces) {
      if (p.material == 'Face') continue;
      final color = paint(p.material) ?? p.color, glass = p.material == 'Glass';
      final uv = switch (p.material) {
        'Shirt' => AvatarSheet.shirtUv,
        'Hair' => AvatarSheet.hairUv,
        _ => _white,
      };
      (glass ? _glass : _solid).add(p.data, color, uv: uv, normals: normals?.call(p));
      if (outline && !glass) {
        final ink = Vector4(color.x * 0.16 + 0.018, color.y * 0.12 + 0.008, color.z * 0.16 + 0.020, 1);
        _solid.add(p.data, ink, uv: _white, swell: _line);
      }
    }
  }

  static Offset _white(double u, double v) => AvatarSheet.white;

  /// Añade un accesorio con su color de tinte.
  void add(Accessory? a, int rgb) {
    if (a != null) _add(a._still, tinted(rgb));
  }

  void addMoving(MovingPart part, int rgb) => _add(part._pieces, tinted(rgb));

  static Vector4? Function(String) tinted(int rgb) {
    final c = rgbLinear(rgb), dark = _shade(c), hair = c.scaled(1 / AvatarSheet.hairBase)..w = 1;
    return (m) => switch (m) {
      'Tint' => c,
      'TintDark' => dark,
      'Hair' => hair,
      _ => null,
    };
  }

  static Vector4 _shade(Vector4 c) => Vector4(c.x * 0.55, c.y * 0.55, c.z * 0.55, 1);

  MeshGeometry? get solid => _solid.build();
  MeshGeometry? get glass => _glass.build();
}

/// Modelos del personaje, cargados una vez y compartidos por todos los que hay en la isla.
class AvatarModels {
  AvatarModels._(this._materials, this._body, this.pivots, this._accessories, this._faces)
    : glass = _materials.matte(translucent: true),
      flame = _materials.matte(glow: 1);

  /// De qué parte cuelga cada una; las que faltan, de la cadera.
  static const parents = {
    Joint.head: Joint.torso,
    Joint.armL: Joint.torso,
    Joint.armR: Joint.torso,
    Joint.foreL: Joint.armL,
    Joint.foreR: Joint.armR,
    Joint.shinL: Joint.legL,
    Joint.shinR: Joint.legR,
  };

  static String _node(Joint j) => j.name[0].toUpperCase() + j.name.substring(1);

  /// Versión del pelo que cabe bajo cada sombrero; sin sombrero, 'free'.
  static const _hairUnder = {
    'hat_cap': 'cover',
    'hat_beanie': 'cover',
    'hat_wizard': 'cover',
    'hat_pirate': 'cover',
    'hat_builder': 'cover',
    'hat_explorer': 'cover',
    'hat_aviator': 'cover',
    'hat_knight': 'cover',
    'hat_mushroom': 'cover',
    'hat_horns': 'band',
    'hat_dragon': 'cover',
    'hat_tiara': 'band',
    'hat_earmuffs': 'band',
    'hat_helmet': 'helmet',
    'hat_crown': 'band',
    'hat_cat': 'band',
    'hat_bunny': 'band',
    'hat_headphones': 'band',
    'hat_flowers': 'band',
    'hat_unicorn': 'band',
  };

  final Materials _materials;
  final Map<String, List<_Piece>> _body;

  /// Punto de giro de cada parte, respecto a [parents].
  final Map<Joint, Vector3> pivots;
  final Map<String, Accessory> _accessories;

  /// La cara es la misma malla con dos encuadres de la hoja, ojos abiertos y cerrados; una por cabeza.
  final Map<String, (MeshGeometry open, MeshGeometry closed)> _faces;
  final Material glass, flame;

  static Future<AvatarModels> load(Materials materials) async {
    final (avatar, hair, extras) = await (
      loadScene('assets/models/avatar.glb'),
      loadScene('assets/models/hair.glb'),
      loadScene('assets/models/accessories.glb'),
    ).wait;
    final body = {for (final n in _tops(avatar)) n.name: n};
    return AvatarModels._(
      materials,
      body.map((name, n) => MapEntry(name, _pieces(n))),
      {for (final j in Joint.values) j: body[_node(j)]!.position.clone()},
      {for (final n in _tops(hair).followedBy(_tops(extras))) ..._accessory(n)},
      {
        for (final head in const ['Head', 'HeadMan'])
          if (body[head]!.mesh!.primitives.firstWhere((p) => p.material.name == 'Face').geometry.extractMeshData() case final d)
            head: (_face(d, closed: false), _face(d, closed: true)),
      },
    );
  }

  /// El cargador puede envolver los nodos raíz: baja hasta donde están los accesorios.
  static Iterable<Node> _tops(Node n) => n.children.length == 1 ? _tops(n.children.first) : n.children;

  static List<_Piece> _pieces(Node n) => [for (final p in n.mesh?.primitives ?? const <MeshPrimitive>[]) _Piece(p)];

  static Map<String, Accessory> _accessory(Node top) {
    // El pelo trae una versión por tipo de sombrero y, el largo, una melena que se mueve sola.
    if (top.name.startsWith('hair_')) {
      Node? child(String kind) => top.getChildByName('${top.name}_$kind');
      final mane = child('mane'), low = child('low') ?? mane;
      List<MovingPart> flowing(Node? at) => [if (mane != null) MovingPart._('mane', at!.position.clone(), _pieces(mane))];
      return {
        for (final (kind, moving) in [('free', flowing(mane)), ('band', flowing(low)), ('cover', flowing(low)), ('helmet', const <MovingPart>[])])
          '${top.name}_$kind': Accessory._(_pieces(child(kind)!), moving),
      };
    }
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
    return MeshGeometry.fromArrays(positions: d.positions, normals: _calm(d.normals!), texCoords: uv, indices: d.indices, retainCpuData: false);
  }

  /// Normales de la cabeza inclinadas hacia la frente: la sombra no parte la cara en dos.
  static Float32List _calm(Float32List n) {
    final out = Float32List(n.length);
    for (var i = 0; i < n.length; i += 3) {
      final x = n[i] * 0.7, y = n[i + 1] * 0.7 + 0.45, z = n[i + 2] * 0.7 + 0.25, k = 1 / math.sqrt(x * x + y * y + z * z);
      out[i] = x * k;
      out[i + 1] = y * k;
      out[i + 2] = z * k;
    }
    return out;
  }

  static String _head(AvatarLook look) => look.isMan ? 'HeadMan' : 'Head';
  MeshGeometry face(AvatarLook look, {required bool closed}) => closed ? _faces[_head(look)]!.$2 : _faces[_head(look)]!.$1;

  Accessory? hair(AvatarLook look) => _accessories['${look.hair}_${_hairUnder[look.hat] ?? 'free'}'];
  Accessory? operator [](String id) => _accessories[id];

  /// Qué piezas forman una parte del cuerpo según lo que lleve de cintura para abajo.
  static List<String> _wearing(Joint j, AvatarLook look) => switch (j) {
    Joint.head => [_head(look), if (look.isMan && look.beard != 'none') look.beard],
    Joint.torso => const ['Torso', 'Hips'],
    Joint.legL || Joint.legR => [
      switch (look.bottom) {
        'pants' => 'ThighPants',
        'shorts' => 'ThighShort',
        _ => 'ThighBare',
      },
    ],
    Joint.shinL || Joint.shinR => [look.bottom == 'pants' ? 'ShinPants' : 'ShinBare'],
    _ => [_node(j)],
  };

  /// Parte del cuerpo con sus colores, lista para añadirle accesorios.
  PieceMerger body(Joint j, AvatarLook look, {required bool outline}) {
    final m = PieceMerger(outline: outline), paint = _clothes(look);
    for (final name in _wearing(j, look)) {
      m._add(_body[name]!, paint, normals: name.startsWith('Head') ? (p) => p.calm ??= _calm(p.data.normals!) : null);
    }
    return m;
  }

  /// La falda, de pie o sentada; null con pantalón.
  PieceMerger? skirt(AvatarLook look, {required bool sitting, required bool outline}) {
    final pieces = _body[sitting ? '${look.bottom}_sit' : look.bottom];
    return pieces == null ? null : (PieceMerger(outline: outline).._add(pieces, _clothes(look)));
  }

  static Vector4? Function(String) _clothes(AvatarLook look) {
    final hair = PieceMerger.tinted(look.hairColor)('Hair'),
        skin = rgbLinear(look.skinColor),
        pants = rgbLinear(look.pantsColor),
        shoes = rgbLinear(look.shoesColor),
        white = Vector4.all(1);
    return (m) => switch (m) {
      'Skin' => skin,
      'Hair' => hair,
      'Pants' => pants,
      'PantsDark' => PieceMerger._shade(pants),
      'Shoes' => shoes,
      'Shirt' => white,
      _ => null,
    };
  }

  /// Material propio de un personaje: su hoja dibujada.
  Material sheet(Texture2D map) => _materials.toon(map);
  void setSheet(Material m, Texture2D map) => _materials.setMap(m, map);
}
