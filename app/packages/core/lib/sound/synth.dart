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
  // Metal contra metal, claro y corto.
  Cue.clang => const [
    _Tone(_Wave.triangle, 1480, 1460, 0, 0.34, 0.34),
    _Tone(_Wave.sine, 2210, 2190, 0, 0.42, 0.24),
    _Tone(_Wave.square, 3300, 900, 0, 0.03, 0.12),
  ],
  // El soplido que suelta la bola.
  Cue.puff => const [_Tone(_Wave.saw, 120, 60, 0, 0.26, 0.3), _Tone(_Wave.sine, 340, 110, 0, 0.3, 0.35)],
  Cue.hurt => const [_Tone(_Wave.triangle, 420, 190, 0, 0.18, 0.45), _Tone(_Wave.triangle, 330, 150, 0.1, 0.2, 0.35)],
  Cue.bell => [
    for (final at in const [0.0, 0.75, 1.5])
      for (final (hz, v) in const [(392.0, 0.42), (784.0, 0.2), (1177.0, 0.13), (1650.0, 0.08)]) _Tone(_Wave.sine, hz, hz * 0.998, at, 1.5, v),
  ],
  // El canto del fénix: sube, se dobla y brilla.
  Cue.cry => const [
    _Tone(_Wave.sine, 740, 1480, 0, 0.32, 0.38),
    _Tone(_Wave.triangle, 1480, 1110, 0.3, 0.42, 0.3),
    _Tone(_Wave.sine, 1110, 1865, 0.7, 0.5, 0.34),
    _Tone(_Wave.sine, 2220, 2960, 0.72, 0.5, 0.12),
  ],
  // Un siseo travieso, más de cosquillas que de miedo.
  Cue.hiss => [
    for (var i = 0; i < 9; i++) _Tone(_Wave.square, 3900 - i * 170, 3300 - i * 150, i * 0.05, 0.075, 0.045),
    const _Tone(_Wave.triangle, 240, 120, 0, 0.6, 0.24),
  ],
  // Burbujas enormes que suben del fondo.
  Cue.gulp => const [
    _Tone(_Wave.sine, 70, 210, 0, 0.22, 0.5),
    _Tone(_Wave.sine, 95, 300, 0.2, 0.2, 0.44),
    _Tone(_Wave.triangle, 130, 46, 0.36, 0.8, 0.42),
    _Tone(_Wave.saw, 62, 40, 0.36, 0.85, 0.2),
    _Tone(_Wave.sine, 420, 900, 0.9, 0.12, 0.16),
  ],
  // Un aullido que sube, se queda y tiembla.
  Cue.howl => [
    const _Tone(_Wave.saw, 110, 230, 0, 0.4, 0.16),
    const _Tone(_Wave.triangle, 220, 470, 0.05, 0.4, 0.34),
    for (var i = 0; i < 5; i++) _Tone(_Wave.triangle, 470 + (i.isEven ? 16 : -12), 460 - i * 14, 0.4 + i * 0.13, 0.2, 0.3 - i * 0.03),
    const _Tone(_Wave.saw, 150, 70, 0.5, 0.8, 0.18),
  ],
  // La risa de la bruja: baja a saltitos.
  Cue.cackle => [
    for (var i = 0; i < 7; i++) ...[
      _Tone(_Wave.square, 760 - i * 46 + (i.isEven ? 90 : 0), 600 - i * 40, i * 0.125, 0.1, 0.12),
      _Tone(_Wave.triangle, 980 - i * 60, 700 - i * 44, i * 0.125, 0.1, 0.26),
    ],
    const _Tone(_Wave.saw, 180, 70, 0.8, 0.7, 0.14),
  ],
  // La tierra tiembla bajo los pies.
  Cue.rumble => [for (var i = 0; i < 8; i++) _Tone(i.isEven ? _Wave.saw : _Wave.triangle, 58 + i * 3, 42 + i * 2, i * 0.11, 0.18, 0.22 + i * 0.02)],
  Cue.slam => const [_Tone(_Wave.sine, 150, 34, 0, 0.5, 0.75), _Tone(_Wave.saw, 90, 38, 0, 0.36, 0.3), _Tone(_Wave.square, 420, 60, 0, 0.08, 0.16)],
  Cue.thud => const [_Tone(_Wave.sine, 210, 62, 0, 0.16, 0.6), _Tone(_Wave.square, 520, 120, 0, 0.05, 0.14)],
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
  Cue.meow => const [
    _Tone(_Wave.triangle, 620, 940, 0, 0.13, 0.3),
    _Tone(_Wave.triangle, 940, 560, 0.12, 0.26, 0.32),
    _Tone(_Wave.saw, 940, 560, 0.12, 0.2, 0.05),
  ],
  // Tilín de moneda: dos campanitas a la vez que se apagan.
  Cue.coin => const [
    _Tone(_Wave.sine, 1568, 1568, 0, 0.26, 0.3),
    _Tone(_Wave.sine, 2349, 2349, 0.03, 0.34, 0.22),
    _Tone(_Wave.sine, 3136, 3136, 0.09, 0.3, 0.12),
  ],
  Cue.buy => _notes(_Wave.triangle, const [659, 880, 1109, 1319], 0.08, 0.3, 0.4),
  Cue.spark => _notes(_Wave.sine, const [1319, 1760], 0.06, 0.22, 0.4),
  Cue.win => [
    ..._notes(_Wave.triangle, const [523, 659, 784, 1047, 784, 1047, 1319], 0.1, 0.34, 0.42),
    for (final f in const [523.0, 784.0, 1319.0, 1568.0]) _Tone(_Wave.sine, f, f, 0.72, 0.9, 0.2),
  ],
  Cue.roar => const [
    _Tone(_Wave.saw, 95, 150, 0, 0.35, 0.3),
    _Tone(_Wave.saw, 150, 62, 0.33, 0.9, 0.34),
    _Tone(_Wave.square, 77, 48, 0.3, 0.95, 0.2),
    _Tone(_Wave.triangle, 210, 90, 0.05, 1.1, 0.3),
  ],
  Cue.bridge => _notes(_Wave.sine, const [523, 587, 659, 784, 880, 1047, 1175], 0.075, 0.4, 0.3),
  Cue.portal => const [
    _Tone(_Wave.sine, 220, 1320, 0, 0.5, 0.32),
    _Tone(_Wave.triangle, 330, 1980, 0.05, 0.5, 0.12),
    _Tone(_Wave.sine, 1760, 880, 0.42, 0.4, 0.2),
  ],
  Cue.curse => const [
    _Tone(_Wave.square, 392, 370, 0, 0.22, 0.12),
    _Tone(_Wave.square, 311, 294, 0.24, 0.24, 0.12),
    _Tone(_Wave.triangle, 196, 98, 0.5, 0.9, 0.42),
    _Tone(_Wave.saw, 98, 92, 0.5, 0.9, 0.1),
  ],
  Cue.magic => [
    ..._notes(_Wave.sine, const [659, 784, 988, 1175, 1319, 1568, 1976, 2349], 0.08, 0.5, 0.26),
    for (final f in const [330.0, 494.0, 659.0]) _Tone(_Wave.triangle, f, f, 0.6, 1.3, 0.2),
  ],
  Cue.slash => const [_Tone(_Wave.triangle, 1500, 420, 0, 0.13, 0.22), _Tone(_Wave.sine, 2400, 900, 0.01, 0.1, 0.14)],
  Cue.poof => const [_Tone(_Wave.sine, 320, 980, 0, 0.18, 0.4), _Tone(_Wave.sine, 980, 1400, 0.14, 0.12, 0.2)],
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
