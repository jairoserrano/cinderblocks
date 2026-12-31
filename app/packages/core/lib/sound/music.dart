import 'dart:math' as math;
import 'dart:typed_data';

import 'wav.dart';

/// (semitonos desde do central, corchea en la que empieza, corcheas que dura).
typedef Note = (int, int, int);

/// Un acorde (bajo y tres voces, en semitonos desde do central) y lo que se canta encima.
typedef Bar = (List<int>, List<Note>);

/// Una canción es solo datos: para añadir otra basta escribirla y ponerla en [songs].
class Song {
  const Song(this.id, {required this.eighths, required this.eighth, required this.bars, required this.arpeggio, this.drums = false});
  final String id;

  /// Corcheas por compás.
  final int eighths;

  /// Segundos que dura una corchea.
  final double eighth;
  final List<Bar> bars;

  /// Voz del acorde que suena en cada corchea del acompañamiento; -1 = silencio, 3 = la primera una octava arriba.
  final List<int> arpeggio;

  /// Bombo, palmas y maracas.
  final bool drums;
}

const _c = [-24, 0, 4, 7], _am = [-15, -3, 0, 4], _f = [-19, -3, 0, 5], _g = [-17, -5, -1, 2];
const _em = [-20, -5, -1, 4], _dm = [-22, -3, 2, 5], _bb = [-14, -2, 2, 5], _gm = [-17, -2, 2, 7], _ce = [-20, -5, 0, 4];

/// Tema de la isla. Empieza con la melodía del piano de la abuela Ámbar.
const _island = Song(
  'isla',
  eighths: 8,
  eighth: 0.34,
  arpeggio: [0, 2, 3, 2, 1, 2, 3, 2],
  bars: [
    (_c, []),
    (_c, [(7, 0, 1), (9, 1, 1), (12, 2, 2), (16, 4, 1), (14, 5, 1), (12, 6, 2)]),
    (_am, [(9, 0, 3), (12, 3, 1), (16, 4, 4)]),
    (_f, [(9, 0, 1), (12, 1, 1), (17, 2, 2), (16, 4, 1), (14, 5, 1), (12, 6, 2)]),
    (_g, [(14, 0, 3), (11, 3, 1), (7, 4, 4)]),
    (_c, [(7, 0, 1), (9, 1, 1), (12, 2, 2), (16, 4, 1), (14, 5, 1), (12, 6, 2)]),
    (_em, [(11, 0, 3), (14, 3, 1), (19, 4, 4)]),
    (_f, [(21, 0, 2), (19, 2, 1), (16, 3, 1), (17, 4, 2), (14, 6, 2)]),
    (_g, [(19, 0, 3), (17, 3, 1), (14, 4, 4)]),
    (_f, [(21, 0, 4), (19, 4, 2), (17, 6, 2)]),
    (_g, [(19, 0, 6), (14, 6, 2)]),
    (_em, [(19, 0, 4), (16, 4, 2), (14, 6, 2)]),
    (_am, [(16, 0, 6), (12, 6, 2)]),
    (_dm, [(14, 0, 2), (17, 2, 2), (21, 4, 4)]),
    (_f, [(21, 0, 2), (19, 2, 2), (17, 4, 2), (16, 6, 2)]),
    (_g, [(14, 0, 3), (16, 3, 1), (17, 4, 2), (19, 6, 2)]),
    (_g, [(14, 0, 4)]),
    (_c, [(7, 0, 1), (9, 1, 1), (12, 2, 2), (16, 4, 1), (14, 5, 1), (12, 6, 2)]),
    (_am, [(16, 0, 1), (14, 1, 1), (12, 2, 2), (9, 4, 2), (12, 6, 2)]),
    (_em, [(11, 0, 2), (14, 2, 2), (16, 4, 4)]),
    (_f, [(17, 0, 2), (16, 2, 1), (14, 3, 1), (12, 4, 2), (9, 6, 2)]),
    (_g, [(14, 0, 2), (11, 2, 2), (14, 4, 4)]),
    (_c, [(12, 0, 8)]),
  ],
);

