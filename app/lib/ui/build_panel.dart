import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:cinderblocks_core/story/script.dart' show QuestId;
import 'package:material_ui/material_ui.dart';

import '../game/hud.dart';
import '../game/input_mode.dart';
import 'theme.dart';
import 'widgets.dart';

/// Miniatura de una herramienta.
class ToolIcon extends StatelessWidget {
  const ToolIcon(this.tool, {this.size = 44, super.key});
  final Tool tool;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: switch (tool) {
      BlockTool(:final id) => Image.asset('assets/thumbs/blocks/$id.webp', filterQuality: FilterQuality.medium),
      FurnitureTool(:final id, :final color) => Stack(
        alignment: Alignment.bottomRight,
        children: [
          Center(child: Image.asset('assets/thumbs/$id.webp', filterQuality: FilterQuality.medium)),
          if (color != furnitureById[id]!.color)
            Container(
              width: size * 0.3,
              height: size * 0.3,
              decoration: BoxDecoration(
                color: Color(0xFF000000 | color),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
        ],
      ),
      RemoveTool() => Icon(Icons.delete_outline_rounded, size: size * 0.72, color: IriTheme.rose),
    },
  );
}

/// Piezas a mano: las últimas elegidas. Guarda en qué hueco está cada una para que no salten de sitio.
class ToolBelt extends ChangeNotifier {
  ToolBelt(this._actions);
  final GameActions _actions;
  static const size = 8;
  final tools = <Tool>[
    for (final id in ['planks', 'brick', 'roof_red', 'glass', 'stone', 'grass']) BlockTool(id),
    FurnitureTool('door', furnitureById['door']!.color),
    FurnitureTool('sofa', furnitureById['sofa']!.color),
  ];
  int _slot = 0;
  Tool _last = const BlockTool('planks');

  void pick(Tool t) {
    if (t is! RemoveTool) {
      final at = tools.indexOf(t);
      if (at >= 0) {
        _slot = at;
      } else {
        // Entra en el hueco siguiente al usado, así las recién elegidas se van juntando.
        _slot = (_slot + 1) % size;
        tools[_slot] = t;
      }
      _last = t;
    }
    _actions.pickTool(t);
    notifyListeners();
  }

