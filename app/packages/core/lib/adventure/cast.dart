import '../avatar/look.dart';
import '../geom.dart';
import 'worlds.dart' show angleOf;

/// Alguien de la aventura que no es un vecino. Lo que dice está en adventure_talk.dart.
class Person {
  Person(this.name, this.role, this.look, {this.hello = Emote.wave});
  String name, role;

  /// Puede cambiar: quien juega es quien elige el aspecto de su propio personaje.
  AvatarLook look;
  final Emote hello;
  final pos = Pos();
  double yaw = 0, homeYaw = 0;
  bool visible = false;
  double distance = 1e9;
  Posture posture = Posture.none;

  /// Gesto que la vista debe hacerle; lo pone a null al empezarlo.
  Emote? emote;
  bool _near = false;

  void stand(Spot s) {
    pos.set(s.x, s.y, s.z);
    yaw = homeYaw = s.yaw;
  }

  /// Mira a quien se acerca y saluda al verlo llegar.
  void update(double dt, Pos p) {
    final dx = p.x - pos.x, dz = p.z - pos.z;
    distance = Spot(pos.x, 0, pos.z).flatDistance(p.x, p.z) + (p.y - pos.y).abs() * 0.5;
    final near = distance < 8;
    if (near && !_near && visible) emote = hello;
    _near = near;
    yaw += angleDelta(yaw, near ? angleOf(dx, dz) : homeYaw) * (1 - damp(1, 0, 5, dt));
  }
}

/// La princesa del Cielo de Luna.
const stellaLook = AvatarLook(
  name: 'Stella',
  skinColor: 0xF6C9A0,
  face: 'happy',
  hair: 'hair_long',
  hairColor: 0xB9A2F2,
  hat: 'hat_crown',
  hatColor: 0xFFD23F,
  glasses: 'none',
  glassesColor: 0xFFD23F,
  back: 'back_cape',
  backColor: 0xF4F0FF,
  pattern: 'galaxy',
  shirtColor: 0x2B3A8C,
  shirtColor2: 0xFFE27A,
  bottom: 'skirt_long',
  pantsColor: 0x2B3A8C,
  shoesColor: 0xFFD23F,
);

/// La bruja de la Selva Gigante.
const malvaLook = AvatarLook(
  name: 'Malva',
  skinColor: 0xC18555,
  face: 'wink',
  hair: 'hair_wavy',
  hairColor: 0x7FE0A8,
  hat: 'hat_wizard',
  hatColor: 0x6A3FB5,
  glasses: 'glasses_round',
  glassesColor: 0xFFD23F,
  back: 'back_cape',
  backColor: 0x3F2A78,
  pattern: 'star',
  shirtColor: 0x8C5BFF,
  shirtColor2: 0xFFD23F,
  bottom: 'skirt_long',
  pantsColor: 0x4A2F8C,
  shoesColor: 0x23263A,
);
