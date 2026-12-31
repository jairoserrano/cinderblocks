import 'dart:math' as math;

import '../catalog/furniture.dart';
import '../catalog/npcs.dart';
import '../events.dart';
import 'adventure_lines.dart';
import 'script.dart';
import 'story.dart';

const blockGoal = 30, starGoal = 8, potGoal = 3, starHelp = 8;

/// A dónde apunta la flecha.
sealed class Target {
  const Target();
}

class NpcTarget extends Target {
  const NpcTarget(this.npc);
  final String npc;
}

enum PlaceTarget implements Target { parcela, estrella, bandera }

/// '!' = tiene un encargo nuevo; '?' = espera noticias tuyas y ya las tienes.
enum Mark { offer, ready }

/// Vecinos que encargan algo cuando ya hay casa: misión → quién y dónde.
const _friends = <QuestId, (String npc, String place)>{
  QuestId.playa: ('coral', 'Coral, en Playa Sol'),
  QuestId.bosque: ('musgo', 'el Profe Musgo, en Bosque Seta'),
  QuestId.cerro: ('ambar', 'la abuela Ámbar, en el Cerro de Cristal'),
  QuestId.torre: ('nube', 'el Capitán Nube, al pie de la Torre de Nubes'),
};
const _beds = ['bed_single', 'bed_double', 'bunk_bed', 'cloud_bed'], _lights = ['floor_lamp', 'table_lamp', 'fireplace', 'shell_lamp'], _door = ['door'];

/// Lógica de misiones y conversaciones, sin posiciones ni tiempo: solo hechos y charlas.
class QuestLog {
  QuestLog(this.heroName);
  final String Function() heroName;

  final done = <QuestId>{};
  final unlocked = <String>{};

  /// La fiesta sigue mientras no se vaya de la parcela.
  bool party = false;

  /// La plaza celebra las 32 estrellas; el pueblo está cubierto de ceniza. Los pone la aventura.
  bool festival = false, gloom = false, victory = false;

  /// Vecinos cuyo encargo ya se escuchó.
  final _met = <String>{};
  final _used = <String>{};

  /// Encargos cuya entrega ya se señaló una vez con la flecha.
  final _noticed = <QuestId>{};
  final _talks = <String, int>{};
  Map<String, int> _furniture = {};
  int _blocks = 0, _stars = 0, _starsTotal = 32, _checkpoint = -1;
  bool _visited = false, _toasted = false;
  String? _here, _speaker;
  QuestId _focus = QuestId.playa;
  final _events = <GameEvent>[];
  final _pages = <Page>[];
  String _clue = '';
  (QuestView?, List<QuestView>)? _views;

  // ---------------------------------------------------------------- hechos

  /// Un hecho de la partida que puede cumplir misiones; el resto de eventos se ignora.
  void fact(GameEvent e) {
    switch (e) {
      case ZoneEntered(:final id):
        _here = id;
        _visited |= id == 'parcela';
      case StarTaken(:final collected, :final total):
        _stars = math.max(_stars, collected);
        if (total > 0) _starsTotal = total;
      case CheckpointReached(:final index):
        _checkpoint = math.max(_checkpoint, index);
      case HomeChanged(:final blocks, :final furniture, mine: true):
        _blocks = blocks;
        _furniture = {...furniture};
      case FurnitureUsed(:final furniture):
        _used.add(furniture);
      default:
        return;
    }
    _advance();
  }

  /// Pisa el islote, aunque el aviso de zona no se repita.
  void arrive() {
    if (_here == 'parcela' && !(isOpen(QuestId.fiesta) && !done.contains(QuestId.fiesta))) return;
    fact(const ZoneEntered('parcela', ''));
  }

  int _n(String id) => _furniture[id] ?? 0;
  bool _has(List<String> ids) => ids.any((id) => _n(id) > 0);
  int get _basics => (_has(_door) ? 1 : 0) + (_has(_beds) ? 1 : 0) + (_has(_lights) ? 1 : 0);

