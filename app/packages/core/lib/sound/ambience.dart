import 'dart:math' as math;
import 'dart:typed_data';

import '../geom.dart';
import '../world/island.dart';
import 'steps.dart' show Band;
import 'wav.dart';

/// Sonidos del lugar que suenan sin parar.
enum Loop { sea, fountain }

/// Cuántos cantos distintos hay.
const birdSongs = 3;

/// Qué se oye según dónde esté la cámara. No sabe nada de altavoces: solo da volúmenes y avisa de cuándo canta un pájaro.
class Soundscape {
  Soundscape(this._island, this._fountain, this._random);
  final Island _island;
  final Spot _fountain;
  final math.Random _random;
  double _wait = 4;

  /// Volumen 0..1 de cada [Loop].
  final volumes = Float64List(Loop.values.length);

  /// Avanza y devuelve el canto que toca ahora, o -1.
  int update(double dt, double x, double y, double z) {
    final shore = _island.shoreDistance(x, z), high = 1 + math.max(0, y - 6) / 22;
    final near = math.max(0.0, 1 - shore / 46);
    // Tierra adentro queda un rumor: es una isla.
    volumes[Loop.sea.index] = (0.13 + 0.87 * near * near) / high;
    final dx = x - _fountain.x, dy = y - _fountain.y, dz = z - _fountain.z, d = math.sqrt(dx * dx + dy * dy + dz * dz);
    final close = math.max(0.0, 1 - d / 26);
    volumes[Loop.fountain.index] = close * close;

    if ((_wait -= dt) > 0) return -1;
    final zone = _island.zoneAt(x, _island.groundY(x, z) + 0.1, z), wood = zone >= 0 && _island.zones[zone].id == 'bosque';
    _wait = (wood ? 2.5 : 6) + _random.nextDouble() * (wood ? 4 : 11);
    // En mar abierto y en las nubes no hay pájaros.
    return shore <= 0 || y > 30 ? -1 : _random.nextInt(birdSongs);
  }
}

Uint8List synthesizeLoop(Loop l) => encodeWav(renderLoop(l));

Float64List renderLoop(Loop l) {
  final (seconds, peak) = switch (l) {
    Loop.sea => (18, 0.75),
    Loop.fountain => (6, 0.6),
  };
  // Se calcula un segundo de más y se funde con el principio: al repetir no se nota la costura.
  const seam = soundRate;
  final n = seconds * soundRate, raw = Float64List(n + seam), random = math.Random(11);
  switch (l) {
    case Loop.sea:
      final noise = Band(70, 700);
      for (var i = 0; i < raw.length; i++) {
        final t = i / n * math.pi * 2;
        // Dos trenes de olas de 9 y 6 segundos que nunca coinciden igual.
        final swell = 0.5 + 0.3 * math.sin(t * 2) + 0.2 * math.sin(t * 3 + 1.3);
        if (i & 63 == 0) noise.high = 380 + 1500 * swell * swell;
        raw[i] = noise.next(random.nextDouble() * 2 - 1) * (0.3 + 0.7 * swell);
      }
    case Loop.fountain:
      final noise = Band(700, 3200);
      for (var i = 0; i < raw.length; i++) {
        raw[i] = noise.next(random.nextDouble() * 2 - 1) * 0.55;
      }
      // Gotas: tonos muy cortos que suben.
      for (var i = 0; i < raw.length - 2000; i += 500 + random.nextInt(1500)) {
        final hz = 550 + random.nextDouble() * 900, level = 0.05 + random.nextDouble() * 0.13;
        var phase = 0.0;
        for (var k = 0; k < 1500; k++) {
          phase += hz * (1 + k / 2600) / soundRate;
          raw[i + k] += math.sin(phase * math.pi * 2) * level * math.exp(-k / 330) * math.min(1, k / 40);
        }
      }
  }
  final out = Float64List.sublistView(raw, 0, n);
  for (var i = 0; i < seam; i++) {
    final a = i / seam * math.pi / 2;
    out[i] = raw[i] * math.sin(a) + raw[n + i] * math.cos(a);
  }
  normalize(out, peak);
  return out;
}

/// (Hz al empezar, Hz al acabar, inicio, duración) de cada silbido.
const _birds = <List<(double, double, double, double)>>[
  [(2500, 3300, 0, 0.08), (2500, 3300, 0.15, 0.08), (3400, 2700, 0.32, 0.16)],
  [(3100, 2450, 0, 0.17), (2450, 2950, 0.24, 0.13), (2900, 2500, 0.42, 0.2)],
  [(3700, 3300, 0, 0.05), (3700, 3300, 0.08, 0.05), (3700, 3300, 0.16, 0.05), (3700, 3300, 0.24, 0.05), (3300, 4000, 0.34, 0.14)],
];

Uint8List synthesizeBird(int song) {
  final mix = Float64List((0.75 * soundRate).round());
  for (final (from, to, at, length) in _birds[song]) {
    final start = (at * soundRate).round(), n = (length * soundRate).round();
    var phase = 0.0;
    for (var i = 0; i < n; i++) {
      final k = i / n, s = math.sin(k * math.pi);
      phase += (from + (to - from) * k) / soundRate;
      mix[start + i] += math.sin(phase * math.pi * 2) * s * s;
    }
  }
  normalize(mix, 0.6);
  return encodeWav(mix);
}
