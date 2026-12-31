import 'dart:math' as math;
import 'dart:ui';

import 'package:iriblocks_core/iriblocks_core.dart';

/// Lo dibujado de un personaje en una sola imagen: arriba la camiseta (envuelve el torso: centro = pecho, bordes = espalda),
/// abajo la cara despierta, la cara con los ojos cerrados y un cuadro blanco para lo que solo lleva color.
class AvatarSheet {
  static const width = 1024.0, height = 848.0;
  static const shirt = Rect.fromLTWH(0, 0, 1024, 320);
  static const _faceTop = 328.0, _faceSide = 500.0;

  /// Dónde cae el punto (u, v) de cada parte dentro de la imagen, ya normalizado.
  static Offset shirtUv(double u, double v) => Offset(u, (v * (shirt.height - 2) + 1) / height);
  static Offset faceUv(double u, double v, {required bool closed}) =>
      Offset(((closed ? 512 : 0) + 4 + u * _faceSide) / width, (_faceTop + 8 + v * _faceSide) / height);
  static const white = Offset(1020 / width, 844 / height);

  /// Dibuja la hoja a [scale] de su tamaño.
  static Picture paint(AvatarLook look, double scale) {
    final rec = PictureRecorder(), c = Canvas(rec)..scale(scale);
    c.save();
    c.clipRect(shirt.inflate(4));
    c.drawRect(shirt.inflate(4), _fill(_rgb(look.shirtColor)));
    _Shirt(c, _rgb(look.shirtColor), _rgb(look.shirtColor2)).draw(look.pattern);
    c.restore();
    for (final closed in [false, true]) {
      final area = Rect.fromLTWH(closed ? 512 : 0, _faceTop + 4, 508, 508);
      c.save();
      c.clipRect(area);
      c.translate(area.left + 4, area.top + 4);
      c.scale(_faceSide / 512);
      _Face(c, _rgb(look.skinColor)).draw(look.face, closed);
      c.restore();
    }
    c.drawRect(const Rect.fromLTWH(1016, 840, 8, 8), _fill(const Color(0xFFFFFFFF)));
    return rec.endRecording();
  }
}

Color _rgb(int c) => Color(0xFF000000 | c);
Paint _fill(Color c) => Paint()..color = c;
Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _oval(Canvas c, double x, double y, double rx, double ry, Color color) =>
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2), _fill(color));

class _Eye {
  const _Eye({
    this.iris = const Color(0xFF5B3420),
    this.iris2 = const Color(0xFFC9803F),
    this.ry = 56,
    this.slit = false,
    this.lid = 0,
    this.small = false,
    this.droop = false,
  });
  final Color iris, iris2;
  final double ry, lid;
  final bool slit, small, droop;
}

/// Cara en un cuadro de 512: ojos en x = 256 ± 128, y = 287, para que cuadren con las gafas.
class _Face {
  _Face(this.c, this.skin) : dark = skin.computeLuminance() < 0.11 {
    c.drawPaint(_fill(skin));
  }
  static const _ex = 128.0, _ey = 287.0, _my = 402.0;
  static const _white = Color(0xFFFFFFFF), _mouth = Color(0xFF7D1F35), _tongue = Color(0xFFFF7D8F);
  static const _green = _Eye(iris: Color(0xFF1D6B4A), iris2: Color(0xFF63D68C));
  final Canvas c;
  final Color skin;

  /// Con piel oscura los trazos llevan un halo claro para que se distingan.
  final bool dark;
  Color get ink => dark ? const Color(0xFF1C0E10) : const Color(0xFF33202B);