  /// Muebles distintos además de una puerta, una cama y una luz.
  int get _extras => math.max(0, _furniture.values.where((n) => n > 0).length - _basics);
  int get _furnishing => _basics + math.min(3, _extras);
  int get _starsNeeded => math.min(starGoal, _starsTotal);

  /// ¿Está cumplido el encargo de un vecino? Falta ir a contarlo.
  bool _ready(QuestId q) => switch (q) {
    QuestId.playa => _stars >= _starsNeeded,
    QuestId.bosque => _n('flower_pot') >= potGoal && _n('plant') >= 1,
    QuestId.cerro => _used.contains('piano'),
    _ => _checkpoint >= 1,
  };

  bool _finished(QuestId q) => done.contains(q);

  bool isOpen(QuestId q) => switch (q) {
    QuestId.inicio || QuestId.estrellas => true,
    QuestId.parcela => _finished(QuestId.inicio),
    QuestId.casa => _finished(QuestId.parcela),
    QuestId.muebles => _finished(QuestId.casa),
    QuestId.fiesta => _friends.keys.every(_finished),
    _ => _finished(QuestId.muebles),
  };

  void _complete(QuestId q) {
    if (!done.add(q)) return;
    _events.add(QuestDone(q.name, q.title));
    for (final id in _grant(q)) {
      _events.add(FurnitureUnlocked(id));
    }
    if (_friends.containsKey(q)) _here = null; // la fiesta empieza al volver, no antes
    if (q == QuestId.fiesta) {
      party = true;
      _events.add(const StoryFinale());
    }
  }

  List<String> _grant(QuestId q) => [
    for (final f in furniture)
      if (f.unlock == q.name && unlocked.add(f.id)) f.id,
  ];

  /// Completa lo que ya se cumple; una misión puede abrir la siguiente ya resuelta.
  void _advance() {
    _views = null;
    void go(QuestId q, bool ok) {
      if (ok && isOpen(q)) _complete(q);
    }

    go(QuestId.parcela, _visited || _blocks > 0);
    go(QuestId.casa, _blocks >= blockGoal);
    go(QuestId.muebles, _met.contains('tomas') && _furnishing >= 6);
    go(QuestId.fiesta, _here == 'parcela');
    go(QuestId.estrellas, _stars >= _starsTotal);
    if (_finished(QuestId.fiesta)) return;
    for (final MapEntry(key: q, value: (npc, _)) in _friends.entries) {
      if (isOpen(q) && _met.contains(npc) && !_finished(q) && _ready(q) && _noticed.add(q)) _focus = q;
    }
  }

  /// Avisos pendientes; esperan a que termine la charla.
  List<GameEvent> takeEvents() {
    if (_speaker != null || _events.isEmpty) return const [];
    final all = [..._events];
    _events.clear();
    return all;
  }

  // ---------------------------------------------------------------- misiones a la vista

  QuestId? get _current {
    for (final q in const [QuestId.inicio, QuestId.parcela, QuestId.casa, QuestId.muebles]) {
      if (!_finished(q)) return q;
    }
    for (final q in [_focus, ..._friends.keys, QuestId.fiesta, QuestId.estrellas]) {
      if (!_finished(q)) return q;
    }
    return null;
  }

  String get _missing {
    final extra = 3 - math.min(3, _extras);
    final m = [
      if (!_has(_door)) 'una puerta',
      if (!_has(_beds)) 'una cama',
      if (!_has(_lights)) 'una luz (lámpara o chimenea)',
      if (extra > 0) extra == 1 ? '1 mueble diferente más' : '$extra muebles diferentes más',
    ];
    return m.length > 1 ? '${m.sublist(0, m.length - 1).join(', ')} y ${m.last}' : m.firstOrNull ?? '';
  }

