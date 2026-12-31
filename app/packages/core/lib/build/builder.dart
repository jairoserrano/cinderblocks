import 'dart:math' as math;

import '../catalog/blocks.dart';
import '../catalog/furniture.dart';
import '../catalog/lot.dart';
import '../events.dart';
import '../furniture/furniture_store.dart';
import '../geom.dart';
import '../net/edit.dart';
import '../player/player.dart';
import '../voxel/voxel_grid.dart';
import '../world/world_sim.dart';
import 'prefab.dart';
import 'tool.dart';

enum PlanKind { none, block, furniture, remove }

/// Qué pasaría si se actuara ahora. Se reutiliza en cada frame; la vista previa lo lee.
class BuildPlan {
  PlanKind kind = PlanKind.none;

  /// Motivo por el que no se puede, o null.
  String? error;
  String id = '';
  int rot = 0, color = 0;
  BlockPos cell = const BlockPos(0, 0, 0);

  /// Centro y base del mueble.
  double x = 0, y = 0, z = 0;

  /// Mueble que se quitaría, o -1 si es el bloque [cell].
  int uid = -1;

  /// Volumen de lo que se quitaría.
  final Box box = Box();
}

/// Un cambio reversible.
sealed class _Op {
  const _Op();
}

class _BlockOp extends _Op {
  const _BlockOp(this.x, this.y, this.z, this.before, this.after);
  final int x, y, z;
  final BlockCell? before, after;
}

class _FurnitureOp extends _Op {
  const _FurnitureOp(this.item, {required this.added});
  final Placed item;
  final bool added;
}

const _reach = 8.0, _eps = 0.02, _snap = 0.5, _maxHistory = 200;

/// Apunta, valida, coloca y quita bloques y muebles, con historial para deshacer. Emite [HomeChanged] y sonidos.
class Builder {
  Builder({required this.world, required this.voxels, required this.furniture, required this.people, required this.player, required this.events});
  final WorldSim world;
  final VoxelGrid voxels;
  final FurnitureStore furniture;

  /// Vecinos: no se puede construir sobre ellos.
  final Obstacle people;
  final Player player;
  final EventBus events;

  Tool tool = const BlockTool('planks');
  final BuildPlan plan = BuildPlan();

  /// De visita: lo que se construye no es la casa propia.
  bool visiting = false;

  /// Recibe cada cambio hecho aquí, para contárselo a quien juegue en la misma isla.
  void Function(List<Edit> edits)? onEdits;
  int _turn = 0, _lotBlocks = 0;
  final _history = <List<_Op>>[];
  final _hit = RayHit();
  final _down = Ray();
  final _downHit = RayHit();
  final _volume = Box();
  final _other = Box();
  final _solids = <Solid>[];

  bool get canUndo => _history.isNotEmpty;
  void rotate() => _turn = (_turn + 1) % 4;

  /// Tras cargar una partida: recuenta y olvida el historial.
  void reset() {
    _history.clear();
    _lotBlocks = 0;
    voxels.forEach((x, _, z, _) {
      if (Lot.contains(x + 0.5, z + 0.5)) _lotBlocks++;
    });
    _announce();
  }

  /// Calcula [plan] para un rayo desde la cámara. [yaw] = hacia dónde mira la cámara.
  void aim(Ray ray, double yaw, {bool remove = false}) {
    plan
      ..kind = PlanKind.none
      ..error = null
      ..uid = -1;
    final ex = player.pos.x, ey = player.pos.y + 1.4, ez = player.pos.z;
    if (!_cast(ray, _length(ray.ox - ex, ray.oy - ey, ray.oz - ez) + _reach)) return;
    final x = ray.x(_hit.distance), y = ray.y(_hit.distance), z = ray.z(_hit.distance);
    if (_length(x - ex, y - ey, z - ez) > _reach) return;
    _plan(yaw, remove, x, y, z);
  }

