import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:test/test.dart';

void main() {
  double at(AvatarAnimator a, Joint j, int axis) => a.joints[j.index * 3 + axis];
  void run(AvatarAnimator a, double seconds, [void Function()? each]) {
    for (var t = 0.0; t < seconds; t += 1 / 60) {
      a.update(1 / 60);
      each?.call();
    }
  }

  test('quieta apenas se mueve; al correr balancea piernas y brazos en contrafase', () {
    final a = AvatarAnimator()..setMotion(0, grounded: true, vy: 0);
    var most = 0.0;
    run(a, 3, () => most = most > at(a, Joint.legL, 0).abs() ? most : at(a, Joint.legL, 0).abs());
    expect(most, lessThan(0.01));
    a.setMotion(8.5, grounded: true, vy: 0);
    var left = 0.0;
    run(a, 2, () {
      left = left > at(a, Joint.legL, 0) ? left : at(a, Joint.legL, 0);
      expect(at(a, Joint.legL, 0), closeTo(-at(a, Joint.legR, 0), 1e-9));
    });
    expect(left, greaterThan(0.6));
  });

  test('sin saltos: ninguna articulación cambia de golpe aunque se encadenen estados', () {
    final a = AvatarAnimator(3), before = List.of(a.joints);
    var frame = 0;
    void check() {
      for (var i = 0; i < before.length; i++) {
        expect((a.joints[i] - before[i]).abs(), lessThan(0.9), reason: 'cuadro $frame, valor $i');
        expect(a.joints[i].isFinite, isTrue);
        before[i] = a.joints[i];
      }
      frame++;
    }

    for (final e in Emote.values) {
      a
        ..setPosture(Posture.none)
        ..setMotion(0, grounded: true, vy: 0)
        ..playEmote(e);
      run(a, 0.7, check);
      a.setMotion(8, grounded: false, vy: 9);
      run(a, 0.4, check);
      a.setMotion(8, grounded: true, vy: 0);
      run(a, 0.2, check);
      a.setPosture(Posture.sit);
      run(a, 0.4, check);
    }
  });

  test('sentada solo saluda, acostada cierra los ojos y el giro no se desenrolla', () {
    final a = AvatarAnimator()..setPosture(Posture.sit);
    a.playEmote(Emote.dance);
    run(a, 1);
    expect(at(a, Joint.legL, 0), closeTo(-1.52, 0.08));
    a.playEmote(Emote.wave);
    run(a, 0.8);
    expect(at(a, Joint.armR, 2), lessThan(-1.5));
    a.setPosture(Posture.lie);
    run(a, 3);
    expect(a.eyesClosed, isTrue);
    expect(a.rootPitch, closeTo(-1.5708, 0.01));
    a.setPosture(Posture.none);
    run(a, 1);
    a.playEmote(Emote.spin);
    run(a, 1.2);
    expect(a.rootYaw.abs(), lessThan(0.6));
  });
}
