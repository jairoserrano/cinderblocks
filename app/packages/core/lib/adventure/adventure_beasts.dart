part of 'adventure.dart';

/// Los jefes: dónde esperan, cómo se los reta, qué pasa al vencerlos y cómo se montan.
extension AdventureBeasts on Adventure {
  Beast beast(BossId id) => beasts[id.index];

  /// El mundo donde manda, o null si es el pueblo.
  Land? landOf(BossId id) => _homes[id.index];
  Beast bossOf(Land l) => beast(l.def.boss);
  bool _beaten(WorldId w) => beast(atlas.land(w).def.boss).friend;

  /// Cuántos falta vencer.
  int get wild => beasts.where((b) => !b.friend).length;

  // ---------------------------------------------------------------- mientras no se pelea

  void _updateBeasts(double dt, Pos p) {
    if (battle != null || scene != null || game is Ride) return;
    for (var i = 0; i < beasts.length; i++) {
      final b = beasts[i];
      if (!identical(b, riding)) _rest(b, dt, p);
      b.distance = b.body.visible ? math.sqrt(math.pow(b.body.pos.x - p.x, 2) + math.pow(b.body.pos.z - p.z, 2)) : 1e9;
    }
  }

  void _rest(Beast b, double dt, Pos p) {
    final id = b.foe.id, f = b.body, home = landOf(id), l = here;
    if (home == null) return _tizonAtHome(b);
    f.rainbow = b.friend;
    if (id == BossId.alba && b.friend) {
      // Recién salvada Stella, las dos siguen en la luna.
      if (l?.def.id == WorldId.luna && saga == SagaStep.camino) return;
      if (l == null && siege.step.index >= SiegeStep.princesa.index) {
        final at = _onGround(siege.step == SiegeStep.princesa ? AdventureSiege.perch : AdventureSaga.roost);
        return f.sit(at.x, at.y, at.z, at.yaw);
      }
    }
    final asleep = id == BossId.sisi && !b.friend, gone = id == BossId.malva && b.friend;
    if (!identical(l, home) || asleep || gone) {
      f.visible = false;
      return;
    }
    final at = home.arena, look = at.flatDistance(p.x, p.z) < 26;
    if (b.friend) {
      final s = spotBy(at, 0, 0, 4.5), y = groundAt(s.x, s.z);
      f.sit(s.x, (y < -50 ? at.y : y) + (b.foe.style == Style.asoma ? b.foe.low : 0), s.z, look ? f.yaw : at.yaw + math.pi);
      if (b.foe.style == Style.asoma) f.flap = 1;
      if (look) f.yaw += angleDelta(f.yaw, angleOf(p.x - s.x, p.z - s.z)) * (1 - math.exp(-3 * dt));
      return;
    }
    switch (id) {
      case BossId.alba when !home.saved:
        f.circle(home.def.x, home.def.y + 21, home.def.z, 15, time * 1.2);
        f.breathing = true;
      case BossId.tragamar:
        // Solo asoma el anzuelo, de paseo bajo la arena.
        final a = time * 0.5, s = spotBy(at, math.sin(a) * 5, 0, math.cos(a) * 5);
        f
          ..sit(s.x, at.y - 2.1, s.z, at.yaw + a + math.pi / 2)
          ..flap = 1;
      default:
        final throne = home.def.arena.throne != null, s = spotBy(at, 0, throne ? 1.74 : 0, throne ? 12.4 : b.foe.radius * 0.8);
        final was = f.yaw;
        f.sit(s.x, s.y + (id == BossId.malva ? 2.2 + math.sin(time * 1.1) * 0.25 : 0), s.z, at.yaw + math.pi);
        if (id == BossId.malva) f.flap = 1;
        // Te sigue con la mirada.
        if (look) f.yaw = was + angleDelta(was, angleOf(p.x - s.x, p.z - s.z)) * (1 - math.exp(-2.5 * dt));
        f.jaw = look ? math.max(0, math.sin(time * 0.7) - 0.55) * 2 : 0;
    }
  }

  /// Hechizado, da vueltas muy arriba; amigo, duerme detrás de la fuente.
  void _tizonAtHome(Beast b) {
    final f = b.body;
    if (here != null || chapter != Chapter.mundos) {
      f.visible = false;
      return;
    }
    if (!b.friend) {
      f
        ..circle(0, 46, 10, 58, time * 0.8)
        ..rainbow = false;
      return;
    }
    const d = Adventure.den;
    f
      ..sit(d.x, villageY(d.x, d.z), d.z, d.yaw)
      ..rainbow = true
      ..breathing = _giddy > 0;
  }

