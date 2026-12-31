import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:cinderblocks_core/sound/wav.dart';
import 'package:test/test.dart';

double _peak(List<double> v) => v.fold(0, (m, x) => math.max(m, x.abs()));
double _rms(List<double> v) => math.sqrt(v.fold(0.0, (s, x) => s + x * x) / v.length);
Float64List _decode(Uint8List wav) {
  final d = ByteData.sublistView(wav, 44);
  return Float64List.fromList([for (var i = 0; i < d.lengthInBytes; i += 2) d.getInt16(i, Endian.little) / 32768]);
}

/// Energía de una frecuencia en un trozo (Goertzel).
double _power(Float64List v, int at, int n, double hz) {
  final a = 2 * math.cos(2 * math.pi * hz / soundRate);
  var y1 = 0.0, y2 = 0.0;
  for (var i = at; i < at + n; i++) {
    final y = v[i] + a * y1 - y2;
    y2 = y1;
    y1 = y;
  }
  return y1 * y1 + y2 * y2 - a * y1 * y2;
}

void main() {
  test('las canciones están bien escritas', () {
    for (final s in [...songs, festival, voyage]) {
      expect(s.arpeggio, hasLength(s.eighths));
      // Do mayor o fa mayor: ninguna nota se sale de la escala.
      final scale = const {'atardecer', 'mundos'}.contains(s.id) ? {0, 2, 4, 5, 7, 9, 10} : {0, 2, 4, 5, 7, 9, 11};
      for (final (i, (chord, melody)) in s.bars.indexed) {
        for (final n in [...chord, ...melody.map((n) => n.$1)]) {
          expect(scale, contains(n % 12), reason: '${s.id}, compás $i');
        }
        var end = 0;
        for (final (note, at, length) in melody) {
          expect(at, greaterThanOrEqualTo(end), reason: '${s.id}, compás $i');
          end = at + length;
          // Las notas largas descansan en el acorde, o a lo sumo le añaden sexta, séptima o novena.
          if (length >= 4) expect({for (final c in chord) (note - c) % 12}.intersection({1}), isEmpty, reason: '${s.id}, compás $i choca');
        }
        expect(end, lessThanOrEqualTo(s.eighths));
      }
    }
  });

  test('las canciones suenan limpias', () {
    final sw = Stopwatch()..start();
    for (final s in songs) {
      final mix = renderSong(s), seconds = mix.length / soundRate;
      print('${s.id}: ${seconds.toStringAsFixed(1)} s, calculada en ${sw.elapsedMilliseconds} ms, volumen medio ${_rms(mix).toStringAsFixed(3)}');
      sw.reset();
      expect(seconds, inInclusiveRange(45, 75));
      expect(_peak(mix), closeTo(0.8, 0.02));
      expect(_rms(mix), inInclusiveRange(0.04, 0.3));
      expect(mix.last.abs(), lessThan(1e-3));
      // La primera nota de la melodía es la que está escrita.
      final note = s.bars[1].$2.first.$1, at = (s.eighths * s.eighth * soundRate).round(), hz = 261.63 * math.pow(2, note / 12);
      expect(_power(mix, at, 6000, hz), greaterThan(8 * _power(mix, at, 6000, hz * 1.06)));
    }
  });

  test('el mar y la fuente se repiten sin costura', () {
    for (final l in Loop.values) {
      final v = renderLoop(l);
      var step = 0.0;
      for (var i = 1; i < v.length; i++) {
        step = math.max(step, (v[i] - v[i - 1]).abs());
      }
      expect((v.first - v.last).abs(), lessThanOrEqualTo(step), reason: '${l.name}: salto al repetir');
      expect(_rms(v), greaterThan(0.05));
      // Sin escalón de volumen entre el final y el principio.
      expect(_rms(v.sublist(0, 4000)) / _rms(v.sublist(v.length - 4000)), inInclusiveRange(0.5, 2));
    }
  });

  test('pisadas y pájaros son cortos y no saturan', () {
    final all = {for (final s in Surface.values) s.name: synthesizeStep(s), for (var i = 0; i < birdSongs; i++) 'pájaro $i': synthesizeBird(i)};
    for (final e in all.entries) {
      final v = _decode(e.value);
      expect(v.length / soundRate, lessThan(0.8), reason: e.key);
      expect(_peak(v), inInclusiveRange(0.5, 0.75), reason: e.key);
      expect(v.first.abs(), lessThan(0.05), reason: '${e.key} empieza de golpe');
      expect(v.last.abs(), lessThan(0.05), reason: '${e.key} acaba de golpe');
    }
  });

  test('cada lugar suena a lo suyo', () {
    final island = Island.fromJson(jsonDecode(File('../../assets/world/island.json').readAsStringSync()) as Map<String, Object?>);
    final fountain = island.props['fountain']!.first, scape = Soundscape(island, Spot(fountain.x, fountain.y, fountain.z), math.Random(1));
    List<double> at(double x, double z, [double y = 2]) {
      scape.update(0, x, y, z);
      return [...scape.volumes];
    }

    final plaza = at(3, -5), beach = at(0, -50), forest = at(45, -5);
    expect(plaza[1], greaterThan(0.4));
    expect(beach[0], greaterThan(0.7));
    expect(beach[1], 0);
    expect(forest[0], lessThan(beach[0]));
    expect(plaza[0], lessThan(0.4));
    expect(island.shoreDistance(-500, 0), 0);
    var sung = 0;
    for (var i = 0; i < 600; i++) {
      if (scape.update(0.1, 45, 2, -5) >= 0) sung++;
    }
    expect(sung, inInclusiveRange(7, 25), reason: 'pájaros en un minuto de bosque');

    final voxels = VoxelGrid(), p = Pos();
    Surface under(double x, double y, double z) => surfaceUnder(p..set(x, y, z), island, voxels);
    expect(under(5, 0, -5), Surface.stone);
    expect(under(0, island.groundY(0, -45), -45), Surface.sand);
    expect(under(45, island.groundY(45, -5), -5), Surface.grass);
    expect(under(-60, 0.35, -2), Surface.wood, reason: 'puente');
    voxels.set(-90, 0, -2, const BlockCell('planks', 0));
    voxels.set(-88, 0, -2, const BlockCell('brick', 0));
    expect(under(-89.5, 1, -1.5), Surface.wood);
    expect(under(-87.5, 1, -1.5), Surface.stone);
  });

  test('al caminar se dan pasos; parada o en el aire, no', () {
    final a = AvatarAnimator(1);
    int run(double speed, {bool grounded = true}) {
      final from = a.steps;
      a.setMotion(speed, grounded: grounded, vy: 0);
      for (var i = 0; i < 120; i++) {
        a.update(1 / 60);
      }
      return a.steps - from;
    }

    expect(run(0), 0);
    expect(run(walkSpeed), inInclusiveRange(3, 6));
    expect(run(runSpeed), inInclusiveRange(5, 9));
    expect(run(walkSpeed, grounded: false), 0);
  });

  test('la música se guarda encendida si no se dice otra cosa', () {
    final r = math.Random(1);
    expect(SaveData.decode(null, r).music, isTrue);
    expect(SaveData.decode(SaveData(music: false).encode(), r).music, isFalse);
  });
}
