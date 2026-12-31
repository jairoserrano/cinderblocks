import 'package:flutter_scene/scene.dart';

/// Parte visible de un sistema. Lee el estado del núcleo y lo dibuja; nunca lo modifica.
/// update corre en cada frame: sin crear listas, matrices ni cadenas dentro.
abstract class Visual {
  Node get node;
  void update(double dt);
  void dispose() {}
}
