import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart';

import '../discs.dart';
import '../materials.dart';
import '../quality.dart';
import 'adventure_models.dart';
import 'beast_view.dart';
import 'creature_view.dart';
import 'flyer_view.dart';
import 'viper_view.dart';

/// Los siete jefes y la escoba de Malva. Cada cual se crea la primera vez que se ve.
class BeastsView {
  BeastsView(this._adventure, this._models, this._materials, this._quality) {
    if (_quality.shadowResolution > 0) return;
    final shade = _shade = Discs(_materials, _all.length, opacity: 0.55);
    for (var i = 0; i < _all.length; i++) {
      shade.tint(i, Vector4(0, 0, 0, 1));
    }
    node.add(shade.node);
  }

  final Adventure _adventure;
  final AdventureModels _models;
  final Materials _materials;
  final Quality _quality;
  final node = Node(name: 'jefes');

  /// Quién es, dónde está y si es la montura que presta y no el propio jefe.
  late final _all = [for (final b in _adventure.beasts) (b.foe.id, b.body, false), (BossId.malva, _adventure.beast(BossId.malva).mount, true)];
  late final _views = List<CreatureView?>.filled(_all.length, null);

  /// Mancha bajo cada uno, para los aparatos sin sombras proyectadas.
  Discs? _shade;

  void update(double dt, double time) {
    for (var i = 0; i < _all.length; i++) {
      final (id, f, lent) = _all[i];
      if (f.visible && _views[i] == null) {
        final v = _views[i] = lent ? mount(id, f) : _view(id, f, () => identical(_adventure.battle?.boss, f), () => _adventure.viperSize);
        node.addAll(v.nodes);
      }
      _views[i]?.update(dt, time);
      final shade = _shade;
      if (shade == null) continue;
      final ground = f.visible ? _adventure.groundAt(f.pos.x, f.pos.z) : -99.0, up = f.pos.y - ground;
      ground < -20 || up < -0.5 || up > 16 ? shade.hide(i) : shade.set(i, f.pos.x, ground + 0.06, f.pos.z, (lent ? 0.9 : 2.3) * (1 - up * 0.045));
    }
  }

  /// Un amigo grande en el que va montado alguien.
  CreatureView mount(BossId id, Flyer f) => id == BossId.malva
      ? BeastView(f, 'escoba', _models, _materials, wild: 1.1, tame: 1.1, color: '#9dff3a')
      : _view(id, f, () => false, () => Adventure.cosy);

  CreatureView _view(BossId id, Flyer f, bool Function() fighting, double Function() coil) {
    BeastView beast(String name, double wild, double tame, String color, [double feet = 0]) =>
        BeastView(f, name, _models, _materials, wild: wild, tame: tame, color: color, feet: feet, fighting: fighting);
    return switch (id) {
      BossId.tizon => FlyerView(f, _models.dragon, _materials),
      BossId.alba => FlyerView(f, _models.phoenix, _materials, size: 3.3, beat: 4.4),
      BossId.sisi => ViperView(f, coil, _models, _materials, _quality),
      BossId.tragamar => beast('pez', 2.2, 1.5, '#5dffe0'),
      BossId.mandrok => beast('mono', 2, 1.15, '#ffb000', 0.9),
      BossId.ventisca => beast('loba', 2, 1.15, '#8fe8ff', 0.86),
      BossId.malva => beast('bruja', 1.8, 1.35, '#9dff3a'),
    };
  }
}