  /// El jefe con el que se puede hablar o al que se puede retar desde [p], o null.
  Beast? _beastAt(Pos p) {
    final l = here;
    for (var i = 0; i < beasts.length; i++) {
      final b = beasts[i];
      if (!b.body.visible || (b.body.pos.y - p.y).abs() > 6) continue;
      if (b.friend) {
        // Alba y Stella esperan juntas en la luna: allí se habla con Stella.
        if (b.distance < 4.6) return b;
      } else if (l != null && identical(landOf(b.foe.id), l)) {
        if (b.distance < 6 || l.arena.flatDistance(p.x, p.z) < 5.5) return b;
      }
    }
    return null;
  }

  void _beastPage(Beast b) {
    final f = b.foe, l = landOf(f.id);
    if (!b.friend) {
      if (!l!.saved) return _pages.add(_Page('¿Qué es eso?', f.waits, subtitle: l.def.name));
      if (f.id == BossId.malva) {
        return _pages.add(
          _Page(
            'La bruja de la cueva',
            '«¿Quién ha entrado en mi casa sin limpiarse los pies?», dice una voz desde lo alto. Aprietas el osito contra el pecho. ¿Das un paso adelante?',
            options: [('Dar un paso adelante', () => scene = StoryScene.bruja), ('Todavía no', () {})],
          ),
        );
      }
      return _pages.add(
        _Page(
          f.name,
          f.dare,
          subtitle: f.title,
          options: [
            (
              '¡A por todas!',
              () {
                rival = b;
                scene = StoryScene.jefe;
              },
            ),
            ('Todavía no', () {}),
          ],
        ),
      );
    }
    final best = records['vuelo'];
    _pages.add(
      _Page(
        f.name,
        f.chat,
        subtitle: f.id == BossId.malva ? malva.role : f.title,
        options: [
          ('¡A dar una vuelta!', () => _wish = b),
          ('¡La revancha!', () => _startDuel(b, replay: true)),
          if (f.id == BossId.tizon) (best == null ? 'Los doce aros del cielo' : 'Los doce aros (tu marca: $best)', () => _startGame(Ride(events, dragon))),
          (f.id == BossId.tizon ? 'Rascarle la barbilla' : 'Solo saludar', () => _giddy = 2.2),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- duelos

  void _updateDuel(Battle d, double dt, Player p) {
    if (!identical(here, landOf(d.foe.id))) return _stopDuel();
    d.update(dt, p);
    d.boss.rainbow = d.replay;
    if (!d.ended(dt) || scene != null) return;
    final b = beast(d.foe.id);
    _stopDuel(quiet: !d.replay);
    if (!d.replay) {
      _tame(b);
      rival = b;
      scene = switch (d.foe.id) {
        BossId.sisi => StoryScene.estrella,
        BossId.malva => StoryScene.espejo,
        _ => StoryScene.amigo,
      };
      return;
    }
    heroEmote = Emote.jump;
    events.emit(const Moment(Cue.win));
    market.earn(2);
    _news.add(_Page('¡Ganaste la revancha!', '${d.foe.name} resopla, te mira... y se echa a reír a su manera. ¡Quiere otra!', subtitle: d.foe.title));
  }

  /// [replay] = ya se ganó antes: es por jugar y no hay escena al final.
  void _startDuel(Beast b, {bool replay = false}) {
    final l = landOf(b.foe.id);
    // En el pueblo se pelea en la explanada, y Tizón duerme al otro lado de la fuente.
    if (l == null) _nudge = const Spot(0, 0.02, -13.5, 0);
    if (b.foe.id == BossId.sisi) viperSize = 1;
    duel = Battle(events, b.foe, b.body, at: l?.arena ?? Siege.arena, groundY: groundAt, shielded: shield, replay: replay);
    if (b.foe.id == BossId.malva) malva.visible = false;
    gearShown = true;
    events
      ..emit(const GearChanged())
      ..emit(const MoodChanged());
  }

  /// Altura del suelo del mundo donde se está; muy abajo si no hay.
  double groundAt(double x, double z) => here?.ground.heightAt(x, z) ?? (here == null ? villageY(x, z) : -99);

  void _stopDuel({bool quiet = false}) {
    final d = duel;
    duel = null;
    d?.boss
      ?..calm()
      ..breathing = false;
    if (!quiet) {
      _settle();
      events.emit(const MoodChanged());
    }
  }

  /// Se rompió el hechizo: desde ahora es de los nuestros.
  void _tame(Beast b) {
    if (b.friend) return;
    b
      ..friend = true
      ..body.rainbow = true;
    _view = null;
    events.emit(BeastJoined(b.foe.id, b.foe.name));
  }

  void _tellRide(Beast b) => _news.add(
    _Page(
      '¡Puedes montar en ${b.foe.id == BossId.malva ? 'la escoba de Malva' : b.foe.name}!',
      '${b.foe.saddle.power}. Háblale, o abre el menú y elige Monturas: vendrá a buscarte estés donde estés.',
    ),
  );

  // ---------------------------------------------------------------- monturas

  /// En qué se va subido, o null: una montura o Tizón en el vuelo de los aros.
  Flyer? get ridden => game is Ride ? dragon : riding?.mount;
  Saddle? get saddle => game is Ride ? Foe.of(BossId.tizon).saddle : riding?.foe.saddle;
  bool get flying => saddle?.fly ?? false;

  /// Montura elegida en una charla. Se pide una vez.
  Beast? takeWish() {
    final w = _wish;
    _wish = null;
    return w;
  }

  /// Se sube. Desde el menú, la montura viene adonde se esté. true si pudo.
  bool ride(Beast b, Player p) {
    String? no;
    if (!b.friend) no = 'Primero hay que ganarse a ${b.foe.name}';
    if (battle != null || game != null || run?.state == RunState.corriendo) no = 'Primero termina lo que estás haciendo';
    if (no != null) {
      events.emit(Notice(no));
      return false;
    }
    _leaveRun();
    riding = b;
    final m = b.mount, s = b.foe.saddle, l = here;
    m
      ..calm()
      ..rainbow = true
      ..breathing = false
      ..visible = true
      ..pitch = 0
      ..yaw = p.yaw;
    var at = Spot(p.pos.x, p.pos.y, p.pos.z, p.yaw);
    // De la cueva se sale por la boca.
    if (l != null && l.def.id == WorldId.gruta && l.arena.flatDistance(at.x, at.z) < 17) {
      final out = spotBy(l.arena, 0, 0, -19.5);
      at = Spot(out.x, groundAt(out.x, out.z), out.z, l.arena.yaw + math.pi);
      m.yaw = at.yaw;
      p.teleport(at.x, at.y + 0.02, at.z, at.yaw);
    }
    if (s.fly) {
      m
        ..flap = 1
        ..pos.set(at.x, at.y + 1.7, at.z);
      _flight = Flight(m, s.speed, high: s.high, low: b.foe.id == BossId.tragamar ? 0.9 : 1.5);
    } else {
      _flight = null;
      m
        ..flap = 0
        ..pos.set(at.x, at.y, at.z);
    }
    p.vel.set(0, 0, 0);
    events
      ..emit(const RideChanged())
      ..emit(Moment(b.foe.kind))
      ..emit(Sparkle(Spot(at.x, at.y + 1.2, at.z), 40, 5));
    return true;
  }

  /// Se baja. [solid] = hay suelo firme debajo; desde el aire se baja flotando.
  void dismount(Player p, {bool solid = true}) {
    final b = riding;
    if (b == null) return;
    if (b.foe.saddle.fly && !solid) return events.emit(const Notice('Aquí debajo no hay dónde pisar. ¡Busca tierra firme!'));
    _unseat(p);
    events
      ..emit(const Moment(Cue.poof))
      ..emit(Sparkle(Spot(p.pos.x, p.pos.y + 1, p.pos.z), 24, 4));
  }

  void _unseat(Player p) {
    final b = riding;
    if (b == null) return;
    riding = null;
    _flight = null;
    _glide = b.foe.saddle.fly;
    b.mount
      ..calm()
      ..breathing = false
      ..visible = false;
    p.vel.set(0, 0, 0);
    events.emit(const RideChanged());
  }

  /// Baja de golpe, sin decir nada: empieza una escena o un viaje.
  void unseat(Player p) => _unseat(p);

  /// Mandos del vuelo; lo llama la partida en lugar de mover al personaje. [floor] y [ahead] = altura de lo que hay debajo y delante.
  void fly(double dt, Player p, double right, double up, {double floor = 0, double ahead = 0}) {
    final m = ridden!;
    if (game case final Ride r) {
      r.update(dt, right, up);
    } else {
      _flight!.update(dt, right, up, floor: floor, ahead: ahead);
      m.breathing = riding!.foe.id == BossId.tizon || riding!.foe.id == BossId.alba;
    }
    seatOn(m, saddle!, p.pos);
    p
      ..vel.set(0, 0, 0)
      ..grounded = false
      ..yaw = m.yaw;
  }

  /// La montura de suelo va bajo quien juega, dibujado en [at]; lo sube a su lomo.
  void carry(Pos at, Player p, double dt) {
    final b = riding;
    if (b == null || b.foe.saddle.fly) return;
    final m = b.mount, s = b.foe.saddle;
    m.pos.set(at.x, at.y, at.z);
    m
      ..yaw += angleDelta(m.yaw, p.yaw) * (1 - math.exp(-10 * dt))
      ..stride = damp(m.stride, p.speed, 10, dt)
      ..raise = damp(m.raise, p.grounded ? 0 : 0.5, 10, dt)
      ..visible = true;
    seatOn(m, s, at);
    at.y += math.sin(time * 11) * 0.05 * math.min(1, m.stride / 6);
  }

  /// A lomos de alguien en el agua: Ventisca la congela; los demás se bajan.
  void _soak(Player p) {
    final b = riding;
    if (b == null || b.foe.saddle.fly || !p.swimming) return;
    events.emit(Notice('A ${b.foe.name} no le gusta nadar. ¡Al agua tú!'));
    _unseat(p);
  }
}
