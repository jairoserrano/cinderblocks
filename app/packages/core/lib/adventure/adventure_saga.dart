part of 'adventure.dart';

/// Del rapto al final: la luna, el cambio de papeles, la cueva, y lo que se puede hacer cuando todo está a salvo.
extension AdventureSaga on Adventure {
  bool get free => saga == SagaStep.libre;

  /// Dónde viven Alba y su amiga desde el rescate: junto a la entrada de la plaza, sin tapar ningún portal.
  static const roost = Spot(7.5, 0, -14.6, -0.47), porch = Spot(4.2, 0, -12.6, -0.32);

  /// Quien espera en el pueblo o en los aros: Stella o, si se juega con ella, el personaje de quien juega.
  Person get partner => swapped ? twin : stella;

  /// Corro de piedras de la luna y centro de la cueva de la bruja.
  Spot get ring => atlas.land(WorldId.luna).mark!;
  Spot get cave => atlas.land(WorldId.gruta).arena;

  /// Lo alto del observatorio, y los aros que cuelgan en la cueva.
  Spot get _tower {
    final l = atlas.land(WorldId.luna), y = l.ground.heightAt(l.def.x, l.def.z)!;
    return Spot(l.def.x + 2.72, y + 7.42, l.def.z, math.pi / 2);
  }

  Spot get _bubble => _turned(spotBy(cave, -4.5, 6, 5.5), cave.yaw + math.pi);

  /// Junto al caldero, donde vive Malva cuando vuelve a ser ella.
  Spot get hearth => _turned(spotBy(cave, 1.4, 0, 5.4), cave.yaw + math.pi);
  static Spot _turned(Spot s, double yaw) => Spot(s.x, s.y, s.z, yaw);

  /// Alba y, si no se juega con ella, Stella, junto al corro de la luna.
  void _byTheRing() {
    final a = spotBy(ring, 4.8, 0, 3.2), s = spotBy(ring, -1.7, 0, -1.6);
    phoenix.sit(a.x, ring.y, a.z, ring.yaw + math.pi);
    if (swapped) return;
    stella
      ..posture = Posture.none
      ..stand(Spot(s.x, ring.y, s.z, ring.yaw));
  }

  /// Quién está atrapado y dónde; null si nadie.
  (Person, Spot)? get caged => switch (saga) {
    SagaStep.luna => (stella, _tower),
    SagaStep.camino when swapped => (twin, _bubble),
    _ => null,
  };

  /// Cada cual en su sitio según el momento de la historia.
  void _settle() {
    final met = siege.step == SiegeStep.princesa, home = met || free || saga == SagaStep.camino && !swapped, k = caged;
    for (final p in [stella, twin]) {
      p
        ..posture = Posture.none
        ..visible = identical(p, partner) && home || identical(p, k?.$1);
    }
    if (home) partner.stand(_onGround(met ? AdventureSiege.court : porch));
    if (k case (final who, final at)) who.stand(at);
    malva
      ..stand(hearth)
      ..visible = beast(BossId.malva).friend;
    // Recién salvadas, siguen en la luna mientras quien juega siga allí.
    if (saga == SagaStep.camino && here?.def.id == WorldId.luna) _byTheRing();
    feather = 0;
    viperSize = beast(BossId.sisi).friend ? Adventure.cosy : 1;
  }

  Spot _onGround(Spot s) => Spot(s.x, villageY(s.x, s.z), s.z, s.yaw);

  // ---------------------------------------------------------------- bucle

  void _updateSaga(double dt, Player p) {
    if (_after > 0 && (_after -= dt) <= 0) events.emit(const MoodChanged());
    if (_giddy > 0) _giddy -= dt;
    if (duel case final d?) _updateDuel(d, dt, p);
  }

  // ---------------------------------------------------------------- lo que se decide

  /// La bruja está a punto de lanzar su hechizo. De aquí salen los dos finales.
  void _choice() => _news.add(
    _stella(
      '¡Nos va a hechizar! ¡Igual que a Sisi, igual que a todos! ¡Rápido! ¿Qué hacemos?',
      options: [('¡Detrás del escudo, las dos cabezas!', _together), ('¡Me pongo delante de Stella!', () => scene = StoryScene.cambio)],
    ),
  );

