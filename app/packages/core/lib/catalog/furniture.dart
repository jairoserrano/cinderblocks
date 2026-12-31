enum FurnitureCategory {
  sala('Sala'),
  dormitorio('Dormitorio'),
  cocina('Cocina'),
  bano('Baño'),
  deco('Decoración'),
  exterior('Exterior');

  const FurnitureCategory(this.label);
  final String label;
}

/// Qué pasa al usarlo: acomodarse, encender o apagar, abrir, o sonar.
enum FurnitureAction { sit, lie, toggle, door, play }

/// floor: en el suelo o sobre bloques. wall: espalda (−Z) contra un muro. top: cabe también sobre otros muebles.
enum Mount { floor, wall, top }

class FurnitureDef {
  const FurnitureDef(
    this.id,
    this.label,
    this.category,
    this.w,
    this.h,
    this.d,
    this.color, {
    this.mount = Mount.floor,
    this.soft = false,
    this.action,
    this.unlock,
  });
  final String id, label;
  final FurnitureCategory category;

  /// Ancho (X), alto y fondo (Z) en metros. Con rot 0 el frente mira a +Z.
  final double w, h, d;

  /// Color por defecto del material "Tint" (0xRRGGBB).
  final int color;
  final Mount mount;

  /// Se puede atravesar (alfombras, cuadros).
  final bool soft;
  final FurnitureAction? action;

  /// Misión que lo desbloquea.
  final String? unlock;

  double widthAt(int rot) => rot.isOdd ? d : w;
  double depthAt(int rot) => rot.isOdd ? w : d;
}

