class_name DeepThings
extends RefCounted
## What stands and hangs in a wide dungeon (Deep3D), laid by rule from its plan: wall lamps where the game has them, niches and cloths where it hangs them
## (CaveView.face_decor), graves (DecorView.pick_cave), what stands in the corners, the room one comes into, the second dungeon's roots and pods. Nobody
## bumps into any of it: it stands on the strip under a wall, where nobody walks.
##
## The shrine and the pillars are the game's own things (they break): Cards3D stands them there, with these pieces (key_of); only their shade, and the
## shrine's fire while it burns, are laid here.

## IMPL (the look the art was made for), in units: a figure's height, the footing's, a wall that has room for a niche or a cloth, one for roots.
const H: float = DeepFloor.FIGURE
const FOOTING: float = 5.0 / 32.0
const HANGS_FROM: float = 1.3 * H
const ROOTS_FROM: float = 0.55 * H
const HUNG: Array[StringName] = [&"cloth", &"cloth1", &"rag"]
## Lamps: IMPL, light by eye with the art.
const TORCH_LIGHT: Color = Color("#ffa956")
const TORCH: Vector2 = Vector2(6.6, 2.3)  ## how far, how strong
const BRAZIER_FORCE: float = 2.7
const STAIR_LIGHT: Color = Color("#ffdca0")
const STAIR: Vector2 = Vector2(4.6, 0.45)
const SHRINE_LIGHT: Color = Color("#ff6a34")
const SHRINE: Vector2 = Vector2(5.4, 2.0)
## Over ground that is only sick: dust and the colour of its veins. The bright olive is what hurts (fable-corrupted/prompts.md), so none of it
## drifts here. (The pods' own light is still green: DeepAir.SICK_LIGHT.)
const SPORES: Array[Color] = [Color(0.36, 0.29, 0.36), Color(0.36, 0.16, 0.42)]
## The room one comes into, by how far (tiles) from the stairs' first one.
const WELCOME: Array[Dictionary] = [
	{-5: [&"keg"], -4: [&"niche1"], -3: [&"pots1"], -1: [&"cloth1", &"pots0"], 2: [&"cloth1", &"candles1"], 4: [&"niche0"], 5: [&"niche2", &"candles0"]},
	{-5: [&"niche_old"], -4: [&"pots2"], -3: [&"rag", &"candles0"], -1: [&"candles1"], 2: [&"pots1"], 4: [&"rag", &"candles0"], 5: [&"niche_old"], 6: [&"drum_b"]}]
const WELCOME_GRAVES: Dictionary[int, int] = {-4: 0, -2: 1, 3: 0, 5: 1}
const GRAVES_SOUTH: int = 4

var plan: DeepPlan
var lot: DeepLot
var roots: DeepRoots


func _init(p_plan: DeepPlan, p_lot: DeepLot) -> void:
	plan = p_plan
	lot = p_lot
	lot.turned = plan.turned
	roots = DeepRoots.new(plan, lot)


## The piece that stands for one of Cards3D's solids of a dungeon (&"": none).
static func key_of(solid: StringName) -> StringName:
	return solid if DeepPieces.has(StringName("things/" + solid)) else &""


static func grave_at(plan: DeepPlan, c: Vector2i) -> int:
	if plan.stairs.has_area() and not plan.second and c.y == plan.stairs.position.y + GRAVES_SOUTH and WELCOME_GRAVES.has(c.x - plan.stairs.position.x) \
			and plan.kind(c.x, c.y + 1) == DeepPlan.Kind.OPEN and not plan.dug(c.x, c.y):
		return WELCOME_GRAVES[c.x - plan.stairs.position.x]
	return plan.graves.get(c, -1) % 2 if plan.graves.has(c) else -1


func tile(x: int, y: int) -> void:
	var c: Vector2i = Vector2i(x, y)
	var k: DeepPlan.Kind = plan.kind(x, y)
	match k:
		DeepPlan.Kind.FOOT:
			if plan.lamp_over(x, y - 1) or plan.fires.has(c) and plan.fires[c] == DeepCut.Facing.NORTH:
				_torch(x, y)
			elif not plan.dug(x, y):
				_under_wall(x, y)
		DeepPlan.Kind.OPEN:
			if plan.is_relic(c) and plan.lies(x, y) == DeepFloor.POT:  # by the wall, if that stands and no lamp does before it
				lot.put(&"pots2", Vector3(x + 0.5, 0.0, y - 0.8 if plan.kind(x, y - 1) == DeepPlan.Kind.FOOT and not plan.lamp_over(x, y - 2) else y + 0.5))
			var grave: int = grave_at(plan, c)
			if grave >= 0:
				lot.put(StringName("grave%d" % grave), Vector3(x + 0.5, 0, y))
			if plan.second and not plan.third and sick_before(x, y) > 0.0:
				roots.along_side(x, y)
			var spot: DeepSpots.Spot = plan.spots.by_tile.get(c)
			if spot != null and spot.what == DeepSpots.What.ROOTS and plan.sick(x, y) and not plan.third:
				roots.creep(spot, x, y)
		DeepPlan.Kind.ROCK:
			if plan.second and not plan.third:
				roots.over(x, y)
	if k == DeepPlan.Kind.FOOT or k == DeepPlan.Kind.OPEN:
		if plan.second and plan.sick(x, y):
			for i: int in 2:
				lot.mote(Vector3(x + _chance(x + i, y + 70), 0.05, y + _chance(x + i, y + 71)), SPORES[0 if _chance(x + i, y + 73) < 0.6 else 1], _chance(x + i, y + 72))
		if plan.third:
			DeepThird.over_lava(lot, plan, x, y)
			if plan.fires.has(c) and (plan.fires[c] != DeepCut.Facing.NORTH or k == DeepPlan.Kind.OPEN):  # or its wall was dug away
				_fire(c, plan.fires[c])
	if plan.shrine.has_area() and c == plan.shrine.position:
		lot.put(&"shrine" if plan.shrine_burns else &"shrine_broken", shrine_at(plan), false, 1.0, false)
		if plan.shrine_burns:
			_lamp(Vector3(x + 1.5, 1.25 * H, y + 2.0), SHRINE_LIGHT, SHRINE)
	if plan.pillars.has(c):
		lot.put(&"pillar_saint_0" if plan.second else &"pillar_leader_0", pillar_at(c), false, 1.0, false)