  void _together() {
    events
      ..emit(const Moment(Cue.clang))
      ..emit(Sparkle(Spot(_feet.x, _feet.y + 1.2, _feet.z), 40, 5));
    _news
      ..add(
        _Page(
          '¡Clonc!',
          'Dos cabezas caben justas detrás de un escudo. El rayo verde rebotó y le chamuscó el sombrero a la bruja, que se marchó por donde vino, gritando.',
        ),
      )
      ..addAll(_plan2());
  }

  List<_Page> _plan2() => [
    _stella('¡Era ella! La que hechizó a Tizón, a Alba y a todos los demás. Vive en una cueva con cara de cueva, detrás del último portal.'),
    _stella(
      'Con el escudo no basta. Necesitamos algo que le devuelva sus propios hechizos: el Espejo de Hielo de Cumbre Cristal. ¡El portal blanco del pueblo ya despierta!',
    ),
  ];

  /// Se cambia de personaje. La partida escucha y viste a quien toca.
  void _swapRoles(bool on) {
    if (swapped == on) return;
    swapped = on;
    _view = null;
    events.emit(const RolesChanged());
  }

  /// Vuelve a la luna, justo antes del hechizo de la bruja: para ver el otro final.
  void _retell() {
    saga = SagaStep.luna;
    _swapRoles(false);
    beast(BossId.sisi).friend = beast(BossId.malva).friend = false;
    _view = null;
    _settle();
    _news.add(
      _Page(
        'Érase otra vez...',
        'Cierras los ojos y la historia da marcha atrás, hasta la noche de la luna. Sisi vuelve a dormir enroscada en la luna. Esta vez puedes elegir otra cosa.',
      ),
    );
  }

  // ---------------------------------------------------------------- charlas

  void _corro() => _pages.add(
    _Page(
      'El corro de la luna',
      'Las piedras zumban bajito, como esperando una canción. Debajo, algo enorme respira en sueños. ¿Cantas la nana?',
      options: [('Cantar la nana', () => scene = StoryScene.nana), ('Todavía no', () {})],
    ),
  );

