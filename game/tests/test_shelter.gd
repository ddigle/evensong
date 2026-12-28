extends "res://tests/base_test.gd"
## A closed, lit room is a shelter (items/shelter.gd): what makes one, what does not, and that it heals (Arena._altar_regen).

const DOOR_AT: Vector2i = Vector2i(12, 14)
const LAMP_AT: Vector2i = Vector2i(11, 12)
const IN: Vector2i = Vector2i(12, 12)


func run() -> Array[String]:
	_check_rule()
	_check_places()
	_check_faces()
	_check_heals()
	_check_altar_first()
	await _check_told()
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
	d = _room(Config.MAP_DUNGEON, Vector2i(5, 6))
	d.set_value(WorldData.Layer.WALL, Vector2i(15, 14), 0)
	d.set_value(WorldData.Layer.WALL, Vector2i(15, 15), 0)
	check_eq(Shelter.look(d, IN), Shelter.State.NONE, "a way out in the side wall")
	d.set_value(WorldData.Layer.WALL, Vector2i(16, 15), Walls.pack(Walls.KIND_STONE, 0))
	d.set_value(WorldData.Layer.WALL, Vector2i(15, 16), Walls.pack(Walls.KIND_STONE, 0))
	check_eq(Shelter.room_of(d, IN).size(), 0, "walled off again, a tile bigger: 26 are too many")
	# a wall torch hangs in the wall over the face
	d = _room()
	d.set_value(WorldData.Layer.PLACEABLE, LAMP_AT, WorldData.PLACEABLE_NONE)
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(13, 10), WorldData.PLACEABLE_WALL_TORCH)
	check(Shelter.holds(d, IN), "a wall torch over the room lights it")
	# a door has to be shut
	d = _room()
	d.set_value(WorldData.Layer.WALL, DOOR_AT, Walls.pack(Walls.KIND_STONE, 0))
	d.set_value(WorldData.Layer.WALL, Vector2i(13, 13), Walls.pack(Walls.KIND_DOOR_OPEN, 0))
	check_eq(Shelter.look(d, IN), Shelter.State.NONE, "an open door standing in a walled room is none")


## The face row lets nobody through: a hole beside or in it opens no room, and a comb of them costs little.
func _check_faces() -> void:
	var d: WorldData = _room()
	d.set_value(WorldData.Layer.WALL, Vector2i(15, 12), 0)
	check(Walls.blocks(d, Vector2i(15, 12)) and Shelter.holds(d, IN), "ore dug out of the side wall: its hole is all face, still closed")
	d.set_value(WorldData.Layer.WALL, Vector2i(15, 13), 0)
	check(not Walls.blocks(d, Vector2i(15, 13)) and Shelter.look(d, IN) == Shelter.State.NONE, "two high, one walks out")
	d = _room()
	d.set_value(WorldData.Layer.WALL, Vector2i(12, 10), Walls.pack(Walls.KIND_DOOR, 0))
	d.set_value(WorldData.Layer.WALL, DOOR_AT, Walls.pack(Walls.KIND_STONE, 0))
	check(Shelter.holds(d, IN), "the door in the north wall, over its face")
	d.set_value(WorldData.Layer.WALL, Vector2i(12, 10), Walls.pack(Walls.KIND_DOOR_OPEN, 0))
	check_eq(Shelter.look(d, IN), Shelter.State.NONE, "that one open: one walks out under it")
	d = WorldData.new(Vector2i(200, 200))
	d.map_id = Config.MAP_DUNGEON
	for y: int in range(0, 200, 2):
		for x: int in 200:
			d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_ROCK, 0))
	for y: int in 200:
		d.set_value(WorldData.Layer.WALL, Vector2i(100, y), 0)
	var from: int = Time.get_ticks_usec()
	check_eq(Shelter.look(d, Vector2i(100, 100)), Shelter.State.NONE, "a comb of rows one high")
	var took: int = Time.get_ticks_usec() - from
	check(took < 3000, "looked through in %d us" % took)


