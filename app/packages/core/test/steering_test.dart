import 'dart:math' as math;

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

void main() {
  const dt = 1 / 60;
  void push(Steering s, double right, double forward, {double yaw = 0, bool jump = false, bool tv = false, bool grounded = true}) =>
      s.update(dt, right, forward, cameraYaw: yaw, run: false, jump: jump, oneButton: tv, grounded: grounded);

  test('adelante es hacia donde mira la cámara y derecha es su derecha', () {
    final s = Steering();
    push(s, 0, 1);
    expect((s.command.x, s.command.z), (0, 1));
    push(s, 0, 1, yaw: math.pi / 2);
    expect(s.command.x, closeTo(1, 1e-9));
    // Mirando a +z, la derecha es −x.
    push(s, 1, 0);
    expect(s.command.x, closeTo(-1, 1e-9));
  });

  test('con el mando de la tele: corre solo y el salto conserva el impulso hasta caer', () {
    final s = Steering();
    push(s, 0, 1, tv: true);
    expect(s.command.run, isFalse);
    for (var i = 0; i < 60; i++) {
      push(s, 0, 1, tv: true);
    }
    expect(s.command.run, isTrue);
    push(s, 0, 0, tv: true);
    expect(s.moving, isFalse);
    push(s, 0, 0, tv: true, jump: true);
    expect((s.command.jump, s.command.z, s.command.run), (true, 1, true));
    for (var i = 0; i < 40; i++) {
      push(s, 0, 0, tv: true, grounded: false);
    }
    expect(s.command.z, 1);
    push(s, 0, 0, tv: true);
    expect(s.moving, isFalse);
  });

  test('parada, el salto es en vertical; con teclado no hay impulso guardado', () {
    final s = Steering();
    push(s, 0, 0, tv: true, jump: true);
    expect(s.moving, isFalse);
    push(s, 0, 1);
    push(s, 0, 0, jump: true);
    expect(s.moving, isFalse);
  });
}
