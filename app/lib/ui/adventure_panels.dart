import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../game/hud.dart';
import 'theme.dart';
import 'widgets.dart';

/// Álbum de gatitos: quién es amigo, qué sabe hacer y quién acompaña.
class KittensPanel extends StatelessWidget {
  const KittensPanel({required this.onClose, super.key});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ui = UiScope.of(context);
    return ValueListenableBuilder(
      valueListenable: ui.hud.album,
      builder: (_, album, _) {
        final friends = album.where((c) => c.friend).length;
        return Panel(
          title: 'Gatitos · $friends de ${album.length}',
          width: 760,
          onClose: onClose,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Elige quién te acompaña. Los demás te esperan en casa.', style: IriTheme.text),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final (i, c) in album.indexed) _KittenTile(card: c, first: i == 0, onPick: () => ui.actions.pickKitten(c.beside ? null : c.kitten.id)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _KittenTile extends StatelessWidget {
  const _KittenTile({required this.card, required this.first, required this.onPick});
  final KittenCard card;
  final bool first;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final k = card.kitten, small = IriTheme.text.copyWith(fontSize: 13.5, fontWeight: FontWeight.w500);
    final picture = Image.asset('assets/thumbs/cats/${k.id.name}.webp', width: 82, height: 82, filterQuality: FilterQuality.medium);
    return SizedBox(
      width: 340,
      child: IriButton(
        autofocus: first,
        color: card.beside ? const Color(0xFFFFF0C2) : IriTheme.paper,
        onPressed: card.friend ? onPick : () {},
        child: Row(
          children: [
            // De quien no se conoce, solo la silueta.
            card.friend || card.seen ? picture : ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFFB9B2D6), BlendMode.srcIn), child: picture),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(card.friend || card.seen ? k.name : '¿?', style: IriTheme.text.copyWith(color: IriTheme.grape, fontSize: 17)),
                  Text(card.friend ? k.power : (card.seen ? 'Sigue jugando a esconderse.' : 'Por descubrir'), style: small),
                  if (card.friend)
                    Text(
                      card.beside ? 'Va contigo' : 'En casa',
                      style: small.copyWith(color: const Color(0xFF1FA971), fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mundos ya visitados.
class TravelPanel extends StatelessWidget {
  const TravelPanel({required this.onClose, super.key});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ui = UiScope.of(context), trips = ui.hud.trips.value;
    return Panel(
      title: 'Viajar',
      width: 520,
      onClose: onClose,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(5),
        children: [
          for (final (i, t) in trips.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: IriButton(
                autofocus: i == 0,
                onPressed: () {
                  onClose();
                  ui.actions.travel(t.id);
                },
                child: Row(
                  children: [
                    Icon(t.id == null ? Icons.home_rounded : Icons.public_rounded, color: IriTheme.grape),
                    const SizedBox(width: 12),
                    Expanded(child: Text(t.here ? '${t.name} · estás aquí' : t.name)),
                    if (t.id != null) Flags(t.wins),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tres banderas: los retos superados de un mundo.
class Flags extends StatelessWidget {
  const Flags(this.wins, {super.key});
  final int wins;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 3; i++)
        Icon(i < wins ? Icons.flag_rounded : Icons.outlined_flag_rounded, size: 24, color: i < wins ? IriTheme.rose : const Color(0x662A2150)),
    ],
  );
}

/// Marcador del mundo: retos, chispas y, dentro de un reto, cuánto falta.
class WorldPill extends StatelessWidget {
  const WorldPill(this.hud, {super.key});
  final AdventureHud hud;

  @override
  Widget build(BuildContext context) => Pill(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(hud.place),
            const SizedBox(width: 10),
            Flags(hud.wins),
            const SizedBox(width: 10),
            const Icon(Icons.auto_awesome_rounded, color: IriTheme.sun, size: 22),
            const SizedBox(width: 4),
            Text('${hud.sparks} / ${hud.total}'),
          ],
        ),
        if (hud.run case final name?)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, style: IriTheme.text.copyWith(color: IriTheme.grape, fontSize: 15)),
              const SizedBox(width: 10),
              SizedBox(
                width: 110,
                child: LinearProgressIndicator(
                  value: hud.steps == 0 ? 0 : (hud.step / hud.steps).clamp(0, 1),
                  minHeight: 8,
                  borderRadius: IriTheme.radius,
                  color: IriTheme.sun,
                  backgroundColor: const Color(0x226C4DF6),
                ),
              ),
            ],
          ),
      ],
    ),
  );
}

/// Puntos y segundos de un minijuego.
class GamePill extends StatelessWidget {
  const GamePill(this.game, {super.key});
  final ValueListenable<GameHud?> game;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: game,
    builder: (_, g, _) => g == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Pill(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(g.name, style: IriTheme.text.copyWith(color: IriTheme.grape, fontSize: 16)),
                  const SizedBox(width: 14),
                  const Icon(Icons.star_rounded, color: Color(0xFFFFB300), size: 24),
                  const SizedBox(width: 4),
                  Text(g.goal > 0 ? '${g.score} de ${g.goal}' : '${g.score}', style: IriTheme.text.copyWith(fontSize: 18)),
                  const SizedBox(width: 14),
                  Icon(Icons.timer_rounded, color: g.seconds <= 10 ? IriTheme.rose : IriTheme.grape, size: 22),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 26,
                    child: Text('${g.seconds}', style: IriTheme.text.copyWith(fontSize: 18, color: g.seconds <= 10 ? IriTheme.rose : null)),
                  ),
                ],
              ),
            ),
          ),
  );
}

