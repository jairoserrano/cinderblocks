import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Banco de pruebas: muestra una escena desde varios puntos, guarda una captura de cada uno y mide los frames.
/// VISOR_OUT es la carpeta de salida; al terminar cierra la aplicación.
/// LIENZO=1600x900 captura a ese tamaño aunque no quepa en la ventana.
class Shot {
  const Shot(this.name, this.eye, this.target, [this.before, this.fov = 1, this.live]);
  final String name;
  final (double, double, double) eye, target;
  final void Function()? before;
  final double fov;

  /// Cámara que se mueve con la escena; manda sobre [eye] y [target].
  final ((double, double, double), (double, double, double)) Function()? live;
}

final _dir = Platform.environment['VISOR_OUT'] ?? Directory.systemTemp.path;
void log(Object s) {
  debugPrint('VISOR $s');
  Directory(_dir).createSync(recursive: true);
  File('$_dir/visor.log').writeAsStringSync('$s\n', mode: FileMode.append);
}

Future<void> runViewer(Future<(Scene, void Function(double), List<Shot>)> Function() load) async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (d) => log('ERROR ${d.exceptionAsString()}\n${d.stack.toString().split('\n').take(12).join('\n')}');
  try {
    final sw = Stopwatch()..start();
    await Scene.initializeStaticResources();
    final (scene, tick, shots) = await load();
    log('cargado en ${sw.elapsedMilliseconds} ms');
    runApp(_Viewer(scene, tick, shots));
  } catch (e, s) {
    log('ERROR $e\n${s.toString().split('\n').take(25).join('\n')}');
    exit(1);
  }
}

final _canvas = Platform.environment['LIENZO']?.split('x').map(double.parse).toList();

class _Viewer extends StatefulWidget {
  const _Viewer(this.scene, this.tick, this.shots);
  final Scene scene;
  final void Function(double) tick;
  final List<Shot> shots;
  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  final _key = GlobalKey();
  final _raster = <double>[];
  late Shot _now = widget.shots.first;
  double _last = 0;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback((ts) => _raster.addAll(ts.map((f) => f.rasterDuration.inMicroseconds / 1000)));
    _run();
  }

  Future<void> _run() async {
    await Future<void>.delayed(const Duration(seconds: 3));
    // SOLO=texto,texto guarda solo las tomas cuyo nombre los contiene; las demás se preparan igual.
    final only = Platform.environment['SOLO']?.split(',');
    for (final s in widget.shots) {
      s.before?.call();
      if (only != null && !only.any(s.name.contains)) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        continue;
      }
      setState(() => _now = s);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      _raster.clear();
      await Future<void>.delayed(const Duration(milliseconds: 700));
      final r = [..._raster]..sort();
      if (r.isNotEmpty) log('${s.name}: raster mediana ${r[r.length ~/ 2].toStringAsFixed(1)} ms, ${r.length} frames en 0.7 s');
      final img = await (_key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      await File('$_dir/${s.name}.png').writeAsBytes((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    }
    log('FIN');
    exit(0);
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: OverflowBox(
      alignment: Alignment.topLeft,
      minWidth: _canvas?[0],
      maxWidth: _canvas?[0],
      minHeight: _canvas?[1],
      maxHeight: _canvas?[1],
      child: RepaintBoundary(
        key: _key,
        child: SceneView(
          widget.scene,
          onTick: (e, _) {
            final t = e.inMicroseconds / 1e6;
            widget.tick((t - _last).clamp(0, 0.1));
            _last = t;
          },
          cameraBuilder: (_) {
            final (e, t) = _now.live?.call() ?? (_now.eye, _now.target);
            return PerspectiveCamera(fovRadiansY: _now.fov, position: vm.Vector3(e.$1, e.$2, e.$3), target: vm.Vector3(t.$1, t.$2, t.$3));
          },
        ),
      ),
    ),
  );
}
