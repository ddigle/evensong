extends "res://tests/base_test.gd"
## What each class's full page gives (docs/design/life.md 3; Collection.boon): with it lit and without, by whom, and that it goes no further. The archer's
## arrows: tests/test_collection.gd.
const C := preload("res://tests/test_collection.gd")
const NetMapsTest := preload("res://tests/test_net_maps.gd")
const MiningTest := preload("res://tests/test_mining.gd")
const BuriedTest := preload("res://tests/test_buried_room.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	Mining.crystals_on = false
	_check_whose()
	_check_channel()
	_check_quake()
	_check_buried()
	_check_heal()
	_check_field()
	await _check_told()
	await _check_rings()
	await _check_session()
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	Mining.crystals_on = true
	return failures


func _player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	p.gear_on = true
	_nodes.append(p)
	return p


## Page `page` of `d`'s collection is full.
static func light(d: WorldData, page: String) -> void:
	d.collection.put_test_page(page)


func _check_whose() -> void:
	var d: WorldData = C.open_world()
	for id: String in Config.CLASSES:
		var one: Player = _player(d, id, Vector2(100, 100))
		d.collection.put_test_page(id, 4)
		check(not Collection.boon(one), "%s: four of five" % id)
		d.collection.take_lit()
		light(d, id)
		check(Collection.boon(one) and d.collection.take_lit().has(StringName(id)), "%s: the fifth lights it" % id)
	check(not Collection.boon(null) and not Collection.boon(_player(WorldData.new(Vector2i(20, 20)), "miner", Vector2(100, 100))), "nobody's, no collection")
	var other: WorldData = C.open_world()
	light(other, "miner")
	check(not Collection.boon(_player(other, "cleric", Vector2(100, 100))), "a full page is its class's alone")


func _check_channel() -> void:
	for lit: bool in [false, true]:
		var d: WorldData = C.open_world()
		if lit:
			light(d, "paladin")
		var p: Player = _player(d, "paladin", Vector2(100, 100))
		p.channel_tick = 60
		check(p.take_hit(10) != 0 and p.vitals.hp == Config.PLAYER_HP_MAX - 10, "the blow is taken whole")
		check_eq(p.channel_tick, 60 if lit else 0, "lit %s: the purification goes on or breaks" % lit)
		check_eq(p.vitals.hurt_ticks == 0, lit, "lit %s: he stands firm in it alone" % lit)
		p.channel_tick = 0
		p.vitals.invuln_ticks = 0
		p.take_hit(10)
		check(p.vitals.hurt_ticks > 0, "not purifying: he flinches as ever")
		p.vitals.invuln_ticks = 0
		p.channel_tick = 60
		p.take_hit(Config.PLAYER_HP_MAX)
		check(p.vitals.life == Vitals.Life.DOWN and p.channel_tick == 0, "going down breaks it")


## A room of rock three tiles thick round feet in the middle of tile (20, 20), a wall built in it and one with a torch.
static func _den() -> WorldData:
	var d: WorldData = WorldData.new(Vector2i(60, 40))
	d.map_id = Config.MAP_DUNGEON
	d.collection = Collection.new()
	for y: int in range(15, 26):
		for x: int in range(15, 26):
			if maxi(absi(x - 20), absi(y - 20)) >= 2:
				d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_ROCK, 0))
	d.set_value(WorldData.Layer.WALL, Vector2i(18, 20), Walls.pack(Walls.KIND_STONE, 0))
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(22, 20), WorldData.PLACEABLE_TORCH)
	return d


func _check_quake() -> void:
	var d: WorldData = _den()
	var a: Arena = C.arena_for(d)
	var p: Player = _player(d, "miner", Vector2(20 * 16 + 8, 20 * 16 + 8))
	var party: Array[Player] = [p]
	check(Skills.land(p, Skills.GROUND_SLAM, a, party).edits.is_empty(), "not lit: the slam leaves the rock")
	light(d, "miner")
	var was: int = p.skills.resource
	for k: int in 3:  # a rock takes six, a miner's blow is two
		var r: Skills.Landed = Skills.land(p, Skills.GROUND_SLAM, a, party)
		check(r.quake.hit.size() > 12 and r.quake.broken.is_empty() == (k < 2), "blow %d: %s" % [k, r.quake.describe()])
		MiningTest._apply(d, r.quake)
		if k == 2:
			check(p.inventory.count_of(Config.MINED_ROCK_ITEM) == r.quake.broken.size(), "the stone is his")
			check(not r.quake.broken.has(Vector2i(16, 20)) and r.quake.broken.has(Vector2i(20, 22)), "as far as the slam reaches")
	check(Walls.kind_at(d, Vector2i(18, 20)) == Walls.KIND_STONE, "what was built stands")
	check(Walls.kind_at(d, Vector2i(22, 20)) == Walls.KIND_ROCK and d.get_value(WorldData.Layer.PLACEABLE, Vector2i(22, 20)) == WorldData.PLACEABLE_TORCH, "a torch and its wall too")
	check(p.skills.resource > was, "his endurance grows as from the pickaxe")
	var b: BossFight = BossFight.new()
	b.room = BossRoom.Layout.new()
	b.room.room = Rect2i(19, 18, 3, 4)
	b.room.walk = Rect2i(19, 19, 3, 3)
	a.boss = b
	check(Skills.land(p, Skills.GROUND_SLAM, a, party).quake == null, "in the boss's room its walls stand")


