import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';

import 'hud.dart';
import 'lan.dart';

/// Lo que la partida hace cuando la red lo pide.
abstract interface class TogetherGame {
  AvatarLook get me;

  /// Escribe cómo está quien juega aquí.
  void pose(Pose out);

  /// La casa está a punto de cambiar entera: de pie y sin construir.
  void beforeSwap();

  /// Aparece junto a [p], o en su propio pueblo si es null.
  void meet(Peer? p);
  void say(String text, {Cue? cue});

  /// Alguien usó un mueble: suena si está cerca.
  void used(Placed item);
  void stopBuilding();
  void save();
}

/// Jugar juntos en la misma red: abre la isla, busca otras, y mantiene al día a quien está.
/// De visita, la casa propia se guarda aparte y vuelve tal cual al salir.
class Together implements RoomKeeper {
  Together(this._game, this._hud, this._builder, this._voxels, this._furniture) {
    _builder.onEdits = (e) => _room?.edit(e);
  }

  final TogetherGame _game;
  final HudModel _hud;
  final Builder _builder;
  final VoxelGrid _voxels;
  final FurnitureStore _furniture;
  final peers = Peers(maxPlayers);

  Room? _room;
  LanHost? _host;
  LanSearch? _search;
  Timer? _beat;

  /// Cambia con cada intento: lo que llegue de uno anterior ya no vale.
  int _turn = 0;

  /// La casa propia mientras se está en la de otra persona.
  ({Object? blocks, Object? furniture})? _mine;
  bool _arriving = false;
  AvatarLook? _worn;
  final _pose = Pose();
  final _clock = Stopwatch()..start();
  double _send = 0, _tidy = 0;
  int _turned = -1, _turnedAt = 0;

  static const _rate = 1 / 15;

  bool get active => _room != null;
  bool get visiting => _mine != null;
  bool get canBuild => !visiting || (_room?.canBuild ?? true);

  /// Lo que se guarda es siempre la casa propia.
  Object? get blocks => _mine == null ? _voxels.serialize() : _mine!.blocks;
  Object? get furniture => _mine == null ? _furniture.serialize() : _mine!.furniture;

  // ---------------------------------------------------------------- lo que pide la interfaz

  Future<void> search({required bool on}) async {
    if (!on) {
      _search?.close();
      _search = null;
      if (_hud.together.value.phase == LanPhase.searching) _show(LanPhase.off);
      return;
    }
    if (_room != null || _search != null) return;
    final turn = ++_turn;
    _show(LanPhase.searching, note: _hud.together.value.note);
    final s = await searchLan((found) {
      if (turn == _turn && _hud.together.value.phase == LanPhase.searching) _show(LanPhase.searching, islands: found, note: _hud.together.value.note);
    });
    turn == _turn ? _search = s : s.close();
  }

  Future<void> open() async {
    if (_room != null) return;
    _stopSearch();
    final turn = ++_turn, room = HostRoom(this, peers, _worn = _game.me);
    try {
      final host = await openLan(() => (name: _game.me.name, players: peers.count + 1, full: room.full), room.accept);
      if (turn != _turn) return host.close();
      _host = host;
    } catch (e) {
      debugPrint('No se pudo abrir la isla: $e');
      if (turn == _turn) _show(LanPhase.off, note: 'No se pudo abrir la isla. ¿Está conectado a la red de casa?');
      return;
    }
    _start(room);
    _show(LanPhase.hosting);
  }

  Future<void> join(String key) async {
    final search = _search,
        name = [
          for (final i in _hud.together.value.islands)
            if (i.key == key) i.name,
        ].firstOrNull;
    if (_room != null || search == null || name == null) return;
    final turn = ++_turn;
    _show(LanPhase.joining, host: name);
    final link = await search.join(key);
    if (turn != _turn) return link?.close();
    _stopSearch();
    if (link == null) {
      _show(LanPhase.off, note: 'La isla de $name no contesta. Prueba otra vez.');
      return unawaited(this.search(on: true));
    }
    final room = GuestRoom(this, peers, link, _worn = _game.me);
    _start(room);
    link.listen(room.end);
  }

  void leave() {
    _turn++;
    _stopSearch();
    final room = _room;
    if (room == null) return _show(LanPhase.off);
    _room = null;
    room.close();
    _stop();
    _show(LanPhase.off);
  }

  void expel(int id) => switch (_room) {
    final HostRoom r => r.expel(id),
    _ => null,
  };

  void letBuild({required bool on}) {
    if (_room case final HostRoom r) {
      r.allow(building: on);
      _show(LanPhase.hosting);
    }
  }

  void act(Act a) => _room?.act(a);

