import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:cinderblocks_core/net/message.dart';
import 'package:cinderblocks_core/net/wire.dart';
import 'package:test/test.dart';

/// Un cable entre dos partidas que entrega a trozos, como la red de verdad.
class _Cable implements Link {
  _Cable(this._cut);
  final int _cut;
  LinkEnd? other;
  bool closed = false;
  final _wire = <int>[];

  @override
  void send(Uint8List frame) {
    if (!closed) _wire.addAll(frame);
  }

  @override
  void close() => closed = true;

  bool deliver() {
    if (_wire.isEmpty) return false;
    final all = Uint8List.fromList(_wire);
    _wire.clear();
    for (var i = 0; i < all.length; i += _cut) {
      other!.data(Uint8List.sublistView(all, i, math.min(all.length, i + _cut)));
    }
    return true;
  }
}

/// Una partida mínima: la parcela y lo que se le cuenta.
class _Home implements RoomKeeper {
  _Home() {
    builder = Builder(world: world, voxels: voxels, furniture: furniture, people: ObstacleSet([]), player: Player(), events: events)
      ..onEdits = (e) => room?.edit(e);
  }
  final events = EventBus();
  late final world = WorldSim(_flat, events);
  final voxels = VoxelGrid(), furniture = FurnitureStore();
  late final Builder builder;
  final peers = Peers(maxPlayers);
  Room? room;
  final log = <String>[];

  @override
  ({Object? blocks, List<Edit> furniture}) home() => (blocks: voxels.serialize(), furniture: builder.furnishings);
  @override
  ({List<Edit> done, List<Edit> undo}) review(List<Edit> edits, {required bool building}) => builder.review(edits, building: building);
  @override
  void changed(List<Edit> edits) => builder.receive(edits);
  @override
  void welcomed(Welcome w) {
    builder
      ..visiting = true
      ..move(w.blocks, w.furniture);
    furniture.lane = w.me;
    log.add('dentro ${w.me}');
  }

  @override
  void arrived(Peer p) => log.add('llega ${p.look.name}');
  @override
  void gone(Peer p) => log.add('se va ${p.look.name}');
  @override
  void rights({required bool canBuild}) => log.add('construir $canBuild');
  @override
  void ended(Goodbye why) => log.add('fin ${why.name}');

  /// Pone un bloque desde arriba, como con el mando.
  void put(int x, int z, [String id = 'planks']) {
    builder
      ..player.teleport(x + 0.5, 0, z + 3.5)
      ..tool = BlockTool(id)
      ..aimCell(x, builder.settle(x, 0, z), z, 0)
      ..act();
  }

  String get blocks => '${voxels.serialize()}';
  Set<String> get things => {for (final p in furniture.items.values) '${p.uid} ${p.id} ${p.x} ${p.y} ${p.z} ${p.on}'};
}

final _flat = Island.fromJson(jsonDecode(File('../../assets/world/island.json').readAsStringSync()) as Map<String, Object?>);

