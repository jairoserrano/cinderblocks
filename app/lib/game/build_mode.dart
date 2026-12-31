import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' show PerspectiveCamera, Size2D;
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart' show Vector2;

import '../scene/build/build_preview.dart';
import 'controls.dart';
import 'hud.dart';
import 'input_mode.dart';

/// Construir. Cada aparato apunta a su manera: ratón y dedo señalan en la pantalla, el mando mira en primera persona con
/// una cruz en el centro, y el control de la tele mueve un cursor de celda en celda.
class BuildMode {
  BuildMode(this._builder, this._preview, this._voxels, this._furniture, this._player, this._follow, this._controls, this._hud, this._camera);
  final Builder _builder;
  final BuildPreview _preview;
  final VoxelGrid _voxels;
  final FurnitureStore _furniture;
  final Player _player;
  final FollowCamera _follow;
  final Controls _controls;
  final HudModel _hud;
  final PerspectiveCamera _camera;

  bool active = false;

  /// Con el cursor el personaje se queda quieto y la cámara sigue a [focus].
  bool get usesCursor => active && _controls.mode.value == InputMode.remote;
  final Pos focus = Pos();
  final _ray = Ray();
  int _x = 0, _y = 0, _z = 0, _quarter = 0;
  double _held = 0;
  bool _inLot = false;

  static const _range = 26, _tilt = 0.38;

  void set({required bool on}) {
    if (active == on) return;
    active = on;
    if (on) {
      recenter();
    } else {
      _follow.hold = null;
      _preview.hide();
    }
    sync();
  }

  /// El cursor vuelve delante del personaje.
  void recenter() {
    final p = _player.pos;
    _quarter = quarterTurn(_follow.yaw);
    _x = (p.x + math.sin(_player.yaw) * 2.5).floor();
    _z = (p.z + math.cos(_player.yaw) * 2.5).floor();
    _y = _builder.settle(_x, (p.y + 0.1).floor(), _z);
    focus.set(p.x, p.y, p.z);
    // Con el mando se apunta con la cruz: mirando al frente no habría nada al alcance.
    if (_controls.mode.value == InputMode.gamepad) _follow.pitch = math.max(_follow.pitch, 0.42);
  }

  void turnView() => _quarter = (_quarter + 1) % 4;

  /// Pasa a la interfaz lo que cambió.
  void sync() {
    _inLot = Lot.contains(_player.pos.x, _player.pos.z);
    _hud.build.value = active
        ? BuildView(tool: _builder.tool, blocks: _voxels.count, furniture: _furniture.items.length, canUndo: _builder.canUndo, inLot: _inLot)
        : null;
  }

  void act({bool remove = false}) {
    if (remove) _aim(0, remove: true);
    final error = _builder.act();
    if (error != null) _hud.toasts.add(error);
  }

  /// Clic o toque en un punto de la pantalla.
  void actAt(double x, double y, {required bool remove}) {
    _builder.aim(_through(x, y), _follow.yaw, remove: remove);
    act();
  }

  void update(double dt) {
    if (!active) return;
    if (Lot.contains(_player.pos.x, _player.pos.z) != _inLot) sync();
    _aim(dt);
    _preview.update(dt);
  }

  void _aim(double dt, {bool remove = false}) {
    switch (_controls.mode.value) {
      case InputMode.remote:
        _follow
          ..hold = 9
          ..ease(_quarter * math.pi / 2 + _tilt, 0.72, 5, dt);
        if (dt > 0) _step(dt);
        focus.set(damp(focus.x, _x + 0.5, 12, dt), damp(focus.y, _y - 0.6, 8, dt), damp(focus.z, _z + 0.5, 12, dt));
        _builder.aimCell(_x, _y, _z, _quarter * math.pi / 2, remove: remove);
      case InputMode.gamepad:
        _follow.hold = 1.4;
        final e = _camera.position, t = _camera.target, dx = t.x - e.x, dy = t.y - e.y, dz = t.z - e.z, d = math.sqrt(dx * dx + dy * dy + dz * dz);
        if (d > 0) _builder.aim(_ray..set(e.x, e.y, e.z, dx / d, dy / d, dz / d), _follow.yaw, remove: remove);
      default:
        _follow.hold = null;
        final p = _controls.pointer;
        p == null ? _builder.plan.kind = PlanKind.none : _builder.aim(_through(p.dx, p.dy), _follow.yaw, remove: remove);
    }
  }

  /// Un paso al pulsar y, si se mantiene, varios seguidos.
  void _step(double dt) {
    final right = _controls.right.round(), forward = _controls.forward.round();
    if (right == 0 && forward == 0) {
      _held = 0;
      return;
    }
    final first = _held == 0;
    _held += dt;
    if (!first && _held < 0.38) return;
    if (!first) _held -= 0.11;
    final a = _quarter * math.pi / 2, s = math.sin(a).round(), c = math.cos(a).round();
    final x = _x + s * forward - c * right, z = _z + c * forward + s * right;
    if ((x - _player.pos.x).abs() > _range || (z - _player.pos.z).abs() > _range || !Grid.contains(x, 0, z)) return;
    _x = x;
    _z = z;
    _settle();
  }

  void _settle() => _y = _builder.settle(_x, _y, _z);

  /// Tras poner o quitar, el cursor sube o baja con la columna.
  void changed() {
    if (active) _settle();
    sync();
  }

  Ray _through(double x, double y) {
    final v = _controls.view, r = _camera.screenPointToRay(Vector2(x, y), Size2D(v.width, v.height)), o = r.origin, d = r.direction.normalized();
    return _ray..set(o.x, o.y, o.z, d.x, d.y, d.z);
  }
}
