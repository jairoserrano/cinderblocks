part of 'adventure.dart';

/// Una página de charla con lo que hace cada respuesta.
class _Page {
  _Page(String title, String text, {String? subtitle, this.options = const []})
    : node = DialogueNode(title: title, subtitle: subtitle, text: text, options: [for (final o in options) o.$1]);
  final DialogueNode node;
  final List<(String, void Function())> options;
}

/// Cosas de los mundos con las que se puede hacer algo.
enum Relic { armadura, campana, corro, nido, tizon }

/// Con quién se habla en la aventura y qué se dice.
extension AdventureTalk on Adventure {
  /// Reto (en su puerta), gatito, persona u objeto al alcance, o null.
  Object? nearest(Pos p) {
    // En plena batalla solo importa la bola que viene.
    if (battle case final b?) return b.near;
    if (game != null) return null;
    Object? best;
    var d = 2.5;
    for (var i = 0; i < cats.length; i++) {
      final c = cats[i];
      if (c.mode == KittenMode.lejos || c.mode == KittenMode.contigo || c.moving || c.distance >= d) continue;
      d = c.distance;
      best = c;
    }
    if (run != null) return best;
    if (best == null) {
      if (market.nearest(p, here?.def.id) case final s?) return s;
    }
    for (var i = 0; i < cast.length; i++) {
      if (cast[i].visible && cast[i].distance < d + 0.4) {
        d = cast[i].distance;
        best = cast[i];
      }
    }
    final l = here;
    if (l == null) {
      if (best != null) return best;
      if ((siege.step == SiegeStep.campana || free) && siege.bell.flatDistance(p.x, p.z) < 2.6) return Relic.campana;
      if (free && Adventure.den.flatDistance(p.x, p.z) < 4.4) return Relic.tizon;
      return siege.wallAt(p);
    }
    if (l.def.id == WorldId.volcan && !armor && l.mark!.flatDistance(p.x, p.z) < 2.6 && (l.mark!.y - p.y).abs() < 1.5) return Relic.armadura;
    if (l.def.id == WorldId.luna && l.saved && (free || saga == SagaStep.luna) && ring.flatDistance(p.x, p.z) < 3.4) return Relic.corro;
    if (l.def.id == WorldId.nido && l.saved && nest.flatDistance(p.x, p.z) < 5.6 && (nest.y - p.y).abs() < 2) return Relic.nido;
    for (var i = 0; i < l.gates.length; i++) {
      final q = l.gates[i].flatDistance(p.x, p.z);
      if (_atGate && identical(l.runs[i], _chosen)) {
        if (q < 5) continue;
        _atGate = false;
      }
      if (q >= d + 0.6 || (l.gates[i].y - p.y).abs() > 2) continue;
      d = q;
      best = l.runs[i];
    }
    return best;
  }

  String? prompt(Object? target) => switch (target) {
    ChallengeRun(:final def) => 'Jugar · ${def.name}',
    KittenState(mode: KittenMode.suelto, :final kitten) => kitten.wish == Wish.escondite ? '¡Te encontré, ${kitten.name}!' : 'Saludar a ${kitten.name}',
    KittenState(:final kitten) => 'Jugar con ${kitten.name}',
    Person(:final name) => 'Hablar con $name',
    Stall() => 'Tienda de Don Caracol',
    Relic.armadura => 'Mirar la armadura',
    Relic.campana => 'Tocar la campana',
    Relic.corro => free ? 'Jugar con Alba' : 'Cantar la nana',
    Relic.nido => free ? 'Hablar con Sisi' : 'Acercarte a Tizón',
    Relic.tizon => 'Hablar con Tizón',
    Rampart(:final bricks) => 'Levantar la muralla (${bricks + 1} de ${Rampart.layers})',
    Ember() => '¡Devuélvela!',
    Ride() => 'Bajar',
    Npc(:final name) => 'Llamar a $name',
    _ => null,
  };