/// Vals tranquilo.
const _sunset = Song(
  'atardecer',
  eighths: 6,
  eighth: 0.33,
  arpeggio: [0, -1, 2, 3, 2, -1],
  bars: [
    (_f, []),
    (_f, [(9, 0, 2), (12, 2, 2), (17, 4, 2)]),
    (_ce, [(16, 0, 4), (12, 4, 2)]),
    (_dm, [(14, 0, 2), (17, 2, 2), (21, 4, 2)]),
    (_bb, [(22, 0, 2), (21, 2, 2), (17, 4, 2)]),
    (_f, [(21, 0, 4), (17, 4, 2)]),
    (_ce, [(19, 0, 2), (16, 2, 2), (12, 4, 2)]),
    (_bb, [(14, 0, 2), (17, 2, 2), (14, 4, 2)]),
    (_c, [(12, 0, 6)]),
    (_dm, [(14, 0, 3), (16, 3, 1), (17, 4, 2)]),
    (_am, [(16, 0, 4), (12, 4, 2)]),
    (_bb, [(14, 0, 2), (10, 2, 2), (14, 4, 2)]),
    (_f, [(12, 0, 6)]),
    (_gm, [(10, 0, 2), (14, 2, 2), (19, 4, 2)]),
    (_c, [(16, 0, 4), (19, 4, 2)]),
    (_f, [(17, 0, 2), (12, 2, 2), (9, 4, 2)]),
    (_f, [(5, 0, 6)]),
    (_bb, [(14, 0, 2), (17, 2, 2), (22, 4, 2)]),
    (_f, [(21, 0, 4), (17, 4, 2)]),
    (_gm, [(19, 0, 2), (22, 2, 2), (19, 4, 2)]),
    (_dm, [(17, 0, 6)]),
    (_bb, [(14, 0, 2), (17, 2, 2), (14, 4, 2)]),
    (_f, [(12, 0, 2), (17, 2, 2), (21, 4, 2)]),
    (_c, [(19, 0, 4), (16, 4, 2)]),
    (_f, [(17, 0, 6)]),
  ],
);

/// La fiesta de las estrellas: el tema de la isla, deprisa y con palmas.
const festival = Song(
  'fiesta',
  eighths: 8,
  eighth: 0.205,
  drums: true,
  arpeggio: [0, 3, 2, 3, 1, 3, 2, 3],
  bars: [
    (_c, [(7, 0, 1), (9, 1, 1), (12, 2, 2), (16, 4, 1), (14, 5, 1), (12, 6, 2)]),
    (_c, [(16, 0, 1), (16, 1, 1), (19, 2, 2), (16, 4, 1), (14, 5, 1), (12, 6, 2)]),
    (_f, [(17, 0, 1), (17, 1, 1), (21, 2, 2), (17, 4, 1), (16, 5, 1), (14, 6, 2)]),
    (_g, [(14, 0, 1), (16, 1, 1), (17, 2, 2), (19, 4, 4)]),
    (_c, [(24, 0, 2), (19, 2, 1), (16, 3, 1), (19, 4, 2), (16, 6, 2)]),
    (_am, [(21, 0, 2), (16, 2, 1), (12, 3, 1), (16, 4, 4)]),
    (_f, [(17, 0, 1), (19, 1, 1), (21, 2, 2), (24, 4, 2), (21, 6, 2)]),
    (_g, [(23, 0, 2), (21, 2, 1), (19, 3, 1), (17, 4, 2), (14, 6, 2)]),
    (_am, [(16, 0, 1), (16, 1, 1), (21, 2, 2), (16, 4, 1), (16, 5, 1), (21, 6, 2)]),
    (_em, [(19, 0, 1), (19, 1, 1), (23, 2, 2), (19, 4, 4)]),
    (_f, [(21, 0, 1), (21, 1, 1), (24, 2, 2), (21, 4, 2), (17, 6, 2)]),
    (_g, [(19, 0, 1), (21, 1, 1), (23, 2, 2), (26, 4, 4)]),
    (_f, [(24, 0, 2), (21, 2, 2), (17, 4, 2), (21, 6, 2)]),
    (_em, [(23, 0, 2), (19, 2, 2), (16, 4, 2), (19, 6, 2)]),
    (_g, [(17, 0, 1), (19, 1, 1), (21, 2, 1), (23, 3, 1), (26, 4, 4)]),
    (_c, [(24, 0, 2), (24, 2, 2), (24, 4, 4)]),
  ],
);

/// Al otro lado de los portales.
const voyage = Song(
  'mundos',
  eighths: 8,
  eighth: 0.27,
  drums: true,
  arpeggio: [0, 2, 1, 2, 3, 2, 1, 2],
  bars: [
    (_dm, []),
    (_dm, [(2, 0, 1), (9, 1, 3), (14, 4, 3), (12, 7, 1)]),
    (_bb, [(10, 0, 3), (14, 3, 1), (17, 4, 4)]),
    (_f, [(17, 0, 1), (16, 1, 1), (12, 2, 2), (9, 4, 4)]),
    (_c, [(7, 0, 1), (12, 1, 1), (16, 2, 2), (19, 4, 4)]),
    (_dm, [(21, 0, 3), (17, 3, 1), (14, 4, 4)]),
    (_bb, [(22, 0, 3), (21, 3, 1), (17, 4, 4)]),
    (_gm, [(19, 0, 2), (22, 2, 2), (26, 4, 4)]),
    (_am, [(24, 0, 2), (21, 2, 2), (16, 4, 4)]),
    (_f, [(17, 0, 2), (21, 2, 2), (24, 4, 3), (21, 7, 1)]),
    (_c, [(19, 0, 4), (16, 4, 4)]),
    (_dm, [(17, 0, 2), (14, 2, 2), (21, 4, 4)]),
    (_bb, [(22, 0, 2), (21, 2, 1), (17, 3, 1), (14, 4, 4)]),
    (_f, [(17, 0, 1), (19, 1, 1), (21, 2, 2), (24, 4, 4)]),
    (_gm, [(22, 0, 2), (19, 2, 2), (14, 4, 4)]),
    (_c, [(16, 0, 1), (17, 1, 1), (19, 2, 2), (24, 4, 4)]),
    (_dm, [(14, 0, 1), (9, 1, 1), (14, 2, 6)]),
  ],
);

