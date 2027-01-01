import 'dart:math' as math;
import 'dart:ui';

import 'package:cinderblocks_core/cinderblocks_core.dart';

/// Lo dibujado de un personaje en una sola imagen: arriba la camiseta (envuelve el torso: centro = pecho, bordes = espalda),
/// abajo la cara despierta, la cara con los ojos cerrados, el brillo del pelo y un cuadro blanco para lo que solo lleva color.
class AvatarSheet {
  static const width = 1024.0, height = 944.0;
  static const shirt = Rect.fromLTWH(0, 0, 1024, 320);
  static const _faceTop = 328.0, _faceSide = 500.0;

  /// Dónde cae el punto (u, v) de cada parte dentro de la imagen, ya normalizado.
  static Offset shirtUv(double u, double v) => Offset(u, (v * (shirt.height - 2) + 1) / height);
  static Offset faceUv(double u, double v, {required bool closed}) =>
      Offset(((closed ? 512 : 0) + 4 + u * _faceSide) / width, (_faceTop + 8 + v * _faceSide) / height);

  /// El pelo se pinta de gris claro y su aro de brillo en blanco: el color lo pone la malla, dividido entre [hairBase].
  static const _hairTop = 848.0, _hairSide = 80.0, _hairGrey = Color(0xFFCBCBCB);
  static const hairBase = 0.597;
  static Offset hairUv(double u, double v) => Offset((u.clamp(0, 1) * (width - 4) + 2) / width, (_hairTop + 4 + v * (_hairSide - 8)) / height);
  static const white = Offset(1020 / width, 940 / height);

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
      c.scale(_faceSide / 1000);
      _Face(c, _rgb(look.skinColor), man: look.isMan).draw(look.face, closed);
      c.restore();
    }
    _hair(c);
    c.drawRect(const Rect.fromLTWH(1016, 936, 8, 8), _fill(const Color(0xFFFFFFFF)));
    return rec.endRecording();
  }

  /// Aro de luz en zigzag alrededor de la cabeza, más ancho por delante.
  static void _hair(Canvas c) {
    c.drawRect(const Rect.fromLTWH(0, _hairTop, width, _hairSide), _fill(_hairGrey));
    const n = 64, mid = _hairTop + 27;
    double zig(int i, int side) {
      final front = 1 - (i / n - 0.5).abs() * 1.6, tooth = (i.isEven ? 1.0 : 0.25) * (0.7 + 0.3 * math.sin(i * 1.7));
      return side * (0.8 + (side < 0 ? 4.0 : 6.5) * tooth) * front;
    }

    c.drawPath(
      Path()..addPolygon([
        for (var i = 0; i <= n; i++) Offset(i * width / n, mid + zig(i, -1)),
        for (var i = n; i >= 0; i--) Offset(i * width / n, mid + zig(i + 1, 1)),
      ], true),
      _fill(const Color(0xFFFFFFFF)),
    );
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

/// Ojo: color de arriba y de en medio del iris, y su forma. [lid] es lo que baja el párpado (0..1).
class _Eye {
  const _Eye(this.deep, this.bright, {this.ry = 146, this.slant = 0.06, this.lid = 0, this.iris = 1, this.slit = false});
  final Color deep, bright;
  final double ry, slant, lid, iris;
  final bool slit;
  Color get glow => Color.lerp(bright, const Color(0xFFF4FFF8), 0.62)!;
}

/// Cara de dibujo animado en un cuadro de 1000: ojos en x = 500 ± 208, y = 475, para que cuadren con las gafas.
class _Face {
  _Face(this.c, this.skin, {required this.man}) : dark = skin.computeLuminance() < 0.11 {
    c.drawPaint(_fill(skin));
  }
  static const _ex = 208.0, _ey = 475.0, _my = 700.0;
  static const _white = Color(0xFFFFFFFF), _mouth = Color(0xFF96283E), _tongue = Color(0xFFFF8C96);
  static const _green = _Eye(Color(0xFF14533C), Color(0xFF35B57A));
  final Canvas c;
  final Color skin;

  /// Rasgos de chico: ojos más bajos y sin pestañas, cejas gruesas y juntas, nariz recta, sin rubor.
  final bool man;

  /// Con piel oscura los trazos llevan un halo claro para que se distingan.
  final bool dark;
  Color get ink => dark ? const Color(0xFF1C0E10) : const Color(0xFF3A1E28);

  void draw(String id, bool closed) {
    switch (id) {
      case 'happy':
        _eyes(closed, const _Eye(Color(0xFF17417F), Color(0xFF3E9BF0)));
        _brows(-10);
        _blush(1);
        _openMouth(62, 74);
      case 'wink':
        _blush(1);
        closed ? _closedEye(-1, false) : _openEye(-1, _green);
        _closedEye(1, true);
        _brows(-6);
        _smile(50, 34, 6);
        final tongue = Path()
          ..moveTo(512, _my + 24)
          ..cubicTo(512, _my + 66, 556, _my + 60, 550, _my + 16)
          ..close();
        c.drawPath(tongue, _fill(_tongue));
        _line(7, tongue);
      case 'cool':
        _eyes(closed, const _Eye(Color(0xFF3B2380), Color(0xFF8E63F0), slant: 0.16, ry: 118, lid: 0.10));
        _brows(16, 14);
        _blush(0.4);
        _smile(52, 24, 12, 12);
      case 'surprised':
        _eyes(closed, const _Eye(Color(0xFF5A2E16), Color(0xFFC77A35), ry: 152, iris: 0.66));
        _brows(-10, -26);
        _blush(0.7);
        _oval(c, 500, _my + 8, 27, 36, ink);
        _oval(c, 500, _my + 9, 19, 28, _mouth);
        _oval(c, 500, _my + 24, 13, 12, _tongue);
      case 'sleepy':
        _eyes(closed, const _Eye(Color(0xFF2E3C70), Color(0xFF7E97E6), lid: 0.40, slant: -0.06));
        _brows(-20);
        _blush(0.9);
        _smile(26, 16);
      case 'freckles':
        _blush(0.7);
        final color = dark ? const Color(0xFFE59A6A) : const Color(0xFFC0714A);
        for (final e in const [-1, 1]) {
          for (final (x, y, r) in const [
            (236.0, 628.0, 9.0),
            (272.0, 646.0, 10.0),
            (308.0, 626.0, 9.0),
            (200.0, 650.0, 8.0),
            (340.0, 650.0, 9.0),
            (166.0, 628.0, 7.0),
          ]) {
            _oval(c, 500 + e * x, y, r, r, color);
          }
        }
        _eyes(closed, _green);
        _brows(-8);
        _openMouth(50, 52);
      case 'cat':
        _eyes(closed, const _Eye(Color(0xFF5B7A10), Color(0xFFB9DB3C), slit: true, slant: 0.12));
        _brows(8);
        _blush(0.8);
        c.drawPath(
          Path()
            ..moveTo(482, 616)
            ..quadraticBezierTo(500, 608, 518, 616)
            ..quadraticBezierTo(512, 636, 500, 638)
            ..quadraticBezierTo(488, 636, 482, 616),
          _fill(const Color(0xFFFF7D9C)),
        );
        _line(
          9,
          Path()
            ..moveTo(440, _my - 12)
            ..quadraticBezierTo(470, _my + 34, 500, _my - 18)
            ..quadraticBezierTo(530, _my + 34, 560, _my - 12),
        );
        final whiskers = Path();
        for (final e in const [-1, 1]) {
          for (final k in const [-1, 0, 1]) {
            whiskers
              ..moveTo(500.0 + e * 250, 668.0 + k * 20)
              ..lineTo(500.0 + e * 390, 656.0 + k * 42);
          }
        }
        _line(7, whiskers);
      default:
        _eyes(closed, const _Eye(Color(0xFF0F4F5C), Color(0xFF1FA9A5)));
        _brows(-8);
        _blush(0.9);
        _smile(44, 26);
    }
    if (man) {
      _manly(id);
    } else if (id != 'cat') {
      c.drawPath(
        Path()
          ..moveTo(501, 594)
          ..lineTo(509, 605)
          ..lineTo(497, 609),
        _stroke(Color.lerp(skin, const Color(0xFF9A3B30), 0.5)!, 6),
      );
    }
  }

  /// Puente y punta de la nariz, sombra bajo el labio y hoyuelo de la barbilla.
  void _manly(String id) {
    final shade = Color.lerp(skin, const Color(0xFF8A3A2C), 0.42)!;
    c.drawPath(
      Path()
        ..moveTo(484, 470)
        ..quadraticBezierTo(490, 530, 478, 584),
      _stroke(shade.withValues(alpha: 0.55), 8),
    );
    if (id != 'cat') {
      c.drawPath(
        Path()
          ..moveTo(472, 600)
          ..quadraticBezierTo(486, 616, 502, 612)
          ..quadraticBezierTo(520, 614, 530, 598),
        _stroke(shade, 9),
      );
    }
    c
      ..drawPath(
        Path()
          ..moveTo(474, _my + 66)
          ..quadraticBezierTo(500, _my + 78, 526, _my + 66),
        _stroke(shade.withValues(alpha: 0.7), 8),
      )
      ..drawLine(const Offset(500, 852), const Offset(500, 876), _stroke(shade.withValues(alpha: 0.6), 8));
  }

  void _line(double w, Path p) {
    if (dark) c.drawPath(p, _stroke(const Color(0x52FFCEAA), w + 9));
    c.drawPath(p, _stroke(ink, w));
  }

  void _eyes(bool closed, _Eye o) {
    for (final side in const [-1, 1]) {
      closed ? _closedEye(side, false) : _openEye(side, o);
    }
  }

  /// Contorno del ojo: un óvalo algo cuadrado, más alto por fuera cuando [slant] es positivo.
  static List<Offset> _rim(double rx, double ry, double slant, int side) => [for (var i = 0; i < 72; i++) _rimAt(rx, ry, slant, side, 2 * math.pi * i / 72)];
  static Offset _rimAt(double rx, double ry, double slant, int side, double t) {
    double soft(double v, double e) => math.pow(v.abs(), e) * v.sign;
    final x = rx * soft(math.cos(t), 0.85), y = ry * soft(math.sin(t), 0.71);
    return Offset(x, y - slant * x * side);
  }

  void _openEye(int side, _Eye o) {
    final rx = man ? 92.0 : 98.0, lash = man ? 19.0 : 25.0;
    final ry = o.ry * (man ? 0.62 : 1), slant = o.slant + (man ? 0.05 : 0), rim = _rim(rx, ry, slant, side);
    final shape = Path()..addPolygon(rim, true);
    c
      ..save()
      ..translate(500 + side * _ex, _ey);
    if (dark) c.drawPath(shape, _stroke(const Color(0x66FFE2C8), 30));
    c
      ..save()
      ..clipPath(shape)
      ..drawPaint(_fill(_white));
    // El iris brilla de abajo arriba y los reflejos caen siempre del mismo lado.
    final ix = -side * 6.0, iy = ry * 0.06, ax = rx * (man ? 0.66 : 0.82) * o.iris, ay = ry * (man ? 1.04 : 0.90) * o.iris;
    _oval(c, ix, iy, ax, ay, o.deep);
    final ball = Rect.fromCenter(center: Offset(ix, iy), width: ax * 1.84, height: ay * 1.88);
    c.drawOval(ball, Paint()..shader = Gradient.linear(ball.topCenter, ball.bottomCenter, [o.deep, o.bright, o.glow], const [0, 0.5, 1]));
    final pupil = Color.lerp(o.deep, const Color(0xFF0A0610), 0.6)!;
    _oval(c, ix, iy - ay * 0.06, o.slit ? ax * 0.16 : ax * 0.42, o.slit ? ay * 0.66 : ay * 0.46, pupil);
    _oval(c, ix, iy + ay * 0.60, ax * 0.52, ay * 0.20, o.glow);
    // Sombra del párpado.
    c.drawPath(Path()..addPolygon([for (final p in _rim(rx * 1.3, ry, slant, side)) p.translate(0, -ry * 1.62)], true), _fill(const Color(0x5A46326E)));
    _oval(c, ix - ax * 0.34, iy - ay * 0.46, ax * 0.36, ay * 0.27, _white);
    _oval(c, ix + ax * 0.42, iy + ay * 0.36, ax * 0.17, ay * 0.13, _white);
    _oval(c, ix - ax * 0.30, iy + ay * 0.52, ax * 0.10, ay * 0.08, _white);
    final r = ax * 0.24;
    if (!man) {
      c.drawPath(
        Path()..addPolygon([
          for (var i = 0; i < 8; i++)
            Offset(
              ix + ax * 0.40 + (i.isEven ? r : r * 0.28) * math.sin(i * math.pi / 4),
              iy - ay * 0.34 - (i.isEven ? r * 1.3 : r * 0.34) * math.cos(i * math.pi / 4),
            ),
        ], true),
        _fill(_white),
      );
    }
    // Párpado caído: piel sobre la parte alta, y las pestañas a su altura.
    final drop = ry * 2 * o.lid;
    if (drop > 0) {
      c.drawPath(Path()..addPolygon([for (final p in rim) p.translate(0, drop - ry * 2)], true), _fill(skin));
      c.drawRect(Rect.fromLTRB(-rx * 1.3, -ry * 1.5, rx * 1.3, -ry + drop * 0.62), _fill(skin));
    }
    c.restore();

    final top = [
      for (final p in rim)
        if (p.dy + slant * p.dx * side <= ry * 0.02) p.translate(0, drop * (1 - 0.55 * (p.dx / rx).abs())),
    ]..sort((a, b) => (a.dx * side).compareTo(b.dx * side));
    final outer = [for (final p in top) p.translate(side * lash * 0.55 * _far(p, side, rx) * _far(p, side, rx), -lash * (0.35 + 0.75 * _far(p, side, rx)))];
    final ends = top.last;
    final lashes = Path()..addPolygon([...top, ...outer.reversed], true);
    for (final (k, dx, dy) in man ? const [(0, 20.0, 2.0)] : const [(0, 48.0, 20.0), (1, 42.0, 46.0), (2, 30.0, 64.0)]) {
      final a = ends.translate(-side * rx * 0.10 * k, -ry * 0.10 * k);
      lashes.addPolygon([a.translate(0, -lash * 0.8), a.translate(side * dx, -dy), a.translate(0, lash * 0.35)], true);
    }
    c.drawPath(lashes, _fill(ink));
    final under = [
      for (final p in rim)
        if (p.dy + slant * p.dx * side > ry * 0.55 && p.dx * side > -rx * 0.35) p,
    ]..sort((a, b) => a.dx.compareTo(b.dx));
    c.drawPath(Path()..addPolygon(under, false), _stroke(ink, 7));
    final crease = top.sublist(top.length ~/ 4, top.length - top.length ~/ 8);
    c
      ..drawPath(
        Path()..addPolygon([for (final p in crease) Offset(p.dx * 1.02, p.dy - lash * 1.9)], false),
        _stroke(Color.lerp(skin, const Color(0xFF7A2A30), 0.55)!, 5),
      )
      ..restore();
  }

  /// 0 en el lado de la nariz, 1 en el de fuera.
  static double _far(Offset p, int side, double rx) => (p.dx * side / rx + 1) / 2;

  void _closedEye(int side, bool cheerful) {
    final x = 500 + side * _ex, y = _ey + (cheerful ? 40 : 34), k = cheerful ? -1 : 1;
    final arc = Path()
      ..moveTo(x - 92, y)
      ..quadraticBezierTo(x, y + 92 * k, x + 92, y);
    _line(20, arc);
    if (cheerful) return;
    _line(
      12,
      Path()
        ..moveTo(x + side * 84, y + 8)
        ..lineTo(x + side * 122, y + 22)
        ..moveTo(x + side * 58, y + 30)
        ..lineTo(x + side * 86, y + 56),
    );
  }

  /// [tilt] positivo baja el lado de la nariz (decidida); negativo lo sube (dulce).
  void _brows(double tilt, [double lift = 0]) {
    for (final side in const [-1, 1]) {
      final x = 500 + side * _ex, y = _ey - (man ? 146 : 205) + lift * (man ? 0.8 : 1);
      final brow = man
          ? (Path()
              ..moveTo(x - side * 104, y + tilt + 10)
              ..quadraticBezierTo(x - side * 10, y - 26, x + side * 104, y - tilt - 6)
              ..quadraticBezierTo(x + side * 10, y + 6, x - side * 100, y + tilt + 42)
              ..close())
          : (Path()
              ..moveTo(x - side * 76, y + tilt)
              ..quadraticBezierTo(x, y - 34, x + side * 76, y - tilt + 6)
              ..quadraticBezierTo(x, y - 18, x - side * 76, y + tilt + 11)
              ..close());
      if (dark) c.drawPath(brow, _stroke(const Color(0x52FFCEAA), 9));
      c
        ..drawPath(brow, _fill(ink))
        ..drawPath(brow, _stroke(ink, 4));
    }
  }

  void _blush(double a) {
    if (man) return;
    const pink = Color(0xFFFF7882);
    for (final side in const [-1, 1]) {
      final x = 500.0 + side * 290;
      c
        ..save()
        ..translate(x, 628)
        ..scale(1, 0.48)
        ..drawCircle(
          Offset.zero,
          78,
          Paint()
            ..shader = Gradient.radial(
              Offset.zero,
              78,
              [pink.withValues(alpha: 0.62 * a), pink.withValues(alpha: 0.46 * a), pink.withValues(alpha: 0)],
              const [0, 0.55, 1],
            ),
        )
        ..restore();
      for (final d in const [-26.0, 0.0, 26.0]) {
        c.drawLine(Offset(x + d + 7, 615), Offset(x + d - 7, 641), _stroke(const Color(0xFFE25C68).withValues(alpha: 0.8 * a), 5));
      }
    }
  }

  void _smile(double w, double d, [double dx = 0, double tilt = 0]) {
    final wide = man ? w * 1.3 : w;
    _line(
      man ? 11 : 9,
      Path()
        ..moveTo(500 - wide + dx, _my - 6 + tilt)
        ..quadraticBezierTo(500 + dx, _my - 10 + d * (man ? 1.2 : 1.7), 500 + wide + dx, _my - 10 - tilt),
    );
  }

  void _openMouth(double w, double h) {
    final p = Path()
      ..moveTo(500 - w, _my - 26)
      ..quadraticBezierTo(500, _my - 14, 500 + w, _my - 26)
      ..cubicTo(500 + w * 0.9, _my + h, 500 - w * 0.9, _my + h, 500 - w, _my - 26)
      ..close();
    c
      ..drawPath(p, _fill(_mouth))
      ..save()
      ..clipPath(p);
    _oval(c, 500, _my + h * 0.66, w * 0.66, h * 0.42, _tongue);
    c.restore();
    _line(9, p);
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
      case 'sailor':
        _sailor();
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

  /// Cuello marinero en pico, con lazo; por la espalda, el cuello cae recto.
  void _sailor() {
    const tip = 158.0, wide = 190.0;
    final cloth = _fill(b), edge = _stroke(a, 5);
    c.drawPath(
      Path()..addPolygon(const [
        Offset(_front - wide, -8),
        Offset(_front - wide * 0.86, 40),
        Offset(_front, tip),
        Offset(_front + wide * 0.86, 40),
        Offset(_front + wide, -8),
      ], true),
      cloth,
    );
    for (final x in const [0.0, _w]) {
      c
        ..drawRect(Rect.fromCenter(center: Offset(x, 40), width: 560, height: 124), cloth)
        ..drawPath(Path()..addPolygon([Offset(x - 262, -8), Offset(x - 262, 86), Offset(x + 262, 86), Offset(x + 262, -8)], false), edge);
    }
    c
      ..drawPath(Path()..addPolygon(const [Offset(_front - 92, -8), Offset(_front, tip - 44), Offset(_front + 92, -8)], true), _fill(a))
      ..drawPath(Path()..addPolygon(const [Offset(_front - wide * 0.80, 26), Offset(_front, tip - 16), Offset(_front + wide * 0.80, 26)], false), edge);
    // Lazo con sus dos puntas.
    const red = Color(0xFFFF6B86), fold = Color(0xFFD94A68);
    for (final s in const [-1.0, 1.0]) {
      c
        ..drawPath(Path()..addPolygon([const Offset(_front, tip), Offset(_front + s * 46, tip + 88), Offset(_front + s * 14, tip + 96)], true), _fill(fold))
        ..drawPath(
          Path()
            ..moveTo(_front, tip)
            ..cubicTo(_front + s * 30, tip - 44, _front + s * 82, tip - 40, _front + s * 74, tip)
            ..cubicTo(_front + s * 76, tip + 40, _front + s * 30, tip + 34, _front, tip)
            ..close(),
          _fill(red),
        );
    }
    _oval(c, _front, tip, 17, 19, fold);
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