void main() {
  late _Home host;
  late HostRoom island;
  final wires = <_Cable>[];

  void flow() {
    var busy = true;
    while (busy) {
      busy = false;
      for (final w in [...wires]) {
        busy = w.deliver() || busy;
      }
    }
  }

  /// Entra alguien; los mensajes llegan partidos en trozos de [cut] bytes.
  (_Home, GuestRoom) join(String name, {int cut = 7}) {
    final to = _Cable(cut), back = _Cable(cut), guest = _Home();
    wires.addAll([to, back]);
    final room = GuestRoom(guest, guest.peers, to, AvatarLook(name: name));
    to.other = island.accept(back);
    back.other = room.end;
    guest.room = room;
    flow();
    return (guest, room);
  }

  setUp(() {
    wires.clear();
    host = _Home();
    host.room = island = HostRoom(host, host.peers, const AvatarLook(name: 'Vale'));
  });

  test('quien entra recibe la isla entera y todos saben quién está', () {
    host
      ..put(-90, 0)
      ..put(-90, 0, 'brick');
    host.furniture.add(id: 'floor_lamp', x: -85.5, y: 0, z: 2.5, rot: 1, color: 0xFF0000, on: true);
    final (a, _) = join('Lucas');
    expect(a.log, ['dentro 1']);
    expect(a.blocks, host.blocks);
    expect(a.things, host.things);
    expect(a.peers[0]!.look.name, 'Vale');
    final (b, _) = join('Emma', cut: 4096);
    expect(host.log, ['llega Lucas', 'llega Emma']);
    expect(a.log.last, 'llega Emma');
    expect([for (final p in b.peers.all) p.look.name], ['Vale', 'Lucas']);
  });

  test('lo que construye cualquiera acaba igual en todas partes', () {
    final (a, _) = join('Lucas');
    final (b, _) = join('Emma');
    host.put(-90, 0);
    flow();
    a
      ..put(-88, 0, 'brick')
      ..put(-88, 0, 'glass');
    b.furniture.lane = 2;
    b.builder
      ..tool = const FurnitureTool('floor_lamp', 0x00FF00)
      ..aimCell(-84, 0, 2, 0)
      ..act();
    flow();
    for (final h in [a, b]) {
      expect(h.blocks, host.blocks);
      expect(h.things, host.things);
    }
    expect(host.voxels.count, 3);
    expect(host.furniture.items.length, 1);
    a.builder.undo();
    flow();
    expect(host.voxels.count, 2);
    expect(b.blocks, host.blocks);
    // Dos a la vez en el mismo sitio: manda quien abrió la isla.
    a.put(-80, 0, 'brick');
    b.put(-80, 0, 'glass');
    host.put(-80, 0, 'planks');
    flow();
    expect(host.voxels.get(-80, 0, 0)!.id, 'planks');
    expect(a.blocks, host.blocks);
    expect(b.blocks, host.blocks);
  });

  test('sin permiso solo se abren puertas', () {
    final door = host.furniture.add(id: 'door', x: -85.5, y: 0, z: 2.5, rot: 0, color: 0)!;
    host.put(-90, 0);
    final (a, room) = join('Lucas');
    island.allow(building: false);
    flow();
    expect(a.log.last, 'construir false');
    a.put(-88, 0);
    a.builder.aimCell(-90, 0, 0, 0, remove: true);
    a.builder.act();
    a.furniture.turn(door.uid, on: true, back: true);
    room.edit([FurnitureTurned.of(a.furniture.items[door.uid]!)]);
    flow();
    expect(host.voxels.count, 1);
    expect(a.blocks, host.blocks, reason: 'lo que no vale se deshace a quien lo hizo');
    expect(host.furniture.items[door.uid]!.on, isTrue);
    expect(host.furniture.items[door.uid]!.side, -1);
  });

  test('de visita no se cumplen misiones', () {
    final (a, _) = join('Lucas');
    final heard = <HomeChanged>[];
    a.events.listen((e) => e is HomeChanged ? heard.add(e) : null);
    a.put(-88, 0);
    expect(heard.single.mine, isFalse);
  });

  test('se ve moverse a los demás con suavidad, y los portales no cruzan el mapa', () {
    final (a, _) = join('Lucas');
    final pose = Pose()..flags = Pose.grounded;
    var last = double.nan, most = 0.0;
    for (var f = 0; f < 240; f++) {
      // Quince envíos por segundo caminando a 5 m/s; la red los entrega a tirones.
      if (f % 4 == 0) {
        pose
          ..time = (f / 60 * 1000).round()
          ..x = f / 60 * 5
          ..speed = 5;
        island.move(pose);
      }
      if (f % 7 == 0) flow();
      a.peers.update(1 / 60);
      final p = a.peers[0]!;
      if (f > 30) most = math.max(most, (p.now.x - last).abs());
      last = p.now.x;
    }
    expect(last, closeTo(19.3, 0.6));
    expect(most, lessThan(5 / 60 * 2), reason: 'sin saltos');
    pose
      ..time = 4000
      ..x = 900;
    island.move(pose);
    flow();
    for (var f = 0; f < 30; f++) {
      a.peers.update(1 / 60);
      expect(a.peers[0]!.now.x, anyOf(lessThan(21), 900));
    }
    expect(a.peers[0]!.now.x, 900);
  });

  test('gestos, ropa, salida y expulsión', () {
    final (a, room) = join('Lucas');
    final (b, _) = join('Emma');
    room
      ..act(Act.dance)
      ..dress(const AvatarLook(name: 'Lucas', hat: 'hat_wizard'));
    flow();
    expect(b.peers[1]!.emote, Emote.dance);
    expect(host.peers[1]!.look.hat, 'hat_wizard');
    room.close();
    flow();
    expect(host.log.last, 'se va Lucas');
    expect(b.log.last, 'se va Lucas');
    expect(a.log, isNot(contains(startsWith('fin'))), reason: 'se fue porque quiso');
    island.expel(2);
    flow();
    expect(b.log.last, 'fin expelled');
    expect(island.peers.count, 0);
  });

  test('isla llena, versiones distintas y conexiones muertas', () {
    for (var i = 1; i < maxPlayers; i++) {
      join('Amiga $i');
    }
    expect(island.full, isTrue);
    expect(join('Tarde').$1.log, ['fin full']);
    island.expel(3);
    final (c, room) = join('Tarde');
    expect(room.me, 3);
    final w = _Cable(99), end = island.accept(w);
    end.data(Hello(netStamp ^ 1, const AvatarLook(name: 'Vieja')).frame);
    expect(w.closed, isTrue);
    // Nadie contesta durante ocho segundos.
    for (var i = 0; i < 9; i++) {
      room.tick(1);
    }
    expect(c.log.last, 'fin lost');
    for (var i = 0; i < 9; i++) {
      island.tick(1);
    }
    expect(host.peers.count, 0);
  });

  test('con latidos no se corta aunque nadie se mueva', () {
    final (a, room) = join('Lucas');
    for (var i = 0; i < 40; i++) {
      room.tick(0.5);
      island.tick(0.5);
      flow();
    }
    expect(a.log, ['dentro 1']);
    expect(host.peers.count, 1);
  });

  test('basura por la red: se corta y la partida sigue', () {
    final random = math.Random(5);
    host.put(-90, 0);
    final before = host.blocks;
    for (var n = 0; n < 400; n++) {
      final w = _Cable(99), end = island.accept(w);
      if (n.isEven) end.data(Hello(netStamp, const AvatarLook(name: 'Rara')).frame);
      final size = 1 + random.nextInt(60), body = Uint8List.fromList([random.nextInt(12), for (var i = 1; i < size; i++) random.nextInt(256)]);
      end
        ..data(FrameReader.wrap(body))
        ..data(Uint8List.fromList([255, 255, 255, 255, 1]));
      expect(w.closed, isTrue);
    }
    expect(host.peers.count, 0);
    expect(host.blocks, before);
    // Un nombre feo o ropa que no existe se cambia al llegar.
    final (_, room) = join('x');
    expect(host.peers[1]!.look.name.length, greaterThan(2));
    room.dress(const AvatarLook(name: 'Lucas', hat: 'hat_nada'));
    flow();
    expect(host.peers[1]!.look.hat, 'none');
  });
}
