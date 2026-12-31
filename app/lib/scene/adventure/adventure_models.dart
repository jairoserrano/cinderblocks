import 'package:flutter/painting.dart' show Offset;
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../materials.dart';
import '../mesh_upload.dart';
import '../quality.dart';

/// Una pieza que gira sobre su articulación.
typedef Part = ({Mesh mesh, Vector3 at});

/// Un ser con alas. [embers] = ojos y grietas, que arden aparte; [feet] = de sus patas a su centro y [mouth] = de su centro
/// a la boca (arriba, delante), sin escalar; [trails] = deja estela en vez de soplar.
typedef WingedModel = ({Part body, Geometry embers, List<Part> wings, double feet, (double, double) mouth, bool trails});

/// Modelos de la aventura, cargados una vez.
class AdventureModels {
  AdventureModels._(this._props, this._village, this._pieces);
  final Map<String, Geometry> _props;
  final Node _village;
  final Map<String, Part> _pieces;

  static Future<AdventureModels> load(Node village, Materials materials) async {
    final (props, cats, dragon, phoenix, viper, faces) = await (
      loadScene('assets/models/adventure.glb'),
      loadScene('assets/models/cats.glb'),
      loadScene('assets/models/dragon.glb'),
      loadScene('assets/models/phoenix.glb'),
      loadScene('assets/models/viper.glb'),
      Texture2D.fromAsset('assets/textures/cats.webp'),
    ).wait;
    final painted = materials.toon(faces, cutout: true), line = materials.quality.tier != QualityTier.low;
    final pieces = <String, Part>{}, all = <String, Geometry>{};
    void collect(Node n, double swell) {
      final mesh = n.mesh;
      if (mesh != null && n.name.endsWith('_brasas')) {
        all[n.name] = mesh.primitives.first.geometry;
      } else if (mesh != null) {
        pieces[n.name] = (
          mesh: Mesh(line ? _outlined(mesh.primitives.first.geometry, swell) : mesh.primitives.first.geometry, painted),
          at: n.position.clone(),
        );
      }
      for (final c in n.children) {
        collect(c, swell);
      }
    }

    collect(cats, 0.0055);
    collect(dragon, 0.0085);
    collect(phoenix, 0.0085);
    collect(viper, 0.024);
    void names(Node n) {
      if (n.mesh case final m?) all[n.name] = m.primitives.first.geometry;
      n.children.forEach(names);
    }

    names(props);
    // El anillo se repite por decenas: va sin contorno, como los demás objetos.
    names(viper);
    return AdventureModels._(all, village, pieces);
  }

  /// El dibujo de la cara no lleva contorno: sus vértices son los únicos que no usan la casilla blanca.
  static MeshGeometry _outlined(Geometry g, double swell) {
    final d = g.extractMeshData(), ink = Vector4(0.10, 0.06, 0.10, 1);
    Offset same(double u, double v) => Offset(u, v);
    const white = Offset(3.5 / 4, 2.5 / 3);
    return (MeshMerger()
          ..add(d, Vector4.all(1), uv: same)
          ..add(d, ink, uv: (_, _) => white, swell: swell))
        .build()!;
  }

  /// Objeto repetible, de la aventura o del pueblo.
  Geometry prop(String name) => _props[name] ?? _village.getChildByName(name)!.mesh!.primitives.first.geometry;

  bool has(String name) => _props.containsKey(name);

  Part cat(KittenId id) => _pieces[id.name]!;
  Part tail(KittenId id) => _pieces['${id.name}_cola']!;
  late final viper = _pieces['vibora_cabeza']!;
  late final WingedModel dragon = (
    body: _pieces['tizon']!,
    embers: prop('tizon_brasas'),
    wings: [_pieces['ala_L']!, _pieces['ala_R']!],
    feet: 0.70,
    mouth: (0.68, 1.15),
    trails: false,
  );
  late final WingedModel phoenix = (
    body: _pieces['fenix']!,
    embers: prop('fenix_brasas'),
    wings: [_pieces['pluma_L']!, _pieces['pluma_R']!],
    feet: 0.52,
    mouth: (0.66, 0.85),
    trails: true,
  );
}
