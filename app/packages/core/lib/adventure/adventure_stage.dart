part of 'adventure.dart';

/// Lo que hacen los personajes en cada escena.
extension AdventureStage on Adventure {
  /// Sitio alrededor del que se rueda una escena.
  Spot anchorOf(StoryScene s) => switch (s) {
    StoryScene.encanto => atlas.land(WorldId.selva).mark!,
    StoryScene.regreso || StoryScene.fuga => siege.shelter,
    StoryScene.nana || StoryScene.estrella || StoryScene.cambio => ring,
    StoryScene.jefe || StoryScene.amigo => landOf(rival!.foe.id)!.arena,
    StoryScene.bruja || StoryScene.espejo => cave,
    _ => const Spot(0, 0, 0),
  };

  List<IntroShot> shots(StoryScene s) => shotsOf(s, anchorOf(s), swapped: swapped, foe: rival?.foe);

  /// Empieza la toma [i]: lo que ocurre de golpe en ella.
  void showShot(StoryScene s, int i) {
    filming = true;
    void sound(Cue c) => events.emit(Moment(c));
    switch (s) {
      case StoryScene.ataque:
        if (i < 2) sound(Cue.roar);
        if (i == shots(s).length - 1) reveal();
      case StoryScene.encanto:
        final at = anchorOf(s);
        if (i == 1) _bless();
        heroEmote = i == 0 ? Emote.wave : (i == 1 ? Emote.spin : Emote.jump);
        sound(i == 0 ? Cue.splash : Cue.magic);
        events.emit(Sparkle(Spot(at.x, at.y + 1.6, at.z), 40, 4.5));
      case StoryScene.jefe:
        final f = rival!.foe;
        sound(i == 0 ? Cue.rumble : f.kind);
        if (i == 0) {
          gearShown = true;
          events.emit(const GearChanged());
        } else {
          events.emit(Sparkle(spotBy(anchorOf(s), 0, 1, 8), 40, 6));
        }
      case StoryScene.amigo:
        sound(i == 0 ? Cue.magic : Cue.win);
        events.emit(Sparkle(spotBy(anchorOf(s), 0, 2, 4.4), 60, 6));
        heroEmote = i == 0 ? Emote.wave : Emote.jump;
      case StoryScene.regreso:
        if (i == 0) {
          siege.toll(dragon, shielded: shield);
          gearShown = true;
          _view = null;
          events.emit(const GearChanged());
          sound(Cue.bell);
        }
        if (i == 1) {
          siege.dome = 0;
          sound(Cue.magic);
        }
        if (i == 2) sound(Cue.roar);
      case StoryScene.fuga:
        siege.pixel.mode = NpcMode.guiado;
        sound(i == 0 ? Cue.door : Cue.roar);
      case StoryScene.alba:
        sound(const [Cue.roar, Cue.magic, Cue.cry, Cue.quest][i]);
        if (i == 0) {
          siege.win();
          _tame(beast(BossId.tizon));
          _view = null;
        }
        if (i == 1) {
          heroEmote = Emote.dance;
          events.emit(const Sparkle(Spot(0, 4, -3), 70, 7));
        }
        if (i == 3) {
          stella.emote = Emote.wave;
          heroEmote = Emote.jump;
        }
      case StoryScene.rapto:
        sound(const [Cue.cackle, Cue.curse, Cue.cackle, Cue.spark][i]);
        if (i == 0) _hush = true;
        if (i == 3) heroEmote = Emote.wave;
      case StoryScene.nana:
        sound(i == 0 ? Cue.piano : Cue.hiss);
        if (i == 0) heroEmote = Emote.dance;
        if (i == 1) events.emit(Sparkle(Spot(ring.x + 10, ring.y + 3, ring.z), 40, 6));
      case StoryScene.estrella:
        sound(const [Cue.magic, Cue.cry, Cue.curse, Cue.cackle][i]);
        if (i == 0) events.emit(Sparkle(spotBy(ring, 0, 3, 6), 60, 6));
        if (i == 1) {
          stella.emote = Emote.wave;
          heroEmote = Emote.jump;
        }
      case StoryScene.cambio:
        sound(const [Cue.curse, Cue.slash, Cue.cackle][i]);
        if (i == 0) heroEmote = Emote.jump;
        if (i == 1) {
          _swapRoles(true);
          heroEmote = Emote.jump;
          events.emit(Sparkle(spotBy(ring, 0.8, 1.4, -2), 50, 5));
        }
      case StoryScene.bruja:
        sound(const [Cue.cackle, Cue.talk, Cue.cackle][i]);
        if (i == 0) {
          gearShown = true;
          events.emit(const GearChanged());
        }
        if (i == 1) heroEmote = Emote.wave;
        if (i == 2) events.emit(Sparkle(spotBy(cave, 0, 2.4, 8.6), 70, 8));
      case StoryScene.espejo:
        sound(const [Cue.clang, Cue.magic, Cue.talk, Cue.win][i]);
        if (i < 2) events.emit(Sparkle(spotBy(cave, 0, 2, 4.8), 60, 6));
        if (i == 2) malva.emote = Emote.wave;
        if (i == 3) {
          heroEmote = Emote.jump;
          partner.emote = Emote.jump;
          malva.emote = Emote.jump;
        }
      case StoryScene.fin:
        sound(const [Cue.quest, Cue.roar, Cue.magic, Cue.win][i]);
        if (i == 0) {
          saga = SagaStep.libre;
          _after = 100;
          _view = null;
          _settle();
        }
        heroEmote = const [Emote.jump, Emote.dance, Emote.wave, Emote.dance][i];
        partner.emote = const [Emote.jump, Emote.dance, Emote.wave, Emote.jump][i];
    }
  }

