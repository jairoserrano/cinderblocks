import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

/// Qué música toca.
enum Mood { pueblo, fiesta, mundos, batalla, escena }

/// Pone sonido a lo que ocurre. Escucha los eventos y sigue a la cámara: ningún otro sistema sabe que existe.
/// Todo se calcula al arrancar en otro hilo; si el aparato no puede sonar, el juego sigue en silencio.
class Sound {
  Sound(EventBus events) {
    events.listen(_onEvent);
  }

  static const _musicVolume = 0.42, _festivalVolume = 0.8, _loopVolumes = {Loop.sea: 0.42, Loop.fountain: 0.42}, _fade = Duration(milliseconds: 700);

  final _so = SoLoud.instance, _random = math.Random();
  final _cues = <Cue, AudioSource>{}, _steps = <Surface, AudioSource>{};
  final _songs = <AudioSource>[], _birds = <AudioSource>[];
  final _extra = <Mood, AudioSource>{};
  Mood _mood = Mood.pueblo;
  final _loops = <Loop, SoundHandle>{};
  Soundscape? _scape;

  /// Canción que suena; null en los descansos entre una y otra.
  SoundHandle? _song;
  int _next = 0, _turn = 0;
  double _rest = 0, _tick = 0, _quiet = 0;
  bool _muted = false, _music = true, _asleep = false;

  /// Efectos y ambiente apagados. La música va aparte.
  set muted(bool off) {
    _muted = off;
    _apply();
  }

  set music(bool on) {
    _music = on;
    _apply();
  }

  /// Cambia de música bajando la que suena. En una escena, silencio.
  set mood(Mood m) {
    if (m == _mood) return;
    _mood = m;
    _rest = m == Mood.escena ? 0 : 0.6;
    _quiet = 0;
    final song = _song;
    _song = null;
    if (song == null || !_so.isInitialized || !_so.getIsValidVoiceHandle(song)) return;
    if (_so.getPause(song)) {
      _so.stop(song);
    } else {
      _so
        ..fadeVolume(song, 0, _fade)
        ..scheduleStop(song, _fade);
    }
  }

  double get _level => _mood == Mood.fiesta ? _festivalVolume : (_mood == Mood.batalla ? 0.6 : _musicVolume);

  /// Estas suenan sin descanso mientras dura lo suyo.
  bool get _nonstop => _mood == Mood.fiesta || _mood == Mood.batalla;

  /// La aplicación no se ve: silencio total.
  set asleep(bool on) {
    _asleep = on;
    _apply();
  }

  /// Lo que está sonando ahora, para las pruebas.
  String get status => _so.isInitialized
      ? 'efectos ${_cues.length}, pasos ${_steps.length}, pájaros ${_birds.length}, canciones ${_songs.length}; '
            'música ${_song == null ? 'en descanso' : '${_so.getPosition(_song!).inMilliseconds} ms${_so.getPause(_song!) ? ' (pausa)' : ''}'}; '
            '${[for (final l in _loops.entries) '${l.key.name} ${_so.getVolume(l.value).toStringAsFixed(2)}${_so.getPause(l.value) ? ' (pausa)' : ''}'].join(', ')}'
      : 'sin sonido';

  /// [volume] es el general, 0..1.
  Future<void> load(Soundscape scape, {double volume = 0.5}) async {
    try {
      await _so.init();
      _so.setGlobalVolume(volume);
      Future<AudioSource> add(String name, Uint8List wav) => _so.loadMem('$name.wav', wav);
      // Primero lo que responde a quien juega; la música puede llegar un poco después.
      final (cues, steps) = await compute(
        (_) => ({for (final c in Cue.values) c: synthesize(c)}, {for (final s in Surface.values) s: synthesizeStep(s)}),
        null,
      );
      for (final e in cues.entries) {
        _cues[e.key] = await add(e.key.name, e.value);
      }
      for (final e in steps.entries) {
        _steps[e.key] = await add('paso-${e.key.name}', e.value);
      }
      final (loops, birds) = await compute(
        (_) => ({for (final l in Loop.values) l: synthesizeLoop(l)}, [for (var i = 0; i < birdSongs; i++) synthesizeBird(i)]),
        null,
      );
      for (final e in loops.entries) {
        _loops[e.key] = _so.play(await add(e.key.name, e.value), volume: 0, looping: true, paused: _asleep || _muted);
      }
      for (final (i, b) in birds.indexed) {
        _birds.add(await add('pajaro-$i', b));
      }
      _scape = scape;
      for (final (i, s) in songs.indexed) {
        _songs.add(await add('cancion-${s.id}', await compute((i) => synthesizeSong(songs[i]), i)));
      }
      _extra[Mood.fiesta] = await add('cancion-fiesta', await compute((_) => synthesizeSong(festival), null));
      _extra[Mood.mundos] = await add('cancion-mundos', await compute((_) => synthesizeSong(voyage), null));
      _extra[Mood.batalla] = await add('cancion-batalla', await compute((_) => synthesizeSong(battle), null));
    } catch (e) {
      debugPrint('Sin sonido: $e');
    }
  }

