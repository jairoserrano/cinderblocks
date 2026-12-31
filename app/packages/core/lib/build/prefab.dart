/// Casa lista para poner (assets/world/prefabs.json, generado por tools/content). Coordenadas desde la esquina mínima.
class Prefab {
  const Prefab({
    required this.id,
    required this.label,
    required this.description,
    required this.w,
    required this.h,
    required this.d,
    required this.blocks,
    required this.furniture,
  });
  final String id, label, description;
  final int w, h, d;
  final List<({int x, int y, int z, String id, int rot})> blocks;
  final List<({String id, double x, double y, double z, int rot, int? color})> furniture;

  /// Los bloques van en una lista plana [x, y, z, nombre, giro, …] con los nombres aparte.
  static List<Prefab> listFromJson(Object? json) => [
    for (final p in (json as List).cast<Map<String, Object?>>())
      Prefab(
        id: p['id'] as String,
        label: p['label'] as String,
        description: p['desc'] as String,
        w: p['w'] as int,
        h: p['h'] as int,
        d: p['d'] as int,
        blocks: _blocks((p['names'] as List).cast<String>(), (p['blocks'] as List).cast<int>()),
        furniture: [
          for (final f in (p['furniture'] as List).cast<List<Object?>>())
            (
              id: f[0] as String,
              x: (f[1] as num).toDouble(),
              y: (f[2] as num).toDouble(),
              z: (f[3] as num).toDouble(),
              rot: f[4] as int,
              color: f.length > 5 ? f[5] as int? : null,
            ),
        ],
      ),
  ];

  static List<({int x, int y, int z, String id, int rot})> _blocks(List<String> names, List<int> flat) => [
    for (var i = 0; i + 4 < flat.length; i += 5) (x: flat[i], y: flat[i + 1], z: flat[i + 2], id: names[flat[i + 3]], rot: flat[i + 4]),
  ];
}