  /// La partida lo llama al terminar (o saltarse) una escena.
  void endScene(StoryScene s) {
    filming = false;
    acting = null;
    for (final b in beasts) {
      b.body.calm();
      if (s != StoryScene.jefe && s != StoryScene.nana && s != StoryScene.bruja) b.body.visible = false;
    }
    _view = null;
    switch (s) {
      case StoryScene.ataque:
        reveal();
        ash = 0.85;
      case StoryScene.encanto:
        _bless();
        _afterCharm();
      case StoryScene.regreso:
        if (siege.battle == null) siege.toll(dragon, shielded: shield);
        siege
          ..dome = 1
          ..gate = 0;
      case StoryScene.jefe:
        _startDuel(rival!);
      case StoryScene.amigo:
        _tellRide(rival!);
        _settle();
        events.emit(const MoodChanged());
      case StoryScene.fuga:
        siege.battle?.beginEscort();
      case StoryScene.alba:
        if (siege.step == SiegeStep.batalla) siege.win();
        siege.dome = 1;
        _tame(beast(BossId.tizon));
        _tame(beast(BossId.alba));
        _settle();
        _news.add(_Page('¡El pueblo está a salvo!', 'Todos salieron del refugio cantando. En la plaza, junto al ave de fuego, alguien quiere conocerte.'));
        _tellRide(beast(BossId.tizon));
      case StoryScene.rapto:
        siege.step = SiegeStep.rescate;
        eyes = 0;
        _settle();
        _news
          ..add(_says('ambar', 'Esa risa... La conozco de un cuento que nunca cuento. El de una bruja que vive en una cueva, y la cueva tiene cara.'))
          ..add(_says('lia', 'Esa pluma tiembla cuando la acercas a los portales. ¡Está buscando a Stella! ¡Y mira! ¡Uno de plata acaba de despertar!'));
        saga = SagaStep.luna;
        _settle();
      case StoryScene.nana:
        _startDuel(beast(BossId.sisi));
      case StoryScene.estrella:
        saga = SagaStep.camino;
        _tame(beast(BossId.sisi));
        _settle();
        _choice();
        events.emit(const MoodChanged());
      case StoryScene.cambio:
        _swapRoles(true);
        _settle();
        _news
          ..add(
            _Page(
              'Ahora eres Stella',
              'La espada pesa menos de lo que parecía. Alba agacha la cabeza a tu lado: ella también quiere arreglar esto. ¡Nadie se queda atrás!',
            ),
          )
          ..add(
            _Page(
              'La pluma de Alba',
              'La bruja vive en una cueva con cara, detrás del último portal. Pero antes hace falta algo que le devuelva sus hechizos: el Espejo de Hielo de Cumbre Cristal. ¡El portal blanco del pueblo ya despierta!',
            ),
          );
      case StoryScene.bruja:
        _startDuel(beast(BossId.malva));
      case StoryScene.espejo:
        scene = StoryScene.fin;
      case StoryScene.fin:
        saga = SagaStep.libre;
        _after = 100;
        here = null;
        _safe = null;
        _settle();
        _news
          ..add(
            _Page(
              'Fin... del principio',
              'Los colores están a salvo. Ahora el mundo es para jugar: monta en quien quieras, atrapa estrellas con ${partner.name} o pide la revancha a los siete jefes. Todos dicen que esta vez ganan ellos.',
            ),
          )
          ..add(
            _Page(
              'Un secreto',
              'Dicen que esta historia tiene dos finales. Si hablas con ${partner.name}, podrás cambiar de papeles... o contarla otra vez y elegir distinto.',
            ),
          );
        _tellRide(beast(BossId.malva));
        events.emit(const MoodChanged());
    }
  }