  void draw(String id, bool closed) {
    switch (id) {
      case 'happy':
        _eyes(closed, const _Eye(iris: Color(0xFF1F5F8F), iris2: Color(0xFF5CC8FF)));
        _brows(188, 5, 20);
        _blush(0.6);
        _openMouth(58, 66);
      case 'wink':
        closed ? _closedEye(-1, false) : _openEye(-1, _green);
        _closedEye(1, true);
        _brows(194, 4, 18);
        _blush(0.55);
        _smile(44, 32, 4, 6);
        final tongue = Path()
          ..moveTo(262, _my + 21)
          ..cubicTo(262, _my + 56, 298, _my + 50, 292, _my + 11);
        c.drawPath(tongue, _fill(const Color(0xFFFF6F86)));
        _line(7, tongue);
      case 'cool':
        _eyes(closed, const _Eye(iris: Color(0xFF4B2F8F), iris2: Color(0xFFA982FF), lid: 0.24));
        _brows(206, 16, 2);
        _blush(0.3);
        _smile(46, 22, 10, 12);
      case 'surprised':
        _eyes(closed, const _Eye(small: true, ry: 60));
        _brows(176, 2, 24);
        _blush(0.45);
        _oval(c, 256, _my + 8, 29, 36, dark ? const Color(0x8CFFE2C8) : ink);
        _oval(c, 256, _my + 8, 25, 32, ink);
        _oval(c, 256, _my + 10, 20, 26, _mouth);
        _oval(c, 256, _my + 24, 14, 11, _tongue);
      case 'sleepy':
        _eyes(closed, const _Eye(lid: 0.42, droop: true, iris: Color(0xFF3B4A7A), iris2: Color(0xFF8EA6E8)));
        _brows(190, -12, 20);
        _blush(0.5);
        _smile(22, 16);
      case 'freckles':
        _eyes(closed, _green);
        _brows(194, 4, 18);
        _blush(0.4);
        final color = dark ? const Color(0xFFE59A6A) : const Color(0xFFB5653A);
        for (final e in const [-1, 1]) {
          for (final (x, y, r) in const [
            (72.0, 352.0, 5.5),
            (92.0, 366.0, 6.0),
            (112.0, 352.0, 5.0),
            (58.0, 370.0, 5.0),
            (128.0, 368.0, 5.5),
            (36.0, 356.0, 4.5),
          ]) {
            _oval(c, 256 + e * (x + 40), y, r, r, color);
          }
        }
        _openMouth(46, 44);
      case 'cat':
        _eyes(closed, const _Eye(iris: Color(0xFF5F8A12), iris2: Color(0xFFD6F05A), slit: true));
        _brows(196, 10, 8);
        _blush(0.45);
        final nose = Path()
          ..moveTo(238, 366)
          ..quadraticBezierTo(256, 358, 274, 366)
          ..quadraticBezierTo(268, 384, 256, 386)
          ..quadraticBezierTo(244, 384, 238, 366);
        c.drawPath(nose, _fill(const Color(0xFFFF7D9C)));
        _line(
          11,
          Path()
            ..moveTo(206, _my + 2)
            ..quadraticBezierTo(230, _my + 34, 256, _my - 6)
            ..quadraticBezierTo(282, _my + 34, 306, _my + 2),
        );
        final whiskers = Path();
        for (final e in const [-1, 1]) {
          for (final k in const [-1, 0, 1]) {
            whiskers
              ..moveTo(256.0 + e * 150, 386.0 + k * 14)
              ..lineTo(256.0 + e * 226, 380.0 + k * 28);
          }
        }
        _line(6, whiskers);
      default:
        _eyes(closed, const _Eye());
        _brows(196, 4);
        _blush(0.5);
        _smile(46, 34);
    }
  }

  void _line(double w, Path p) {
    if (dark) c.drawPath(p, _stroke(const Color(0x52FFCEAA), w + 7));
    c.drawPath(p, _stroke(ink, w));
  }

  void _eyes(bool closed, _Eye o) {
    for (final side in const [-1, 1]) {
      closed ? _closedEye(side, false) : _openEye(side, o);
    }
  }

