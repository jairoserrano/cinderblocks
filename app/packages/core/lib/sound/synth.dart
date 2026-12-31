import 'dart:math' as math;
import 'dart:typed_data';

import '../events.dart';
import 'wav.dart';

enum _Wave { sine, triangle, square, saw }

/// Un tono que se desliza de [from] a [to] Hz entre [at] y [at] + [length] segundos.
class _Tone {
  const _Tone(this.wave, this.from, this.to, this.at, this.length, this.volume);
  final _Wave wave;
  final double from, to, at, length, volume;
}

List<_Tone> _notes(_Wave w, List<double> hz, double every, double length, double volume) => [
  for (final (i, f) in hz.indexed) _Tone(w, f, f, i * every, length, volume),
];

/// Melodía propia: semitonos desde do central, inicio y duración en corcheas.
const _melody = [
  (7, 0, 1), (9, 1, 1), (12, 2, 2), (16, 4, 1), (14, 5, 1), (12, 6, 1), (9, 7, 1), (14, 8, 2), (7, 10, 1), (12, 11, 4), //
  (-12, 0, 4), (-5, 4, 4), (-7, 8, 3), (-12, 11, 5), (4, 11, 4),
];

List<_Tone> _score(Cue cue) => switch (cue) {
  Cue.click => const [_Tone(_Wave.triangle, 620, 880, 0, 0.07, 0.35)],
  Cue.star => _notes(_Wave.sine, const [988, 1319, 1976], 0.07, 0.28, 0.5),
  Cue.jump => const [_Tone(_Wave.square, 260, 620, 0, 0.16, 0.16)],
  Cue.land => const [_Tone(_Wave.sine, 170, 60, 0, 0.12, 0.6)],
  Cue.bounce => const [_Tone(_Wave.sine, 180, 720, 0, 0.26, 0.5), _Tone(_Wave.triangle, 360, 900, 0.05, 0.2, 0.2)],
  Cue.checkpoint => _notes(_Wave.triangle, const [523, 659, 784, 1047], 0.09, 0.32, 0.5),
  Cue.place => const [_Tone(_Wave.triangle, 300, 190, 0, 0.09, 0.6), _Tone(_Wave.square, 900, 500, 0, 0.03, 0.1)],
  Cue.remove => const [_Tone(_Wave.triangle, 240, 420, 0, 0.08, 0.45), _Tone(_Wave.square, 500, 180, 0.03, 0.07, 0.1)],
  Cue.talk => [
    for (final (i, f) in const [430.0, 540.0, 480.0].indexed) _Tone(_Wave.triangle, f, f * 1.12, i * 0.065, 0.06, 0.28),
  ],
  Cue.quest => [
    ..._notes(_Wave.triangle, const [587, 740, 880, 1175], 0.1, 0.3, 0.45),
    for (final f in const [740.0, 880.0, 1480.0]) _Tone(_Wave.sine, f, f, 0.42, 0.6, 0.25),
  ],
  Cue.error => const [_Tone(_Wave.triangle, 230, 216, 0, 0.11, 0.45), _Tone(_Wave.triangle, 185, 174, 0.1, 0.11, 0.45)],
  Cue.door => const [_Tone(_Wave.saw, 150, 250, 0, 0.2, 0.07), _Tone(_Wave.triangle, 170, 95, 0.2, 0.1, 0.6)],
  Cue.splash => const [
    _Tone(_Wave.sine, 700, 120, 0, 0.3, 0.4),
    _Tone(_Wave.triangle, 1500, 300, 0.04, 0.22, 0.12),
    _Tone(_Wave.sine, 260, 520, 0.24, 0.16, 0.25),
  ],
  Cue.piano => [
    for (final (note, at, length) in _melody)
      for (final f in [261.63 * math.pow(2, note / 12)]) ...[
        _Tone(_Wave.triangle, f, f, at * 0.17, length * 0.17 + 0.35, note < 0 ? 0.3 : 0.4),
        _Tone(_Wave.sine, f * 2, f * 2, at * 0.17, length * 0.1 + 0.12, 0.1),
      ],
  ],
};

/// Efectos cortos calculados: no hay archivos de sonido. Devuelve un .wav mono de 16 bits.
Uint8List synthesize(Cue cue) {
  const rate = soundRate;
  final tones = _score(cue), seconds = tones.fold(0.0, (m, t) => math.max(m, t.at + t.length)) + 0.02;
  final mix = Float64List((seconds * rate).ceil());
  for (final t in tones) {
    final start = (t.at * rate).round(), n = (t.length * rate).round(), slide = math.log(t.to / t.from), rise = 0.008 * rate;
    var phase = 0.0;
    for (var i = 0; i < n && start + i < mix.length; i++) {
      final k = i / n, u = phase % 1;
      // Sube en 8 ms y se apaga poco a poco, sin chasquidos.
      final level = i < rise ? math.pow(t.volume / 1e-4, i / rise) * 1e-4 : t.volume * math.pow(1e-4 / t.volume, (i - rise) / (n - rise));
      mix[start + i] +=
          level *
          switch (t.wave) {
            _Wave.sine => math.sin(u * math.pi * 2),
            _Wave.triangle => 1 - 4 * (u - 0.5).abs(),
            _Wave.square => u < 0.5 ? 1.0 : -1.0,
            _Wave.saw => u * 2 - 1,
          };
      phase += t.from * math.exp(slide * k) / rate;
    }
  }
  return encodeWav(mix);
}
