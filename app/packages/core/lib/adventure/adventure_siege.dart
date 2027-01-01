part of 'adventure.dart';

/// La parte del pueblo de la aventura: la muralla, los vecinos, la batalla y la princesa.
extension AdventureSiege on Adventure {
  /// La batalla en marcha, sea donde sea.
  Battle? get battle => siege.battle ?? duel;

  /// Donde se posa Alba y donde espera Stella.
  static const perch = Spot(10.2, 0, -1.6, 4.55), court = Spot(7.7, 0, -3.4, 3.94);

  void _updateSiege(double dt, Player p) {
    final s = siege, was = s.step;
    s.update(dt);
    if (_nudge case final to?) {
      _nudge = null;
      p.teleport(to.x, to.y, to.z, to.yaw);
    }
    if (s.step == SiegeStep.paz && blessed && here == null && p.grounded && scene == null) _alarm();
    final b = s.battle;
    if (b != null) {
      if (here != null) {
        s.retreat();
        dragon.visible = false;
      } else {
        b.update(dt, p);
        if (b.escaping && scene == null) scene = StoryScene.fuga;
        if (b.ended(dt) && scene == null) scene = StoryScene.alba;
      }
    }
    if (s.step != was) _view = null;
  }

  /// Lía reúne al pueblo.
  void _alarm() {
    siege.step = SiegeStep.muralla;
    _view = null;
    _news
      ..add(_says('lia', '¡Volviste! ¡Y brillas de los pies a la cabeza! Cuéntame: ¿es verdad lo que pone en ese libro? ¿Que los dragones siempre vuelven?'))
      ..add(
        _says(
          'lia',
          'Entonces no hay tiempo que perder. ¡Vamos a construir la muralla más bonita del mundo! Siete tramos, siete torres, un color para cada una.',
        ),
      )
      ..add(_says('lia', 'Marqué los sitios con piedras alrededor de la plaza. Acércate y levántalos. Si te acompaña un gatito, ¡irá el doble de rápido!'));
  }

  _Page _says(String npc, String text, {List<(String, void Function())> options = const []}) {
    final n = npcById[npc]!;
    return _Page(n.name, text, subtitle: n.role, options: options);
  }

  _Page _stella(String text, {List<(String, void Function())> options = const []}) => _Page(stella.name, text, subtitle: stella.role, options: options);

  /// Pone una hilada. No abre conversación: se puede repetir sin esperar.
  void _build(Rampart w) {
    final helper = companion;
    siege.raise(w, helped: helper != null);
    if (helper != null) helper.joy = 1.2;
    heroEmote = w.done ? Emote.jump : Emote.wave;
    _nudge = _outOf(w);
    _view = null;
    if (siege.step != SiegeStep.refugio) return;
    _news
      ..add(_says('tomas', '¡Qué muralla! Y mira ahí, junto a la plaza: terminé el refugio. Puerta redonda, colchonetas y galletas para tres días.'))
      ..add(_says('tomas', 'Ahora hay que poner a salvo a los vecinos. Búscalos y diles que corran al refugio. ¡Hasta a los que digan que no tienen miedo!'));
  }

  /// Si la pared crece donde uno está, un paso atrás.
  Spot? _outOf(Rampart w) {
    final (u, v) = w.local(_feet.x, _feet.z);
    final depth = u.abs() < 2.2 ? 2.3 : 1.4;
    if (u.abs() > 5.6 || v.abs() > depth) return null;
    final d = depth + 0.2 - v, s = math.sin(w.at.yaw), c = math.cos(w.at.yaw), x = _feet.x + s * d, z = _feet.z + c * d;
    return Spot(x, math.max(_feet.y, villageY(x, z)) + 0.02, z, w.at.yaw + math.pi);
  }

  /// Vecino al que hay que mandar al refugio.
  bool mustCall(Npc n) => siege.wants(_stateOf(n));
  NpcState _stateOf(Npc n) => siege.people.firstWhere((s) => s.npc.id == n.id);