static func shrine_at(plan: DeepPlan) -> Vector3:
	return Vector3(plan.shrine.position.x + 1.5, 0, plan.shrine.position.y + 1.0)


static func pillar_at(c: Vector2i) -> Vector3:
	return Vector3(c.x + 0.5, 0, c.y + 0.5)


static func _chance(x: int, y: int) -> float:
	return DeepPlan.hash01(x, y)


func _lamp(at: Vector3, tint: Color, reach_force: Vector2) -> void:
	lot.lamps.append(DeepLamps.Lamp.new(at, tint, reach_force.x, reach_force.y))


## The lamp that hangs on the rock over (x, y): here it stands on the strip under it.
func _torch(x: int, y: int) -> void:
	var large: bool = plan.boss_room >= 0 and plan.rooms[plan.boss_room].has_point(Vector2i(x, y)) or _chance(x + 40, y) < 0.22
	var foot: float = 0.0 if plan.dug(x, y) else FOOTING
	if large:
		lot.put(&"brazier", Vector3(x + 0.5, foot, y + 0.30))
	else:
		lot.put(StringName("torch%d" % int(_chance(x, y + 9) * 2)), Vector3(x + 0.5, foot, y + 0.26), _chance(x + 3, y) < 0.5)
	lot.soot.append(Vector4(x + 0.5, 1.2 if large else 1.75, y + 0.14 + (DeepThird.FRONT if plan.third else 0.0), minf(plan.high(x, y - 1).y + 0.2, 2.9)))
	_lamp(Vector3(x + 0.5, 1.6 * H if large else 1.15 * H, y + 1.05), TORCH_LIGHT, Vector2(TORCH.x, BRAZIER_FORCE if large else TORCH.y))


## One of the fires along the boss's other walls (DeepHall).
func _fire(c: Vector2i, side: DeepCut.Facing) -> void:
	var at: Vector3 = DeepHall.at(c, side)
	lot.put(&"brazier", at)
	_lamp(Vector3(c.x + 0.5, 1.6 * H, c.y + 0.5), TORCH_LIGHT, Vector2(TORCH.x, BRAZIER_FORCE))


func _on_stairs(x: int, y: int) -> bool:
	return plan.stairs.has_area() and y == plan.stairs.position.y and x >= plan.stairs.position.x and x < plan.stairs.end.x


func _ordered(x: int, y: int) -> Array:
	return WELCOME[int(plan.second)].get(x - plan.stairs.position.x, []) if plan.stairs.has_area() and y == plan.stairs.position.y and not plan.third else []


## Behind the shrine the wall stays bare: its idol stands before it.
func _behind_shrine(x: int, y: int) -> bool:
	return plan.shrine.has_area() and x == plan.shrine.position.x + 1 and absi(y - plan.shrine.position.y) < 4


func _under_wall(x: int, y: int) -> void:
	var c: Vector2i = Vector2i(x, y)
	var wall: float = plan.high(x, y - 1).y
	var order: Array = _ordered(x, y)
	if _on_stairs(x, y):
		if x == plan.stairs.position.x:
			_lamp(Vector3(x + 1.0, H, y + 1.3), STAIR_LIGHT, STAIR)
	elif plan.ore(x, y - 1) > 0:  # nothing before ore: it must be seen
		return
	elif not order.is_empty():
		for what: StringName in order:
			_place_ordered(what, x, y, wall)
	elif plan.in_face.has(c):
		var look: int = plan.in_face[c]
		var cloth: bool = look == Cave3D.HOLES.size()
		if not cloth and _behind_shrine(x, y):
			return
		if wall >= HANGS_FROM:
			if cloth:
				_hang(&"cloth", x, y)
			else:
				lot.put(StringName("niche%d" % look), Vector3(x + 0.5, 0, y))
				if _chance(x + 61, y) < 0.35:
					lot.put(&"candles1", Vector3(x + 0.5 + 0.2 * (_chance(x + 62, y) - 0.5), FOOTING, y + 0.28))
		else:
			_by_chance(x, y, wall)
	else:
		_by_chance(x, y, wall)


