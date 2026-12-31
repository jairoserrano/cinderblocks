import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:iriblocks_core/iriblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../visual.dart';
import 'avatar_models.dart';
import 'avatar_painter.dart';

/// Personaje en pantalla: seis mallas articuladas, la cara y lo que se mueva en la espalda.
class AvatarView extends Visual {
  AvatarView(this._models, {int seed = 1, this.detail = 1}) : animator = AvatarAnimator(seed) {
    _rig.addAll([_parts[Joint.torso]!, _parts[Joint.legL]!, _parts[Joint.legR]!]);
    _parts[Joint.torso]!.addAll([_parts[Joint.head]!, _parts[Joint.armL]!, _parts[Joint.armR]!, _back]);
    _parts[Joint.head]!.add(_faceNode);
    _faceNode.shadowCastingMode = ShadowCastingMode.off;
    node
      ..add(_rig)
      ..visible = false;
  }

  final AvatarModels _models;

  /// Escala de la hoja dibujada: 1 para el protagonista, menos para los vecinos.
  final double detail;
  final AvatarAnimator animator;
  @override
  final Node node = Node(name: 'personaje');
  final _rig = Node(name: 'cuerpo');
  final _parts = {for (final j in Joint.values) j: Node(name: j.name)};
  final _faceNode = Node(name: 'cara');
  final _back = Node(name: 'espalda');
  final _moving = <(MovingPart, Node)>[];

  /// Una matriz por nodo, reutilizada en cada frame.
  final _matrices = [for (final _ in Joint.values) Matrix4.identity()];
  final _place = Matrix4.identity(), _body = Matrix4.identity();
  final _movingMatrices = [Matrix4.identity(), Matrix4.identity()];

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
        (old.pattern, old.shirtColor, old.shirtColor2, old.face, old.skinColor) !=
            (look.pattern, look.shirtColor, look.shirtColor2, look.face, look.skinColor)) {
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
    for (final j in Joint.values) {
      final m = _models.body(j, look);
      if (j == Joint.head) {
        m
          ..add(_models.hair(look), look.hairColor)
          ..add(_models[look.hat], look.hatColor)
          ..add(_models[look.glasses], look.glassesColor);
      }
      _parts[j]!.mesh = _mesh(m);
    }
    _face = MeshPrimitive(_closed ? _models.faceClosed : _models.faceOpen, _sheet!);
    _faceNode.mesh = Mesh.primitives(primitives: [_face!]);

    final back = _models[look.back];
    _bulky = const {'back_backpack', 'back_guitar', 'back_jetpack'}.contains(look.back);
    _back
      ..removeAll()
      ..mesh = _mesh(PieceMerger()..add(back, look.backColor));
    _moving.clear();
    for (final part in back?.moving ?? const <MovingPart>[]) {
      final n = Node(name: part.name, mesh: _mesh(PieceMerger()..addMoving(part, look.backColor), part.name == 'flame' ? _models.flame : null));
      _back.add(n);
      _moving.add((part, n));
    }
  }

  Mesh? _mesh(PieceMerger m, [Material? material]) {
    final solid = m.solid, glass = m.glass;
    if (solid == null && glass == null) return null;
    return Mesh.primitives(
      primitives: [if (solid != null) MeshPrimitive(solid, material ?? _sheet!), if (glass != null) MeshPrimitive(glass, _models.glass)..castsShadow = false],
    );
  }

  /// Coloca al personaje en el mundo.
  void place(double x, double y, double z, double yaw) {
    node.localTransform = _place
      ..setRotationY(yaw)
      ..setTranslationRaw(x, y, z);
  }

  @override
  void update(double dt) {
    final a = animator..update(dt);
    for (final j in Joint.values) {
      final i = j.index * 3, at = _models.pivots[j]!;
      _parts[j]!.localTransform = _euler(_matrices[j.index], a.joints[i], a.joints[i + 1], a.joints[i + 2])..setTranslationRaw(at.x, at.y, at.z);
    }
    final wide = 1 - a.squash * 0.5;
    _rig.localTransform = _euler(_body, a.rootPitch, a.rootYaw * (1 - a.lie), 0)
      ..scaleByDouble(wide, 1 + a.squash, wide, 1)
      ..setTranslationRaw(0, a.rootY, a.rootZ);
    if (a.eyesClosed != _closed) {
      _closed = a.eyesClosed;
      _face?.geometry = _closed ? _models.faceClosed : _models.faceOpen;
    }
    if (_moving.isNotEmpty || _back.mesh != null) _updateBack(a);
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