func _check_places() -> void:
	# the room's tiles: x 10..14, y 11..13
	check_eq(_by(Config.MAP_DUNGEON, Vector2i(14 + Config.SHELTER_KEEP_TILES, 12)), Shelter.State.BY_WAY, "8 tiles off the stairs")
	check_eq(_by(Config.MAP_DUNGEON, Vector2i(15 + Config.SHELTER_KEEP_TILES, 12)), Shelter.State.SHELTER, "9 tiles off them")
	check_eq(_by(Config.MAP_SURFACE, Vector2i(16, 12), WorldData.PLACEABLE_ENTRANCE), Shelter.State.BY_WAY, "a dungeon's way in right outside the wall")
	check_eq(_by(Config.MAP_SURFACE, Vector2i(14 + Config.SHELTER_KEEP_SURFACE_TILES, 12), WorldData.PLACEABLE_ENTRANCE2), Shelter.State.BY_WAY, "3 tiles off")
	check_eq(_by(Config.MAP_SURFACE, Vector2i(15 + Config.SHELTER_KEEP_SURFACE_TILES, 12), WorldData.PLACEABLE_ENTRANCE), Shelter.State.SHELTER, "4 tiles off")
	var d: WorldData = _room()
	var fight: BossFight = BossFight.new()
	fight.room = BossRoom.Layout.new()
	d.boss_fight = fight
	fight.room.room = Rect2i(8, 8, 12, 9)
	check_eq(Shelter.look(d, IN), Shelter.State.BY_BOSS, "in the boss's room")
	fight.room.room = Rect2i(8, 16, 12, 9)
	check_eq(Shelter.look(d, IN), Shelter.State.BY_BOSS, "in his room's north wall")
	fight.room.room = Rect2i(14 + Config.SHELTER_KEEP_TILES, 8, 12, 9)
	check_eq(Shelter.look(d, IN), Shelter.State.BY_BOSS, "8 tiles off it")
	fight.room.room = Rect2i(15 + Config.SHELTER_KEEP_TILES, 8, 12, 9)
	check_eq(Shelter.look(d, IN), Shelter.State.SHELTER, "9 tiles off it")
	check(Shelter.holds(_room(Config.MAP_SURFACE), IN), "on the surface too")


## What the room is with a way in or out at `at`.
func _by(map: int, at: Vector2i, what: int = WorldData.PLACEABLE_EXIT) -> Shelter.State:
	var d: WorldData = _room(map)
	d.set_value(WorldData.Layer.PLACEABLE, at, what)
	return Shelter.look(d, IN)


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


## A shelter in the altar's light: the altar's pace alone.
func _check_altar_first() -> void:
	var d: WorldData = _room(Config.MAP_SURFACE)
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var p: Player = Player.new()
	p.setup(d, "miner", Arena.spawn_feet(IN))
	var all: Array[Player] = [p]
	a.safe = SafeZone.new(p.sim_position, 100.0)
	check(Shelter.holds(d, IN), "both at once")
	p.vitals.hp = 50
	for t: int in Config.ALTAR_REGEN_DELAY_TICKS + Config.ALTAR_REGEN_TICKS * 10:
		a.step(all)
	check_eq(p.vitals.hp, 50 + 10 * Config.ALTAR_REGEN_HP, "the altar's pace, nothing on top")
	p.free()


## The notes: each once in a session, however often the door is shut.
func _check_told() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var home: WorldData = main.player.data
	var d: WorldData = _room()
	d.set_value(WorldData.Layer.PLACEABLE, LAMP_AT, WorldData.PLACEABLE_NONE)
	main.player.data = d
	main.player.sim_position = Arena.spawn_feet(IN)
	main._ticks_run = 0
	var told: Array[int] = []
	for i: int in 2:
		main.hud._note_texts.clear()
		d.set_value(WorldData.Layer.WALL, DOOR_AT, Walls.pack(Walls.KIND_DOOR_OPEN, 0))
		main._look_for_shelter()
		d.set_value(WorldData.Layer.WALL, DOOR_AT, Walls.pack(Walls.KIND_DOOR, 0))
		main._look_for_shelter()
		told.append(main.hud._note_texts.count(NamesKo.SHELTER_DARK))
	check_eq(told, [1, 0] as Array[int], "shut in the dark twice: told of once")
	main.player.data = home
	main.queue_free()
	await await_frames(1)
