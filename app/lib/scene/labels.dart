import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import 'materials.dart';

/// Orientación de la cámara en este frame. Se reutiliza: la escribe la partida y la leen los rótulos.
class Facing {
  final eye = Vector3.zero(), forward = Vector3(0, 0, 1), right = Vector3(-1, 0, 0), up = Vector3(0, 1, 0);

  void look(Vector3 from, Vector3 to) {
    eye.setFrom(from);
    forward
      ..setFrom(to)
      ..sub(from)
      ..normalize();
    final flat = math.max(1e-6, math.sqrt(forward.x * forward.x + forward.z * forward.z));
    right.setValues(-forward.z / flat, 0, forward.x / flat);
    right.crossInto(forward, up);
  }

  /// Está delante de la cámara, con margen para lo que asoma por los lados.
  bool sees(double x, double y, double z) {
    final dx = x - eye.x, dy = y - eye.y, dz = z - eye.z, along = dx * forward.x + dy * forward.y + dz * forward.z;
    return along > -1.5 && along + 2 > 0.45 * math.sqrt(dx * dx + dy * dy + dz * dz);
  }
}

/// Rótulo plano que siempre mira a la cámara.
class Label {
  Label._(this.node, this._width, this._height);
  final Node node;
  final double _width, _height;
  final _m = Matrix4.identity();

  static final _quad = MeshGeometry.fromArrays(
    positions: Float32List.fromList([-0.5, -0.5, 0, 0.5, -0.5, 0, 0.5, 0.5, 0, -0.5, 0.5, 0]),
    normals: Float32List.fromList([0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1]),
    texCoords: Float32List.fromList([0, 1, 1, 1, 1, 0, 0, 0]),
    indices: [0, 1, 2, 0, 2, 3],
  );

  /// Uno sin nada, mientras llega el de verdad.
  factory Label.empty() => Label._(Node(name: 'rotulo'), 1, 1);

  /// Texto con borde, de [height] metros de alto.
  static Future<Label> text(
    Materials materials,
    String text, {
    Color fill = const Color(0xFFFFFFFF),
    Color outline = const Color(0xFF23263A),
    double height = 0.34,
  }) {
    TextPainter painter(Paint paint) => TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: 'Fredoka', fontSize: 54, fontWeight: FontWeight.w600, foreground: paint),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final border = painter(
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 13
            ..strokeJoin = StrokeJoin.round
            ..color = outline,
        ),
        body = painter(Paint()..color = fill);
    final w = border.width + 24, h = border.height + 8;
    return _drawn(materials, w, h, height, (c) {
      border.paint(c, const Offset(12, 4));
      body.paint(c, const Offset(12, 4));
    });
  }

  /// Bocadillo de aviso con un signo: hay un encargo o se puede entregar.
  static Future<Label> badge(Materials materials, String sign, Color color) {
    const ink = Color(0xFF23263A);
    final glyph = TextPainter(
      text: TextSpan(
        text: sign,
        style: const TextStyle(fontFamily: 'Fredoka', fontSize: 82, fontWeight: FontWeight.w700, color: ink),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    return _drawn(materials, 128, 128, 1, (c) {
      final shape = Path()
        ..addRRect(RRect.fromLTRBR(14, 8, 114, 100, const Radius.circular(26)))
        ..addPolygon(const [Offset(48, 96), Offset(64, 120), Offset(80, 96)], true);
      c
        ..drawPath(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 12
            ..strokeJoin = StrokeJoin.round
            ..color = ink,
        )
        ..drawPath(shape, Paint()..color = color);
      glyph.paint(c, Offset(64 - glyph.width / 2, 54 - glyph.height / 2));
    });
  }

  static Future<Label> _drawn(Materials materials, double w, double h, double height, void Function(Canvas) draw) async {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    final picture = recorder.endRecording(), image = await picture.toImage(w.ceil(), h.ceil());
    picture.dispose();
    final map = await Texture2D.fromImage(image);
    image.dispose();
    final node = Node(
      name: 'rotulo',
      mesh: Mesh(_quad, materials.matte(map: map, translucent: true, glow: 0.8)),
    )..shadowCastingMode = ShadowCastingMode.off;
    return Label._(node, height * w / h, height);
  }

  /// Otro rótulo igual, sin volver a dibujarlo.
  Label twin() => Label._(Node(name: 'rotulo', mesh: node.mesh)..shadowCastingMode = ShadowCastingMode.off, _width, _height);

  void place(double x, double y, double z, Facing f, [double scale = 1]) {
    final w = _width * scale, h = _height * scale;
    node.localTransform = _m
      ..setValues(
        f.right.x * w,
        f.right.y * w,
        f.right.z * w,
        0, //
        f.up.x * h,
        f.up.y * h,
        f.up.z * h,
        0,
        -f.forward.x,
        -f.forward.y,
        -f.forward.z,
        0,
        x,
        y,
        z,
        1,
      );
  }
}
