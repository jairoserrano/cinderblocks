import 'package:flutter_scene/scene.dart';

import '../color.dart';

/// Lo que dibuja a un ser grande de la aventura.
abstract interface class CreatureView {
  List<Node> get nodes;
  void update(double dt, double time);
}

/// El verde del hechizo: así arden los ojos de quien no es dueño de sí.
final spell = linear('#86ff2e');