  /// Se abrió una puerta o se encendió algo aquí.
  void turned(Placed item) {
    _turned = item.uid;
    _turnedAt = _clock.elapsedMilliseconds;
    _room?.edit([FurnitureTurned.of(item)]);
  }

  // ---------------------------------------------------------------- bucle

  /// Corre también en pausa y en los menús: los demás siguen jugando.
  void update(double dt) {
    final room = _room;
    if (room == null) return;
    peers.update(dt);
    if ((_send += dt) >= _rate) {
      _send %= _rate;
      _game.pose(_pose);
      _pose.time = _clock.elapsedMilliseconds;
      room.move(_pose);
    }
    if (_arriving && (peers[0]?.placed ?? false)) {
      _arriving = false;
      _game.meet(peers[0]);
    }
    if ((_tidy += dt) < 0.5) return;
    _tidy = 0;
    final me = _game.me;
    if (me != _worn) room.dress(_worn = me);
    final phase = _hud.together.value.phase;
    if (phase == LanPhase.hosting || phase == LanPhase.visiting) _show(phase);
  }

  void _start(Room room) {
    _room = room;
    _send = 0;
    _beat = Timer.periodic(const Duration(seconds: 1), (_) => _room?.tick(1));
  }

  void _stopSearch() {
    _search?.close();
    _search = null;
  }

  /// Recoge todo y devuelve la casa propia.
  void _stop() {
    _beat?.cancel();
    _host?.close();
    _host = null;
    _arriving = false;
    peers.clear();
    final mine = _mine;
    if (mine == null) return;
    _game.beforeSwap();
    _mine = null;
    _builder.visiting = false;
    _voxels.load(mine.blocks);
    _furniture
      ..load(mine.furniture)
      ..lane = 0;
    _builder.reset();
    _game
      ..meet(null)
      ..save();
  }

  static String? _placeOf(WorldId? id) => id == null ? null : worlds.firstWhere((w) => w.id == id).name;

  void _show(LanPhase phase, {List<FoundIsland> islands = const [], String? host, String? note}) {
    final old = _hud.together.value;
    final mates = [
      if (phase == LanPhase.hosting || phase == LanPhase.visiting)
        for (final p in peers.all) (id: p.id, name: p.look.name, place: _placeOf(p.now.world)),
    ];
    final whose = host ?? (phase == LanPhase.visiting ? peers[0]?.look.name : null), rights = _room?.canBuild ?? true;
    if (old.phase == phase &&
        old.host == whose &&
        old.note == note &&
        old.canBuild == rights &&
        listEquals(old.mates, mates) &&
        listEquals(old.islands, islands)) {
      return;
    }
    _hud.together.value = TogetherView(phase: phase, islands: islands, mates: mates, host: whose, note: note, canBuild: rights);
  }

  // ---------------------------------------------------------------- lo que cuenta la sala

  @override
  ({Object? blocks, List<Edit> furniture}) home() => (blocks: _voxels.serialize(), furniture: _builder.furnishings);

  @override
  ({List<Edit> done, List<Edit> undo}) review(List<Edit> edits, {required bool building}) {
    final r = _builder.review(edits, building: building);
    _sound(r.done);
    return r;
  }

  @override
  void changed(List<Edit> edits) {
    _builder.receive(edits);
    _sound(edits);
  }

  void _sound(List<Edit> edits) {
    for (final e in edits) {
      if (e is! FurnitureTurned || e.uid == _turned && _clock.elapsedMilliseconds - _turnedAt < 700) continue;
      if (_furniture.items[e.uid] case final p?) _game.used(p);
    }
  }

  @override
  void welcomed(Welcome w) {
    _game.beforeSwap();
    _mine = (blocks: _voxels.serialize(), furniture: _furniture.serialize());
    _builder
      ..visiting = true
      ..move(w.blocks, w.furniture);
    _furniture.lane = w.me;
    _arriving = true;
    _show(LanPhase.visiting);
    _game.say('¡Estás en la isla de ${peers[0]?.look.name ?? 'tu amistad'}!', cue: Cue.portal);
  }

  @override
  void arrived(Peer p) {
    _show(_hud.together.value.phase);
    _game.say('¡Llegó ${p.look.name}!', cue: Cue.portal);
  }

  @override
  void gone(Peer p) {
    _show(_hud.together.value.phase);
    _game.say('${p.look.name} volvió a su isla');
  }

  @override
  void rights({required bool canBuild}) {
    if (!canBuild) _game.stopBuilding();
    _show(LanPhase.visiting);
    _game.say(canBuild ? '¡Ya puedes construir aquí!' : 'Ahora las visitas solo miran');
  }

  @override
  void ended(Goodbye why) {
    _room = null;
    _turn++;
    final was = visiting;
    _stop();
    _show(LanPhase.off, note: why.text);
    if (was) _game.say(why.text);
  }
}