  void pickSlot(int i) => i < tools.length ? pick(tools[i]) : null;
  void step(int by) => pick(tools[(_slot + by) % size]);
  void toggleRemove(Tool now) => pick(now is RemoveTool ? _last : const RemoveTool());
}

/// Barra inferior mientras se construye.
class BuildBar extends StatelessWidget {
  const BuildBar({required this.view, required this.belt, required this.onOpenAll, super.key});
  final BuildView view;
  final ToolBelt belt;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) {
    final ui = UiScope.of(context), a = ui.actions;
    Widget icon(IconData i, String label, VoidCallback? f, {bool selected = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: IriButton(focusable: false, onPressed: f, selected: selected, padding: const EdgeInsets.all(7), radius: 13, label: label, child: Icon(i)),
    );
    return ValueListenableBuilder(
      valueListenable: ui.controls.mode,
      builder: (_, mode, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _hint(mode),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: const BoxDecoration(color: Color(0xCCFFFFFF), borderRadius: BorderRadius.all(Radius.circular(20))),
              child: ListenableBuilder(
                listenable: belt,
                builder: (_, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final t in belt.tools)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: IriButton(
                          focusable: false,
                          selected: t == view.tool,
                          onPressed: () => belt.pick(t),
                          padding: const EdgeInsets.all(3),
                          radius: 13,
                          label: 'Pieza',
                          child: ToolIcon(t, size: 36),
                        ),
                      ),
                    if (mode != InputMode.remote) ...[
                      icon(Icons.apps_rounded, 'Todas las piezas', onOpenAll),
                      icon(Icons.delete_outline_rounded, 'Quitar', () => belt.toggleRemove(view.tool), selected: view.tool is RemoveTool),
                      icon(Icons.rotate_90_degrees_cw_rounded, 'Girar', a.rotatePiece),
                      icon(Icons.undo_rounded, 'Deshacer', view.canUndo ? a.undo : null),
                      icon(Icons.check_rounded, 'Terminar', () => a.setBuilding(false)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hint(InputMode mode) => Pill(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
    child: Text(switch (mode) {
      InputMode.remote => 'Flechas: mover   ·   OK: ${view.tool is RemoveTool ? 'quitar' : 'poner'}   ·   Volver: piezas',
      InputMode.gamepad => 'RT o X: poner   ·   LT: quitar   ·   ↓: borrador   ·   LB / RB: pieza   ·   ↑: todas   ·   B: terminar',
      InputMode.touch => 'Toca donde quieras poner la pieza',
      InputMode.keyboard => 'Clic: poner   ·   Clic derecho: quitar   ·   R: girar   ·   I: piezas   ·   B: terminar',
    }, style: IriTheme.text.copyWith(fontSize: 14)),
  );
}

enum _Page { blocks, furniture, houses }

/// Todas las piezas. Es también el menú de construcción del control de la tele, así que incluye las herramientas.
class PalettePanel extends StatefulWidget {
  const PalettePanel({required this.belt, required this.onClose, super.key});
  final ToolBelt belt;
  final VoidCallback onClose;
  @override
  State<PalettePanel> createState() => _PalettePanelState();
}

class _PalettePanelState extends State<PalettePanel> {
  static _Page _page = _Page.blocks;
  static BlockCategory _blocks = BlockCategory.casa;
  static FurnitureCategory _rooms = FurnitureCategory.sala;

  /// Color para los muebles; null = el suyo.
  static int? _tint;
  Object? _sure;
  late final _ui = UiScope.of(context);

  void _pick(Tool t) {
    widget.belt.pick(t);
    widget.onClose();
  }

  void _then(VoidCallback f) {
    f();
    widget.onClose();
  }

  /// Lo que reemplaza la parcela se pide dos veces.
  void _confirm(Object what, VoidCallback f) => _sure == what ? _then(f) : setState(() => _sure = what);

  @override
  Widget build(BuildContext context) => Panel(
    title: 'Construir',
    width: 860,
    onClose: widget.onClose,
    actions: [
      if (_ui.hud.build.value case final b?)
        Text('${b.blocks} bloques · ${b.furniture} muebles', style: IriTheme.text.copyWith(fontSize: 14, color: const Color(0xFF7A7396))),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ButtonStrip([
          for (final (p, icon, label) in const [
            (_Page.blocks, Icons.view_in_ar_rounded, 'Bloques'),
            (_Page.furniture, Icons.chair_rounded, 'Muebles'),
            (_Page.houses, Icons.home_rounded, 'Casas'),
          ])
            // De visita no se cambia la casa entera de nadie.
            if (p != _Page.houses || _ui.hud.together.value.phase != LanPhase.visiting)
              IriButton(autofocus: p == _page, selected: p == _page, onPressed: () => setState(() => _page = p), child: Tagged(icon, label)),
          _tool(Icons.delete_outline_rounded, 'Quitar', () => _pick(const RemoveTool())),
          _tool(Icons.rotate_90_degrees_cw_rounded, 'Girar pieza', () => _then(_ui.actions.rotatePiece)),
          if (_ui.controls.mode.value == InputMode.remote) _tool(Icons.threesixty_rounded, 'Girar vista', () => _then(_ui.actions.turnView)),
          _tool(Icons.undo_rounded, 'Deshacer', _ui.hud.build.value?.canUndo ?? false ? () => _then(_ui.actions.undo) : null),
          _tool(Icons.check_rounded, 'Terminar', () => _then(() => _ui.actions.setBuilding(false))),
        ]),
        const SizedBox(height: 8),
        ...switch (_page == _Page.houses && _ui.hud.together.value.phase == LanPhase.visiting ? _Page.blocks : _page) {
          _Page.blocks => _blockPage(),
          _Page.furniture => _furniturePage(),
          _Page.houses => _housePage(),
        },
      ],
    ),
  );

  Widget _tool(IconData icon, String label, VoidCallback? f) =>
      IriButton(onPressed: f, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: Tagged(icon, label));

  Widget _tabs<T extends Enum>(List<T> all, T now, String Function(T) label, void Function(T) pick) => ButtonStrip([
    for (final c in all)
      IriButton(
        selected: c == now,
        onPressed: () => setState(() => pick(c)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Text(label(c)),
      ),
  ]);

  Widget _grid(List<Widget> children) => Flexible(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(6),
      child: Wrap(spacing: 10, runSpacing: 10, children: children),
    ),
  );

  Widget _piece(Tool tool, String label, {String? locked}) => IriButton(
    onPressed: locked == null ? () => _pick(tool) : () => _ui.hud.toasts.add('Se consigue con la misión "$locked".'),
    padding: const EdgeInsets.all(6),
    label: label,
    child: SizedBox(
      width: 92,
      child: Column(
        children: [
          locked == null ? ToolIcon(tool, size: 58) : const SizedBox.square(dimension: 58, child: Icon(Icons.lock_rounded, size: 34)),
          SizedBox(
            height: 32,
            child: Center(
              child: Text(label, maxLines: 2, textAlign: TextAlign.center, style: IriTheme.text.copyWith(fontSize: 13, height: 1.15)),
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _blockPage() => [
    _tabs(BlockCategory.values, _blocks, (c) => c.label, (c) => _blocks = c),
    _grid([
      for (final b in blocks)
        if (b.category == _blocks) _piece(BlockTool(b.id), b.label),
    ]),
  ];

  List<Widget> _furniturePage() => [
    _tabs(FurnitureCategory.values, _rooms, (c) => c.label, (c) => _rooms = c),
    ButtonStrip([
      IriButton(
        selected: _tint == null,
        onPressed: () => setState(() => _tint = null),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: const Text('Su color'),
      ),
      for (final c in colors) Swatch(rgb: c, selected: _tint == c, onPressed: () => setState(() => _tint = c)),
    ]),
    _grid([
      for (final f in furniture)
        if (f.category == _rooms)
          _piece(
            FurnitureTool(f.id, _tint ?? f.color),
            f.label,
            locked: f.unlock == null || _ui.hud.unlocked.value.contains(f.id) ? null : QuestId.parse(f.unlock)?.title,
          ),
    ]),
  ];

  List<Widget> _housePage() => [
    _grid([
      for (final p in _ui.actions.prefabs)
        IriButton(
          onPressed: () => _confirm(p.id, () => _ui.actions.placePrefab(p.id)),
          color: _sure == p.id ? IriTheme.sun : IriTheme.paper,
          child: SizedBox(
            width: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.label),
                Text(
                  _sure == p.id ? 'Reemplaza lo que hay en tu parcela. ¿Segura? Pulsa otra vez.' : p.description,
                  style: IriTheme.text.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      IriButton(
        onPressed: () => _confirm('vaciar', _ui.actions.clearLot),
        color: _sure == 'vaciar' ? IriTheme.rose : IriTheme.paper,
        child: SizedBox(width: 220, child: Text(_sure == 'vaciar' ? 'Se borra todo lo de tu parcela. Pulsa otra vez para confirmar.' : 'Vaciar mi parcela')),
      ),
    ]),
  ];
}
