import '../catalog/furniture.dart';

/// Caja relativa al origen del mueble sin girar: x0, y0, z0, x1, y1, z1.
typedef BoxSpec = (double, double, double, double, double, double);

/// Superficie donde apoyar cosas: altura, x0, z0, x1, z1.
typedef TopSpec = (double, double, double, double, double);

/// Punto donde se apoya el cuerpo.
typedef SeatSpec = ({double x, double y, double z});

/// Luz de un mueble encendido, delante de él a [z] metros. [intensity] y [range] como las luces puntuales del motor.
class LampSpec {
  const LampSpec(this.y, this.z, this.color, this.intensity, this.range);
  final double y, z, intensity, range;

  /// 0xRRGGBB.
  final int color;
}

/// Volúmenes de un mueble. En los atravesables, [boxes] es solo lo que se puede señalar.
class FurnitureShape {
  const FurnitureShape(this.boxes, {this.tops = const [], this.seats = const [], this.light});
  final List<BoxSpec> boxes;
  final List<TopSpec> tops;
  final List<SeatSpec> seats;
  final LampSpec? light;
}

/// Puerta abierta: ni marco ni hoja estorban, pero se pueden señalar. La hoja depende del lado hacia el que se abrió.
const doorFrame = <BoxSpec>[(-0.5, 0, -0.18, -0.43, 2, 0.18), (0.43, 0, -0.18, 0.5, 2, 0.18)];
const doorLeafFront = (-0.47, 0.0, 0.05, -0.37, 1.92, 0.84), doorLeafBack = (-0.47, 0.0, -0.84, -0.37, 1.92, -0.05);

/// Columpio: altura del eje y largo de las cuerdas.
const swingPivot = 2.1, swingRope = 1.6;

BoxSpec fullBox(FurnitureDef d) => (-d.w / 2, 0, -d.d / 2, d.w / 2, d.h, d.d / 2);

const _warm = 0xffc27a;

List<BoxSpec> _legs(double x, double z, double w, double h) => [
  (-x, 0, -z, w - x, h, w - z),
  (x - w, 0, -z, x, h, w - z),
  (-x, 0, z - w, w - x, h, z),
  (x - w, 0, z - w, x, h, z),
];

