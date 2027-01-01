import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import '../adventure/creature_view.dart';
import '../adventure/gear_view.dart';
import '../avatar/avatar_models.dart';
import '../avatar/avatar_view.dart';
import '../discs.dart';
import '../labels.dart';
import '../materials.dart';
import '../quality.dart';
import '../visual.dart';
import 'people_view.dart';

class _Mate {
  _Mate(this.peer, this.view);
  final Peer peer;
  final AvatarView view;
  AvatarLook? worn;
  Label? name;
  GearView? gear;

  /// En quién va montado.
  BossId? riding;
  final beast = Flyer();
  final back = Pos(), was = Pos();
  CreatureView? mount;
  double top = 2.4;
}

/// Dibuja a quienes juegan en la misma isla: su personaje, su nombre y, si está en un menú, unos puntos suspensivos.
class PeersView extends Visual {
  PeersView(this._peers, this._models, this._materials, this._quality, this._facing, this._shadows, this._firstShadow, this._gearFor, this._mountFor)
    : _shown = List.filled(_peers.slots.length, null);

  final Peers _peers;
  final AvatarModels _models;
  final Materials _materials;
  final Quality _quality;
  final Facing _facing;
  final BlobShadows? _shadows;
  final int _firstShadow;
  final List<_Mate?> _shown;
  final _busy = <Label>[];
  Label? _badge;

  /// Hace el equipo de la aventura para un personaje; solo se pide si lo lleva.
  final GearView Function(AvatarView) _gearFor;
  final CreatureView Function(BossId, Flyer) _mountFor;
  double _time = 0;
  @override
  final Node node = Node(name: 'amistades');

  static const _far = 90.0;

  @override
  void update(double dt) {
    _time += dt;
    for (var i = 0; i < _shown.length; i++) {
      final p = _peers.slots[i];
      if (!identical(_shown[i]?.peer, p)) _change(i, p);
      final m = _shown[i];
      if (m != null) _draw(i, m, dt);
    }
  }

  void _change(int i, Peer? p) {
    final old = _shown[i];
    if (old != null) {
      node.remove(old.view.node);
      _saddle(old, null);
      old.name?.node.detach();
      _shadows?.hide(_firstShadow + i);
      if (i < _busy.length) _busy[i].node.visible = false;
    }
    if (p == null) return _shown[i] = null;
    final low = _quality.tier == QualityTier.low;
    final m = _shown[i] = _Mate(p, AvatarView(_models, seed: 40 + i, detail: low ? 0.5 : 0.8, outline: !low));
    node.add(m.view.node);
    if (_badge == null) unawaited(_loadBadge());
  }

  Future<void> _loadBadge() async {
    final b = _badge = Label.empty(), real = await Label.badge(_materials, '…', const Color(0xFFFFFFFF));
    if (!identical(_badge, b)) return;
    for (var i = 0; i < _shown.length; i++) {
      _busy.add(real.twin()..node.visible = false);
      node.add(_busy[i].node);
    }
  }

  /// El nombre se dibuja de nuevo solo si cambió.
  Future<void> _dress(_Mate m) async {
    final look = m.worn = m.peer.look;
    m.top = PeopleView.nameHeight(look) + 0.12;
    unawaited(m.view.wear(look));
    final tag = await Label.text(_materials, look.name, fill: const Color(0xFFBFF6FF), outline: const Color(0xFF1D3B66), height: 0.4);
    if (m.worn != look || !_shown.contains(m)) return;
    m.name?.node.detach();
    node.add((m.name = tag).node..visible = false);
  }

  void _draw(int i, _Mate m, double dt) {
    final p = m.peer, n = p.now, a = m.view.animator;
    if (!identical(m.worn, p.look)) unawaited(_dress(m));
    final dx = n.x - _facing.eye.x, dz = n.z - _facing.eye.z, far = math.sqrt(dx * dx + dz * dz);
    final near = p.placed && far < _far, seen = near && _facing.sees(n.x, n.y + 1, n.z);
    m.view.node.visible = seen && m.worn != null;
    // De lejos el nombre crece para que se encuentren.
    final size = 1 + math.max(0, far - 14) * 0.045;
    m.name?.node.visible = seen;
    if (seen) m.name?.place(n.x, n.y + m.top, n.z, _facing, size);
    if (i < _busy.length) {
      final away = seen && n.has(Pose.away);
      _busy[i].node.visible = away;
      if (away) _busy[i].place(n.x, n.y + m.top + 0.42 * size, n.z, _facing, 0.5 * size);
    }
    final seated = n.has(Pose.sitting) || n.has(Pose.lying);
    near && !seated && n.has(Pose.grounded) ? _shadows?.cast(_firstShadow + i, n.x, n.y, n.z, 0) : _shadows?.hide(_firstShadow + i);
    a.setPosture(
      n.has(Pose.lying)
          ? Posture.lie
          : n.has(Pose.sitting)
          ? Posture.sit
          : Posture.none,
    );
    if (p.emote case final e?) {
      a.playEmote(e);
      p.emote = null;
    }
    if (p.slash) {
      a.slash();
      p.slash = false;
    }
    _ride(m, n, near, dt);
    if (!seen) return;
    if (n.gear & 15 != 0) m.gear ??= _gearFor(m.view);
    m.gear?.update(_time, n.gear, hands: !n.has(Pose.building));
    a.setMotion(seated ? 0 : n.speed, grounded: seated || n.has(Pose.grounded), vy: seated ? 0 : n.vy, swimming: !seated && n.has(Pose.swimming));
    m.view
      ..place(m.back.x, m.back.y, m.back.z, n.yaw)
      ..update(dt);
  }

  void _saddle(_Mate m, BossId? id) {
    if (m.riding == id) return;
    m.riding = id;
    m.mount?.nodes.forEach(node.remove);
    m.mount = id == null ? null : _mountFor(id, m.beast);
    node.addAll(m.mount?.nodes ?? const []);
  }

  /// Coloca la montura bajo quien va en ella; en las de suelo, quien monta sube a su lomo.
  void _ride(_Mate m, Pose n, bool near, double dt) {
    m.back.set(n.x, n.y, n.z);
    _saddle(m, n.mount);
    final mount = m.mount, id = m.riding;
    if (mount == null || id == null) return;
    final s = Foe.of(id).saddle, f = m.beast;
    if (dt > 0) {
      final dx = n.x - m.was.x, dz = n.z - m.was.z;
      f.stride = damp(f.stride, math.min(20, math.sqrt(dx * dx + dz * dz) / dt), 6, dt);
    }
    m.was.set(n.x, n.y, n.z);
    f
      ..visible = near
      ..rainbow = true
      ..flap = s.fly ? 1 : 0
      ..yaw = n.yaw
      ..pos.set(n.x, n.y, n.z);
    if (s.fly) {
      f.pos.set(n.x - math.sin(n.yaw) * s.ahead, n.y - s.up, n.z - math.cos(n.yaw) * s.ahead);
    } else {
      seatOn(f, s, m.back);
    }
    mount.update(dt, _time);
  }
}