/// La batalla de la plaza: marcha en re menor, con el tema de la isla asomando al final.
const battle = Song(
  'batalla',
  eighths: 8,
  eighth: 0.185,
  drums: true,
  arpeggio: [0, 0, 2, 0, 1, 0, 2, 1],
  bars: [
    (_dm, [(2, 0, 1), (2, 1, 1), (9, 2, 2), (8, 4, 2), (9, 6, 2)]),
    (_dm, [(14, 0, 3), (12, 3, 1), (9, 4, 4)]),
    (_bb, [(10, 0, 1), (10, 1, 1), (14, 2, 2), (17, 4, 2), (14, 6, 2)]),
    (_am, [(16, 0, 3), (12, 3, 1), (9, 4, 4)]),
    (_dm, [(14, 0, 1), (14, 1, 1), (17, 2, 2), (21, 4, 4)]),
    (_gm, [(22, 0, 2), (19, 2, 2), (14, 4, 4)]),
    (_bb, [(17, 0, 1), (19, 1, 1), (22, 2, 2), (26, 4, 4)]),
    (_am, [(24, 0, 2), (21, 2, 1), (16, 3, 1), (21, 4, 4)]),
    (_f, [(21, 0, 2), (24, 2, 2), (29, 4, 4)]),
    (_c, [(28, 0, 2), (24, 2, 2), (19, 4, 4)]),
    (_gm, [(22, 0, 1), (21, 1, 1), (19, 2, 2), (26, 4, 4)]),
    (_dm, [(21, 0, 3), (17, 3, 1), (14, 4, 4)]),
    (_f, [(7, 0, 1), (9, 1, 1), (12, 2, 2), (16, 4, 1), (14, 5, 1), (12, 6, 2)]),
    (_bb, [(14, 0, 1), (17, 1, 1), (22, 2, 2), (21, 4, 1), (17, 5, 1), (14, 6, 2)]),
    (_c, [(16, 0, 1), (19, 1, 1), (24, 2, 2), (28, 4, 4)]),
    (_dm, [(26, 0, 2), (26, 2, 2), (26, 4, 4)]),
  ],
);

/// Las del pueblo, que se turnan.
const songs = [_island, _sunset];

double _hz(num semitones) => 261.63 * math.pow(2, semitones / 12);

/// Una barra que vibra y se apaga: seno amortiguado, dos multiplicaciones por muestra.
void _ring(Float64List mix, double at, double hz, double volume, double decay) {
  final start = (at * soundRate).round(), n = math.min(mix.length - start, (decay * 5 * soundRate).round());
  final w = 2 * math.pi * hz / soundRate, r = math.exp(-1 / (decay * soundRate)), a = 2 * r * math.cos(w), b = r * r;
  var y1 = 0.0, y2 = -volume * math.sin(w) / r;
  // Sube en 2 ms para que no chasquee.
  const rise = soundRate * 0.002;
  for (var i = 0; i < n; i++) {
    final y = a * y1 - b * y2;
    y2 = y1;
    y1 = y;
    mix[start + i] += i < rise ? y * i / rise : y;
  }
}

/// Nota de kalimba: fundamental, octava y el golpe metálico del principio.
void _pluck(Float64List mix, double at, double hz, double volume) {
  final long = 1.1 * math.pow(440 / hz, 0.35);
  _ring(mix, at, hz, volume, long);
  _ring(mix, at, hz * 2, volume * 0.22, long * 0.45);
  _ring(mix, at, hz * 5.4, volume * 0.07, 0.05);
}

/// Nota sostenida y suave que entra y sale poco a poco.
void _hold(Float64List mix, double at, double length, double hz, double volume) {
  const fade = 0.55;
  final start = (at * soundRate).round(), n = math.min(mix.length - start, ((length + fade) * soundRate).round()), rise = (fade * soundRate).round();
  for (final (detune, level) in const [(0.9985, 0.5), (1.0015, 0.5), (2.0, 0.12)]) {
    final a = 2 * math.cos(2 * math.pi * hz * detune / soundRate);
    var y1 = 0.0, y2 = -math.sin(2 * math.pi * hz * detune / soundRate);
    for (var i = 0; i < n; i++) {
      final y = a * y1 - y2;
      y2 = y1;
      y1 = y;
      final k = math.min(1.0, math.min(i, n - i) / rise);
      mix[start + i] += y * volume * level * k * k * (3 - 2 * k);
    }
  }
}

