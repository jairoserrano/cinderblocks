part of 'adventure.dart';

/// Del rapto al final: el duelo con Alba, el cambio de papeles, la víbora, y lo que se puede hacer cuando todo está a salvo.
extension AdventureSaga on Adventure {
  bool get free => saga == SagaStep.libre;

  /// Dónde viven Alba y su amiga desde el rescate: junto a la entrada de la plaza, sin tapar ningún portal.
  static const roost = Spot(7.5, 0, -14.6, -0.47), porch = Spot(4.2, 0, -12.6, -0.32);

  /// Quien espera en el pueblo o en los aros: Stella o, si se juega con ella, el personaje de quien juega.
  Person get partner => swapped ? twin : stella;

  /// Corro de piedras de la luna y nido de Tizón.
  Spot get ring => atlas.land(WorldId.luna).mark!;
  Spot get nest => atlas.land(WorldId.nido).mark!;

  /// Lo alto del observatorio, y los aros sobre el nido.
  Spot get _tower {
    final l = atlas.land(WorldId.luna), y = l.ground.heightAt(l.def.x, l.def.z)!;
    return Spot(l.def.x + 2.72, y + 7.42, l.def.z, math.pi / 2);
  }

  Spot get _bubble => Spot(nest.x, nest.y + 8.4, nest.z, 0);

