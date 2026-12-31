import 'package:flutter/services.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/hud.dart';
import 'theme.dart';
import 'widgets.dart';

/// Tira inferior con texto grande y botones: conversaciones e introducción.
class _Caption extends StatelessWidget {
  const _Caption({required this.title, this.subtitle, required this.text, required this.buttons, super.key});
  final String title, text;
  final String? subtitle;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: FocusScope(
      autofocus: true,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 760),
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        decoration: const BoxDecoration(color: Color(0xF7FFFFFF), borderRadius: BorderRadius.all(Radius.circular(24))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              children: [
                Text(title, style: IriTheme.text.copyWith(color: IriTheme.grape, fontSize: 20)),
                if (subtitle != null) Text(subtitle!, style: IriTheme.text.copyWith(color: const Color(0xFF7A7396), fontSize: 14)),
              ],
            ),
            const SizedBox(height: 6),
            Text(text, style: IriTheme.text.copyWith(fontSize: 18, height: 1.3, fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            Wrap(alignment: WrapAlignment.end, spacing: 10, runSpacing: 10, children: buttons),
          ],
        ),
      ),
    ),
  );
}

class DialogueView extends StatelessWidget {
  const DialogueView({required this.node, super.key});
  final DialogueNode node;

  @override
  Widget build(BuildContext context) {
    final go = UiScope.of(context).actions.answer, options = node.options;
    return CallbackShortcuts(
      bindings: {if (options.isEmpty) const SingleActivator(LogicalKeyboardKey.keyE, includeRepeats: false): () => go(0)},
      child: _Caption(
        // Con otra clave la selección vuelve al primer botón de la página nueva.
        key: ObjectKey(node),
        title: node.npc.name,
        subtitle: node.npc.role,
        text: node.text,
        buttons: options.isEmpty
            ? [IriButton(autofocus: true, onPressed: () => go(0), color: IriTheme.sun, child: const Text('Continuar'))]
            : [for (final (i, o) in options.indexed) IriButton(autofocus: i == 0, onPressed: () => go(i), child: Text(o))],
      ),
    );
  }
}

class IntroView extends StatelessWidget {
  const IntroView({required this.card, super.key});
  final IntroCard card;

  @override
  Widget build(BuildContext context) {
    final actions = UiScope.of(context).actions, last = card.index == card.total - 1;
    return _Caption(
      key: ValueKey(card.index),
      title: card.title,
      subtitle: '${card.index + 1} de ${card.total}',
      text: card.text,
      buttons: [
        if (!last) IriButton(onPressed: actions.skipIntro, child: const Text('Saltar')),
        IriButton(autofocus: true, onPressed: actions.nextIntro, color: IriTheme.sun, child: Text(last ? '¡A jugar!' : 'Siguiente')),
      ],
    );
  }
}
