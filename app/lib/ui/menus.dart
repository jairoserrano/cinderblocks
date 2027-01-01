import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'widgets.dart';

const _emotes = {
  Emote.wave: ('Saludar', Icons.waving_hand_rounded),
  Emote.dance: ('Bailar', Icons.music_note_rounded),
  Emote.jump: ('Brincar', Icons.celebration_rounded),
  Emote.spin: ('Girar', Icons.cyclone_rounded),
};

class PausePanel extends StatelessWidget {
  const PausePanel({
    required this.onClose,
    required this.onQuests,
    required this.onRename,
    required this.onKittens,
    required this.onTravel,
    required this.onMounts,
    required this.onTogether,
    super.key,
  });
  final VoidCallback onClose, onQuests, onRename, onKittens, onTravel, onMounts, onTogether;

  @override
  Widget build(BuildContext context) {
    final ui = UiScope.of(context), a = ui.actions;
    void then(VoidCallback f) {
      onClose();
      f();
    }

    Widget item(IconData icon, String text, VoidCallback f, {bool first = false, Color color = IriTheme.paper}) => SizedBox(
      width: 214,
      child: IriButton(
        autofocus: first,
        color: color,
        onPressed: f,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Tagged(icon, text),
      ),
    );
    return Panel(
      title: 'Pausa',
      width: 510,
      onClose: onClose,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                item(Icons.play_arrow_rounded, 'Seguir jugando', onClose, first: true, color: IriTheme.sun),
                item(Icons.construction_rounded, 'Construir', () => then(() => a.setBuilding(true))),
                item(Icons.flag_rounded, 'Misiones', onQuests),
                if (a.canPlayTogether) item(Icons.groups_rounded, 'Jugar juntos', onTogether),
                // Aparecen con la aventura.
                if (ui.hud.album.value.isNotEmpty) ...[item(Icons.pets_rounded, 'Gatitos', onKittens), item(Icons.public_rounded, 'Viajar', onTravel)],
                if (ui.hud.mounts.value.isNotEmpty) item(Icons.cruelty_free_rounded, 'Monturas', onMounts),
                if (ui.hud.gear.value.any)
                  ValueListenableBuilder(
                    valueListenable: ui.hud.gear,
                    builder: (_, g, _) => item(
                      g.shown ? Icons.shield_rounded : Icons.shield_outlined,
                      g.shown ? 'Equipo a la vista' : 'Equipo guardado',
                      () => a.showGear(!g.shown),
                    ),
                  ),
                item(Icons.face_rounded, 'Cambiar personaje', () => then(a.openCreator)),
                item(Icons.edit_rounded, 'Cambiar nombre', onRename),
                item(Icons.auto_stories_rounded, 'Ver la historia', () => then(a.replayIntro)),
                ValueListenableBuilder(
                  valueListenable: ui.hud.music,
                  builder: (_, on, _) =>
                      item(on ? Icons.music_note_rounded : Icons.music_off_rounded, on ? 'Música encendida' : 'Música apagada', () => a.setMusic(!on)),
                ),
                ValueListenableBuilder(
                  valueListenable: ui.hud.muted,
                  builder: (_, muted, _) => item(
                    muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    muted ? 'Sonidos apagados' : 'Sonidos encendidos',
                    () => a.setMuted(!muted),
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(2, 16, 0, 8),
              child: Text('Gestos', style: IriTheme.text),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [for (final e in _emotes.entries) IriButton(onPressed: () => then(() => a.emote(e.key)), child: Tagged(e.value.$2, e.value.$1))],
            ),
          ],
        ),
      ),
    );
  }
}

class QuestsPanel extends StatelessWidget {
  const QuestsPanel({required this.onClose, super.key});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final hud = UiScope.of(context).hud, now = hud.quest.value?.id;
    // La actual primero, luego las abiertas y al final las cumplidas.
    int order(QuestView q) => q.id == now ? 0 : (q.done ? 2 : 1);
    final quests = [...hud.quests.value]..sort((a, b) => order(a) - order(b));
    return Panel(
      title: 'Misiones',
      width: 620,
      onClose: onClose,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(5),
        children: [
          for (final (i, q) in quests.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              // Son botones solo para poder recorrer la lista con el mando.
              child: IriButton(
                autofocus: i == 0,
                onPressed: () {},
                child: Row(
                  children: [
                    Icon(q.done ? Icons.check_circle_rounded : Icons.flag_rounded, color: q.done ? const Color(0xFF1FA971) : IriTheme.grape),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(q.title),
                          if (!q.done) Text(q.hint, style: IriTheme.text.copyWith(fontSize: 14, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                    if (q.goal != null) Text('${q.value} / ${q.goal}'),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
