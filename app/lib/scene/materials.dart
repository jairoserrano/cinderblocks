import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import 'quality.dart';

extension type const _Toy._(String name) implements FmatFeature {
  static const textured = _Toy._('textured');
  static const cutout = _Toy._('cutout');
  static const sway = _Toy._('sway');
  static const flow = _Toy._('flow');
  static const toon = _Toy._('toon');
}

// Las combinaciones que el juego usa, escritas como constantes para que solo se compilen esos sombreadores.
const _flat = FmatSource<_Toy>('assets/materials/toy.fmat'), _shadowed = FmatSource<_Toy>('assets/materials/toy_shadow.fmat');
const _glass = FmatSource<_Toy>('assets/materials/glass.fmat'), _screen = FmatSource<_Toy>('assets/materials/screen.fmat');
const _lava = FmatSource<_Toy>('assets/materials/lava.fmat'), _portal = FmatSource<_Toy>('assets/materials/portal.fmat');
final _flatPlain = FmatMaterial.define(_flat);
final _flatTextured = FmatMaterial.define(_flat, features: const {_Toy.textured});
final _flatToon = FmatMaterial.define(_flat, features: const {_Toy.textured, _Toy.toon});
final _flatCutout = FmatMaterial.define(_flat, features: const {_Toy.textured, _Toy.cutout});
final _flatSway = FmatMaterial.define(_flat, features: const {_Toy.sway});
final _glassPlain = FmatMaterial.define(_glass);
final _glassTextured = FmatMaterial.define(_glass, features: const {_Toy.textured});
final _glassFlow = FmatMaterial.define(_glass, features: const {_Toy.flow});
final _screenPlain = FmatMaterial.define(_screen);
final _lavaPlain = FmatMaterial.define(_lava);
final _portalPlain = FmatMaterial.define(_portal);
final _shadowPlain = FmatMaterial.define(_shadowed);
final _shadowTextured = FmatMaterial.define(_shadowed, features: const {_Toy.textured});
final _shadowToon = FmatMaterial.define(_shadowed, features: const {_Toy.textured, _Toy.toon});
final _shadowCutout = FmatMaterial.define(_shadowed, features: const {_Toy.textured, _Toy.cutout});
final _flatPainted = FmatMaterial.define(_flat, features: const {_Toy.textured, _Toy.cutout, _Toy.toon});
final _shadowPainted = FmatMaterial.define(_shadowed, features: const {_Toy.textured, _Toy.cutout, _Toy.toon});
final _shadowSway = FmatMaterial.define(_shadowed, features: const {_Toy.sway});

/// Único sitio donde se crean materiales. El aspecto y su coste se deciden aquí según [Quality]; el resto del juego pide
/// "algo de este color" y no sabe cómo se pinta.
class Materials {
  Materials(this.quality) : _shadows = quality.shadowResolution > 0;
  final Quality quality;
  final bool _shadows;
  final _all = <FmatMaterial>[];
  final _timed = <FmatMaterial>[], _village = <FmatMaterial>[];
  double _ash = 0;
  final _adopted = <Material, Material>{};

  /// Superficie mate. El color final es vértice × instancia × [color] × [map]. [glow] (0..1) la hace brillar sin luz.
  /// [cutout] recorta por alfa (sin orden de dibujo); [translucent] mezcla. [bend] mece lo alto con el viento.
  /// [village] = pierde el color con la ceniza ([ash]).
  Material matte({TextureSource? map, Vector4? color, double glow = 0, bool cutout = false, bool translucent = false, double bend = 0, bool village = false}) {
    final m = FmatMaterial(
      translucent
          ? (map != null ? _glassTextured : _glassPlain)
          : cutout
          ? (_shadows ? _shadowCutout : _flatCutout)
          : map != null
          ? (_shadows ? _shadowTextured : _flatTextured)
          : bend > 0
          ? (_shadows ? _shadowSway : _flatSway)
          : (_shadows ? _shadowPlain : _flatPlain),
    );
    if (village && !translucent) _village.add(m);
    if (color != null) m.parameters.setVec4('color', color);
    if (glow > 0) m.parameters.setFloat('glow', glow);
    if (map != null) m.parameters.setTextureSource('map', map);
    if (bend > 0) {
      m.parameters.setFloat('bend', bend);
      _timed.add(m);
    }
    _all.add(m);
    return m;
  }

  /// Cuánta ceniza cubre el pueblo, 0..1.
  set ash(double v) {
    if ((v - _ash).abs() < 0.004) return;
    _ash = v;
    for (var i = 0; i < _village.length; i++) {
      _village[i].parameters.setFloat('ash', v);
    }
  }

  /// Personajes: luz de dibujo animado, en dos tonos. [cutout] recorta lo transparente del dibujo.
  Material toon(TextureSource map, {bool cutout = false}) {
    final m = FmatMaterial(cutout ? (_shadows ? _shadowPainted : _flatPainted) : (_shadows ? _shadowToon : _flatToon))..parameters.setTextureSource('map', map);
    _all.add(m);
    return m;
  }

  /// Agua en movimiento.
  Material flow(Vector4 color) => _moving(FmatMaterial(_glassFlow)..parameters.setVec4('color', color));

  /// Lava en movimiento.
  Material lava() => _moving(FmatMaterial(_lavaPlain));

  /// El remolino de un portal; el color, en cada copia.
  Material portal() => _moving(FmatMaterial(_portalPlain));

  /// Pantalla encendida: dibujos animados en la tele, un juego de bloques en el computador.
  Material screen({required bool computer}) => _moving(FmatMaterial(_screenPlain)..parameters.setFloat('computer', computer ? 1 : 0));

  Material _moving(FmatMaterial m) {
    _timed.add(m);
    _all.add(m);
    return m;
  }

  /// Cambian un material creado aquí.
  void setColor(Material m, Vector4 color) => (m as FmatMaterial).parameters.setVec4('color', color);
  void setMap(Material m, TextureSource map) => (m as FmatMaterial).parameters.setTextureSource('map', map);
  void setGlow(Material m, double glow) => (m as FmatMaterial).parameters.setFloat('glow', glow);

  /// Sustituye los materiales de un modelo recién cargado por los del juego. Cada material original da uno solo,
  /// compartido por todas sus copias. Llamar una vez por .glb.
  void adopt(Node model) {
    for (final p in model.mesh?.primitives ?? const <MeshPrimitive>[]) {
      final source = p.material;
      if (source is PhysicallyBasedMaterial) {
        p.material = _adopted.putIfAbsent(
          source,
          () => matte(map: source.baseColorTexture, color: source.baseColorFactor, glow: source.emissiveFactor.x > 0 ? 0.6 : 0),
        );
      }
    }
    model.children.forEach(adopt);
  }

  /// Avanza el viento, el agua y las pantallas.
  void update(double time) {
    for (var i = 0; i < _timed.length; i++) {
      _timed[i].parameters.setFloat('time', time);
    }
  }

  /// Termina cuando todos los sombreadores pedidos hasta ahora están listos.
  Future<void> ready() => Future.wait([for (final m in _all) m.whenLoaded]);
}