  /// Stella o, si se juega con ella, el personaje de quien juega.
  void _chat() {
    final who = partner, best = records['lluvia'];
    who.emote = Emote.wave;
    _Page says(String text, [List<(String, void Function())> options = const []]) => _Page(who.name, text, subtitle: who.role, options: options);
    if (!free) {
      _pages.add(
        says(
          '¡Primero el espejo, luego la bruja! Alba, Tizón y yo vigilamos el pueblo. Llévate a quien quieras: montar en Alba es como montar en el amanecer.',
        ),
      );
      return;
    }
    _pages.add(
      says(
        best == null
            ? 'Esta noche van a caer estrellas. De las pequeñas, de las que no se rompen. ¿Las atrapamos?'
            : 'Tu mejor lluvia: $best estrellas. ¿A que no la superas?',
        [
          ('Lluvia de estrellas', () => _startGame(StarRain(events, math.Random((time * 1000).round())))),
          (
            'Cambiar de papeles',
            () {
              _swapRoles(!swapped);
              _settle();
              events.emit(Sparkle(Spot(_feet.x, _feet.y + 1.2, _feet.z), 40, 4));
              _pages.add(
                _Page(
                  '¡Cambio!',
                  swapped ? 'Ahora juegas con Stella. Para volver, habla con ${twin.name}.' : 'Ahora juegas con ${twin.name}. Para volver, habla con Stella.',
                ),
              );
            },
          ),
          ('Contar la historia otra vez', _retell),
          ('Nada, solo saludar', () {}),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- minijuegos

  void _startGame(Minigame g) {
    game = g;
    events
      ..emit(const MoodChanged())
      ..emit(Notice(g is Ride ? '¡Agárrate! Cruza los aros de luz.' : '¡Corre a las sombras: ahí caerán!'));
  }

  void _updateGame(double dt, Player p) {
    final g = game;
    if (g is StarRain) {
      g.update(dt, p);
      if (Adventure.plaza.flatDistance(p.pos.x, p.pos.z) > 34) g.seconds = 0;
    }
    if (g != null && g.over) _endGame(g, p);
  }

  void _endGame(Minigame g, Player p) {
    game = null;
    final best = records[g.id], better = g.score > (best ?? 0);
    if (better) records[g.id] = g.score;
    if (g is Ride) {
      const d = Adventure.den;
      dragon.breathing = false;
      // A un lado: de frente, la fuente queda detrás y la cámara no cabe.
      final a = d.yaw - 0.9;
      p.teleport(d.x + math.sin(a) * 5, villageY(d.x, d.z) + 0.02, d.z + math.cos(a) * 5, a + math.pi);
      _landed = 1;
    }
    final won = g.score >= g.prize, coins = (won ? 1 : 0) + (better && best != null ? 1 : 0);
    if (coins > 0) market.earn(coins);
    if (won) heroEmote = Emote.dance;
    events
      ..emit(const MoodChanged())
      ..emit(Moment(won ? Cue.win : Cue.quest));
    final what = g is Ride ? 'Cruzaste ${g.score} de ${g.goal} aros' : 'Atrapaste ${g.score} ${g.score == 1 ? 'estrella' : 'estrellas'}';
    _news.add(
      _Page(g.name, '$what. ${better ? '¡Es tu mejor marca!' : 'Tu mejor marca sigue siendo $best.'}${won ? '' : ' ¡Con ${g.prize} se gana una moneda!'}'),
    );
  }

  // ---------------------------------------------------------------- Copo

  /// Con Copo, el mar se congela bajo los pies.
  void _freeze(double dt, Player p) {
    for (var i = 0; i < floes.length; i++) {
      if (floes[i].life > 0) floes[i].life -= dt;
    }
    if (!_with(KittenId.copo) && riding?.foe.id != BossId.ventisca) return;
    final x = p.pos.x + p.vel.x * 0.12, z = p.pos.z + p.vel.z * 0.12;
    if (p.pos.y > water + 2.4 || p.pos.y < water - 0.6 || x.abs() > 330 || z.abs() > 330) return;
    if (here?.ground.heightAt(x, z) != null || villageY(x, z) > water + 0.1) return;
    Floe? old;
    for (var i = 0; i < floes.length; i++) {
      final f = floes[i];
      if (f.life > 0.8 && (f.x - x).abs() < 0.7 && (f.z - z).abs() < 0.7) return;
      if (old == null || f.life < old.life) old = f;
    }
    old!
      ..x = x
      ..z = z
      ..life = Floe.seconds;
    old.solid
      ..x0 = x - Floe.half
      ..x1 = x + Floe.half
      ..z0 = z - Floe.half
      ..z1 = z + Floe.half
      ..y0 = water - 0.5
      ..y1 = water + 0.08;
    events.emit(Sparkle(Spot(x, water + 0.2, z), 2, 1.2));
  }

  // ---------------------------------------------------------------- guardado

  Object _serializeSaga() => {
    'step': saga.name,
    'swapped': swapped,
    'dress': stella.look.toJson(),
    'records': {...records},
  };

  void _loadSaga(Object? data) {
    if (data is Map) {
      saga = SagaStep.values.asNameMap()[data['step']] ?? SagaStep.espera;
      swapped = data['swapped'] == true && saga.index >= SagaStep.camino.index;
      if (data['dress'] case final Map<Object?, Object?> d) stella.look = AvatarLook.fromJson(d);
      if (data['records'] case final Map<Object?, Object?> r) {
        for (final e in r.entries) {
          if ((e.key, e.value) case (final String k, final int n)) records[k] = n;
        }
      }
    }
    // Las partidas de la 0.6 se quedaron justo aquí.
    if (siege.step == SiegeStep.rescate && saga == SagaStep.espera) saga = SagaStep.luna;
    if (siege.step != SiegeStep.rescate) saga = SagaStep.espera;
  }

  /// A quién se ha vencido. Antes de la 0.10 no se guardaba: sale de por dónde iba la historia, y lo que falta queda por jugar.
  void _loadBeasts(Object? data) {
    if (data is List) {
      for (final b in beasts) {
        b.friend = data.contains(b.foe.id.name);
      }
      return;
    }
    if (siege.step.index >= SiegeStep.princesa.index) beast(BossId.tizon).friend = beast(BossId.alba).friend = true;
    if (saga.index >= SagaStep.camino.index) beast(BossId.sisi).friend = true;
    if (saga == SagaStep.libre) saga = SagaStep.camino;
    if (!atlas.lands.any((l) => l.saved)) return;
    _news.add(
      _Page(
        '¡La historia ha crecido!',
        'Ahora en cada mundo manda alguien, y todos tienen barra de salud. Hay $wild por vencer, y a quien venzas podrás montarlo. ¡Ve a buscarlos: esperan en sus arenas!',
      ),
    );
  }
}