/// Quién es el jefe, cuánta salud le queda y los corazones de quien juega.
class BattlePill extends StatelessWidget {
  const BattlePill(this.battle, {super.key});
  final ValueListenable<BattleHud?> battle;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: battle,
    builder: (_, b, _) => b == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Pill(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 9),
              child: SizedBox(
                width: math.min(470, MediaQuery.sizeOf(context).width * 0.44),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(b.name, style: IriTheme.text.copyWith(color: IriTheme.grape, fontSize: 21)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            b.tired ? '¡Se cansó! ¡Golpea ahora!' : b.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: IriTheme.text.copyWith(
                              fontSize: 14.5,
                              fontWeight: b.tired ? FontWeight.w700 : FontWeight.w500,
                              color: b.tired ? const Color(0xFF1FA971) : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        for (var i = 0; i < Battle.maxHearts; i++)
                          Icon(i < b.hearts ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: IriTheme.rose, size: 24),
                      ],
                    ),
                    const SizedBox(height: 4),
                    HealthBar(b.hp, b.health, name: b.name),
                  ],
                ),
              ),
            ),
          ),
  );
}

/// Barra de salud: baja de golpe y deja detrás un rastro claro que la alcanza despacio.
class HealthBar extends StatelessWidget {
  const HealthBar(this.hp, this.health, {required this.name, super.key});
  final int hp, health;
  final String name;

  /// 0..1.
  double get left => hp / health;