  /// Coloca a los personajes en el instante [t] (0..1) de una toma.
  void perform(StoryScene s, int shot, double t) {
    acting = s;
    actingShot = shot;
    beat = t;
    dragon.rainbow = false;
    void mood(double gray) {
      ash = gray * 0.85;
      festive = 1 - gray;
    }

    switch (s) {
      case StoryScene.encanto:
        break;
      case StoryScene.ataque:
        switch (shot) {
          case 0:
            dragon
              ..fly(const Spot(46, 26, 74), const Spot(-14, 15, 26), t)
              ..breathing = false;
            mood(0);
          case 1:
            dragon
              ..fly(const Spot(5, 8.5, 11), const Spot(-3, 7.2, 7), t)
              // De tres cuartos: el humo no le tapa la cara.
              ..yaw = 2.7
              ..pitch = 0.22
              ..breathing = t > 0.18;
            mood(t * 0.7);
          case 2:
            dragon
              ..circle(0, 13, 6, 13, 4 + t * 5)
              ..breathing = t < 0.8;
            mood(0.7 + t * 0.3);
          default:
            dragon
              ..fly(const Spot(-78, 15, 4), const Spot(-210, 38, 62), t)
              ..breathing = false;
            mood(1);
        }
      case StoryScene.jefe:
        _enter(shot, t);
      case StoryScene.amigo:
        _wake(rival!, anchorOf(s), shot, t);
      case StoryScene.regreso:
        dragon.visible = shot == 2;
        if (shot == 2) dragon.fly(const Spot(34, 36, 120), const Spot(1, 9.5, 21), t);
        siege.gate = shot == 0 ? 1 - math.min(1, t * 1.6) : 0;
      case StoryScene.fuga:
        final a = siege.door, n = siege.pixel;
        dragon
          ..fly(const Spot(-12, 13, -12), const Spot(-5, 8, -6), shot == 0 ? 0 : t)
          ..yaw = angleOf(Siege.toy.x - dragon.pos.x, Siege.toy.z - dragon.pos.z)
          ..visible = shot == 1;
        siege.gate = 1;
        if (shot == 0) {
          final k = t * 0.62, x = lerp(a.x, Siege.toy.x, k), z = lerp(a.z, Siege.toy.z, k);
          n
            ..speed = 7
            ..yaw = angleOf(Siege.toy.x - a.x, Siege.toy.z - a.z)
            ..pos.set(x, villageY(x, z), z);
        } else {
          n
            ..speed = 0
            ..yaw = 0.75
            ..pos.set(Siege.toy.x, villageY(Siege.toy.x, Siege.toy.z), Siege.toy.z);
        }
      case StoryScene.alba:
        _dawn(shot, t);
      case StoryScene.rapto:
        _snatch(shot, t);
      case StoryScene.nana:
        viperSize = 1;
        final k = t * t * (3 - 2 * t);
        _loom(viper, ring, shot == 0 ? -16 + k * 4 : -12 + math.min(1, k * 1.6) * 17, 11);
        viper.jaw = shot == 1 && t > 0.5 ? 1 : 0;
      case StoryScene.estrella:
        _free(shot, t);
      case StoryScene.cambio:
        _trade(shot, t);
      case StoryScene.bruja:
        _confront(shot, t);
      case StoryScene.espejo:
        _undo(shot, t);
      case StoryScene.fin:
        _party(shot, t);
    }
  }