  /// La mantita de Tizón, donde duerme Sisi desde que cabe.
  Spot get _cushion => Spot(nest.x, nest.y + 0.7, nest.z + 3.4, 0.35);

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
    if (home) partner.stand(_ground(met ? AdventureSiege.court : porch));
    if (k case (final who, final at)) who.stand(at);
    final p = _ground(met ? AdventureSiege.perch : roost);
    phoenix
      ..sit(p.x, p.y, p.z, p.yaw)
      ..visible = met || free || saga == SagaStep.camino;
    // Recién salvadas, siguen en la luna mientras quien juega siga allí.
    if (saga == SagaStep.camino && here?.def.id == WorldId.luna) _byTheRing();
    feather = 0;
    viperSize = free ? Adventure.tiny : 1;
    _coilUp();
  }

  Spot _ground(Spot s) => Spot(s.x, villageY(s.x, s.z), s.z, s.yaw);

  /// La víbora según dónde está quien juega: enroscada en la montaña o, ya pequeña, en el nido.
  void _coilUp() {
    final n = nest;
    viper
      ..breathing = false
      ..pitch = 0;
    if (free) {
      viper
        ..visible = here?.def.id == WorldId.nido
        ..yaw = _cushion.yaw
        ..pos.set(_cushion.x, _cushion.y, _cushion.z);
      return;
    }
    // Dormida al otro lado de la cima: solo se le ve el cuerpo.
    viper
      ..visible = saga == SagaStep.camino && here?.def.id == WorldId.nido
      ..yaw = 0
      ..pos.set(n.x - 3, n.y - 8, n.z - 15.5);
  }

  // ---------------------------------------------------------------- bucle

  void _updateSaga(double dt, Player p) {
    if (_after > 0 && (_after -= dt) <= 0) events.emit(const MoodChanged());
    if (_giddy > 0) _giddy -= dt;
    final d = duel;
    if (d != null) return _updateDuel(d, dt, p);
    if (scene != null) return;
    // Alba da vueltas al observatorio mientras dura el hechizo.
    if (saga == SagaStep.luna) {
      final l = here;
      if (l != null && l.def.id == WorldId.luna) {
        phoenix
          ..circle(l.def.x, l.def.y + 13, l.def.z, 15, time * 1.4)
          ..rainbow = false
          ..breathing = true;
      } else {
        phoenix.visible = false;
      }
    }
  }

  void _updateDuel(Battle d, double dt, Player p) {
    final where = d.foe == Foe.juego ? null : (d.foe == Foe.alba ? WorldId.luna : WorldId.nido);
    if (here?.def.id != where) return _stopDuel();
    d.update(dt, p);
    if (d.foe == Foe.vibora) {
      // Tizón anima desde arriba, y con cada acierto pinta el cielo.
      if (d.stun > 0) _giddy = 1.6;
      dragon
        ..circle(nest.x, nest.y + 15, nest.z, 11, time * 1.6)
        ..rainbow = true
        ..breathing = _giddy > 0;
    }
    d.boss.rainbow = d.foe == Foe.juego || d.foe == Foe.alba && d.round == Round.furia && d.hits >= 3;
    if (!d.ended(dt) || scene != null) return;
    final again = _replay, foe = d.foe;
    _stopDuel(quiet: !again);
    if (!again) {
      scene = foe == Foe.alba ? StoryScene.estrella : StoryScene.espejo;
      return;
    }
    heroEmote = Emote.jump;
    events.emit(const Moment(Cue.win));
    market.earn(1);
    _news.add(
      _Page('¡Ganaste!', switch (foe) {
        Foe.alba => 'Alba da una voltereta y te deja una pluma tibia en el pelo. ¡Quiere la revancha!',
        Foe.vibora => 'Sisi se ríe tan fuerte que se le hace un nudo. «¡Otra! ¡Otra! ¡Otra!»',
        _ => 'Tizón resopla humo de colores y se tumba panza arriba. ¡Se divirtió muchísimo!',
      }),
    );
  }

  /// [replay] = ya se ganó antes: es por jugar y no hay escena al final.
  void _startDuel(Foe foe, {bool replay = false}) {
    _replay = replay;
    if (foe == Foe.vibora) viperSize = 1;
    final at = foe == Foe.alba ? ring : (foe == Foe.vibora ? Spot(nest.x, nest.y, nest.z, math.pi) : _ground(Adventure.plaza));
    duel = Battle(events, foe, foe == Foe.alba ? phoenix : (foe == Foe.vibora ? viper : dragon), at: at, groundY: _groundAt);
    gearShown = true;
    events
      ..emit(const GearChanged())
      ..emit(const MoodChanged());
  }

  double _groundAt(double x, double z) => here?.ground.heightAt(x, z) ?? (here == null ? villageY(x, z) : -99);

  void _stopDuel({bool quiet = false}) {
    duel = null;
    dragon.rainbow = false;
    if (!quiet) {
      _settle();
      events.emit(const MoodChanged());
    }
  }

  // ---------------------------------------------------------------- lo que se decide

  /// La víbora está a punto de mirar. De aquí salen los dos finales.
  void _choice() => _news.add(
    _stella(
      '¡Nos va a mirar! Quien mire esos ojos hará lo que ella diga. ¡Rápido! ¿Qué hacemos?',
      options: [('¡Detrás del escudo, las dos cabezas!', _together), ('¡Me pongo delante de Stella!', () => scene = StoryScene.cambio)],
    ),
  );

  void _together() {
    events
      ..emit(const Moment(Cue.clang))
      ..emit(Sparkle(Spot(_feet.x, _feet.y + 1.2, _feet.z), 40, 5));
    _news
      ..add(_Page('¡Clonc!', 'Dos cabezas caben justas detrás de un escudo. La mirada violeta rebotó, y la víbora se marchó enfadadísima por donde vino.'))
      ..addAll(_plan2());
  }

  List<_Page> _plan2() => [
    _stella('Esa víbora vive en lo alto del Nido de Tizón. Por eso el pobre dragón hace cosas malas sin querer: ¡lo tiene hechizado, igual que a Alba!'),
    _stella(
      'Con el escudo no basta. Necesitamos algo que le devuelva la mirada: el Espejo de Hielo de Cumbre Cristal. ¡El portal blanco del pueblo ya despierta!',
    ),
  ];

  /// Se cambia de personaje. La partida escucha y viste a quien toca.
  void _swapRoles(bool on) {
    if (swapped == on) return;
    swapped = on;
    _view = null;
    events.emit(const RolesChanged());
  }

  /// Vuelve a la luna, justo antes de que mire la víbora: para ver el otro final.
  void _retell() {
    saga = SagaStep.luna;
    _swapRoles(false);
    _view = null;
    _settle();
    _news.add(
      _Page(
        'Érase otra vez...',
        'Cierras los ojos y la historia da marcha atrás, hasta la noche de la luna. Alba vuelve a dar vueltas. Esta vez puedes elegir otra cosa.',
      ),
    );
  }

  // ---------------------------------------------------------------- charlas

  void _corro() => _pages.add(
    free
        ? _Page(
            'El corro de la luna',
            'Alba ladea la cabeza y esponja las plumas. ¡Quiere jugar a que se las devuelvas!',
            options: [('¡A jugar!', () => _startDuel(Foe.alba, replay: true)), ('Ahora no', () {})],
          )
        : _Page(
            'El corro de la luna',
            'Las piedras zumban bajito, como esperando una canción. ¿Cantas la nana de Alba?',
            options: [('Cantar la nana', () => scene = StoryScene.nana), ('Todavía no', () {})],
          ),
  );

  void _nest() => _pages.add(
    free
        ? _Page(
            'Sisi',
            '«¿Jugamos a que soy enooorme otra vez? ¡De mentira, de mentira!»',
            subtitle: 'La víbora más pequeña del mundo',
            options: [('¡A jugar!', () => _startDuel(Foe.vibora, replay: true)), ('Ahora no', () {})],
          )
        : _Page(
            'El nido',
            'Tizón duerme y habla en sueños. Dice «osito». ¿Le devuelves sus tesoros?',
            options: [('Dejarlos a su lado', () => scene = StoryScene.tesoros), ('Todavía no', () {})],
          ),
  );

  void _tizon() {
    final best = records['vuelo'];
    _pages.add(
      _Page(
        'Tizón',
        best == null
            ? 'Tizón agacha el cuello hasta el suelo. ¡Quiere que te subas! Doce aros brillan en el cielo.'
            : 'Tizón agacha el cuello hasta el suelo. Tu mejor vuelo: $best ${best == 1 ? 'aro' : 'aros'}. ¿Otra vuelta?',
        subtitle: 'El dragón que pinta el cielo',
        options: [('¡A volar!', () => _startGame(Ride(events, dragon))), ('Rascarle la barbilla', () => _giddy = 2.2)],
      ),
    );
  }

  /// Stella o, si se juega con ella, el personaje de quien juega.
  void _chat() {
    final who = partner, best = records['lluvia'];
    who.emote = Emote.wave;
    _Page says(String text, [List<(String, void Function())> options = const []]) => _Page(who.name, text, subtitle: who.role, options: options);
    if (!free) {
      _pages.add(says('¡Primero el espejo, luego la víbora! Alba y yo vigilamos el pueblo. Si ves a Tizón, dile que no estamos enfadados.'));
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

  /// Mandos del vuelo; lo llama la partida en lugar de mover al personaje.
  void fly(double dt, Ride r, Player p, double right, double up) {
    r.update(dt, right, up);
    r.seat(p.pos);
    p
      ..vel.set(0, 0, 0)
      ..yaw = r.dragon.yaw;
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
    if (!_with(KittenId.copo)) return;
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
}