## The room in the rock (BuriedRoom), slammed open: what lies in it once, though two of the walls round it break in one blow.
func _check_buried() -> void:
	var d: WorldData = BuriedTest._dungeon(1)
	d.collection = Collection.new()
	light(d, "miner")
	var a: Arena = C.arena_for(d)
	var p: Player = _player(d, "miner", BuriedRoom.stand_for_test(d))
	var most: int = 0
	for k: int in 8:
		if BuriedRoom.is_open(d):
			break
		var r: Skills.Landed = Skills.land(p, Skills.GROUND_SLAM, a, [p] as Array[Player])
		most = r.quake.broken.filter(func(c: Vector2i) -> bool: return BuriedRoom.touches(BuriedRoom.site(d), c)).size()
		MiningTest._apply(d, r.quake)
	check(BuriedRoom.is_open(d), "the slam opens it (%d of the rock round it at once)" % most)
	check(most >= 2, "setup: more than one at once")
	var here: Array[StringName] = []
	for id: int in d.drops:
		here.append(d.drops[id].item)
	var wanted: Array[StringName] = []
	wanted.assign(BuriedRoom.lies(d).values())
	here.sort()
	wanted.sort()
	check_eq(here, wanted, "what lay in it lies there, once")


func _check_heal() -> void:
	for lit: bool in [false, true]:
		var d: WorldData = C.open_world()
		if lit:
			light(d, "cleric")
		var a: Arena = C.arena_for(d)
		a.kinds_on = true
		var cleric: Player = _player(d, "cleric", Vector2(100, 100))
		var friend: Player = _player(d, "miner", Vector2(160, 100))
		friend.vitals.hp = 50
		for at: Vector2 in [Vector2(160, 100), Vector2(260, 100)] as Array[Vector2]:
			var fire: Arena.Fire = Arena.Fire.new()
			fire.pos = at
			fire.radius = 12.0
			a.fires.append(fire)
			var pool: Arena.Fire = Arena.Fire.new()
			pool.pos = at
			pool.radius = 12.0
			a.pools.append(pool)
		cleric.action_skill_target = friend.get_instance_id()
		var r: Skills.Landed = Skills.land(cleric, Skills.HEAL, a, [cleric, friend] as Array[Player])
		check(r.ok() and r.healed == Skills.num_i(Skills.HEAL, "heal_hp"), "the heal is what it was")
		check_eq([r.doused, r.cleansed, a.fires.size(), a.pools.size()], [1, 1, 1, 1] if lit else [0, 0, 2, 2], "lit %s: what lies under him, nothing farther" % lit)


func _check_field() -> void:
	for lit: bool in [false, true]:
		var d: WorldData = C.open_world()
		if lit:
			light(d, "herbalist")
		var farm: Farm = Farm.new(d)
		var p: Player = _player(d, "herbalist", Farm.next_to(Vector2i(20, 19)))
		p.facing = RigData.Dir.NORTH
		var row: Array[Vector2i] = [Vector2i(19, 19), Vector2i(20, 19), Vector2i(21, 19)]
		check_eq(Farming.beside(p, row[1]), ([row[0], row[2]] if lit else []) as Array[Vector2i], "left and right of the one he faces")
		check(Farming.beside(_player(d, "miner", p.sim_position), row[1]).is_empty(), "a herbalist's alone")
		p.facing = RigData.Dir.EAST
		check_eq(Farming.beside(p, Vector2i(21, 20)).has(Vector2i(21, 19)), lit, "across, whichever way")
		for c: Vector2i in row.slice(0, 2):
			d.set_value(WorldData.Layer.FLOOR, c, Terrain.SOIL)
		check(farm.tend("water", p, p.sim_position, row[1]).ok() and farm.tend("water", p, Farm.next_to(row[0]), row[0]).ok() and not farm.tend("water", p, Farm.next_to(row[2]), row[2]).ok(),
			"what is no field is passed over")