  String _hint(QuestId q) {
    if (_friends[q] case (final npc, final place)) {
      if (!_met.contains(npc)) return 'Visita a $place.';
      if (_ready(q)) return '¡Listo! Vuelve con $place.';
    }
    switch (q) {
      case QuestId.inicio:
        return 'Habla con Lía en la plaza. Acércate y usa el botón de hablar.';
      case QuestId.parcela:
        return 'Cruza el Pueblo Colorín y el puente de madera hasta Tu Parcela.';
      case QuestId.casa:
        return 'Abre Construir. Pon $blockGoal bloques en tu parcela o elige una casa en Construir → Casas.';
      case QuestId.muebles:
        final m = _missing;
        if (m.isEmpty) return 'Cuéntale a Don Tomás, en el pueblo, que tu casa ya tiene muebles.';
        return _met.contains('tomas') ? 'En Construir → Muebles, pon en tu parcela: $m.' : 'Habla con Don Tomás, el carpintero, frente a la tienda del pueblo.';
      case QuestId.playa:
        return 'Junta $starGoal estrellas en total. Busca en la playa, la plaza y el bosque.';
      case QuestId.bosque:
        return 'Pon en tu parcela $potGoal materas (Exterior) y 1 planta (Decoración).';
      case QuestId.cerro:
        return 'Pon un piano (Sala) en tu parcela, acércate y tócalo.';
      case QuestId.torre:
        return 'Salta por las plataformas de la torre hasta la bandera del punto de control 1.';
      case QuestId.fiesta:
        return 'Vuelve a tu parcela. Algo raro está pasando por allá…';
      case QuestId.estrellas:
        return 'Encuentra todas las estrellas de la isla. Hay en techos, islotes y hasta en las nubes.';
    }
  }

  (int, int)? _progress(QuestId q) => switch (q) {
    QuestId.casa => (_blocks, blockGoal),
    QuestId.muebles => (_furnishing, 6),
    QuestId.playa => (_stars, _starsNeeded),
    QuestId.bosque => (math.min(potGoal, _n('flower_pot')) + math.min(1, _n('plant')), potGoal + 1),
    QuestId.estrellas => (_stars, _starsTotal),
    _ => null,
  };

  QuestView _view(QuestId q) {
    final over = _finished(q), p = over ? null : _progress(q);
    return QuestView(
      id: q.name,
      title: q.title,
      hint: over ? '¡Completada!' : _hint(q),
      value: p == null ? null : math.min(p.$1, p.$2),
      goal: p?.$2,
      done: over,
    );
  }

  (QuestView?, List<QuestView>) get _shown {
    if (_views case final v?) return v;
    final c = _current;
    return _views = (
      c == null ? null : _view(c),
      // Las secundarias aparecen al conocer a Lía; el resto, cuando se abren.
      [
        for (final q in QuestId.values)
          if (_finished(q) || isOpen(q) && (q != QuestId.estrellas || _finished(QuestId.inicio))) _view(q),
      ],
    );
  }

  QuestView? get quest => _shown.$1;
  List<QuestView> get quests => _shown.$2;

  Target? get target {
    final c = _current;
    switch (c) {
      case null:
        return null;
      case QuestId.estrellas:
        // Se buscan a ojo, hasta que quedan pocas y la flecha echa una mano.
        return _starsTotal - _stars <= starHelp ? PlaceTarget.estrella : null;
      case QuestId.inicio:
        return const NpcTarget('lia');
      case QuestId.parcela || QuestId.casa || QuestId.fiesta:
        return PlaceTarget.parcela;
      case QuestId.muebles:
        return _met.contains('tomas') && _missing.isNotEmpty ? PlaceTarget.parcela : const NpcTarget('tomas');
      default:
        final npc = _friends[c]!.$1;
        if (!_met.contains(npc) || _ready(c)) return NpcTarget(npc);
        return switch (c) {
          QuestId.playa => PlaceTarget.estrella,
          QuestId.torre => PlaceTarget.bandera,
          _ => PlaceTarget.parcela,
        };
    }
  }

