import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../game/hud.dart';
import 'theme.dart';
import 'widgets.dart';

/// Jugar con quien esté en la misma red: abrir la isla propia, entrar en otra y ver quién está.
class TogetherPanel extends StatefulWidget {
  const TogetherPanel({required this.onClose, super.key});
  final VoidCallback onClose;
  @override
  State<TogetherPanel> createState() => _TogetherPanelState();
}

class _TogetherPanelState extends State<TogetherPanel> {
  late final _ui = UiScope.of(context);
  ValueNotifier<TogetherView>? _view;

  /// A quién se preguntó si sacar: se pide dos veces.
  int? _sure;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _view = _ui.hud.together..addListener(_lookAgain);
      _lookAgain();
    });
  }

  /// Mientras se ve la lista se busca, también al volver de otra isla o al cerrar la propia.
  void _lookAgain() {
    if (_view?.value.phase == LanPhase.off) scheduleMicrotask(() => mounted ? _ui.actions.searchIslands(true) : null);
  }

  @override
  void dispose() {
    // La interfaz se está desmontando: el aviso al marcador espera.
    final a = _ui.actions;
    _view?.removeListener(_lookAgain);
    WidgetsBinding.instance.addPostFrameCallback((_) => a.searchIslands(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _ui.hud.together,
    builder: (_, t, _) => Panel(
      title: switch (t.phase) {
        LanPhase.hosting => 'Tu isla está abierta',
        LanPhase.visiting || LanPhase.joining when t.host != null => 'La isla de ${t.host}',
        _ => 'Jugar juntos',
      },
      width: 600,
      onClose: widget.onClose,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (t.note case final note?) _text(note, strong: true),
            ...switch (t.phase) {
              LanPhase.hosting => _hosting(t),
              LanPhase.visiting => _visiting(t),
              LanPhase.joining => [_waiting('Entrando…')],
              _ => _lobby(t),
            },
          ],
        ),
      ),
    ),
  );

  Widget _text(String text, {bool strong = false}) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
    child: Text(text, style: IriTheme.text.copyWith(fontSize: 16, fontWeight: strong ? FontWeight.w600 : FontWeight.w500)),
  );

  Widget _waiting(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3, color: IriTheme.grape)),
        const SizedBox(width: 12),
        Text(text, style: IriTheme.text),
      ],
    ),
  );

  Widget _row(IconData icon, String text, VoidCallback? f, {bool first = false, Color color = IriTheme.paper, String? detail, Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 10),
    child: IriButton(
      autofocus: first,
      color: color,
      onPressed: f,
      child: Row(
        children: [
          Icon(icon, color: IriTheme.grape),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
          if (detail != null) Text(detail, style: IriTheme.text.copyWith(fontSize: 14, fontWeight: FontWeight.w500)),
        ],
      ),
    ),
  );

  List<Widget> _lobby(TogetherView t) => [
    _row(Icons.door_front_door_rounded, 'Abrir mi isla', _ui.actions.openIsland, first: true, color: IriTheme.sun, detail: 'para que vengan'),
    for (final i in t.islands)
      _row(
        Icons.sailing_rounded,
        'Ir a la isla de ${i.name}',
        i.full || !i.sameVersion ? null : () => _ui.actions.joinIsland(i.key),
        key: ValueKey(i.key),
        detail: !i.sameVersion
            ? 'tiene otra versión del juego'
            : i.full
            ? 'está llena'
            : i.players == 1
            ? '1 jugando'
            : '${i.players} jugando',
      ),
    if (t.islands.isEmpty) _waiting('Buscando islas en esta red…'),
    _text('Vale cualquier aparato: tele, teléfono o computador, todos en la misma red de casa. En uno se abre la isla; en los demás aparece en esta lista.'),
  ];

  List<Widget> _mates(TogetherView t, {required bool mine}) => [
    for (final (i, m) in t.mates.indexed)
      Row(
        key: ValueKey('amistad ${m.id}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _row(
              Icons.directions_run_rounded,
              'Ir con ${m.name}',
              () {
                widget.onClose();
                _ui.actions.goTo(m.id);
              },
              first: i == 0,
              detail: m.place,
            ),
          ),
          if (mine) ...[
            const SizedBox(width: 22),
            IriButton(
              color: _sure == m.id ? IriTheme.rose : IriTheme.paper,
              onPressed: () {
                if (_sure == m.id) _ui.actions.expel(m.id);
                setState(() => _sure = _sure == m.id ? null : m.id);
              },
              child: Text(_sure == m.id ? '¿De verdad?' : 'Sacar'),
            ),
          ],
        ],
      ),
  ];

  List<Widget> _hosting(TogetherView t) => [
    if (t.mates.isEmpty) ...[
      _waiting('Esperando a que alguien venga…'),
      _text('En el otro aparato: Menú, Jugar juntos, y elegir tu isla. Puedes seguir jugando mientras tanto.'),
    ],
    ..._mates(t, mine: true),
    _row(
      t.canBuild ? Icons.construction_rounded : Icons.visibility_rounded,
      t.canBuild ? 'Las visitas pueden construir' : 'Las visitas solo miran',
      () => _ui.actions.letBuild(!t.canBuild),
      first: t.mates.isEmpty,
    ),
    _row(Icons.lock_rounded, 'Cerrar mi isla', _ui.actions.leaveIsland),
  ];

  List<Widget> _visiting(TogetherView t) => [
    ..._mates(t, mine: false),
    if (!t.canBuild) _text('En esta isla las visitas solo miran.'),
    _row(Icons.home_rounded, 'Volver a mi isla', _ui.actions.leaveIsland, first: t.mates.isEmpty),
  ];
}
