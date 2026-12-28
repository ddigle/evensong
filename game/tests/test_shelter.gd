extends "res://tests/base_test.gd"
## A closed, lit room is a shelter (items/shelter.gd): what makes one, what does not, and that it heals (Arena._altar_regen).

const DOOR_AT: Vector2i = Vector2i(12, 14)
const LAMP_AT: Vector2i = Vector2i(11, 12)
const IN: Vector2i = Vector2i(12, 12)


func run() -> Array[String]:
	_check_rule()
	_check_places()
	_check_heals()
	await _check_hearth()
	return failures


## Bare ground with a room of 5 x 3 tiles (its top row the wall's face), a shut door in the south wall and a lantern.
func _room(map: int = Config.MAP_DUNGEON, size: Vector2i = Vector2i(5, 3)) -> WorldData:
	var d: WorldData = WorldData.new(Vector2i(60, 40))
	d.map_id = map
	var r: Rect2i = Rect2i(Vector2i(10, 11), size)
	for y: int in range(r.position.y - 1, r.end.y + 1):
		for x: int in range(r.position.x - 1, r.end.x + 1):
			if not r.has_point(Vector2i(x, y)):
				d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_ROCK if x < r.position.x else Walls.KIND_STONE, 0))
	d.set_value(WorldData.Layer.WALL, Vector2i(DOOR_AT.x, r.end.y), Walls.pack(Walls.KIND_DOOR, 0))
	d.set_value(WorldData.Layer.PLACEABLE, LAMP_AT, WorldData.PLACEABLE_LANTERN)
	return d


func _check_rule() -> void:
	var d: WorldData = _room()
	check(Shelter.holds(d, IN) and Shelter.holds(d, LAMP_AT), "closed, lit and small: a shelter")
	check(not Shelter.holds(d, Vector2i(30, 30)) and not Shelter.holds(d, DOOR_AT) and not Shelter.holds(d, Vector2i(-1, 0)), "outside, in the wall, off the map: none")
	d.set_value(WorldData.Layer.WALL, DOOR_AT, Walls.pack(Walls.KIND_DOOR_OPEN, 0))
	check_eq(Shelter.look(d, IN), Shelter.State.NONE, "the door open: none")
	d.set_value(WorldData.Layer.WALL, DOOR_AT, Walls.pack(Walls.KIND_STONE, 0))
	check_eq(Shelter.look(d, IN), Shelter.State.NONE, "no door: a hole in the rock")
	d = _room()
	d.set_value(WorldData.Layer.PLACEABLE, LAMP_AT, WorldData.PLACEABLE_NONE)
	check_eq(Shelter.look(d, IN), Shelter.State.CLOSED_DARK, "no light")
	d.set_value(WorldData.Layer.PLACEABLE, IN, WorldData.PLACEABLE_TORCH)
	check(Shelter.holds(d, IN), "a torch will do")
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(13, 12), WorldData.PLACEABLE_CHEST)
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(13, 13), WorldData.PLACEABLE_CHEST)
	check(Shelter.holds(d, Vector2i(14, 12)), "furniture parts no room")
	# the floor: the face row does not count
	check(Shelter.holds(_room(Config.MAP_DUNGEON, Vector2i(5, 6)), IN), "25 tiles of floor")
	check(not Shelter.holds(_room(Config.MAP_DUNGEON, Vector2i(6, 6)), IN), "30 are too many")


func _check_places() -> void:
	var d: WorldData = _room()
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(20, 12), WorldData.PLACEABLE_EXIT)
	check_eq(Shelter.look(d, IN), Shelter.State.NOT_HERE, "by the stairs")
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(20, 12), WorldData.PLACEABLE_NONE)
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(40, 12), WorldData.PLACEABLE_EXIT)
	check(Shelter.holds(d, IN), "well off them")
	var fight: BossFight = BossFight.new()
	fight.room = BossRoom.Layout.new()
	fight.room.room = Rect2i(8, 8, 12, 9)
	d.boss_fight = fight
	check_eq(Shelter.look(d, IN), Shelter.State.NOT_HERE, "in the boss's room")
	fight.room.room = Rect2i(30, 20, 12, 9)
	check(Shelter.holds(d, IN), "beside another room of his")
	var home: WorldData = _room(Config.MAP_SURFACE)
	check(Shelter.holds(home, IN), "on the surface too")


func _check_heals() -> void:
	var d: WorldData = _room()
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var p: Player = Player.new()
	p.setup(d, "miner", Arena.spawn_feet(IN))
	var all: Array[Player] = [p]
	p.vitals.hp = 50
	for t: int in Config.ALTAR_REGEN_DELAY_TICKS:
		a.step(all)
	check_eq(p.vitals.hp, 50, "nothing during the wait")
	for t: int in Config.SHELTER_REGEN_TICKS * 5:
		a.step(all)
	check_eq(p.vitals.hp, 55, "then a point every two seconds")
	p.vitals.hp -= 5
	for t: int in Config.ALTAR_REGEN_DELAY_TICKS:
		a.step(all)
	check_eq(p.vitals.hp, 50, "a hit starts the wait over")
	d.set_value(WorldData.Layer.WALL, DOOR_AT, Walls.pack(Walls.KIND_DOOR_OPEN, 0))
	for t: int in Config.SHELTER_REGEN_TICKS * 3 + Config.ALTAR_REGEN_DELAY_TICKS:
		a.step(all)
	check_between(p.vitals.hp, 50, 51, "the door opened: no more")
	p.free()


func _check_hearth() -> void:
	var d: WorldData = _room()
	var at: Vector2 = Shelter.middle_of(d, IN)
	check(at.is_finite() and not Walls.blocks(d, Vector2i((at / Config.TILE).floor())), "the light stands on the floor: %s" % at)
	check(not Shelter.middle_of(d, Vector2i(30, 30)).is_finite(), "no closed room: nowhere")
	var parent: Node2D = add_node(Node2D.new()) as Node2D
	var h: HearthLight = HearthLight.new()
	h.step(parent, Vector2.INF)
	check(h.light == null, "none before he rests")
	h.step(parent, at)
	var first: float = h.light.energy
	for i: int in HearthLight.UP_TICKS + 1:
		h.step(parent, at)
	check(h.light.energy > first and h.light.energy > HearthLight.ENERGY * 0.9 and h.light.position == at, "it comes up")
	h.step(parent, at, 0.5)
	check(h.light.energy < HearthLight.ENERGY * 0.6 and h.light.energy > 0.0, "at dusk half of it")
	h.step(parent, at, 0.0)
	check(not h.light.enabled, "by day none, like the lamps")
	for i: int in HearthLight.OUT_TICKS + 1:
		h.step(parent, Vector2.INF)
	check(h.light == null and h.lit == 0.0, "the door open: out")
	h.step(parent, at)
	var other: Node2D = add_node(Node2D.new()) as Node2D
	h.step(other, at)
	check(h.light != null and h.light.get_parent() == other, "on another map it stands there")
	await await_frames(1)
	check(parent.get_child_count() == 0, "and is gone here")