  Mark? mark(String npc) {
    if (npc == 'lia') return _finished(QuestId.inicio) ? null : Mark.offer;
    if (npc == 'tomas') {
      if (!isOpen(QuestId.muebles) || _finished(QuestId.muebles) || _met.contains(npc)) return null;
      return _missing.isEmpty ? Mark.ready : Mark.offer;
    }
    final q = _questOf(npc);
    if (q == null || !isOpen(q) || _finished(q)) return null;
    return !_met.contains(npc) ? Mark.offer : (_ready(q) ? Mark.ready : null);
  }

  static QuestId? _questOf(String npc) {
    for (final e in _friends.entries) {
      if (e.value.$1 == npc) return e.key;
    }
    return null;
  }

  // ---------------------------------------------------------------- conversación

  String? get talkingTo => _speaker;

  DialogueNode talk(String npc) {
    final id = _speaker = npcById.containsKey(npc) ? npc : 'lia', k = _talks[id] ?? 0;
    _talks[id] = k + 1;
    _pages
      ..clear()
      ..addAll(_choose(id, k));
    _advance();
    return _node()!;
  }

  DialogueNode? answer(int option) {
    if (_speaker == null) return null;
    if (_pages.isNotEmpty) {
      final p = _pages.removeAt(0);
      if (p.options.isNotEmpty) _pages.insertAll(0, p.options[option < p.options.length && option >= 0 ? option : 0].$2);
    }
    final next = _node();
    if (next == null) close();
    return next;
  }

  void close() {
    _speaker = null;
    _pages.clear();
  }

  DialogueNode? _node() {
    if (_pages.isEmpty) return null;
    final p = _pages.first, name = heroName().trim();
    return DialogueNode(
      title: npcById[_speaker]!.name,
      subtitle: npcById[_speaker]!.role,
      text: p.text.replaceAll('{n}', name.isEmpty ? 'tú' : name).replaceAll('{pista}', _clue),
      options: [for (final o in p.options) o.$1],
    );
  }

  /// Elige qué dice y aplica de inmediato el avance: cerrar a medias nunca deja una misión a medias.
  Talk _choose(String npc, int k) {
    Talk pick(List<Talk> a) => a[k % a.length];
    final met = _finished(QuestId.inicio), over = _finished(QuestId.fiesta), extra = adventureLines[npc]!;
    // Lo que encargan va primero; con ceniza alternan la noticia y lo de siempre.
    if (mark(npc) == null && met) {
      if (victory) return pick(extra.victory);
      if (festival) return pick(extra.festival);
      if (gloom && k.isEven) return extra.gloom[(k ~/ 2) % extra.gloom.length];
    }
    switch (npc) {
      case 'lia':
        return _lia(k);
      case 'tomas':
        if (party) return pick(TomasLines.party);
        if (!met) return pick(TomasLines.before);
        if (!isOpen(QuestId.muebles)) return pick(TomasLines.early);
        if (_finished(QuestId.muebles)) return pick(over ? TomasLines.after : TomasLines.done);
        final m = _missing, first = _met.add(npc);
        _clue = 'Pon $m.';
        return m.isEmpty ? TomasLines.finish : (first ? TomasLines.offer : pick(TomasLines.active));
      case 'pixel':
        if (party) return pick(PixelLines.party);
        if (over) return pick(PixelLines.after);
        return pick(switch (_current) {
          QuestId.inicio => PixelLines.before,
          QuestId.parcela => PixelLines.parcela,
          QuestId.casa => PixelLines.casa,
          QuestId.muebles => PixelLines.muebles,
          QuestId.fiesta => PixelLines.fiesta,
          _ => PixelLines.vecinos,
        });
    }
    final q = _questOf(npc)!, lines = friendLines[q]!;
    if (party) return pick(lines.party);
    if (!met) return pick(lines.before);
    if (!isOpen(q)) return pick(lines.early);
    if (_finished(q)) return pick(over ? lines.after : lines.done);
    final first = _met.add(npc);
    _focus = q;
    if (_ready(q)) {
      _complete(q);
      return first ? lines.already : lines.finish;
    }
    return first ? lines.offer : pick(lines.active);
  }