  /// Lo mismo señalando una celda libre en vez de apuntar: para el mando de la tele. Se apoya en lo que tenga debajo;
  /// los muebles de pared van contra la pared del lado que indiquen los giros.
  void aimCell(int x, int y, int z, double yaw, {bool remove = false}) {
    plan
      ..kind = PlanKind.none
      ..error = null
      ..uid = -1;
    if (remove || tool is RemoveTool) {
      _volume.set(x + 0.1, y + 0.02, z + 0.1, x + 0.9, y + 0.98, z + 0.9);
      for (final p in furniture.items.values) {
        furniture.boxOf(p, _other);
        if (!_other.overlaps(_volume)) continue;
        plan
          ..kind = PlanKind.remove
          ..uid = p.uid;
        return plan.box.setFrom(_other);
      }
    }
    final t = tool, onWall = !remove && t is FurnitureTool && furnitureById[t.id]?.mount == Mount.wall;
    final side = yaw + math.pi + _turn * math.pi / 2;
    if (onWall) {
      _down.set(x + 0.5, y + 0.9, z + 0.5, math.sin(side).roundToDouble(), 0, math.cos(side).roundToDouble());
    } else {
      _down.set(x + 0.5, y + 0.95, z + 0.5, 0, -1, 0);
    }
    if (_cast(_down, 3)) _plan(yaw, remove, _down.x(_hit.distance), _down.y(_hit.distance), _down.z(_hit.distance));
  }

  /// Altura de la celda libre más cercana a [y] en esa columna: sube si está ocupada y baja hasta apoyarse.
  int settle(int x, int y, int z) {
    while (y < Grid.y1 - 1 && _occupied(x, y, z)) {
      y++;
    }
    while (y > Grid.y0 && !_occupied(x, y - 1, z)) {
      y--;
    }
    return y;
  }

  bool _occupied(int x, int y, int z) {
    if (voxels.get(x, y, z) != null) return true;
    _volume.set(x + 0.1, y + 0.1, z + 0.1, x + 0.9, y + 0.9, z + 0.9);
    return _touches(world);
  }

  bool _cast(Ray ray, double reach) {
    _hit.reset(reach);
    world.raycast(ray, _hit);
    voxels.raycast(ray, _hit);
    furniture.raycast(ray, _hit);
    return _hit.found;
  }

  void _plan(double yaw, bool remove, double x, double y, double z) {
    final t = tool;
    if (remove || t is RemoveTool) return _planRemove();
    // La pieza nueva mira a la cámara, más los giros pedidos.
    final rot = (quarterTurn(yaw + math.pi) + _turn) % 4;
    if (t is BlockTool) _planBlock(t.id, rot, x, y, z);
    if (t is FurnitureTool) _planFurniture(t, rot, x, y, z);
  }

  /// Ejecuta el último [plan]. Devuelve el motivo si no se pudo.
  String? act() {
    if (plan.kind == PlanKind.none) return null;
    final error = plan.error;
    if (error != null) {
      events.emit(const Moment(Cue.error));
      return error;
    }
    switch (plan.kind) {
      case PlanKind.block:
        final c = plan.cell;
        _commit([_BlockOp(c.x, c.y, c.z, null, BlockCell(plan.id, plan.rot))], Cue.place);
      case PlanKind.furniture:
        final p = furniture.add(id: plan.id, x: plan.x, y: plan.y, z: plan.z, rot: plan.rot, color: plan.color);
        if (p == null) return 'No cabe ahí';
        _record([_FurnitureOp(p, added: true)], Cue.place);
        onEdits?.call([FurnitureAdded.of(p)]);
      case PlanKind.remove:
        _commit(plan.uid < 0 ? [_erase(plan.cell)] : _removal(plan.uid), Cue.remove);
      case PlanKind.none:
    }
    plan.kind = PlanKind.none;
    return null;
  }

  bool undo() {
    if (_history.isEmpty) return false;
    final told = [for (final o in _history.removeLast().reversed) ?_apply(o, back: true)];
    onEdits?.call(told);
    events.emit(const Moment(Cue.remove));
    _announce();
    return true;
  }

  void clearLot() {
    final ops = _lotOps();
    if (ops.isNotEmpty) _commit(ops, Cue.remove);
  }