  /// Entra quien manda: cada cual a su manera.
  void _enter(int shot, double t) {
    final b = rival!, at = landOf(b.foe.id)!.arena, f = b.body, k = math.min(1.0, t * 1.5), up = k * k * (3 - 2 * k), y = b.foe.height;
    f
      ..calm()
      ..rainbow = false
      ..flap = b.foe.style == Style.pisa ? 0 : 1
      ..breathing = b.foe.style == Style.vuela && shot == 1;
    if (shot == 1) {
      _loom(f, at, math.min(y, 3.4) + (b.foe.style == Style.pisa ? 0 : 0.4), 8);
      f
        ..jaw = t > 0.15 && t < 0.8 ? 1 : 0.2
        ..raise = t > 0.15 && t < 0.8 ? 1 : 0;
      return;
    }
    switch (b.foe.style) {
      case Style.pisa:
        // Salta desde lo alto y cae en la arena.
        final u = math.min(1.0, math.max(0, t - 0.35) / 0.4), from = b.foe.id == BossId.mandrok ? 12.4 : 14.0, high = b.foe.id == BossId.mandrok ? 1.74 : 0.0;
        _loom(f, at, lerp(high, 0, u) + math.sin(u * math.pi) * 3.4, lerp(from, 8, u));
        f.raise = u > 0 && u < 1 ? 1 : 0;
      case Style.asoma:
        _loom(f, at, lerp(-2.1, 3.4, up * up), 8);
      case Style.vuela:
        _loom(f, at, lerp(16, 3.8, up), lerp(16, 8, up));
    }
  }

  /// Se le va el humo verde y se levanta siendo de los nuestros.
  void _wake(Beast b, Spot at, int shot, double t) {
    final f = b.body;
    f.calm();
    _loom(f, at, b.foe.style == Style.asoma ? b.foe.low : 0, 4.4);
    f
      ..flap = b.foe.style == Style.asoma ? 1 : 0
      ..pitch = 0
      ..tired = shot == 0 ? 1 - t * t : 0
      ..jaw = shot == 1 && t > 0.2 && t < 0.6 ? 0.7 : 0
      ..raise = shot == 1 && t > 0.2 && t < 0.6 ? 0.8 : 0
      ..breathing = false
      ..rainbow = shot == 1 || t > 0.45;
  }

  /// Tizón despierta. Llegan Alba y Stella.
  void _dawn(int shot, double t) {
    const perch = AdventureSiege.perch, court = AdventureSiege.court, d = Adventure.den;
    dragon.calm();
    switch (shot) {
      case 0:
        dragon
          ..fly(const Spot(0, 7.4, 6), const Spot(0, 6.4, 5), t)
          ..yaw = math.pi
          ..pitch = -0.35 * t
          ..breathing = false
          ..rainbow = false;
        phoenix.visible = false;
      case 1:
        dragon
          ..fly(const Spot(0, 4.4, 1), const Spot(-1, 8, 5), t)
          ..yaw = math.pi - 0.3
          ..pitch = -0.2
          ..rainbow = true
          ..breathing = t > 0.2;
        phoenix.visible = false;
      case 2:
        dragon.sit(d.x, villageY(d.x, d.z), d.z, d.yaw);
        phoenix.fly(const Spot(40, 34, 50), const Spot(6, 4.6, -2), t);
      default:
        dragon.sit(d.x, villageY(d.x, d.z), d.z, d.yaw);
        phoenix.sit(perch.x, villageY(perch.x, perch.z), perch.z, perch.yaw);
    }
    phoenix
      ..breathing = shot == 2
      ..rainbow = true;
    dragon.rainbow = shot > 0;
    stella.visible = phoenix.visible;
    if (shot < 3) {
      _ride();
    } else {
      stella
        ..posture = Posture.none
        ..stand(Spot(court.x, villageY(court.x, court.z), court.z, court.yaw));
    }
    ash = damp(ash, 0.35, 0.8, 0.016);
    festive = shot == 3 ? t : 0;
  }