  DialogueNode? talk(Object target) {
    _pages.clear();
    switch (target) {
      case ChallengeRun():
        _pages.add(_gate(target));
      case KittenState(friend: true):
        _pages.add(
          _Page(
            target.kitten.name,
            cursed
                ? '${target.kitten.name} eriza el lomo y se esconde. ¡No le gusta nada esa armadura!'
                : '${target.kitten.name} se frota contra tus piernas. ${target.kitten.power}.',
            subtitle: target.kitten.title,
            options: cursed ? const [] : [('Ven conmigo', () => pick(target.kitten.id)), ('Quédate en casa', () => target.joy = 1.5)],
          ),
        );
        events.emit(const Moment(Cue.meow));
      case KittenState():
        _meet(target);
      case Person():
        identical(target, malva) ? _visit() : (identical(target, stella) ? _meetStella() : _chat());
      case Rampart():
        _build(target);
      case Npc():
        _callIn(target);
      case Relic.campana:
        _bellPage();
      case Relic.corro:
        _corro();
      case Relic.nido:
        _nest();
      case Relic.tizon:
        _tizon();
      case Relic.armadura:
        _pages.add(
          _Page(
            'Una armadura dormida',
            'Brilla sola en la oscuridad. En la piedra hay unas letras muy viejas: «Quien me lleve, solo andará».',
            options: [('Ponérmela', _wear), ('Mejor no', () {})],
          ),
        );
      default:
        return null;
    }
    return _pages.firstOrNull?.node;
  }

  _Page _gate(ChallengeRun r) {
    void go(Difficulty d) {
      r.choose(d);
      final gate = atlas.land(r.world.id).gates[atlas.land(r.world.id).runs.indexOf(r)], first = r.steps.first;
      _chosen = r;
      _atGate = true;
      _heading = angleOf(first.x - gate.x, first.z - gate.z);
      events.emit(Notice('${r.def.name} · ${d.label}: ¡salta al primer escalón!'));
    }

    final won = [
      for (final d in Difficulty.values)
        if (r.wins[d.index] > 0) d.label,
    ];
    final prize = r.world.loot?.pieces[r.number];
    return _Page(
      r.def.name,
      won.isEmpty
          ? '${prize == null ? '' : 'Arriba del todo está $prize. '}¿Cómo quieres jugar? Si algo se te hace difícil, el camino te echará una mano.'
          : 'Ya lo superaste en ${won.join(' y ').toLowerCase()}. ¡El camino cambia cada vez!',
      subtitle: 'Reto de ${r.world.name}',
      options: [for (final d in Difficulty.values) (d.label, () => go(d)), ('Ahora no', () {})],
    );
  }

  void _meet(KittenState c) {
    final k = c.kitten;
    void thanks() {
      _pages
        ..add(_Page(k.name, k.thanks, subtitle: k.title))
        ..add(
          _Page(
            '¡${k.name} es tu ${k.female ? 'amiga' : 'amigo'}!',
            cursed
                ? '${k.power}. Pero la armadura le da miedo: te esperará en casa hasta que rompas la maldición.'
                : '${k.power}. Puedes elegir quién te acompaña en el menú, en Gatitos.',
            subtitle: k.title,
          ),
        );
      _befriend(c);
    }

    events.emit(const Moment(Cue.meow));
    switch (k.wish) {
      case Wish.mimo || Wish.legendario:
        _pages.add(_Page(k.name, k.hello, subtitle: k.title));
        thanks();
      case Wish.escondite:
        if (c.found == 0) _pages.add(_Page(k.name, k.hello, subtitle: k.title));
        c.found++;
        c.joy = 1.5;
        _view = null;
        if (c.found >= 3) return thanks();
        final left = 3 - c.found;
        events.emit(Notice('¡Encontraste a ${k.name}! ${left == 1 ? 'Falta 1 vez' : 'Faltan $left veces'}.'));
      case Wish.chispas:
        final l = atlas.land(k.world!), left = sparksWanted - l.taken;
        _pages.add(_Page(k.name, k.hello, subtitle: k.title));
        if (left <= 0) return thanks();
        _pages.add(_Page(k.name, 'Te ${left == 1 ? 'falta 1 chispa' : 'faltan $left chispas'}. Hay por todo ${l.def.name}.', subtitle: k.title));
    }
  }