  /// Sustituye lo que haya en la parcela por una casa lista. Se deshace de una vez.
  void place(Prefab p) {
    // Centrada, dejando libre la entrada del puente (lado +X).
    final x0 = math.max(Lot.x0, math.min(Lot.x1 - 4 - p.w, Lot.x0 + (Lot.x1 - Lot.x0 - p.w) ~/ 2));
    final z0 = Lot.z0 + (Lot.z1 - Lot.z0 - p.d) ~/ 2;
    final ops = [..._lotOps(), for (final b in p.blocks) _BlockOp(x0 + b.x, Lot.y + b.y, z0 + b.z, null, BlockCell(b.id, b.rot))];
    final told = [for (final o in ops) ?_apply(o)];
    for (final f in p.furniture) {
      final item = furniture.add(id: f.id, x: x0 + f.x, y: Lot.y + f.y, z: z0 + f.z, rot: f.rot, color: f.color ?? furnitureById[f.id]?.color ?? 0xffffff);
      if (item == null) continue;
      ops.add(_FurnitureOp(item, added: true));
      told.add(FurnitureAdded.of(item));
    }
    _record(ops, Cue.quest);
    onEdits?.call(told);
  }

  // ---------------------------------------------------------------- planes

  void _planRemove() {
    final target = _hit.target;
    if (target is BlockPos) {
      plan
        ..kind = PlanKind.remove
        ..cell = target;
      final h = blockShape(voxels.get(target.x, target.y, target.z)?.id) == BlockShape.slab ? 0.5 : 1.0;
      plan.box.set(target.x + 0.0, target.y + 0.0, target.z + 0.0, target.x + 1.0, target.y + h, target.z + 1.0);
    } else if (target is int) {
      final item = furniture.items[target];
      if (item == null) return;
      plan
        ..kind = PlanKind.remove
        ..uid = target;
      furniture.boxOf(item, plan.box);
    }
  }

  void _planBlock(String id, int rot, double px, double py, double pz) {
    final target = _hit.target, shape = blockShape(id);
    if (shape == null) return;
    final int x, y, z;
    if (target is BlockPos) {
      x = target.x + _hit.nx;
      y = target.y + _hit.ny;
      z = target.z + _hit.nz;
    } else {
      x = (px + _hit.nx * _eps).floor();
      y = (py + _hit.ny * _eps).floor();
      z = (pz + _hit.nz * _eps).floor();
    }
    plan
      ..kind = PlanKind.block
      ..id = id
      ..rot = shape == BlockShape.stairs ? rot : 0
      ..cell = BlockPos(x, y, z)
      ..error = world.canBuild(x, y, z);
    if (plan.error != null) return;
    if (voxels.get(x, y, z) != null) {
      plan.error = 'Ya hay un bloque';
    } else if (voxels.count >= maxBlocks) {
      plan.error = 'Llegaste al máximo de bloques';
    } else {
      _volume.set(x + 0.0, y + 0.0, z + 0.0, x + 1.0, y + (shape == BlockShape.slab ? 0.5 : 1.0), z + 1.0);
      if (_touchesFurniture()) {
        plan.error = 'Ahí hay un mueble';
      } else if (_touchesPeople()) {
        plan.error = 'Hay alguien ahí';
      }
    }
  }

  void _planFurniture(FurnitureTool t, int rot, double x, double y, double z) {
    final def = furnitureById[t.id];
    if (def == null) return;
    final nx = _hit.nx, ny = _hit.ny, nz = _hit.nz, wall = ny == 0, onFurniture = _hit.target is int;
    String? error;
    if (def.mount == Mount.wall) {
      if (wall) rot = quarterTurn(math.atan2(nx, nz));
      if (!wall || onFurniture) error = 'Apunta a una pared';
    }
    final h = def.h, sd = def.d, w = def.widthAt(rot), d = def.depthAt(rot);
    if (def.mount == Mount.wall) {
      x += nx * sd / 2;
      y = math.max(((y + ny * sd / 2 - h / 2) / _snap).round() * _snap, 0);
      z += nz * sd / 2;
      if (nx == 0) x = _snapped(x, w);
      if (nz == 0) z = _snapped(z, d);
    } else {
      // Contra un muro: se separa lo justo y baja hasta el suelo.
      if (wall) {
        x += nx * (w / 2 + _eps);
        z += nz * (d / 2 + _eps);
      }
      if (def.action == FurnitureAction.door) {
        x = x.floor() + 0.5;
        z = z.floor() + 0.5;
      } else {
        x = _snapped(x, w);
        z = _snapped(z, d);
      }
      if (ny < 1) y = _floorBelow(x, y + 0.05, z);
      if (onFurniture && def.mount != Mount.top) error = 'Ponlo en el suelo';
      if (onFurniture && def.mount == Mount.top && !wall) y = furniture.topAt(x, y + 0.05, z) ?? y;
    }
    plan
      ..kind = PlanKind.furniture
      ..id = t.id
      ..color = t.color
      ..rot = rot
      ..x = x
      ..y = y
      ..z = z
      ..error = error ?? world.canBuild(x.floor(), (y + _eps).floor(), z.floor());
    if (plan.error != null) return;
    if (furniture.items.length >= maxFurniture) {
      plan.error = 'Llegaste al máximo de muebles';
      return;
    }
    _volume.set(x - w / 2 + _eps, y + _eps * 2, z - d / 2 + _eps, x + w / 2 - _eps, y + math.max(h, 0.1) - _eps, z + d / 2 - _eps);
    if (_touches(voxels) || _touches(world) || !furniture.fits(id: t.id, x: x, y: y, z: z, rot: rot)) {
      plan.error = 'No cabe ahí';
    } else if (!def.soft && _touchesPeople()) {
      plan.error = 'Hay alguien ahí';
    }
  }

