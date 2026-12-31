import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import '../avatar/avatar_models.dart';
import '../avatar/avatar_view.dart';
import '../batch.dart';
import '../labels.dart';
import '../materials.dart';
import '../people/people_view.dart';
import '../quality.dart';
import 'adventure_models.dart';

class _Actor {
  _Actor(this.person, this.view);
  final Person person;
  final AvatarView view;

  /// Con qué aspecto y con qué nombre está vestido.
  AvatarLook? look;
  String? called;
  Label? name;
}

/// Lo que la historia pone en los mundos: sus personajes y la armadura de la cueva. Cada cual se crea al acercarse.
class SagaView {
  SagaView(this._adventure, this._models, this._avatars, this._materials, this._quality) {
    _armor = Batch('armadura', _models.prop('armadura'), _materials.matte(glow: 0.35));
    node.add(_armor.node..visible = false);
  }

  final Adventure _adventure;
  final AdventureModels _models;
  final AvatarModels _avatars;
  final Materials _materials;
  final Quality _quality;
  final node = Node(name: 'saga');
  late final Batch _armor;
  final _actors = <Person, _Actor>{};

  void update(double dt, double time, Facing facing) {
    final a = _adventure, mark = a.here?.def.id == WorldId.volcan && !a.armor ? a.here!.mark : null;
    _armor.node.visible = mark != null;
    if (mark != null) {
      if (_armor.length == 0) _armor.add(mark.x, mark.y, mark.z, yaw: mark.yaw);
      _armor.place(0, mark.x, mark.y + 0.06 + math.sin(time * 1.4) * 0.05, mark.z, yaw: mark.yaw + math.sin(time * 0.6) * 0.18);
    }
    for (var i = 0; i < a.cast.length; i++) {
      final p = a.cast[i];
      if (p.visible && (p.distance < 90 || _adventure.filming)) _actors[p] ??= _create(p, i);
      if (_actors[p] case final actor?) _place(actor, dt, facing);
    }
  }

  _Actor _create(Person p, int i) {
    final low = _quality.tier == QualityTier.low, actor = _Actor(p, AvatarView(_avatars, seed: 40 + i, detail: low ? 0.35 : 0.6, outline: !low));
    node.add(actor.view.node);
    return actor;
  }

  /// Se viste al aparecer, y otra vez si cambia de ropa o de nombre.
  void _dress(_Actor actor) {
    final p = actor.person;
    if (!identical(actor.look, p.look)) actor.view.wear(actor.look = p.look);
    if (actor.called == p.name) return;
    final name = actor.called = p.name;
    Label.text(_materials, name, fill: const Color(0xFFFFF3C9), outline: const Color(0xFF4A2F7C), height: 0.36).then((l) {
      if (actor.called != name) return;
      actor.name?.node.detach();
      node.add((actor.name = l).node..visible = false);
    });
  }

  void _place(_Actor actor, double dt, Facing facing) {
    final p = actor.person, at = p.pos, seen = p.visible && (p.distance < 90 || _adventure.filming) && facing.sees(at.x, at.y + 1, at.z), name = actor.name;
    if (p.visible) _dress(actor);
    actor.view.node.visible = seen;
    name?.node.visible = seen && p.distance < 24 && !_adventure.filming;
    if (p.emote case final e?) {
      actor.view.animator.playEmote(e);
      p.emote = null;
    }
    if (!seen) return;
    name?.place(at.x, at.y + PeopleView.nameHeight(p.look), at.z, facing);
    actor.view.animator.setPosture(p.posture);
    actor.view
      ..place(at.x, at.y, at.z, p.yaw)
      ..update(dt);
  }
}
