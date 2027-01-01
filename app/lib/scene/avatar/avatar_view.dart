import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../visual.dart';
import 'avatar_models.dart';
import 'avatar_painter.dart';

/// Personaje en pantalla: diez mallas articuladas, la cara, la falda y lo que se mueve solo (melena, alas, capa).
class AvatarView extends Visual {
  AvatarView(this._models, {int seed = 1, this.detail = 1, this.outline = true}) : animator = AvatarAnimator(seed) {
    for (final j in Joint.values) {
      (_parts[AvatarModels.parents[j]] ?? _rig).add(_parts[j]!);
    }
    _parts[Joint.torso]!.add(_back);
    _rig.add(_skirt);
    _parts[Joint.head]!.addAll([_faceNode, _mane]);
    _faceNode.shadowCastingMode = ShadowCastingMode.off;
    node
      ..add(_rig)
      ..visible = false;
  }

  final AvatarModels _models;

  /// Escala de la hoja dibujada: 1 para el protagonista, menos para los vecinos.
  final double detail;

  /// Contorno de dibujo alrededor de cada parte.
  final bool outline;
  final AvatarAnimator animator;
  @override
  final Node node = Node(name: 'personaje');
  final _rig = Node(name: 'cuerpo');
  final _parts = {for (final j in Joint.values) j: Node(name: j.name)};
  final _faceNode = Node(name: 'cara');
  final _back = Node(name: 'espalda');
  final _skirt = Node(name: 'falda'), _mane = Node(name: 'melena');
  final _moving = <(MovingPart, Node)>[];

  /// Una matriz por nodo, reutilizada en cada frame.
  final _matrices = [for (final _ in Joint.values) Matrix4.identity()];
  final _place = Matrix4.identity(), _body = Matrix4.identity();
  final _movingMatrices = [Matrix4.identity(), Matrix4.identity()];
  final _skirtMatrix = Matrix4.identity(), _maneMatrix = Matrix4.identity();
  Mesh? _standing, _sitting;
  MovingPart? _hair;

  /// Cuánto dobla la melena hacia atrás, y qué parte del paso deja dar la falda.
  double _hairRest = 0, _step = 1;

  AvatarLook? _look;
  int _request = 0;
  MeshPrimitive? _face;
  Material? _sheet;
  bool _bulky = false, _closed = false;

  /// Cambia el aspecto. Lo anterior sigue a la vista hasta que lo nuevo está listo.
  Future<void> wear(AvatarLook look) async {
    final request = ++_request, old = _look;
    if (old != null && old.copyWith(name: look.name) == look) return;
    Texture2D? sheet;
    if (old == null ||
        (old.pattern, old.shirtColor, old.shirtColor2, old.face, old.skinColor, old.features) !=
            (look.pattern, look.shirtColor, look.shirtColor2, look.face, look.skinColor, look.features)) {
      final picture = AvatarSheet.paint(look, detail);
      final image = await picture.toImage((AvatarSheet.width * detail).round(), (AvatarSheet.height * detail).round());
      picture.dispose();
      sheet = await Texture2D.fromImage(image);
      image.dispose();
      if (request != _request) return;
    }
    if (sheet != null) {
      final m = _sheet;
      m == null ? _sheet = _models.sheet(sheet) : _models.setSheet(m, sheet);
    }
    _look = look;
    _dress(look);
    node.visible = true;
  }

  void _dress(AvatarLook look) {
    final hair = _models.hair(look);
    for (final j in Joint.values) {
      final m = _models.body(j, look, outline: outline);
      if (j == Joint.head) {
        m
          ..add(hair, look.hairColor)
          ..add(_models[look.hat], look.hatColor)
          ..add(_models[look.glasses], look.glassesColor);
      }
      _parts[j]!.mesh = _mesh(m);
    }
    _hair = hair?.moving.firstOrNull;
    // Por encima de lo que lleve en la espalda.
    _hairRest = switch (look.back) {
      'none' => 0,
      'back_backpack' || 'back_jetpack' => 0.34,
      _ => 0.14,
    };
    _mane.mesh = _hair == null ? null : _mesh(_merger()..addMoving(_hair!, look.hairColor));
    Mesh? skirt({required bool sitting}) {
      final m = _models.skirt(look, sitting: sitting, outline: outline);
      return m == null ? null : _mesh(m);
    }

    _step = switch (look.bottom) {
      'pants' || 'shorts' => 1,
      'skirt_long' => 0.42,
      _ => 0.85,
    };
    _standing = skirt(sitting: false);
    _sitting = skirt(sitting: true);
    _skirt.mesh = animator.sit > 0.5 ? _sitting : _standing;
    _face = MeshPrimitive(_models.face(look, closed: _closed), _sheet!);
    _faceNode.mesh = Mesh.primitives(primitives: [_face!]);

    final back = _models[look.back];
    _bulky = const {'back_backpack', 'back_guitar', 'back_jetpack'}.contains(look.back);
    _back
      ..removeAll()
      ..mesh = _mesh(_merger()..add(back, look.backColor));
    _moving.clear();
    for (final part in back?.moving ?? const <MovingPart>[]) {
      final n = Node(
        name: part.name,
        mesh: _mesh(_merger(outline: outline && part.name != 'flame')..addMoving(part, look.backColor), part.name == 'flame' ? _models.flame : null),
      );
      _back.add(n);
      _moving.add((part, n));
    }
  }