  /// Altura del bloque o terreno bajo un punto.
  double _floorBelow(double x, double y, double z) {
    _down.set(x, y, z, 0, -1, 0);
    _downHit.reset(6);
    world.raycast(_down, _downHit);
    voxels.raycast(_down, _downHit);
    return y - _downHit.distance;
  }

  bool _touches(Obstacle o) {
    _solids.clear();
    o.collect(_volume, _solids);
    for (var i = 0; i < _solids.length; i++) {
      if (_solids[i].overlaps(_volume, _eps)) return true;
    }
    return false;
  }

  /// Todos los muebles cuentan, también los que se atraviesan (puertas abiertas, alfombras, cuadros).
  bool _touchesFurniture() {
    for (final p in furniture.items.values) {
      furniture.boxOf(p, _other);
      if (_other.overlaps(_volume, _eps)) return true;
    }
    return false;
  }

  bool _touchesPeople() {
    player.bodyBox(_other);
    return _other.overlaps(_volume, _eps) || _touches(people);
  }

  // ---------------------------------------------------------------- cambios

  _BlockOp _erase(BlockPos p) => _BlockOp(p.x, p.y, p.z, voxels.get(p.x, p.y, p.z), null);

  /// Con la mesa se va lo que tiene encima, de arriba abajo; deshacer lo devuelve todo.
  List<_Op> _removal(int uid) {
    final uids = [uid];
    for (var i = 0; i < uids.length; i++) {
      for (final on in furniture.onTopOf(uids[i])) {
        if (!uids.contains(on)) uids.add(on);
      }
    }
    return [
      for (final u in uids.reversed)
        if (furniture.items[u] case final item?) _FurnitureOp(item, added: false),
    ];
  }

  List<_Op> _lotOps() {
    final ops = <_Op>[
      for (final p in furniture.items.values)
        if (Lot.contains(p.x, p.z)) _FurnitureOp(p, added: false),
    ];
    voxels.forEach((x, y, z, c) {
      if (Lot.contains(x + 0.5, z + 0.5)) ops.add(_BlockOp(x, y, z, c, null));
    });
    return ops;
  }

  void _commit(List<_Op> ops, Cue cue) {
    final told = [for (final o in ops) ?_apply(o)];
    _record(ops, cue);
    onEdits?.call(told);
  }

  void _record(List<_Op> ops, Cue cue) {
    _history.add(ops);
    if (_history.length > _maxHistory) _history.removeAt(0);
    events.emit(Moment(cue));
    _announce();
  }

  /// Devuelve lo que cambió, o null si no pudo ser.
  Edit? _apply(_Op o, {bool back = false}) {
    switch (o) {
      case _BlockOp(:final x, :final y, :final z):
        final before = voxels.valueAt(x, y, z);
        if (!voxels.set(x, y, z, back ? o.before : o.after)) return null;
        _count(x, z, before, voxels.valueAt(x, y, z));
        return BlockEdit(x, y, z, voxels.valueAt(x, y, z));
      case _FurnitureOp(:final item, :final added) when added != back:
        final p = furniture.add(uid: item.uid, id: item.id, x: item.x, y: item.y, z: item.z, rot: item.rot, color: item.color, on: item.on);
        return p == null ? null : FurnitureAdded.of(p);
      case _FurnitureOp(:final item):
        return furniture.remove(item.uid) == null ? null : FurnitureRemoved(item.uid);
    }
  }