  void _openEye(int side, _Eye o) {
    const rx = 43.0;
    final x = 256 + side * _ex, ry = o.ry, ix = x - side * 3, k = o.small ? 0.62 : 1.0;
    c.save();
    if (dark) _oval(c, x, _ey, rx + 9, ry + 9, const Color(0x80FFE2C8));
    _oval(c, x, _ey, rx + 5, ry + 5, ink);
    final ball = Rect.fromCenter(center: Offset(x, _ey), width: rx * 2, height: ry * 2);
    c.clipPath(Path()..addOval(ball));
    c.drawRect(ball, _fill(_white));
    final iris = Rect.fromCenter(center: Offset(ix, _ey + 4), width: 68 * k, height: 92 * k);
    c.drawOval(iris, Paint()..shader = Gradient.linear(const Offset(0, _ey - 45), const Offset(0, _ey + 50), [o.iris, o.iris2]));
    _oval(c, ix, _ey + 2, o.slit ? 9 : 19 * k, o.slit ? 36 : 27 * k, const Color(0xFF170F1C));
    _oval(c, ix + 12 * k, _ey - 18 * k, 12 * k, 14 * k, _white);
    _oval(c, ix - 12 * k, _ey + 22 * k, 6 * k, 7 * k, const Color(0xD9FFFFFF));
    c.restore();
    if (o.lid > 0) {
      // Párpado: piel sobre la parte alta y la línea de pestañas.
      final y = _ey - ry + ry * 2 * o.lid, half = (rx + 2) * math.sqrt(1 - math.pow(1 - 2 * o.lid, 2));
      c.drawRect(Rect.fromLTRB(x - 62, _ey - 80, x + 62, y), _fill(skin));
      _line(
        13,
        Path()
          ..moveTo(x - half, y + 2)
          ..lineTo(x + half, y + 2)
          ..moveTo(x + side * half, y + 2)
          ..lineTo(x + side * (half + 16), y + (o.droop ? 14 : -8)),
      );
      return;
    }
    final lashes = Path();
    for (final (a, l) in const [(-0.62, 20.0), (-0.25, 17.0)]) {
      final px = x + side * math.cos(a) * (rx + 3), py = _ey + math.sin(a) * (ry + 3);
      lashes
        ..moveTo(px, py)
        ..lineTo(px + side * l, py - l * 0.6);
    }
    _line(9, lashes);
  }

  void _closedEye(int side, bool cheerful) {
    final x = 256 + side * _ex, y = _ey + (cheerful ? 14 : 4), k = cheerful ? -1 : 1;
    _line(
      14,
      Path()
        ..moveTo(x - 42, y)
        ..quadraticBezierTo(x, y + 52 * k, x + 42, y),
    );
    if (cheerful) return;
    _line(
      9,
      Path()
        ..moveTo(x + side * 38, y + 8)
        ..lineTo(x + side * 55, y + 18),
    );
  }

  void _brows(double y, double tilt, [double bend = 14]) {
    for (final side in const [-1, 1]) {
      final x = 256 + side * _ex;
      _line(
        13,
        Path()
          ..moveTo(x - side * 32, y + tilt)
          ..quadraticBezierTo(x, y - bend, x + side * 34, y - tilt * 0.5),
      );
    }
  }

  void _blush(double a) {
    const pink = Color(0xFFFF6078);
    for (final side in const [-1, 1]) {
      final at = Offset(256.0 + side * 190, 368);
      c.drawCircle(
        at,
        42,
        Paint()..shader = Gradient.radial(at, 42, [pink.withValues(alpha: a), pink.withValues(alpha: a * 0.6), pink.withValues(alpha: 0)], const [0, 0.6, 1]),
      );
    }
  }

  void _smile(double w, double d, [double dx = 0, double tilt = 0]) => _line(
    12,
    Path()
      ..moveTo(256 - w + dx, _my - 6 + tilt)
      ..quadraticBezierTo(256 + dx, _my - 6 + d * 1.6, 256 + w + dx, _my - 6 - tilt),
  );

