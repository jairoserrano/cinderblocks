import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/input_mode.dart';
import 'letter_board.dart';
import 'theme.dart';
import 'widgets.dart';

/// Un color que se puede cambiar: su nombre, de qué paleta sale, cómo se lee y cómo se pone.
typedef _Paint = (String label, List<int> palette, int Function(AvatarLook) get, AvatarLook Function(AvatarLook, int) set);

/// Pestaña del creador. Añadir una parte del cuerpo es añadir una entrada a [_tabs].
class _Tab {
  const _Tab(this.label, this.icon, {this.options, this.get, this.set, this.paints = const []});
  final String label;
  final IconData icon;
  final Map<String, String>? options;
  final String Function(AvatarLook)? get;
  final AvatarLook Function(AvatarLook, String)? set;
  final List<_Paint> paints;
}

final _tabs = <_Tab>[
  const _Tab('Trajes', Icons.auto_awesome_rounded),
  _Tab(
    'Pelo',
    Icons.content_cut_rounded,
    options: hairs,
    get: (l) => l.hair,
    set: (l, v) => l.copyWith(hair: v),
    paints: [('Color', hairColors, (l) => l.hairColor, (l, c) => l.copyWith(hairColor: c))],
  ),
  _Tab(
    'Cara',
    Icons.sentiment_satisfied_alt_rounded,
    options: faces,
    get: (l) => l.face,
    set: (l, v) => l.copyWith(face: v),
    paints: [('Piel', skinColors, (l) => l.skinColor, (l, c) => l.copyWith(skinColor: c))],
  ),
  _Tab(
    'Ropa',
    Icons.checkroom_rounded,
    options: patterns,
    get: (l) => l.pattern,
    set: (l, v) => l.copyWith(pattern: v),
    paints: [
      ('Camiseta', colors, (l) => l.shirtColor, (l, c) => l.copyWith(shirtColor: c)),
      ('Dibujo', colors, (l) => l.shirtColor2, (l, c) => l.copyWith(shirtColor2: c)),
    ],
  ),
  _Tab(
    'Falda y pantalón',
    Icons.dry_cleaning_rounded,
    options: bottoms,
    get: (l) => l.bottom,
    set: (l, v) => l.copyWith(bottom: v),
    paints: [
      ('Color', colors, (l) => l.pantsColor, (l, c) => l.copyWith(pantsColor: c)),
      ('Zapatos', colors, (l) => l.shoesColor, (l, c) => l.copyWith(shoesColor: c)),
    ],
  ),
  _Tab(
    'Sombrero',
    Icons.star_rounded,
    options: hats,
    get: (l) => l.hat,
    set: (l, v) => l.copyWith(hat: v),
    paints: [('Color', colors, (l) => l.hatColor, (l, c) => l.copyWith(hatColor: c))],
  ),
  _Tab(
    'Gafas',
    Icons.remove_red_eye_rounded,
    options: glasses,
    get: (l) => l.glasses,
    set: (l, v) => l.copyWith(glasses: v),
    paints: [('Color', colors, (l) => l.glassesColor, (l, c) => l.copyWith(glassesColor: c))],
  ),
  _Tab(
    'Espalda',
    Icons.backpack_rounded,
    options: backs,
    get: (l) => l.back,
    set: (l, v) => l.copyWith(back: v),
    paints: [('Color', colors, (l) => l.backColor, (l, c) => l.copyWith(backColor: c))],
  ),
  const _Tab('Guardados', Icons.favorite_rounded),
];

/// Pantalla de personaje: a la izquierda se ve en la isla, a la derecha se cambia todo.
class CreatorView extends StatefulWidget {
  const CreatorView({required this.onRename, super.key});
  final VoidCallback onRename;
  @override
  State<CreatorView> createState() => _CreatorViewState();
}

class _CreatorViewState extends State<CreatorView> {
  final _random = math.Random();
  final _undo = <AvatarLook>[];
  int _tab = 0;
  late final _ui = UiScope.of(context);
  AvatarLook get _look => _ui.hud.look.value;
  Set<String> get _owned => _ui.hud.owned.value;

