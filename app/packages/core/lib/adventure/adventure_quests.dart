part of 'adventure.dart';

/// Una misión: lo que se lee, en qué mundo se hace (null = el pueblo) y hacia dónde apunta la flecha estando allí.
class _Goal {
  const _Goal(this.view, this.world, this.target);
  final QuestView view;
  final WorldId? world;
  final Spot? Function(Pos p) target;
}

typedef _Plan = ({_Goal? now, List<QuestView> all});

/// Las misiones de la aventura salen de cómo está la partida: no se guardan, se calculan.
extension AdventureQuests on Adventure {
  QuestView? get quest => _plan.now?.view;

  /// Todas, la más nueva primero. Cambia de identidad solo cuando cambia algo.
  List<QuestView> get quests => _plan.all;

  /// A dónde apunta la flecha; null = donde diga la historia.
  Spot? waypoint(Pos p) {
    final g = _plan.now;
    if (g == null) return null;
    if (g.world == here?.def.id) return g.target(p);
    return here?.portal ?? atlas.gate(g.world!).def.at;
  }

  _Plan get _plan {
    if (_view case final v?) return v;
    final goals = <_Goal>[];
    void add(String id, String title, String hint, WorldId? world, Spot? Function(Pos p) target, {int? value, int? goal, bool done = false}) => goals.add(
      _Goal(
        QuestView(id: id, title: title, hint: done ? '¡Completada!' : hint, value: done ? null : value, goal: done ? null : goal, done: done),
        world,
        target,
      ),
    );

    if (chapter != Chapter.calma) {
      const plaza = Adventure.plaza;
      add(
        'celebra',
        'La fiesta de las estrellas',
        'Ve a la plaza: ¡todo el pueblo está celebrando!',
        null,
        (p) => plaza.flatDistance(p.x, p.z) < 12 ? null : plaza,
        done: chapter != Chapter.fiesta,
      );
    }
    if (chapter == Chapter.mundos) {
      final momo = cat(KittenId.momo);
      add('momo', 'Un ovillo tembloroso', 'Alguien se esconde en la plaza del pueblo. Acércate despacio.', null, (_) => _spotOf(momo.pos), done: momo.friend);
      // Con el pueblo en alerta, lo primero es el pueblo.
      final alarm = siege.step.index < SiegeStep.rescate.index;
      if (alarm) _siegeGoals(add);
      for (final l in atlas.lands) {
        if (openLand(l)) _mainGoals(l, add);
      }
      if (!alarm) _siegeGoals(add);
      for (final c in cats) {
        final l = atlas.lands.where((l) => l.def.id == c.kitten.world).firstOrNull;
        if (l != null && l.visited) _kittenGoal(c, l, add);
      }
    }
    // Dentro de un mundo manda lo de ese mundo, salvo que haya una maldición que romper.
    final open = goals.where((g) => !g.view.done), near = here == null ? null : open.where((g) => g.world == here!.def.id).firstOrNull;
    return _view = (now: (cursed ? null : near) ?? open.firstOrNull, all: [for (final g in goals.reversed) g.view]);
  }

  void _siegeGoals(void Function(String, String, String, WorldId?, Spot? Function(Pos), {int? value, int? goal, bool done}) add) {
    final s = siege, step = s.step;
    if (step == SiegeStep.paz) return;
    Spot? nearest(Pos p, Iterable<Spot> all) =>
        all.fold<Spot?>(null, (best, a) => best == null || a.flatDistance(p.x, p.z) < best.flatDistance(p.x, p.z) ? a : best);
    add(
      'muralla',
      'La Muralla Arcoíris',
      'Levanta los siete tramos alrededor de la plaza. Hay piedras marcando cada sitio.',
      null,
      (p) => nearest(p, [
        for (final w in s.walls)
          if (!w.done) w.ahead(3.2),
      ]),
      value: s.built,
      goal: s.walls.length,
      done: step != SiegeStep.muralla,
    );
    if (step.index < SiegeStep.refugio.index) return;
    add(
      'refugio',
      'Todos al refugio',
      'Avisa a tus vecinos. Faltan: ${[for (final n in s.outside) n.npc.name].join(', ')}.',
      null,
      (p) => nearest(p, [for (final n in s.outside) _spotOf(n.pos)]),
      value: s.people.length - s.outside.length,
      goal: s.people.length,
      done: step != SiegeStep.refugio,
    );
    if (step.index < SiegeStep.campana.index) return;
    final b = s.battle, escort = b?.round == Round.escolta;
    add(
      'batalla',
      escort ? '¡Protege a Pixel!' : '¡Defiende el pueblo!',
      step == SiegeStep.campana
          ? 'Toca la campana del refugio cuando quieras empezar.'
          : (escort ? 'Quédate cerca y llévalo de vuelta al refugio.' : 'Cuando una bola de ceniza se acerque, ¡devuélvela con la espada!'),
      null,
      (p) => b == null ? s.bell : (escort ? (b.led ? s.door : _spotOf(b.ward!.pos)) : (p.x * p.x + p.z * p.z > 900 ? Adventure.plaza : null)),
      done: step.index > SiegeStep.batalla.index,
    );
    if (step.index < SiegeStep.princesa.index) return;
    add(
      'princesa',
      'Una princesa en la plaza',
      'Stella y Alba te esperan junto a la fuente.',
      null,
      (_) => _spotOf(stella.pos),
      done: step == SiegeStep.rescate,
    );
    if (step != SiegeStep.rescate) return;
    final luna = atlas.land(WorldId.luna), gruta = atlas.land(WorldId.gruta);
    add(
      'rescate',
      'Rescata a la princesa Stella',
      luna.saved ? 'Ve al corro de piedras, junto al observatorio, y canta la nana.' : 'La pluma de Alba tira hacia el portal de plata.',
      WorldId.luna,
      (_) => ring,
      done: saga != SagaStep.luna,
    );
    if (saga.index < SagaStep.camino.index) return;
    add(
      'bruja',
      swapped ? 'Salva a ${twin.name}' : 'La bruja de la cueva',
      gruta.saved
          ? 'Entra en la cueva y devuélvele a la bruja sus juguetes. Con cuidado.'
          : 'Consigue el Espejo de Hielo, gánate a Ventisca y encuentra los juguetes de la cueva.',
      _beaten(WorldId.cumbre) ? WorldId.gruta : WorldId.cumbre,
      (_) => cave,
      done: free,
    );
  }