  void _openMouth(double w, double h) {
    final p = Path()
      ..moveTo(256 - w, _my - 18)
      ..quadraticBezierTo(256, _my - 6, 256 + w, _my - 18)
      ..cubicTo(256 + w, _my + h, 256 - w, _my + h, 256 - w, _my - 18)
      ..close();
    _line(12, p);
    c.save();
    c.clipPath(p);
    c.drawPath(p, _fill(_mouth));
    _oval(c, 256, _my + h * 0.72, w * 0.72, h * 0.42, _tongue);
    final teeth = Path()
      ..moveTo(256 - w, _my - 24)
      ..lineTo(256 + w, _my - 24)
      ..lineTo(256 + w, _my - 8)
      ..quadraticBezierTo(256, _my + 8, 256 - w, _my - 8);
    c.drawPath(teeth, _fill(_white));
    c.restore();
  }
}

/// Estampados. [a] es el color de fondo, ya pintado, y [b] el del dibujo.
class _Shirt {
  _Shirt(this.c, this.a, this.b);
  static const _w = 1024.0, _h = 320.0, _front = _w / 2;
  static const _pixelsPerMetre = _w / 1.84;
  final Canvas c;
  final Color a, b;

  void draw(String id) {
    switch (id) {
      case 'stripes':
        for (var y = 24.0; y < _h; y += 80) {
          c.drawRect(Rect.fromLTWH(0, y, _w, 40), _fill(b));
        }
      case 'star':
        _badge((x, y, s) => _star(x, y, s, s * 0.5));
      case 'heart':
        _badge((x, y, s) => _heart(x, y, s * 0.82));
      case 'bolt':
        _badge(
          (x, y, s) => Path()
            ..addPolygon([
              for (final (u, v) in const [(0.25, -1.15), (-0.6, 0.15), (-0.05, 0.15), (-0.3, 1.15), (0.62, -0.25), (0.08, -0.25)]) Offset(x + u * s, y + v * s),
            ], true),
        );
      case 'rainbow':
        const bands = [0xFFFF5D6C, 0xFFFF9D45, 0xFFFFDC4A, 0xFF7BDC6A, 0xFF4DB8FF, 0xFFA579FF];
        for (final (i, k) in bands.indexed) {
          c.drawRect(Rect.fromLTWH(0, 62 + i * 34, _w, 35), _fill(Color(k)));
        }
      case 'dots':
        for (var j = 0; j <= 5; j++) {
          for (var i = 0; i <= 16; i++) {
            c.drawCircle(Offset(i * 64 + (j.isOdd ? 32 : 0), j * 64), 17, _fill(b));
          }
        }
      case 'checks':
        final half = _fill(b.withValues(alpha: 0.5));
        for (var x = 32.0; x < _w; x += 128) {
          c.drawRect(Rect.fromLTWH(x, 0, 64, _h), half);
        }
        for (var y = 32.0; y < _h; y += 128) {
          c.drawRect(Rect.fromLTWH(0, y, _w, 64), half);
          for (var x = 32.0; x < _w; x += 128) {
            c.drawRect(Rect.fromLTWH(x, y, 64, 64), _fill(b));
          }
        }
      case 'galaxy':
        _galaxy();
      case 'overall':
        _overall();
      default:
    }
  }

  /// Grande en el pecho y pequeño en la espalda.
  void _badge(Path Function(double x, double y, double s) shape) {
    for (final (x, s) in const [(_front, 78.0), (0.0, 50.0), (_w, 50.0)]) {
      final p = shape(x, 168, s);
      c
        ..drawPath(p, _fill(b))
        ..drawPath(p, _stroke(b, 12));
    }
  }

  Path _star(double x, double y, double outer, double inner) => Path()
    ..addPolygon([
      for (var i = 0; i < 10; i++)
        Offset(
          x + math.cos(-math.pi / 2 + i * math.pi / 5) * (i.isOdd ? inner : outer),
          y + math.sin(-math.pi / 2 + i * math.pi / 5) * (i.isOdd ? inner : outer),
        ),
    ], true);

  Path _heart(double x, double y, double s) => Path()
    ..moveTo(x, y + s * 0.95)
    ..cubicTo(x - s * 1.5, y - s * 0.1, x - s * 0.8, y - s * 1.15, x, y - s * 0.4)
    ..cubicTo(x + s * 0.8, y - s * 1.15, x + s * 1.5, y - s * 0.1, x, y + s * 0.95)
    ..close();

