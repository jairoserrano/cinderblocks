import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../color.dart';
import '../materials.dart';
import 'adventure_models.dart';
import 'creature_view.dart';

/// Una pieza que gira sobre su articulación.
class _Joint {
  _Joint(this.node, this._at);
  final Node node;
  final Vector3 _at;
  final _m = Matrix4.identity();

  /// [x] cabecea, [y] gira y [z] ladea.
  void turn(double x, [double y = 0, double z = 0]) => node.localTransform = _m
    ..setIdentity()
    ..setTranslationRaw(_at.x, _at.y, _at.z)
    ..rotateY(y)
    ..rotateX(x)
    ..rotateZ(z);
}

/// Un jefe hecho de piezas: el mono, la loba, el pez del abismo, la bruja o su escoba. Hechizado es enorme; al despertar encoge
/// hasta el tamaño en que se puede montar.
class BeastView implements CreatureView {
  BeastView(
    this._flyer,
    String name,
    AdventureModels models,
    this._materials, {
    required this.wild,
    required this.tame,
    required String color,
    this.feet = 0,
    this.fighting,
  }) : _own = linear(color),
       _glow = _materials.matte(glow: 1, color: spell) {
    for (final part in _parts[name]!) {
      final full = part.isEmpty ? name : '${name}_$part',
          piece = models.piece(full),
          n = Node(name: full, mesh: name == 'bruja' ? _lit(piece.mesh) : piece.mesh);
      if (models.glow(full) case final g?) n.add(Node(name: 'brasas', mesh: Mesh(g, _glow))..shadowCastingMode = ShadowCastingMode.off);
      node.add(n);
      _joints.add(_Joint(n, piece.at));
    }
    _pose = switch (name) {
      'mono' => _ape,
      'loba' => _wolf,
      'pez' => _fish,
      'bruja' => _witch,
      _ => _broom,
    };
    node.visible = false;
  }

  /// En su cueva no entra el sol: a la bruja la alumbra su propia magia.
  Mesh _lit(Mesh m) => Mesh(m.primitives.first.geometry, _materials.matte(glow: 0.5));

  static const _parts = {
    'mono': ['cuerpo', 'cabeza', 'brazo_L', 'brazo_R', 'pierna_L', 'pierna_R'],
    'loba': ['cuerpo', 'cabeza', 'delante_L', 'delante_R', 'detras_L', 'detras_R', 'cola'],
    'pez': ['cuerpo', 'boca', 'aleta_L', 'aleta_R', 'cola'],
    'bruja': ['cuerpo', 'cabeza', 'brazo_L', 'brazo_R', 'tunica'],
    'escoba': [''],
  };

  final Flyer _flyer;
  final Materials _materials;

  /// Tamaño hechizado y amigo, y metros del suelo a su centro (sin escalar).
  final double wild, tame, feet;

  /// Si está peleando ahora mismo: entonces siempre es enorme.
  final bool Function()? fighting;
  final Vector4 _own;
  final Material _glow;
  final _hue = Vector4.all(1);
  final node = Node(name: 'bestia');
  @override
  List<Node> get nodes => [node];
  final _joints = <_Joint>[];
  final _m = Matrix4.identity();
  late final void Function(Flyer f, double t) _pose;
  double _step = 0, _size = 0, _lean = 0, _was = 0;

  /// Lo que se agacha, sin escalar.
  double _sink = 0;

  @override
  void update(double dt, double time) {
    final f = _flyer;
    if (node.visible != f.visible) node.visible = f.visible;
    if (!f.visible) {
      _size = 0;
      return;
    }
    final want = f.rainbow && !(fighting?.call() ?? false) ? tame : wild;
    _size = _size == 0 ? want : damp(_size, want, 2.2, dt);
    _step += f.stride * dt / (_size * 0.62);
    // Se inclina al girar.
    final turn = dt > 0 ? angleDelta(_was, f.yaw) / dt : 0.0;
    _was = f.yaw;
    _lean = damp(_lean, (turn * 0.16 * math.min(1, f.stride / 8)).clamp(-0.45, 0.45), 5, dt);
    _sink = 0;
    _pose(f, time);
    node.localTransform = _m
      ..setIdentity()
      ..setTranslationRaw(f.pos.x, f.pos.y + (feet - _sink) * _size, f.pos.z)
      ..rotateY(f.yaw)
      ..rotateX(f.pitch)
      ..rotateZ(-_lean)
      ..scaleByDouble(_size, _size, _size, 1);
    final base = f.rainbow ? _own : spell, pulse = 0.85 + 0.25 * math.sin(time * (f.rainbow ? 1.8 : 5.5));
    _materials.setColor(_glow, _hue..setValues(base.x * pulse, base.y * pulse, base.z * pulse, 1));
  }

