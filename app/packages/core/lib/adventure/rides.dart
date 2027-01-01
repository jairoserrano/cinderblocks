import 'dart:math' as math;

import '../geom.dart';
import 'flyer.dart';
import 'foes.dart';

/// Un jefe en la partida: su cuerpo, si ya es de los nuestros y en qué se sube uno cuando lo es.
class Beast {
  Beast(this.foe);
  final Foe foe;
  final body = Flyer();

  /// Malva no se deja montar: presta su escoba.
  late final Flyer mount = foe.id == BossId.malva ? Flyer() : body;
  bool friend = false;

  /// Metros, en planta, hasta quien juega.
  double distance = 1e9;
}

/// Dónde va sentado quien monta en [f].
void seatOn(Flyer f, Saddle s, Pos out) => out.set(f.pos.x + math.sin(f.yaw) * s.ahead, f.pos.y + s.up, f.pos.z + math.cos(f.yaw) * s.ahead);
