import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../batch.dart';
import '../labels.dart';
import '../materials.dart';
import '../mesh_upload.dart';
import 'adventure_models.dart';

/// Los portales de la plaza y sus parejas en los mundos: tres mallas para todos. Los apagados son solo el arco.
class PortalView {
  PortalView(this._gates, AdventureModels models, this._materials) {
    _frames = Batch('portales', models.prop('portal_marco'), _materials.matte());
    _gems = Batch('gemas', models.prop('portal_gemas'), _materials.matte(glow: 0.9), shadows: false);
    _swirls = Batch('remolinos', upload(_oval()), _materials.portal(), shadows: false);
    for (final g in _gates) {
      final at = g.def.at, tint = _color(g.def.tint);
      _frames.add(at.x, at.y, at.z, yaw: at.yaw);
      _gems.add(at.x, at.y, at.z, yaw: at.yaw, color: _asleep);
      _swirls.add(0, -50, 0, color: tint);
      // El de vuelta, en el mundo, no se ve hasta que se abre.
      _frames.add(0, -50, 0);
      _gems.add(0, -50, 0, color: tint);
      _swirls.add(0, -50, 0, color: tint);
    }
    node.addAll([_frames.node, _gems.node, _swirls.node]);
  }

  final List<Portal> _gates;
  final Materials _materials;
  final node = Node(name: 'portales');
  late final Batch _frames, _gems, _swirls;
  late final _grown = List.filled(_gates.length, 0.0);
  late final _signs = List<Label?>.filled(_gates.length, null);
  Label? _home;

  static final _asleep = Vector4(0.30, 0.28, 0.38, 1);
  static Vector4 _color(int rgb) {
    double part(int shift) => math.pow(((rgb >> shift) & 255) / 255, 2.2).toDouble();
    return Vector4(part(16), part(8), part(0), 1);
  }

  /// Óvalo de dos caras que llena el arco.
  static MeshArrays _oval() {
    const strips = 14, rx = 1.46, ry = 1.80, y0 = 0.17, y1 = 3.72, mid = 1.95;
    final b = QuadBuffer(strips * 2);
    double wide(double y) => rx * math.sqrt(math.max(0, 1 - (y - mid) * (y - mid) / (ry * ry)));
    for (final side in const [1.0, -1.0]) {
      for (var i = 0; i < strips; i++) {
        final a = y0 + (y1 - y0) * i / strips, c = y0 + (y1 - y0) * (i + 1) / strips;
        for (final (s, y) in [(-1.0, a), (1.0, a), (1.0, c), (-1.0, c)]) {
          final x = s * side * wide(y);
          b.vertex(x, y, side * 0.03, 0, 0, side, x / rx / 2 + 0.5, (y - mid) / ry / 2 + 0.5, 1, 1, 1);
        }
        b.close();
      }
    }
    return b.build();
  }

  void update(double time, Facing facing) {
    for (var i = 0; i < _gates.length; i++) {
      final g = _gates[i], at = g.def.at, back = g.land.portal;
      if (g.open && _grown[i] != g.grown) {
        if (_grown[i] == 0) {
          final tint = _color(g.def.tint);
          _gems.tint(i * 2, tint);
          _frames.place(i * 2 + 1, back.x, back.y, back.z, yaw: back.yaw);
          _gems.place(i * 2 + 1, back.x, back.y, back.z, yaw: back.yaw);
          _name(i, g.land.def.name);
        }
        // Se pasa un poco de tamaño antes de asentarse.
        final u = _grown[i] = g.grown, k = math.max(0.02, u + math.sin(u * math.pi) * 0.22), lift = 1.95 * (1 - k);
        _swirls
          ..place(i * 2, at.x, at.y + lift, at.z, yaw: at.yaw, sx: k)
          ..place(i * 2 + 1, back.x, back.y + lift, back.z, yaw: back.yaw, sx: k);
      }
      if (_signs[i] case final s?) _show(s, at, facing);
    }
    if (_home case final h?) {
      // Uno para todos: solo se está en un mundo a la vez.
      Spot? near;
      for (var i = 0; i < _gates.length; i++) {
        if (_gates[i].open && _far(_gates[i].land.portal, facing) < 1200) near = _gates[i].land.portal;
      }
      near == null ? h.node.visible = false : _show(h, near, facing);
    }
  }

  static double _far(Spot p, Facing f) => (p.x - f.eye.x) * (p.x - f.eye.x) + (p.z - f.eye.z) * (p.z - f.eye.z);

  void _show(Label l, Spot at, Facing facing) {
    l.node.visible = _far(at, facing) < 1200;
    if (l.node.visible) l.place(at.x, at.y + 4.85, at.z, facing);
  }

  void _name(int i, String name) {
    Future<Label> write(String text) => Label.text(_materials, text, fill: const Color(0xFFFFF3C9), outline: const Color(0xFF4A2F7C), height: 0.55).then((l) {
      node.add(l.node);
      return l;
    });
    write(name).then((l) => _signs[i] = l);
    if (_home == null) write('Pueblo Colorín').then((l) => _home == null ? _home = l : l.node.detach());
  }
}
