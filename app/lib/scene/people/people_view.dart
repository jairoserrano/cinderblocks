import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import '../avatar/avatar_models.dart';
import '../avatar/avatar_view.dart';
import '../discs.dart';
import '../labels.dart';
import '../materials.dart';
import '../quality.dart';
import '../visual.dart';

class _Person {
  _Person(this.state, this.view, this.name, this.marks);
  final NpcState state;
  final AvatarView view;
  final Label name;
  final Map<Mark, Label> marks;

  /// Tiempo sin animar, por estar lejos o fuera de cámara.
  double waiting = 0;

  late final double top = PeopleView.nameHeight(state.npc.look);
}

/// Dibuja a los vecinos con su nombre y sus avisos. Fuera de cámara no se animan y de lejos lo hacen a saltos.
class PeopleView extends Visual {
  PeopleView._(this._quality, this._facing, this._shadows, this._firstShadow);

  final Quality _quality;
  final Facing _facing;
  final BlobShadows? _shadows;
  final int _firstShadow;
  @override
  final Node node = Node(name: 'vecinos');
  final _people = <_Person>[];
  double _time = 0;

  static const _nameDistance = 24.0;

  /// Altura del nombre según el sombrero.
  static double nameHeight(AvatarLook look) => switch (look.hat) {
    'hat_wizard' || 'hat_bunny' || 'hat_unicorn' => 2.85,
    'none' when look.hair != 'hair_spiky' => 2.32,
    _ => 2.42,
  };

  static Future<PeopleView> load(
    Story story,
    AvatarModels models,
    Materials materials,
    Quality quality,
    Facing facing,
    BlobShadows? shadows,
    int firstShadow,
  ) async {
    final view = PeopleView._(quality, facing, shadows, firstShadow);
    final offer = await Label.badge(materials, '!', const Color(0xFFFFD23F)), ready = await Label.badge(materials, '?', const Color(0xFF5CF0C0));
    for (final (i, n) in story.neighbors.indexed) {
      final name = await Label.text(materials, n.npc.name, fill: const Color(0xFFFFF3C9), outline: const Color(0xFF4A2F7C), height: 0.36);
      final p = _Person(
        n,
        AvatarView(models, seed: i + 2, detail: quality.tier == QualityTier.low ? 0.35 : 0.6, outline: quality.tier != QualityTier.low),
        name,
        {Mark.offer: offer.twin(), Mark.ready: ready.twin()},
      );
      view._people.add(p);
      view.node.addAll([p.view.node, p.name.node, for (final m in p.marks.values) m.node]);
    }
    return view;
  }

  /// Viste a los vecinos uno a uno; cada cual aparece cuando está listo.
  Future<void> dress() async {
    for (final p in _people) {
      await p.view.wear(p.state.npc.look);
    }
  }

  @override
  void update(double dt) {
    _time += dt;
    for (var i = 0; i < _people.length; i++) {
      final p = _people[i], n = p.state, at = n.pos, near = n.mode != NpcMode.dentro && n.distance < _quality.viewDistance;
      final seen = near && _facing.sees(at.x, at.y + 1, at.z);
      if (seen) n.seen = true;
      p.view.node.visible = seen;
      p.name.node.visible = seen && n.distance > 0 && n.distance < _nameDistance && !n.talking;
      if (p.name.node.visible) p.name.place(at.x, at.y + p.top, at.z, _facing);
      _updateMarks(p, seen);
      near ? _shadows?.cast(_firstShadow + i, at.x, at.y, at.z, 0) : _shadows?.hide(_firstShadow + i);
      if (n.emote case final e?) {
        p.view.animator.playEmote(e);
        n.emote = null;
      }
      p.waiting += dt;
      if (!seen || n.distance > 30 && p.waiting < 0.08) continue;
      p.view.animator.setMotion(n.speed, grounded: true, vy: 0);
      p.view
        ..place(at.x, at.y, at.z, n.yaw)
        ..update(math.min(p.waiting, 0.1));
      p.waiting = 0;
    }
  }

  void _updateMarks(_Person p, bool seen) {
    final n = p.state;
    for (final e in p.marks.entries) {
      final shown = seen && n.mark == e.key;
      e.value.node.visible = shown;
      if (!shown) continue;
      final s = 0.62 + math.min(1, n.distance / 40) * 0.5;
      e.value.place(n.pos.x, n.pos.y + p.top + 0.32 + s / 2 + math.sin(_time * 3 + n.pos.x) * 0.07, n.pos.z, _facing, s);
    }
  }
}