  void _galaxy() {
    const all = Rect.fromLTWH(0, 0, _w, _h);
    c.drawRect(
      all,
      Paint()..shader = Gradient.linear(Offset.zero, const Offset(0, _h), const [Color(0xFF1B1546), Color(0xFF46208A), Color(0xFF1D3F9C)], const [0, 0.55, 1]),
    );
    for (final (x, y, r, k) in const [
      (430.0, 120.0, 130.0, 0xFFFF5ABE),
      (610.0, 220.0, 140.0, 0xFF3CBEFF),
      (180.0, 190.0, 140.0, 0xFFFF5ABE),
      (860.0, 110.0, 140.0, 0xFF50AAFF),
    ]) {
      c.drawRect(all, Paint()..shader = Gradient.radial(Offset(x, y), r, [Color(k).withValues(alpha: 0.65), Color(k).withValues(alpha: 0)]));
    }
    final random = math.Random(7);
    for (var i = 0; i < 150; i++) {
      c.drawCircle(
        Offset(random.nextDouble() * _w, random.nextDouble() * _h),
        1.2 + random.nextDouble() * 2.6,
        _fill(i % 5 > 0 ? const Color(0xE6FFFFFF) : const Color(0xFFFFE27A)),
      );
    }
    for (final (x, y, r) in const [
      (455.0, 215.0, 20.0),
      (585.0, 95.0, 17.0),
      (90.0, 90.0, 18.0),
      (930.0, 230.0, 18.0),
      (250.0, 100.0, 14.0),
      (770.0, 210.0, 14.0),
    ]) {
      c.drawPath(_star(x, y, r, r * 0.28), _fill(const Color(0xFFFFFFFF)));
    }
    c
      ..save()
      ..translate(_front + 6, 158)
      ..rotate(-0.35);
    _oval(c, 0, 0, 40, 40, const Color(0xFFFFB14D));
    _oval(c, -8, -9, 26, 22, const Color(0xBFFFE28C));
    c
      ..drawArc(Rect.fromCenter(center: const Offset(0, 4), width: 140, height: 32), -0.45, math.pi + 0.9, false, _stroke(const Color(0xFFFFE9B0), 9))
      ..restore();
  }

  void _overall() {
    const top = 214.0, half = 0.175 * _pixelsPerMetre;
    final cloth = _fill(b);
    c.drawRect(const Rect.fromLTRB(0, top, _w, _h + 8), cloth);
    for (final x in const [_front, 0.0, _w]) {
      c.drawRRect(RRect.fromLTRBR(x - half, 118, x + half, 238, const Radius.circular(14)), cloth);
      for (final s in const [-1, 1]) {
        c.drawRect(Rect.fromLTWH(x + s * half * 0.78 - 19, -4, 38, 134), cloth);
      }
    }
    final seam = _stroke(const Color(0x8CFFFFFF), 3)..strokeCap = StrokeCap.butt;
    void stitch(Offset from, Offset to) {
      final d = to - from, n = d.distance;
      for (var k = 0.0; k < n; k += 16) {
        c.drawLine(from + d * (k / n), from + d * (math.min(n, k + 9) / n), seam);
      }
    }

    const pocket = Rect.fromLTWH(_front - 48, 168, 96, 66);
    stitch(pocket.topLeft, pocket.topRight);
    stitch(pocket.topRight, pocket.bottomRight);
    stitch(pocket.bottomRight, pocket.bottomLeft);
    stitch(pocket.bottomLeft, pocket.topLeft);
    stitch(const Offset(_front - half + 8, 127), const Offset(_front + half - 8, 127));
    c.drawPath(_heart(_front, 200, 15), _fill(a));
    for (final s in const [-1, 1]) {
      _oval(c, _front + s * half * 0.78, 136, 13, 13, const Color(0xFFFFF3C4));
      _oval(c, _front + s * half * 0.78, 136, 8, 8, const Color(0xFFE8B93A));
    }
  }
}
