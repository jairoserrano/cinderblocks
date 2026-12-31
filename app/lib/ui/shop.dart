import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/hud.dart';
import 'theme.dart';
import 'widgets.dart';

/// La moneda del juego, dibujada.
class CoinIcon extends StatelessWidget {
  const CoinIcon({this.size = 22, super.key});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: IriTheme.sun,
      shape: BoxShape.circle,
      border: Border.all(color: const Color(0xFFE39A12), width: size * 0.09),
    ),
    child: Icon(Icons.star_rounded, size: size * 0.66, color: Colors.white),
  );
}

/// Monedas en el bolsillo.
class CoinPill extends StatelessWidget {
  const CoinPill({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: UiScope.of(context).hud.coins,
    builder: (_, n, _) => Pill(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(mainAxisSize: MainAxisSize.min, children: [const CoinIcon(size: 24), const SizedBox(width: 7), Text('$n')]),
    ),
  );
}

/// La tienda de Don Caracol: a la izquierda el personaje se prueba la ropa, a la derecha se elige y se compra.
class ShopView extends StatefulWidget {
  const ShopView({required this.shelf, super.key});
  final Shelf shelf;
  @override
  State<ShopView> createState() => _ShopViewState();
}

class _ShopViewState extends State<ShopView> {
  late final _ui = UiScope.of(context);
  final _buy = FocusNode();

  @override
  void dispose() {
    _buy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final panel = math.min(box.maxWidth * 0.56, 500.0), free = Rect.fromLTWH(0, 0, box.maxWidth - panel, box.maxHeight);
      _ui.actions.setPreviewArea(free.deflate(box.maxHeight * 0.04), box.biggest);
      return FocusScope(
        autofocus: true,
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(behavior: HitTestBehavior.opaque, onHorizontalDragUpdate: (d) => _ui.actions.turnPreview(d.delta.dx * 0.012)),
            ),
            Container(
              width: panel,
              margin: const EdgeInsets.fromLTRB(0, 12, 12, 12),
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(color: Color(0xF5F7F3FF), borderRadius: BorderRadius.all(Radius.circular(26))),
              child: ValueListenableBuilder(valueListenable: _ui.hud.owned, builder: (_, owned, _) => _panel(owned)),
            ),
          ],
        ),
      );
    },
  );

  Widget _panel(Set<String> owned) {
    final shelf = widget.shelf, trying = shelf.trying;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Don Caracol', style: IriTheme.text.copyWith(fontSize: 24))),
            const CoinPill(),
            const SizedBox(width: 10),
            IriButton(onPressed: _ui.actions.closeShop, padding: const EdgeInsets.all(6), label: 'Salir', child: const Icon(Icons.close_rounded)),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 66,
          child: Text(
            trying?.note ?? shelf.hello,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: IriTheme.text.copyWith(fontSize: 15, fontWeight: FontWeight.w500),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(6),
            children: [
              for (final (i, p) in shelf.packs.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _card(p, first: i == 0, owned: owned.contains(p.id)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _action(trying, owned),
      ],
    );
  }

  /// Seleccionarlo ya lo prueba; pulsarlo lleva al botón de comprar.
  Widget _card(Pack p, {required bool first, required bool owned}) => IriButton(
    autofocus: first,
    selected: widget.shelf.trying == p,
    onFocus: () => _ui.actions.tryOn(p),
    onPressed: () {
      _ui.actions.tryOn(p);
      _buy.requestFocus();
    },
    child: Row(
      children: [
        for (final c in [p.look.backColor, p.look.shirtColor, p.look.pantsColor]) Container(width: 13, height: 38, color: Color(0xFF000000 | c)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.label),
              Text(p.like, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        if (owned) const Icon(Icons.check_circle_rounded, color: Color(0xFF1FA971)) else ...[const CoinIcon(), const SizedBox(width: 6), Text('${p.price}')],
      ],
    ),
  );

  Widget _action(Pack? p, Set<String> owned) => ValueListenableBuilder(
    valueListenable: _ui.hud.coins,
    builder: (_, purse, _) {
      final mine = p != null && owned.contains(p.id), short = p == null ? 0 : p.price - purse;
      return IriButton(
        focusNode: _buy,
        color: IriTheme.sun,
        onPressed: p == null || !mine && short > 0 ? null : (mine ? _ui.actions.wearPack : _ui.actions.buyPack),
        child: Center(
          child: Text(switch (p) {
            null => 'Elige algo para probártelo',
            _ when mine => 'Salir con esto puesto',
            _ when short > 0 => short == 1 ? 'Te falta 1 moneda' : 'Te faltan $short monedas',
            _ => 'Comprar por ${p.price} monedas',
          }),
        ),
      );
    },
  );
}