func _place_ordered(what: StringName, x: int, y: int, wall: float) -> void:
	if what.begins_with("niche"):
		if wall >= HANGS_FROM:
			lot.put(what, Vector3(x + 0.5, 0, y))
	elif HUNG.has(what):
		if wall >= HANGS_FROM:
			_hang(what, x, y)
	else:
		lot.put(what, Vector3(x + 0.5, FOOTING, y + (0.28 if what.begins_with("candles") else 0.14)))


func _hang(what: StringName, x: int, y: int) -> void:
	lot.put(what, Vector3(x + 0.5, 0, y + (DeepThird.FRONT if plan.third else 0.0)), _chance(x, y + 55) < 0.5 and what != &"cloth")


func _taken(x: int, y: int) -> bool:
	return plan.lamp_over(x, y - 1) or plan.in_face.has(Vector2i(x, y)) or not _ordered(x, y).is_empty() or _on_stairs(x, y) or plan.kind(x, y) != DeepPlan.Kind.FOOT or plan.dug(x, y)


func _room_of(c: Vector2i) -> int:
	for i: int in plan.rooms.size():
		if plan.rooms[i].has_point(c):
			return i
	return -1


## How sick the ground before this tile is, 0 to 1.
func sick_before(x: int, y: int) -> float:
	var n: int = 0
	for v: int in 4:
		for u: int in range(-1, 2):
			n += int(plan.sick(x + u, y + v))
	return n / 12.0


func _by_chance(x: int, y: int, wall: float) -> void:
	var at: Vector3 = Vector3(x + 0.5, FOOTING, y + 0.14)
	var h: float = _chance(x + 101, y + 7)
	var v: float = _chance(x + 33, y + 91)
	var turned: bool = _chance(x + 5, y + 3) < 0.5
	var room_beside: bool = plan.kind(x + 1, y) == DeepPlan.Kind.FOOT and not _taken(x + 1, y)
	if plan.second:
		_by_chance_below(x, y, wall, at, h, v, turned, room_beside)
		return
	var room: int = _room_of(Vector2i(x, y))
	var holy: bool = room >= 0 and room == plan.shrine_room
	if (plan.rock(x - 1, y) or plan.rock(x + 1, y)) and room >= 0:  # in a corner
		if h < 0.34:
			lot.put(&"crate1" if h < 0.17 else &"crate0", at, turned)
		elif h < 0.62:
			lot.put(StringName("pots%d" % int(v * 3)), at, turned)
		else:
			lot.put(&"keg" if h < 0.80 else &"candles0", at, turned)
	elif h < 0.06:
		lot.put(StringName("pots%d" % int(v * 3)), at, turned)
	elif h < 0.13 or holy and h < 0.4:
		lot.put(StringName("candles%d" % int(v * 2)), at, turned)
	elif h < 0.17 and room_beside:
		lot.put(&"drum_a", at + Vector3(0.45, 0, 0), turned)
	elif h < 0.20:
		lot.put(&"crate0", at, turned)
	if wall >= HANGS_FROM and h > 0.20 and room >= 0:
		if holy and v < 0.4:
			_hang(&"cloth", x, y)
		elif v < 0.10:
			_hang(&"cloth1", x, y)
		elif v < 0.22:
			_hang(&"chain1" if turned else &"chain0", x, y)


func _by_chance_below(x: int, y: int, wall: float, at: Vector3, h: float, v: float, turned: bool, room_beside: bool) -> void:
	if plan.third:  # a cave nobody built: a few pots, a chain
		if h < 0.05:
			lot.put(&"pots1", at, turned)
		elif h < 0.10 and wall >= HANGS_FROM:
			_hang(&"chain1" if turned else &"chain0", x, y)
		return
	var sick: float = sick_before(x, y)
	var pods: float = 0.05 + 0.75 * sick
	var hung: bool = wall >= HANGS_FROM and v > 0.76 and v <= 0.90 and v >= pods  # no root through a niche or a chain
	if wall >= ROOTS_FROM and h < 0.16 + 0.7 * sick and not hung:
		roots.down_the_wall(x, y, 2 + int(sick * 2.5))
	if v < pods:
		lot.put(StringName("pods%d" % int(_chance(x + 8, y) * 3)), at + Vector3(0, 0, 0.05), turned)
	elif v > 0.95 and room_beside:
		lot.put(&"drum_b", at + Vector3(0.45, 0, 0), turned)
	elif v > 0.90:
		lot.put(&"pots2" if turned else &"pots1", at, turned)
	elif wall >= HANGS_FROM:
		if v > 0.83:
			lot.put(&"niche_old", Vector3(x + 0.5, 0, y))
		elif v > 0.76:
			_hang(&"chain1" if turned else &"chain0", x, y)
		elif v > 0.70:
			_hang(&"rag", x, y)