  Talk _lia(int k) {
    if (!_finished(QuestId.inicio)) {
      _complete(QuestId.inicio);
      return LiaLines.intro;
    }
    if (party && !_toasted) {
      _toasted = true;
      return LiaLines.party;
    }
    final after = _finished(QuestId.fiesta), hello = after ? LiaLines.helloAfter : LiaLines.hello, c = _current;
    final now = LiaLines.remind[c] ?? LiaLines.free;
    return [
      Page(hello[k % hello.length], [
        (LiaLines.askNow, [Page(now), if (c != null && c != QuestId.fiesta && c != QuestId.estrellas && _hint(c) != now) Page(_hint(c))]),
        (LiaLines.askWind, after ? LiaLines.windAfter : LiaLines.wind),
        (LiaLines.askTip, LiaLines.tips[k % LiaLines.tips.length]),
        (LiaLines.askBye, LiaLines.bye),
      ]),
    ];
  }

  // ---------------------------------------------------------------- guardado

  /// Colores encendidos del Arco, en el orden rojo, naranja, amarillo, verde, celeste, azul, morado.
  static const finale = QuestId.fiesta;
  static const archOrder = [QuestId.casa, QuestId.muebles, QuestId.playa, QuestId.bosque, QuestId.fiesta, QuestId.torre, QuestId.cerro];

  Map<String, Object?> serialize() => {
    'v': 1,
    'done': [for (final q in done) q.name],
    'met': [..._met],
    'used': [..._used],
    'talks': _talks,
    'noticed': [for (final q in _noticed) q.name],
    'blocks': _blocks,
    'furniture': _furniture,
    'stars': _stars,
    'starsTotal': _starsTotal,
    'checkpoint': _checkpoint,
    'visited': _visited,
    'focus': _focus.name,
  };

  static int _count(Object? v) => v is num && v.isFinite ? v.toInt().clamp(0, 1000000) : 0;
  static Iterable<T> _list<T>(Object? v) => v is List ? v.whereType<T>() : const [];
  static Map<String, int> _counts(Object? v) => {
    if (v is Map)
      for (final e in v.entries)
        if (_count(e.value) > 0) '${e.key}': _count(e.value),
  };

  /// Reemplaza el estado; lo que no se entienda se ignora y las misiones sueltas sin sus previas se descartan.
  void load(Object? data) {
    final d = data is Map ? data : const {}, was = _list<String>(d['done']).map(QuestId.parse).toSet();
    done.clear();
    unlocked.clear();
    _events.clear();
    close();
    party = _toasted = false;
    _here = null;
    _views = null;
    _met
      ..clear()
      ..addAll(_list<String>(d['met']).where(npcById.containsKey));
    _used
      ..clear()
      ..addAll(_list<String>(d['used']));
    _noticed
      ..clear()
      ..addAll(_list<String>(d['noticed']).map(QuestId.parse).nonNulls);
    _talks
      ..clear()
      ..addAll(_counts(d['talks']));
    _furniture = _counts(d['furniture']);
    _blocks = _count(d['blocks']);
    final total = _count(d['starsTotal']);
    _starsTotal = total == 0 ? 32 : total;
    _stars = math.min(_count(d['stars']), _starsTotal);
    _checkpoint = d['checkpoint'] is int ? (d['checkpoint'] as int).clamp(-1, 3) : -1;
    _visited = d['visited'] == true;
    final focus = QuestId.parse(d['focus']);
    _focus = _friends.containsKey(focus) ? focus! : QuestId.playa;
    for (final q in QuestId.values) {
      if (was.contains(q) && isOpen(q)) {
        done.add(q);
        _grant(q);
      }
    }
  }
}