/// Un poco de sala: tres ecos cortos que se realimentan y dos que los difuminan.
void _room(Float64List mix, double amount) {
  final wet = Float64List(mix.length);
  for (final (delay, back) in const [(0.0437, 0.74), (0.0531, 0.71), (0.0613, 0.68)]) {
    final d = (delay * soundRate).round(), line = Float64List(d);
    var low = 0.0;
    for (var i = 0, p = 0; i < mix.length; i++, p = p + 1 == d ? 0 : p + 1) {
      // Cada vuelta pierde brillo, como en una habitación.
      low += (line[p] - low) * 0.45;
      wet[i] += line[p];
      line[p] = mix[i] + low * back;
    }
  }
  for (final delay in const [0.0121, 0.0047]) {
    final d = (delay * soundRate).round(), line = Float64List(d);
    for (var i = 0, p = 0; i < wet.length; i++, p = p + 1 == d ? 0 : p + 1) {
      final out = line[p] - wet[i] * 0.6;
      line[p] = wet[i] + out * 0.6;
      wet[i] = out;
    }
  }
  for (var i = 0; i < mix.length; i++) {
    mix[i] += wet[i] * amount;
  }
}

/// Bombo, palma o maraca: un golpe corto de tono que cae y ruido.
void _hit(Float64List mix, double at, math.Random random, {required double hz, required double volume, required double noise, required double decay}) {
  final start = (at * soundRate).round(), n = math.min(mix.length - start, (decay * 5 * soundRate).round());
  var phase = 0.0, last = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / soundRate, k = math.exp(-t / decay), r = random.nextDouble() * 2 - 1;
    phase += hz * (0.55 + 0.9 * math.exp(-t * 40)) / soundRate;
    // Ruido sin graves: la diferencia con la muestra anterior.
    mix[start + i] += volume * k * (math.sin(phase * 2 * math.pi) * (1 - noise) + (r - last) * 0.6 * noise) * math.min(1, i / 40);
    last = r;
  }
}

Float64List renderSong(Song song) {
  final bar = song.eighths * song.eighth, mix = Float64List(((song.bars.length * bar + 3.5) * soundRate).ceil()), random = math.Random(7);
  // Nadie toca con precisión de máquina.
  double human() => random.nextDouble() * 0.012;
  for (final (i, (chord, melody)) in song.bars.indexed) {
    final at = i * bar, last = i == song.bars.length - 1;
    _pluckBass(mix, at, _hz(chord[0]));
    if (!last) _pluckBass(mix, at + bar / 2, _hz(chord[0] + 7), 0.16);
    for (var v = 1; v < 4; v++) {
      _hold(mix, at, bar, _hz(chord[v]), 0.05);
    }
    for (final (k, voice) in song.arpeggio.indexed) {
      if (voice < 0 || last && k > 0) continue;
      final note = voice == 3 ? chord[1] + 24 : chord[voice + 1] + 12;
      _pluck(mix, at + k * song.eighth + human(), _hz(note), k == 0 ? 0.1 : 0.07);
    }
    if (song.drums && !last) {
      for (var k = 0; k < song.eighths; k++) {
        final t = at + k * song.eighth;
        if (k % 4 == 0) _hit(mix, t, random, hz: 82, volume: 0.5, noise: 0.04, decay: 0.09);
        if (k % 4 == 2) _hit(mix, t, random, hz: 900, volume: 0.17, noise: 1, decay: 0.045);
        _hit(mix, t, random, hz: 4000, volume: k.isEven ? 0.05 : 0.09, noise: 1, decay: 0.016);
      }
    }
    for (final (note, start, length) in melody) {
      _pluck(mix, at + start * song.eighth + human(), _hz(note), 0.26 + 0.02 * math.min(length, 4));
    }
  }
  _room(mix, 0.16);
  normalize(mix, 0.8);
  // Las últimas décimas se apagan del todo.
  const tail = soundRate;
  for (var i = 0; i < tail; i++) {
    mix[mix.length - 1 - i] *= i / tail;
  }
  return mix;
}

void _pluckBass(Float64List mix, double at, double hz, [double volume = 0.24]) {
  _ring(mix, at, hz, volume, 0.9);
  // Los altavoces pequeños no dan notas tan graves: la octava la hace audible.
  _ring(mix, at, hz * 2, volume * 0.5, 0.6);
}

Uint8List synthesizeSong(Song song) => encodeWav(renderSong(song));