  static Spot _spotOf(Pos p) => Spot(p.x, p.y, p.z);

  void _mainGoals(Land l, void Function(String, String, String, WorldId?, Spot? Function(Pos), {int? value, int? goal, bool done}) add) {
    final id = l.def.id, loot = l.def.loot;
    if (id == WorldId.selva && armor) {
      add(
        'malva',
        'La casa de la seta',
        l.visited
            ? 'Entre los árboles hay una casa abandonada con un caldero. Busca allí cómo romper la maldición.'
            : 'La armadura la firmó una tal Malva, que vivía en una casa con forma de seta, en Selva Gigante. ${l.def.route}',
        id,
        (_) => l.mark,
        done: _met || blessed,
      );
    }
    add(
      id.name,
      loot?.quest ?? 'Salva ${l.def.name}',
      !l.visited
          ? l.def.route
          : 'Cada reto guarda un pedazo. Te faltan: ${[for (final r in l.runs)
              if (!r.won) r.def.name].join(', ')}.',
      id,
      (p) => _nextRun(l, p),
      value: l.wins,
      goal: l.runs.length,
      done: l.saved,
    );
    if (id == WorldId.volcan && l.saved) {
      add('cueva', 'La cueva que susurra', 'Algo brilla dentro de la cueva de ${l.def.name}. Y dice tu nombre muy bajito.', id, (_) => l.mark, done: armor);
    }
    if (id == WorldId.selva && l.saved && armor) {
      add('encanto', 'El encantamiento', '¡Ya tienes los tres ingredientes! Échalos en el caldero de la casa abandonada.', id, (_) => l.mark, done: blessed);
    }
    final boss = bossOf(l);
    // Sisi y Malva tienen su propia misión.
    if (l.saved && id != WorldId.luna && id != WorldId.gruta) {
      add(
        'jefe-${id.name}',
        'Reta a ${boss.foe.name}',
        '${boss.foe.title} te espera en su arena. Devuélvele las bolas y golpea cuando se canse.',
        id,
        (_) => l.arena,
        done: boss.friend,
      );
    }
  }

  /// El siguiente escalón, el reto recién elegido o la puerta más cercana de un reto sin superar.
  Spot? _nextRun(Land l, Pos p) {
    final r = run;
    if (r != null) return r.state == RunState.terminado ? null : r.spot(math.min(r.last + 1, r.steps.length - 1));
    if (_chosen case final c? when l.runs.contains(c)) return c.spot(0);
    Spot? best;
    for (var i = 0; i < l.runs.length; i++) {
      if (l.runs[i].won) continue;
      final g = l.gates[i];
      if (best == null || g.flatDistance(p.x, p.z) < best.flatDistance(p.x, p.z)) best = g;
    }
    return best;
  }

  void _kittenGoal(KittenState c, Land l, void Function(String, String, String, WorldId?, Spot? Function(Pos), {int? value, int? goal, bool done}) add) {
    final name = c.kitten.name, sparks = c.kitten.wish == Wish.chispas;
    add(
      c.kitten.id.name,
      'Encuentra a $name',
      sparks
          ? (l.taken >= sparksWanted ? '¡Ya tienes las chispas! Llévaselas a $name.' : 'A $name le encantan las chispas de ${l.def.name}. Junta $sparksWanted.')
          : '$name juega al escondite en ${l.def.name}. ${c.kitten.female ? 'Encuéntrala' : 'Encuéntralo'} tres veces.',
      l.def.id,
      (p) => sparks && l.taken < sparksWanted ? _nearestSpark(l, p) : _spotOf(c.pos),
      value: sparks ? math.min(l.taken, sparksWanted) : c.found,
      goal: sparks ? sparksWanted : 3,
      done: c.friend,
    );
  }

  Spot? _nearestSpark(Land l, Pos p) {
    Spot? best;
    for (final s in l.sparks) {
      if (s.taken || s.needs != null) continue;
      final at = Spot(s.x, s.y, s.z);
      if (best == null || at.flatDistance(p.x, p.z) < best.flatDistance(p.x, p.z)) best = at;
    }
    return best;
  }
}