  void _count(int x, int z, int before, int after) {
    if (Lot.contains(x + 0.5, z + 0.5)) _lotBlocks += (after == 0 ? 0 : 1) - (before == 0 ? 0 : 1);
  }

  // ---------------------------------------------------------------- con más gente

  /// Pone tal cual lo que otra persona hizo.
  void receive(List<Edit> edits) {
    if (edits.isEmpty) return;
    edits.forEach(_place);
    if (edits.any((e) => e is! FurnitureTurned)) _announce();
  }

  bool _place(Edit e) {
    switch (e) {
      case BlockEdit(:final x, :final y, :final z, :final value):
        final before = voxels.valueAt(x, y, z);
        if (!voxels.setValue(x, y, z, value)) return false;
        _count(x, z, before, value);
      case FurnitureAdded(:final uid, :final id, :final x, :final y, :final z, :final rot, :final color, :final on):
        return furniture.items.containsKey(uid) || furniture.add(uid: uid, id: id, x: x, y: y, z: z, rot: rot, color: color, on: on) != null;
      case FurnitureRemoved(:final uid):
        furniture.remove(uid);
      case FurnitureTurned(:final uid, :final on, :final back):
        furniture.turn(uid, on: on, back: back);
    }
    return true;
  }

  /// Lo que pide una visita, revisado: se pone lo que valga y de lo demás se dice cómo estaba.
  /// Sin [building] solo valen las puertas y los interruptores.
  ({List<Edit> done, List<Edit> undo}) review(List<Edit> edits, {required bool building}) {
    final done = <Edit>[], undo = <Edit>[];
    for (final e in edits) {
      if (_fair(e, building) && _place(e)) {
        done.add(e);
      } else if (e is BlockEdit) {
        undo.add(BlockEdit(e.x, e.y, e.z, voxels.valueAt(e.x, e.y, e.z)));
      } else if (e is FurnitureAdded) {
        undo.add(FurnitureRemoved(e.uid));
      } else if (e is FurnitureRemoved) {
        if (furniture.items[e.uid] case final p?) undo.add(FurnitureAdded.of(p));
      }
    }
    if (done.any((e) => e is! FurnitureTurned)) _announce();
    return (done: done, undo: undo);
  }

  bool _fair(Edit e, bool building) => switch (e) {
    FurnitureTurned() => true,
    _ when !building => false,
    BlockEdit(value: 0) || FurnitureRemoved() => true,
    BlockEdit(:final x, :final y, :final z, :final value) =>
      Grid.contains(x, y, z) && (voxels.valueAt(x, y, z) == 0 || voxels.valueAt(x, y, z) == value) && world.canBuild(x, y, z) == null,
    FurnitureAdded(:final x, :final y, :final z) => world.canBuild(x.floor(), (y + _eps).floor(), z.floor()) == null,
  };

  /// Los muebles con su número, para que en las dos islas sean los mismos.
  List<Edit> get furnishings => [for (final p in furniture.items.values) FurnitureAdded.of(p)];

  /// Cambia toda la casa por otra. [blocks] como lo guarda la cuadrícula.
  void move(Object? blocks, List<Edit> furnishings) {
    voxels.load(blocks);
    furniture.clear();
    furnishings.whereType<FurnitureAdded>().forEach(_place);
    reset();
  }

  void _announce() {
    final counts = <String, int>{};
    for (final p in furniture.items.values) {
      if (Lot.contains(p.x, p.z)) counts[p.id] = (counts[p.id] ?? 0) + 1;
    }
    events.emit(HomeChanged(_lotBlocks, counts, mine: !visiting));
  }

  static double _length(double x, double y, double z) => math.sqrt(x * x + y * y + z * z);

  /// Ajusta el centro para que los bordes caigan en la cuadrícula de medio metro.
  static double _snapped(double c, double size) => ((c - size / 2) / _snap).round() * _snap + size / 2;
}