/// Los ids son los nombres de nodo en assets/models/furniture.glb y de miniatura en assets/thumbs.
const furniture = <FurnitureDef>[
  FurnitureDef('door', 'Puerta', FurnitureCategory.sala, 1, 2, 0.5, 0xFF8A3D, action: FurnitureAction.door),
  FurnitureDef('sofa', 'Sofá', FurnitureCategory.sala, 2, 1, 1, 0xFF6FB5, action: FurnitureAction.sit),
  FurnitureDef('armchair', 'Sillón', FurnitureCategory.sala, 1, 1, 1, 0x2ED3C6, action: FurnitureAction.sit),
  FurnitureDef('coffee_table', 'Mesa de centro', FurnitureCategory.sala, 1.5, 0.5, 1, 0x8A5A3C),
  FurnitureDef('tv', 'Televisor', FurnitureCategory.sala, 2, 1.5, 0.5, 0x5B6275, action: FurnitureAction.toggle),
  FurnitureDef('bookshelf', 'Librero', FurnitureCategory.sala, 1, 2, 0.5, 0x8A5A3C),
  FurnitureDef('fireplace', 'Chimenea', FurnitureCategory.sala, 2, 2, 1, 0xC9CED8, action: FurnitureAction.toggle),
  FurnitureDef('piano', 'Piano', FurnitureCategory.sala, 1.5, 1.2, 1, 0x23263A, action: FurnitureAction.play),
  FurnitureDef('floor_lamp', 'Lámpara de pie', FurnitureCategory.sala, 0.5, 1.8, 0.5, 0xFFD23F, action: FurnitureAction.toggle),
  FurnitureDef('bed_single', 'Cama', FurnitureCategory.dormitorio, 1, 1, 2, 0x8C5BFF, action: FurnitureAction.lie),
  FurnitureDef('bed_double', 'Cama grande', FurnitureCategory.dormitorio, 2, 1.2, 2, 0x3AA0FF, action: FurnitureAction.lie),
  FurnitureDef('bunk_bed', 'Litera', FurnitureCategory.dormitorio, 1, 2, 2, 0xFF8A3D, action: FurnitureAction.lie),
  FurnitureDef('wardrobe', 'Ropero', FurnitureCategory.dormitorio, 1.5, 2, 0.5, 0xD5B3FF, action: FurnitureAction.toggle),
  FurnitureDef('nightstand', 'Mesa de noche', FurnitureCategory.dormitorio, 0.5, 0.5, 0.5, 0xD5B3FF),
  FurnitureDef('desk', 'Escritorio', FurnitureCategory.dormitorio, 1.5, 0.8, 0.5, 0xFFFFFF),
  FurnitureDef('computer', 'Computador', FurnitureCategory.dormitorio, 0.5, 0.5, 0.5, 0x23263A, mount: Mount.top, action: FurnitureAction.toggle),
  FurnitureDef('vanity', 'Tocador', FurnitureCategory.dormitorio, 1, 1.6, 0.5, 0xFFB3D1),
  FurnitureDef('toy_box', 'Baúl de juguetes', FurnitureCategory.dormitorio, 1, 0.6, 0.5, 0xFF4D5E, action: FurnitureAction.toggle),
  FurnitureDef('teddy', 'Oso de peluche', FurnitureCategory.dormitorio, 0.5, 0.6, 0.5, 0xB5763A, mount: Mount.top),
  FurnitureDef('table', 'Mesa de comedor', FurnitureCategory.cocina, 2, 0.8, 1, 0xB5763A),
  FurnitureDef('chair', 'Silla', FurnitureCategory.cocina, 0.5, 1, 0.5, 0xFFD23F, action: FurnitureAction.sit),
  FurnitureDef('stove', 'Estufa', FurnitureCategory.cocina, 1, 1, 0.5, 0xFFFFFF, action: FurnitureAction.toggle),
  FurnitureDef('fridge', 'Nevera', FurnitureCategory.cocina, 1, 2, 0.5, 0x8FD6FF, action: FurnitureAction.toggle),
  FurnitureDef('sink_kitchen', 'Lavaplatos', FurnitureCategory.cocina, 1, 1, 0.5, 0x2ED3C6, action: FurnitureAction.toggle),
  FurnitureDef('counter', 'Mesón', FurnitureCategory.cocina, 1, 1, 0.5, 0x2ED3C6),
  FurnitureDef('cake', 'Pastel', FurnitureCategory.cocina, 0.5, 0.4, 0.5, 0xFF6FB5, mount: Mount.top),
  FurnitureDef('fruit_bowl', 'Frutero', FurnitureCategory.cocina, 0.5, 0.3, 0.5, 0xFFFFFF, mount: Mount.top),
  FurnitureDef('toilet', 'Inodoro', FurnitureCategory.bano, 0.5, 1, 0.5, 0xFFFFFF, action: FurnitureAction.sit),
  FurnitureDef('bathtub', 'Tina', FurnitureCategory.bano, 1, 0.7, 2, 0xFFFFFF, action: FurnitureAction.lie),
  FurnitureDef('shower', 'Ducha', FurnitureCategory.bano, 1, 2.2, 1, 0x8FD6FF, soft: true, action: FurnitureAction.toggle),
  FurnitureDef('sink_bath', 'Lavamanos', FurnitureCategory.bano, 0.5, 1, 0.5, 0xFFFFFF, action: FurnitureAction.toggle),
  FurnitureDef('mirror', 'Espejo', FurnitureCategory.bano, 0.5, 1, 0.5, 0xFFD23F, mount: Mount.wall, soft: true),
  FurnitureDef('rug_round', 'Alfombra redonda', FurnitureCategory.deco, 2, 0.05, 2, 0xFF6FB5, soft: true),
  FurnitureDef('rug_rect', 'Alfombra', FurnitureCategory.deco, 2, 0.05, 1.5, 0x3AA0FF, soft: true),
  FurnitureDef('plant', 'Planta', FurnitureCategory.deco, 0.5, 1, 0.5, 0xFFFFFF, mount: Mount.top),
  FurnitureDef('painting', 'Cuadro', FurnitureCategory.deco, 1, 1, 0.5, 0xFFD23F, mount: Mount.wall, soft: true),
  FurnitureDef('clock', 'Reloj', FurnitureCategory.deco, 0.5, 0.5, 0.5, 0xFF4D5E, mount: Mount.wall, soft: true),
  FurnitureDef('table_lamp', 'Lámpara de mesa', FurnitureCategory.deco, 0.5, 0.6, 0.5, 0xFFD23F, mount: Mount.top, action: FurnitureAction.toggle),
  FurnitureDef('fish_tank', 'Acuario', FurnitureCategory.deco, 1, 0.8, 0.5, 0x23263A, mount: Mount.top),
  FurnitureDef('garden_bench', 'Banca', FurnitureCategory.exterior, 1.5, 1, 0.5, 0x8DDB4F, action: FurnitureAction.sit),
  FurnitureDef('mailbox', 'Buzón', FurnitureCategory.exterior, 0.5, 1.2, 0.5, 0xFF4D5E),
  FurnitureDef('flower_pot', 'Matera', FurnitureCategory.exterior, 0.5, 0.6, 0.5, 0xD9532C, mount: Mount.top),
  FurnitureDef('fence', 'Cerca', FurnitureCategory.exterior, 1, 1, 0.5, 0xFFFFFF),
  FurnitureDef('swing', 'Columpio', FurnitureCategory.exterior, 2, 2.2, 1, 0xFF4D5E, action: FurnitureAction.sit),
  FurnitureDef('dog_house', 'Casita de perro', FurnitureCategory.exterior, 1, 1.2, 1.5, 0xFF8A3D),
  FurnitureDef(
    'shell_lamp',
    'Lámpara caracola',
    FurnitureCategory.deco,
    0.5,
    0.8,
    0.5,
    0xFFB3D1,
    mount: Mount.top,
    action: FurnitureAction.toggle,
    unlock: 'playa',
  ),
  FurnitureDef('mushroom_stool', 'Hongo asiento', FurnitureCategory.deco, 0.5, 0.6, 0.5, 0xFF4D5E, action: FurnitureAction.sit, unlock: 'bosque'),
  FurnitureDef(
    'crystal_ball',
    'Bola de cristal',
    FurnitureCategory.deco,
    0.5,
    0.6,
    0.5,
    0x8C5BFF,
    mount: Mount.top,
    action: FurnitureAction.toggle,
    unlock: 'cerro',
  ),
  FurnitureDef('cloud_bed', 'Cama de nube', FurnitureCategory.dormitorio, 2, 1, 2, 0x8FD6FF, action: FurnitureAction.lie, unlock: 'torre'),
  FurnitureDef('star_trophy', 'Trofeo estelar', FurnitureCategory.deco, 0.5, 1, 0.5, 0xFFD23F, mount: Mount.top, unlock: 'estrellas'),
];

final furnitureById = {for (final f in furniture) f.id: f};