  PieceMerger _merger({bool? outline}) => PieceMerger(outline: outline ?? this.outline);

  Mesh? _mesh(PieceMerger m, [Material? material]) {
    final solid = m.solid, glass = m.glass;
    if (solid == null && glass == null) return null;
    return Mesh.primitives(
      primitives: [if (solid != null) MeshPrimitive(solid, material ?? _sheet!), if (glass != null) MeshPrimitive(glass, _models.glass)..castsShadow = false],
    );
  }

  /// Cuelga algo de una articulación: se mueve con ella.
  void attach(Joint j, Node n) => _parts[j]!.add(n);

  /// Coloca al personaje en el mundo.
  void place(double x, double y, double z, double yaw) {
    node.localTransform = _place
      ..setRotationY(yaw)
      ..setTranslationRaw(x, y, z);
  }

  @override
  void update(double dt) {
    final a = animator..update(dt);
    final step = _step + (1 - _step) * a.sit;
    for (final j in Joint.values) {
      final i = j.index * 3, at = _models.pivots[j]!, leg = j == Joint.legL || j == Joint.legR;
      _parts[j]!.localTransform = _euler(_matrices[j.index], leg ? a.joints[i] * step : a.joints[i], a.joints[i + 1], a.joints[i + 2])
        ..setTranslationRaw(at.x, at.y, at.z);
    }
    final wide = 1 - a.squash * 0.5;
    _rig.localTransform = _euler(_body, a.rootPitch, a.rootYaw * (1 - a.lie), 0)
      ..scaleByDouble(wide, 1 + a.squash, wide, 1)
      ..setTranslationRaw(0, a.rootY, a.rootZ);
    if (a.eyesClosed != _closed) {
      _closed = a.eyesClosed;
      if (_look case final look?) _face?.geometry = _models.face(look, closed: _closed);
    }
    if (_moving.isNotEmpty || _back.mesh != null) _updateBack(a);
    if (_standing != null) _updateSkirt(a);
    final hair = _hair;
    if (hair != null) {
      _mane.localTransform = _euler(_maneMatrix, a.hair + _hairRest * (1 - a.lie), 0, 0)..setTranslationRaw(hair.at.x, hair.at.y, hair.at.z);
    }
  }

  /// De pie se ensancha con el paso para que las piernas no la atraviesen; sentada es otra malla, caída sobre los muslos.
  void _updateSkirt(AvatarAnimator a) {
    final sitting = a.sit > 0.5, mesh = sitting ? _sitting : _standing;
    if (_skirt.mesh != mesh) _skirt.mesh = mesh;
    final wide = sitting ? 1.0 : math.max(1.0, 0.62 + 1.1 * math.sin(math.min(a.stride * _step, 1.4))), i = Joint.torso.index * 3;
    final at = _models.pivots[Joint.torso]!;
    _skirt.localTransform = _euler(_skirtMatrix, a.joints[i] * 0.4, a.joints[i + 1] * 0.6, a.joints[i + 2])
      ..scaleByDouble(1 + (wide - 1) * 0.2, 1, wide, 1)
      ..setTranslationRaw(at.x, at.y, at.z);
  }

  void _updateBack(AvatarAnimator a) {
    _back.visible = !(_bulky ? a.hidesBulkyBack : a.hidesBack);
    for (var i = 0; i < _moving.length; i++) {
      final (part, n) = _moving[i];
      final m = _movingMatrices[i];
      switch (part.name) {
        case 'cloth':
          _euler(m, a.cape, 0, 0);
        case 'flame':
          n.visible = a.flame > 0;
          m
            ..setIdentity()
            ..scaleByDouble(0.8 + 0.2 * math.min(1, a.flame), math.max(0.01, a.flame), 0.8 + 0.2 * math.min(1, a.flame), 1);
        default:
          final side = part.name == 'L' ? 1 : -1;
          _euler(m, 0, side * (a.wings + 0.1), side * a.wings * 0.25);
      }
      n.localTransform = m..setTranslationRaw(part.at.x, part.at.y, part.at.z);
    }
  }

  /// Giro x, luego y, luego z, sin reservar memoria.
  static Matrix4 _euler(Matrix4 m, double x, double y, double z) {
    final a = math.cos(x), b = math.sin(x), c = math.cos(y), d = math.sin(y), e = math.cos(z), f = math.sin(z);
    return m..setValues(c * e, a * f + b * e * d, b * f - a * e * d, 0, -c * f, a * e - b * f * d, b * e + a * f * d, 0, d, -b * c, a * c, 0, 0, 0, 0, 1);
  }

  @override
  void dispose() {
    _request++;
    node.detach();
  }
}
