import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks/scene/quality.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Scene.initializeStaticResources();
  final scene = Scene()..add(await loadScene('assets/models/avatar.glb'));
  debugPrint('listo ${blocks.length} ${Quality.high.tier}');
  runApp(SceneView(scene));
}
