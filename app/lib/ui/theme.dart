import 'package:material_ui/material_ui.dart';

/// Colores y formas de la interfaz, en un solo sitio.
abstract final class IriTheme {
  static const ink = Color(0xFF2A2150), paper = Color(0xF2FFFFFF), grape = Color(0xFF6C4DF6), sun = Color(0xFFFFC72E), rose = Color(0xFFFF5D8F);
  static const radius = BorderRadius.all(Radius.circular(18));
  static const text = TextStyle(fontFamily: 'Fredoka', color: ink, fontSize: 18, fontWeight: FontWeight.w600);

  static ThemeData get theme => ThemeData(
    fontFamily: 'Fredoka',
    colorScheme: ColorScheme.fromSeed(seedColor: grape),
  );
}

/// Tarjeta blanca redondeada: la base de avisos, contadores y paneles.
class Pill extends StatelessWidget {
  const Pill({required this.child, this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 9), super.key});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: IriTheme.paper,
      borderRadius: IriTheme.radius,
      boxShadow: [BoxShadow(color: Color(0x332A2150), offset: Offset(0, 3))],
    ),
    child: Padding(
      padding: padding,
      child: DefaultTextStyle(style: IriTheme.text, child: child),
    ),
  );
}
