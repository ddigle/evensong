class_name LavaSpill
extends RefCounted
## The third dungeon's lava while its boss sleeps (docs/design/foes.md 8, ○ 총괄): a pool somebody is near runs over every Config.LAVA_SPILL_EVERY_TICKS: a circle
## round it fills up (a pool that rises, as the saint's breath: Arena.Fire.rising) and then the ground in it burns for a while, under players and foes alike
## (Arena.Fire.lava). Unlike the breath it heeds no fight: its place is always in sight, and who leads a foe there gains by it. One at a time round anybody, and a
## pool frozen over (the ice dust's) does not run over, nor one that is frozen while it rises. The boss awake or dead: still.
## Stepped by its arena while someone is on the map (WorldRules.setup_arena). A guest has none: he is told of the circle as of a breath's (NetProtocol.Ground.BREATH) and
## of the fire as of any. Nothing is saved.

## How often it looks (ticks).
const LOOK_TICKS: int = 6

## The pools (DungeonGen.lava_pools: middle and reach, px) and, by the same index, from which tick of `clock` each may run over.
var pools: Array[Vector3] = []
var due: Array[int] = []
var clock: int = 0
## The circle that rises from each (by index), and till when one under way keeps the others near it still.
var rising: Dictionary[int, Arena.Fire] = {}
var busy: Dictionary[int, int] = {}
## Who has seen one (by the player's instance id): the first is none that comes up under him.
var _saw: Dictionary[int, bool] = {}


func setup(world_seed: int, p_pools: Array[Vector3]) -> void:
	pools = p_pools
	for i: int in pools.size():
		due.append(posmod(hash([world_seed, i, "spill"]), Config.LAVA_SPILL_EVERY_TICKS))


func step(a: Arena, players: Array[Player]) -> void:
	if a.boss != null and a.boss.fighting():
		a.hush()
		rising.clear()
		return
	if WorldProgress.boss3_dead(a.data):
		return
	clock += 1
	if clock % LOOK_TICKS != 0:
		return
	for i: int in rising.keys():
		if not a.pools.has(rising[i]):
			rising.erase(i)
		elif frozen(a.data, pools[i]):
			a.drop_pool(rising[i])
			rising.erase(i)
			busy.erase(i)
	for i: int in busy.keys():
		if clock >= busy[i]:
			busy.erase(i)
	var next: int = _next(a, players)
	if next < 0:
		return
	var p: Vector3 = pools[next]
	var middle: Vector2 = Vector2(p.x, p.y)
	if not a.add_pool(middle, reach(p), 0, Config.LAVA_SPILL_INTERVAL_TICKS, 0, false, Config.BREATH_RISE_TICKS):
		return
	rising[next] = a.pools.back()
	rising[next].lava = true
	due[next] = clock + Config.LAVA_SPILL_EVERY_TICKS
	busy[next] = clock + Config.BREATH_RISE_TICKS + Config.LAVA_SPILL_BURN_TICKS + Config.LAVA_SPILL_GAP_TICKS
	a.count("lava_spills")
	for who: Player in players:
		if seen_by(a, who, p):
			_saw[who.get_instance_id()] = true


## The pool that runs over now: of those due with somebody near the one that has waited longest (-1: none).
func _next(a: Arena, players: Array[Player]) -> int:
	var out: int = -1
	for i: int in pools.size():
		if due[i] > clock or out >= 0 and due[i] >= due[out]:
			continue
		var p: Vector3 = pools[i]
		var middle: Vector2 = Vector2(p.x, p.y)
		var near: bool = false
		var new_to_it: bool = false
		for who: Player in players:
			if who.vitals.life == Vitals.Life.DEAD:
				continue
			var far: float = who.sim_position.distance_to(middle)
			near = near or far <= Config.LAVA_SPILL_NEAR_PX
			new_to_it = new_to_it or far <= reach(p) + Config.TILE and not _saw.has(who.get_instance_id())
		if near and not new_to_it and not frozen(a.data, p) \
				and not busy.keys().any(func(o: int) -> bool: return Vector2(pools[o].x, pools[o].y).distance_to(middle) < 2.0 * Config.LAVA_SPILL_NEAR_PX):
			out = i
	return out


## How far from its middle pool `p` burns what stands there (px). Never so little that its circle is drawn as a small one's (Arena.Fire.great).
static func reach(p: Vector3) -> float:
	return maxf(p.z + Config.LAVA_SPILL_PX, Config.BREATH_GREAT_PX)


## Whether any of pool `p` is frozen over.
static func frozen(d: WorldData, p: Vector3) -> bool:
	var from: Vector2i = Vector2i(((Vector2(p.x, p.y) - Vector2(p.z, p.z)) / Config.TILE).floor())
	var to: Vector2i = Vector2i(((Vector2(p.x, p.y) + Vector2(p.z, p.z)) / Config.TILE).floor())
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			if d.in_bounds(Vector2i(x, y)) and d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_LAVA_COLD:
				return true
	return false


## Whether `who` has it on his screen, nothing between.
static func seen_by(a: Arena, who: Player, p: Vector3) -> bool:
	var middle: Vector2 = Vector2(p.x, p.y)
	return who.sim_position.distance_to(middle) <= Config.LAVA_SPILL_NEAR_PX and Combat.ground_clear(a.data, middle, who.sim_position)