  /// ¡Clonc! Protege muchísimo, pero está maldita: ningún gatito se acerca hasta que Malva la arregle.
  void _wear() {
    armor = true;
    for (final c in cats) {
      if (c.mode == KittenMode.contigo) c.mode = KittenMode.casa;
    }
    _moved = true;
    _view = null;
    events
      ..emit(const GearChanged())
      ..emit(const Moment(Cue.curse))
      ..emit(Sparkle(atlas.land(WorldId.volcan).mark!, 24, 3));
    _pages
      ..add(_Page('¡Clonc!', 'La armadura salta de la piedra y se te pega al cuerpo. ¡Te queda perfecta! Es ligera como una pluma y dura como una montaña.'))
      ..add(
        _Page(
          '...¿Y los gatitos?',
          'Todos salieron corriendo con la cola como un plumero. ¡La armadura está maldita! Mientras la lleves, ninguno querrá acercarse.',
        ),
      )
      ..add(_Page('La maldición', 'Alguien tiene que saber cómo romperla. En Volcán Brasa cuentan que en la selva vive una bruja...'));
  }

  // ---------------------------------------------------------------- Malva

  void _visit() {
    _Page says(String text, [List<(String, void Function())> options = const []]) => _Page(malva.name, text, subtitle: malva.role, options: options);
    final selva = atlas.land(WorldId.selva), left = 3 - selva.wins;
    malva.emote = Emote.wave;
    if (blessed) {
      final k = _chats++ % 3;
      _pages.add(
        says(
          const [
            '¿Ya no te sigue la sombra? ¡Claro que no! Soy buenísima. Un poco despistada, pero buenísima.',
            'Los dragones siempre vuelven a donde los vieron una vez. Avisa a tu pueblo: hará falta una muralla bien alta.',
            'Esa espada no hace daño a nadie. Devuelve lo que te tiran, que es mucho más divertido.',
          ][k],
        ),
      );
    } else if (!armor) {
      _pages
        ..add(says('¡Achís! Huelo a estrellas, a mar... y a aventura. Soy Malva, la bruja de esta selva. De las buenas. Casi siempre.'))
        ..add(says('Un dragón dejó tu pueblo gris, ¿verdad? Necesitarás espada, escudo y armadura. Cuando los tengas, vuelve: yo sé despertarlos.'));
    } else if (!_met) {
      _met = true;
      _view = null;
      events.emit(const Moment(Cue.magic));
      _pages
        ..add(says('¡Ay, ay, ay! ¡Esa armadura! La hice yo, de joven, para un caballero presumido que no quería a nadie a su lado.'))
        ..add(says('Le puse una maldición de nada: que anduviera solo hasta aprender. Y luego... la olvidé en una cueva. ¡Qué cabeza!'))
        ..add(
          left <= 0
              ? says('Para romperla hacen falta tres ingredientes... ¡y ya los tienes todos! Háblame otra vez y encendemos el caldero.')
              : says(
                  'Puedo romperla, y de paso despertar tu espada y tu escudo. Tráeme rocío de habichuela, risa de hoja y sombra de seta. Los guardan los tres retos.',
                ),
        );
    } else if (left > 0) {
      _pages.add(
        says(
          'Te ${left == 1 ? 'falta' : 'faltan'} ${[for (final (i, r) in selva.runs.indexed)
            if (!r.won) selva.def.loot!.pieces[i]].join(' y ')}. ¡Sin prisa! Bueno, con un poquito de prisa: se me enfría el caldero.',
        ),
      );
    } else {
      _pages.add(
        says('¡Los tres ingredientes! Da un paso atrás. Otro. Otro más... Ahí. ¿Lista tu cara de valiente?', [
          ('¡Que empiece la magia!', () => scene = StoryScene.encanto),
          ('Un momento', () {}),
        ]),
      );
    }
  }

  /// Lo que explica Malva al acabar el encantamiento.
  void _afterCharm() => _news
    ..add(
      _Page(
        malva.name,
        'La Espada Arcoíris devuelve la ceniza a quien la sopla. El Escudo de Brasas aguanta cualquier golpe. Y la armadura ya solo hace cosquillas.',
        subtitle: malva.role,
      ),
    )
    ..add(
      _Page(
        malva.name,
        'Tus gatitos ya no te tienen miedo. Date prisa: los dragones siempre vuelven, y tu pueblo necesitará una muralla.',
        subtitle: malva.role,
      ),
    );
}
