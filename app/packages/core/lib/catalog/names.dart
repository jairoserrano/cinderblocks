import 'dart:math' as math;

/// Reglas de los nombres de personaje: longitud, letras permitidas y filtro de palabras feas.
const nameMin = 2, nameMax = 14;

/// Solo se rechazan como palabra completa: "Penélope", "Vergara", "computadora" o "vehículo" son válidos.
final _words =
    ('puta puto putas putos putita putito culo culos culero culera pene penes verga vergas mierda mierdas teta tetas coño coños polla pollas '
            'marica maricas maricon maricona joder jodete follar carajo pinche mamada mamadas mamon huevon guevon hpta hdp pajero pajera sexo semen '
            'vagina porno nazi zorra perra puton putona ojete chocha concha idiota tonta tonto '
            'shit shitty ass arse cock dick dicks cunt cum tits boobs penis sex slut whore rape rapist fag nude nudes damn pussy bastard')
        .split(' ')
        .toSet();

/// Estas no aparecen dentro de palabras inocentes.
const _parts = [
  'mierda', 'pendej', 'cabron', 'putamadre', 'hijueput', 'hijoput', 'hijodeput', 'malparid', 'gonorrea', 'gilipoll', 'chingad', 'chingar', //
  'estupid', 'imbecil', 'maricon', 'prostitu', 'fuck', 'fck', 'bitch', 'nigger', 'nigga', 'asshole', 'bullshit', 'hitler', 'pornhub', 'whore',
];
const _digits = {'0': 'o', '3': 'e', '4': 'a', '5': 's', '7': 't', '8': 'b', '9': 'g'};

/// La ñ se conserva: "cono" y "coño" no son lo mismo.
const _accents = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', //
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ý': 'y', 'ÿ': 'y',
};
final _edgeDigits = RegExp(r'^\d+|\d+$'), _digit = RegExp(r'\d'), _repeated = RegExp(r'(.)\1{2,}'), _gap = RegExp(r'[\s_-]+');
final _allowed = RegExp(r'^[A-Za-zÀ-ÖØ-öø-ÿ0-9 _-]*$'), _anyLetter = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ0-9]');
final _camel = RegExp(r'([a-zß-öø-ÿ])([A-ZÀ-ÖØ-Þ])');

String _plain(String s) => s.toLowerCase().split('').map((c) => _accents[c] ?? c).join();

/// Lo que se lee al cambiar números por letras y quitar letras repetidas.
Set<String> _readings(String token) => {
  for (final t in [token, token.replaceAll(_edgeDigits, '')])
    for (final one in const ['i', 'l'])
      for (final v in [t.replaceAllMapped(_digit, (m) => m[0] == '1' ? one : _digits[m[0]] ?? m[0]!)]) ...[v, v.replaceAllMapped(_repeated, (m) => m[1]!)],
};

bool isBlockedName(String name) {
  List<String> split(String s) => _plain(s).split(_gap).where((t) => t.isNotEmpty).toList();
  final tokens = split(name), joined = tokens.join();
  // Letras o trozos separados: "p u t a", "mier-da".
  if (_readings(joined).any(_words.contains)) return true;
  return [
    ...tokens,
    if (tokens.every((t) => t.length == 1)) joined,
    ...split(name.replaceAllMapped(_camel, (m) => '${m[1]} ${m[2]}')),
  ].any((t) => _readings(t).any((v) => _words.contains(v) || _parts.any(v.contains)));
}

String cleanName(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Motivo por el que un nombre (ya limpio) no sirve, o null.
String? nameError(String name) {
  if (name.isEmpty) return 'Ponle un nombre a tu personaje.';
  if (!_allowed.hasMatch(name)) return 'Usa solo letras, números, espacios, _ y -.';
  if (!_anyLetter.hasMatch(name)) return 'Agrega alguna letra o número.';
  if (name.length < nameMin) return 'Muy corto: usa al menos $nameMin letras.';
  if (name.length > nameMax) return 'Muy largo: máximo $nameMax letras.';
  if (isBlockedName(name)) return 'Ese nombre no se puede usar. ¡Prueba con otro!';
  return null;
}

const _first = [
  'Chispa',
  'Nube',
  'Pixel',
  'Kiwi',
  'Cometa',
  'Mango',
  'Prisma',
  'Bruma',
  'Tinta',
  'Menta',
  'Panda',
  'Rayo',
  'Cubo',
  'Nutria',
  'Eco',
  'Zafiro',
  'Colibrí',
  'Lince', //
];
const _second = ['Turbo', 'Lila', 'Veloz', 'Zum', 'Pop', 'Nova', 'Bum', 'Azul', 'Zen', 'Ninja', 'Pirata', 'Lunar', 'Feroz', 'Ámbar', 'Max'];

String inventName(math.Random random, [String not = '']) {
  while (true) {
    final n = '${_first[random.nextInt(_first.length)]} ${_second[random.nextInt(_second.length)]}';
    if (n.length <= nameMax && n != not) return n;
  }
}