/// Los que faltan aquí ocupan su caja completa.
final furnitureShapes = <String, FurnitureShape>{
  for (final d in furniture) d.id: FurnitureShape([fullBox(d)]),
  'bookshelf': _box('bookshelf', (2, -0.5, -0.25, 0.5, 0.25)),
  'wardrobe': _box('wardrobe', (1.97, -0.75, -0.25, 0.75, 0.25)),
  'nightstand': _box('nightstand', (0.5, -0.25, -0.25, 0.25, 0.25)),
  'fish_tank': _box('fish_tank', (0.8, -0.5, -0.25, 0.5, 0.25)),
  'door': const FurnitureShape([(-0.5, 0, -0.1, 0.5, 2, 0.1)]),
  'sofa': const FurnitureShape(
    [(-1, 0, -0.5, 1, 0.48, 0.5), (-1, 0.48, -0.5, 1, 0.97, -0.2), (-1, 0.48, -0.2, -0.74, 0.64, 0.5), (0.74, 0.48, -0.2, 1, 0.64, 0.5)],
    tops: [(0.48, -0.74, -0.2, 0.74, 0.5)],
    seats: [(x: -0.37, y: 0.48, z: 0.1), (x: 0.37, y: 0.48, z: 0.1)],
  ),
  'armchair': const FurnitureShape(
    [(-0.5, 0, -0.5, 0.5, 0.48, 0.48), (-0.5, 0.48, -0.5, 0.5, 1, -0.18), (-0.5, 0.48, -0.18, -0.28, 0.61, 0.48), (0.28, 0.48, -0.18, 0.5, 0.61, 0.48)],
    tops: [(0.48, -0.28, -0.18, 0.28, 0.48)],
    seats: [(x: 0, y: 0.48, z: 0.12)],
  ),
  'coffee_table': const FurnitureShape([(-0.75, 0, -0.5, 0.75, 0.5, 0.5)], tops: [(0.5, -0.75, -0.5, 0.75, 0.5)]),
  'tv': const FurnitureShape([(-1, 0, -0.25, 1, 0.48, 0.25), (-0.97, 0.48, -0.1, 0.97, 1.5, 0.06)], light: LampSpec(1, 0.45, 0x8fc4ff, 1.6, 5)),
  'fireplace': const FurnitureShape([
    (-1, 0, -0.5, 1, 1.31, 0.35),
    (-1, 0, 0.35, 1, 0.1, 0.5),
    (-0.65, 1.31, -0.5, 0.65, 2, 0.1),
  ], light: LampSpec(0.5, 0.35, 0xff9a4a, 5, 7)),
  'piano': const FurnitureShape(
    [(-0.75, 0, -0.5, 0.75, 1.18, -0.04), (-0.75, 0, -0.04, 0.75, 0.74, 0.23), (-0.17, 0, 0.23, 0.17, 0.48, 0.5)],
    tops: [(1.18, -0.75, -0.5, 0.75, -0.04)],
  ),
  'floor_lamp': const FurnitureShape([(-0.2, 0, -0.2, 0.2, 1.8, 0.2)], light: LampSpec(1.45, 0, _warm, 5, 8)),
  'bed_single': const FurnitureShape(
    [(-0.5, 0, -1, 0.5, 0.5, 1), (-0.5, 0.5, -1, 0.5, 0.95, -0.88)],
    tops: [(0.5, -0.5, -0.88, 0.5, 0.92)],
    seats: [(x: 0, y: 0.5, z: 0.03)],
  ),
  'bed_double': const FurnitureShape(
    [(-1, 0, -1, 1, 0.51, 1), (-1, 0.51, -1, 1, 1.19, -0.84)],
    tops: [(0.51, -1, -0.84, 1, 0.98)],
    seats: [(x: 0, y: 0.51, z: 0.05)],
  ),
  'bunk_bed': FurnitureShape(
    [const (-0.5, 0, -1, 0.5, 0.48, 1), const (-0.5, 1.16, -1, 0.5, 1.45, 1), ..._legs(0.5, 1, 0.1, 1.95)],
    tops: const [(0.48, -0.42, -0.9, 0.42, 0.9), (1.45, -0.42, -0.9, 0.42, 0.9)],
    seats: const [(x: 0, y: 0.48, z: 0)],
  ),
  'desk': const FurnitureShape(
    [(-0.75, 0.74, -0.25, 0.75, 0.8, 0.25), (0.28, 0, -0.24, 0.72, 0.74, 0.24), (-0.73, 0, -0.23, -0.65, 0.74, 0.23), (-0.65, 0.45, -0.24, 0.28, 0.74, 0.1)],
    tops: [(0.8, -0.75, -0.25, 0.75, 0.25)],
  ),
  'computer': const FurnitureShape([(-0.25, 0, -0.2, 0.25, 0.5, 0.15)]),
  'vanity': const FurnitureShape([(-0.5, 0, -0.25, 0.5, 0.74, 0.25), (-0.42, 0.74, -0.25, 0.42, 1.59, -0.15)], tops: [(0.74, -0.5, -0.15, 0.5, 0.25)]),
  'teddy': const FurnitureShape([(-0.22, 0, -0.17, 0.22, 0.58, 0.25)]),
  'table': FurnitureShape([const (-1, 0.63, -0.5, 1, 0.8, 0.5), ..._legs(0.88, 0.4, 0.12, 0.63)], tops: const [(0.8, -1, -0.5, 1, 0.5)]),
  'chair': const FurnitureShape(
    [(-0.25, 0, -0.25, 0.25, 0.5, 0.25), (-0.25, 0.5, -0.25, 0.25, 0.98, -0.19)],
    tops: [(0.5, -0.25, -0.19, 0.25, 0.25)],
    seats: [(x: 0, y: 0.5, z: 0.05)],
  ),
  'stove': const FurnitureShape([(-0.5, 0, -0.25, 0.5, 0.9, 0.25)]),
  'fridge': const FurnitureShape([(-0.5, 0, -0.25, 0.5, 1.96, 0.25)], tops: [(1.96, -0.5, -0.25, 0.5, 0.25)]),
  'sink_kitchen': const FurnitureShape([(-0.5, 0, -0.25, 0.5, 0.9, 0.25)]),
  'counter': const FurnitureShape([(-0.5, 0, -0.25, 0.5, 0.9, 0.25)], tops: [(0.9, -0.5, -0.25, 0.5, 0.25)]),
  'cake': const FurnitureShape([(-0.24, 0, -0.24, 0.24, 0.32, 0.24)]),
  'fruit_bowl': const FurnitureShape([(-0.24, 0, -0.24, 0.24, 0.26, 0.24)]),
  'toilet': const FurnitureShape([(-0.21, 0, -0.25, 0.21, 0.44, 0.25), (-0.25, 0.44, -0.25, 0.25, 0.96, -0.09)], seats: [(x: 0, y: 0.44, z: 0.09)]),
  'bathtub': const FurnitureShape([(-0.5, 0, -1, 0.5, 0.65, 1)], seats: [(x: 0, y: 0.36, z: -0.07)]),
  'shower': const FurnitureShape([
    (-0.5, 0, -0.5, 0.5, 2.18, -0.42),
    (-0.5, 0, -0.42, -0.46, 2, 0.42),
    (0.46, 0, -0.42, 0.5, 2, 0.42),
    (-0.5, 0, -0.42, 0.5, 0.07, 0.5),
  ]),
  'sink_bath': const FurnitureShape([(-0.25, 0, -0.25, 0.25, 0.87, 0.25)]),
  'mirror': const FurnitureShape([(-0.25, 0, -0.25, 0.25, 0.98, -0.17)]),
  'painting': const FurnitureShape([(-0.5, 0, -0.25, 0.5, 1, -0.17)]),
  'clock': const FurnitureShape([(-0.24, 0, -0.25, 0.24, 0.5, -0.17)]),
  'rug_round': const FurnitureShape([(-0.95, 0, -0.95, 0.95, 0.045, 0.95)]),
  'rug_rect': const FurnitureShape([(-1, 0, -0.75, 1, 0.045, 0.75)]),
  'plant': const FurnitureShape([(-0.2, 0, -0.2, 0.2, 0.88, 0.2)]),
  'table_lamp': const FurnitureShape([(-0.22, 0, -0.22, 0.22, 0.6, 0.22)], light: LampSpec(0.45, 0, _warm, 3.6, 6.5)),
  'garden_bench': const FurnitureShape(
    [(-0.75, 0, -0.25, 0.75, 0.49, 0.25), (-0.75, 0.49, -0.25, 0.75, 0.98, -0.14)],
    tops: [(0.49, -0.66, -0.14, 0.66, 0.25)],
    seats: [(x: -0.25, y: 0.49, z: 0.06), (x: 0.25, y: 0.49, z: 0.06)],
  ),
  'mailbox': const FurnitureShape([(-0.18, 0, -0.23, 0.2, 1.16, 0.22)]),
  'flower_pot': const FurnitureShape([(-0.2, 0, -0.2, 0.2, 0.55, 0.2)]),
  'fence': const FurnitureShape([(-0.5, 0, -0.07, 0.5, 1, 0.07)]),
  'swing': const FurnitureShape(
    [(-1, 0, -0.5, -0.78, 2.18, 0.5), (0.78, 0, -0.5, 1, 2.18, 0.5), (-0.78, 2.02, -0.08, 0.78, 2.18, 0.08), (-0.37, 0.42, -0.16, 0.37, 0.5, 0.16)],
    seats: [(x: 0, y: 0.5, z: 0)],
  ),
  'dog_house': const FurnitureShape([(-0.5, 0, -0.75, 0.5, 0.66, 0.75), (-0.36, 0.66, -0.74, 0.36, 0.93, 0.74), (-0.16, 0.93, -0.74, 0.16, 1.19, 0.74)]),
  'shell_lamp': const FurnitureShape([(-0.21, 0, -0.21, 0.21, 0.78, 0.22)], light: LampSpec(0.4, 0.1, 0xffb0a0, 3.4, 6)),
  'mushroom_stool': const FurnitureShape([(-0.25, 0, -0.25, 0.25, 0.55, 0.25)], seats: [(x: 0, y: 0.55, z: 0.03)]),
  'crystal_ball': const FurnitureShape([(-0.22, 0, -0.22, 0.22, 0.54, 0.22)], light: LampSpec(0.4, 0, 0xb48cff, 3.4, 6)),
  'cloud_bed': const FurnitureShape(
    [(-1, 0, -1, 1, 0.5, 1), (-0.95, 0.5, -1, 0.95, 0.99, -0.8)],
    tops: [(0.5, -0.85, -0.8, 0.85, 0.85)],
    seats: [(x: 0, y: 0.5, z: 0.03)],
  ),
  'star_trophy': const FurnitureShape([(-0.22, 0, -0.21, 0.22, 0.97, 0.21)]),
};

FurnitureShape _box(String id, TopSpec top) => FurnitureShape([fullBox(furnitureById[id]!)], tops: [top]);