  Color get _color => left > 0.66 ? const Color(0xFF2FC46B) : (left > 0.33 ? const Color(0xFFFFB01F) : const Color(0xFFFF4A4A));

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Salud de $name: ${(left * 100).ceil()} por ciento',
    child: Container(
      height: 23,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: const Color(0xFF2A2150), borderRadius: BorderRadius.circular(11)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            TweenAnimationBuilder(
              tween: Tween<double>(end: left),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeInOut,
              builder: (_, k, _) => _fill(k, const Color(0xFFFFF3C9)),
            ),
            TweenAnimationBuilder(
              tween: Tween<double>(end: left),
              duration: const Duration(milliseconds: 160),
              builder: (_, k, _) => _fill(k, _color),
            ),
            Center(
              child: Text(
                '$hp / $health',
                style: IriTheme.text.copyWith(
                  fontSize: 14,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  shadows: const [
                    Shadow(color: Color(0xCC2A2150), blurRadius: 3),
                    Shadow(color: Color(0xCC2A2150), blurRadius: 3),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  static Widget _fill(double k, Color c) => FractionallySizedBox(
    alignment: Alignment.centerLeft,
    widthFactor: k.clamp(0, 1),
    child: DecoratedBox(
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
    ),
  );
}

/// Los puntos que quita cada golpe: saltan, suben y se deshacen.
class Blows extends StatelessWidget {
  const Blows(this.blows, {super.key});
  final ValueListenable<List<BlowView>> blows;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ValueListenableBuilder(
      valueListenable: blows,
      builder: (_, all, _) => Stack(
        fit: StackFit.expand,
        children: [for (final b in all) _Blow(b, key: ValueKey(b.id))],
      ),
    ),
  );
}

class _Blow extends StatelessWidget {
  const _Blow(this.blow, {super.key});
  final BlowView blow;

  @override
  Widget build(BuildContext context) {
    // Cada uno sale un poco hacia un lado: seguidos no se tapan.
    final side = (blow.id % 3 - 1) * 0.05, size = blow.lucky ? 58.0 : 40.0;
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: blow.lucky ? 1300 : 1000),
      builder: (_, t, _) => t >= 1
          ? const SizedBox.shrink()
          : Align(
              alignment: Alignment(blow.x + side, blow.y - 0.28 * (1 - (1 - t) * (1 - t))),
              child: Opacity(
                opacity: t < 0.65 ? 1 : (1 - t) / 0.35,
                child: Transform.scale(
                  scale: t < 0.14 ? 0.5 + t / 0.14 * 0.75 : 1.25 - math.min(0.25, (t - 0.14) * 1.4),
                  child: Text(
                    blow.lucky ? '¡${blow.amount}!' : '${blow.amount}',
                    style: IriTheme.text.copyWith(
                      fontSize: size,
                      fontWeight: FontWeight.w700,
                      color: blow.lucky ? const Color(0xFFFFD23F) : Colors.white,
                      shadows: const [
                        Shadow(color: Color(0xFF4A1030), offset: Offset(0, 3), blurRadius: 1),
                        Shadow(color: Color(0xFF4A1030), offset: Offset(2, 0), blurRadius: 1),
                        Shadow(color: Color(0xFF4A1030), offset: Offset(-2, 0), blurRadius: 1),
                        Shadow(color: Color(0xFF4A1030), offset: Offset(0, -2), blurRadius: 1),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Los jefes ya vencidos, que se dejan montar, y dónde esperan los demás.
class MountsPanel extends StatelessWidget {
  const MountsPanel({required this.onClose, super.key});
  final VoidCallback onClose;

  static const _icons = {
    BossId.tizon: Icons.local_fire_department_rounded,
    BossId.tragamar: Icons.set_meal_rounded,
    BossId.alba: Icons.wb_twilight_rounded,
    BossId.mandrok: Icons.forest_rounded,
    BossId.sisi: Icons.nightlight_round,
    BossId.ventisca: Icons.ac_unit_rounded,
    BossId.malva: Icons.cleaning_services_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final ui = UiScope.of(context), all = ui.hud.mounts.value, small = IriTheme.text.copyWith(fontSize: 14, fontWeight: FontWeight.w500);
    final ready = all.where((m) => m.friend).length;
    return Panel(
      title: 'Monturas · $ready de ${all.length}',
      width: 620,
      onClose: onClose,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(5),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text('A quien le ganes, lo podrás montar. ¡Viene a buscarte!', style: IriTheme.text),
          ),
          for (final (i, m) in all.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: IriButton(
                autofocus: i == 0,
                color: m.riding ? const Color(0xFFFFF0C2) : IriTheme.paper,
                onPressed: () {
                  if (!m.friend) return;
                  onClose();
                  ui.actions.ride(m.id);
                },
                child: Row(
                  children: [
                    Icon(m.friend ? _icons[m.id] : Icons.lock_rounded, color: m.friend ? IriTheme.grape : const Color(0x886C4DF6), size: 30),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.name, style: IriTheme.text.copyWith(color: IriTheme.grape, fontSize: 17)),
                          Text(m.friend ? m.power : 'Por vencer · ${m.home}', style: small),
                        ],
                      ),
                    ),
                    if (m.riding) const Text('Vas aquí', style: IriTheme.text),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
