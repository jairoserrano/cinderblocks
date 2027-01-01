import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:cinderblocks/scene/adventure/adventure_view.dart';
import 'package:cinderblocks/scene/avatar/avatar_models.dart';
import 'package:cinderblocks/scene/avatar/avatar_view.dart';
import 'package:cinderblocks/scene/labels.dart';
import 'package:cinderblocks/scene/materials.dart';
import 'package:cinderblocks/scene/people/people_view.dart';
import 'package:cinderblocks/scene/quality.dart';
import 'package:cinderblocks/scene/world/world_view.dart';
import 'package:cinderblocks_core/cinderblocks_core.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

import 'visor.dart';

/// Mira la aventura de cerca: fiesta, dragón, ceniza, portales, mundos, cueva, bruja, equipo, retos y gatitos. MUNDO=arrecife elige uno solo; MUNDO=final, las escenas, los duelos y los juegos del final.
void main() => runViewer(() async {
  final quality = Quality.of(QualityTier.values.byName(Platform.environment['CALIDAD'] ?? 'high'));
  final island = Island.fromJson(jsonDecode(await rootBundle.loadString('assets/world/island.json')) as Map<String, Object?>);
  final events = EventBus(), sim = WorldSim(island, events), scene = Scene(), materials = Materials(quality), facing = Facing(), player = Player();
  final view = await WorldView.load(scene, sim, quality, materials);
  final people = Story(events, heroName: () => 'Prueba', groundY: island.groundY, flag: const Spot(0, 0, 0), nearestStar: (_, _) => null);
  final adventure = Adventure(
    events,
    villageY: island.groundY,
    floorAt: (_, _) => Lot.y.toDouble(),
    villageRespawn: () => island.spawn,
    starsDone: () => false,
    zoneAt: island.zoneAt,
    people: people.neighbors,
    water: island.water,
  );
  final avatars = await AvatarModels.load(materials), hero = AvatarView(avatars);
  await hero.wear(const AvatarLook(name: 'Prueba', bottom: 'skirt', hair: 'hair_long'));
  final worlds = await AdventureView.load(adventure, view, materials, quality, facing, events, avatars)
    ..hero = hero;
  final crowd = await PeopleView.load(people, avatars, materials, quality, facing, null, 0);
  await crowd.dress();
  scene.addAll([worlds.node, hero.node, crowd.node]);
  await materials.ready();
  player.grounded = true;

  var slashing = false;
  Pos? saddled;
  (StoryScene, int, double)? acting;
  var eye = Vector3(0, 5, -20), target = Vector3.zero();
  final only = Platform.environment['MUNDO'],
      lands = [
        for (final l in adventure.atlas.lands)
          if (only == null || only == l.def.id.name) l,
      ];
  Shot look(String name, (double, double, double) from, (double, double, double) to, [void Function()? before, double fov = 1]) => Shot(name, from, to, () {
    before?.call();
    eye = Vector3(from.$1, from.$2, from.$3);
    target = Vector3(to.$1, to.$2, to.$3);
  }, fov);

  /// Detrás de quien juega, mirando al contrincante.
  ((double, double, double), (double, double, double)) behind() {
    final p = player.pos,
        b = adventure.battle?.boss.pos ?? Pos(p.x + 1, p.y, p.z),
        dx = b.x - p.x,
        dz = b.z - p.z,
        d = math.max(0.1, math.sqrt(dx * dx + dz * dz));
    eye = Vector3(p.x - dx / d * 7 + dz / d * 1.6, p.y + 3.4, p.z - dz / d * 7 - dx / d * 1.6);
    target = Vector3(p.x + dx / d * 6, p.y + 2.6, p.z + dz / d * 6);
    return ((eye.x, eye.y, eye.z), (target.x, target.y, target.z));
  }

  /// Una partida con esos mundos a salvo, en ese momento del final.
  void late(List<WorldId> worlds, String step, {bool swapped = false, BossId? wild}) {
    acting = null;
    adventure
      ..load({
        'chapter': 'mundos',
        'worlds': {
          for (final w in worlds)
            w.name: {
              'wins': [
                for (var i = 0; i < 3; i++) const [1, 0, 0],
              ],
            },
        },
        'kittens': const {'copo': 3},
        'saga': {
          'armor': true,
          'blessed': true,
          'met': true,
          'beaten': [
            for (final b in BossId.values)
              if (b != wild && (step == 'libre' || step == 'camino' && b != BossId.malva || step == 'luna' && b != BossId.sisi && b != BossId.malva)) b.name,
          ],
          'siege': const {'step': 'rescate'},
          'finale': {'step': step, 'swapped': swapped},
        },
      })
      ..scene = null;
    view.crowded = true;
    while (adventure.takeNews() != null) {}
  }

  void begin() {
    acting = null;
    adventure
      ..chapter = Chapter.fiesta
      ..endScene(StoryScene.ataque);
    view.crowded = true;
    for (final l in adventure.atlas.lands) {
      l.visited = true;
    }
  }

  return (
    scene,
    (double dt) {
      sim.update(dt, null);
      people.update(dt, null);
      crowd.update(dt);
      facing.look(eye, target);
      adventure.update(dt, adventure.chapter == Chapter.mundos ? player : null);
      if (acting case (final s, final shot, final t)) {
        adventure.perform(s, shot, t);
      }
      view.update(dt);
      hero
        ..place(saddled?.x ?? player.pos.x, saddled?.y ?? player.pos.y, saddled?.z ?? player.pos.z, player.yaw)
        ..update(dt);
      worlds.update(dt);
      if (slashing) hero.animator.slash();
    },
    [
      if (only == null || only == 'pueblo') ...[
        // La defensa del pueblo: la muralla a medias y entera, el refugio, la batalla y sus escenas.
        look('asedio-cimientos', (3, 4, 4), (-13, 0.6, 20), () {
          begin();
          for (final c in adventure.cats) {
            c.found = 3;
          }
          adventure.cat(KittenId.momo)
            ..mode = KittenMode.casa
            ..distance = 99;
          adventure.siege.load({'step': 'muralla'});
        }),
        look('asedio-medio', (3, 4, 4), (-13, 1.6, 20), () => adventure.siege.walls.last.bricks = 1),
        look('asedio-torre', (-8.4, 2.2, 13.6), (-13, 3, 20), () => adventure.siege.walls.last.bricks = 3),
        look('asedio-refugio', (0.6, 2.8, -7), (-7, 1.4, -16), () => adventure.siege.load({'step': 'campana'})),
        look('asedio-aire', (30, 26, -44), (0, 3, 0)),
        for (final s in const [StoryScene.regreso, StoryScene.fuga, StoryScene.alba, StoryScene.rapto])
          for (final (i, c) in shotsOf(s, adventure.anchorOf(s)).indexed)
            for (final t in const [0.3, 0.9])
              look(
                '${s.name}-$i-${(t * 100).round()}',
                (lerp(c.from.x, c.to.x, t), lerp(c.from.y, c.to.y, t), lerp(c.from.z, c.to.z, t)),
                (lerp(c.lookFrom.x, c.lookTo.x, t), lerp(c.lookFrom.y, c.lookTo.y, t), lerp(c.lookFrom.z, c.lookTo.z, t)),
                () {
                  for (final id in const [WorldId.arrecife, WorldId.volcan]) {
                    for (final r in adventure.atlas.land(id).runs) {
                      r.wins[0] = 1;
                    }
                  }
                  adventure
                    ..armor = true
                    ..blessed = true;
                  events.emit(const GearChanged());
                  if (t < 0.5) adventure.showShot(s, i);
                  if (adventure.heroSpot(s) case final h?) player.teleport(h.x, h.y, h.z, h.yaw);
                  acting = (s, i, t);
                },
              ),
        look('batalla', (1.6, 2.2, -13.5), (0, 5, 8), () {
          acting = null;
          player.teleport(0, 0.02, -7.5, 0);
          adventure
            ..scene = null
            ..showShot(StoryScene.regreso, 0)
            ..endScene(StoryScene.regreso);
        }),
        for (var i = 1; i < 7; i++) look('batalla-$i', (1.6, 2.2, -13.5), (0, 5, 8)),
        look('fenix-cerca', (4.6, 2.4, -6.4), (9.6, 2.3, -1.8), () {
          adventure
            ..endScene(StoryScene.alba)
            ..scene = null;
        }, 0.9),
        look('stella-cerca', (5.8, 1.5, -5.2), (7.7, 1.2, -3.4), null, 0.8),
        look('fiesta-final', (-9, 5, -13), (4, 2, 2)),
      ],
      if (only == 'jefes')
        for (final f in foes)
          if (Platform.environment['JEFE'] == null || Platform.environment['JEFE'] == f.id.name) ...[
            if (f.id != BossId.tizon && f.id != BossId.sisi)
              Shot(
                '${f.id.name}-acecha',
                (0, 0, 0),
                (0, 0, 1),
                () {
                  late(WorldId.values, 'camino', wild: f.id);
                  final at = spotBy(adventure.landOf(f.id)!.arena, 0, 0.02, -3.5);
                  player.teleport(at.x, at.y, at.z, adventure.landOf(f.id)!.arena.yaw);
                },
                1,
                () {
                  final at = adventure.landOf(f.id)!.arena, e = spotBy(at, 2.4, 3, -9), t = spotBy(at, 0, 2.6, 8);
                  eye = Vector3(e.x, e.y, e.z);
                  target = Vector3(t.x, t.y, t.z);
                  return ((e.x, e.y, e.z), (t.x, t.y, t.z));
                },
              ),
            Shot(
              '${f.id.name}-pelea-0',
              (0, 0, 0),
              (0, 0, 1),
              () {
                late(WorldId.values, 'libre');
                final l = adventure.landOf(f.id), at = l == null ? const Spot(0, 0.02, -13.5, 0) : spotBy(l.arena, 0, 0.02, -3.5);
                player.teleport(at.x, at.y, at.z, l?.arena.yaw ?? 0);
                adventure
                  ..update(0.01, player)
                  ..update(0.01, player)
                  ..talk(f.id == BossId.malva ? adventure.malva : adventure.beast(f.id))
                  ..answer(1);
                adventure.battle!.boss.rainbow = false;
              },
              1,
              behind,
            ),
            for (var i = 1; i < 9; i++) Shot('${f.id.name}-pelea-$i', (0, 0, 0), (0, 0, 1), null, 1, behind),
            Shot(
              '${f.id.name}-montar',
              (0, 0, 0),
              (0, 0, 1),
              () {
                if (adventure.landOf(f.id) case final l?) player.teleport(l.entrance.x, l.entrance.y, l.entrance.z, l.entrance.yaw);
                adventure
                  ..travel(null)
                  ..update(0.01, player)
                  ..ride(adventure.beast(f.id), player);
                hero.animator.setPosture(Posture.sit);
              },
              0.8,
              () {
                final a = adventure, m = a.ridden!;
                player.grounded = !a.flying;
                if (a.flying) {
                  for (var i = 0; i < 12; i++) {
                    a.fly(0.016, player, 0.3, 0.3);
                  }
                } else {
                  m.stride = 9;
                }
                final seat = Pos(player.pos.x, player.pos.y, player.pos.z);
                a.carry(seat, player, 0.03);
                saddled = seat;
                eye = Vector3(m.pos.x + 5.4, m.pos.y + 3, m.pos.z + 4.6);
                target = Vector3(m.pos.x, m.pos.y + 1, m.pos.z);
                return ((eye.x, eye.y, eye.z), (target.x, target.y, target.z));
              },
            ),
          ],
      if (only == 'final') ...[
        for (final (s, worlds, step, swapped) in const [
          (StoryScene.nana, [WorldId.arrecife, WorldId.volcan, WorldId.selva, WorldId.luna], 'luna', false),
          (StoryScene.estrella, [WorldId.arrecife, WorldId.volcan, WorldId.selva, WorldId.luna], 'luna', false),
          (StoryScene.cambio, [WorldId.arrecife, WorldId.volcan, WorldId.selva, WorldId.luna], 'luna', false),
          (StoryScene.bruja, WorldId.values, 'camino', true),
          (StoryScene.espejo, WorldId.values, 'camino', false),
          (StoryScene.fin, WorldId.values, 'camino', false),
        ])
          for (final (i, c) in shotsOf(s, adventure.anchorOf(s), swapped: swapped).indexed)
            for (final t in const [0.25, 0.9])
              look(
                '${s.name}-$i-${(t * 100).round()}',
                (lerp(c.from.x, c.to.x, t), lerp(c.from.y, c.to.y, t), lerp(c.from.z, c.to.z, t)),
                (lerp(c.lookFrom.x, c.lookTo.x, t), lerp(c.lookFrom.y, c.lookTo.y, t), lerp(c.lookFrom.z, c.lookTo.z, t)),
                () {
                  if (i == 0 && t < 0.5) {
                    late(worlds, step, swapped: swapped);
                    events.emit(const GearChanged());
                    if (adventure.heroSpot(s) case final h?) player.teleport(h.x, h.y, h.z, h.yaw);
                  }
                  if (t < 0.5) adventure.showShot(s, i);
                  acting = (s, i, t);
                },
              ),
        look('hielo', (4, 4, -78), (0, -1, -62), () {
          player.teleport(0, -1, -64, math.pi);
          adventure.pick(KittenId.copo);
          for (var i = 0; i < 10; i++) {
            player.teleport(i * 0.4, -1, -64 - i * 1.1, math.pi);
            adventure.update(0.01, player);
          }
        }),
        look('aros', (-70, 34, -80), (0, 22, 0), () {
          player.teleport(Adventure.den.x, 0.02, Adventure.den.z - 3);
          adventure.update(0.01, player);
          adventure
            ..talk(adventure.beast(BossId.tizon))
            ..answer(2);
        }),
        look('aros-cerca', (Ride.spots.first.x, 20, Ride.spots.first.z - 20), (Ride.spots.first.x, Ride.spots.first.y, Ride.spots.first.z)),
        look('lluvia', (3, 4.5, -17), (0, 3, 0), () {
          adventure.game = null;
          player.teleport(2.4, 0.02, -7.8, 0.9);
          late(WorldId.values, 'libre');
          adventure
            ..update(0.01, player)
            ..talk(adventure.stella)
            ..answer(0);
        }),
        for (var i = 1; i < 6; i++) look('lluvia-$i', (3, 4.5, -17), (0, 3, 0)),
      ],
      if (only == null) ...[
        look('fiesta', (6, 3, -20), (-2, 9, 10), () => adventure.chapter = Chapter.fiesta),
        look('fiesta-2', (6, 3, -20), (-2, 9, 10)),
        look('fiesta-atras', (0, 3, 10), (8, 9, -20)),
        for (final (i, s) in shotsOf(StoryScene.ataque, const Spot(0, 0, 0)).indexed)
          for (final t in const [0.35, 0.8])
            look(
              'escena-$i-${(t * 100).round()}',
              (lerp(s.from.x, s.to.x, t), lerp(s.from.y, s.to.y, t), lerp(s.from.z, s.to.z, t)),
              (lerp(s.lookFrom.x, s.lookTo.x, t), lerp(s.lookFrom.y, s.lookTo.y, t), lerp(s.lookFrom.z, s.lookTo.z, t)),
              () => acting = (StoryScene.ataque, i, t),
            ),
        look('dragon-cerca', (3, 9, -2), (-1, 7.5, 8), () => acting = (StoryScene.ataque, 1, 0.5)),
        look('ceniza', (14, 9, -24), (0, 2, 0), begin),
        look('portales', (0, 5, -20), (-18, 2, -5)),
        look('portal-cerca', (-12.5, 2.4, -9.5), (-18, 2, -7.6)),
        look('portal-este', (10, 3, -13), (18, 2, -8)),
        // El equipo, de frente, de lado y por detrás.
        for (final (name, dx, dz, state) in const [
          ('maldita', 0.8, 2.6, 0),
          ('maldita-lado', 2.7, 0.3, 0),
          ('bendita', -0.9, 2.5, 1),
          ('bendita-lado', -2.6, 0.2, 1),
          ('bendita-atras', 0.6, -2.6, 1),
          ('corre', 2.4, 1.2, 2),
          ('tajo', 2.2, 1.6, 3),
        ])
          look('equipo-$name', (dx, 1.9, -9.5 + dz), (0, 1.15, -9.5), () {
            for (final id in const [WorldId.arrecife, WorldId.volcan]) {
              for (final r in adventure.atlas.land(id).runs) {
                r.wins[0] = 1;
              }
            }
            adventure
              ..armor = true
              ..blessed = state > 0;
            events.emit(const GearChanged());
            player.teleport(0, 0.02, -9.5, 0);
            hero.animator.setMotion(state == 2 ? 8 : 0, grounded: true, vy: 0);
            slashing = state == 3;
          }, 0.9),
      ],
      for (final l in lands) ...[
        look('${l.def.id.name}-lejos', (lerp(l.def.x, 0, 0.7), l.def.y + 14, lerp(l.def.z, 0, 0.7)), (l.def.x, l.def.y + 6, l.def.z), begin),
        look('${l.def.id.name}-aire', (l.entrance.x * 2 - l.def.x, l.def.y + 34, l.entrance.z * 2 - l.def.z), (l.def.x, l.def.y + 4, l.def.z), () {
          player.teleport(l.entrance.x, l.entrance.y, l.entrance.z);
        }),
        look('${l.def.id.name}-aire-2', (l.entrance.x * 2 - l.def.x, l.def.y + 34, l.entrance.z * 2 - l.def.z), (l.def.x, l.def.y + 4, l.def.z)),
        look(
          '${l.def.id.name}-entrada',
          (l.entrance.x + (l.entrance.x - l.def.x) * 0.12, l.entrance.y + 3, l.entrance.z + (l.entrance.z - l.def.z) * 0.12),
          (l.def.x, l.def.y + 4, l.def.z),
        ),
        for (final (i, g) in l.gates.indexed)
          look(
            '${l.def.id.name}-reto-$i',
            (g.x - math.sin(g.yaw) * 9, g.y + 4, g.z - math.cos(g.yaw) * 9),
            (l.runs[i].steps[2].x, g.y + 2.5, l.runs[i].steps[2].z),
            () => player.teleport(g.x, g.y, g.z),
          ),
      ],
      for (final l in lands)
        if (l.mark case final m?) ...[
          for (final (name, side, up, ahead, aim) in const [
            ('sitio', 5.0, 4.0, 15.0, 2.2),
            ('sitio-cerca', 1.6, 2.2, 6.0, 1.3),
            ('sitio-alto', -9.0, 9.0, 12.0, 1.0),
          ])
            look(
              '${l.def.id.name}-$name',
              (m.x + math.sin(m.yaw) * ahead + math.cos(m.yaw) * side, m.y + up, m.z + math.cos(m.yaw) * ahead - math.sin(m.yaw) * side),
              (m.x, m.y + aim, m.z),
              () {
                adventure.armor = l.def.id != WorldId.volcan;
                final f = Land.front(m, l.def.id == WorldId.volcan ? 4 : 3);
                player.teleport(f.x, f.y, f.z, m.yaw + math.pi);
              },
            ),
        ],
      if (lands.any((l) => l.def.id == WorldId.selva))
        for (final (i, s) in shotsOf(StoryScene.encanto, adventure.anchorOf(StoryScene.encanto)).indexed)
          for (final t in const [0.1, 0.9])
            look(
              'encanto-$i-${(t * 100).round()}',
              (lerp(s.from.x, s.to.x, t), lerp(s.from.y, s.to.y, t), lerp(s.from.z, s.to.z, t)),
              (lerp(s.lookFrom.x, s.lookTo.x, t), lerp(s.lookFrom.y, s.lookTo.y, t), lerp(s.lookFrom.z, s.lookTo.z, t)),
              () {
                final at = charmSpot(adventure.anchorOf(StoryScene.encanto));
                player.teleport(at.x, at.y, at.z, at.yaw);
                adventure
                  ..armor = true
                  ..blessed = i > 0;
                events.emit(const GearChanged());
              },
            ),
      look('gatitos', (Lot.x1 + 1.5, Lot.y + 2.2, -5), (Lot.x1 - 2.4, Lot.y + 0.4, -5), () {
        for (final c in adventure.cats) {
          c
            ..mode = KittenMode.casa
            ..distance = 99;
        }
        player.teleport(Lot.x1 + 2.5, Lot.y.toDouble(), -5);
      }, 0.8),
      look('gatitos-cerca', (Lot.x1 + 0.6, Lot.y + 0.9, -6.4), (Lot.x1 - 2, Lot.y + 0.45, -6.6), () => adventure.cats[0].joy = 9, 0.8),
      look('gatitos-cerca-2', (Lot.x1 + 0.6, Lot.y + 0.9, -3.6), (Lot.x1 - 2, Lot.y + 0.45, -3.4)),
    ],
  );
});
