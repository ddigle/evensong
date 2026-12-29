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
	await _check_hearth()
	await _check_hearth_below()
	_check_altar_first()
	await _check_told()
	await _check_flag()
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
	p.meal.fill()
	for t: int in Config.SHELTER_REGEN_TICKS * 10:
		a.step(all)
	check_eq(p.vitals.hp, 70, "with a soup eaten a point every second")
	p.meal.soup = 0
	p.vitals.hp = 50
	for t: int in Config.ALTAR_REGEN_DELAY_TICKS:
		a.step(all)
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
	for i: int in HearthLight.UP_TICKS:
		h.step(parent, at)
	var other: Node2D = add_node(Node2D.new()) as Node2D
	h.step(other, at)
	check(h.light != null and h.light.get_parent() == other and h.lit < 0.1, "among another map's lamps it comes up anew")
	await await_frames(1)
	check(parent.get_child_count() == 0, "and is gone here")
	for i: int in HearthLight.UP_TICKS:
		h.step(other, at)
	h.light.free()
	h.step(other, at)
	check(h.light != null and h.lit < 0.1, "freed with its map: anew too")
	for size: Vector2i in [Vector2i(5, 3), Vector2i(4, 5), Vector2i(4, 3), Vector2i(2, 6)]:
		var room: WorldData = _room(Config.MAP_DUNGEON, size)
		var middles: Dictionary[Vector2, bool] = {}
		for c: Vector2i in Shelter.room_of(room, Vector2i(11, 12)):
			middles[Shelter.middle_of(room, c)] = true
		check_eq(middles.size(), 1, "one middle wherever in the room of %s he stands" % size)


## Through Main: in a shelter down in a dungeon the light comes up there, stays as he walks about, and is gone with him.
func _check_hearth_below() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var home: WorldData = main.player.data
	var below: GameWorld = main.worlds.get(Config.MAP_DUNGEON)
	check(below != null, "a dungeon to go to")
	if below != null:
		var d: WorldData = _room()
		var was: WorldData = below.data
		below.data = d
		main._show_map(Config.MAP_DUNGEON)
		main.player.data = d
		var least: float = INF
		var cells: Array[Vector2i] = [IN, Vector2i(10, 12), Vector2i(14, 13), Vector2i(12, 13)]
		for i: int in 260:
			main._ticks_run = i
			main.player.sim_position = Arena.spawn_feet(cells[i / 40 % cells.size()])
			main._look_for_shelter()
			if i > HearthLight.UP_TICKS + 5:
				least = minf(least, main._hearth.light.energy if main._hearth.light != null else 0.0)
		check(main._hearth.light != null and main._hearth.light.get_parent() == below.lighting.torches, "it stands among the dungeon's lamps")
		check(least > HearthLight.ENERGY * 0.8, "it stays up while he walks about in there: %.2f at the least" % least)
		main._show_map(Config.MAP_SURFACE)
		main.player.data = home
		main._ticks_run = 1
		main._look_for_shelter()
		check(main._hearth.light == null and not main._hearth_at.is_finite(), "back up: none")
		below.data = was
	main.queue_free()
	await await_frames(1)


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


## --test-shelter: on the surface and in a dungeon he stands in one.
func _check_flag() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.put_test_shelter()
	check(Shelter.holds(main.world.data, Aim.feet_cell(main.player.sim_position)), "a room on the surface, and he is in it")
	check(not SafeZone.for_world(main.world.data).is_in_safe_zone(main.player.sim_position), "out of the altar's light")
	main.queue_free()
	await await_frames(1)