## Main: a click of the can waters three, of the sickle reaps three; the note that says a benefit is lit.
func _check_told() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.arenas[Config.MAP_SURFACE].spawning = false
	main.spawn("herbalist")
	main.player.local_input = false
	var col: Collection = main.world_collection()
	col.put_test_page("herbalist", 4)
	main.note_collection()
	var said: String = NamesKo.benefit_lit(&"herbalist")
	check(main.hud._note_texts.count(said) == 0, "four: nothing said of it")
	col.put_test_page("herbalist")
	main.note_collection()
	check(main.hud._note_texts.count(said) == 1, "the fifth: %s" % said)
	var d: WorldData = main.world.data
	var p: Player = main.player
	p.facing = RigData.Dir.NORTH
	var c: Vector2i = Aim.feet_cell(p.sim_position) + Vector2i(0, -1)
	var row: Array[Vector2i] = [c - Vector2i(1, 0), c, c + Vector2i(1, 0)]
	for at: Vector2i in row:
		for layer: int in [WorldData.Layer.WALL, WorldData.Layer.PLACEABLE, WorldData.Layer.VEGETATION]:
			d.set_value(layer, at, 0)
		d.set_value(WorldData.Layer.FLOOR, at, Terrain.SOIL)
	main.farm_impact(p, Farming.WATERING_CAN, c)
	check(row.all(func(at: Vector2i) -> bool: return Farming.field_at(d, at) != null and Farming.field_at(d, at).wet), "three wet")
	for at: Vector2i in row:
		d.set_value(WorldData.Layer.VEGETATION, at, Farming.Field.new(1, Farming.RIPE_STAGE).value())
	main.farm_impact(p, Farming.SICKLE, c)
	check(row.all(func(at: Vector2i) -> bool: return Farming.field_at(d, at) == null or Farming.field_at(d, at).kind == Farming.KIND_NONE), "three reaped")


## Main, before the room in the rock: his slam makes the wall ring, as his pickaxe does.
func _check_rings() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.spawn("miner")
	main.player.local_input = false
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=buried"])))
	main.world_collection().put_test_page("miner")
	check(not main.hud.noting(NamesKo.WALL_RINGS), "setup: quiet")
	main.skill_impact(main.player, Skills.GROUND_SLAM)
	check(main.hud.noting(NamesKo.WALL_RINGS), "the first slam: it rings")
	for k: int in 7:
		if not BuriedRoom.is_open(main.player.data):
			main.skill_impact(main.player, Skills.GROUND_SLAM)
	check(BuriedRoom.is_open(main.player.data) and main.player.data.drops.size() >= 4, "and falls in")


## A session: the host slams and waters for its guests, and what it did reaches them.
func _check_session() -> void:
	var rigs: NetMapsTest = NetMapsTest.new()
	rigs.tree = tree
	rigs._owned_nodes = _owned_nodes  # freed with this file's
	var r: NetMapsTest.HostRig = rigs._host_rig()
	await await_frames(1)
	r.host.collection().put_test_page("miner")
	r.host.collection().put_test_page("herbalist")
	var d: WorldData = r.dungeon.data
	var theirs: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d))
	var m: NetMember = rigs._member(r, 100, "miner", Config.MAP_DUNGEON, Aim.feet_cell(BuriedRoom.stand_for_test(d)))
	r.s.take_for(100)
	m.inventory_dirty = false
	for k: int in 8:
		if not BuriedRoom.is_open(d):
			m.player.action_item = Skills.GROUND_SLAM
			r.host._skill_impact(m)
	check(BuriedRoom.is_open(d) and m.inventory_dirty, "a guest's slam opens the room, his bag is told him")
	for message: Array in r.s.take_for(100):
		if message[1] == "edit":
			var payload: PackedByteArray = message[2]
			var got: Array = EditLog.decode_one(payload)
			var e: EditLog.WorldEdit = got[1]
			EditLog.apply_to_data(theirs, e)
	check(theirs.layers == d.layers and theirs.drops_bytes() == d.drops_bytes(), "and he has the same ground")
	var land: WorldData = r.s.world.data
	var c: Vector2i = land.size / 2
	var h: NetMember = rigs._member(r, 101, "herbalist", Config.MAP_SURFACE, c + Vector2i.DOWN)
	h.player.facing = RigData.Dir.NORTH
	h.player.action_cell = c
	for at: Vector2i in [c - Vector2i(1, 0), c, c + Vector2i(1, 0)] as Array[Vector2i]:
		for layer: int in [WorldData.Layer.WALL, WorldData.Layer.PLACEABLE, WorldData.Layer.VEGETATION]:
			land.set_value(layer, at, 0)
		land.set_value(WorldData.Layer.FLOOR, at, Terrain.SOIL)
	r.host._farm_impact(h, Farming.WATERING_CAN)
	check(Farming.field_at(land, c - Vector2i(1, 0)) != null and Farming.field_at(land, c) != null and Farming.field_at(land, c + Vector2i(1, 0)) != null, "a guest waters three")