  /// La bruja se lleva a Stella en unos aros de humo.
  void _snatch(int shot, double t) {
    const perch = AdventureSiege.perch, court = AdventureSiege.court, d = Adventure.den;
    dragon
      ..sit(d.x, villageY(d.x, d.z), d.z, d.yaw)
      ..rainbow = true;
    phoenix
      ..sit(perch.x, villageY(perch.x, perch.z), perch.z, perch.yaw)
      ..rainbow = true;
    eyes = shot == 0 ? math.min(1, t * 1.8) : (shot == 1 ? 1 - math.min(1, t * 2) : 0);
    ash = shot == 3 ? 0.45 : 0.7;
    festive = 0;
    final k = t * t * (3 - 2 * t);
    witch
      ..calm()
      ..rainbow = false
      ..flap = 1
      ..visible = shot == 1 || shot == 2;
    if (shot == 1) {
      witch
        ..fly(const Spot(0.6, 13, 14), const Spot(0.4, 3.2, -3.4), math.min(1, t * 1.5))
        ..yaw = math.pi
        ..pitch = 0
        ..raise = t > 0.7 ? 1 : 0
        ..jaw = t > 0.6 ? 1 : 0;
    } else if (shot == 2) {
      witch.fly(const Spot(4, 7, 2), const Spot(84, 58, 146), t);
    }
    stella
      ..visible = shot < 3
      ..posture = Posture.none;
    if (shot == 2) {
      stella
        ..yaw = 0.6 + t * 2
        ..pos.set(lerp(court.x, 70, k), lerp(1.4, 50, k), lerp(court.z, 122, k));
    }
    feather = shot < 3 ? 0 : math.max(0.001, t);
  }

  /// Alguien enorme, de frente a quien juega, en un sitio de [at].
  void _loom(Flyer f, Spot at, double up, double ahead) {
    final p = spotBy(at, 0, up, ahead);
    f
      ..visible = true
      ..pitch = 0.1
      ..yaw = at.yaw + (ahead > 0 ? math.pi : 0)
      ..pos.set(p.x, p.y, p.z);
  }

  /// Sisi despierta, Alba trae a Stella y aparece la bruja.
  void _free(int shot, double t) {
    final land = spotBy(ring, 0, 0, 4.2), y = groundAt(land.x, land.z), floor = Spot(land.x, y < -50 ? ring.y : y, land.z);
    phoenix
      ..rainbow = true
      ..visible = shot > 0;
    witch.visible = false;
    viperSize = shot == 0 ? lerp(1, Adventure.cosy, math.min(1, t * 1.3)) : Adventure.cosy;
    _loom(viper, ring, lerp(3, 1.5, math.min(1, t * 1.6)), shot == 0 ? 7 : 7.5);
    viper
      ..rainbow = shot > 0 || t > 0.4
      ..tired = shot == 0 ? 1 - t : 0;
    if (shot > 0) viper.pos.y = ring.y + 1.5;
    if (shot == 1) {
      phoenix
        ..fly(spotBy(ring, 0.5, 8.4, -13), Spot(floor.x, floor.y + 1.1, floor.z), t)
        ..breathing = true;
      return _ride();
    }
    if (shot == 0) return;
    _byTheRing();
    viper.visible = false;
    final k = shot == 2 ? t * t * (3 - 2 * t) : 1.0;
    _loom(witch, ring, -6 + k * 9.2, 8.4);
    witch
      ..flap = 1
      ..rainbow = false
      ..raise = shot == 3 && t > 0.45 ? 1 : 0
      ..jaw = shot == 3 && t < 0.6 ? 0.5 + 0.5 * math.sin(t * 40) : 0;
  }

  /// El rayo, los aros y la espada al vuelo.
  void _trade(int shot, double t) {
    final at = heroSpot(StoryScene.cambio)!;
    _byTheRing();
    viper.visible = false;
    witch
      ..calm()
      ..flap = 1
      ..rainbow = false;
    if (shot == 0) {
      final s = spotBy(ring, -1, 0, -4.4);
      stella
        ..visible = true
        ..posture = Posture.none
        ..stand(Spot(s.x, ring.y, s.z, at.yaw));
      twin.visible = false;
      _loom(witch, ring, 3.2, 8);
      witch.raise = 1;
      return;
    }
    // A partir de aquí quien está en el suelo es Stella: la pinta la partida.
    stella.visible = false;
    final up = shot == 1 ? 1.4 + t * t * 3.4 : 5 + t * 9, p = spotBy(ring, 1.4, up, shot == 1 ? -1.4 + t * 1.2 : 0.4 + t * 13);
    twin
      ..visible = true
      ..posture = Posture.none
      ..yaw = at.yaw + math.pi + t * 1.5
      ..pos.set(p.x, p.y, p.z);
    if (shot == 1) return _loom(witch, ring, 3.4, 8);
    witch.fly(spotBy(ring, 1, 4, 8), spotBy(ring, 6, 20, 46), t);
  }

