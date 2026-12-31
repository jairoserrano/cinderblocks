part of 'adventure.dart';

/// Lo que hacen los personajes en cada escena.
extension AdventureStage on Adventure {
  /// Sitio alrededor del que se rueda una escena.
  Spot anchorOf(StoryScene s) => switch (s) {
    StoryScene.encanto => atlas.land(WorldId.selva).mark!,
    StoryScene.regreso || StoryScene.fuga => siege.shelter,
    StoryScene.nana || StoryScene.estrella || StoryScene.cambio => ring,
    StoryScene.tesoros || StoryScene.espejo => nest,
    _ => const Spot(0, 0, 0),
  };

  List<IntroShot> shots(StoryScene s) => shotsOf(s, anchorOf(s), swapped: swapped);

  /// Empieza la toma [i]: lo que ocurre de golpe en ella.
  void showShot(StoryScene s, int i) {
    filming = true;
    void sound(Cue c) => events.emit(Moment(c));
    switch (s) {
      case StoryScene.ataque:
        if (i < 2) sound(Cue.roar);
        if (i == shots(s).length - 1) reveal();
      case StoryScene.encanto:
        final at = malva.pos;
        if (i == 1) _bless();
        malva.emote = i == 0 ? Emote.dance : Emote.wave;
        heroEmote = i == 0 ? null : (i == 1 ? Emote.spin : Emote.jump);
        sound(i == 0 ? Cue.splash : Cue.magic);
        events.emit(Sparkle(Spot(at.x, at.y + 1.6, at.z), 40, 4.5));
      case StoryScene.regreso:
        if (i == 0) {
          siege.toll(dragon);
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
        sound(const [Cue.roar, Cue.cry, Cue.roar, Cue.magic][i]);
        if (i == 0) {
          siege.win();
          _view = null;
        }
        if (i == 3) {
          stella.emote = Emote.wave;
          heroEmote = Emote.jump;
        }
      case StoryScene.rapto:
        sound(const [Cue.curse, Cue.cry, Cue.roar, Cue.spark][i]);
        if (i == 0) _hush = true;
        if (i == 3) heroEmote = Emote.wave;
      case StoryScene.nana:
        sound(i == 0 ? Cue.piano : Cue.cry);
        if (i == 0) heroEmote = Emote.dance;
        if (i == 1) events.emit(Sparkle(Spot(ring.x + 10, ring.y + 6, ring.z), 40, 6));
      case StoryScene.estrella:
        sound(const [Cue.magic, Cue.cry, Cue.curse, Cue.hiss][i]);
        if (i == 0) events.emit(Sparkle(spotBy(ring, 0, 3, 5), 60, 6));
        if (i == 1) {
          stella.emote = Emote.wave;
          heroEmote = Emote.jump;
        }
      case StoryScene.cambio:
        sound(const [Cue.hiss, Cue.slash, Cue.portal][i]);
        if (i == 0) heroEmote = Emote.jump;
        if (i == 1) {
          _swapRoles(true);
          heroEmote = Emote.jump;
          events.emit(Sparkle(spotBy(ring, 0.8, 1.4, -2), 50, 5));
        }
      case StoryScene.tesoros:
        sound(const [Cue.talk, Cue.win, Cue.hiss][i]);
        if (i == 0) heroEmote = Emote.wave;
        if (i == 1) {
          heroEmote = Emote.dance;
          events.emit(Sparkle(spotBy(nest, 0, 4, 0), 60, 6));
        }
      case StoryScene.espejo:
        sound(const [Cue.clang, Cue.magic, Cue.talk, Cue.win][i]);
        if (i < 2) events.emit(Sparkle(spotBy(nest, 0, i == 0 ? 5 : 2, i == 0 ? -9 : 3), 60, 6));
        if (i == 3) {
          heroEmote = Emote.jump;
          partner.emote = Emote.jump;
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
    dragon.visible = false;
    _view = null;
    switch (s) {
      case StoryScene.ataque:
        reveal();
        ash = 0.85;
      case StoryScene.encanto:
        _bless();
        _afterCharm();
      case StoryScene.regreso:
        if (siege.battle == null) siege.toll(dragon);
        siege
          ..dome = 1
          ..gate = 0;
      case StoryScene.fuga:
        siege.battle?.beginEscort();
      case StoryScene.alba:
        if (siege.step == SiegeStep.batalla) siege.win();
        siege.dome = 1;
        _settle();
        _news.add(_Page('¡El pueblo está a salvo!', 'Todos salieron del refugio cantando. En la plaza, junto al ave de fuego, alguien quiere conocerte.'));
      case StoryScene.rapto:
        siege.step = SiegeStep.rescate;
        eyes = 0;
        _settle();
        _news
          ..add(_says('ambar', 'Esos ojos... Los conozco de un cuento que nunca cuento. Los de una víbora tan grande que rodea una montaña entera.'))
          ..add(_says('lia', 'Esa pluma tiembla cuando la acercas a los portales. ¡Está buscando a Stella! ¡Y mira! ¡Uno de plata acaba de despertar!'));
        saga = SagaStep.luna;
        _settle();
      case StoryScene.nana:
        _startDuel(Foe.alba);
      case StoryScene.estrella:
        saga = SagaStep.camino;
        viper.visible = false;
        _settle();
        _choice();
      case StoryScene.cambio:
        _swapRoles(true);
        viper.visible = false;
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
              'La víbora vive en lo alto del Nido de Tizón. Pero antes hace falta algo que le devuelva la mirada: el Espejo de Hielo de Cumbre Cristal. ¡El portal blanco del pueblo ya despierta!',
            ),
          );
      case StoryScene.tesoros:
        _startDuel(Foe.vibora);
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
              'Los colores están a salvo. Ahora el mundo es para jugar: vuela con Tizón, atrapa estrellas con ${partner.name}, toca la campana o visita a Alba y a Sisi.',
            ),
          )
          ..add(
            _Page(
              'Un secreto',
              'Dicen que esta historia tiene dos finales. Si hablas con ${partner.name}, podrás cambiar de papeles... o contarla otra vez y elegir distinto.',
            ),
          );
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
        phoenix
          ..fly(shot == 0 ? spotBy(ring, -12, 13, 14) : spotBy(ring, 0, 5.4, 12), spotBy(ring, 0, shot == 0 ? 5.4 : 6.6, shot == 0 ? 12 : 16), t)
          ..yaw = ring.yaw + math.pi
          ..pitch = shot == 0 ? 0 : -0.3
          ..breathing = shot == 1
          ..rainbow = false;
      case StoryScene.estrella:
        _free(shot, t);
      case StoryScene.cambio:
        _trade(shot, t);
      case StoryScene.tesoros:
        _awaken(shot, t);
      case StoryScene.espejo:
        _shrink(shot, t);
      case StoryScene.fin:
        _party(shot, t);
    }
  }

  /// Llegan Alba y Stella.
  void _dawn(int shot, double t) {
    const perch = AdventureSiege.perch, court = AdventureSiege.court;
    switch (shot) {
      case 0:
        dragon
          ..fly(const Spot(-3, 8, 17), const Spot(-3, 9, 15), t)
          ..yaw = math.pi
          ..pitch = -0.35 * t
          ..breathing = false;
        phoenix
          ..fly(const Spot(150, 95, 170), const Spot(12, 20, 24), t)
          ..visible = t > 0.25;
      case 1:
        dragon
          ..fly(const Spot(-6, 9, 16), const Spot(-14, 14, 26), t)
          ..yaw = 2.2;
        phoenix.fly(const Spot(26, 15, 16), const Spot(-9, 6.5, -1), t);
      case 2:
        phoenix.fly(const Spot(-6, 10, 6), const Spot(16, 15, 40), t);
        dragon.fly(const Spot(4, 11, 24), const Spot(70, 40, 170), t);
      default:
        dragon.visible = false;
        phoenix.sit(perch.x, villageY(perch.x, perch.z), perch.z, perch.yaw);
    }
    phoenix
      ..breathing = shot < 3
      ..rainbow = true;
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

  /// La víbora hechiza a Alba, y Alba se lleva a Stella.
  void _snatch(int shot, double t) {
    const perch = AdventureSiege.perch;
    dragon.visible = false;
    eyes = shot == 0 ? math.min(1, t * 1.8) : (shot == 1 ? 1 : (shot == 2 ? 1 - math.min(1, t * 2) : 0));
    ash = shot == 3 ? 0.45 : 0.7;
    festive = 0;
    final y = villageY(perch.x, perch.z);
    switch (shot) {
      case 0:
        phoenix.sit(perch.x, y, perch.z, perch.yaw);
      case 1:
        phoenix
          ..fly(Spot(perch.x, y + 1.4, perch.z), Spot(perch.x - 0.6, y + 4.6, perch.z - 0.6), t)
          ..yaw = perch.yaw
          ..pitch = -0.2;
      case 2:
        phoenix.fly(Spot(6, y + 5.5, -1), const Spot(70, 52, 120), t);
      default:
        phoenix.visible = false;
    }
    phoenix
      ..breathing = shot == 1 || shot == 2
      ..rainbow = false;
    stella.visible = shot < 3;
    if (shot == 2) {
      // Colgada de las garras, a salvo pero muy lejos.
      stella
        ..posture = Posture.none
        ..yaw = phoenix.yaw
        ..pos.set(phoenix.pos.x, phoenix.pos.y - 3.1, phoenix.pos.z);
    }
    feather = shot < 3 ? 0 : math.max(0.001, t);
  }

  /// La cabeza de la víbora, de frente a quien juega, en un sitio de [at].
  void _loom(Spot at, double up, double ahead) {
    final p = spotBy(at, 0, up, ahead);
    viper
      ..visible = true
      ..pitch = 0.1
      ..yaw = at.yaw + (ahead > 0 ? math.pi : 0)
      ..pos.set(p.x, p.y, p.z);
  }

  /// Alba despierta y trae a Stella; detrás asoma la víbora.
  void _free(int shot, double t) {
    final land = spotBy(ring, 0, 0, 4.2), y = _groundAt(land.x, land.z), floor = Spot(land.x, y < -50 ? ring.y : y, land.z);
    phoenix.rainbow = true;
    viperSize = 1;
    viper.visible = false;
    switch (shot) {
      case 0:
        phoenix
          ..fly(spotBy(ring, 0, 6, 12), Spot(floor.x, floor.y + 1.2, floor.z), math.min(1, t * 1.4))
          ..yaw = ring.yaw + math.pi
          ..breathing = t < 0.7;
      case 1:
        phoenix
          ..fly(spotBy(ring, 0.5, 8.4, -13), Spot(floor.x, floor.y + 1.1, floor.z), t)
          ..breathing = true;
        _ride();
      default:
        _byTheRing();
        final k = shot == 2 ? t * t * (3 - 2 * t) : 1.0;
        _loom(ring, -11 + k * 16.4, 14.5 - (shot == 3 ? t * 1.2 : 0));
    }
  }

  /// La mirada, los aros y la espada al vuelo.
  void _trade(int shot, double t) {
    final at = heroSpot(StoryScene.cambio)!;
    _byTheRing();
    if (shot == 0) {
      final s = spotBy(ring, -1, 0, -4.4);
      stella
        ..visible = true
        ..posture = Posture.none
        ..stand(Spot(s.x, ring.y, s.z, at.yaw));
      twin.visible = false;
      return _loom(ring, 5.4, 13.5);
    }
    // A partir de aquí quien está en el suelo es Stella: la pinta la partida.
    stella.visible = false;
    final up = shot == 1 ? 1.4 + t * t * 3.4 : 5 + t * 9, p = spotBy(ring, 1.4, up, shot == 1 ? -1.4 + t * 1.2 : 0.4 + t * 13);
    twin
      ..visible = true
      ..posture = Posture.none
      ..yaw = at.yaw + math.pi + t * 1.5
      ..pos.set(p.x, p.y, p.z);
    _loom(ring, shot == 1 ? 5.4 : 5.4 - t * 16, 14);
  }

  /// Tizón recuerda; la montaña no era montaña.
  void _awaken(int shot, double t) {
    dragon
      ..rainbow = true
      ..breathing = shot == 1 && t > 0.2;
    if (shot == 1) {
      dragon
        ..fly(nest, Spot(nest.x + 5, nest.y + 4, nest.z - 1.5), t)
        ..yaw = 0.2
        ..pitch = -0.25;
    } else {
      dragon.sit(nest.x, nest.y + (shot == 2 ? 0.02 : 0), nest.z, 0.1);
      // Baja la cabeza a oler el osito.
      if (shot == 0) dragon.pitch = 0.26 * math.sin(math.min(1, t * 1.6) * math.pi / 2);
      if (shot == 2) dragon.fly(Spot(nest.x + 5, nest.y + 4, nest.z - 1.5), Spot(nest.x + 24, nest.y + 16, nest.z - 8), t);
    }
    viperSize = 1;
    if (shot < 2) return _coilUp();
    final k = t * t * (3 - 2 * t);
    _loom(nest, -8 + k * 12.6, -15);
  }

  /// Se ve en el espejo y encoge hasta caber en una taza.
  void _shrink(int shot, double t) {
    dragon
      ..circle(nest.x, nest.y + 13, nest.z, 10, time)
      ..rainbow = true
      ..breathing = shot > 0;
    final little = _cushion;
    switch (shot) {
      case 0:
        viperSize = 1;
        _loom(nest, 4.6, -12 + t);
        viper.pitch = 0.3 * t;
      case 1:
        final k = t * t * (3 - 2 * t);
        viperSize = lerp(1, Adventure.tiny, k);
        final from = spotBy(nest, 0, 4.6, -11);
        viper
          ..visible = true
          ..pos.set(lerp(from.x, little.x, k), lerp(from.y, little.y, k) + math.sin(k * math.pi) * 3.4, lerp(from.z, little.z, k));
      default:
        viperSize = Adventure.tiny;
        viper
          ..visible = true
          ..pitch = 0
          ..yaw = 0.35
          ..pos.set(little.x, little.y, little.z);
    }
    if (shot < 3) {
      if (!swapped) return;
      final b = _bubble;
      return twin.pos.set(b.x, b.y, b.z);
    }
    // El encuentro, a la izquierda de quien juega.
    if (swapped) {
      final k = math.min(1.0, t * 1.8), b = _bubble, to = spotBy(nest, -1.7, 0, 5.2);
      twin
        ..visible = true
        ..yaw = math.pi / 2
        ..pos.set(lerp(b.x, to.x, k), lerp(b.y, nest.y, k * k), lerp(b.z, to.z, k));
      return;
    }
    if (t < 0.6) {
      phoenix.fly(spotBy(nest, -16, 13, 12), spotBy(nest, -3.4, 1.2, 4), t / 0.6);
      _ride();
    } else {
      final f = spotBy(nest, -3.6, 0, 3.6);
      phoenix.sit(f.x, nest.y, f.z, 0.9);
      stella
        ..posture = Posture.none
        ..stand(Spot(nest.x - 1.7, nest.y, nest.z + 5.2, math.pi / 2));
    }
    stella.visible = phoenix.visible = true;
    phoenix.rainbow = true;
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