  static const _replies = {
    'lia': '¿Al refugio? ¡Pero si lo dibujé yo! Está bien, está bien: la alcaldesa da ejemplo. ¡Corro!',
    'tomas': 'Llevo el martillo, por si hay que clavar algo. ¡Voy para allá!',
    'coral': '¿Un dragón? ¡Qué ola más rara! Agarro mi tabla y voy.',
    'musgo': 'Estadísticamente, dentro de un refugio se está mejor que fuera. ¡Me voy corriendo!',
    'ambar': 'Ay, qué emoción. La última vez que corrí hacia un refugio tenía ocho años. ¡Allá voy, mi cielo!',
    'nube': '¡Aquí Capitán Nube, iniciando maniobra de esconderse! Cambio y corro.',
    'pixel': '¡Voy, voy, voy! Espera, ¿llevo todo? Creo que sí. ¿Y si me falta algo? Bah, ¡seguro que no!',
  };

  void _callIn(Npc n) {
    siege.call(_stateOf(n));
    _view = null;
    _pages.add(_says(n.id, _replies[n.id]!));
    final left = siege.outside.length;
    if (left > 0) {
      events.emit(Notice(left == 1 ? '¡Falta 1 vecino!' : 'Faltan $left vecinos.'));
    } else {
      events.emit(const Moment(Cue.quest));
      _news.add(
        _Page('Todos a salvo', 'Desde el refugio te saludan siete manos. Junto a la puerta cuelga una campana. Cuando la toques, empezará la batalla.'),
      );
    }
  }

  void _bellPage() => _pages.add(
    beast(BossId.tizon).friend
        ? _Page(
            'La campana',
            'Tizón levanta una oreja. ¡Es la señal para jugar a devolver bolas en la plaza!',
            options: [
              (
                '¡Tolón, tolón!',
                () {
                  siege.ring = 1;
                  events.emit(const Moment(Cue.bell));
                  _startDuel(beast(BossId.tizon), replay: true);
                },
              ),
              ('Todavía no', () {}),
            ],
          )
        : _Page(
            'La campana',
            'Si suena, los siete cristales se encenderán... y Tizón vendrá a ver qué pasa. Es enorme y no se rinde fácil. ¿Preparada la espada?',
            options: [('¡Tolón, tolón!', () => scene = StoryScene.regreso), ('Todavía no', () {})],
          ),
  );

  void _meetStella() {
    stella.emote = Emote.wave;
    if (siege.step != SiegeStep.princesa) return _chat();
    {
      _pages
        ..add(_stella('¡Hola! Soy Stella, princesa del Cielo de Luna. Ella es Alba, mi fénix. ¡Qué manera de devolver bolas de ceniza! Me tienes que enseñar.'))
        ..add(
          _stella(
            '¿Sabes las treinta y dos estrellas que juntaste? Se cayeron de mi cielo una noche de tormenta. Mandé a Alba a buscarlas y no volvió. Hasta que tú la despertaste. ¡Gracias! Por las estrellas y por ella.',
          ),
        )
        ..add(
          _stella(
            'El humo que salió de Tizón era verde. El de Alba, también. Es la misma magia. Alguien anda por los mundos hechizando a todo el que encuentra.',
          ),
        )
        ..add(
          _stella(
            'Si averiguáramos quién es, nadie más tendría que pelear. ¿Hacemos equipo?',
            options: [('¡Equipo!', () => scene = StoryScene.rapto), ('Espera un momento', () {})],
          ),
        );
    }
  }

  static Spot _facing(Spot s, double yaw) => Spot(s.x, s.y, s.z, yaw);

  /// Dónde se pone quien juega para una escena, o null si se queda donde está.
  Spot? heroSpot(StoryScene s) => switch (s) {
    StoryScene.encanto => charmSpot(anchorOf(s)),
    StoryScene.regreso => const Spot(0, 0.02, -11, 0),
    StoryScene.alba || StoryScene.rapto || StoryScene.fin => const Spot(2.4, 0.02, -7.8, 0.9),
    StoryScene.nana || StoryScene.estrella || StoryScene.cambio => _facing(spotBy(ring, 0, 0.02, -3), ring.yaw),
    StoryScene.jefe || StoryScene.amigo || StoryScene.bruja || StoryScene.espejo => _facing(spotBy(anchorOf(s), 0, 0.02, -3.5), anchorOf(s).yaw),
    _ => null,
  };
}
