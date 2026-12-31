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

/// Corazones que quedan y golpes que le faltan al contrincante.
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < Battle.maxHearts; i++)
                    Icon(i < b.hearts ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: IriTheme.rose, size: 24),
                  if (b.need > 0) ...[
                    const SizedBox(width: 16),
                    Text(b.name, style: IriTheme.text.copyWith(color: IriTheme.grape, fontSize: 16)),
                    const SizedBox(width: 6),
                    for (var i = 0; i < b.need; i++)
                      Icon(Icons.local_fire_department_rounded, color: i < b.left ? const Color(0xFFFF7A2E) : const Color(0x336C4DF6), size: 22),
                  ],
                ],
              ),
            ),
          ),
  );
}