  /// La bruja ve sus juguetes, duda... y se enfada.
  void _confront(int shot, double t) {
    final k = t * t * (3 - 2 * t);
    _loom(witch, cave, shot == 0 ? lerp(-1.4, 1.8, k) : (shot == 1 ? 1.6 : lerp(1.6, 3.8, math.min(1, k * 1.8))), 8);
    witch
      ..calm()
      ..flap = 1
      ..rainbow = false
      ..jaw = shot == 1 ? 0.1 : (t > 0.4 ? 0.6 + 0.4 * math.sin(t * 34) : 0)
      ..raise = shot == 2 ? math.min(1, t * 3) : 0
      ..tired = shot == 1 ? math.min(0.7, t * 1.4) : 0
      ..breathing = shot == 2 && t > 0.3;
  }

  /// Se ve en el espejo, y debajo de la bruja aparece Malva.
  void _undo(int shot, double t) {
    final spot = spotBy(cave, 0, 0, 4.4), little = Spot(spot.x, cave.y, spot.z, cave.yaw + math.pi);
    final old = shot == 0 || shot == 1 && t < 0.62;
    _loom(witch, cave, shot == 0 ? 1.4 : lerp(1.2, 0.2, math.min(1, t * 1.7)), 4.6);
    witch
      ..calm()
      ..flap = 1
      ..visible = old
      ..rainbow = false
      ..tired = shot == 0 ? 0.4 * t : 1
      ..jaw = 0;
    malva.visible = !old;
    if (!old) malva.stand(little);
    if (shot < 3) {
      if (!swapped) return;
      final b = _bubble;
      return twin.pos.set(b.x, b.y, b.z);
    }
    // El encuentro, junto a quien juega.
    final to = spotBy(cave, -1.7, 0, -3.3);
    if (swapped) {
      final k = math.min(1.0, t * 1.8), b = _bubble;
      twin
        ..visible = true
        ..yaw = cave.yaw + math.pi / 2
        ..pos.set(lerp(b.x, to.x, k), lerp(b.y, cave.y, k * k), lerp(b.z, to.z, k));
      return;
    }
    final k = math.min(1.0, t * 2.2), from = spotBy(cave, -2.4, 0, -10);
    stella
      ..visible = true
      ..posture = Posture.none
      ..yaw = k < 1 ? cave.yaw : cave.yaw + math.pi / 2
      ..pos.set(lerp(from.x, to.x, k), cave.y, lerp(from.z, to.z, k));
  }

  /// El pueblo entero de fiesta.
  void _party(int shot, double t) {
    ash = 0;
    festive = 1;
    dragon.rainbow = phoenix.rainbow = true;
    if (shot == 3) {
      dragon
        ..sit(Adventure.den.x, villageY(Adventure.den.x, Adventure.den.z), Adventure.den.z, Adventure.den.yaw)
        ..breathing = t > 0.3;
    } else {
      dragon
        ..circle(0, 13, shot == 1 ? 13 : 6, 13, 2 + (shot + t) * 4)
        ..breathing = true;
    }
    if (shot == 2) {
      const r = AdventureSaga.roost;
      phoenix.sit(r.x, villageY(r.x, r.z), r.z, r.yaw);
    } else {
      phoenix
        ..circle(0, 18, 4, 17, 9 - (shot + t) * 4)
        ..breathing = true;
      // Va al revés que Tizón: mira hacia donde vuela.
      phoenix.yaw += math.pi;
    }
  }

  /// Stella va sentada sobre Alba.
  void _ride() {
    final s = math.sin(phoenix.yaw), c = math.cos(phoenix.yaw);
    stella
      ..posture = Posture.sit
      ..yaw = phoenix.yaw
      ..pos.set(phoenix.pos.x - s * 0.35, phoenix.pos.y + 0.35, phoenix.pos.z - c * 0.35);
  }
}
