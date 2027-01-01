part of 'adventure.dart';

/// Una página de charla con lo que hace cada respuesta.
class _Page {
  _Page(String title, String text, {String? subtitle, this.options = const []})
    : node = DialogueNode(title: title, subtitle: subtitle, text: text, options: [for (final o in options) o.$1]);
  final DialogueNode node;
  final List<(String, void Function())> options;
}

/// Cosas de los mundos con las que se puede hacer algo.
enum Relic { armadura, campana, corro, caldero }

/// Con quién se habla en la aventura y qué se dice.
extension AdventureTalk on Adventure {
  /// Reto (en su puerta), gatito, persona u objeto al alcance, o null.
  Object? nearest(Pos p) {
    // En plena batalla solo importa la bola que viene o el jefe agotado; y montando, bajarse.
    if (battle case final b?) return b.target;
    if (game != null) return null;
    if (riding != null) return riding;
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
      return _beastAt(p) ?? siege.wallAt(p);
    }
    if (l.def.id == WorldId.volcan && !armor && l.mark!.flatDistance(p.x, p.z) < 2.6 && (l.mark!.y - p.y).abs() < 1.5) return Relic.armadura;
    if (l.def.id == WorldId.luna && l.saved && saga == SagaStep.luna && ring.flatDistance(p.x, p.z) < 3.4) return Relic.corro;
    if (l.def.id == WorldId.selva && l.mark!.flatDistance(p.x, p.z) < 3) return Relic.caldero;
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
    return best ?? _beastAt(p);
  }

  String? prompt(Object? target) => switch (target) {
    ChallengeRun(:final def) => 'Jugar · ${def.name}',
    KittenState(mode: KittenMode.suelto, :final kitten) => kitten.wish == Wish.escondite ? '¡Te encontré, ${kitten.name}!' : 'Saludar a ${kitten.name}',
    KittenState(:final kitten) => 'Jugar con ${kitten.name}',
    Person(:final name) => 'Hablar con $name',
    Stall() => 'Tienda de Don Caracol',
    Relic.armadura => 'Mirar la armadura',
    Relic.campana => 'Tocar la campana',
    Relic.corro => 'Cantar la nana',
    Relic.caldero => 'Mirar el caldero',
    final Beast b =>
      identical(b, riding)
          ? 'Bajar de ${b.foe.id == BossId.malva ? 'la escoba' : b.foe.name}'
          : (b.friend ? 'Hablar con ${b.foe.name}' : (landOf(b.foe.id)?.saved ?? false ? 'Retar a ${b.foe.name}' : '¿Qué es eso?')),
    Battle() => '¡Golpea!',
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
        identical(target, malva) ? _beastPage(beast(BossId.malva)) : (identical(target, stella) ? _meetStella() : _chat());
      case Rampart():
        _build(target);
      case Npc():
        _callIn(target);
      case Relic.campana:
        _bellPage();
      case Relic.corro:
        _corro();
      case Relic.caldero:
        _cauldron();
      case Beast():
        _beastPage(target);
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

  /// ¡Clonc! Protege muchísimo, pero está maldita: ningún gatito se acerca hasta romper la maldición.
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
      ..add(
        _Page(
          'La maldición',
          'Alguien tiene que saber cómo romperla. En la piedra, debajo de todo, hay una firma con telarañas: «Malva, bruja». Y un dibujo de una casa con forma de seta, en mitad de una selva...',
        ),
      );
  }

  // ---------------------------------------------------------------- la casa abandonada

  /// El caldero y el recetario que alguien dejó en la casa de la selva.
  void _cauldron() {
    const house = 'La casa abandonada', book = 'El recetario';
    final selva = atlas.land(WorldId.selva), left = 3 - selva.wins;
    if (blessed) {
      final k = _chats++ % 3;
      return _pages.add(
        _Page(
          book,
          const [
            '«Los dragones siempre vuelven adonde los vieron una vez», dice una página. Al lado, un dibujo de una muralla de siete colores.',
            '«Una espada de verdad no hace daño: devuelve lo que te tiran». Alguien subrayó la frase tres veces.',
            'En la última página hay una foto vieja: una niña con sombrero de bruja, sola, en una fiesta de cumpleaños. No hay nadie más en la foto.',
          ][k],
          subtitle: house,
        ),
      );
    }
    if (!armor) {
      _pages
        ..add(_Page(house, 'Hace años que aquí no vive nadie. El caldero todavía burbujea solo, como si no se hubiera enterado.'))
        ..add(
          _Page(
            book,
            'En la tapa pone: «Recetario de Malva. No tocar. Lo digo en serio». Debajo hay telarañas y una receta para romper maldiciones.',
            subtitle: house,
          ),
        );
      return;
    }
    if (!_met) {
      _met = true;
      _view = null;
      events.emit(const Moment(Cue.magic));
      _pages
        ..add(_Page(house, 'Hace años que aquí no vive nadie. Al acercarte con la armadura, el libro se abre él solito. ¡Flap, flap, flap!'))
        ..add(_Page(book, '«Armadura que anda sola. La hice para un caballero presumido que no quería a nadie a su lado. Ja, ja. Malva.»', subtitle: house));
      if (left > 0) {
        _pages.add(
          _Page(
            book,
            '«Para romper la maldición: rocío de liana, risa de hoja y sombra de seta. Los guardan los tres retos. (Nadie será tan tonto de buscarlos.)»',
            subtitle: house,
          ),
        );
        return;
      }
    }
    if (left > 0) {
      return _pages.add(
        _Page(
          book,
          'Te ${left == 1 ? 'falta' : 'faltan'} ${[for (final (i, r) in selva.runs.indexed)
            if (!r.won) selva.def.loot!.pieces[i]].join(' y ')}. El caldero hace glup, impaciente.',
          subtitle: house,
        ),
      );
    }
    _pages.add(
      _Page(
        book,
        '«Échalo todo a la vez, da un paso atrás y piensa en alguien a quien quieras mucho.» ¿Lo echas?',
        subtitle: house,
        options: [('¡Al caldero!', () => scene = StoryScene.encanto), ('Un momento', () {})],
      ),
    );
  }

  /// Lo que se lee al acabar el encantamiento.
  void _afterCharm() => _news
    ..add(
      _Page(
        'El recetario',
        'La Espada Arcoíris devuelve lo que te tiran. El Escudo de Brasas para un golpe y luego descansa. Y la armadura ya solo hace cosquillas.',
        subtitle: 'La casa abandonada',
      ),
    )
    ..add(
      _Page(
        'La última página',
        '«Nota: los dragones siempre vuelven adonde los vieron una vez.» ¡Tizón! ¡El pueblo! ¡Hay que avisar a todos y levantar una muralla!',
        subtitle: 'La casa abandonada',
      ),
    );
}