  void _ape(Flyer f, double t) {
    final walk = math.min(1.0, f.stride / 3), s = math.sin(_step), c = math.cos(_step), breath = math.sin(t * (1.5 + f.tired * 4)) * (0.02 + f.tired * 0.03);
    // Quieto y furioso, se golpea el pecho.
    final drum = f.jaw * (1 - f.raise) * (1 - walk) * (1 - f.tired), beat = math.sin(t * 15);
    _sink = f.tired * 0.16 + walk * (0.05 + 0.03 * c.abs()) - f.raise * 0.05;
    _joints[0].turn(breath + walk * 0.32 + f.tired * 0.42 - f.raise * 0.16 - drum * 0.1, walk * s * 0.05);
    _joints[1].turn(
      -walk * 0.18 + f.tired * 0.5 - f.raise * 0.3 - drum * 0.25 + math.sin(t * 0.8) * 0.04,
      math.sin(t * 0.55) * 0.16 * (1 - f.tired) * (1 - walk),
    );
    for (var i = 0; i < 2; i++) {
      final side = i == 0 ? 1.0 : -1.0;
      _joints[2 + i].turn(
        -walk * (0.35 + s * side * 0.65) - f.raise * 2.55 - f.tired * 0.5 - drum * (1.15 + beat * side * 0.3) + breath,
        -drum * side * 0.5,
        side * (0.1 + breath + f.raise * 0.12 - drum * 0.35),
      );
      _joints[4 + i].turn(walk * s * side * 0.6 - f.tired * 0.5, 0, side * f.raise * 0.1);
    }
  }

  void _wolf(Flyer f, double t) {
    final walk = math.min(1.0, f.stride / 3), run = ((f.stride - 6) / 5).clamp(0.0, 1.0), s = math.sin(_step), c = math.cos(_step);
    final breath = math.sin(t * (1.7 + f.tired * 4)) * (0.012 + f.tired * 0.025), howl = f.jaw * (1 - run);
    _sink = f.tired * 0.42 - run * math.max(0, s) * 0.12 - walk * (1 - run) * c.abs() * 0.03 + f.raise * 0.1 * (1 - run);
    _joints[0].turn(breath + run * c * 0.13 + f.raise * 0.1, 0, walk * (1 - run) * s * 0.03);
    _joints[1].turn(
      breath * 2 + f.tired * 0.5 - howl * 0.4 + f.raise * 0.3 - run * c * 0.1,
      math.sin(t * 0.6) * 0.2 * (1 - walk) * (1 - f.tired),
      math.sin(t * 0.43) * 0.06,
    );
    for (var i = 0; i < 2; i++) {
      final side = i == 0 ? 1.0 : -1.0;
      // Al trote van en diagonal; al galope, las dos de delante y las dos de detrás.
      final front = lerp(s * side, math.sin(_step + side * 0.25), run), back = lerp(-s * side, math.sin(_step + 2.4 + side * 0.25), run);
      _joints[2 + i].turn(walk * front * (0.55 + run * 0.35) - f.tired * 1.3, 0, side * f.tired * 0.12);
      _joints[4 + i].turn(walk * back * (0.55 + run * 0.35) + f.tired * 1.15, 0, side * f.tired * 0.2);
    }
    _joints[6].turn(0.12 - run * 0.35 + f.tired * 0.3 + math.sin(t * 2.1) * 0.06, math.sin(t * (f.rainbow ? 5.5 : 1.4)) * (f.rainbow ? 0.45 : 0.22));
  }

  void _fish(Flyer f, double t) {
    final k = 1 + math.min(1.6, f.stride / 8), wave = math.sin(t * 3.4 * k), dry = f.tired;
    _sink = -math.sin(t * 1.4) * 0.05 * (1 - dry);
    _joints[0].turn(-f.raise * 0.2, 0, dry * (0.32 + math.sin(t * 7) * 0.05));
    _joints[1].turn(0.06 + f.jaw * 0.62 + math.sin(t * 1.9) * 0.04 + dry * (0.3 + 0.2 * math.sin(t * 5)), 0, dry * 0.32);
    for (var i = 0; i < 2; i++) {
      final side = i == 0 ? 1.0 : -1.0;
      _joints[2 + i].turn(0, side * math.sin(t * 2.6 * k) * 0.18, side * (math.sin(t * 2.6 * k + 0.9) * 0.35 + dry * 0.35 - f.raise * 0.5));
    }
    _joints[4].turn(0, wave * (0.42 - dry * 0.2));
  }

  void _witch(Flyer f, double t) {
    final cackle = f.jaw * math.sin(t * 24) * 0.05, slow = math.sin(t * 1.3), go = math.min(1.0, f.stride / 9);
    _sink = -slow * 0.05 - cackle * 0.4;
    _joints[0].turn(go * 0.35 + f.tired * 0.5 - f.raise * 0.12 + cackle);
    _joints[1].turn(-go * 0.2 + f.tired * 0.55 - f.jaw * 0.3 + cackle * 2, math.sin(t * 0.7) * 0.22 * (1 - f.tired), math.sin(t * 0.9) * 0.14);
    for (var i = 0; i < 2; i++) {
      final side = i == 0 ? 1.0 : -1.0;
      _joints[2 + i].turn(
        -f.raise * 1.15 + f.tired * 0.4 + math.sin(t * 1.7 + i) * 0.12 + go * 0.3,
        side * (f.raise * 0.3 + math.sin(t * 1.1 + i * 2) * 0.08),
        side * (f.raise * 0.55 - f.tired * 0.35),
      );
    }
    _joints[4].turn(0.08 + slow * 0.08 + go * 0.75 + f.tired * 0.15, 0, math.sin(t * 1.9) * 0.06);
  }

  void _broom(Flyer f, double t) => _joints[0].turn(math.sin(t * 2.3) * 0.03);
}