  void _change(AvatarLook next) {
    if (next == _look) return;
    setState(() => _undo.add(_look));
    if (_undo.length > 60) _undo.removeAt(0);
    _ui.actions.changeLook(next);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final panel = math.min(box.maxWidth * 0.62, 620.0), free = Rect.fromLTWH(0, 0, box.maxWidth - panel, box.maxHeight);
      _ui.actions.setPreviewArea(free.deflate(box.maxHeight * 0.04), box.biggest);
      return FocusScope(
        autofocus: true,
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (d) => _ui.actions.turnPreview(d.delta.dx * 0.012),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(padding: const EdgeInsets.all(12), child: _turnButtons()),
                ),
              ),
            ),
            Container(
              width: panel,
              margin: const EdgeInsets.fromLTRB(0, 12, 12, 12),
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(color: Color(0xF5F7F3FF), borderRadius: BorderRadius.all(Radius.circular(26))),
              child: ValueListenableBuilder(
                valueListenable: _ui.hud.look,
                builder: (_, look, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(look),
                    const SizedBox(height: 10),
                    _tabBar(),
                    const SizedBox(height: 10),
                    Expanded(child: _page(look)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _turnButtons() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (icon, d) in const [(Icons.rotate_left_rounded, -0.6), (Icons.rotate_right_rounded, 0.6)])
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: IriButton(onPressed: () => _ui.actions.turnPreview(d), padding: const EdgeInsets.all(8), label: 'Girar', child: Icon(icon)),
        ),
    ],
  );

  Widget _header(AvatarLook look) => Row(
    children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: IriButton(onPressed: widget.onRename, label: 'Cambiar nombre', child: Tagged(Icons.edit_rounded, look.name)),
        ),
      ),
      const SizedBox(width: 8),
      IriButton(
        onPressed: () => _change(surpriseLook(look, _random, _owned)),
        padding: const EdgeInsets.all(8),
        label: 'Sorpresa',
        child: const Icon(Icons.casino_rounded),
      ),
      const SizedBox(width: 8),
      IriButton(
        onPressed: _undo.isEmpty ? null : () => setState(() => _ui.actions.changeLook(_undo.removeLast().copyWith(name: look.name))),
        padding: const EdgeInsets.all(8),
        label: 'Deshacer',
        child: const Icon(Icons.undo_rounded),
      ),
      const SizedBox(width: 12),
      IriButton(autofocus: true, color: IriTheme.sun, onPressed: _ui.actions.play, child: const Tagged(Icons.play_arrow_rounded, '¡Jugar!')),
    ],
  );

  Widget _tabBar() => ButtonStrip([
    for (final (i, t) in _tabs.indexed)
      IriButton(
        selected: i == _tab,
        onPressed: () => setState(() => _tab = i),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Tagged(t.icon, t.label),
      ),
  ]);

  Widget _page(AvatarLook look) {
    final t = _tabs[_tab];
    return SingleChildScrollView(
      key: ValueKey(_tab),
      padding: const EdgeInsets.all(5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_tab == 0) ...[
            _wrap([
              for (final e in features.entries)
                IriButton(
                  selected: look.features == e.key,
                  onPressed: () => _change(_as(look, e.key)),
                  child: Tagged(e.key == 'strong' ? Icons.face_6_rounded : Icons.face_3_rounded, e.value),
                ),
            ]),
            const SizedBox(height: 14),
            _wrap([
              for (final s in skins) _outfit(s.label, s.look, () => _change(look.wearing(s.look))),
              for (final p in packs)
                if (_owned.contains(p.id)) _outfit(p.label, p.look.copyWith(hairColor: p.look.backColor), () => _change(look.dressed(p.look))),
            ]),
            if (_owned.length < packs.length)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  'Don Caracol vende más ropa. Busca monedas y visita su tienda en el pueblo y en cada mundo.',
                  style: IriTheme.text.copyWith(fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ),
          ],
          if (_tab == _tabs.length - 1) _wardrobe(look),
          if (t.options case final options?)
            _wrap([
              for (final e in options.entries)
                if (canWear(e.key, _owned)) IriButton(selected: t.get!(look) == e.key, onPressed: () => _change(t.set!(look, e.key)), child: Text(e.value)),
            ]),
          if (t.options == faces && look.isMan) ...[
            _title('Barba'),
            _wrap([
              for (final e in beards.entries)
                IriButton(
                  selected: look.beard == e.key,
                  onPressed: () => _change(look.copyWith(beard: e.key)),
                  child: Text(e.value),
                ),
            ]),
          ],
          for (final (label, palette, get, set) in t.paints) ...[
            _title(label),
            _wrap([for (final c in palette) Swatch(rgb: c, selected: get(look) == c, onPressed: () => _change(set(look, c)))]),
          ],
        ],
      ),
    );
  }

  /// Cambia de rasgos. Si todavía lleva un peinado o una falda del otro estilo, empieza por uno que le vaya; luego se cambia todo.
  AvatarLook _as(AvatarLook look, String id) {
    final next = look.copyWith(features: id);
    if (id == look.features) return look;
    if (!next.isMan) return next.copyWith(hair: boyHairs.contains(look.hair) ? 'hair_long' : null);
    return next.copyWith(hair: boyHairs.contains(look.hair) ? null : boyHairs.first, bottom: look.bottom.startsWith('skirt') ? 'pants' : null);
  }

  Widget _title(String label) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Text(label, style: IriTheme.text),
  );

  Widget _wrap(List<Widget> children) => Wrap(spacing: 10, runSpacing: 10, children: children);

  /// Traje como muestra de sus colores.
  Widget _outfit(String label, AvatarLook l, VoidCallback onPressed) => IriButton(
    onPressed: onPressed,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final c in [l.hairColor, l.shirtColor, l.pantsColor]) Container(width: 13, height: 26, color: Color(0xFF000000 | c)),
        const SizedBox(width: 10),
        Text(label),
      ],
    ),
  );

  Widget _wardrobe(AvatarLook look) => ValueListenableBuilder(
    valueListenable: _ui.hud.wardrobe,
    builder: (_, saved, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IriButton(
          color: IriTheme.sun,
          onPressed: saved.length >= SaveData.maxWardrobe || saved.contains(look) ? null : () => _ui.actions.changeWardrobe([...saved, look]),
          child: const Tagged(Icons.add_rounded, 'Guardar este personaje'),
        ),
        const SizedBox(height: 12),
        for (final s in saved)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _outfit(s.name, s, () => _change(s)),
                const SizedBox(width: 8),
                IriButton(
                  onPressed: () => _ui.actions.changeWardrobe([
                    for (final o in saved)
                      if (!identical(o, s)) o,
                  ]),
                  padding: const EdgeInsets.all(6),
                  label: 'Borrar ${s.name}',
                  child: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Cambiar el nombre, desde el creador o desde el menú.
class RenameView extends StatefulWidget {
  const RenameView({required this.onClose, super.key});
  final VoidCallback onClose;
  @override
  State<RenameView> createState() => _RenameViewState();
}

class _RenameViewState extends State<RenameView> {
  late final _ui = UiScope.of(context);
  late final _text = TextEditingController(text: _ui.hud.look.value.name);
  final _random = math.Random();
  String? _error;

  void _accept() {
    final name = cleanName(_text.text), error = nameError(name);
    if (error != null) return setState(() => _error = error);
    _ui.actions.changeLook(_ui.hud.look.value.copyWith(name: name));
    widget.onClose();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Con el control de la tele o un mando se escribe en el teclado de la pantalla; con teclado o dedo, en el campo de siempre.
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _ui.controls.mode,
    builder: (_, mode, _) {
      final board = mode == InputMode.remote || mode == InputMode.gamepad;
      return Panel(
        title: '¿Cómo se llama tu personaje?',
        width: board ? 620 : 460,
        onClose: widget.onClose,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              board ? LetterBoard(text: _text, maxLength: nameMax, onChanged: _clearError) : _field(),
              if (board && _error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: IriTheme.text.copyWith(color: IriTheme.rose)),
                ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                children: [
                  IriButton(
                    onPressed: () {
                      _text.text = inventName(_random, _text.text);
                      _clearError();
                    },
                    child: const Tagged(Icons.casino_rounded, 'Inventar'),
                  ),
                  IriButton(color: IriTheme.sun, onPressed: _accept, child: const Tagged(Icons.check_rounded, 'Listo')),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  void _clearError() => _error == null ? null : setState(() => _error = null);

  Widget _field() => TextField(
    controller: _text,
    autofocus: true,
    maxLength: nameMax,
    style: IriTheme.text.copyWith(fontSize: 22),
    textCapitalization: TextCapitalization.words,
    onChanged: (_) => _clearError(),
    onSubmitted: (_) => _accept(),
    decoration: InputDecoration(
      filled: true,
      fillColor: Colors.white,
      errorText: _error,
      helperText: 'Escribe el que quieras. Mejor no uses tu nombre completo real.',
      border: const OutlineInputBorder(borderRadius: IriTheme.radius),
    ),
  );
}