  /// Un frame: [x], [y], [z] es la cámara. Los volúmenes se revisan diez veces por segundo.
  void update(double dt, double x, double y, double z) {
    final scape = _scape;
    if (scape == null || (_tick += dt) < 0.1) return;
    final step = _tick;
    _tick = 0;
    final bird = scape.update(step, x, y, z);
    if (!_muted && !_asleep) {
      for (final l in _loops.entries) {
        _so.fadeVolume(l.value, scape.volumes[l.key.index] * _loopVolumes[l.key]!, const Duration(milliseconds: 250));
      }
      if (bird >= 0) _so.play(_birds[bird], volume: 0.05 + _random.nextDouble() * 0.12, pan: _random.nextDouble() * 1.4 - 0.7);
    }
    _playSongs(step);
  }

  /// Una canción, un rato solo con la isla, y la siguiente: así no cansa.
  void _playSongs(double dt) {
    if (_songs.isEmpty || !_music || _asleep || _mood == Mood.escena) return;
    final song = _song;
    if (song == null) {
      if ((_rest -= dt) > 0) return;
      // La fiesta no para; en los mundos, su canción se alterna con las de siempre.
      final own = _extra[_mood];
      final special = own != null && (_nonstop || _next.isEven);
      _song = _so.play(special ? own : _songs[_turn++ % _songs.length], volume: _level, looping: special && _nonstop);
      _next++;
      return;
    }
    if (!_so.getIsValidVoiceHandle(song)) {
      _song = null;
      _rest = 12 + _random.nextDouble() * 14;
    } else if (_quiet > 0 && (_quiet -= dt) <= 0) {
      _so.fadeVolume(song, _level, _fade);
    }
  }

  void _apply() {
    if (!_so.isInitialized) return;
    for (final h in _loops.values) {
      _so.setPause(h, _muted || _asleep);
    }
    final song = _song;
    if (song != null && _so.getIsValidVoiceHandle(song)) _so.setPause(song, !_music || _asleep);
  }

  void _onEvent(GameEvent e) {
    if (_muted || _asleep) return;
    if (e is Footstep) {
      final s = _steps[e.surface];
      if (s == null) return;
      // Ningún paso suena igual que el anterior.
      _so.setRelativePlaySpeed(_so.play(s, volume: 0.16 + _random.nextDouble() * 0.07), 0.88 + _random.nextDouble() * 0.24);
      return;
    }
    final cue = switch (e) {
      Moment(:final cue) => cue,
      StarTaken() => Cue.star,
      CheckpointReached() => Cue.checkpoint,
      QuestDone() || WorldSaved() => Cue.quest,
      SparkTaken() => Cue.spark,
      CoinsEarned() => Cue.coin,
      PackBought() => Cue.buy,
      RunFlag() => Cue.checkpoint,
      ChallengeWon() => Cue.win,
      PortalOpened() => Cue.bridge,
      KittenJoined() => Cue.meow,
      ChapterBegan(chapter: Chapter.fiesta) => Cue.win,
      _ => null,
    };
    final source = _cues[cue];
    if (source == null) return;
    _so.play(source);
    // Mientras suena el piano la canción se aparta.
    if (cue == Cue.piano && _song != null && _so.getIsValidVoiceHandle(_song!)) {
      _so.fadeVolume(_song!, 0.03, const Duration(milliseconds: 250));
      _quiet = 3.2;
    }
  }
}
