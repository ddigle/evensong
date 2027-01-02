extends "res://tests/base_test.gd"
## M13a without Main: the saves' folder (core/save_store.gd: names, the safe write and its backup, the files a load tries after a crash),
## the world file (core/world_save.gd): a rich world (both maps' tiles, built pieces, fields mid-growth, a chest, drops and the next drop id,
## a tree's axe hits and a stump's regrowth, purified ground, the collection, the altar's tier, the shop's stock and clock, the rare zone,
## the herd with a death waiting, heretics, the shrine's HP, a sleeping boss with cracked pillars, the random streams, the prayers and
## deaths) saved, read and set up again gives the same file and content hashes; played on, it stays the world that never stopped (the
## determinism claim: after the same "everyone left", README "M13a"); the "everyone left" rule at load (an attack stops, targets, threat and
## player ids gone, a snare's hold let go); a carried altar is written put back; corrupt, cut, wrong-version, random and hostile files
## (a good checksum around bad content) are refused whole without an engine error.

const SEED: int = 3
const PLAY_TICKS: int = 240
const PLAY_ON_TICKS: int = 420
const MAPS: Array[int] = [Config.MAP_SURFACE, Config.MAP_DUNGEON]
## M13 review: the rich world's healing crop reaches its next stage this many ticks into the play-on.
const GROW_INTO_PLAY_ON: int = 60
## M13 review: the committed fixture files (a world of format 1 and a character of version 1 that M13's build wrote; _check_fixture). They
## are never written again: a later format's file is a new one (tests/fixtures/saves/README.md, tools/save-corpus).
const FIXTURE_WORLD: String = "res://tests/fixtures/saves/m13_world.evw"
const FIXTURE_CHARACTER: String = "res://tests/fixtures/saves/m13_character.json"
## format-29: a world of format 6 and a character of version 1 that the last build before the wider formats wrote by playing (main 98e5aa09,
## main.tscn offline like tools/save-corpus/make_corpus.gd; tests/fixtures/saves/README.md says what is in them). _check_r114 says what they hold:
## every later format must still give exactly that.
const R114_WORLD: String = "res://tests/fixtures/saves/r114_world.evw"
const R114_CHARACTER: String = "res://tests/fixtures/saves/r114_character.json"
const CollectionTest := preload("res://tests/test_collection.gd")

var _dir: String = ""


## The sims of one world without Main, set up and stepped in Main's offline order (no players: the arenas step for nobody, as a map
## nobody is on would if it were stepped; the herd, the farms, the forests and the shop run on the game clock).
class Rig:
	extends RefCounted
	var maps: Dictionary[int, WorldData] = {}
	var arenas: Dictionary[int, Arena] = {}
	var farms: Dictionary[int, Farm] = {}
	var forests: Dictionary[int, Forest] = {}
	var last_altar: Dictionary[int, Rect2i] = {}
	var prayers: int = 0
	var deaths: int = 0
	var ticks: int = 0
	## format-29: what a file holds besides the sims of the two stepped maps, as it was read (loaded): the surface's clock, the spread's and the
	## saint's records. A fresh rig has none: the clock of a new world, no spread, no saint's record.
	var clock: int = Config.DAY_START_TICKS
	var spread: WorldSave.SpreadRecord = null
	var boss2: WorldSave.BossRecord = null
	## format-29: the third boss's record and the procession as the file had them (Main and a host hand them back the same way).
	var boss3: WorldSave.BossRecord = null
	var procession: WorldSave.ProcessionRecord = null

	## Sims on `p_maps` as Main sets them up (ensure_combat, setup_farming, setup_forests, setup_shop): the collection and the progress
	## one object on both maps (the surface's).
	static func on_maps(p_maps: Dictionary[int, WorldData], seed: int) -> Rig:
		var r: Rig = Rig.new()
		r.maps = p_maps
		var s: WorldData = p_maps[Config.MAP_SURFACE]
		if s.collection == null:
			s.collection = Collection.new()
		if s.progress == null:
			s.progress = WorldProgress.new()
		if s.shop == null:
			s.shop = Shop.new()
		for m: int in MAPS:
			var d: WorldData = p_maps[m]
			d.collection = s.collection
			d.progress = s.progress
			var a: Arena = Arena.new()
			a.setup(d, seed)
			a.threat_on = true
			if m == Config.MAP_DUNGEON:
				a.boss = BossFight.new()
				a.boss.setup(a, d.world_seed)
			else:
				a.herd = Creatures.new()
				a.herd.setup(d, seed, true)
			r.arenas[m] = a
			r.farms[m] = Farm.new(d)
			r.forests[m] = Forest.new(d)
			r.last_altar[m] = d.altar_rect
		return r

	static func fresh(seed: int) -> Rig:
		var p_maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: SurfaceGen.generate(seed, Config.MAP_SIZE),
			Config.MAP_DUNGEON: DungeonGen.generate(seed)}
		return on_maps(p_maps, seed)

	## The second dungeon's sims on a rig whose maps hold it (tests/test_boss2.gd's way: its arena with the kinds on and the saint's fight, a
	## farm, a forest). step() and quiesce() stay the two maps': nothing here steps it.
	func add_dungeon2(seed: int) -> void:
		var d: WorldData = maps[Config.MAP_DUNGEON2]
		d.collection = maps[Config.MAP_SURFACE].collection
		d.progress = maps[Config.MAP_SURFACE].progress
		var a: Arena = Arena.new()
		a.setup(d, seed)
		a.threat_on = true
		a.kinds_on = true
		a.boss = BossFight.new()
		a.boss.setup_saint(a, seed)
		arenas[Config.MAP_DUNGEON2] = a
		farms[Config.MAP_DUNGEON2] = Farm.new(d)
		forests[Config.MAP_DUNGEON2] = Forest.new(d)
		last_altar[Config.MAP_DUNGEON2] = d.altar_rect

	## The rig a file gives (Main.open_world's way: the loaded maps, the sims set up on them, then the saved state). format-29: a file with a
	## second dungeon too (add_dungeon2), and the file's clock, spread and saint's record ride along to the next capture. `kinds`: every arena
	## keeps its heretics' kinds and elites as the file has them (a played world's; off, a bare arena takes each as a knife).
	static func loaded(s: WorldSave.Saved, apply: bool = true, kinds: bool = false) -> Rig:
		var r: Rig = on_maps(s.maps, s.world_seed)
		if s.maps.has(Config.MAP_DUNGEON2):
			r.add_dungeon2(s.world_seed)
		for m: int in r.arenas:
			r.arenas[m].kinds_on = r.arenas[m].kinds_on or kinds
		r.clock = s.clock
		r.spread = s.spread
		r.boss2 = s.boss2
		r.boss3 = s.boss3
		r.procession = s.procession
		if not apply:
			return r
		for m: int in s.arenas:
			WorldSave.apply_arena(r.arenas[m], s.arenas[m])
		WorldSave.apply_herd(r.arenas[Config.MAP_SURFACE].herd, s.herd)
		WorldSave.apply_boss(r.arenas[Config.MAP_DUNGEON].boss, s.boss)
		if r.arenas.has(Config.MAP_DUNGEON2):
			WorldSave.apply_boss(r.arenas[Config.MAP_DUNGEON2].boss, s.boss2)
		for m: int in s.farms:
			WorldSave.apply_farm(r.farms[m], s.farms[m])
		for m: int in s.forests:
			WorldSave.apply_forest(r.forests[m], s.forests[m])
		var sh: Shop = r.maps[Config.MAP_SURFACE].shop
		sh.clock = s.shop_clock
		sh.restocks = s.shop_restocks
		r.prayers = s.prayers
		r.deaths = s.deaths
		r.ticks = s.ticks
		return r

	func live() -> WorldSave.Live:
		var l: WorldSave.Live = WorldSave.Live.new()
		l.name = "rig"
		l.maps = maps
		l.last_altar = last_altar
		l.arenas = arenas
		l.farms = farms
		l.forests = forests
		l.prayers = prayers
		l.deaths = deaths
		l.ticks = ticks
		l.clock = clock
		l.spread = spread
		l.boss2 = boss2
		l.boss3 = boss3
		l.procession = procession
		return l

	func capture() -> PackedByteArray:
		return WorldSave.capture(live())

	static func put(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
		for e: EditLog.WorldEdit in edits:
			EditLog.apply_to_data(d, e)

	func step(n: int) -> void:
		var none: Array[Player] = []
		var s: WorldData = maps[Config.MAP_SURFACE]
		for i: int in n:
			for m: int in MAPS:
				put(maps[m], arenas[m].step(none))
			put(s, arenas[Config.MAP_SURFACE].herd.step(none))
			for m: int in MAPS:
				put(maps[m], farms[m].step())
				put(maps[m], forests[m].step())
			s.shop.step(s.collection)
			ticks += 1

	## Everyone left (the map emptied, Arena.on_emptied) and no player of this process is named anywhere (what a load does to the world).
	func quiesce() -> void:
		for m: int in MAPS:
			arenas[m].occupied = true
			arenas[m].idle_tick()
			for h: HereticSim in arenas[m].heretics:
				h.poison_by = 0
				h.threat.clear()
		for c: CreatureSim in arenas[Config.MAP_SURFACE].herd.list:
			c.hold_ticks = 0
			c.held_by = 0
			c.held_from = Vector2.ZERO
			c.poison_by = 0


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_save_world_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_names()
	_check_reader()
	_check_store()
	_check_pair()
	var a: Rig = _rich()
	a.step(PLAY_TICKS)
	_stage_players(a)
	_check_emptied(a)
	a.quiesce()
	var bytes: PackedByteArray = a.capture()
	_check_round_trip(a, bytes)
	_check_play_on(a, bytes)
	_check_refusals(bytes)
	_check_fallbacks(bytes)
	_check_carried_altar()
	_check_fight_reset()
	_check_pillar_cap()
	_check_dead_pillars()
	_check_mined_spawns()
	_check_herd_under_altar()
	_check_spawn_tiles_follow_terrain()
	_check_fitting(bytes)
	_check_marks(bytes)
	_check_lift_refusals(bytes)
	_check_collection_cells(bytes)
	_check_foes_cells(bytes)
	_check_character_file()
	_check_character_marks()
	_check_character_parts()
	_check_fixture()
	_check_r114()
	_check_every_world_fixture()
	_check_every_character_fixture()
	_check_golden()
	_check_clock_and_kinds()
	_check_counted_past()
	_remove_dir(_dir)
	return failures


## Rows that ask for less than a saved world has counted: the file and the session's message are taken as they are, and the rows are full with the first look
## (Collection.settle), not before.
func _check_counted_past() -> void:
	var r: Rig = Rig.fresh(3)
	var col: Collection = r.maps[Config.MAP_SURFACE].collection
	var ids: Array[StringName] = [&"cleric_heal", &"herbalist_throw", &"cleric_deep_heal"]
	for id: StringName in ids:
		col.put_count(Collection.number_of(id), Collection._need(Collection.number_of(id)) + 7)
	var told: NetProtocol.RowsState = NetProtocol.decode_rows(NetProtocol.encode_rows(col, Collection.all_rows()))
	check(told.ok, "a guest takes them")
	var s: WorldSave.Saved = WorldSave.read(r.capture())
	if not check(s.ok(), "counted past what they ask for: it opens: %s" % s.error):
		return
	var own: Collection = s.maps[Config.MAP_SURFACE].collection
	check(ids.all(func(id: StringName) -> bool: return not own.has(id) and own.count_at(Collection.number_of(id)) > Collection._need(Collection.number_of(id))),
		"with its counts")
	own.settle([s.maps[Config.MAP_SURFACE], null] as Array[WorldData])
	check_eq(own.take_fresh(), ids, "and they are registered with the first look, each once")
	own.settle([s.maps[Config.MAP_SURFACE], null] as Array[WorldData])
	check(own.take_fresh().is_empty(), "nothing with the next")


# --- helpers -------------------------------------------------------------------------------------------------------

## The sections of a world file (tag -> payload), in file order in `order`; empty when it is not one.
static func sections_of(bytes: PackedByteArray, order: PackedStringArray = []) -> Dictionary[String, PackedByteArray]:
	var out: Dictionary[String, PackedByteArray] = {}
	var r: WorldSave.Reader = WorldSave.Reader.new(bytes.slice(0, bytes.size() - WorldSave.FOOTER_BYTES), 8)
	var n: int = r.u32()
	for i: int in n:
		var tag: String = r.take(4).get_string_from_ascii()
		var size: int = r.u32()
		out[tag] = r.take(size)
		order.append(tag)
	return out


## A world file of `sections` in `order` with a good header and checksum (a hostile file: only its content is wrong).
static func rebuild(sections: Dictionary[String, PackedByteArray], order: PackedStringArray, version: int = WorldSave.FORMAT_VERSION) \
		-> PackedByteArray:
	var w: WorldSave.Writer = WorldSave.Writer.new()
	w.put(WorldSave.MAGIC)
	w.u16(version)
	w.u16(0)
	w.u32(order.size())
	for tag: String in order:
		w.put(tag.to_ascii_buffer())
		var payload: PackedByteArray = sections.get(tag, PackedByteArray())
		w.u32(payload.size())
		w.put(payload)
	w.put(WorldSnapshot.md5(w.bytes))
	return w.bytes


## Every section of two files that differs (META compared without its save time, its name and its ticks: `with_ticks` keeps them).
static func differing(x: PackedByteArray, y: PackedByteArray, with_ticks: bool = true) -> PackedStringArray:
	var sx: Dictionary[String, PackedByteArray] = sections_of(x)
	var sy: Dictionary[String, PackedByteArray] = sections_of(y)
	var out: PackedStringArray = []
	for tag: String in WorldSave.TAGS:
		var px: PackedByteArray = sx.get(tag, PackedByteArray())
		var py: PackedByteArray = sy.get(tag, PackedByteArray())
		if tag == "META":
			# i64 seed, i64 saved (unix s: not compared), i64 ticks, u32 deaths, u32 prayers, u16 protocol, then the name (not compared).
			var same: bool = px.size() >= 34 and py.size() >= 34 and px.slice(0, 8) == py.slice(0, 8) and px.slice(24, 34) == py.slice(24, 34)
			if with_ticks:
				same = same and px.slice(16, 24) == py.slice(16, 24)
			if not same:
				out.append("META")
		elif px != py:
			out.append(tag)
	return out


static func _remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_remove_dir(dir.path_join(sub))
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


static func _write(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


static func _read(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


## A walkable grass tile of the surface near `from` with nothing on it (for the test's pieces).
static func _free_tile(d: WorldData, from: Vector2i, taken: Array[Vector2i]) -> Vector2i:
	for r: int in range(3, 30):
		for y: int in range(from.y - r, from.y + r + 1):
			for x: int in range(from.x - r, from.x + r + 1):
				var c: Vector2i = Vector2i(x, y)
				if d.in_bounds(c) and not taken.has(c) and d.terrain_at(c) == Terrain.GRASS and d.get_value(WorldData.Layer.PLACEABLE, c) == 0 \
						and d.get_value(WorldData.Layer.VEGETATION, c) == 0 and d.get_value(WorldData.Layer.WALL, c) == 0 \
						and d.can_set_terrain(c, Terrain.SOIL) and not d.altar_rect.grow(1).has_point(c):
					taken.append(c)
					return c
	return Vector2i(-1, -1)


## A rig with something of every saved kind in it.
func _rich() -> Rig:
	var r: Rig = Rig.fresh(SEED)
	var s: WorldData = r.maps[Config.MAP_SURFACE]
	var dg: WorldData = r.maps[Config.MAP_DUNGEON]
	var taken: Array[Vector2i] = []
	var near: Vector2i = s.altar_rect.get_center()
	# Built pieces (a wall, a closed door, a floor piece under a lantern).
	Rig.put(s, [Building.edit_for(&"stone_wall", _free_tile(s, near, taken)), Building.edit_for(&"door", _free_tile(s, near, taken))])
	var floor_tile: Vector2i = _free_tile(s, near, taken)
	Rig.put(s, [Building.edit_for(&"stone_floor", floor_tile), Building.edit_for(&"lantern", floor_tile)])
	# Fields mid-growth: wet crops (they grow), a dry one, a bare wet tile.
	for entry: Array in [[Farming.KIND_HEALING, 1, true, false], [Farming.KIND_BUFF, 2, true, true], [Farming.KIND_POISON, 0, false, true],
			[Farming.KIND_NONE, 0, true, false]]:
		var c: Vector2i = _free_tile(s, near, taken)
		var kind: int = entry[0]
		var stage: int = entry[1]
		var is_wet: bool = entry[2]
		var fast: bool = entry[3]
		Rig.put(s, [EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.SOIL),
			EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, Farming.Field.new(kind, stage, is_wet, fast).value())])
		r.farms[Config.MAP_SURFACE].sync_cell(c)
		if kind == Farming.KIND_HEALING:
			# M13 review: this crop reaches its next stage GROW_INTO_PLAY_ON ticks into the play-on (after the save): the check sees a crop grow.
			var farm: Farm = r.farms[Config.MAP_SURFACE]
			var plot: Farm.Plot = farm.plots[s.index_of(c)]
			plot.progress = Farming.stage_ticks(fast, farm.stage_ticks_base) - PLAY_TICKS - GROW_INTO_PLAY_ON
			plot.water_left = maxi(plot.water_left, PLAY_TICKS + PLAY_ON_TICKS + 100)
	# A chest with three stacks (one worn).
	var chest_at: Vector2i = _free_tile(s, near + Vector2i(4, 4), taken)
	s.put_placeable(Rect2i(chest_at, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	var chest: WorldData.Chest = s.chest_at(chest_at)
	chest.slots[0] = ItemStack.new(&"stone_a", 7, ItemDB.Grade.NONE)
	chest.slots[3] = ItemStack.new(&"wild_healing", 2, ItemDB.Grade.FINE)
	chest.slots[5] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 17)
	# Drops: three put down, the last one taken (the next id goes on past it).
	for i: int in 3:
		var px: Vector2i = _free_tile(s, near + Vector2i(-6, 6), taken) * Config.TILE + Vector2i(8, 8)
		Rig.put(s, [EditLog.WorldEdit.drop_put(WorldData.Drop.new(s.new_drop_id(), &"log", 2 + i, ItemDB.Grade.NONE, px))])
	var last_drop: int = s.drop_ids().back()
	Rig.put(s, [EditLog.WorldEdit.drop_remove(last_drop)])
	# A tree with axe hits, a felled one regrowing.
	var trees: Array[Vector2i] = Forest.tree_cells(s)
	r.forests[Config.MAP_SURFACE].hits[trees[0]] = 3
	Rig.put(s, [EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, trees[1], WorldData.PLACEABLE_STUMP)])
	r.forests[Config.MAP_SURFACE].regrow[trees[1]] = PLAY_TICKS + 100  # grows back during the play-on
	Rig.put(s, [EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, trees[2], WorldData.PLACEABLE_STUMP)])
	r.forests[Config.MAP_SURFACE].regrow[trees[2]] = 50_000
	# Purified ground (two ash tiles back to grass).
	var purified: int = 0
	for i: int in s.layers[WorldData.Layer.CORRUPTION].size():
		if purified < 2 and s.layers[WorldData.Layer.CORRUPTION][i] != 0:
			var c: Vector2i = Vector2i(i % s.size.x, i / s.size.x)
			Rig.put(s, [EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, c, 0)])
			purified += 1
	# The world's collection, the altar's tier, the shop's stock.
	s.collection.put_test(3, 5)
	s.collection.take_fresh()
	check(s.progress.raise_altar(), "the rig's altar goes up a tier")
	check(s.shop.set_left(0, 1), "the rig's shop sold some")
	# The herd: one killed (its drops and its place waiting).
	var herd: Creatures = r.arenas[Config.MAP_SURFACE].herd
	check(herd.list.size() >= 4, "the herd filled up (%d)" % herd.list.size())
	herd.hit(herd.list[0], 9999, 0)
	Rig.put(s, herd.take_edits())
	# Heretics on the surface (one poisoned) and in the dungeon.
	var surface_arena: Arena = r.arenas[Config.MAP_SURFACE]
	for i: int in 3:
		surface_arena.spawn_heretic(Arena.spawn_feet(surface_arena.spawn_cells[i * 17 % surface_arena.spawn_cells.size()]))
	var poisoned: HereticSim = surface_arena.heretics[1]
	poisoned.poison_damage = 1
	poisoned.poison_ticks = PLAY_TICKS + PLAY_ON_TICKS + 100
	poisoned.poison_timer = 3
	poisoned.hp = Config.HERETIC_HP
	var dungeon_arena: Arena = r.arenas[Config.MAP_DUNGEON]
	dungeon_arena.spawn_heretic(Arena.spawn_feet(dungeon_arena.spawn_cells[0]))
	dungeon_arena.shrine_hp = maxi(Config.SHRINE_HP - 2, 1)
	surface_arena.rng.randi()  # every stream somewhere along
	dungeon_arena.rng.randi()
	# The dungeon: a torch, a drop; the boss asleep with cracked pillars, its stream along.
	var boss: BossFight = dungeon_arena.boss
	check(boss != null and boss.sim != null and boss.pillars.size() >= 2, "the rig's dungeon has the boss and its pillars")
	boss.set_pillar_hits(0, 4)
	boss.set_pillar_hits(1, 1)
	boss.rng.randi()
	# A rock wall cracked by mining (its hits in the WALL byte).
	var walls: PackedByteArray = dg.layers[WorldData.Layer.WALL]
	for i: int in walls.size():
		if walls[i] == Walls.pack(Walls.KIND_ROCK, 0):
			Rig.put(dg, [EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(i % dg.size.x, i / dg.size.x), Walls.pack(Walls.KIND_ROCK, 2))])
			break
	var arrival: Vector2i = Aim.feet_cell(DungeonGen.arrival_point(dg))
	Rig.put(dg, [EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, arrival + Vector2i(1, 0), WorldData.PLACEABLE_TORCH),
		EditLog.WorldEdit.drop_put(WorldData.Drop.new(dg.new_drop_id(), &"ore_copper", 2, ItemDB.Grade.NONE,
		(arrival + Vector2i(-1, 0)) * Config.TILE + Vector2i(8, 8)))])
	r.prayers = 4
	r.deaths = 2
	return r


## What players of this process leave in the sims while they play (node ids that die with it): a heretic attacking one (its target,
## threat, a taunt, a stun), a poison's thrower, a creature held by one's snare and another poisoned by one.
func _stage_players(r: Rig) -> void:
	var surface_arena: Arena = r.arenas[Config.MAP_SURFACE]
	var attacker: HereticSim = surface_arena.heretics[0]
	attacker.state = HereticSim.State.ATTACK
	attacker.state_ticks = 4
	attacker.target_id = 777
	attacker.has_target = true
	attacker.threat[777] = 40
	attacker.taunt_by = 778
	attacker.taunt_ticks = 90
	attacker.stun_ticks = 12
	surface_arena.heretics[1].poison_by = 779
	var herd: Creatures = surface_arena.herd
	herd.hold(herd.list[1], 600, herd.list[1].pos + Vector2(10, 0), 4242)
	herd.list[2].poison_damage = 1
	herd.list[2].poison_ticks = 30
	herd.list[2].poison_timer = 5
	herd.list[2].poison_by = 4343


# --- names, the reader, the store ----------------------------------------------------------------------------------

func _check_names() -> void:
	check_eq(SaveStore.normalize_name("World_1"), "world_1", "a name is lowercased")
	check_eq(SaveStore.normalize_name("a-b_9"), "a-b_9", "a-z 0-9 _ - are a name")
	for bad: String in ["", "con", "COM1", "nul", "lpt9", "a/b", "a\\b", "a.b", "..", "_x", "-x", "x".repeat(Config.SAVE_NAME_MAX + 1),
			"w orld", "ü"]:
		check_ne(SaveStore.name_refusal(bad), "", "'%s' is no save name" % bad)
		check_eq(SaveStore.normalize_name(bad), "", "and normalizes to nothing")
	check_eq(SaveStore.name_refusal("x".repeat(Config.SAVE_NAME_MAX)), "", "%d characters are a name" % Config.SAVE_NAME_MAX)
	var store: SaveStore = SaveStore.new(_dir)
	check_eq(store.world_path("Main"), _dir.path_join("worlds/main.evw"), "a world's file")
	check_eq(store.character_path("Bob"), _dir.path_join("characters/bob.json"), "a character's file")


func _check_reader() -> void:
	var r: WorldSave.Reader = WorldSave.Reader.new(PackedByteArray([1, 2, 3]))
	check_eq(r.u16(), 0x0201, "the reader reads little-endian")
	check(r.ok, "and is fine")
	check_eq(r.u32(), 0, "a read past the end gives 0")
	check(not r.ok, "and turns ok off (no engine error)")
	check_eq(r.u8(), 0, "and every read after it gives 0")
	var nan: PackedByteArray = PackedByteArray()
	nan.resize(8)
	nan.encode_double(0, NAN)
	var rn: WorldSave.Reader = WorldSave.Reader.new(nan)
	rn.f64()
	check(not rn.ok, "a NaN float is refused")
	var rt: WorldSave.Reader = WorldSave.Reader.new(PackedByteArray([2, 0x41, 0x0a]))
	rt.text()
	check(not rt.ok, "a control byte in a text is refused")


func _check_store() -> void:
	var path: String = _dir.path_join("store/worlds/s.evw")
	var v1: PackedByteArray = "one".to_ascii_buffer()
	var v2: PackedByteArray = "two".to_ascii_buffer()
	var v3: PackedByteArray = "three".to_ascii_buffer()
	check_eq(SaveStore.write_atomic(path, v1), "", "the first write (its folder made)")
	check_eq(_read(path), v1, "the file holds it")
	check(not FileAccess.file_exists(path + ".bak") and not FileAccess.file_exists(path + ".tmp"), "no backup yet, no .tmp left")
	check_eq(SaveStore.write_atomic(path, v2), "", "the second write")
	check_eq(_read(path), v2, "the file holds the new bytes")
	check_eq(_read(path + ".bak"), v1, "the old file is the backup")
	check_eq(SaveStore.write_atomic(path, v3, false), "", "a write that keeps the backup (the file there did not load)")
	check_eq(_read(path), v3, "the file holds the newest")
	check_eq(_read(path + ".bak"), v1, "the backup is still the old good one")
	check_eq(_read(path + ".broken"), v2, "and what did not load is kept aside, not deleted")
	check(not FileAccess.file_exists(path + ".tmp"), "no .tmp left")
	_write(path + ".tmp", v2)
	var c: PackedStringArray = SaveStore.candidates(path)
	check_eq(c, PackedStringArray([path, path + ".bak", path + ".tmp"]), "a load tries the file, its .bak, its .tmp (which never counted beside its file)")
	check_eq(SaveStore.names_in(_dir.path_join("store/worlds"), ".evw"), PackedStringArray(["s"]), "the folder lists its world once")
	_write(_dir.path_join("store/worlds/only.evw.bak"), v1)
	_write(_dir.path_join("store/worlds/junk.txt"), v1)
	_write(_dir.path_join("store/worlds/Bad Name.evw"), v1)
	check_eq(SaveStore.names_in(_dir.path_join("store/worlds"), ".evw"), PackedStringArray(["only", "s"]),
		"a world with only its backup left is listed, junk and bad names are not")
	check_eq(SaveStore.read_bytes(path, 2), PackedByteArray(), "a file larger than the limit is not read")


## A world and a character as one save (SaveStore.write_together): 60 stones went from the pockets into a chest since the save before. Cut off
## before and after every step (both files' .tmp, the note, both files' renames), with and without backups and an earlier crash's stray .tmp,
## and opened next by the world's or the character's name alone: the stones are there once, and the next save goes through.
func _check_pair() -> void:
	var rig: Rig = Rig.fresh(SEED)
	var surface: WorldData = rig.maps[Config.MAP_SURFACE]
	var at: Vector2i = surface.altar_rect.position + Vector2i(-6, 8)
	for x: int in Config.CHEST_FOOTPRINT.x:
		Rig.put(surface, [EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at + Vector2i(x, 0), WorldData.PLACEABLE_CHEST)])
	var hero: CharacterSave.Sheet = CharacterSave.Sheet.new()
	hero.class_id = "miner"
	hero.stacks[3] = ItemStack.new(&"stone_a", 60, ItemDB.Grade.NONE)
	var old_w: PackedByteArray = rig.capture()
	var old_c: PackedByteArray = CharacterSave.encode(hero)
	surface.chest_at(at).slots[0] = hero.stacks[3]
	hero.stacks[3] = null
	var new_w: PackedByteArray = rig.capture()
	var new_c: PackedByteArray = CharacterSave.encode(hero)
	rig.ticks += 1
	var next_w: PackedByteArray = rig.capture()
	var store: SaveStore = SaveStore.new(_dir.path_join("pair"))
	var w: String = store.world_path("home")
	var c: String = store.character_path("me")
	var note: String = store.root.path_join("home.evw+me.json.saving")
	var counts: Callable = func() -> Vector2i:
		var sw: WorldSave.Saved = WorldSave.load_from(w)
		var sc: CharacterSave.Result = CharacterSave.load_from(c)
		if not sw.ok() or not sc.ok():
			return Vector2i(-1, -1)
		var chest: ItemStack = sw.maps[Config.MAP_SURFACE].chest_at(at).slots[0]
		return Vector2i(sc.character.stacks[3].count if sc.character.stacks[3] != null else 0, chest.count if chest != null else 0)
	var save: Callable = func(world: PackedByteArray, character: PackedByteArray) -> String:
		return store.write_together([SaveStore.part(w, world), SaveStore.part(c, character)])
	# A file that cannot be put in place (something stands where its backup goes, as when another program holds it): the save counts, waits
	# whole, is not written over by the next one, and is there once the way is free.
	check_eq(save.call(old_w, old_c), "", "the pair written (its folders made)")
	check(not FileAccess.file_exists(note) and store.unplaced.is_empty(), "in place, no note left")
	_write((w + ".bak").path_join("x"), old_c)
	check_eq(save.call(new_w, new_c), "", "the world's renames blocked: the save counts all the same")
	var note_bytes: PackedByteArray = _read(note)
	check(not store.unplaced.is_empty() and not note_bytes.is_empty(), "its note waits: %s" % store.unplaced)
	check_ne(save.call(next_w, new_c), "", "a save after it fails while it cannot be put in place")
	check(_read(w + ".tmp") == new_w and _read(c + ".tmp") == new_c and _read(w) == old_w and _read(c) == old_c, "and touches nothing")
	_remove_dir(w + ".bak")
	check_eq(store.finish([c]), "", "the way free: put in place")
	check_eq(counts.call(), Vector2i(0, 60), "both files are the new save")
	# Every cut. The steps are write_together's own (the last state is compared with what it leaves).
	var steps: Array[Callable] = [
		func() -> void: _write(w + ".tmp", new_w.slice(0, new_w.size() / 2)),
		func() -> void: _write(w + ".tmp", new_w),
		func() -> void: _write(c + ".tmp", new_c.slice(0, new_c.size() / 2)),
		func() -> void: _write(c + ".tmp", new_c),
		func() -> void: _write(note + ".tmp", note_bytes.slice(0, 30)),
		func() -> void: _write(note + ".tmp", note_bytes),
		func() -> void: DirAccess.rename_absolute(note + ".tmp", note),
		func() -> void: _drop(w + ".bak"),
		func() -> void: DirAccess.rename_absolute(w, w + ".bak"),
		func() -> void: DirAccess.rename_absolute(w + ".tmp", w),
		func() -> void: _drop(c + ".bak"),
		func() -> void: DirAccess.rename_absolute(c, c + ".bak"),
		func() -> void: DirAccess.rename_absolute(c + ".tmp", c),
		func() -> void: DirAccess.remove_absolute(note),
	]
	var counts_from: int = 7
	var wrong: PackedStringArray = []
	var states: int = 0
	for backups: bool in [false, true]:
		for stray: PackedByteArray in [PackedByteArray(), old_w.slice(0, 99), next_w]:
			for cut: int in steps.size() + 1:
				for path: String in [w, c] as Array[String]:
					_remove_dir(store.root)
					_write(w, old_w)
					_write(c, old_c)
					if backups:
						_write(w + ".bak", old_w)
						_write(c + ".bak", old_c)
					if not stray.is_empty():
						_write(w + ".tmp", stray)
						_write(c + ".tmp", old_c.slice(0, 99))
					for i: int in cut:
						steps[i].call()
					states += 1
					var label: String = "cut after step %d, backups %s, stray %d, opened by %s" % [cut, backups, stray.size(), path.get_file()]
					var want: Vector2i = Vector2i(0, 60) if cut >= counts_from else Vector2i(60, 0)
					if store.finish([path]) != "" or counts.call() != want or FileAccess.file_exists(note):
						wrong.append("%s: %s" % [label, counts.call()])
					if cut >= counts_from and (_read(w) != new_w or _read(c) != new_c or _read(w + ".bak") != old_w or _read(c + ".bak") != old_c):
						wrong.append("%s: not as a whole save leaves it" % label)
					if save.call(next_w, new_c) != "" or counts.call() != Vector2i(0, 60) or _read(w) != next_w:
						wrong.append("%s: the next save" % label)
	check(wrong.is_empty(), "%d states cut off in a save, the stones once in each (%d faults: %s)" % [states, wrong.size(), "; ".join(wrong.slice(0, 4))])
	# The same when the world's file was broken and its backup is what was opened: the broken one is set aside, the backup stays.
	var junk: PackedByteArray = old_w.slice(0, 200)
	var aside_note: PackedByteArray = note_bytes.get_string_from_ascii().replace(
		WorldSnapshot.md5(new_w).hex_encode() + " 1", WorldSnapshot.md5(new_w).hex_encode() + " 0").to_ascii_buffer()
	check_ne(aside_note, note_bytes, "a note that sets the world's file aside")
	var aside: Array[Callable] = steps.slice(0, counts_from - 2)
	aside.append_array([func() -> void: _write(note + ".tmp", aside_note), steps[6], func() -> void: DirAccess.rename_absolute(w, w + ".broken")]
		as Array[Callable])
	aside.append_array(steps.slice(9))
	for cut: int in aside.size() + 1:
		_remove_dir(store.root)
		_write(w, junk)
		_write(w + ".bak", old_w)
		_write(c, old_c)
		for i: int in cut:
			aside[i].call()
		check_eq(store.finish([c]), "", "broken world, cut after step %d: finished" % cut)
		var got: Vector2i = counts.call()
		if cut >= counts_from:
			check(got == Vector2i(0, 60) and _read(w) == new_w and _read(w + ".bak") == old_w and _read(w + ".broken") == junk,
				"broken world, cut after step %d: the new save, the backup and the broken file are there (%s)" % [cut, got])
		else:
			check_eq(got, Vector2i(60, 0), "broken world, cut after step %d: the backup with its character" % cut)
	# The same when only the world's backup was there and opened: a save that gets as far as its note (blocked here) and is cut off there.
	_remove_dir(store.root)
	_write(w + ".bak", old_w)
	_write(c, old_c)
	_write((note + ".tmp").path_join("x"), old_c)
	check_ne(store.write_together([SaveStore.part(w, new_w, false), SaveStore.part(c, new_c)]), "", "only a backup, the note blocked: the save fails")
	_write(w + ".tmp", new_w)
	_write(c + ".tmp", new_c)
	check_eq(counts.call(), Vector2i(60, 0), "cut off before its note: the backup with its character")
	_remove_dir(note + ".tmp")
	DirAccess.rename_absolute(w, w + ".bak")
	check_eq(store.write_together([SaveStore.part(w, new_w, false), SaveStore.part(c, new_c)]), "", "the way free: saved")
	check_eq(counts.call(), Vector2i(0, 60), "both files are the new save")
	check(_read(w + ".bak") == old_w and not FileAccess.file_exists(w + ".broken"), "and the backup is the backup again")
	# Cut off, and another build (which knows no note) played the world since: the note is void, its character is not mixed into that.
	for i: int in counts_from:
		steps[i].call()
	_write(w, next_w)
	_write(w + ".tmp", next_w)
	_write(c, old_c)
	check(store.finish([w]) == "" and _read(w) == next_w and _read(c) == old_c and not FileAccess.file_exists(note), "a note whose world moved on is void")
	_write(note, note_bytes.slice(0, 40))
	check(store.finish([w]) == "" and _read(w) == next_w and not FileAccess.file_exists(note), "so is half a note")
	# One of the two cannot even be written (a full disk; here a folder in its .tmp's place): neither file changes.
	for blocked: String in [w, c] as Array[String]:
		_write(w, old_w)
		_write(c, old_c)
		_drop(blocked + ".tmp")
		_write((blocked + ".tmp").path_join("x"), old_c)
		check_ne(save.call(new_w, new_c), "", "%s cannot be written: the save fails" % blocked.get_file())
		check_eq(store.finish([w]), "", "and leaves nothing to finish")
		check_eq(counts.call(), Vector2i(60, 0), "neither file changed")
		_remove_dir(blocked + ".tmp")
	# The longest names there are, in Hangul (6 characters a syllable in the file's name): saved as a pair, and what waits is found by either name.
	var long_w: String = store.world_path("가".repeat(Config.SAVE_NAME_MAX))
	var long_c: String = store.character_path("힣".repeat(Config.SAVE_NAME_MAX))
	check_eq(store.write_together([SaveStore.part(long_w, old_w), SaveStore.part(long_c, old_c)]), "", "two long Hangul names: saved")
	check(_read(long_w) == old_w and _read(long_c) == old_c, "both are there")
	for by: String in [long_w, long_c] as Array[String]:
		_drop(long_w + ".bak")
		_write((long_w + ".bak").path_join("x"), old_c)
		check_eq(store.write_together([SaveStore.part(long_w, new_w), SaveStore.part(long_c, new_c)]), "", "the save counts")
		check(not store.unplaced.is_empty() and _read(long_w) != new_w, "one of them held: its note waits")
		_remove_dir(long_w + ".bak")
		check_eq(store.finish([by]), "", "found by %s's name" % by.get_extension())
		check(_read(long_w) == new_w and _read(long_c) == new_c, "and put in place")
		check_eq(store.write_together([SaveStore.part(long_w, old_w), SaveStore.part(long_c, old_c)]), "", "and saved over again")
	# The build before wrote every note under the full names (one long name still fits): such a note is found too.
	var mid_w: String = store.world_path("가".repeat(17))
	check_eq(store.write_together([SaveStore.part(mid_w, old_w), SaveStore.part(c, old_c)]), "", "a world with 17 syllables")
	_drop(mid_w + ".bak")
	_write((mid_w + ".bak").path_join("x"), old_c)
	check_eq(store.write_together([SaveStore.part(mid_w, new_w), SaveStore.part(c, new_c)]), "", "one of its files held")
	for file: String in DirAccess.get_files_at(store.root):
		if file.ends_with(".saving"):
			DirAccess.rename_absolute(store.root.path_join(file), store.root.path_join("%s+%s.saving" % [mid_w.get_file(), c.get_file()]))
	_remove_dir(mid_w + ".bak")
	check(store.finish([mid_w]) == "" and _read(mid_w) == new_w and _read(c) == new_c, "found by the full name")


static func _drop(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


# --- the world file ------------------------------------------------------------------------------------------------

## The "everyone left" rule at load on a world saved while players were in it.
func _check_emptied(a: Rig) -> void:
	var live_heretics: Array[HereticSim] = a.arenas[Config.MAP_SURFACE].heretics
	var attacker: HereticSim = null
	for h: HereticSim in live_heretics:
		if h.target_id == 777 or h.state == HereticSim.State.ATTACK:
			attacker = h
	var s: WorldSave.Saved = WorldSave.read(a.capture())
	if not check(s.ok(), "a world saved with players in it reads: %s" % s.error):
		return
	var b: Rig = Rig.loaded(s)
	check_eq(b.arenas[Config.MAP_SURFACE].heretics.size(), live_heretics.size(), "every heretic comes back")
	for h: HereticSim in b.arenas[Config.MAP_SURFACE].heretics:
		check(not h.has_target and h.target_id == 0 and h.threat.is_empty() and h.taunt_by == 0 and h.poison_by == 0,
			"heretic %d: no target, threat, taunt or poisoner (player ids die with the process)" % h.id)
		check(h.state != HereticSim.State.ATTACK and h.state != HereticSim.State.CHASE and h.stun_ticks == 0,
			"heretic %d: no attack, chase or stun under way (%s)" % [h.id, HereticSim.STATE_NAMES[h.state]])
	check(b.arenas[Config.MAP_SURFACE].heretics.any(func(h: HereticSim) -> bool: return h.poison_ticks > 0), "a poison running keeps running (nobody's now)")
	check_eq(b.arenas[Config.MAP_SURFACE].spawn_timer, 0, "the spawn timer starts over")
	check(not b.arenas[Config.MAP_SURFACE].occupied, "nobody is on the loaded map")
	if attacker != null and attacker.state == HereticSim.State.ATTACK:
		var back: HereticSim = null
		for h: HereticSim in b.arenas[Config.MAP_SURFACE].heretics:
			if h.id == attacker.id:
				back = h
		check(back != null and back.cooldown == Config.HERETIC_ATTACK_COOLDOWN_TICKS, "an attack under way stopped without its knife")
	for c: CreatureSim in b.arenas[Config.MAP_SURFACE].herd.list:
		check(c.hold_ticks == 0 and c.held_by == 0 and c.poison_by == 0, "creature %d: no snare holder or poisoner" % c.id)
	check(a.arenas[Config.MAP_SURFACE].herd.list.any(func(c: CreatureSim) -> bool: return c.held_by == 4242),
		"saving did not touch the live herd (its snare still holds)")


func _check_round_trip(a: Rig, bytes: PackedByteArray) -> void:
	var s: WorldSave.Saved = WorldSave.read(bytes)
	if not check(s.ok(), "the rich world reads back: %s" % s.error):
		return
	for m: int in MAPS:
		check_eq(s.hashes[m], a.maps[m].content_hash(), "map %d: the saved content hash is the live world's" % m)
		check_eq(s.maps[m].content_hash(), a.maps[m].content_hash(), "map %d: and the loaded world's" % m)
		check_eq(s.maps[m].drop_serial, a.maps[m].drop_serial, "map %d: the next drop id goes on" % m)
		check_eq(s.maps[m].layers, a.maps[m].layers, "map %d: every layer byte" % m)
	var surface: WorldData = s.maps[Config.MAP_SURFACE]
	check_eq(surface.progress.altar_tier, 1, "the altar's tier")
	check_eq(surface.collection.bits(), a.maps[Config.MAP_SURFACE].collection.bits(), "the collection's entries")
	check_eq(surface.collection.kills, a.maps[Config.MAP_SURFACE].collection.kills, "and its kills (the test's five and the herd's one)")
	check_eq(surface.collection.kills, 6, "six kills")
	check(surface.collection.take_fresh().is_empty(), "loading registers nothing new (no log line)")
	check_eq(surface.shop.stock_bytes(), a.maps[Config.MAP_SURFACE].shop.stock_bytes(), "the shop's stock")
	check_eq(surface.rare_zone.center, a.maps[Config.MAP_SURFACE].rare_zone.center, "the rare zone")
	check_eq(surface.chests_bytes(), a.maps[Config.MAP_SURFACE].chests_bytes(), "the chests' contents (durability too)")
	check_eq(s.shop_clock, a.maps[Config.MAP_SURFACE].shop.clock, "the shop's clock")
	check_eq(s.prayers, 4, "the prayers made")
	check_eq(s.deaths, 2, "the deaths")
	check_eq(s.ticks, PLAY_TICKS, "the world's age")
	check_eq(s.world_seed, SEED, "the seed")
	var b: Rig = Rig.loaded(s)
	check_eq(differing(b.capture(), bytes), PackedStringArray(), "the loaded world saves the same file (every section)")
	var ah: Creatures = a.arenas[Config.MAP_SURFACE].herd
	var bh: Creatures = b.arenas[Config.MAP_SURFACE].herd
	check_eq(bh.rng.state, ah.rng.state, "the herd's random stream")
	check_eq(bh.next_id, ah.next_id, "the herd's next id")
	check_eq(bh.waiting.size(), ah.waiting.size(), "the deaths waiting to respawn")
	check_eq(bh.list.size(), ah.list.size(), "every creature")
	for m: int in MAPS:
		check_eq(b.arenas[m].rng.state, a.arenas[m].rng.state, "map %d: the arena's random stream" % m)
		check_eq(b.arenas[m].next_id, a.arenas[m].next_id, "map %d: the next heretic id" % m)
		check_eq(b.arenas[m].shrine_hp, a.arenas[m].shrine_hp, "map %d: the shrine's HP" % m)
		check_eq(b.farms[m].plots.size(), a.farms[m].plots.size(), "map %d: every field's timer" % m)
		for i: int in a.farms[m].plots:
			check(b.farms[m].plots.has(i) and b.farms[m].plots[i].progress == a.farms[m].plots[i].progress
				and b.farms[m].plots[i].water_left == a.farms[m].plots[i].water_left, "map %d: field %d's growth and water" % [m, i])
		check_eq(b.forests[m].hits, a.forests[m].hits, "map %d: the trees' axe hits" % m)
		check_eq(b.forests[m].regrow, a.forests[m].regrow, "map %d: the stumps' regrowth" % m)
	var ab: BossFight = a.arenas[Config.MAP_DUNGEON].boss
	var bb: BossFight = b.arenas[Config.MAP_DUNGEON].boss
	check_eq(bb.rng.state, ab.rng.state, "the boss's random stream")
	check_eq(bb.site().describe(), ab.site().describe(), "the sleeping boss's pillars keep their cracks")
	check_eq(bb.sim.state, BossSim.State.SLEEP, "it sleeps")
	check_eq(BossFight.Pillar.hits_per_state() > 0 and bb.pillars[0].hits == 4, true, "pillar 1's four hits")


## The claim: a loaded world plays on exactly as the world that never stopped (after the same "everyone left"). A load whose herd
## stream is left as set up instead (the control) does not: the check sees a missing piece.
func _check_play_on(a: Rig, bytes: PackedByteArray) -> void:
	var s: WorldSave.Saved = WorldSave.read(bytes)
	var control: WorldSave.Saved = WorldSave.read(bytes)
	if not check(s.ok() and control.ok(), "the saved world reads twice"):
		return
	var b: Rig = Rig.loaded(s)
	var c: Rig = Rig.loaded(control)
	c.arenas[Config.MAP_SURFACE].herd.rng.seed = 12345  # the control: one stream not put back
	a.step(PLAY_ON_TICKS)
	b.step(PLAY_ON_TICKS)
	c.step(PLAY_ON_TICKS)
	var after_a: PackedByteArray = a.capture()
	check_eq(differing(b.capture(), after_a), PackedStringArray(),
		"%d ticks on, the loaded world is the world that never stopped (every section)" % PLAY_ON_TICKS)
	for m: int in MAPS:
		check_eq(b.maps[m].content_hash(), a.maps[m].content_hash(), "map %d: the same content hash" % m)
	check(b.forests[Config.MAP_SURFACE].stat("regrown") >= 1, "a stump grew back during the play-on")
	check(b.farms[Config.MAP_SURFACE].stat("grown") > 0, "a crop grew during the play-on (M13 review: a check that can fail)")
	check_ne(differing(c.capture(), after_a), PackedStringArray(), "the control (the herd's stream not put back) is another world")
	check_ne(differing(after_a, bytes, false), PackedStringArray(), "the world did change during the play-on (the check is not empty)")
	note("play-on: %d ticks saved, %d after; herd %d creatures, %d heretics on the surface; file %d bytes" % [PLAY_TICKS, PLAY_ON_TICKS,
		a.arenas[Config.MAP_SURFACE].herd.list.size(), a.arenas[Config.MAP_SURFACE].heretics.size(), bytes.size()])


func _check_refusals(bytes: PackedByteArray) -> void:
	var refused: Array[Array] = []  # [label, bytes]
	refused.append(["empty", PackedByteArray()])
	refused.append(["header only", bytes.slice(0, WorldSave.HEADER_BYTES)])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 13
	for n: int in [20, 300, bytes.size()]:
		var junk: PackedByteArray = PackedByteArray()
		junk.resize(n)
		for i: int in n:
			junk[i] = rng.randi_range(0, 255)
		refused.append(["%d random bytes" % n, junk])
	var with_magic: PackedByteArray = bytes.duplicate()
	for i: int in range(4, with_magic.size()):
		with_magic[i] = rng.randi_range(0, 255)
	refused.append(["the mark and random bytes", with_magic])
	var magic: PackedByteArray = bytes.duplicate()
	magic[0] = 0x58
	refused.append(["another mark", magic])
	var newer: PackedByteArray = bytes.duplicate()
	newer.encode_u16(4, WorldSave.FORMAT_VERSION + 1)
	refused.append(["a newer format", newer])
	for cut: int in [1, 16, 17, 100, bytes.size() / 2, bytes.size() - 1]:
		refused.append(["cut short by %d" % cut, bytes.slice(0, bytes.size() - cut)])
	var longer: PackedByteArray = bytes.duplicate()
	longer.append(0)
	refused.append(["a byte added", longer])
	for at: int in [6, 13, bytes.size() / 3, bytes.size() / 2, bytes.size() - 17]:
		var flipped: PackedByteArray = bytes.duplicate()
		flipped[at] = flipped[at] ^ 0x10
		refused.append(["a bit flipped at %d" % at, flipped])
	# Hostile: a good checksum around content that is wrong.
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = sections_of(bytes, order)
	check_eq(order, WorldSave.TAGS, "the file's sections in their order")
	check(WorldSave.read(rebuild(sections, order)).ok(), "a rebuilt file reads (the rebuild is right)")
	refused.append(["an older format with a good checksum", rebuild(sections, order, 0)])
	var missing: PackedStringArray = order.duplicate()
	missing.remove_at(missing.find("HERD"))
	refused.append(["a section missing", rebuild(sections, missing)])
	var twice: PackedStringArray = order.duplicate()
	twice[twice.find("HERD")] = "SHOP"
	refused.append(["a section twice", rebuild(sections, twice)])
	var unknown: PackedStringArray = order.duplicate()
	unknown[unknown.find("HERD")] = "XTRA"
	var with_unknown: Dictionary[String, PackedByteArray] = sections.duplicate()
	with_unknown["XTRA"] = sections["HERD"]
	refused.append(["an unknown section", rebuild(with_unknown, unknown)])
	refused.append(_patched("an item table that changed", sections, order, "ITEM", 3, 0x7a))
	refused.append(_patched("a map whose hash is another", sections, order, "MAP0", 6, 0xff, true))
	refused.append(_patched("the surface section holding map 1", sections, order, "MAP0", 0, 1))
	refused.append(_patched("a META byte left over", sections, order, "META", -1, 0))
	refused.append(_patched("a heretic off the map", sections, order, "ARN0", 1 + 8 + 4 + 4 + 4 + 2 + 4 + 7, 0x7f))
	refused.append(_patched("a heretic at NaN", sections, order, "ARN0", 1 + 8 + 4 + 4 + 4 + 2 + 4 + 6, 0xf8, false, 0xff))
	refused.append(_patched("a creature of no kind (its name's length 0)", sections, order, "HERD", 1 + 8 + 4 + 4 + 2 + 4, 0))
	refused.append(_patched("a farm plot off the map", sections, order, "FRM0", 1 + 4 + 3, 0x7f))
	refused.append(_patched("a negative shrine HP", sections, order, "ARN1", 1 + 8 + 4 + 4 + 3, 0x80))
	# M13 review: a pillar past broken, the shrine above its HP and a creature kind the table dropped are fitted now (_check_fitting).
	for row: Array in refused:
		var label: String = row[0]
		var b: PackedByteArray = row[1]
		var s: WorldSave.Saved = WorldSave.read(b)
		check(not s.ok() and s.maps.is_empty() and s.herd == null, "%s: refused whole (%s)" % [label, s.error])
	note("refusals: %d files, e.g. '%s'" % [refused.size(), WorldSave.read(newer).error])


## [label, the file with section `tag`'s byte `at` (-1: one byte appended) set to `value` (and the byte after it to `next` when >= 0),
## rebuilt with a good checksum]. `xor`: the byte is xored with `value` (sure to change).
static func _patched(label: String, sections: Dictionary[String, PackedByteArray], order: PackedStringArray, tag: String, at: int,
		value: int, xor: bool = false, next: int = -1) -> Array:
	var copy: Dictionary[String, PackedByteArray] = sections.duplicate()
	var payload: PackedByteArray = copy[tag].duplicate()
	if at < 0:
		payload.append(value)
	else:
		payload[at] = (payload[at] ^ value) if xor else value
		if next >= 0:
			payload[at + 1] = next
	copy[tag] = payload
	return [label, rebuild(copy, order)]


## The loads after a crash: the file, its .tmp (between the two renames of a save), its .bak.
func _check_fallbacks(bytes: PackedByteArray) -> void:
	var dir: String = _dir.path_join("fallback")
	var older: PackedByteArray = Rig.fresh(SEED).capture()
	var path: String = dir.path_join("w.evw")
	var broken: PackedByteArray = bytes.slice(0, bytes.size() / 2)
	check_eq(WorldSave.load_from(path).error, "missing", "no file: missing")
	_write(path + ".bak", older)
	var only_bak: WorldSave.Saved = WorldSave.load_from(path)
	check(only_bak.ok() and only_bak.path == path + ".bak", "only the backup left: it loads")
	_write(path, broken)
	var from_bak: WorldSave.Saved = WorldSave.load_from(path)
	check(from_bak.ok() and from_bak.path == path + ".bak" and from_bak.skipped.contains("w.evw:"),
		"a broken file and a good backup: the backup loads, the broken file's reason kept (%s)" % from_bak.skipped)
	DirAccess.remove_absolute(path)
	_write(path + ".tmp", bytes)
	var from_tmp: WorldSave.Saved = WorldSave.load_from(path)
	check(from_tmp.ok() and from_tmp.path == path + ".tmp" and from_tmp.ticks == PLAY_TICKS,
		"cut off between the renames (no file, a whole .tmp): the newer .tmp loads before the backup")
	_write(path + ".tmp", broken)
	_write(path, bytes)
	var stray: WorldSave.Saved = WorldSave.load_from(path)
	check(stray.ok() and stray.path == path, "a stray half .tmp next to a good file: the file loads")
	_write(path + ".bak", broken)
	_write(path, broken)
	var none: WorldSave.Saved = WorldSave.load_from(path)
	check(not none.ok() and none.error.contains("w.evw:") and none.error.contains("w.evw.tmp:") and none.error.contains("w.evw.bak:"),
		"nothing loads: refused, every file's reason (%s)" % none.error.left(120))
	# Saving after the backup loaded: the broken file is replaced, the good backup kept (rotate off), then saves rotate again.
	_write(path + ".bak", older)
	_write(path, broken)
	DirAccess.remove_absolute(path + ".tmp")
	var loaded: WorldSave.Saved = WorldSave.load_from(path)
	check_eq(SaveStore.write_atomic(path, bytes, loaded.path == path), "", "the next save writes")
	check_eq(_read(path), bytes, "the file is the new save")
	check_eq(_read(path + ".bak"), older, "the good backup was not replaced by the broken file")
	# A whole file this build cannot read (a newer build's format or items) is not broken: an older backup does not open in its place, or the next
	# save would replace it. Only a file whose checksum is wrong, its version included, is passed over.
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = sections_of(bytes, order)
	var more: Dictionary[String, PackedByteArray] = sections.duplicate()
	var items: WorldSave.Writer = WorldSave.Writer.new()
	items.u16(ItemDB.count() + 1)
	items.put(sections["ITEM"].slice(2))
	items.text("from_a_newer_build")
	more["ITEM"] = items.bytes
	for row: Array in [["a newer format", rebuild(sections, order, WorldSave.FORMAT_VERSION + 1)], ["an item this build does not know", rebuild(more, order)]]:
		var newer: PackedByteArray = row[1]
		_write(path, newer)
		_write(path + ".bak", older)
		var s: WorldSave.Saved = WorldSave.load_from(path)
		check(not s.ok() and s.stands, "%s: refused although a backup would load (%s)" % [row[0], s.error])
		check(_read(path) == newer and _read(path + ".bak") == older, "and left as it is")
	# Nor is one that another program has for itself now (here its reading is denied): an older backup in its place would be saved over it.
	if OS.get_name() == "Windows":
		_write(path, bytes)
		OS.execute("icacls", [path.replace("/", "\\"), "/deny", "*S-1-1-0:(RD)"])
		var shut: WorldSave.Saved = WorldSave.load_from(path)
		check(not shut.ok() and shut.stands and shut.error.contains("cannot be opened now"), "a world that cannot be opened now: refused (%s)" % shut.error)
		OS.execute("icacls", [path.replace("/", "\\"), "/remove:d", "*S-1-1-0"])
		check_eq(WorldSave.load_from(path).path, path, "let go: it opens")
	var bad_version: PackedByteArray = bytes.duplicate()
	bad_version[4] = 0x7f
	_write(path, bad_version)
	check_eq(WorldSave.load_from(path).path, path + ".bak", "a damaged version number: the backup loads")


## A carried altar (its tiles empty, the world's altar_rect empty) is written put back where it last stood; the live world keeps it carried.
func _check_carried_altar() -> void:
	var r: Rig = Rig.fresh(SEED)
	var s: WorldData = r.maps[Config.MAP_SURFACE]
	var home: Rect2i = s.altar_rect
	Rig.put(s, AltarMove.pickup_edits(s))
	check(not s.altar_rect.has_area(), "the rig's altar is carried")
	# No light now: heretics came in, one to 72 px from the altar's place, one onto it.
	var surface: Arena = r.arenas[Config.MAP_SURFACE]
	surface.sync_world()
	var inside: Array[int] = []
	for off: Vector2 in [Vector2(72, 0), Vector2(0, 6)] as Array[Vector2]:
		inside.append(surface.spawn_heretic(AltarMove.centre_px(home) + off).id)
	var hash_carried: String = s.content_hash()
	var saved: WorldSave.Saved = WorldSave.read(r.capture())
	if not check(saved.ok(), "a world with its altar carried saves: %s" % saved.error):
		return
	check_eq(saved.maps[Config.MAP_SURFACE].altar_rect, home, "the file has the altar where it last stood")
	check_eq(saved.last_altar[Config.MAP_SURFACE], home, "and that place as its last")
	check_ne(saved.hashes[Config.MAP_SURFACE], hash_carried, "the saved hash is the world with its altar")
	check_eq(saved.maps[Config.MAP_SURFACE].content_hash(), saved.hashes[Config.MAP_SURFACE], "and the loaded one has it")
	check(not s.altar_rect.has_area() and s.content_hash() == hash_carried, "the live world still has it carried")
	# Opened, the altar's light is back over them: they walk out of it, as when a raised altar's wider light reaches one.
	var b: Rig = Rig.loaded(saved)
	var back: Arena = b.arenas[Config.MAP_SURFACE]
	b.step(300)
	for h: HereticSim in back.heretics:
		if inside.has(h.id):
			inside.erase(h.id)
			check(Combat.box_outside_light(back.data, back.safe, h.pos) and not h.lit_out, "heretic %d is out of the light (%d px from the altar)" % [
				h.id, roundi(h.pos.distance_to(AltarMove.centre_px(home)))])
	check(inside.is_empty(), "both heretics came back")


## Saving changes no generated world (the golden hashes) and reads none differently.
func _check_golden() -> void:
	var r: Rig = Rig.fresh(Config.DEFAULT_SEED)
	var surface: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE)
	check_eq(surface.content_hash(), SurfaceGen.GOLDEN_HASH, "the generated surface is still golden")
	check_eq(DungeonGen.generate(Config.DEFAULT_SEED).content_hash(), DungeonGen.GOLDEN_HASH, "the generated dungeon is still golden")
	var s: WorldSave.Saved = WorldSave.read(r.capture())
	check(s.ok() and s.maps[Config.MAP_DUNGEON].content_hash() == DungeonGen.GOLDEN_HASH,
		"a saved fresh dungeon loads golden (its boss on it)")
	var bare: Dictionary[int, WorldData] = {Config.MAP_SURFACE: surface, Config.MAP_DUNGEON: DungeonGen.generate(Config.DEFAULT_SEED)}
	var l: WorldSave.Live = WorldSave.Live.new()
	l.maps = bare
	var bare_saved: WorldSave.Saved = WorldSave.read(WorldSave.capture(l))
	check(bare_saved.ok() and bare_saved.maps[Config.MAP_SURFACE].content_hash() == SurfaceGen.GOLDEN_HASH,
		"a bare generated surface saves and loads golden: %s" % bare_saved.error)


## 2-3: the surface's clock and the heretics' kinds and elites go into the file and come back; an arena that keeps kinds off (a session's
## host before 2-4a) takes every heretic as a knife within the knife's HP.
func _check_clock_and_kinds() -> void:
	var r: Rig = Rig.fresh(SEED)
	var a: Arena = r.arenas[Config.MAP_SURFACE]
	a.kinds_on = true
	var bow: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(10, 10)), HereticSim.CROSSBOW, true)
	var priest: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(12, 10)), HereticSim.PRIEST)
	check(bow.hp == bow.max_hp() and bow.max_hp() > HereticSim.kind_num(HereticSim.CROSSBOW, "hp"), "an elite crossbow at its elite HP")
	var l: WorldSave.Live = r.live()
	l.clock = Config.DAY_TICKS + 1234
	var s: WorldSave.Saved = WorldSave.read(WorldSave.capture(l))
	if not check(s.ok() and s.fitted.is_empty(), "a world with the clock and kinds reads exactly: %s %s" % [s.error, " ".join(s.fitted)]):
		return
	check_eq(s.clock, Config.DAY_TICKS + 1234, "the clock comes back")
	var on: Arena = Rig.on_maps(s.maps, SEED).arenas[Config.MAP_SURFACE]
	on.kinds_on = true
	WorldSave.apply_arena(on, s.arenas[Config.MAP_SURFACE])
	var back: Dictionary[int, HereticSim] = {}
	for h: HereticSim in on.heretics:
		back[h.id] = h
	check(back.has(bow.id) and back[bow.id].kind == HereticSim.CROSSBOW and back[bow.id].elite and back[bow.id].hp == bow.hp,
		"the elite crossbow comes back as it was")
	check(back.has(priest.id) and back[priest.id].kind == HereticSim.PRIEST and not back[priest.id].elite, "the priest too")
	var off: Arena = Rig.on_maps(s.maps, SEED).arenas[Config.MAP_SURFACE]
	WorldSave.apply_arena(off, s.arenas[Config.MAP_SURFACE])
	var knives: bool = not off.heretics.is_empty()
	for h: HereticSim in off.heretics:
		knives = knives and h.kind == HereticSim.KNIFE and not h.elite and h.hp <= Config.HERETIC_HP
	check(knives, "kinds off (a bare arena): every heretic a knife within the knife's HP")
	l.clock = 0
	check_eq(WorldSave.read(WorldSave.capture(l)).clock, 0, "the morning saves as the morning")
	# 2-4a: a heretic past its kind's HP (a file from before a kind's HP was tuned down, a kind fitted to the knife) comes back at its kind's
	# full HP, noted; a host's batch with it then reads on a client (its decoder refuses the whole batch for one past it).
	priest.hp = priest.max_hp() + 4
	var over: WorldSave.Saved = WorldSave.read(WorldSave.capture(l))
	check(over.ok() and "; ".join(over.fitted).contains("heretic %d's HP %d cut to its kind's %d" % [priest.id, priest.hp, priest.max_hp()]),
		"a heretic's HP past its kind's is fitted, noted: %s %s" % [over.error, "; ".join(over.fitted)])
	if not over.ok():
		return
	var rec: WorldSave.ArenaRecord = over.arenas[Config.MAP_SURFACE]
	for h: WorldSave.HereticRecord in rec.heretics:
		h.hp = HereticSim.max_hp_of(h.kind, h.elite) + 4  # every record past it, however it came: apply_arena fits it too
	var host: Arena = Rig.on_maps(over.maps, SEED).arenas[Config.MAP_SURFACE]
	host.kinds_on = true
	WorldSave.apply_arena(host, rec)
	var fits: bool = not host.heretics.is_empty()
	for h: HereticSim in host.heretics:
		fits = fits and h.hp == h.max_hp()
	check(fits, "a kinds-on arena (offline, a host) takes no heretic past its kind's HP")
	var batch: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(NetProtocol.encode_enemies(1, Config.MAP_SURFACE, host.shrine_hp_now(),
		host.enemy_states(1)))
	check(batch.ok and batch.enemies.size() == host.heretics.size(), "a client reads the host's batch of them (%s, %d of %d)" % [batch.ok,
		batch.enemies.size(), host.heretics.size()])


## A fight under way when the world was saved comes back as the map emptying leaves it (BossFight.reset): the boss asleep at home with
## its full HP, its pillars whole, the heretics it called gone; the other heretics stay.
func _check_fight_reset() -> void:
	var r: Rig = Rig.fresh(SEED)
	var a: Arena = r.arenas[Config.MAP_DUNGEON]
	var f: BossFight = a.boss
	var plain: HereticSim = a.spawn_heretic(Arena.spawn_feet(a.spawn_cells[0]))
	f.wake([] as Array[Player])
	f.set_pillar_hits(0, 5)
	f.hit(10, 0)
	var add: HereticSim = a.spawn_heretic(f.sim.pos + Vector2(28, 0))
	f.sim.adds.append(add.id)
	check(f.sim.awake() and f.sim.hp < f.sim.hp_max, "the rig's boss is awake and hurt")
	var s: WorldSave.Saved = WorldSave.read(r.capture())
	if not check(s.ok(), "a world saved mid-fight reads: %s" % s.error):
		return
	var b: Rig = Rig.loaded(s)
	var g: BossFight = b.arenas[Config.MAP_DUNGEON].boss
	check_eq(g.sim.state, BossSim.State.SLEEP, "the boss is back asleep")
	check(g.sim.hp == g.sim.hp_max and g.sim.pos == g.sim.home, "at home with its full HP")
	check(g.pillars.all(func(p: BossFight.Pillar) -> bool: return p.hits == 0 and not p.fallen), "its pillars whole again")
	var ids: Array[int] = []
	for h: HereticSim in b.arenas[Config.MAP_DUNGEON].heretics:
		ids.append(h.id)
	check(not ids.has(add.id), "the heretic it called is gone")
	check(ids.has(plain.id), "the dungeon's own heretic stays")
	check(f.sim.awake() and f.pillars[0].hits == 5, "saving did not touch the live fight")


## A sleeping boss's pillar with more hits than its broken state (a test flag allows up to 99) is written cut to the broken state, as its
## snapshot site cuts it: the writer never writes what its reader refuses (review: --test-pillar-hits=1:20 made a world that did not load).
func _check_pillar_cap() -> void:
	var r: Rig = Rig.fresh(SEED)
	var f: BossFight = r.arenas[Config.MAP_DUNGEON].boss
	f.set_pillar_hits(0, 20)
	var s: WorldSave.Saved = WorldSave.read(r.capture())
	if not check(s.ok(), "a sleeping boss's pillar past broken saves and reads: %s" % s.error):
		return
	var g: BossFight = Rig.loaded(s).arenas[Config.MAP_DUNGEON].boss
	var broken: int = BossFight.Pillar.hits_per_state() * 3
	check(g.pillars[0].fallen and g.pillars[0].hits == broken, "it comes back as rubble at the broken state's hits")
	check_eq(f.pillars[0].hits, 20, "the live pillar keeps its hits")


## M13 review (● R54 "보스와 기둥" go on where they were): a boss killed in play lies dead with its pillars as the fight left them, whole,
## cracked or rubble, each blocking as it did (BossFight.setup alone lays every pillar of a dead boss down: right for a flag's dead boss).
func _check_dead_pillars() -> void:
	var r: Rig = Rig.fresh(SEED)
	var f: BossFight = r.arenas[Config.MAP_DUNGEON].boss
	var broken: int = BossFight.Pillar.hits_per_state() * 3
	f.set_pillar_hits(1, broken)
	f.set_pillar_hits(2, BossFight.Pillar.hits_per_state() + 1)
	f.wake([] as Array[Player])
	f.hit(f.sim.hp, 0)
	check(f.sim.state == BossSim.State.DEAD and r.maps[Config.MAP_DUNGEON].progress.boss_defeated, "the rig's boss is killed in play")
	var want: Array = []
	for p: BossFight.Pillar in f.pillars:
		want.append([p.hits, p.fallen, r.maps[Config.MAP_DUNGEON].blockers.has(p.tile)])
	var s: WorldSave.Saved = WorldSave.read(r.capture())
	if not check(s.ok() and s.fitted.is_empty(), "a world with a boss killed in play reads: %s" % s.error):
		return
	var b: Rig = Rig.loaded(s)
	var g: BossFight = b.arenas[Config.MAP_DUNGEON].boss
	var got: Array = []
	for p: BossFight.Pillar in g.pillars:
		got.append([p.hits, p.fallen, b.maps[Config.MAP_DUNGEON].blockers.has(p.tile)])
	check(g.sim.state == BossSim.State.DEAD, "it lies dead after the load")
	check_eq(got, want, "its pillars as the fight left them: whole and cracked ones standing (blocking), the broken one rubble")
	var shape: bool = str(want.slice(0, 2)) == str([[0, false, true], [broken, true, false]]) and str(want[2]).ends_with("true]")
	check(shape, "(whole blocks, rubble does not, cracked blocks: %s)" % str(want))
	check_eq(differing(b.capture(), r.capture()), PackedStringArray(), "and it saves again as it was")


## An animal where the altar carried at the save is put back: beside it once opened (nothing walks out from inside its tiles).
func _check_herd_under_altar() -> void:
	var d: WorldData = SurfaceGen.generate(3, Config.MAP_SIZE)
	var h: Creatures = Creatures.new()
	h.setup(d, 3, true)
	var rec: WorldSave.HerdRecord = WorldSave.HerdRecord.new()
	var mid: Vector2i = d.altar_rect.get_center()
	for c: Vector2i in [mid, mid + Vector2i(-1, 0), mid + Vector2i(0, 1)]:
		var r: WorldSave.CreatureRecord = WorldSave.CreatureRecord.new()
		r.id = rec.creatures.size() + 1
		r.kind = &"hare"
		r.pos = Arena.spawn_feet(c)
		r.home = r.pos
		r.hp = 1
		rec.creatures.append(r)
	WorldSave.apply_herd(h, rec)
	check_eq(h.list.size(), 3, "setup: three animals under the altar")
	for c: CreatureSim in h.list:
		check(Movement.can_stand(d, c.pos), "animal %d under the altar put back stands free (%s)" % [c.id, c.pos])


## M13 review: the dungeon's spawn tiles follow mining (Arena._sync_dungeon_terrain). Before, the live arena kept the tiles of its setup
## while a loaded one worked them out on the mined map, so after the same "everyone left" the two spawned elsewhere (ARN1 differed) and the
## determinism claim did not hold where players had mined. Here: walls mined next to the far floor, the live arena's tiles = worked out on
## the mined map, and a loaded world spawns its heretics where the world that never stopped does (stand-in players: the Rig has none).
func _check_mined_spawns() -> void:
	var a: Rig = Rig.fresh(SEED)
	var dg: WorldData = a.maps[Config.MAP_DUNGEON]
	var arena: Arena = a.arenas[Config.MAP_DUNGEON]
	var before: Array[Vector2i] = arena.spawn_cells.duplicate()
	var dist: Dictionary[Vector2i, int] = Arena.arrival_distances(dg)
	# Audit 1211 #36/#60: a swing that only cracks a rock (its hits in the WALL byte), a built door opened and closed and a wall torch put up
	# open and close no tile on the terrain: the spawn tiles are not worked out again (they were on every landed pickaxe swing), nor the deep
	# tiles (the elites' roll reads them: Arena.deep_cells, worked out when asked).
	var walked: int = arena.stat("terrain_synced")
	arena.deep_cells()
	var deep_walked: int = arena.stat("deep_built")
	var rock: Vector2i = Walls.NO_CELL
	var floor_at: Vector2i = Walls.NO_CELL
	for c0: Vector2i in dist:
		for d0: Vector2i in DungeonGen.STEPS:
			if rock == Walls.NO_CELL and Walls.kind_at(dg, c0 + d0) == Walls.KIND_ROCK:
				rock = c0 + d0
		if floor_at == Walls.NO_CELL and dist[c0] > 4 and dg.get_value(WorldData.Layer.PLACEABLE, c0) == WorldData.PLACEABLE_NONE \
				and not Walls.is_wall(dg, c0 + Vector2i(0, 1)):
			floor_at = c0
	var quiet: Array[EditLog.WorldEdit] = [EditLog.WorldEdit.new(WorldData.Layer.WALL, rock, Walls.pack(Walls.KIND_ROCK, 1)),
		EditLog.WorldEdit.new(WorldData.Layer.WALL, floor_at, Walls.pack(Walls.KIND_DOOR, 0)),
		EditLog.WorldEdit.new(WorldData.Layer.WALL, floor_at, Walls.pack(Walls.KIND_DOOR_OPEN, 0)),
		EditLog.WorldEdit.new(WorldData.Layer.WALL, floor_at, 0)]
	for e0: EditLog.WorldEdit in quiet:
		Rig.put(dg, [e0] as Array[EditLog.WorldEdit])
		a.step(1)
		arena.deep_cells()
	check(arena.stat("terrain_synced") == walked and arena.spawn_cells == before,
		"a crack, a door put up, opened and taken down: the spawn tiles not worked out again (%d walks)" % (arena.stat("terrain_synced") - walked))
	check_eq(arena.stat("deep_built"), deep_walked, "nor the deep tiles")
	Rig.put(dg, [EditLog.WorldEdit.new(WorldData.Layer.WALL, rock, Walls.pack(Walls.KIND_ROCK, 0))] as Array[EditLog.WorldEdit])
	var mined: Array[EditLog.WorldEdit] = []
	for c: Vector2i in dist:
		if dist[c] < Config.HERETIC_SPAWN_ARRIVAL_MIN_TILES + 6:
			continue
		for d: Vector2i in DungeonGen.STEPS:
			var w: Vector2i = c + d
			if mined.size() < 40 and dg.in_bounds(w) and Walls.kind_at(dg, w) == Walls.KIND_ROCK and w.x > 1 and w.y > 1 \
					and w.x < dg.size.x - 2 and w.y < dg.size.y - 2:
				mined.append(EditLog.WorldEdit.new(WorldData.Layer.WALL, w, 0))
	Rig.put(dg, mined)
	a.step(1)
	check(mined.size() >= 10, "%d rock walls mined next to the far floor" % mined.size())
	check_eq(arena.stat("terrain_synced"), walked + 1, "the rocks broken: worked out again, once")
	arena.deep_cells()
	arena.deep_cells()
	check_eq(arena.stat("deep_built"), deep_walked + 1, "and the deep tiles, once")
	var fresh: Array[Vector2i] = Arena.dungeon_spawn_cells(dg)
	check(arena.spawn_cells == fresh, "the live arena's spawn tiles are worked out on the mined map (%d, fresh %d)" % [arena.spawn_cells.size(),
		fresh.size()])
	check(arena.spawn_cells != before, "and they changed (%d -> %d)" % [before.size(), arena.spawn_cells.size()])
	a.quiesce()
	var s: WorldSave.Saved = WorldSave.read(a.capture())
	if not check(s.ok(), "the mined world reads: %s" % s.error):
		return
	var b: Rig = Rig.loaded(s)
	var pa: Player = Player.new()
	pa.setup(dg, "paladin", DungeonGen.arrival_point(dg), Config.SPAWN_FACING)
	var pb: Player = Player.new()
	pb.setup(b.maps[Config.MAP_DUNGEON], "paladin", DungeonGen.arrival_point(b.maps[Config.MAP_DUNGEON]), Config.SPAWN_FACING)
	var spawned: int = 0
	var same: bool = true
	for i: int in 6:
		var ha: HereticSim = a.arenas[Config.MAP_DUNGEON].try_spawn([pa] as Array[Player])
		var hb: HereticSim = b.arenas[Config.MAP_DUNGEON].try_spawn([pb] as Array[Player])
		same = same and (ha == null) == (hb == null) and (ha == null or ha.pos == hb.pos)
		spawned += 1 if ha != null else 0
	check(spawned > 0 and same, "%d heretics spawned, each where the world that never stopped put its own" % spawned)
	check_eq(differing(b.capture(), a.capture()), PackedStringArray(), "every section the same after the spawns (ARN1 too)")
	pa.free()
	pb.free()


## Audit 1211 #36/#60: the dungeon's spawn tiles and its deep tiles are worked out again only when the terrain they read changed (a rock or
## bedrock wall's coming or going, a placeable), no longer on every change of the WALL byte (a crack's hits, a built wall, a door). Over many
## random edits of every kind on both dungeons, after each sync, they are what the rule works out from scratch on the map as it is.
func _check_spawn_tiles_follow_terrain() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1211
	for d: WorldData in [DungeonGen.generate(SEED), DungeonGen.generate2(SEED)] as Array[WorldData]:
		var arena: Arena = Arena.new()
		arena.setup(d, SEED)
		var dist: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
		var near: Array[Vector2i] = []
		for c: Vector2i in dist:
			for dd: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if d.in_bounds(c + dd) and c.x + dd.x > 1 and c.y + dd.y > 1 and c.x + dd.x < d.size.x - 2 and c.y + dd.y < d.size.y - 2:
					near.append(c + dd)
		var kinds: Dictionary[String, int] = {}
		var wrong: int = 0
		var deep_wrong: int = 0
		var walked: int = arena.stat("terrain_synced")
		for i: int in 160:
			var op: int = [0, 0, 0, 1, 2, 3, 4, 5][rng.randi_range(0, 7)]
			var what: String = ["crack", "break", "rock back", "built", "placeable", "nothing"][op]
			var e: EditLog.WorldEdit = null
			for t: int in 40:
				if op == 5:
					break
				var c2: Vector2i = near[rng.randi_range(0, near.size() - 1)]
				var was: int = d.get_value(WorldData.Layer.WALL, c2)
				var place: int = d.get_value(WorldData.Layer.PLACEABLE, c2)
				if op == 0 and Walls.is_natural(d, c2):
					e = EditLog.WorldEdit.new(WorldData.Layer.WALL, c2, Walls.pack(was & Walls.KIND_MASK, rng.randi_range(1, 5)))
				elif op == 1 and Walls.kind_at(d, c2) == Walls.KIND_ROCK:
					e = EditLog.WorldEdit.new(WorldData.Layer.WALL, c2, 0)
				elif op == 2 and was == 0 and place == WorldData.PLACEABLE_NONE:
					e = EditLog.WorldEdit.new(WorldData.Layer.WALL, c2, Walls.pack(Walls.KIND_ROCK, 0))
				elif op == 3 and not Walls.is_natural(d, c2):
					var built: Array[int] = [Walls.KIND_STONE, Walls.KIND_DOOR, Walls.KIND_DOOR_OPEN, Walls.KIND_NONE]
					e = EditLog.WorldEdit.new(WorldData.Layer.WALL, c2, Walls.pack(built[rng.randi_range(0, 3)], 0))
				elif op == 4 and not Walls.is_wall(d, c2) and (place == WorldData.PLACEABLE_NONE or Arena.PLAYER_PLACED.has(place)
						or place == WorldData.PLACEABLE_WALL_TORCH):
					var placed: Array[int] = [WorldData.PLACEABLE_WALL_TORCH, WorldData.PLACEABLE_WORKBENCH, WorldData.PLACEABLE_NONE]
					e = EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c2, placed[rng.randi_range(0, 2)])
				if e != null:
					break
			if e != null:
				EditLog.apply_to_data(d, e)
				var had: int = kinds.get(what, 0)
				kinds[what] = had + 1
			arena.sync_world()
			if i % 4 == 3:
				wrong += 0 if arena.spawn_cells == Arena.dungeon_spawn_cells(d) else 1
				var deep: Dictionary[Vector2i, bool] = {}
				var now: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
				for c3: Vector2i in now:
					if now[c3] >= Config.HERETIC_ELITE_DEEP_TILES:
						deep[c3] = true
				deep_wrong += 0 if arena.deep_cells() == deep else 1
		note("map %d: %s, %d walks of the spawn tiles" % [d.map_id, kinds, arena.stat("terrain_synced") - walked])
		var cracks: int = kinds.get("crack", 0)
		var breaks: int = kinds.get("break", 0)
		var builds: int = kinds.get("built", 0)
		check(wrong == 0 and deep_wrong == 0 and cracks > 10 and breaks > 3 and builds > 3,
			"map %d: over %s, the spawn and deep tiles = the rule from scratch (%d / %d differ; %d walks)" % [d.map_id, kinds, wrong, deep_wrong,
			arena.stat("terrain_synced") - walked])
		# Audit 1211 review: the placeables half of the terrain (terrain_key): a blocking placeable no player put down (a broken shrine) on a
		# spawn tile and taken away again. The random edits above put only a torch or a station down (not terrain).
		var spot: Vector2i = Walls.NO_CELL
		for c4: Vector2i in arena.spawn_cells:
			if d.get_value(WorldData.Layer.PLACEABLE, c4) == WorldData.PLACEABLE_NONE:
				spot = c4
				break
		var follows: Array[bool] = []
		for v: int in [WorldData.PLACEABLE_SHRINE_BROKEN, WorldData.PLACEABLE_NONE]:
			EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, spot, v))
			arena.sync_world()
			follows.append(arena.spawn_cells == Arena.dungeon_spawn_cells(d) and arena.deep_cells() == _deep_from_scratch(d)
				and arena.spawn_cells.has(spot) == (v == WorldData.PLACEABLE_NONE))
		check(spot != Walls.NO_CELL and follows.size() == 2 and not follows.has(false),
			"map %d: a broken shrine put on spawn tile %s and taken away: the spawn and deep tiles follow (%s)" % [d.map_id, spot, follows])


## The dungeon's deep tiles worked out from scratch (Arena.deep_cells' rule).
static func _deep_from_scratch(d: WorldData) -> Dictionary[Vector2i, bool]:
	var deep: Dictionary[Vector2i, bool] = {}
	var dist: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
	for c: Vector2i in dist:
		if dist[c] >= Config.HERETIC_ELITE_DEEP_TILES:
			deep[c] = true
	return deep


## M13 review: tuning a PROVISIONAL value (README 임시값) must not lock a world out. A file as a build with other values would write it: a
## chest of two slots more (a stack in one of them), a shop with an offer this game has not, a drop and a chest stack past their stack size,
## a sword past full durability, a collection entry past the table (format-29: with a count, and a chosen skill of a class that is not
## there), the altar past its top tier, a pillar past broken, the shrine above its
## HP, a creature of a kind the table dropped. It loads, fitted to this build (each change noted), and plays.
func _check_fitting(bytes: PackedByteArray) -> void:
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = sections_of(bytes, order)
	var plain: WorldSave.Saved = WorldSave.read(bytes)
	if not check(plain.ok() and plain.fitted.is_empty(), "the rich world reads with nothing fitted"):
		return
	var parts: Dictionary = map_parts(sections["MAP0"])
	var raw: PackedByteArray = parts["raw"]
	var surface: WorldData = plain.maps[Config.MAP_SURFACE]
	var cells: int = surface.size.x * surface.size.y
	var at: int = WorldSnapshot.HEADER_SIZE + WorldData.LAYER_COUNT * cells
	var drops: int = raw.decode_u16(at)
	check(drops >= 1, "the rich surface has drops (%d)" % drops)
	raw[at + 2 + 5] = 255  # the first drop's count, past any stack
	var chests_at: int = at + 2 + WorldData.DROP_BYTES * drops
	var chests: int = raw.decode_u16(chests_at)
	var old_chest: int = 4 + EditLog.STACK_BYTES * Config.CHEST_SLOTS
	var wider: PackedByteArray = raw.slice(0, chests_at + 2)
	var planks: PackedByteArray = PackedByteArray([ItemDB.index_of(&"planks") + 1, 3, ItemDB.Grade.NONE, 0, 0, 0, 0])
	var empty_slot: PackedByteArray = PackedByteArray()
	empty_slot.resize(EditLog.STACK_BYTES)  # format-29: a chest slot is seven bytes (its last two an inscription and tempered uses)
	for i: int in chests:
		var chest: PackedByteArray = raw.slice(chests_at + 2 + old_chest * i, chests_at + 2 + old_chest * (i + 1))
		for k: int in Config.CHEST_SLOTS:
			var st: int = 4 + EditLog.STACK_BYTES * k
			if chest[st] == ItemDB.index_of(&"stone_a") + 1:
				chest[st + 1] = 255  # past the stone's stack
			if chest[st] == ItemDB.index_of(&"sword_t1") + 1:
				chest.encode_u16(st + 3, 9999)  # past the sword's full durability
				chest[st + 6] = Config.HAMMER_KEEPS + 1  # format-29: and one tempered use more than the hammer gives
		wider.append_array(chest)
		wider.append_array(planks)  # two slots more: planks in the first, the second empty
		wider.append_array(empty_slot)
	var shop_at: int = chests_at + 2 + old_chest * chests
	var offers: int = raw.decode_u8(shop_at)
	var stock: PackedByteArray = raw.slice(shop_at + 1, shop_at + 1 + offers)
	wider.append(offers + 1)
	wider.append(4)  # an offer this game has not, in front
	wider.append_array(stock)
	var tail: PackedByteArray = raw.slice(shop_at + 1 + offers)
	var zone_end: int = 1 + (WorldSnapshot.ZONE_BYTES if tail[0] == 1 else 0)
	var room: bool = Collection.total() < Collection.ROWS  # review: a full table has no row past it (its bit and count are other cells)
	if tail[zone_end] == 1:
		if room:
			tail[zone_end + 1 + (Collection.total() >> 3)] |= 1 << (Collection.total() & 7)  # an entry past the table
			tail.encode_u16(zone_end + 1 + NetProtocol.COLLECTION_COUNTS_AT + 2 * Collection.total(), 7)  # format-29: a count on that row
		tail[zone_end + 1 + NetProtocol.COLLECTION_CHOSEN_AT + Config.CLASSES.size()] = 1  # and a chosen skill of a class this game has not
	var progress_at: int = zone_end + 1 + (WorldSnapshot.COLLECTION_BYTES if tail[zone_end] == 1 else 0)
	if tail[progress_at] == 1:
		tail[progress_at + 1] = Config.ALTAR_TIER_MAX + 3
	wider.append_array(tail)
	var ids: Array[StringName] = [&"gone_offer"]
	var saved_ids: Array[StringName] = parts["offers"]
	ids.append_array(saved_ids)
	parts["raw"] = wider
	parts["chest_slots"] = Config.CHEST_SLOTS + 2
	parts["offers"] = ids
	var tuned: Dictionary[String, PackedByteArray] = sections.duplicate()
	tuned["MAP0"] = map_payload(parts)
	var boss: PackedByteArray = sections["BOSS"].duplicate()
	boss[1 + 8 + 4 + 1 + 4 + 4 + 1 + 1] = 0x7f  # pillar 0's hits past broken
	tuned["BOSS"] = boss
	var shrine: PackedByteArray = sections["ARN1"].duplicate()
	shrine[1 + 8 + 4 + 4 + 2] = 0x7f  # the shrine's HP far above Config.SHRINE_HP
	tuned["ARN1"] = shrine
	var herd: PackedByteArray = tuned["HERD"].duplicate()
	herd[1 + 8 + 4 + 4 + 2 + 4 + 1] = 0x5a  # the first creature's kind: a name the table has not
	tuned["HERD"] = herd
	var s: WorldSave.Saved = WorldSave.read(rebuild(tuned, order))
	if not check(s.ok(), "a file of other PROVISIONAL values loads: %s" % s.error):
		return
	var notes: String = " | ".join(s.fitted)
	var wants: PackedStringArray = ["2 stacks cut to their stack size", "chests had %d slots, now %d" % [Config.CHEST_SLOTS + 2, Config.CHEST_SLOTS], "shop's stock matched",
		"1 chosen skills this game's classes do not have left out", "altar's tier", "durability cut to full", "1 stacks' tempered uses cut to this game's most (%d)" % Config.HAMMER_KEEPS,
		"pillar 0's hits", "shrine's HP", "kind 'Z"]
	if room:
		wants.append_array(PackedStringArray(["collection entries past", "1 collection counts past this game's %d rows left out" % Collection.total()]))
	for want: String in wants:
		check(notes.contains(want), "fitted: %s (%s)" % [want, notes.left(300)])
	var fs: WorldData = s.maps[Config.MAP_SURFACE]
	var held: WorldData.Chest = fs.chests[fs.held_chests()[0]] if not fs.held_chests().is_empty() else null
	var found: Dictionary[StringName, ItemStack] = {}
	if held != null:
		for st: ItemStack in held.slots:
			if st != null:
				found[st.id] = st
	check(found.has(&"planks") and found[&"planks"].count == 3, "the stack from the extra slot moved into a free slot")
	check(found.has(&"stone_a") and found[&"stone_a"].count == ItemDB.get_def(&"stone_a").stack_max, "the stone stack cut to its size")
	check(found.has(&"sword_t1") and found[&"sword_t1"].durability == ItemDB.get_def(&"sword_t1").durability and found[&"sword_t1"].tempered == Config.HAMMER_KEEPS,
		"the sword cut to full, its tempered uses to the most")
	check_eq(fs.shop.stock_bytes(), surface.shop.stock_bytes(), "the shop's stock as saved, by item (the gone offer left out)")
	check_eq(fs.collection.count(), surface.collection.count(), "the collection's entries this game has")
	check(fs.collection.counts() == Collection.new().counts() and fs.collection.chosen() == Collection.new().chosen(),
		"format-29: no count and no chosen skill this game has no place for")
	check_eq(fs.progress.altar_tier, Config.ALTAR_TIER_MAX, "the tier at this game's top")
	check(s.arenas[Config.MAP_DUNGEON].shrine_hp == Config.SHRINE_HP, "the shrine at its full HP")
	check_eq(s.herd.creatures.size(), plain.herd.creatures.size() - 1, "the creature of the dropped kind left out")
	var b: Rig = Rig.loaded(s)
	b.step(30)
	var again: WorldSave.Saved = WorldSave.read(b.capture())
	check(again.ok() and again.fitted.is_empty(), "it plays and saves again as this build's file (nothing to fit)")


## [map id, raw size, hash, serial, last place, chest slots, offers, raw] of a MAP section (its fields as WorldSave._read_map reads them).
static func map_parts(payload: PackedByteArray) -> Dictionary:
	var r: WorldSave.Reader = WorldSave.Reader.new(payload)
	var map: int = r.u8()
	var raw_size: int = r.u32()
	var out: Dictionary = {"map": map, "raw_size": raw_size, "hash": r.take(16), "serial": r.u32(), "last": r.take(8),
		"chest_slots": r.u8()}
	var ids: Array[StringName] = []
	var n: int = r.u8()
	for i: int in n:
		ids.append(StringName(r.text()))
	out["offers"] = ids
	var packed: PackedByteArray = r.take(r.u32())
	out["raw"] = packed.decompress(raw_size, WorldSnapshot.COMPRESSION)
	return out


static func map_payload(parts: Dictionary) -> PackedByteArray:
	var w: WorldSave.Writer = WorldSave.Writer.new()
	var raw: PackedByteArray = parts["raw"]
	var map: int = parts["map"]
	var hash: PackedByteArray = parts["hash"]
	var serial: int = parts["serial"]
	var last: PackedByteArray = parts["last"]
	var chest_slots: int = parts["chest_slots"]
	var ids: Array[StringName] = parts["offers"]
	w.u8(map)
	w.u32(raw.size())
	w.put(hash)
	w.u32(serial)
	w.put(last)
	w.u8(chest_slots)
	w.u8(ids.size())
	for id: StringName in ids:
		w.text(String(id))
	var packed: PackedByteArray = raw.compress(WorldSnapshot.COMPRESSION)
	w.u32(packed.size())
	w.put(packed)
	return w.bytes


# --- format-29: the old shapes, every fixture, the new cells ----------------------------------------------------------------

## The folder of the committed save files of every age (its README says which build wrote each).
const FIXTURES: String = "res://tests/fixtures/saves"
## The one fit note a committed world file reads with: the two worlds of the river village's first plan are laid out again (WorldSave._refit_village).
const RIVER_NOTE: String = "surface: the river village laid out as it is now"


## ● R116: how many goods the merchant had when the committed files were written (all but 7/36a01b03, 17); his three crystals and
## the silver ore came after them, at the end of Config.SHOP_SELLS.
const OLD_GOODS: int = 14


## The note a file written with `had` goods reads with where this game has more: they are fitted in, full.
static func goods_note(had: int = OLD_GOODS) -> String:
	return "surface: the shop's stock matched to this game's %d offers (%d saved)" % [Shop.offers().size(), had]


## Whether that is all that was fitted into `s`.
static func only_his_goods(s: WorldSave.Saved) -> bool:
	return s.fitted == PackedStringArray([goods_note()])


## His stock as a build with `count` goods hashed it.
class OldShop:
	extends Shop
	var count: int = OLD_GOODS

	func stock_bytes() -> PackedByteArray:
		return super.stock_bytes().slice(0, count)


## The content hash of `d` without the goods that came after its file (written with `had`): the one the file names, if nothing else of the map
## was fitted.
static func hash_as_saved(d: WorldData, had: int = OLD_GOODS) -> String:
	if d.shop == null:
		return d.content_hash()
	var now: Shop = d.shop
	var old: OldShop = OldShop.new()
	old.stock = now.stock
	old.count = had
	d.shop = old
	var out: String = d.content_hash()
	d.shop = now
	return out


## format-29: the snapshot bytes `raw` of one map as this build writes them, in the shape a file of `version` holds them (WorldSave.lift_raw's
## way back): for a version up to WorldSave.FORMAT_OLD_MAPS every chest slot loses its two last bytes (EditLog.STACK_BYTES ->
## STACK_BYTES_V6) and a collection is its six bytes again (WorldSnapshot.COLLECTION_BYTES -> COLLECTION_BYTES_V6: u16 the rows registered,
## u32 kills). Empty when the old shape cannot hold the map: a slot's inscription or tempered uses are not 0, a row past the sixteenth is
## registered, a row has a count, a class a chosen skill.
static func lower_raw(raw: PackedByteArray, version: int) -> PackedByteArray:
	if version > WorldSave.FORMAT_OLD_MAPS:
		return raw
	var size: Vector2i = Vector2i(raw.decode_u16(0), raw.decode_u16(2))
	var at: int = WorldSnapshot.HEADER_SIZE + WorldData.LAYER_COUNT * size.x * size.y
	at += 2 + WorldData.DROP_BYTES * raw.decode_u16(at)
	var chests: int = raw.decode_u16(at)
	at += 2
	var out: PackedByteArray = raw.slice(0, at)
	for i: int in chests:
		var c: int = at + WorldSnapshot.CHEST_BYTES * i
		out.append_array(raw.slice(c, c + 4))
		for k: int in Config.CHEST_SLOTS:
			var st: int = c + 4 + EditLog.STACK_BYTES * k
			if raw[st + EditLog.STACK_BYTES_V6] != 0 or raw[st + EditLog.STACK_BYTES_V6 + 1] != 0:
				return PackedByteArray()
			out.append_array(raw.slice(st, st + EditLog.STACK_BYTES_V6))
	# The shop and the rare zone as they are, then the collection where the map has one.
	var col_at: int = collection_at(raw)
	out.append_array(raw.slice(at + WorldSnapshot.CHEST_BYTES * chests, col_at + 1))
	var rest: int = col_at + 1
	if raw[col_at] == 1:
		var col: PackedByteArray = raw.slice(rest, rest + WorldSnapshot.COLLECTION_BYTES)
		var old: PackedByteArray = col.slice(0, 2)
		old.append_array(col.slice(NetProtocol.COLLECTION_KILLS_AT, NetProtocol.COLLECTION_KILLS_AT + 4))
		if col.count(0) != col.size() - (old.size() - old.count(0)):
			return PackedByteArray()  # a byte of it that the old six do not hold is not 0
		out.append_array(old)
		rest += WorldSnapshot.COLLECTION_BYTES
	out.append_array(raw.slice(rest))
	return out


## format-29: where the collection's flag stands in a map's snapshot bytes `raw` (this build's shape): after the chests, the shop and the rare
## zone. Its block (WorldSnapshot.COLLECTION_BYTES) follows a flag of 1.
static func collection_at(raw: PackedByteArray) -> int:
	var at: int = WorldSnapshot.HEADER_SIZE + WorldData.LAYER_COUNT * raw.decode_u16(0) * raw.decode_u16(2)
	at += 2 + WorldData.DROP_BYTES * raw.decode_u16(at)
	at += 2 + WorldSnapshot.CHEST_BYTES * raw.decode_u16(at)
	at += 1 + raw.decode_u8(at)
	return at + 1 + (WorldSnapshot.ZONE_BYTES if raw.decode_u8(at) == 1 else 0)


## format-29: the sections of a file this build wrote (`sections`: tag -> payload, sections_of) as a file of world format `version` holds them,
## for tests that make an old file out of this build's own (rebuild(as_old(sections, 5), WorldSave.TAGS_V5, 5)): stamping an old number on this
## build's sections is no old file any more. The one place that knows the old shapes; each commit that changes a section's shape lowers it here.
## MAP0..MAP2 (lower_raw: a chest's slots back to five bytes, the collection back to six; the content hash in the section stays,
## WorldData.content_hash did not change). A map that is not there (one byte) and every other section go as they are: good for the versions
## 2 to 6 (a version 1 file's
## heretic record is older than this build's ARNn, and nothing here lowers that; FOLK goes without the villagers this build only keeps:
## lower_folk). Empty (rebuilt, it reads as no file) when the old shape
## cannot hold what a section has. A section the version has not at all is left out, whatever it holds (SOLD, TALE and LIFE before 7, FOLK
## before 6, ...: a world of then had no such thing to lose, and a file of then with a favour done is this one without its TALE).
## Commit 6: ARNn loses each heretic's marks byte and the elites' rest at its end (lower_arena), whatever they hold: a build of then had the
## rest, a spent priest and a sunken root alive in its arena and wrote none of them, so its file of this world is this one without them.
static func as_old(sections: Dictionary[String, PackedByteArray], version: int) -> Dictionary[String, PackedByteArray]:
	var out: Dictionary[String, PackedByteArray] = {}
	var had: PackedStringArray = tags_of(version)
	for tag: String in sections:
		if not had.has(tag):
			continue
		var payload: PackedByteArray = sections[tag]
		if tag.begins_with("MAP") and payload.size() > 1:
			var parts: Dictionary = map_parts(payload)
			var now: PackedByteArray = parts["raw"]
			var raw: PackedByteArray = lower_raw(now, version)
			if raw.is_empty():
				return {}
			parts["raw"] = raw
			payload = map_payload(parts)
		if tag.begins_with("ARN") and payload.size() > 1:
			payload = lower_arena(payload)
			if payload.is_empty():
				return {}
		if tag == "FOLK" and payload.size() > 1:
			payload = lower_folk(payload)
			if payload.is_empty():
				return {}
		out[tag] = payload
	return out


## format-29: a FOLK section of this build (one with a day in it) as a build of format 6 wrote it: without the villagers this build only
## keeps (WorldProgress.served_unknown). A build of then left such a name out with a note, so its own file of this world never had one.
## Empty when it cannot be walked.
static func lower_folk(now: PackedByteArray) -> PackedByteArray:
	var r: WorldSave.Reader = WorldSave.Reader.new(now)
	var w: WorldSave.Writer = WorldSave.Writer.new()
	w.u8(r.u8())
	w.u32(r.u32())
	w.u8(r.u8())
	var known: PackedStringArray = []
	for i: int in r.u8():
		var id: String = r.text()
		if VillagerTalk.knows(StringName(id)):
			known.append(id)
	w.u8(known.size())
	for id: String in known:
		w.text(id)
	return w.bytes if r.done() else PackedByteArray()


## format-29: an ARNn section of this build (one with an arena in it) as a file of version 2 to 6 holds it: every heretic without its marks
## byte, and no elites' rest after them. Empty when it cannot be walked.
static func lower_arena(now: PackedByteArray) -> PackedByteArray:
	var r: WorldSave.Reader = WorldSave.Reader.new(now)
	var w: WorldSave.Writer = WorldSave.Writer.new()
	w.u8(r.u8())
	w.put(r.take(8 + 4 + 4 + 4))  # the random state, the next id, the spawn timer, the shrine's HP
	var n: int = r.u16()
	w.u16(n)
	for i: int in n:
		w.put(r.take(4 + 16 + 16 + 1 + 1 + 4 * 7 + 1 + 4))  # up to its clock
		w.text(r.text())  # its kind
		w.u8(r.u8())  # elite
		r.u8()  # its marks: not in a file of then
		if not r.ok:
			return PackedByteArray()
	r.u32()  # the elites' rest: not either
	return w.bytes if r.done() else PackedByteArray()


## The sections a world file of format `version` has (WorldSave.FORMAT_VERSION_MIN .. FORMAT_VERSION).
static func tags_of(version: int) -> PackedStringArray:
	var all: Array[PackedStringArray] = [WorldSave.TAGS_V1, WorldSave.TAGS_V2, WorldSave.TAGS_V3, WorldSave.TAGS_V4, WorldSave.TAGS_V5,
		WorldSave.TAGS_V6, WorldSave.TAGS]
	return all[clampi(version, WorldSave.FORMAT_VERSION_MIN, WorldSave.FORMAT_VERSION) - 1]


## Every file under FIXTURES (its folders too) whose name ends with `suffix`, sorted.
static func fixture_files(suffix: String, dir: String = FIXTURES) -> PackedStringArray:
	var out: PackedStringArray = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(suffix):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(fixture_files(suffix, dir.path_join(d)))
	out.sort()
	return out


## What a read world holds besides its tiles (those are its maps' content hashes), in words, for two reads that must be the same world: what
## outlives "everyone left" (where a heretic or a creature stands is not here: a load may move one out of the light or off a wall; nor a
## field's timer that has not started, which is what a crop without one gets). `saint`: with the saint's record (a file from before it has none,
## and gets a sleeping one when it is written again).
static func summary(s: WorldSave.Saved, saint: bool = true) -> String:
	var lines: PackedStringArray = ["seed=%d ticks=%d deaths=%d prayers=%d clock=%d shop=%s/%d/%d" % [s.world_seed, s.ticks, s.deaths, s.prayers, s.clock,
		s.has_shop_clock, s.shop_clock, s.shop_restocks]]
	var ids: Array[int] = s.maps.keys()
	ids.sort()
	for m: int in ids:
		var d: WorldData = s.maps[m]
		lines.append("map %d: hash=%s serial=%d last=%s drops=%d chests=%d" % [m, d.content_hash(), d.drop_serial, s.last_altar.get(m, Rect2i()), d.drops.size(),
			d.held_chests().size()])
		var a: WorldSave.ArenaRecord = s.arenas.get(m, null)
		if a != null:
			var folk: PackedStringArray = []
			for h: WorldSave.HereticRecord in a.heretics:
				folk.append("%d:%s%s:%d%s" % [h.id, h.kind, "+" if h.elite else "", h.hp, record_marks(h)])
			lines.append("  arena rng=%d next=%d shrine=%d rest=%d heretics=%s" % [a.rng_state, a.next_id, a.shrine_hp, a.elite_rest, ",".join(folk)])  # the spawn timer starts over
		var farm: WorldSave.FarmRecord = s.farms.get(m, null)
		var forest: WorldSave.ForestRecord = s.forests.get(m, null)
		var plots: PackedStringArray = []
		if farm != null:
			for i: int in farm.plots:
				if farm.plots[i] != Vector2i.ZERO:
					plots.append("%d:%s" % [i, farm.plots[i]])
		lines.append("  farm=%s forest=%s/%s" % [",".join(plots), forest.hits if forest != null else {}, forest.regrow if forest != null else {}])
	var surface: WorldData = s.maps.get(Config.MAP_SURFACE, null)
	if surface != null and surface.progress != null:
		lines.append("progress %s day=%d/%d served=%s paid=%s" % [surface.progress.describe(), surface.progress.day, surface.progress.day_tier,
			surface.progress.served, surface.progress.paid])
		if not surface.progress.served_unknown.is_empty():
			lines.append("served, whom this game has not: %s" % [surface.progress.served_unknown])  # format-29: a kept name lost is another world
	if surface != null and surface.collection != null:
		var cells: PackedStringArray = []  # format-29: every count and chosen skill that is not 0
		for i: int in Collection.ROWS:
			if surface.collection.count_at(i) != 0:
				cells.append("row %d: %d" % [i, surface.collection.count_at(i)])
		for i: int in Collection.CLASSES:
			if surface.collection.chosen_at(i) != 0:
				cells.append("class %d: %d" % [i, surface.collection.chosen_at(i)])
		lines.append("collection %d rows, %d kills, cells [%s]" % [surface.collection.count(), surface.collection.kills, ", ".join(cells)])
	if s.herd != null:
		var kinds: PackedStringArray = []
		for c: WorldSave.CreatureRecord in s.herd.creatures:
			kinds.append("%d:%s:%d" % [c.id, c.kind, c.hp])
		lines.append("herd rng=%d clock=%d next=%d creatures=%s waiting=%s" % [s.herd.rng_state, s.herd.clock, s.herd.next_id, ",".join(kinds), s.herd.waiting])
	for row: Array in [["boss", s.boss], ["boss2", s.boss2 if saint else null], ["boss3", s.boss3]]:
		var b: WorldSave.BossRecord = row[1]
		if b != null:
			lines.append("%s rng=%d next=%d state=%d hits=%s fallen=%s" % [row[0], b.rng_state, b.next_id, b.state, b.hits, b.fallen])
	if s.procession != null:
		lines.append("procession shrine=%d priest=%d prayed=%d left=%d" % [s.procession.shrine, s.procession.priest, s.procession.prayed, s.procession.left])
	if s.spread != null:
		var sources: PackedStringArray = []
		for src: WorldSave.SpreadSourceRecord in s.spread.sources:
			sources.append("%d/%d@%s hp=%d rng=%d" % [src.kind, src.zone, src.cell, src.hp, src.rng_state])
		lines.append("spread clock=%d %s" % [s.spread.clock, " ".join(sources)])
	return "\n".join(lines)


## format-29: what heretic record `h`'s marks byte says, for summary ("" = nothing).
static func record_marks(h: WorldSave.HereticRecord) -> String:
	var out: String = ""
	out += " spent" if h.spent else ""
	out += " sank%d" % h.sinks if h.sinks != 0 else ""
	out += " bearer" if h.bearer else ""
	out += " torch" if h.torch else ""
	return out


## format-29: the marks bytes fill_foes_cells gives the surface's first heretics, in their order: the priest has raised one; a root sank
## twice; one sank once; a crystal's bearer; the torch; every bit with a meaning at once; nothing.
const FOES_MARKS: PackedByteArray = [0x01, 0x04, 0x02, 0x08, 0x10, 0x1D, 0x00]


## format-29: what the foes' sections of a version 7 file hold when there is nothing of them (no third boss, nothing paid, no procession).
static func foes_none() -> Dictionary[String, PackedByteArray]:
	var none: PackedByteArray = PackedByteArray([0])
	var no_map: PackedByteArray = PackedByteArray([255])
	return {"MAP3": no_map, "ARN3": none, "FRM3": none, "FOR3": none, "MAP4": no_map, "ARN4": none, "FRM4": none, "FOR4": none,
		"BOS3": PackedByteArray([0, 0]), "CALL": PackedByteArray([3, 0, 0, 0, 0, 0, 0]), "PROC": PackedByteArray([1, 255, 0, 0, 0, 0, 0, 0, 0, 0]),
		"DGEN": PackedByteArray([1, 0])}


## format-29: every foes' cell of rig `r` gets a value of its own (nothing in play sets most of them yet): the elites' rest of the surface
## 1234 and of the first dungeon the whole rest, FOES_MARKS on the surface's first heretics (as many as there are), the third boss killed
## and its fight's record, each boss's call paid for (the paladin and the miner; every class; the cleric), and a procession from the
## spread's second source (a spread of two is made when the rig has none), 2400 ticks prayed and 20 escorts gone, led by the surface's
## first heretic (nobody there: its priest has not left yet).
static func fill_foes_cells(r: Rig) -> void:
	var a: Arena = r.arenas[Config.MAP_SURFACE]
	a.elite_rest = 1234
	r.arenas[Config.MAP_DUNGEON].elite_rest = Config.HERETIC_ELITE_REST_TICKS
	for i: int in mini(a.heretics.size(), FOES_MARKS.size()):
		var h: HereticSim = a.heretics[i]
		h.spent = (FOES_MARKS[i] & WorldSave.HERETIC_SPENT) != 0
		h.sinks = (FOES_MARKS[i] >> WorldSave.HERETIC_SINKS_SHIFT) & WorldSave.HERETIC_SINKS_MASK
		h.bearer = (FOES_MARKS[i] & WorldSave.HERETIC_BEARER) != 0
		h.torch = (FOES_MARKS[i] & WorldSave.HERETIC_TORCH) != 0
	var p: WorldProgress = r.maps[Config.MAP_SURFACE].progress
	p.boss3_defeated = true
	p.paid = PackedInt32Array([0x09, 0x1F, 0x04])
	var third: WorldSave.BossRecord = WorldSave.BossRecord.new()
	third.rng_state = 0x0102030405060708
	third.next_id = 9
	third.state = WorldSave.BOSS_DEAD
	third.clock = 77
	third.state_ticks = 5
	third.hits = PackedInt32Array([3, 0])
	third.fallen = [true, false] as Array[bool]
	r.boss3 = third
	if r.spread == null:
		r.spread = WorldSave.SpreadRecord.new()
		for i: int in 2:
			var src: WorldSave.SpreadSourceRecord = WorldSave.SpreadSourceRecord.new()
			src.zone = 1 + i
			src.cell = Vector2i(5 + i, 5)
			src.hp = 10
			src.rng_state = 7 + i
			r.spread.sources.append(src)
	var walk: WorldSave.ProcessionRecord = WorldSave.ProcessionRecord.new()
	walk.shrine = 1
	walk.priest = a.heretics[0].id if not a.heretics.is_empty() else 0
	walk.prayed = WorldSave.PROCESSION_PRAYED_MAX
	walk.left = WorldSave.PROCESSION_LEFT_MAX
	r.procession = walk


## format-29: where each heretic's marks byte is in ARNn section `now` of this build, in their order (empty: none, or it cannot be walked).
static func arena_marks_at(now: PackedByteArray) -> PackedInt32Array:
	var out: PackedInt32Array = []
	var r: WorldSave.Reader = WorldSave.Reader.new(now)
	r.take(1 + 8 + 4 + 4 + 4)
	var n: int = r.u16()
	for i: int in n:
		r.take(4 + 16 + 16 + 1 + 1 + 4 * 7 + 1 + 4)
		r.text()
		r.u8()
		out.append(r.at)
		r.u8()
	r.u32()
	return out if r.done() else PackedInt32Array()


## World file `sections` with section `tag` holding `payload`, as a version 7 file.
static func with_section(sections: Dictionary[String, PackedByteArray], tag: String, payload: PackedByteArray) -> PackedByteArray:
	var copy: Dictionary[String, PackedByteArray] = sections.duplicate()
	copy[tag] = payload
	return rebuild(copy, WorldSave.TAGS)


## format-29, commit 6: the foes' cells of a version 7 file (WorldSave's class comment): the list of sections; what a world with nothing
## of them holds (`bytes`: the rich world's file); every cell with a value of its own written, read, applied and written again; the same
## world as a file of format 6; what is fitted with a note, and that this build never writes it; what refuses the file.
func _check_foes_cells(bytes: PackedByteArray) -> void:
	var full: int = Config.HERETIC_ELITE_REST_TICKS
	var nothing: Dictionary[String, PackedByteArray] = foes_none()
	check_eq(WorldSave.TAGS.size(), 36, "format 7 has 36 sections")
	check_eq(WorldSave.TAGS.slice(WorldSave.TAGS_V6.size() + 3), PackedStringArray(["MAP3", "ARN3", "FRM3", "FOR3", "MAP4", "ARN4", "FRM4", "FOR4",
		"BOS3", "CALL", "PROC", "DGEN"]), "after LIFE: two maps' places, the third boss, the calls, the procession, the dungeons' generator")
	check_eq([WorldSave.FORMAT_FOES, WorldSave.DUNGEON_GEN, WorldSave.NO_PROCESSION, WorldSave.PROCESSION_PRAYED_MAX, WorldSave.PROCESSION_LEFT_MAX,
		WorldSave.SINKS_MAX, WorldSave.NO_MAP], [7, 0, 255, 2400, 20, 2, 255], "their numbers")
	check(WorldSave.SPARE_MAPS == ([4] as Array[int]) and WorldSave.OPTIONAL_MAPS == ([Config.MAP_DUNGEON2, Config.MAP_DUNGEON3] as Array[int]) and Config.MAP_COUNT == 4
		and WorldSave.MAPS.size() == Config.MAP_COUNT, "the game's maps are four, the later dungeons may be missing: the file's fifth place is spare")
	check_eq([WorldSave.HERETIC_SPENT, WorldSave.HERETIC_SINKS_SHIFT, WorldSave.HERETIC_SINKS_MASK, WorldSave.HERETIC_BEARER, WorldSave.HERETIC_TORCH,
		WorldSave.HERETIC_MARKS], [0x01, 1, 0x03, 0x08, 0x10, 0x1F], "a heretic's marks byte: spent, the sinks' two bits, the bearer, the torch")
	var order: PackedStringArray = []
	var plain: Dictionary[String, PackedByteArray] = sections_of(bytes, order)
	check_eq(order, WorldSave.TAGS, "a file's sections come in TAGS' order")
	for tag: String in nothing:
		check_eq(plain.get(tag, PackedByteArray()), nothing[tag], "a world with nothing of it: %s" % tag)
	# Every cell with a value of its own.
	var r: Rig = Rig.fresh(SEED)
	var a: Arena = r.arenas[Config.MAP_SURFACE]
	a.kinds_on = true
	var kinds: Array[StringName] = [HereticSim.PRIEST, HereticSim.ROOT, HereticSim.ROOT, HereticSim.KNIFE, HereticSim.FLAGELLANT, HereticSim.CROSSBOW,
		HereticSim.KNIFE]
	for i: int in kinds.size():
		a.spawn_heretic(Arena.spawn_feet(Vector2i(10 + 2 * i, 10)), kinds[i], i < 3)
	fill_foes_cells(r)
	var pid: int = a.heretics[0].id
	var file: PackedByteArray = r.capture()
	var sections: Dictionary[String, PackedByteArray] = sections_of(file)
	check_eq(sections["BOS3"], PackedByteArray([1, 1, 8, 7, 6, 5, 4, 3, 2, 1, 9, 0, 0, 0, 2, 77, 0, 0, 0, 5, 0, 0, 0, 2, 3, 0, 1, 0, 0, 0]),
		"BOS3: killed, then its fight's record in BOS2's shape")
	check_eq(sections["CALL"], PackedByteArray([3, 0x09, 0, 0x1F, 0, 0x04, 0]), "CALL: three bosses' cells, the classes that paid for each")
	check_eq(sections["PROC"], PackedByteArray([1, 1, pid & 0xFF, pid >> 8, 0, 0, 0x60, 0x09, 20, 0]),
		"PROC: from the second shrine, its priest's id, 2400 ticks prayed, 20 escorts gone, a 0")
	check_eq(sections["DGEN"], PackedByteArray([1, 0]), "DGEN: the generator there is")
	var arn: PackedByteArray = sections["ARN0"]
	var deep: PackedByteArray = sections["ARN1"]
	var places: PackedInt32Array = arena_marks_at(arn)
	var written: PackedByteArray = []
	for at: int in places:
		written.append(arn[at])
	check_eq(written, FOES_MARKS, "ARN0: each heretic's marks byte, after its elite byte")
	check_eq(arn.slice(arn.size() - 4), PackedByteArray([0xD2, 0x04, 0, 0]), "ARN0 ends with the elites' rest: 1234")
	check_eq(deep.decode_u32(deep.size() - 4), full, "ARN1 with the whole rest")
	for tag: String in ["MAP3", "ARN3", "FRM3", "FOR3", "MAP4", "ARN4", "FRM4", "FOR4"]:
		check_eq(sections[tag], nothing[tag], "%s: a spare map's place holds nothing, whatever the world" % tag)
	var s: WorldSave.Saved = WorldSave.read(file)
	if not check(s.ok() and s.fitted.is_empty(), "a world with every foes' cell its own reads exactly: %s %s" % [s.error, " ".join(s.fitted)]):
		return
	var said: PackedStringArray = []
	for h: WorldSave.HereticRecord in s.arenas[Config.MAP_SURFACE].heretics:
		said.append(record_marks(h))
	check_eq(said, PackedStringArray([" spent", " sank2", " sank1", " bearer", " torch", " spent sank2 bearer torch", ""]), "each heretic's marks as read")
	check(s.arenas[Config.MAP_SURFACE].elite_rest == 1234 and s.arenas[Config.MAP_DUNGEON].elite_rest == full, "each map's elites' rest")
	var sp: WorldProgress = s.maps[Config.MAP_SURFACE].progress
	check(sp != null and sp.boss3_defeated and not sp.boss2_defeated and not sp.boss_defeated and sp.paid == PackedInt32Array([0x09, 0x1F, 0x04]),
		"the third boss killed (no other), who paid for each call")
	check(s.boss3 != null and s.boss3.rng_state == 0x0102030405060708 and s.boss3.next_id == 9 and s.boss3.state == WorldSave.BOSS_DEAD and s.boss3.clock == 77
		and s.boss3.state_ticks == 5 and s.boss3.hits == PackedInt32Array([3, 0]) and s.boss3.fallen == ([true, false] as Array[bool]) and s.boss2 == null
		and s.boss != null and s.boss.state == WorldSave.BOSS_ASLEEP, "the third boss's record, beside the leader's asleep and no saint's")
	check(s.procession != null and s.procession.shrine == 1 and s.procession.priest == pid and s.procession.prayed == 2400 and s.procession.left == 20,
		"the procession")
	check(summary(s).contains("rest=1234") and summary(s).contains("spent sank2 bearer torch") and summary(s).contains("boss3_defeated=true")
		and summary(s).contains("paid=[9, 31, 4]") and summary(s).contains("boss3 rng=") and summary(s).contains("procession shrine=1"),
		"(summary tells them all)")
	# Applied to a played world's arenas and written again: the same cells. A bare arena's knives take no marks.
	var on: Rig = Rig.loaded(s, true, true)
	var live: Arena = on.arenas[Config.MAP_SURFACE]
	var applied: PackedByteArray = []
	for h: HereticSim in live.heretics:
		applied.append(WorldSave.heretic_marks(h))
	check(applied == FOES_MARKS and live.elite_rest == 1234 and on.arenas[Config.MAP_DUNGEON].elite_rest == full,
		"applied: the heretics' marks and each map's rest (%s, %d)" % [applied, live.elite_rest])
	var again: PackedByteArray = on.capture()
	var same: Dictionary[String, PackedByteArray] = sections_of(again)
	for tag: String in nothing:
		check_eq(same[tag], sections[tag], "written again: %s as it was" % tag)
	var re: WorldSave.Saved = WorldSave.read(again)
	check(re.ok() and re.fitted.is_empty() and summary(re) == summary(s), "written again it is the same world")
	var bare: Rig = Rig.loaded(s)
	var plain_knives: bool = not bare.arenas[Config.MAP_SURFACE].heretics.is_empty() and bare.arenas[Config.MAP_SURFACE].elite_rest == 1234
	for h: HereticSim in bare.arenas[Config.MAP_SURFACE].heretics:
		plain_knives = plain_knives and WorldSave.heretic_marks(h) == 0
	check(plain_knives, "kinds off (a bare arena): knives without marks, the rest as the file's")
	# The same world as a file of format 6: no marks, no rest written (every map starts with the whole rest), none of the sections.
	var old: Dictionary[String, PackedByteArray] = as_old(sections, 6)
	if check(not old.is_empty() and old["ARN0"].size() == arn.size() - FOES_MARKS.size() - 4 and old["ARN1"].size() == deep.size() - arena_marks_at(deep).size() - 4
			and PackedStringArray(old.keys()) == WorldSave.TAGS_V6, "as_old: format 6's ARNn has neither, and its file none of the sections"):
		var was: WorldSave.Saved = WorldSave.read(rebuild(old, WorldSave.TAGS_V6, 6))
		if check(was.ok() and was.fitted.is_empty(), "the world as a format 6 file reads exactly: %s %s" % [was.error, " ".join(was.fitted)]):
			var unmarked: bool = was.arenas[Config.MAP_SURFACE].heretics.size() == FOES_MARKS.size()
			for h: WorldSave.HereticRecord in was.arenas[Config.MAP_SURFACE].heretics:
				unmarked = unmarked and record_marks(h).is_empty()
			check(unmarked, "format 6: its heretics have no marks")
			check(was.arenas[Config.MAP_SURFACE].elite_rest == full and was.arenas[Config.MAP_DUNGEON].elite_rest == full,
				"format 6: every map starts with the whole rest (%d)" % was.arenas[Config.MAP_SURFACE].elite_rest)
			var wp: WorldProgress = was.maps[Config.MAP_SURFACE].progress
			check((wp == null or (not wp.boss3_defeated and wp.paid == PackedInt32Array([0, 0, 0]))) and was.boss3 == null and was.procession == null,
				"format 6: no third boss, nothing paid, no procession")
			var up: Dictionary[String, PackedByteArray] = sections_of(Rig.loaded(was, true, true).capture())
			var neutral: bool = up["ARN0"].decode_u32(up["ARN0"].size() - 4) == full and up["ARN1"].decode_u32(up["ARN1"].size() - 4) == full
			for tag: String in nothing:
				neutral = neutral and up[tag] == nothing[tag]
			for at: int in arena_marks_at(up["ARN0"]):
				neutral = neutral and up["ARN0"][at] == 0
			check(neutral, "written again as 7: the whole rest, no marks, every new section neutral")
	# What is fitted, with its note: [label, tag, payload, the note].
	var over_rest: PackedByteArray = arn.duplicate()
	over_rest.encode_u32(arn.size() - 4, full + 1)
	var sank3: PackedByteArray = arn.duplicate()
	sank3[places[1]] = 0x06
	var all_id: int = a.heretics[5].id
	var fits: Array[Array] = [
		["the elites' rest past its most", "ARN0", over_rest, "arena 0: the elites' rest %d cut to %d" % [full + 1, full]],
		["a root that sank three times", "ARN0", sank3, "arena 0: heretic %d sank 3 times, cut to 2" % a.heretics[1].id],
		["a class that is none paying", "CALL", PackedByteArray([3, 0x29, 0, 0x1F, 0, 0x04, 0]), "call 0: paid by classes this game has not (bits 32): left out"],
		["every bit of a call's cell", "CALL", PackedByteArray([3, 0x09, 0, 0xFF, 0xFF, 0x04, 0]), "call 1: paid by classes this game has not (bits 65504): left out"],
		["a shrine the spread has not", "PROC", PackedByteArray([1, 2, pid & 0xFF, pid >> 8, 0, 0, 0x60, 0x09, 20, 0]), "procession: shrine 2 of 2: none tonight"],
		["shrine 254", "PROC", PackedByteArray([1, 254, 0, 0, 0, 0, 0, 0, 0, 0]), "procession: shrine 254 of 2: none tonight"],
		["a priest that is no heretic", "PROC", PackedByteArray([1, 1, 0x0F, 0x27, 0, 0, 0x60, 0x09, 20, 0]),
			"procession: its priest, heretic 9999, is not on the surface: none tonight"],
		["more ticks prayed than the most", "PROC", PackedByteArray([1, 1, pid & 0xFF, pid >> 8, 0, 0, 0x61, 0x09, 20, 0]), "procession: 2401 ticks prayed cut to 2400"],
		["more escorts gone than the most", "PROC", PackedByteArray([1, 1, pid & 0xFF, pid >> 8, 0, 0, 0x60, 0x09, 21, 0]), "procession: 21 escorts gone cut to 20"],
		["no procession, yet numbers", "PROC", PackedByteArray([1, 255, pid & 0xFF, pid >> 8, 0, 0, 1, 0, 2, 0]),
			"procession: none tonight, yet priest %d, 1 ticks prayed, 2 escorts gone: left out" % pid],
		# review 6: each of the three alone is enough for the note
		["no procession, yet a priest", "PROC", PackedByteArray([1, 255, pid & 0xFF, pid >> 8, 0, 0, 0, 0, 0, 0]),
			"procession: none tonight, yet priest %d, 0 ticks prayed, 0 escorts gone: left out" % pid],
		["no procession, yet ticks prayed", "PROC", PackedByteArray([1, 255, 0, 0, 0, 0, 1, 0, 0, 0]),
			"procession: none tonight, yet priest 0, 1 ticks prayed, 0 escorts gone: left out"],
		["no procession, yet escorts gone", "PROC", PackedByteArray([1, 255, 0, 0, 0, 0, 0, 0, 1, 0]),
			"procession: none tonight, yet priest 0, 0 ticks prayed, 1 escorts gone: left out"]]
	for bit: int in [0x20, 0x40, 0x80, 0xE0]:
		var spare: PackedByteArray = arn.duplicate()
		spare[places[5]] |= bit
		fits.append(["a mark without a meaning (%d)" % bit, "ARN0", spare, "arena 0: heretic %d's marks without a meaning (%d) cleared" % [all_id, bit]])
	for row: Array in fits:
		var label: String = row[0]
		var tag: String = row[1]
		var payload: PackedByteArray = row[2]
		var note: String = row[3]
		var fit: WorldSave.Saved = WorldSave.read(with_section(sections, tag, payload))
		if not check(fit.ok() and fit.fitted == PackedStringArray([note]), "%s is fitted with its note: %s %s" % [label, fit.error, "; ".join(fit.fitted)]):
			continue
		var want: String = summary(s)
		if note.contains("the elites' rest"):
			want = want.replace("rest=1234", "rest=%d" % full)
		if tag == "PROC" and not note.contains("cut to"):
			check(fit.procession == null, "%s: no procession" % label)
			want = want.replace("\nprocession shrine=1 priest=%d prayed=2400 left=20" % pid, "")
		check_eq(summary(fit), want, "%s: fitted, it is the world with the value at its most" % label)
		var refit: WorldSave.Saved = WorldSave.read(Rig.loaded(fit, true, true).capture())
		check(refit.ok() and refit.fitted.is_empty() and summary(refit) == summary(fit), "%s: written again it needs no fitting" % label)
	# A priest that has not left yet (0) is nobody to look for.
	var waiting: WorldSave.Saved = WorldSave.read(with_section(sections, "PROC", PackedByteArray([1, 0, 0, 0, 0, 0, 7, 0, 0, 0])))
	check(waiting.ok() and waiting.fitted.is_empty() and waiting.procession != null and waiting.procession.shrine == 0 and waiting.procession.priest == 0
		and waiting.procession.prayed == 7, "a procession whose priest has not left reads as it is")
	# review 5 (foes): the escorts leave before the priest does, so "no priest yet (0), three escorts gone" is a record like any other:
	# nobody is looked for, nothing is fitted, and it is written back as it is.
	var escorts_proc: PackedByteArray = PackedByteArray([1, 0, 0, 0, 0, 0, 7, 0, 3, 0])
	var escorts: WorldSave.Saved = WorldSave.read(with_section(sections, "PROC", escorts_proc))
	check(escorts.ok() and escorts.fitted.is_empty() and escorts.procession != null and escorts.procession.shrine == 0 and escorts.procession.priest == 0
		and escorts.procession.prayed == 7 and escorts.procession.left == 3,
		"a procession whose escorts have left before its priest (priest 0, 3 gone) reads as it is: %s %s" % [escorts.error, "; ".join(escorts.fitted)])
	if escorts.ok():
		check_eq(sections_of(Rig.loaded(escorts, true, true).capture())["PROC"], escorts_proc, "and is written again as it is")
	# review 5 (foes): the shrine's cell is a place among the spread's sources and no more. A procession goes on when its shrine is broken
	# after it left (HP 0), so neither the writer nor the reader makes "none tonight" of it; the same for the place of the entrance.
	var its: WorldSave.SpreadSourceRecord = r.spread.sources[r.procession.shrine]
	var its_hp: int = its.hp
	var its_kind: int = its.kind
	var shrine_kind: int = CorruptionSpread.KIND_NAMES.find("shrine")
	check(its_hp > 0 and shrine_kind > 0 and CorruptionSpread.KIND_NAMES.find("entrance") == 0, "setup: the procession's source stands, and the kinds' numbers")
	for row: Array in [[0, shrine_kind, "a broken shrine (HP 0)"], [its_hp, shrine_kind, "a standing shrine"], [0, 0, "the entrance (it has no HP)"]]:
		var row_hp: int = row[0]
		var row_kind: int = row[1]
		var whose: String = row[2]
		its.hp = row_hp
		its.kind = row_kind
		var from_file: PackedByteArray = r.capture()
		var from: WorldSave.Saved = WorldSave.read(from_file)
		check_eq(sections_of(from_file)["PROC"], sections["PROC"], "a procession from the place of %s is written as it is" % whose)
		check(from.ok() and from.fitted.is_empty() and from.procession != null and from.procession.shrine == r.procession.shrine
			and from.procession.priest == pid and from.spread.sources[r.procession.shrine].hp == row_hp and from.spread.sources[r.procession.shrine].kind == row_kind,
			"and read as it is, nothing fitted: the procession from the place of %s goes on (%s %s)" % [whose, from.error, "; ".join(from.fitted)])
	its.hp = its_hp
	its.kind = its_kind
	check_eq(sections_of(r.capture())["SPRD"], sections["SPRD"], "(the rig's spread as it was)")
	# This build never writes what its reader would fit: the cells are cut where they are written.
	a.elite_rest = full + 500
	a.heretics[1].sinks = 5
	r.maps[Config.MAP_SURFACE].progress.paid[0] = 0x29
	r.procession.prayed = 5000
	r.procession.left = 200
	var tight: Dictionary[String, PackedByteArray] = sections_of(r.capture())
	check(tight["ARN0"].decode_u32(tight["ARN0"].size() - 4) == full and tight["ARN0"][places[1]] == 0x04 and tight["CALL"] == sections["CALL"]
		and tight["PROC"] == sections["PROC"], "past their most in the game, the rest, the sinks, the paying classes and the procession are written at their most")
	var tight_read: WorldSave.Saved = WorldSave.read(r.capture())
	check(tight_read.ok() and tight_read.fitted.is_empty(), "and that file needs no fitting: %s %s" % [tight_read.error, "; ".join(tight_read.fitted)])
	a.heretics.remove_at(0)  # the priest is gone
	check_eq(sections_of(r.capture())["PROC"], nothing["PROC"], "a procession whose priest is not on the surface any more is written as none")
	r.procession.priest = 0
	check_eq(sections_of(r.capture())["PROC"], PackedByteArray([1, 1, 0, 0, 0, 0, 0x60, 0x09, 20, 0]), "one whose priest has not left is written")
	r.spread.sources.remove_at(1)
	check_eq(sections_of(r.capture())["PROC"], nothing["PROC"], "one from a shrine the spread has not any more is written as none")
	r.spread = null
	r.procession.shrine = 0
	check_eq(sections_of(r.capture())["PROC"], nothing["PROC"], "and without a spread there is none")
	var gone: WorldSave.Saved = WorldSave.read(r.capture())
	check(gone.ok() and gone.fitted.is_empty() and gone.procession == null, "each of those files reads exactly")
	# The most heretics a file keeps (MAX_ACTORS): a priest past them is not written, so its procession is not either.
	var crowd: Rig = Rig.fresh(SEED)
	var ca: Arena = crowd.arenas[Config.MAP_SURFACE]
	ca.kinds_on = true
	for i: int in WorldSave.MAX_ACTORS + 1:
		ca.spawn_heretic(Arena.spawn_feet(Vector2i(10 + i % 40, 10 + (i / 40) % 40)), HereticSim.KNIFE, false)
	fill_foes_cells(crowd)
	if check(ca.heretics.size() == WorldSave.MAX_ACTORS + 1, "setup: one heretic more than a file keeps (%d)" % ca.heretics.size()):
		crowd.procession.priest = ca.heretics[WorldSave.MAX_ACTORS].id
		var crowded: PackedByteArray = crowd.capture()
		var crowd_read: WorldSave.Saved = WorldSave.read(crowded)
		check(sections_of(crowded)["PROC"] == nothing["PROC"] and crowd_read.ok() and crowd_read.fitted.is_empty()
			and crowd_read.arenas[Config.MAP_SURFACE].heretics.size() == WorldSave.MAX_ACTORS,
			"a procession led by the heretic the file leaves out is written as none, and the file needs no fitting: %s %s" % [crowd_read.error,
			"; ".join(crowd_read.fitted)])
		crowd.procession.priest = ca.heretics[WorldSave.MAX_ACTORS - 1].id
		check(sections_of(crowd.capture())["PROC"] != nothing["PROC"], "one led by the last heretic written is written")
	# What refuses the file: [label, tag, payload, what the refusal says].
	var refused: Array[Array] = [
		["a map in the fifth place", "MAP4", sections["MAP1"], "this game has no map 4 (MAP4 holds one)"],
		["the first dungeon in the third's place", "MAP3", sections["MAP1"], "map 3's section is not one"],
		["MAP3 one byte that is not 'none'", "MAP3", PackedByteArray([0]), "map 3's section is not one"],
		["MAP4 with a byte after 'none'", "MAP4", PackedByteArray([255, 0]), "this game has no map 4"],
		["MAP4 empty", "MAP4", PackedByteArray(), "this game has no map 4"],
		["MAP4 naming itself", "MAP4", PackedByteArray([4]), "this game has no map 4"],
		["an arena in the fifth place", "ARN4", sections["ARN1"], "this game has no map 4 (ARN4 holds something)"],
		["ARN4 with a byte after its 0", "ARN4", PackedByteArray([0, 0]), "this game has no map 4 (ARN4 holds something)"],
		["ARN4 empty", "ARN4", PackedByteArray(), "this game has no map 4 (ARN4 holds something)"],
		["a farm in the fifth place", "FRM4", PackedByteArray([1, 0, 0, 0, 0]), "this game has no map 4 (FRM4 holds something)"],
		["a forest in the fifth place", "FOR4", PackedByteArray([1, 0, 0, 0, 0, 0, 0, 0, 0]), "this game has no map 4 (FOR4 holds something)"],
		["BOS3 empty", "BOS3", PackedByteArray(), "BOS3 is not one"],
		["BOS3 killed twice over", "BOS3", PackedByteArray([2, 0]), "BOS3 is not one"],
		["BOS3 without its record's byte", "BOS3", PackedByteArray([1]), "BOS3 is not one"],
		["BOS3 with a byte after no record", "BOS3", PackedByteArray([0, 0, 0]), "BOS3 is not one"],
		["BOS3's record cut short", "BOS3", sections["BOS3"].slice(0, sections["BOS3"].size() - 1), "BOS3"],
		["BOS3's record in a state that is none", "BOS3", PackedByteArray([1, 1, 8, 7, 6, 5, 4, 3, 2, 1, 9, 0, 0, 0, 3, 77, 0, 0, 0, 5, 0, 0, 0, 0]),
			"BOS3's numbers are out of range"],
		["CALL with two bosses' cells", "CALL", PackedByteArray([2, 0, 0, 0, 0]), "CALL has 2 bosses' cells, this game's has 3"],
		["CALL with four", "CALL", PackedByteArray([4, 0, 0, 0, 0, 0, 0, 0, 0]), "CALL has 4 bosses' cells, this game's has 3"],
		["CALL with none", "CALL", PackedByteArray([0]), "CALL has 0 bosses' cells, this game's has 3"],
		["CALL cut short", "CALL", PackedByteArray([3, 0, 0, 0, 0, 0]), "CALL is not one"],
		["CALL with a byte after it", "CALL", PackedByteArray([3, 0, 0, 0, 0, 0, 0, 0]), "CALL is not one"],
		["CALL empty", "CALL", PackedByteArray(), "CALL is not one"],
		["PROC beginning with 0", "PROC", PackedByteArray([0, 255, 0, 0, 0, 0, 0, 0, 0, 0]), "PROC is not one"],
		["PROC beginning with 2", "PROC", PackedByteArray([2, 255, 0, 0, 0, 0, 0, 0, 0, 0]), "PROC is not one"],
		["PROC's last byte not 0", "PROC", PackedByteArray([1, 255, 0, 0, 0, 0, 0, 0, 0, 1]), "PROC is not one"],
		["PROC cut short", "PROC", PackedByteArray([1, 255, 0, 0, 0, 0, 0, 0, 0]), "PROC is not one"],
		["PROC with a byte after it", "PROC", PackedByteArray([1, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0]), "PROC is not one"],
		["PROC empty", "PROC", PackedByteArray(), "PROC is not one"],
		["a dungeon generator this game has not", "DGEN", PackedByteArray([1, 1]), "dungeon generator 1, this game has 0"],
		["dungeon generator 255", "DGEN", PackedByteArray([1, 255]), "dungeon generator 255, this game has 0"],
		["DGEN beginning with 0", "DGEN", PackedByteArray([0, 0]), "DGEN is not one"],
		["DGEN beginning with 2", "DGEN", PackedByteArray([2, 0]), "DGEN is not one"],
		["DGEN cut short", "DGEN", PackedByteArray([1]), "DGEN is not one"],
		["DGEN with a byte after it", "DGEN", PackedByteArray([1, 0, 0]), "DGEN is not one"],
		["DGEN empty", "DGEN", PackedByteArray(), "DGEN is not one"],
		["ARN0 without its rest", "ARN0", arn.slice(0, arn.size() - 4), "arena 0 is not one"],
		["ARN0 with its rest cut", "ARN0", arn.slice(0, arn.size() - 1), "arena 0 is not one"],
		["ARN0 with a byte after its rest", "ARN0", arn + PackedByteArray([0]), "arena 0 is not one"],
		["ARN0 in format 6's shape (no marks, no rest)", "ARN0", old.get("ARN0", PackedByteArray()), "arena 0"]]
	for row: Array in refused:
		var label: String = row[0]
		var tag: String = row[1]
		var payload: PackedByteArray = row[2]
		var why: String = row[3]
		var no: WorldSave.Saved = WorldSave.read(with_section(sections, tag, payload))
		check(not no.ok() and no.error.contains(why) and no.maps.is_empty(), "%s is refused (%s): %s" % [label, why, no.error if not no.ok() else "read"])
	check(WorldSave.read(with_section(sections, "BOS3", PackedByteArray([1, 0]))).ok(), "(BOS3 killed with no record is one)")
	# The sections' count: a version 7 file of this branch from before these sections (24), one short, one too many.
	var early: WorldSave.Saved = WorldSave.read(rebuild(sections, WorldSave.TAGS.slice(0, 24)))
	check(not early.ok() and early.error == "24 sections (flags 0), version 7 has 36", "a version 7 file of 24 sections is refused by their count: %s" % early.error)
	var short: WorldSave.Saved = WorldSave.read(rebuild(sections, WorldSave.TAGS.slice(0, 35)))
	check(not short.ok() and short.error.contains("35 sections"), "one without its DGEN too: %s" % short.error)
	var long_order: PackedStringArray = WorldSave.TAGS.duplicate()
	long_order.append("MAP5")
	var long: WorldSave.Saved = WorldSave.read(rebuild(sections, long_order))
	check(not long.ok() and long.error.contains("37 sections"), "and one with a section more: %s" % long.error)
	var swapped: PackedStringArray = WorldSave.TAGS.duplicate()
	swapped[35] = "MAP5"
	var unknown: WorldSave.Saved = WorldSave.read(rebuild(sections, swapped))
	check(not unknown.ok() and unknown.error.contains("unknown or repeated section 'MAP5'"), "a sixth map's section in DGEN's place is unknown: %s" % unknown.error)


## Every stack of `slots` that carries an inscription or tempered uses, as "slot: stack".
static func marked_in(slots: Array[ItemStack]) -> PackedStringArray:
	var out: PackedStringArray = []
	for i: int in slots.size():
		if slots[i] != null and slots[i].marked():
			out.append("%d: %s" % [i, slots[i]])
	return out


## format-29 (docs/design/format.md "시험", the old files): every committed world file, of every format this build reads, opens with no fit
## note (the river village's two aside: RIVER_NOTE), each of its maps lifted to this build's shape decodes strictly to the content hash its file
## names, and written again by this build (through the sims of all its maps) it is a file of FORMAT_VERSION that reads with nothing fitted as the
## same world, and saves a second time byte for byte. A file from before the wider cells (up to FORMAT_OLD_MAPS) has none of them set. One of
## FORMAT_VERSION written again with nothing stepped is the file itself (the corpus maker opened it once before it kept it: a load starts a
## map's spawn timer over), and between them those files have every cell set that a game can set (WIDER_SET: all but the places of two more
## maps and the dungeons' generator, for which this build has one value).
func _check_every_world_fixture() -> void:
	var files: PackedStringArray = fixture_files(".evw")
	var formats: Dictionary[int, int] = {}
	var with_collection: int = 0
	var set_somewhere: PackedStringArray = []
	for path: String in files:
		var what: String = path.trim_prefix(FIXTURES + "/")
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		var version: int = bytes.decode_u16(4)
		var old: bool = version <= WorldSave.FORMAT_OLD_MAPS
		formats[version] = formats.get(version, 0) + 1
		var s: WorldSave.Saved = WorldSave.read(bytes)
		if not check(s.ok(), "%s (format %d) reads: %s" % [what, version, s.error]):
			continue
		var order: PackedStringArray = []
		var sections: Dictionary[String, PackedByteArray] = sections_of(bytes, order)
		var had: Array[StringName] = map_parts(sections["MAP0"])["offers"]
		var new_goods: bool = had.size() != Shop.offers().size()  # since the file was written; new items likewise
		var new_items: bool = sections["ITEM"].decode_u16(0) != ItemDB.count()
		var listed: PackedStringArray = [goods_note(had.size())] if new_goods else []
		if what.begins_with("r112_river_"):
			listed.append(RIVER_NOTE)
		check_eq(s.fitted, listed, "%s: no fit note but its own" % what)
		var surface_now: PackedByteArray = PackedByteArray()  # the surface's bytes with his new goods
		var as_now: Dictionary[String, PackedByteArray] = sections.duplicate()  # review: its maps in this build's shape, under its own number
		for m: int in WorldSave.MAPS:
			var payload: PackedByteArray = sections.get("MAP%d" % m, PackedByteArray())
			if payload.size() <= 1:
				check(not s.maps.has(m) and WorldSave.OPTIONAL_MAPS.has(m), "%s: map %d is not in the file, nor in what it reads as" % [what, m])
				continue
			var parts: Dictionary = map_parts(payload)
			var raw: PackedByteArray = parts["raw"]
			var hash: PackedByteArray = parts["hash"]
			var slots: int = parts["chest_slots"]
			var lifted: PackedByteArray = WorldSave.lift_raw(raw, slots, version)
			var goods: Array[StringName] = parts["offers"]
			var notes: PackedStringArray = []
			var fitted: PackedByteArray = WorldSave.fit_raw(lifted, slots, goods, notes)  # ● R116: his crystals, and nothing else
			var d: WorldData = WorldSnapshot.decode_raw(fitted)
			var more: bool = m == Config.MAP_SURFACE and new_goods
			if not check(d != null and notes.size() == int(more) and (more or fitted == lifted),
					"%s: map %d lifted to this build's shape decodes, nothing fitted but the merchant's new goods (%s)" % [what, m, " ".join(notes)]):
				continue
			if m == Config.MAP_SURFACE:
				surface_now = fitted
			parts["raw"] = lifted
			as_now["MAP%d" % m] = map_payload(parts)
			check_eq(hash_as_saved(d, had.size()), hash.hex_encode(), "%s: map %d's content hash is the one its file names" % [what, m])
			var counted: bool = d.collection != null and d.collection.counts() != Collection.new().counts()
			var chose: bool = d.collection != null and d.collection.chosen() != Collection.new().chosen()
			if old:
				var wider: int = WorldSnapshot.COLLECTION_BYTES - WorldSnapshot.COLLECTION_BYTES_V6 if d.collection != null else 0
				check_eq(lifted.size(), raw.size() + (EditLog.STACK_BYTES - EditLog.STACK_BYTES_V6) * slots * d.held_chests().size() + wider,
					"%s: map %d: the lift added two bytes a chest slot, the collection's new cells where the map has one, and nothing else" % [what, m])
				check(d.chests_marks().is_empty(), "%s: map %d: no chest slot has an inscription or tempered uses" % [what, m])
				check(not counted and not chose, "%s: map %d: no row of the collection has a count, no class a chosen skill" % [what, m])
			else:
				check_eq(lifted, raw, "%s: map %d: nothing to lift" % [what, m])
				for row: Array in [["a chest", not d.chests_marks().is_empty()], ["a count", counted], ["a chosen skill", chose]]:
					if row[1]:
						set_somewhere.append(str(row[0]))
			with_collection += 1 if d.collection != null else 0
			if not s.maps.has(m):
				check(false, "%s: map %d is in the file, not in what it reads as" % [what, m])
			elif m != Config.MAP_SURFACE or not listed.has(RIVER_NOTE):
				check(s.hashes[m] == s.maps[m].content_hash() and hash_as_saved(s.maps[m], had.size()) == hash.hex_encode(), "%s: map %d reads to that hash" % [what, m])
		# review: the same file with its maps already lifted, still under its old number, is no file (the lift walks them the old way and
		# answers with no bytes or with what is no map; never with the bytes as they are).
		if old:
			var twice: WorldSave.Saved = WorldSave.read(rebuild(as_now, order, version))
			check(not twice.ok() and twice.maps.is_empty() and twice.error.ends_with(" does not decode"),
				"%s: its maps in this build's shape under the number %d are refused whole (%s %s)" % [what, version, twice.error, " ".join(twice.fitted)])
		# Written again by this build, through the sims of every map it has.
		var r: Rig = Rig.loaded(s, true, true)
		var saint: bool = s.boss2 != null or not s.maps.has(Config.MAP_DUNGEON2)
		var before: String = summary(s, saint)
		var first: PackedByteArray = r.capture()
		var s2: WorldSave.Saved = WorldSave.read(first)
		if not check(first.decode_u16(4) == WorldSave.FORMAT_VERSION and s2.ok() and s2.fitted.is_empty(),
				"%s: saved by this build it is format %d and reads with nothing fitted: %s %s" % [what, WorldSave.FORMAT_VERSION, s2.error, " ".join(s2.fitted)]):
			continue
		check_eq(summary(s2, saint), before, "%s: opened again it is the same world" % what)
		# format-29: written as 7, the sections of a file from before the wider cells hold nothing in them; a file of this format is what it was.
		var cells: PackedStringArray = wider_set(sections_of(first))
		if old:
			check(cells.is_empty() and s.boss3 == null and s.procession == null, "%s: written as 7 no wider cell is set (%s)" % [what, ", ".join(cells)])
		else:
			set_somewhere.append_array(cells)
			if version == WorldSave.FORMAT_VERSION:
				var surface_written: PackedByteArray = map_parts(sections_of(first)["MAP0"])["raw"]
				var grown: PackedStringArray = (["ITEM"] if new_items else []) + (["MAP0"] if new_goods else [])
				check(differing(first, bytes) == grown and surface_written == surface_now,
					"%s: opened and written with nothing stepped it is the file it was, but for the merchant's new goods and the items' names (%s)" % [what, ", ".join(differing(first, bytes))])
				var names_was: PackedByteArray = sections["ITEM"].slice(2)
				var names_now: PackedByteArray = sections_of(first)["ITEM"].slice(2)
				check(names_now.slice(0, names_was.size()) == names_was and (names_now.size() > names_was.size()) == new_items, "%s: the items' names as they were, the new ones after them" % what)
		if not saint:
			check(s2.boss2 != null and s2.boss2.state == WorldSave.BOSS_ASLEEP and Array(s2.boss2.hits).all(func(hits: int) -> bool: return hits == 0)
				and not s2.boss2.fallen.has(true) and not WorldProgress.boss2_dead(s2.maps[Config.MAP_SURFACE]),
				"%s: a file from before the saint's section: written again the saint sleeps, its pillars whole, not defeated" % what)
		var second: PackedByteArray = Rig.loaded(s2, true, true).capture()
		check_eq(differing(second, first), PackedStringArray(), "%s: saved a second time the file is the same byte for byte" % what)
	for v: int in range(WorldSave.FORMAT_VERSION_MIN, WorldSave.FORMAT_VERSION + 1):
		check(formats.has(v), "a committed world file of format %d" % v)
	var never: PackedStringArray = []
	for cell: String in WIDER_SET:
		if not set_somewhere.has(cell):
			never.append(cell)
	check(never.is_empty(), "every wider cell a game can set is set in a committed file: not %s" % ", ".join(never))
	check_eq(with_collection, files.size(), "every committed world's surface has a collection, and only its surface (its six bytes were lifted)")
	note("format-29: %d world files of formats %s open, save as %d and save again the same" % [files.size(), formats.keys(), WorldSave.FORMAT_VERSION])


## format-29: the wider cells _check_every_world_fixture wants set in some committed file: the chests' and the collection's, and wider_set's.
const WIDER_SET: PackedStringArray = ["a chest", "a count", "a chosen skill", "FOLK", "SOLD", "TALE", "LIFE", "BOS3", "CALL", "PROC", "rest 0",
	"rest 1", "rest 2", "mark 0x01", "mark 0x02", "mark 0x04", "mark 0x08", "mark 0x10"]


## format-29: which of the cells outside the maps' bytes that version 7 brought are set in `now`, the sections of a file of this build: a
## section that does not hold its nothing, "FOLK" (somebody this build does not know was served), "rest n" (map n's elites' rest is not
## the whole one), "mark 0x.." (a bit of some heretic's marks; the root that sank twice is 0x04).
static func wider_set(now: Dictionary[String, PackedByteArray]) -> PackedStringArray:
	var out: PackedStringArray = []
	var none: Dictionary[String, PackedByteArray] = foes_none()
	none["SOLD"] = PackedByteArray([1, 0])
	none["TALE"] = PackedByteArray([1, 0])
	none["LIFE"] = PackedByteArray([1, 0, 0, 0])
	for tag: String in none:
		if now.get(tag, PackedByteArray()) != none[tag]:
			out.append(tag)
	if lower_folk(now["FOLK"]) != now["FOLK"]:
		out.append("FOLK")
	for m: int in Config.MAP_COUNT:
		var arn: PackedByteArray = now["ARN%d" % m]
		if arn.size() <= 1:
			continue  # no such map in this world
		if arn.decode_u32(arn.size() - 4) != Config.HERETIC_ELITE_REST_TICKS:
			out.append("rest %d" % m)
		for at: int in arena_marks_at(arn):
			for bit: int in 8:
				if (arn[at] & (1 << bit)) != 0 and not out.has("mark 0x%02x" % (1 << bit)):
					out.append("mark 0x%02x" % (1 << bit))
	return out


## format-29: every committed character file reads with no fit note, is written as CharacterSave.VERSION, reads back the same character, and
## written a second time is the same text (its "saved" line aside). One of version 1 has no new cell set; one of version 2 is the same text
## the first time already, and has them all set but the parts beside the top: a build before the hats had no item worn on one, one after them
## has a hat on.
func _check_every_character_fixture() -> void:
	var files: PackedStringArray = fixture_files("_character.json")
	var newest: int = 0
	var hats: PackedStringArray = []
	for path: String in files:
		var what: String = path.trim_prefix(FIXTURES + "/")
		var text: String = FileAccess.get_file_as_string(path)
		var json: Dictionary = JSON.parse_string(text)
		var version: float = json.get("version", 0.0)
		var old: bool = roundi(version) == 1
		var c: CharacterSave.Result = CharacterSave.read(text.to_utf8_buffer())
		if not check(c.ok() and c.fitted.is_empty(), "%s reads exactly: %s %s" % [what, c.error, " ".join(c.fitted)]):
			continue
		var sheet: CharacterSave.Sheet = c.character
		var first: PackedByteArray = CharacterSave.encode(sheet)
		var written: Dictionary = JSON.parse_string(first.get_string_from_ascii())
		var written_version: float = written.get("version", 0.0)
		check_eq(roundi(written_version), CharacterSave.VERSION, "%s: written by this build it is version %d" % [what, CharacterSave.VERSION])
		if old:
			check(marked_in(sheet.stacks).is_empty() and (sheet.armor == null or not sheet.armor.marked()), "%s: no stack has a rune, a second element or tempered uses" % what)
			check(not first.get_string_from_ascii().contains(CharacterSave.KEY_RUNE) and not first.get_string_from_ascii().contains(CharacterSave.KEY_TEMPERED),
				"%s: and has none of the new keys (nothing to say)" % what)
			check(not sheet.hide_hat and sheet.pinned.is_empty() and sheet.gifts.is_empty() and sheet.kept.is_empty(), "%s: no hat hidden, no recipe kept, no gift, no unknown key" % what)
		else:
			newest += 1
			check_eq(unsaved(first), unsaved(text.to_utf8_buffer()), "%s: written again it is the text it was" % what)
			check(not marked_in(sheet.stacks).is_empty() and sheet.armor != null and sheet.armor.marked() and sheet.hide_hat and not sheet.pinned.is_empty()
				and not sheet.gifts.is_empty() and not sheet.kept.is_empty(), "%s: a marked piece in the bag and worn, the hat hidden, a recipe kept, gifts, unknown keys" % what)
		var on: Array = sheet.worn.filter(func(st: ItemStack) -> bool: return st != null)
		if on.size() == 1 and sheet.worn[Gear.PART_HAT - 1] != null and sheet.worn[Gear.PART_HAT - 1].marked():
			hats.append(what)
		check(on.is_empty() or hats.has(what), "%s: on the parts beside the top nothing, or a marked hat" % what)
		var back: CharacterSave.Result = CharacterSave.read(first)
		if not check(back.ok() and back.fitted.is_empty(), "%s: and reads with nothing fitted: %s %s" % [what, back.error, " ".join(back.fitted)]):
			continue
		var b: CharacterSave.Sheet = back.character
		check(b.describe() == sheet.describe() and str(b.stacks) == str(sheet.stacks) and str(b.armor) == str(sheet.armor) and str(b.worn) == str(sheet.worn) and b.seen == sheet.seen
			and b.name == sheet.name and b.selected == sheet.selected and b.hair == sheet.hair and b.outfit == sheet.outfit and b.hp == sheet.hp
			and b.bag_world == sheet.bag_world and b.bag_map == sheet.bag_map and b.bag_cell == sheet.bag_cell and b.place_world == sheet.place_world
			and b.place_map == sheet.place_map and b.hide_hat == sheet.hide_hat and b.pinned == sheet.pinned and b.gifts == sheet.gifts
			and b.kept == sheet.kept, "%s: the same character" % what)
		check_eq(unsaved(CharacterSave.encode(b)), unsaved(first), "%s: written a second time the same text" % what)
	check_eq(hats, PackedStringArray(["7/36a01b03_character.json"]), "one of them has a hat on")
	check(files.size() >= 12 and newest >= 2, "the committed character files are there (%d, %d of version %d)" % [files.size(), newest, CharacterSave.VERSION])


## A JSON number as a whole number (-1: none or no number).
static func _number(v: Variant) -> int:
	if typeof(v) == TYPE_FLOAT:
		var f: float = v
		return roundi(f)
	if typeof(v) == TYPE_INT:
		var i: int = v
		return i
	return -1


## Character file `bytes` as text without its "saved" line (the time it was written).
static func unsaved(bytes: PackedByteArray) -> String:
	var lines: PackedStringArray = []
	for line: String in bytes.get_string_from_ascii().split("\n"):
		if not line.strip_edges().begins_with("\"saved\""):
			lines.append(line)
	return "\n".join(lines)


## Where slot `slot` of chest number `chest` (held_chests' order) starts in a map's snapshot bytes `raw` (this build's shape).
static func chest_cell_at(raw: PackedByteArray, chest: int, slot: int) -> int:
	var at: int = WorldSnapshot.HEADER_SIZE + WorldData.LAYER_COUNT * raw.decode_u16(0) * raw.decode_u16(2)
	at += 2 + WorldData.DROP_BYTES * raw.decode_u16(at)
	return at + 2 + WorldSnapshot.CHEST_BYTES * chest + 4 + EditLog.STACK_BYTES * slot


## File `sections` (in `order`) with the surface's snapshot byte `at` set to `value` (`or_bits`: those bits set), rebuilt with a good checksum.
static func _surface_patched(sections: Dictionary[String, PackedByteArray], order: PackedStringArray, at: int, value: int, or_bits: bool = false) \
		-> PackedByteArray:
	var copy: Dictionary[String, PackedByteArray] = sections.duplicate()
	var parts: Dictionary = map_parts(copy["MAP0"])
	var raw: PackedByteArray = parts["raw"]
	raw[at] = (raw[at] | value) if or_bits else value
	parts["raw"] = raw
	copy["MAP0"] = map_payload(parts)
	return rebuild(copy, order)


## format-29 (review): a world made by hand for the content hash's goldens (no generator, no table's size in it): 4 x 3 tiles of the outside
## terrain, seed 29, nothing on it.
static func blank_world() -> WorldData:
	var d: WorldData = WorldData.new(Vector2i(4, 3))
	d.world_seed = 29
	return d


## format-29 (review): a collection whose registered rows are the bytes it is given: the table has eight rows, so no world can register a
## row from the 65th on, and the hash rule for those rows (WorldData.COLLECTION_ROWS_HASH_TAG) is fed them here.
class RowsFed:
	extends Collection
	var fed: PackedByteArray = Collection.no_bits()

	func bits() -> PackedByteArray:
		return fed


## format-29 (review): the content hash's two new rules, each as a literal (worked out by hand from the bytes the comments name, not copied
## from a run alone: an md5 over the same bytes outside the game gives them). Tag 104: after the chests in their old five-byte cells come
## the int64s [104, the length of what follows] and two bytes a slot (inscription, then tempered uses), slot by slot. Tag 105: after the
## collection's int64s [102, rows 1-64, kills] come [105, rows 65-128] as int64s when one of those rows is registered.
func _check_hash_goldens() -> void:
	var d: WorldData = blank_world()
	d.chests[Vector2i(1, 2)] = WorldData.Chest.new(4)
	var sword: ItemStack = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 17)
	d.chests[Vector2i(1, 2)].slots[2] = sword
	check_eq(ItemDB.index_of(&"sword_t1"), 42, "the goldens' piece is item 42 (the item table's order is the files')")
	check_eq(d.content_hash(), "bc9caa66e78ae60b2a5d22bae621fccb", "golden: a 4 x 3 world with a plain sword in a chest of four slots (as before format 7)")
	sword.rune = 15
	sword.element2 = 3
	sword.tempered = 10
	check_eq(d.chests_marks(), PackedByteArray([0, 0, 0, 0, 0x3f, 10, 0, 0]), "its marks: two bytes a slot, the inscription (rune | element << 4) before the tempered uses")
	check_eq(d.content_hash(), "580c110ed0e359ac908abe6ac1fce0a8",
		"golden: the same with rune 15, second element 3, 10 tempered uses on it: [104, 8] and those eight bytes after the chests")
	var e: WorldData = blank_world()
	var rows: RowsFed = RowsFed.new()
	rows.kills = 5
	rows.fed[0] = 0x04  # the third row
	e.collection = rows
	check_eq(e.content_hash(), "99457a115208ab0565981a2340cfe77f", "golden: a 4 x 3 world whose collection has the third row and five kills ([102, 4, 5], as before format 7)")
	rows.fed[8] = 0x01  # the 65th row
	rows.fed[15] = 0x80  # the 128th
	check_eq(e.content_hash(), "7f07094bacc70e558d7c134844e85f87",
		"golden: the same with the 65th and the 128th row registered: [105, those rows as one integer] right after the collection's own")
	rows.fed[0] = 0x05
	check(e.content_hash() != "7f07094bacc70e558d7c134844e85f87", "and a row of the first 64 still tells beside them")


## format-29 (docs/design/format.md "시험"): the old shapes of this build's own file (as_old: the three tests that make old files lean on it), the
## lift of a format 6 map whose chests have another slot count, and the cells of a piece (a rune, a second element, tempered uses) in a chest:
## saved and read back, in the content hash only when one is set, cut or refused when out of range. `bytes`: the rich world's file (its chest holds
## stones, a fine herb and a worn sword).
func _check_marks(bytes: PackedByteArray) -> void:
	_check_hash_goldens()
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = sections_of(bytes, order)
	var plain: WorldSave.Saved = WorldSave.read(bytes)
	if not check(plain.ok() and plain.maps[Config.MAP_SURFACE].held_chests().size() == 1, "the rich world reads, one chest in it"):
		return
	# This build's sections under an old number are no old file; lowered (as_old) they are one, for every version whose sections they fit.
	check(not WorldSave.read(rebuild(sections, WorldSave.TAGS_V6, 6)).ok(), "this build's map under format 6's number is refused (its chest slots are 7 bytes)")
	var old: Dictionary[String, PackedByteArray] = as_old(sections, 6)
	var tags: Array[PackedStringArray] = [WorldSave.TAGS_V2, WorldSave.TAGS_V3, WorldSave.TAGS_V4, WorldSave.TAGS_V5, WorldSave.TAGS_V6]
	for v: int in range(2, WorldSave.FORMAT_OLD_MAPS + 1):
		var as_v: WorldSave.Saved = WorldSave.read(rebuild(as_old(sections, v), tags[v - 2], v))
		if check(as_v.ok() and as_v.fitted.is_empty(), "lowered to format %d it reads with nothing fitted: %s %s" % [v, as_v.error, " ".join(as_v.fitted)]):
			check(as_v.hashes == plain.hashes and as_v.maps[Config.MAP_SURFACE].chests_bytes() == plain.maps[Config.MAP_SURFACE].chests_bytes()
				and as_v.maps[Config.MAP_SURFACE].content_hash() == plain.hashes[Config.MAP_SURFACE], "format %d: the same maps, hashes and chest" % v)
			var was: Collection = plain.maps[Config.MAP_SURFACE].collection
			var got: Collection = as_v.maps[Config.MAP_SURFACE].collection
			check(got != null and got.bits() == was.bits() and got.kills == was.kills and got.counts() == Collection.new().counts()
				and got.chosen() == Collection.new().chosen() and got.take_fresh().is_empty(),
				"format %d: the collection's rows and kills as they were, no count, no chosen skill, nothing new" % v)
	var old_parts: Dictionary = map_parts(old["MAP0"])
	var old_raw: PackedByteArray = old_parts["raw"]
	var now_parts: Dictionary = map_parts(sections["MAP0"])
	var now_raw: PackedByteArray = now_parts["raw"]
	var col_wider: int = WorldSnapshot.COLLECTION_BYTES - WorldSnapshot.COLLECTION_BYTES_V6  # the rich world's surface has a collection
	check_eq(old_raw.size(), now_raw.size() - 2 * Config.CHEST_SLOTS - col_wider, "the lowered surface is two bytes a chest slot shorter, and its collection six bytes")
	check_eq(WorldSave.lift_raw(old_raw, Config.CHEST_SLOTS, 6), now_raw, "lifted again it is this build's bytes")
	check_eq(WorldSave.lift_raw(now_raw, Config.CHEST_SLOTS, WorldSave.FORMAT_VERSION), now_raw, "this build's own bytes are not lifted")
	var short: WorldSave.Saved = WorldSave.read(rebuild(old, order))
	check(not short.ok() and short.maps.is_empty(), "a format %d file whose chest slots are five bytes is refused whole (%s)" % [WorldSave.FORMAT_VERSION, short.error])
	# A format 6 map whose chests have two slots more (another build's Config.CHEST_SLOTS): walked by the slot count its section names.
	var chest_at: int = chest_cell_at(now_raw, 0, 0) - 4
	var old_chest: int = 4 + EditLog.STACK_BYTES_V6 * Config.CHEST_SLOTS
	var wider: PackedByteArray = old_raw.slice(0, chest_at + old_chest)
	wider.append_array(PackedByteArray([ItemDB.index_of(&"planks") + 1, 3, ItemDB.Grade.NONE, 0, 0]))
	wider.append_array(PackedByteArray([ItemDB.index_of(&"bow_t1") + 1, 1, ItemDB.Grade.NONE, 60, 0]))
	wider.append_array(old_raw.slice(chest_at + old_chest))
	var lifted: PackedByteArray = WorldSave.lift_raw(wider, Config.CHEST_SLOTS + 2, 6)
	check_eq(lifted.size(), wider.size() + 2 * (Config.CHEST_SLOTS + 2) + col_wider, "the lift walks a chest of %d slots by that count" % (Config.CHEST_SLOTS + 2))
	old_parts["raw"] = wider
	old_parts["chest_slots"] = Config.CHEST_SLOTS + 2
	var wide: Dictionary[String, PackedByteArray] = old.duplicate()
	wide["MAP0"] = map_payload(old_parts)
	var w: WorldSave.Saved = WorldSave.read(rebuild(wide, WorldSave.TAGS_V6, 6))
	if check(w.ok(), "a format 6 file whose chests have %d slots reads: %s" % [Config.CHEST_SLOTS + 2, w.error]):
		check_eq(w.fitted, PackedStringArray(["surface: chests had %d slots, now %d" % [Config.CHEST_SLOTS + 2, Config.CHEST_SLOTS]]),
			"with the note of the slot count and no other (the lift itself leaves none)")
		var held: Array[ItemStack] = w.maps[Config.MAP_SURFACE].chests[w.maps[Config.MAP_SURFACE].held_chests()[0]].slots
		var found: Dictionary[StringName, ItemStack] = {}
		for st: ItemStack in held:
			if st != null:
				found[st.id] = st
		var kept: ItemStack = found.get(&"sword_t1", null)
		var planks: ItemStack = found.get(&"planks", null)
		var bow: ItemStack = found.get(&"bow_t1", null)
		check(found.size() == 5 and stack_is(kept, &"sword_t1", 1, ItemDB.Grade.NONE, 17) and stack_is(planks, &"planks", 3, ItemDB.Grade.NONE, 0)
			and stack_is(bow, &"bow_t1", 1, ItemDB.Grade.NONE, 60) and marked_in(held).is_empty(),
			"its five stacks, the two of the extra slots moved in, durability kept, no new cell set (%s)" % [held])
	# review: a map that names more chests than a map may hold (65535 of one slot each, zeros behind: a small file when packed) is walked
	# neither by the lift (no bytes: refused there) nor by the fitting (the bytes as they are: the decoder refuses them).
	var before_chests: int = chest_at - 2
	var offers: Array[StringName] = now_parts["offers"]
	for old_shape: bool in [false, true]:
		var from: PackedByteArray = old_raw if old_shape else now_raw
		var many: PackedByteArray = from.slice(0, before_chests)
		var cells: PackedByteArray = PackedByteArray()
		cells.resize(2 + 0xFFFF * (4 + (EditLog.STACK_BYTES_V6 if old_shape else EditLog.STACK_BYTES)) + 16)
		cells.fill(0)
		cells.encode_u16(0, 0xFFFF)
		many.append_array(cells)
		var notes: PackedStringArray = []
		var began: int = Time.get_ticks_msec()
		if old_shape:
			check(WorldSave.lift_raw(many, 1, 6) == PackedByteArray(), "65535 chests in a format 6 map: the lift walks none and hands nothing back")
		check(WorldSave.fit_raw(many, 1, offers, notes) == many and notes.is_empty(),
			"65535 chests in a %s map: the fitting hands the bytes back as they are, no note (%s)" % ["format 6" if old_shape else "format 7", " ".join(notes)])
		var hostile_parts: Dictionary = (old_parts if old_shape else now_parts).duplicate()
		hostile_parts["raw"] = many
		hostile_parts["chest_slots"] = 1
		var hostile_file: Dictionary[String, PackedByteArray] = (old if old_shape else sections).duplicate()
		hostile_file["MAP0"] = map_payload(hostile_parts)
		var file_bytes: PackedByteArray = rebuild(hostile_file, WorldSave.TAGS_V6, 6) if old_shape else rebuild(hostile_file, order)
		var refused: WorldSave.Saved = WorldSave.read(file_bytes)
		check(not refused.ok() and refused.maps.is_empty() and refused.error == "map surface does not decode",
			"a format %d file whose surface names 65535 chests is refused whole (%s)" % [6 if old_shape else WorldSave.FORMAT_VERSION, refused.error])
		note("format-29: a %d B file naming 65535 chests (%d B of map) refused in %d ms" % [file_bytes.size(), many.size(), Time.get_ticks_msec() - began])
	check(WorldSave.too_many_chests(WorldSnapshot.MAX_CHESTS + 1) and not WorldSave.too_many_chests(WorldSnapshot.MAX_CHESTS),
		"the gate of both is the decoder's: more than %d chests" % WorldSnapshot.MAX_CHESTS)
	# The cells of a piece, set: a chest holds them through a save, and the content hash tells.
	var s: WorldSave.Saved = WorldSave.read(bytes)
	var b: Rig = Rig.loaded(s)
	var surface: WorldData = b.maps[Config.MAP_SURFACE]
	var chest: WorldData.Chest = surface.chests[surface.held_chests()[0]]
	var hash_plain: String = surface.content_hash()
	check_eq(hash_plain, plain.hashes[Config.MAP_SURFACE], "before: the surface hashes as its file says")
	var sword: ItemStack = chest.slots[5]
	var hashes: Dictionary[String, bool] = {hash_plain: true}
	for row: Array in [[1, 0, 0], [0, 1, 0], [0, 0, 1], [15, 3, Config.HAMMER_KEEPS]]:
		sword.rune = row[0]
		sword.element2 = row[1]
		sword.tempered = row[2]
		hashes[surface.content_hash()] = true
	check_eq(hashes.size(), 5, "a rune, a second element, tempered uses in a chest: each changes the content hash")
	chest.slots[6] = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 40)
	chest.slots[6].rune = 1
	chest.slots[7] = ItemStack.new(&"bow_t1", 1, ItemDB.Grade.NONE)
	chest.slots[7].element2 = 2
	chest.slots[7].stone = 3
	chest.slots[8] = ItemStack.new(&"pickaxe_t1", 1, ItemDB.Grade.NONE, 0)
	chest.slots[8].tempered = 4  # a broken piece is still one that wears
	var marked: PackedByteArray = b.capture()
	var m: WorldSave.Saved = WorldSave.read(marked)
	if not check(m.ok() and m.fitted.is_empty(), "a world with such pieces in a chest reads with nothing fitted: %s %s" % [m.error, " ".join(m.fitted)]):
		return
	var back: Array[ItemStack] = m.maps[Config.MAP_SURFACE].chests[m.maps[Config.MAP_SURFACE].held_chests()[0]].slots
	var same: bool = back.size() == chest.slots.size()
	for i: int in mini(back.size(), chest.slots.size()):
		same = same and Storage.same_stack(back[i], chest.slots[i])
	check(same and back[5].rune == 15 and back[5].element2 == 3 and back[5].tempered == Config.HAMMER_KEEPS and back[5].durability == 17 and back[6].rune == 1
		and back[7].element2 == 2 and back[7].stone == 3 and back[8].tempered == 4 and back[8].durability == 0 and not back[0].marked() and not back[3].marked(),
		"rune 15, second element 3, rune stone 3 and tempered uses come back, slot by slot (%s)" % [marked_in(back)])
	check(m.hashes[Config.MAP_SURFACE] == surface.content_hash() and m.maps[Config.MAP_SURFACE].content_hash() == surface.content_hash()
		and surface.content_hash() != hash_plain, "the saved hash is the live world's, and no longer the plain world's")
	check_eq(differing(Rig.loaded(m).capture(), marked), PackedStringArray(), "saved again the same file")
	var order2: PackedStringArray = []
	var marked_sections: Dictionary[String, PackedByteArray] = sections_of(marked, order2)
	check(as_old(marked_sections, 6).is_empty(), "no older format has room for them (as_old gives nothing)")
	# Out of range in a file (a good checksum around it): more tempered uses than the most are cut, noted; either cell on an
	# item that does not wear refuse the map.
	var raw: PackedByteArray = map_parts(marked_sections["MAP0"])["raw"]
	var sword_at: int = chest_cell_at(raw, 0, 5)
	var stone_at: int = chest_cell_at(raw, 0, 0)
	var empty_at: int = chest_cell_at(raw, 0, 1)
	check(raw[sword_at] == ItemDB.index_of(&"sword_t1") + 1 and raw[sword_at + 5] == (15 | 3 << 4) and raw[sword_at + 6] == Config.HAMMER_KEEPS
		and raw[stone_at] == ItemDB.index_of(&"stone_a") + 1 and raw[stone_at + 5] == 0 and raw[stone_at + 6] == 0 and raw[empty_at] == 0,
		"the sword's cell ends with its inscription byte (rune | element << 4) and its tempered uses; the stone's two bytes are 0")
	var over: WorldSave.Saved = WorldSave.read(_surface_patched(marked_sections, order2, sword_at + 6, 200))
	if check(over.ok(), "a chest slot with 200 tempered uses loads: %s" % over.error):
		var cut: ItemStack = over.maps[Config.MAP_SURFACE].chests[over.maps[Config.MAP_SURFACE].held_chests()[0]].slots[5]
		check(over.fitted == PackedStringArray(["surface: 1 stacks' tempered uses cut to this game's most (%d)" % Config.HAMMER_KEEPS])
			and cut.tempered == Config.HAMMER_KEEPS and cut.rune == 15, "cut to the most, noted, all else kept (%s)" % " ".join(over.fitted))
	var hostile: Array[Array] = [["an inscription on stones", stone_at + 5, 1, false], ["a rune stone in stones", stone_at + 5, 0x40, false], ["tempered uses on stones", stone_at + 6, 1, false],
		["an inscription in an empty slot", empty_at + 5, 1, false], ["tempered uses in an empty slot", empty_at + 6, 1, false]]
	for row: Array in hostile:
		var at: int = row[1]
		var value: int = row[2]
		var or_bits: bool = row[3]
		var bad: WorldSave.Saved = WorldSave.read(_surface_patched(marked_sections, order2, at, value, or_bits))
		check(not bad.ok() and bad.maps.is_empty(), "a world file with %s: refused whole (%s)" % [row[0], bad.error])
		# review: for the cell itself (the strict decoder: ItemStack.marks_refusal), not because the file's hash no longer fits the patched
		# bytes: the helper mends the checksum and leaves the map's stored hash, which would refuse a map that decoded too.
		check_eq(bad.error, "map surface does not decode", "%s: the map does not decode (the cell is refused, not the hash)" % row[0])
	note("format-29: a chest's pieces keep rune 15, element 3 and %d tempered uses through a file; %d hostile cells refused, e.g. '%s'" % [Config.HAMMER_KEEPS,
		hostile.size(), WorldSave.read(_surface_patched(marked_sections, order2, stone_at + 5, 1, false)).error])

## format-29 (review of commit 4): after its version gate the lift hands back lifted bytes or none, never the bytes as they came, and a map
## it cannot lift is refused (WorldSave._read_map). Were it to hand them back, bytes of this build's shape under an old version's number
## would be fitted and decoded as they are: such a file opened. `bytes`: the rich world's file.
func _check_lift_refusals(bytes: PackedByteArray) -> void:
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = sections_of(bytes, order)
	var old: Dictionary[String, PackedByteArray] = as_old(sections, 6)
	var none: PackedByteArray = PackedByteArray()
	var slots: int = Config.CHEST_SLOTS
	var now_raw: PackedByteArray = map_parts(sections["MAP0"])["raw"]
	var old_raw: PackedByteArray = map_parts(old["MAP0"])["raw"]
	check(WorldSave.lift_raw(old_raw, slots, 6) == now_raw and WorldSave.lift_raw(now_raw, slots, WorldSave.FORMAT_VERSION) == now_raw
		and WorldSave.lift_raw(old_raw, slots, WorldSave.FORMAT_VERSION) == old_raw,
		"the lift's two good answers: an old version's bytes lifted, a newer version's as they are (the version alone says which)")
	# Every place the old walk can stop, by a cut or a bad byte of an honest format 6 surface: no bytes, for every old version.
	var hs: int = WorldSnapshot.HEADER_SIZE
	var drops_at: int = hs + WorldData.LAYER_COUNT * old_raw.decode_u16(0) * old_raw.decode_u16(2)
	var chests_at: int = drops_at + 2 + WorldData.DROP_BYTES * old_raw.decode_u16(drops_at)
	var old_chest: int = 4 + EditLog.STACK_BYTES_V6 * slots
	var shop_at: int = chests_at + 2 + old_chest * old_raw.decode_u16(chests_at)
	var zone_at: int = shop_at + 1 + old_raw.decode_u8(shop_at)
	var col_at: int = zone_at + 1 + (WorldSnapshot.ZONE_BYTES if old_raw.decode_u8(zone_at) == 1 else 0)
	check(old_raw.decode_u16(drops_at) > 0 and old_raw.decode_u16(chests_at) == 1 and old_raw.decode_u8(shop_at) > 0 and old_raw.decode_u8(col_at) == 1,
		"the rich surface has drops, one chest, a shop and a collection: every part of the walk is in it")
	var stops: Array[Array] = [[hs - 1, "short of the header"], [drops_at + 1, "in the count of the drops"], [chests_at + 1, "in the count of the chests"],
		[shop_at - 1, "in the last chest"], [shop_at, "at the shop"], [zone_at, "at the rare zone's flag"], [col_at, "at the collection's flag"],
		[col_at + 1, "at the collection's first byte"], [col_at + WorldSnapshot.COLLECTION_BYTES_V6, "a byte short of the collection's six"]]
	for row: Array in stops:
		var cut: int = row[0]
		check(WorldSave.lift_raw(old_raw.slice(0, cut), slots, 6) == none, "old bytes cut %s (%d B of %d): no bytes, never the bytes as they are" % [row[1], cut, old_raw.size()])
	var bad_layers: PackedByteArray = old_raw.duplicate()
	bad_layers[20] = WorldData.LAYER_COUNT + 1
	var no_side: PackedByteArray = old_raw.duplicate()
	no_side.encode_u16(0, 0)
	var long_side: PackedByteArray = old_raw.duplicate()
	long_side.encode_u16(2, WorldSnapshot.MAX_SIDE + 1)
	check(WorldSave.lift_raw(bad_layers, slots, 6) == none and WorldSave.lift_raw(no_side, slots, 6) == none and WorldSave.lift_raw(long_side, slots, 6) == none
		and WorldSave.lift_raw(old_raw, 0, 6) == none, "another layer count, no width, a height past the most, chests of no slot: no bytes")
	for v: int in range(1, WorldSave.FORMAT_OLD_MAPS + 1):
		check(WorldSave.lift_raw(old_raw.slice(0, col_at), slots, v) == none and WorldSave.lift_raw(old_raw, slots, v) == now_raw,
			"format %d: the same walk (lifted whole, no bytes when cut)" % v)
	# The reviewer's two files: a dungeon whose one chest of 16 honest slots holds a tool worn to 158 in slot 11, this build's bytes under the
	# number 6. The old walk (five bytes a slot) takes the 158 for the shop's offers and runs off the end. Read as they are, the first opened
	# with no note and its hash right; the second (rune 9, 200 tempered uses) with the one note of the cut and no hash check.
	var rig: Rig = Rig.loaded(WorldSave.read(bytes))
	var dg: WorldData = rig.maps[Config.MAP_DUNGEON]
	var taken: Array[Vector2i] = []
	var chest_tile: Vector2i = _free_tile(dg, dg.altar_rect.get_center() if dg.altar_rect.has_area() else dg.size / 2, taken)
	dg.put_placeable(Rect2i(chest_tile, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	dg.chest_at(chest_tile).slots[11] = ItemStack.new(&"pickaxe_t2", 1, ItemDB.Grade.NONE, 158)
	var crafted_order: PackedStringArray = []
	var crafted: Dictionary[String, PackedByteArray] = sections_of(rig.capture(), crafted_order)
	var honest: WorldSave.Saved = WorldSave.read(rebuild(crafted, crafted_order))
	var lowered: Dictionary[String, PackedByteArray] = as_old(crafted, 6)
	var honest_old: WorldSave.Saved = WorldSave.read(rebuild(lowered, WorldSave.TAGS_V6, 6))
	check(honest.ok() and honest.fitted.is_empty() and honest_old.ok() and honest_old.fitted.is_empty()
		and honest_old.hashes == honest.hashes, "the dungeon with that chest reads as format 7, and lowered as format 6: %s %s" % [honest.error, honest_old.error])
	var dg_parts: Dictionary = map_parts(crafted["MAP1"])
	var dg_raw: PackedByteArray = dg_parts["raw"]
	var tool_at: int = chest_cell_at(dg_raw, 0, 11)
	note("format-29: dungeon raw %d B, chest cell 11 at %d, lift of new bytes as 6: %d B" % [dg_raw.size(), tool_at, WorldSave.lift_raw(dg_raw, slots, 6).size()])
	check(dg_raw.decode_u16(tool_at - 4 - EditLog.STACK_BYTES * 11 - 2) == 1 and dg_raw[tool_at + 3] == 158, "one chest in it, the 158 where the old walk looks for the shop")
	check(WorldSave.lift_raw(dg_raw, slots, 6) == none, "the old walk of those bytes runs off the end: no bytes")
	var stamped: Dictionary[String, PackedByteArray] = lowered.duplicate()
	stamped["MAP1"] = crafted["MAP1"]
	var first: WorldSave.Saved = WorldSave.read(rebuild(stamped, WorldSave.TAGS_V6, 6))
	check(not first.ok() and first.maps.is_empty() and first.error == "map dungeon does not decode", "the first file is refused whole (%s %s)" % [first.error, " ".join(first.fitted)])
	var marked_raw: PackedByteArray = dg_raw.duplicate()
	marked_raw[tool_at + EditLog.STACK_BYTES_V6] = 9
	marked_raw[tool_at + EditLog.STACK_BYTES_V6 + 1] = 200
	dg_parts["raw"] = marked_raw
	stamped["MAP1"] = map_payload(dg_parts)
	var second: WorldSave.Saved = WorldSave.read(rebuild(stamped, WorldSave.TAGS_V6, 6))
	check(not second.ok() and second.maps.is_empty() and second.error == "map dungeon does not decode", "the second, rune 9 and 200 tempered uses, too (%s %s)" % [second.error, " ".join(second.fitted)])
	var as_7: Dictionary[String, PackedByteArray] = crafted.duplicate()
	as_7["MAP1"] = stamped["MAP1"]
	var cut_7: WorldSave.Saved = WorldSave.read(rebuild(as_7, crafted_order))
	check(cut_7.ok() and cut_7.fitted == PackedStringArray(["dungeon: 1 stacks' tempered uses cut to this game's most (%d)" % Config.HAMMER_KEEPS]),
		"under its own number 7 that map reads, the uses cut with a note: %s %s" % [cut_7.error, " ".join(cut_7.fitted)])
	# This build's bytes under every old number, the slot count honest (16) and lying (255): never a file. The rich surface's old walk does
	# not run off the end (slot 11 of its chest is empty: no offers, no zone, no collection), so what the lift answers there is not the
	# layout either, and the strict decoder refuses it.
	var tags: Array[PackedStringArray] = [WorldSave.TAGS_V2, WorldSave.TAGS_V3, WorldSave.TAGS_V4, WorldSave.TAGS_V5, WorldSave.TAGS_V6]
	var walked: PackedByteArray = WorldSave.lift_raw(now_raw, slots, 6)
	note("format-29: surface raw %d B, lift of new bytes as 6: %d B; decodes %s" % [now_raw.size(), walked.size(), WorldSnapshot.decode_raw(walked) != null])
	for v: int in range(2, WorldSave.FORMAT_OLD_MAPS + 1):
		for lying: bool in [false, true]:
			var file: Dictionary[String, PackedByteArray] = as_old(sections, v)
			var parts: Dictionary = map_parts(sections["MAP0"])
			parts["chest_slots"] = 255 if lying else slots
			file["MAP0"] = map_payload(parts)
			var got: WorldSave.Saved = WorldSave.read(rebuild(file, tags[v - 2], v))
			check(not got.ok() and got.maps.is_empty() and got.error == "map surface does not decode",
				"this build's surface under the number %d, %d slots a chest: refused whole (%s %s)" % [v, 255 if lying else slots, got.error, " ".join(got.fitted)])
	# review (N1): that refusal leans on five facts of this build's tables, not on a rule of the lift: walked the old way, this build's
	# bytes have to come out as something the strict decoder refuses. Each fact is pinned here, so that tuning one says so and the refusals
	# above are looked at again: the shop has 19 offers (14 before his crystals, 17 before the silver ore, 18 before the rune stone; the refusals stayed as they were), a piece is tempered 10 times at the most (fewer than the offers), what wears does
	# not stack, item 0 neither wears nor has a grade, a boss site has eight pillars at the most.
	check_eq(Shop.offers().size(), 19, "review: the shop's 19 offers")
	check(Config.HAMMER_KEEPS == 10 and Config.HAMMER_KEEPS < Shop.offers().size(), "review: a piece is tempered 10 times at the most, fewer than the shop's offers (%d)" % Config.HAMMER_KEEPS)
	var stacking: PackedStringArray = []
	for i: int in ItemDB.count():
		var def: ItemDB.ItemDef = ItemDB.get_def(ItemDB.id_at(i))
		if def.durability > 0 and def.stack_max != 1:
			stacking.append(String(def.id))
	check_eq(stacking, PackedStringArray(), "review: what wears does not stack")
	var zero: ItemDB.ItemDef = ItemDB.get_def(ItemDB.id_at(0))
	check(zero.durability == 0 and not zero.graded, "review: item 0 (%s) neither wears nor has a grade" % zero.id)
	check_eq(NetProtocol.PILLARS_MAX, 8, "review: a boss site's eight pillars at the most")
	# review (N2): an old file whose section names another slot count than its bytes have (16 slots of five bytes, called 1, 5, 17, 18 or
	# 255) is refused: the lift walks by the count the section names. main opened such a file; no build ever wrote one.
	for named: int in [1, 5, 17, 18, 255]:
		var miscounted: Dictionary[String, PackedByteArray] = old.duplicate()
		var old_parts: Dictionary = map_parts(old["MAP0"])
		old_parts["chest_slots"] = named
		miscounted["MAP0"] = map_payload(old_parts)
		var no_file: WorldSave.Saved = WorldSave.read(rebuild(miscounted, WorldSave.TAGS_V6, 6))
		check(not no_file.ok() and no_file.maps.is_empty(), "review: a format 6 surface of 16 slots a chest that names %d: refused whole (%s %s)" % [
			named, no_file.error, " ".join(no_file.fitted)])
	# Known and left (docs/design/format.md): under its own number a slot count that lies reads as it is or is refused. Where the fitting's
	# walk by the named count stops (255: the bytes are too short; 5, 17: the shop's offers are not where it looks), the bytes are read as
	# they are and checked against the file's hash; where it runs to the end, what it made is refused. review (N3): and a file that opens
	# that way opens with no note: the fitting hands its notes over with fitted bytes only ("chests had 5 slots, now 16" came alone before).
	var plain: WorldSave.Saved = WorldSave.read(bytes)
	var opened: PackedInt32Array = []
	for named: int in [1, 5, 17, 18, 255]:
		var lying_parts: Dictionary = map_parts(sections["MAP0"])
		lying_parts["chest_slots"] = named
		var lying_7: Dictionary[String, PackedByteArray] = sections.duplicate()
		lying_7["MAP0"] = map_payload(lying_parts)
		var same: WorldSave.Saved = WorldSave.read(rebuild(lying_7, order))
		if same.ok():
			opened.append(named)
			check(same.fitted.is_empty() and same.hashes == plain.hashes and same.maps[Config.MAP_SURFACE].chests_bytes() == plain.maps[Config.MAP_SURFACE].chests_bytes(),
				"this build's surface under the number %d with %d slots named: the same world, nothing fitted and no note (%s)" % [
				WorldSave.FORMAT_VERSION, named, " ".join(same.fitted)])
		else:
			check(same.maps.is_empty() and same.fitted.is_empty(), "this build's surface under the number %d with %d slots named: refused whole (%s)" % [
				WorldSave.FORMAT_VERSION, named, same.error])
	check(opened.has(255) and opened.has(5) and opened.has(17), "with 5, 17 and 255 named it opens as it is (opened with %s)" % [opened])
	note("format-29: this build's surface with another slot count named opens as it is for %s of [1, 5, 17, 18, 255], is refused for the rest" % [opened])
	# The fitting itself: a walk that stops hands back the bytes as they are and no note; one that fits hands its notes with the fitted bytes.
	var offer_ids: Array[StringName] = []
	for o: Shop.Offer in Shop.offers():
		offer_ids.append(o.item)
	for named: int in [5, 17]:
		var said: PackedStringArray = []
		check(WorldSave.fit_raw(now_raw, named, offer_ids, said) == now_raw and said.is_empty(), "the fitting of this build's surface by %d slots: the bytes as they are, no note (%s)" % [
			named, " ".join(said)])
	var honest_said: PackedStringArray = []
	check(WorldSave.fit_raw(now_raw, slots, offer_ids, honest_said) == now_raw and honest_said.is_empty(), "(by its own 16 slots: nothing to fit, no note)")
	# review 5 (N2): the notes go by the walk, not by whether a byte changed. A surface with no chest whose section names another slot count is
	# walked to its end: its bytes come back as they are and the note with them, and the file opens as the same world with that one note.
	var bare_order: PackedStringArray = []
	var bare: Dictionary[String, PackedByteArray] = sections_of(Rig.fresh(9).capture(), bare_order)
	var bare_parts: Dictionary = map_parts(bare["MAP0"])
	var bare_raw: PackedByteArray = bare_parts["raw"]
	var bare_chests_at: int = hs + WorldData.LAYER_COUNT * bare_raw.decode_u16(0) * bare_raw.decode_u16(2)
	bare_chests_at += 2 + WorldData.DROP_BYTES * bare_raw.decode_u16(bare_chests_at)
	check_eq(bare_raw.decode_u16(bare_chests_at), 0, "setup: a new world's surface has no chest")
	var bare_plain: WorldSave.Saved = WorldSave.read(rebuild(bare, bare_order))
	check(bare_plain.ok() and bare_plain.fitted.is_empty(), "setup: and its file reads with no note")
	for named: int in [5, 17]:
		var bare_said: PackedStringArray = []
		check(WorldSave.fit_raw(bare_raw, named, offer_ids, bare_said) == bare_raw
			and bare_said == PackedStringArray(["chests had %d slots, now %d" % [named, slots]]),
			"the fitting of a surface with no chest by %d slots: walked to its end, the same bytes, and its note all the same (%s)" % [named, " ".join(bare_said)])
		bare_parts["chest_slots"] = named
		var bare_named: Dictionary[String, PackedByteArray] = bare.duplicate()
		bare_named["MAP0"] = map_payload(bare_parts)
		var bare_read: WorldSave.Saved = WorldSave.read(rebuild(bare_named, bare_order))
		check(bare_read.ok() and bare_read.fitted == PackedStringArray(["surface: chests had %d slots, now %d" % [named, slots]])
			and bare_read.hashes == bare_plain.hashes,
			"a file whose surface has no chest and names %d slots: the same world, opened with that one note (%s %s)" % [named, bare_read.error, " ".join(bare_read.fitted)])



## format-29 (docs/design/format.md "시험"): the collection's block in a world file. A file of format 1 to 6 holds six bytes of it (u16 the
## rows registered, u32 kills), lifted with no note to this build's 292 and checked against the file's own hash (_check_marks reads the
## lowered files); a row's count and a class's chosen skill are saved, read back and not in the content hash; what this build has no place
## for (a row past the table, a count on such a row, a chosen skill a class has not) is left out of a file with a note, where the strict
## decoder (the wire) refuses the same bytes; a file of this format with the six bytes is refused. `bytes`: the rich world's file (three rows
## registered, six kills).
func _check_collection_cells(bytes: PackedByteArray) -> void:
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = sections_of(bytes, order)
	var plain: WorldSave.Saved = WorldSave.read(bytes)
	if not check(plain.ok() and plain.maps[Config.MAP_SURFACE].collection != null and plain.maps[Config.MAP_SURFACE].collection.count() == 3,
			"the rich world reads, three rows in its collection"):
		return
	var grown: int = WorldSnapshot.COLLECTION_BYTES - WorldSnapshot.COLLECTION_BYTES_V6
	check_eq([WorldSnapshot.COLLECTION_BYTES, WorldSnapshot.COLLECTION_BYTES_V6], [292, 6], "the collection's block: 292 B, six before format 7")
	var now_raw: PackedByteArray = map_parts(sections["MAP0"])["raw"]
	var col_at: int = collection_at(now_raw)
	var block: PackedByteArray = now_raw.slice(col_at + 1, col_at + 1 + WorldSnapshot.COLLECTION_BYTES)
	check(now_raw[col_at] == 1 and block.decode_u16(0) == 0b111 and block.decode_u32(NetProtocol.COLLECTION_KILLS_AT) == 6 and block.count(0) == block.size() - 2,
		"the surface's block: the three rows' bits, the six kills, every new cell 0")
	# The old shape and the way up (WorldSave.lift_raw): the six bytes become the block, a map without a collection gains nothing.
	var old: Dictionary[String, PackedByteArray] = as_old(sections, 6)
	var old_raw: PackedByteArray = map_parts(old["MAP0"])["raw"]
	var old_col_at: int = col_at - 2 * Config.CHEST_SLOTS * plain.maps[Config.MAP_SURFACE].held_chests().size()
	check(old_raw[old_col_at] == 1 and old_raw.decode_u16(old_col_at + 1) == 0b111 and old_raw.decode_u32(old_col_at + 3) == 6
		and old_raw.slice(old_col_at + 1 + WorldSnapshot.COLLECTION_BYTES_V6) == now_raw.slice(col_at + 1 + WorldSnapshot.COLLECTION_BYTES),
		"lowered to format 6 the collection is its six bytes, what follows it the same")
	check_eq(WorldSave.lift_raw(old_raw, Config.CHEST_SLOTS, 6), now_raw, "lifted again it is this build's bytes")
	var cave_now: PackedByteArray = map_parts(sections["MAP1"])["raw"]
	var cave_old: PackedByteArray = map_parts(old["MAP1"])["raw"]
	check(cave_now[collection_at(cave_now)] == 0 and WorldSave.lift_raw(cave_old, Config.CHEST_SLOTS, 6) == cave_now
		and cave_now.size() == cave_old.size() + 2 * Config.CHEST_SLOTS * plain.maps[Config.MAP_DUNGEON].held_chests().size(),
		"a map without a collection (the dungeon) is lifted by its chests alone")
	for cut: int in [old_col_at, old_col_at + 1, old_col_at + WorldSnapshot.COLLECTION_BYTES_V6]:
		var part: PackedByteArray = old_raw.slice(0, cut)
		check_eq(WorldSave.lift_raw(part, Config.CHEST_SLOTS, 6), PackedByteArray(),
			"old bytes cut at the collection (%d of them) are not lifted, and not handed back as they are either" % (cut - old_col_at))
	var mixed: PackedByteArray = now_raw.slice(0, col_at + 1)
	mixed.append_array(old_raw.slice(old_col_at + 1))
	var mixed_parts: Dictionary = map_parts(sections["MAP0"])
	mixed_parts["raw"] = mixed
	var mixed_sections: Dictionary[String, PackedByteArray] = sections.duplicate()
	mixed_sections["MAP0"] = map_payload(mixed_parts)
	var short: WorldSave.Saved = WorldSave.read(rebuild(mixed_sections, order))
	check(mixed.size() == now_raw.size() - grown and not short.ok() and short.maps.is_empty(),
		"a format %d file whose collection is the six bytes is refused whole (%s)" % [WorldSave.FORMAT_VERSION, short.error])
	if Collection.total() < 16:
		# An old file's u16 may name a row this build's table has not: lifted as it is, then left out with the note it always had.
		var far_parts: Dictionary = map_parts(old["MAP0"])
		var far_raw: PackedByteArray = far_parts["raw"]
		far_raw[old_col_at + 1 + (Collection.total() >> 3)] |= 1 << (Collection.total() & 7)
		far_parts["raw"] = far_raw
		var far_sections: Dictionary[String, PackedByteArray] = old.duplicate()
		far_sections["MAP0"] = map_payload(far_parts)
		var far: WorldSave.Saved = WorldSave.read(rebuild(far_sections, WorldSave.TAGS_V6, 6))
		check(far.ok() and far.fitted == PackedStringArray(["surface: collection entries past this game's %d left out" % Collection.total()])
			and far.maps[Config.MAP_SURFACE].collection.count() == 3, "a format 6 file with a row past the table: left out, noted (%s %s)" % [far.error, " ".join(far.fitted)])
	# The new cells with something in them: 65535 in the table's last row, a class's chosen skill.
	var b: Rig = Rig.loaded(WorldSave.read(bytes))
	var surface: WorldData = b.maps[Config.MAP_SURFACE]
	var col: Collection = surface.collection
	var hash_plain: String = surface.content_hash()
	check_eq(hash_plain, plain.hashes[Config.MAP_SURFACE], "before: the surface hashes as its file says")
	var last: int = Collection.total() - 1
	var has: Array[int] = CollectionTest.choice_of(true)
	var has_not: Array[int] = CollectionTest.choice_of(false)
	if not check(has.size() == 2 and has_not.size() == 2 and col.put_count(last, Collection.COUNT_MAX) and col.put_count(0, 258) and col.choose(has[0], has[1]),
			"65535 in the table's last row, a count in the first, a chosen skill (%s)" % [has]):
		return
	check_eq(surface.content_hash(), hash_plain, "a row's count and a class's chosen skill are not in the content hash")
	var kept: PackedByteArray = b.capture()
	var k: WorldSave.Saved = WorldSave.read(kept)
	if not check(k.ok() and k.fitted.is_empty(), "a world with them reads with nothing fitted: %s %s" % [k.error, " ".join(k.fitted)]):
		return
	var kc: Collection = k.maps[Config.MAP_SURFACE].collection
	check(kc.count_at(last) == Collection.COUNT_MAX and kc.count_at(0) == 258 and kc.chosen_at(has[0]) == has[1] and kc.counts() == col.counts()
		and kc.chosen() == col.chosen(), "65535 in the table's last row and the chosen skill come back from the file")
	check(kc.bits() == col.bits() and kc.kills == col.kills and kc.take_fresh().is_empty(), "with the rows and the kills, nothing new")
	check(k.hashes[Config.MAP_SURFACE] == hash_plain and k.maps[Config.MAP_SURFACE].content_hash() == hash_plain, "the saved hash is still the plain world's")
	check_eq(differing(Rig.loaded(k).capture(), kept), PackedStringArray(), "saved again the same file")
	var order2: PackedStringArray = []
	var kept_sections: Dictionary[String, PackedByteArray] = sections_of(kept, order2)
	check(as_old(kept_sections, 6).is_empty(), "no older format has room for them (as_old gives nothing)")
	for row: Array in [["a row past the sixteenth", 2], ["a row's count", NetProtocol.COLLECTION_COUNTS_AT + 2 * last + 1],
			["a chosen skill", NetProtocol.COLLECTION_CHOSEN_AT + Collection.CLASSES - 1]]:
		var one: PackedByteArray = now_raw.duplicate()
		var cell: int = row[1]
		one[col_at + 1 + cell] = 1
		check(lower_raw(one, 6).is_empty() and not lower_raw(now_raw, 6).is_empty(), "nor for %s alone" % row[0])
	# What this build has no place for, in a file with a good checksum: left out, each kind with its note, all else kept. The same bytes are
	# refused by the strict decoder (a session's snapshot).
	var raw: PackedByteArray = map_parts(kept_sections["MAP0"])["raw"]
	var at: int = collection_at(raw) + 1
	var rows_note: String = "surface: collection entries past this game's %d left out" % Collection.total()
	var counts_note: String = "surface: 1 collection counts past this game's %d rows left out" % Collection.total()
	var chosen_note: String = "surface: 1 chosen skills this game's classes do not have left out"
	var room: bool = Collection.total() < Collection.ROWS  # review: a full table has no row past it, and its 128th row is one of its own
	var strays: Array[Array] = []
	if room:
		strays = [
			["the first row past the table registered", at + (Collection.total() >> 3), 1 << (Collection.total() & 7), true, rows_note],
			["the 128th row registered", at + Collection.BITS_BYTES - 1, 0x80, true, rows_note],
			["a count on the first row past the table", at + NetProtocol.COLLECTION_COUNTS_AT + 2 * Collection.total(), 5, false, counts_note],
			["a count on the 128th row", at + NetProtocol.COLLECTION_COUNTS_AT + 2 * (Collection.ROWS - 1) + 1, 0xFF, false, counts_note]]
	strays.append_array([
		["a chosen skill of a class that is not there", at + NetProtocol.COLLECTION_CHOSEN_AT + Config.CLASSES.size(), 1, false, chosen_note],
		["a chosen skill of the sixteenth class", at + NetProtocol.COLLECTION_CHOSEN_AT + Collection.CLASSES - 1, 3, false, chosen_note],
		["a chosen skill 4", at + NetProtocol.COLLECTION_CHOSEN_AT + has[0], Collection.CHOICE_MAX + 1, false, chosen_note],
		["a chosen skill its class has not", at + NetProtocol.COLLECTION_CHOSEN_AT + has_not[0], has_not[1], false, chosen_note]])
	for row: Array in strays:
		var cell: int = row[1]
		var value: int = row[2]
		var or_bits: bool = row[3]
		var wire: PackedByteArray = raw.duplicate()
		wire[cell] = (wire[cell] | value) if or_bits else value
		check(WorldSnapshot.decode_raw(wire) == null and WorldSnapshot.decode_raw(raw) != null, "%s: the strict decoder refuses the map" % row[0])
		var f: WorldSave.Saved = WorldSave.read(_surface_patched(kept_sections, order2, cell, value, or_bits))
		if not check(f.ok(), "a world file with %s loads: %s" % [row[0], f.error]):
			continue
		check_eq(f.fitted, PackedStringArray([str(row[4])]), "%s: left out with its note and no other" % row[0])
		var fc: Collection = f.maps[Config.MAP_SURFACE].collection
		var own: bool = cell == at + NetProtocol.COLLECTION_CHOSEN_AT + has[0]  # the cell of the chosen skill that was there
		check(fc.bits() == col.bits() and fc.kills == col.kills and fc.counts() == col.counts() and fc.chosen_at(has[0]) == (0 if own else has[1])
			and fc.chosen().count(0) == Collection.CLASSES - (0 if own else 1), "%s: all else as it was" % row[0])
	var both: Dictionary[String, PackedByteArray] = sections_of(_surface_patched(kept_sections, order2, at + Collection.BITS_BYTES - 1, 0x80, true)) if room \
		else kept_sections
	var fitted_twice: WorldSave.Saved = WorldSave.read(_surface_patched(both, order2, at + NetProtocol.COLLECTION_CHOSEN_AT + Collection.CLASSES - 1, 2))
	var two_notes: PackedStringArray = [rows_note, chosen_note] if room else [chosen_note]
	if check(fitted_twice.ok() and fitted_twice.fitted == two_notes, "two kinds at once: both notes (%s)" % " ".join(fitted_twice.fitted)):
		var again: WorldSave.Saved = WorldSave.read(Rig.loaded(fitted_twice).capture())
		check(again.ok() and again.fitted.is_empty() and again.maps[Config.MAP_SURFACE].collection.count_at(last) == Collection.COUNT_MAX,
			"it plays and saves again as this build's file (nothing to fit), its counts kept")
	note("format-29: the collection's block is %d B in a file (6 before, lifted); 65535 in row %d and chosen skill %s come back; %d stray cells left out with a note" % [
		WorldSnapshot.COLLECTION_BYTES, last, has, strays.size()])


## format-29 (docs/design/format.md "캐릭터 저장 2", the row of commit 3): the keys of version 2 beside a stack's. "worn" (the five parts
## beside "armor"), "hide_hat", "pinned", "gifts", and the keys this build has no word for, which it keeps and writes back.
func _check_character_parts() -> void:
	var none: Array[ItemStack] = [null, null, null, null, null]
	var plain: CharacterSave.Sheet = CharacterSave.Sheet.new()
	plain.name = "parts"
	plain.class_id = "paladin"
	var plain_bytes: PackedByteArray = CharacterSave.encode(plain)
	var plain_json: Dictionary = JSON.parse_string(plain_bytes.get_string_from_ascii())
	check_eq(JSON.stringify(plain_json.get("worn")), JSON.stringify({"hat": null, "gloves": null, "bottom": null, "shoes": null, "cloak": null}),
		"a character that wears nothing: \"worn\" names the five parts beside \"armor\", each null")
	check_eq([plain_json.get("hide_hat"), plain_json.get("gifts"), plain_json.has("pinned")], [false, [], false],
		"\"hide_hat\": false, \"gifts\": [], and no \"pinned\" while nothing is kept on the screen")
	var pr: CharacterSave.Result = CharacterSave.read(plain_bytes)
	check(pr.ok() and pr.fitted.is_empty() and pr.character.worn == none and not pr.character.hide_hat and pr.character.pinned.is_empty()
		and pr.character.gifts.is_empty() and pr.character.kept.is_empty(), "it reads as it was, nothing fitted: %s" % pr.error)
	# The recipes a paladin may keep on the screen, and two it may not.
	var pin: Crafting.Recipe = null
	var others: Crafting.Recipe = null
	var repair: Crafting.Recipe = null
	for r: Crafting.Recipe in Crafting.recipes():
		if pin == null and Crafting.pinnable(r, "paladin"):
			pin = r
		if others == null and not r.allows("paladin") and Crafting.pinnable(r, r.classes[0]):
			others = r
		if repair == null and r.is_repair():
			repair = r
	if not check(pin != null and others != null and repair != null, "setup: a recipe a paladin may keep, another class's, a repair"):
		return
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "parts"
	c.class_id = "paladin"
	c.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 12)
	c.worn[0] = ItemStack.new(&"hat_t2", 1, ItemDB.Grade.NONE, 31)
	c.worn[0].rune = 7
	c.worn[0].tempered = 1
	c.hide_hat = true
	c.seen = [&"armor_t1", &"hat_t2"]
	c.pinned = pin.id
	c.gifts = PackedStringArray(["hat", "second_gift_2"])
	c.kept = {"records": {"leader": [1200, 4294967295], "saint": [0.5, -3]}, "keep": [3, 17], "note": "a later build's \"words\"", "flag": true, "nil": null}
	var first: PackedByteArray = CharacterSave.encode(c)
	var text: String = first.get_string_from_ascii()
	var json: Dictionary = JSON.parse_string(text)
	var worn_json: Dictionary = json["worn"]
	var hat_json: Dictionary = {}
	if typeof(worn_json.get("hat")) == TYPE_DICTIONARY:
		hat_json = worn_json["hat"]
	check(str(hat_json.get("item")) == "hat_t2" and _number(hat_json.get("durability")) == 31 and _number(hat_json.get("rune")) == 7
		and _number(hat_json.get("tempered")) == 1 and worn_json.size() == 5 and typeof(worn_json["cloak"]) == TYPE_NIL,
		"the hat under \"worn\" as a stack is written anywhere, the other four null (%s)" % JSON.stringify(worn_json))
	check_eq([json.get("hide_hat"), json.get("pinned"), json.get("gifts")], [true, String(pin.id), ["hat", "second_gift_2"]],
		"\"hide_hat\": true, \"pinned\": the recipe's id, \"gifts\": the names in their order")
	check(text.contains("4294967295") and not text.contains("4294967295.") and text.contains("0.5"), "a later build's whole number past 2^30 is written whole")
	check(text.find("\"records\"") > text.find("\"gifts\"") and text.find("\"records\"") > text.find("\"pinned\"") and text.find("\"nil\"") > text.find("\"records\""),
		"a later build's keys come after this build's own, in their order")
	var r1: CharacterSave.Result = CharacterSave.read(first)
	if not check(r1.ok() and r1.fitted.is_empty(), "it reads with nothing fitted: %s %s" % [r1.error, " ".join(r1.fitted)]):
		return
	var b: CharacterSave.Sheet = r1.character
	check(Storage.same_stack(b.worn[0], c.worn[0]) and b.worn.slice(1) == none.slice(1) and Storage.same_stack(b.armor, c.armor) and b.hide_hat
		and b.pinned == pin.id and b.gifts == c.gifts, "every one comes back (%s, %s, %s, %s)" % [b.worn[0], b.hide_hat, b.pinned, b.gifts])
	check_eq(JSON.stringify(b.kept), JSON.stringify(c.kept), "and the keys it has no word for, as they were")
	check_eq(unsaved(CharacterSave.encode(b)), unsaved(first), "written again the same text")
	# Into an inventory and out of it; over the wire as a joiner's sheet and back as the host's inventory message.
	var inv: Inventory = Inventory.new()
	inv.worn[3] = ItemStack.new(&"armor_t1", 1, 0)
	b.to_inventory(inv)
	check(Storage.same_stack(inv.piece(Gear.PART_HAT), c.worn[0]) and inv.worn[0] != b.worn[0] and inv.worn.slice(1) == none.slice(1) and inv.hide_hat
		and inv.has_seen(&"hat_t2"), "into an inventory: the hat on its part (a copy), nothing of what was worn there before, hidden, and had")
	var out: CharacterSave.Sheet = CharacterSave.from_inventory("parts", "paladin", inv)
	check(Storage.same_stack(out.worn[0], c.worn[0]) and out.worn[0] != inv.worn[0] and out.hide_hat and out.pinned.is_empty() and out.gifts.is_empty()
		and out.kept.is_empty(), "and out of it; what an inventory does not hold (the recipe on the screen, the gifts, a later build's keys) is Main's to carry")
	var sheet: NetProtocol.SheetMsg = NetProtocol.decode_sheet(NetProtocol.encode_sheet(b))
	check(sheet.ok and Storage.same_stack(sheet.worn[0], c.worn[0]) and sheet.worn.slice(1) == none.slice(1) and sheet.hide_hat
		and Storage.same_stack(sheet.armor, c.armor), "a joiner's sheet carries the six parts and the hidden hat: %s" % sheet.why)
	var hosts: Inventory = Inventory.new()
	sheet.to_sheet().to_inventory(hosts)
	var told: NetProtocol.InventoryState = NetProtocol.decode_inventory(NetProtocol.encode_inventory(hosts, 9))
	var mine: Inventory = Inventory.new()
	mine.worn[2] = ItemStack.new(&"armor_t1", 1, 0)
	if check(told.ok, "the host's inventory message of it reads"):
		SessionClient.take_inventory(mine, told, told.selected)
	var back: CharacterSave.Sheet = CharacterSave.from_inventory("parts", "paladin", mine)
	back.pinned = b.pinned
	back.gifts = b.gifts
	back.kept = b.kept
	check(Storage.same_stack(mine.piece(Gear.PART_HAT), c.worn[0]) and mine.worn.slice(1) == none.slice(1) and mine.hide_hat and mine.has_seen(&"hat_t2"),
		"the client's inventory from the host's message: the hat, hidden, nothing else worn")
	check_eq(unsaved(CharacterSave.encode(back)), unsaved(first), "file -> sheet -> host -> inventory message -> client -> file: the same text")
	# By hand. Version 2 reads the four keys; version 1 does not look at them (the builds that wrote it did not), and keeps what it has no word for.
	var hand: Dictionary = {"format": "evensong-character", "version": 2, "class": "paladin", "slots": [],
		"armor": {"item": "armor_t1", "count": 1}, "worn": {"hat": {"item": "hat_t2", "count": 1, "durability": 5}}, "hide_hat": true,
		"pinned": String(pin.id), "gifts": ["hat", "b_2", "hat"], "later": {"a": 1}}
	var h: CharacterSave.Result = CharacterSave.read(JSON.stringify(hand).to_ascii_buffer())
	check(h.ok() and h.fitted.is_empty() and h.character.worn[0] != null and h.character.worn[0].durability == 5 and h.character.worn.slice(1) == none.slice(1)
		and h.character.hide_hat and h.character.pinned == pin.id and h.character.gifts == PackedStringArray(["hat", "b_2"])
		and JSON.stringify(h.character.kept) == JSON.stringify({"later": {"a": 1}}),
		"a hand-written file: a part left out is nothing worn, a gift named twice is one gift, a key it has no word for is kept: %s %s" % [h.error, h.fitted])
	for empty: Variant in [null, {}]:
		var bare: Dictionary = hand.duplicate(true)
		bare["worn"] = empty
		var bare_r: CharacterSave.Result = CharacterSave.read(JSON.stringify(bare).to_ascii_buffer())
		check(bare_r.ok() and bare_r.fitted.is_empty() and bare_r.character.worn == none, "\"worn\": %s is nothing worn" % JSON.stringify(empty))
	var one: Dictionary = hand.duplicate(true)
	one["version"] = 1
	one["worn"] = "nonsense"
	one["hide_hat"] = "yes"
	one["pinned"] = 3
	one["gifts"] = 7
	var v1: CharacterSave.Result = CharacterSave.read(JSON.stringify(one).to_ascii_buffer())
	if check(v1.ok() and v1.fitted.is_empty() and v1.character.worn == none and not v1.character.hide_hat and v1.character.pinned.is_empty()
			and v1.character.gifts.is_empty() and JSON.stringify(v1.character.kept) == JSON.stringify({"later": {"a": 1}}),
			"a version 1 file: none of the four is read, whatever they say; a key no build had a word for is kept all the same: %s" % v1.error):
		var up: Dictionary = JSON.parse_string(CharacterSave.encode(v1.character).get_string_from_ascii())
		check(_number(up.get("version")) == 2 and JSON.stringify(up.get("worn")) == JSON.stringify(plain_json.get("worn")) and JSON.stringify(up.get("hide_hat")) == "false"
			and not up.has("pinned") and JSON.stringify(up.get("later")) == JSON.stringify({"a": 1.0}), "saved, it is a version 2 file with the four as this build has them")
	# What is fitted with a note, never a refusal: a hat neither hidden nor shown, a recipe this build's paladin may not keep.
	for row: Array in [["hide_hat", "yes"], ["hide_hat", 1], ["hide_hat", null], ["pinned", "no_such_recipe"], ["pinned", String(repair.id)],
			["pinned", String(others.id)], ["pinned", 5], ["pinned", null]]:
		var noted: Dictionary = hand.duplicate(true)
		noted[row[0]] = row[1]
		var n: CharacterSave.Result = CharacterSave.read(JSON.stringify(noted).to_ascii_buffer())
		var key: String = row[0]
		var what: String = "\"%s\": %s" % [key, JSON.stringify(row[1])]
		if check(n.ok() and n.fitted.size() == 1 and n.fitted[0].begins_with(key + " ") and n.character.hide_hat == (key != "hide_hat")
				and n.character.pinned == (pin.id if key != "pinned" else &""), "%s: read without it, with one note (%s %s)" % [what, n.error, n.fitted]):
			var again: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(n.character))
			check(again.ok() and again.fitted.is_empty(), "%s: and what this build writes of it needs no fitting (the save's guard)" % what)
	# What is refused, each with its words.
	var many: Array = []
	for i: int in CharacterSave.GIFTS_MAX + 1:
		many.append("g%d" % i)
	var refusals: Array[Array] = [
		["worn", [], "worn is not an object"], ["worn", "hat", "worn is not an object"],
		["worn", {"ring": null}, "worn has a part 'ring', which this game has not (the top is \"armor\")"],
		["worn", {"armor": null}, "worn has a part 'armor', which this game has not (the top is \"armor\")"],
		["worn", {"hat": {"item": "armor_t1", "count": 1}}, "hat holds armor_t1, which is worn as armor"],
		["worn", {"gloves": {"item": "hat_t2", "count": 1}}, "gloves holds hat_t2, which is worn as hat"],
		["worn", {"cloak": {"item": "sword_t1", "count": 1}}, "cloak holds sword_t1, which is no armour"],
		["worn", {"hat": {"item": "no_such", "count": 1}}, "worn hat: unknown item 'no_such'"],
		["worn", {"hat": 3}, "worn hat is not a stack"],
		["worn", {"hat": {"item": "hat_t2", "count": 1, "rune": 16}}, "worn hat: hat_t2 rune must be a whole number 0..15"],
		["armor", {"item": "hat_t2", "count": 1}, "armor holds hat_t2, which is worn as hat"],
		["armor", {"item": "sword_t1", "count": 1}, "armor holds sword_t1, which is no armour"],
		["gifts", "hat", "gifts is not a list"], ["gifts", null, "gifts is not a list"],
		["gifts", many, "gifts has %d entries, at most %d" % [CharacterSave.GIFTS_MAX + 1, CharacterSave.GIFTS_MAX]],
		["gifts", ["Hat"], "gifts has 'Hat', which is no gift's name (1..32 of a-z, 0-9 and _)"],
		["gifts", [""], "gifts has '', which is no gift's name (1..32 of a-z, 0-9 and _)"],
		["gifts", ["a b"], "gifts has 'a b', which is no gift's name (1..32 of a-z, 0-9 and _)"],
		["gifts", ["hat", 3], "gifts has '3.0', which is no gift's name (1..32 of a-z, 0-9 and _)"],
		["gifts", ["x".repeat(CharacterSave.GIFT_NAME_MAX + 1)], "gifts has '%s', which is no gift's name (1..32 of a-z, 0-9 and _)" % "x".repeat(CharacterSave.GIFT_NAME_MAX)],
	]
	for row: Array in refusals:
		var bad: Dictionary = hand.duplicate(true)
		bad[row[0]] = row[1]
		var got: CharacterSave.Result = CharacterSave.read(JSON.stringify(bad).to_ascii_buffer())
		check_eq([got.character == null, got.error], [true, row[2]], "\"%s\": %s is refused, and says why" % [row[0], JSON.stringify(row[1]).left(60)])
	var old_top: Dictionary = hand.duplicate(true)
	old_top["version"] = 1
	old_top["armor"] = {"item": "hat_t2", "count": 1}
	check_eq(CharacterSave.read(JSON.stringify(old_top).to_ascii_buffer()).error, "armor holds hat_t2, which is worn as hat",
		"a version 1 file with a hat in \"armor\" is refused too (no build that wrote version 1 had one)")
	many.resize(CharacterSave.GIFTS_MAX)
	many[0] = "x".repeat(CharacterSave.GIFT_NAME_MAX)
	var full: Dictionary = hand.duplicate(true)
	full["gifts"] = many
	var full_r: CharacterSave.Result = CharacterSave.read(JSON.stringify(full).to_ascii_buffer())
	check(full_r.ok() and full_r.fitted.is_empty() and full_r.character.gifts.size() == CharacterSave.GIFTS_MAX
		and CharacterSave.read(CharacterSave.encode(full_r.character)).character.gifts == full_r.character.gifts,
		"%d gifts, one with a name of %d letters: the most, read and written back" % [CharacterSave.GIFTS_MAX, CharacterSave.GIFT_NAME_MAX])
	var real: Dictionary = hand.duplicate(true)
	real["worn"] = {"hat": {"item": "armor_t2", "count": 1}}
	check_eq(CharacterSave.read(JSON.stringify(real).to_ascii_buffer()).error, "hat holds armor_t2, which is worn as armor",
		"the silver armour on the head: refused")
	_check_character_kept_keys(hand)


## format-29: the keys of a character's file this build has no word for (docs/design/format.md: a later build's, added after the format was
## frozen). Kept as they are read and written back; all of them or, past CharacterSave.KEPT_MAX_BYTES or with text a file cannot hold,
## none with a note. Whatever was read, the file this build writes of it reads back with nothing fitted (the save's guard) and the same keys.
func _check_character_kept_keys(hand: Dictionary) -> void:
	var base: Dictionary = hand.duplicate(true)
	base.erase("worn")
	base.erase("later")
	var fits: int = CharacterSave.KEPT_MAX_BYTES - "{\"big\":\"\"}".length()
	var cases: Array[Array] = [
		["every kind of value", {"n": 3, "f": 0.25, "s": "words", "t": true, "z": null, "list": [1, [2, {"deep": [3]}]], "obj": {"a": {"b": {"c": -7}}}}, true],
		["a number past 2^32", {"ticks": 9007199254740992}, true],
		["a large and a small number", {"big": 1e21, "small": 1.5e-9, "tenth": 0.1, "half": 4294967296.5}, true],
		["a key that differs from this build's by a capital", {"Worn": {"hat": null}, "GIFTS": ["x"]}, true],
		["a Hangul name and a Hangul word", {"\uae30\ub85d": "\uac00\uc7a5 \ube60\ub978"}, true],
		["a string the size of the most (%d B together)" % CharacterSave.KEPT_MAX_BYTES, {"big": "x".repeat(fits)}, true],
		["one byte more than the most", {"big": "x".repeat(fits + 1)}, false],
		["many keys that together are too much", {"a": "x".repeat(3000), "b": "y".repeat(3000), "c": "z".repeat(3000)}, false],
	]
	# Short as one line, but each number stands behind twenty tabs in the file: it would be over CHARACTER_FILE_MAX_BYTES, and never be saved again.
	var deep: Array = []
	deep.resize(3900)
	deep.fill(0)
	for i: int in 20:
		deep = [deep]
	cases.append(["a list twenty lists deep, larger than a file once it is written", {"deep": deep}, false])
	for row: Array in cases:
		var file: Dictionary = base.duplicate(true)
		var extra: Dictionary = row[1]
		for key: Variant in extra:
			file[key] = extra[key]
		var kept_want: bool = row[2]
		_check_kept(str(row[0]), CharacterSave._ascii(JSON.stringify(file)).to_ascii_buffer(), extra, kept_want)
	# What a JSON file may say that is not plain text or a short number. A letter past U+FFFF (two escapes) is kept as the letter it is. A
	# control character and a number of more digits than this build writes cannot be written back as they are: none of the keys is kept,
	# with a note. (A NUL is the engine's U+FFFD before this build sees it.) Whatever was read, the file written reads back the same.
	for row: Array in [["a letter past U+FFFF", "\"face\": \"\\ud83d\\ude00\"", true], ["a control character", "\"ctl\": \"a\\u0001b\"", false],
			["a number of seventeen digits", "\"pi\": 3.1415926535897931", false], ["a number past what a float writes out", "\"huge\": 1e300", false],
			["a number of fifteen digits", "\"pi\": 3.14159265358979", true]]:
		var raw: String = "{\"format\": \"evensong-character\", \"version\": 2, \"class\": \"paladin\", \"slots\": [], %s, \"keep\": [1, 2]}" % row[1]
		var odd: CharacterSave.Result = CharacterSave.read(raw.to_ascii_buffer())
		if not check(odd.ok(), "%s in a key this build has no word for: the character still opens (%s)" % [row[0], odd.error]):
			continue
		var kept_want: bool = row[2]
		check_eq([odd.character.kept.size(), odd.fitted.size()], [2, 0] if kept_want else [0, 1],
			"%s: %s (%s)" % [row[0], "both such keys kept, no note" if kept_want else "neither kept, one note", odd.fitted])
		var again: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(odd.character))
		check(again.ok() and again.fitted.is_empty() and again.character.kept == odd.character.kept,
			"%s: what this build writes of it reads back the same, nothing fitted (%s %s)" % [row[0], again.error, again.fitted])
		if odd.character.kept.has("face"):
			check_eq(str(odd.character.kept["face"]).unicode_at(0), 0x1f600, "the letter is the one the file named")
	# A sheet whose kept keys name one of this build's own (no file read gives such a sheet: by hand): the build's own value is what is written.
	var own: CharacterSave.Sheet = CharacterSave.Sheet.new()
	own.name = "own"
	own.class_id = "paladin"
	own.kept = {"name": "another", "version": 9, "gifts": ["x"], "pinned": "sword_t1", "later": 4}
	var own_json: Dictionary = JSON.parse_string(CharacterSave.encode(own).get_string_from_ascii())
	check_eq([own_json.get("name"), _number(own_json.get("version")), own_json.get("gifts"), own_json.has("pinned"), _number(own_json.get("later"))],
		["own", CharacterSave.VERSION, [], false, 4], "a kept key with the name of one of this build's is not written over it (nor in its place when it writes none)")
	# Leaving a world takes its place out of the file and leaves a later build's keys where they were (it always did: the whole object is rewritten).
	var placed: Dictionary = base.duplicate(true)
	placed["place"] = {"world": "w", "map": 1}
	placed["records"] = {"leader": [1200, 4294967295]}
	var left: PackedByteArray = CharacterSave.without_world(JSON.stringify(placed).to_ascii_buffer(), "w")
	var left_r: CharacterSave.Result = CharacterSave.read(left)
	check(left_r.ok() and left_r.fitted.is_empty() and left_r.character.place_world.is_empty()
		and JSON.stringify(left_r.character.kept) == JSON.stringify({"records": {"leader": [1200, 4294967295]}})
		and left.get_string_from_ascii().contains("4294967295") and not left.get_string_from_ascii().contains("4294967295."),
		"a character taken out of a world keeps a later build's keys, its whole numbers whole")


## One file with keys this build has no word for (`extra`): kept or (`kept_want` false) none of them with one note; the character opens either
## way, and the file this build writes of it reads back with nothing fitted and the same keys, twice the same text.
func _check_kept(what: String, bytes: PackedByteArray, extra: Dictionary, kept_want: bool) -> void:
	var r: CharacterSave.Result = CharacterSave.read(bytes)
	if not check(r.ok(), "%s: the character opens (%s)" % [what, r.error]):
		return
	if kept_want:
		check(r.fitted.is_empty() and r.character.kept == extra, "%s: kept as read, without a note (%s)" % [what, r.fitted])
	else:
		check(r.character.kept.is_empty() and r.fitted.size() == 1 and r.fitted[0].begins_with("%d keys this game does not know (" % extra.size())
			and r.fitted[0].length() < 300, "%s: none is kept, and one note says so (%s)" % [what, r.fitted])
	var first: PackedByteArray = CharacterSave.encode(r.character)
	var again: CharacterSave.Result = CharacterSave.read(first)
	check(again.ok() and again.fitted.is_empty() and again.character.kept == r.character.kept
		and unsaved(CharacterSave.encode(again.character)) == unsaved(first) and first.size() <= Config.CHARACTER_FILE_MAX_BYTES,
		"%s: what this build writes of it reads back the same with nothing fitted, and is written the same again (%s %s)" % [what, again.error, again.fitted])


## format-29: a character file of version 2: a piece's rune, second element and tempered uses in a slot and on the worn armour are written,
## read back and written the same again; what is out of range is refused or (tempered uses past the most) cut with a note; a version 1 file is
## read without them; versions 0 and 3 are refused.
func _check_character_marks() -> void:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "marks"
	c.class_id = "paladin"
	c.stacks[0] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 7)
	c.stacks[0].rune = 15
	c.stacks[0].element2 = 3
	c.stacks[0].tempered = Config.HAMMER_KEEPS
	c.stacks[1] = ItemStack.new(ItemDB.MONEY, 30, ItemDB.Grade.NONE)
	c.stacks[2] = ItemStack.new(&"bow_t1", 1, ItemDB.Grade.NONE)
	c.stacks[2].element2 = 1
	c.stacks[3] = ItemStack.new(&"pickaxe_t1", 1, ItemDB.Grade.NONE, 0)
	c.stacks[3].tempered = 1
	c.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 12)
	c.armor.rune = 3
	c.armor.tempered = 2
	var first: PackedByteArray = CharacterSave.encode(c)
	var json: Dictionary = JSON.parse_string(first.get_string_from_ascii())
	var slots: Array = json["slots"]
	var sword: Dictionary = slots[0]
	var money: Dictionary = slots[1]
	var bow: Dictionary = slots[2]
	var armor: Dictionary = json["armor"]
	var version: float = json["version"]
	check(roundi(version) == 2 and CharacterSave.VERSION == 2 and CharacterSave.VERSION_MIN == 1, "a character is written as version 2 (1 is still read)")
	check(_number(sword.get("rune")) == 15 and str(sword.get("element2")) == "earth" and _number(sword.get("tempered")) == Config.HAMMER_KEEPS,
		"the sword's \"rune\": 15, \"element2\": \"earth\", \"tempered\": %d (%s)" % [Config.HAMMER_KEEPS, JSON.stringify(sword)])
	check(str(bow.get("element2")) == "fire" and not bow.has("rune") and not bow.has("tempered") and not money.has("rune") and not money.has("element2")
		and not money.has("tempered") and not first.get_string_from_ascii().contains("\"element\""), "a key only where there is one; never \"element\"")
	check(_number(armor.get("rune")) == 3 and _number(armor.get("tempered")) == 2 and not armor.has("element2"), "the worn armour's too")
	var r: CharacterSave.Result = CharacterSave.read(first)
	if not check(r.ok() and r.fitted.is_empty(), "it reads with nothing fitted: %s %s" % [r.error, " ".join(r.fitted)]):
		return
	var b: CharacterSave.Sheet = r.character
	var same: bool = Storage.same_stack(b.armor, c.armor)
	for i: int in Config.INVENTORY_SLOTS:
		same = same and Storage.same_stack(b.stacks[i], c.stacks[i])
	check(same and b.stacks[0].rune == 15 and b.stacks[0].element2 == 3 and b.stacks[0].tempered == Config.HAMMER_KEEPS and b.stacks[0].durability == 7
		and b.stacks[2].element2 == 1 and b.stacks[3].tempered == 1 and b.armor.rune == 3 and b.armor.tempered == 2 and b.armor.durability == 12,
		"every cell comes back, in the bag and on the worn piece (%s | %s)" % [marked_in(b.stacks), b.armor])
	check_eq(unsaved(CharacterSave.encode(b)), unsaved(first), "written again the same text")
	var inv: Inventory = Inventory.new()
	b.to_inventory(inv)
	var again: CharacterSave.Sheet = CharacterSave.from_inventory("marks", "paladin", inv)
	check(Storage.same_stack(inv.stack_at(0), c.stacks[0]) and Storage.same_stack(inv.armor, c.armor) and Storage.same_stack(again.stacks[0], c.stacks[0])
		and Storage.same_stack(again.armor, c.armor) and Storage.same_stack(again.stacks[3], c.stacks[3]), "into an inventory and out of it: kept")
	# By hand: version 2 reads the keys, version 1 does not look at them.
	var hand: Dictionary = {"format": "evensong-character", "version": 2, "class": "miner",
		"slots": [{"item": "sword_t1", "count": 1, "durability": 7, "rune": 4, "element2": "ice", "tempered": 3}, {"item": "money", "count": 5, "rune": 0, "tempered": 0}],
		"armor": {"item": "armor_t1", "count": 1, "tempered": Config.HAMMER_KEEPS}}
	var h: CharacterSave.Result = CharacterSave.read(JSON.stringify(hand).to_ascii_buffer())
	check(h.ok() and h.fitted.is_empty() and h.character.stacks[0].rune == 4 and h.character.stacks[0].element2 == 2 and h.character.stacks[0].tempered == 3
		and not h.character.stacks[1].marked() and h.character.armor.tempered == Config.HAMMER_KEEPS and h.character.armor.rune == 0,
		"a hand-written version 2 file reads (a 0 says none): %s" % h.error)
	# review: a written 0 is "none" on a piece that wears too (the money above has both), and the next save writes no key for it.
	var zero: Dictionary = hand.duplicate(true)
	var zero_slots: Array = zero["slots"]
	var zero_sword: Dictionary = zero_slots[0]
	zero_sword["rune"] = 0
	zero_sword["tempered"] = 0
	zero_sword.erase("element2")
	var z: CharacterSave.Result = CharacterSave.read(JSON.stringify(zero).to_ascii_buffer())
	if check(z.ok() and z.fitted.is_empty() and not z.character.stacks[0].marked() and z.character.stacks[0].durability == 7,
			"\"rune\": 0 and \"tempered\": 0 on the sword read as none, nothing fitted: %s" % z.error):
		var z_json: Dictionary = JSON.parse_string(CharacterSave.encode(z.character).get_string_from_ascii())
		var z_slots: Array = z_json["slots"]
		var z_sword: Dictionary = z_slots[0]
		check(not z_sword.has("rune") and not z_sword.has("tempered") and not z_sword.has("element2"), "and are not written again (%s)" % JSON.stringify(z_sword))
	for row: Array in [["rune", 16, "slot 1: sword_t1 rune must be a whole number 0..15"], ["rune", -1, "slot 1: sword_t1 rune must be a whole number 0..15"],
			["tempered", -1, "slot 1: sword_t1 tempered must be a whole number 0..%d" % Config.HAMMER_KEEPS],
			["element2", "", "slot 1: sword_t1 element2 must be one of fire, ice, earth"], ["element2", null, "slot 1: sword_t1 element2 must be one of fire, ice, earth"]]:
		var worded: Dictionary = hand.duplicate(true)
		var worded_slots: Array = worded["slots"]
		var worded_sword: Dictionary = worded_slots[0]
		worded_sword[row[0]] = row[1]
		check_eq(CharacterSave.read(JSON.stringify(worded).to_ascii_buffer()).error, row[2], "the sword's %s = %s: the refusal says what may stand there (a 0 may)" % [
			row[0], JSON.stringify(row[1])])
	var one: Dictionary = hand.duplicate(true)
	one["version"] = 1
	var one_slots: Array = one["slots"]
	var one_sword: Dictionary = one_slots[0]
	var one_money: Dictionary = one_slots[1]
	one_sword["rune"] = 99
	one_sword["element"] = "fire"
	one_sword["tempered"] = -4
	one_money["element2"] = "water"
	var v1: CharacterSave.Result = CharacterSave.read(JSON.stringify(one).to_ascii_buffer())
	check(v1.ok() and v1.fitted.is_empty() and not v1.character.stacks[0].marked() and not v1.character.stacks[1].marked() and not v1.character.armor.marked()
		and v1.character.stacks[0].durability == 7, "a version 1 file: none of the new keys is read, whatever they say (as the builds that wrote it): %s" % v1.error)
	var refused: Array[Array] = []
	for row: Array in [["rune", 16], ["rune", -1], ["rune", 1.5], ["rune", "3"], ["rune", null], ["element2", "water"], ["element2", 2], ["element2", ""],
			["element2", null], ["tempered", -1], ["tempered", 1.5], ["tempered", "x"], ["element", "fire"], ["element", null]]:
		var d: Dictionary = hand.duplicate(true)
		var d_slots: Array = d["slots"]
		var d_sword: Dictionary = d_slots[0]
		d_sword[row[0]] = row[1]
		refused.append(["the sword's %s = %s" % [row[0], JSON.stringify(row[1])], d])
	for row: Array in [["rune", 1], ["element2", "fire"], ["tempered", 1], ["element", "ice"]]:
		var d: Dictionary = hand.duplicate(true)
		var d_slots: Array = d["slots"]
		var d_money: Dictionary = d_slots[1]
		d_money[row[0]] = row[1]
		refused.append(["money's %s = %s (it does not wear)" % [row[0], JSON.stringify(row[1])], d])
	var bad_armor: Dictionary = hand.duplicate(true)
	var worn: Dictionary = bad_armor["armor"]
	worn["rune"] = 16
	refused.append(["the armour's rune = 16", bad_armor])
	for v: Variant in [0, 3]:
		var d: Dictionary = hand.duplicate(true)
		d["version"] = v
		refused.append(["version = %s" % v, d])
	for row: Array in refused:
		var got: CharacterSave.Result = CharacterSave.read(JSON.stringify(row[1]).to_ascii_buffer())
		check(not got.ok() and got.character == null, "character file, %s: refused (%s)" % [row[0], got.error])
	var newer: Dictionary = hand.duplicate(true)
	newer["version"] = 3
	check_eq(CharacterSave.read(JSON.stringify(newer).to_ascii_buffer()).error, "character file version 3, this game reads 1 to 2", "the reason names the versions it reads")
	var over: Dictionary = hand.duplicate(true)
	var over_slots: Array = over["slots"]
	var over_sword: Dictionary = over_slots[0]
	over_sword["tempered"] = Config.HAMMER_KEEPS + 5
	var o: CharacterSave.Result = CharacterSave.read(JSON.stringify(over).to_ascii_buffer())
	check(o.ok() and o.character.stacks[0].tempered == Config.HAMMER_KEEPS and o.character.stacks[0].rune == 4
		and o.fitted == PackedStringArray(["slot 1: sword_t1 tempered %d cut to the most (%d)" % [Config.HAMMER_KEEPS + 5, Config.HAMMER_KEEPS]]),
		"more tempered uses than the most: cut, noted (%s %s)" % [o.error, " ".join(o.fitted)])
	check(o.ok() and CharacterSave.read(CharacterSave.encode(o.character)).fitted.is_empty(), "written again it reads exactly")
	note("format-29: character version 2: %d refusals of a piece's keys and of versions 0 and 3" % refused.size())


## M13 review: the committed fixture files (FIXTURE_WORLD, FIXTURE_CHARACTER: what M13's build wrote) read exactly, nothing fitted. A change
## that would read them otherwise fails here: then FORMAT_VERSION goes up with a migration for the files people have.
func _check_fixture() -> void:
	var s: WorldSave.Saved = WorldSave.read(FileAccess.get_file_as_bytes(FIXTURE_WORLD))
	if not check(s.ok() and only_his_goods(s), "the fixture world (%s) reads exactly, but for his new goods: %s %s" % [FIXTURE_WORLD, s.error, " ".join(s.fitted)]):
		return
	var fs: WorldData = s.maps[Config.MAP_SURFACE]
	check(s.world_seed == SEED and s.ticks == PLAY_TICKS and s.prayers == 4 and s.deaths == 2, "its META (seed, age, prayers, deaths)")
	check(fs.progress.altar_tier == 1 and fs.collection.count() == 3 and fs.collection.kills >= 5, "its tier and collection")
	check(fs.held_chests().size() == 1 and fs.drops.size() >= 2 and fs.shop != null, "its chest, drops (%d) and shop" % fs.drops.size())
	check(Element.CRYSTALS.all(func(id: StringName) -> bool: return fs.shop.left_of(id) == Shop.offer_of(id).cap), "● R116: an old world's merchant has his crystals at once")
	check(s.herd != null and s.herd.creatures.size() >= 3 and not s.herd.waiting.is_empty(), "its herd and a death waiting")
	check(s.boss != null and s.boss.state == WorldSave.BOSS_ASLEEP and s.boss.hits.size() >= 2 and s.boss.hits[0] == 4, "its sleeping boss")
	var knives: bool = true
	for m: int in s.arenas:
		for h: WorldSave.HereticRecord in s.arenas[m].heretics:
			knives = knives and h.kind == HereticSim.KNIFE and not h.elite
	check(s.clock == Config.DAY_START_TICKS and knives, "2-3: a file from before the clock opens in the morning, its heretics knives")
	var b: Rig = Rig.loaded(s)
	b.step(10)
	check(WorldSave.read(b.capture()).ok(), "it plays and saves")
	var c: CharacterSave.Result = CharacterSave.read(FileAccess.get_file_as_bytes(FIXTURE_CHARACTER))
	check(c.ok() and c.fitted.is_empty(), "the fixture character reads exactly: %s %s" % [c.error, " ".join(c.fitted)])
	if c.ok():
		check_eq(CharacterSave.encode(c.character).slice(0, 40), CharacterSave.encode(fixture_character()).slice(0, 40), "its head")
		check(c.character.describe() == fixture_character().describe() and str(c.character.stacks) == str(fixture_character().stacks),
			"its class, slots, money, armour and seen as written")


## Whether `st` is `count` of `id` at `grade` with `durability` points left (0 for an item that does not wear).
static func stack_is(st: ItemStack, id: StringName, count: int, grade: int, durability: int) -> bool:
	return st != null and st.id == id and st.count == count and st.grade == grade and st.durability == durability


## What of `rows` ([item, count, grade, durability] per slot, null = empty) `slots` does not hold, as "slot: what is there".
static func stacks_wrong(slots: Array[ItemStack], rows: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	if slots.size() != rows.size():
		out.append("%d slots, not %d" % [slots.size(), rows.size()])
	for i: int in mini(slots.size(), rows.size()):
		if rows[i] == null:
			if slots[i] != null:
				out.append("%d: %s" % [i, slots[i]])
			continue
		var row: Array = rows[i]
		var id: StringName = row[0]
		var count: int = row[1]
		var grade: int = row[2]
		var durability: int = row[3]
		if not stack_is(slots[i], id, count, grade, durability):
			out.append("%d: %s" % [i, slots[i]])
	return out


## format-29: the world (format 6) and the character (version 1) of the build before the wider formats (R114_WORLD, R114_CHARACTER) read
## exactly (nothing fitted but the merchant's crystals, ● R116) and hold what that build put there: two full chests (gear with an element whole, worn and broken, worn plain gear,
## the dusts, full stacks), a bow with an element and a death bag on the ground, five collection rows that are not the first five and twelve
## kills, the altar at tier 2, both bosses dead (dead records: nothing here is a boss called and not yet killed), day 3 with two villagers
## served, a second dungeon; the character a sword with fire on it, armour with earth on it put on, its colours and the bag it has not been
## told of. The numbers are the files' own (durability in points), so they stay true whatever format this build writes.
func _check_r114() -> void:
	var none: int = ItemDB.Grade.NONE
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(R114_WORLD)
	check(bytes.size() > WorldSave.HEADER_BYTES and bytes.slice(0, 4) == WorldSave.MAGIC and bytes.decode_u16(4) == 6, "r114: a world file of format 6")
	var s: WorldSave.Saved = WorldSave.read(bytes)
	if not check(s.ok() and only_his_goods(s), "r114: the world reads exactly, but for the merchant's new goods: %s %s" % [s.error, " ".join(s.fitted)]):
		return
	check(s.name == "r114" and s.world_seed == 114 and s.ticks == 741 and s.prayers == 3 and s.deaths == 1 and s.clock == 30120 and s.protocol == 28,
		"r114: its META and clock (ticks %d, clock %d, protocol %d)" % [s.ticks, s.clock, s.protocol])
	var hashes: Dictionary[int, String] = {Config.MAP_SURFACE: "bca810dfc1ebd8e9972aad153193f40d", Config.MAP_DUNGEON: "95227952dbbc22e5aafec00e80248219",
		Config.MAP_DUNGEON2: "42f6e7d2448366d6ac82bef550c1b0f4"}
	check_eq(s.maps.size(), 3, "r114: the surface and both dungeons")
	for m: int in hashes:
		if check(s.maps.has(m), "r114: map %d is there" % m):
			check(s.hashes[m] == s.maps[m].content_hash() and hash_as_saved(s.maps[m]) == hashes[m], "r114: map %d hashes as its file says (%s)" % [m, hash_as_saved(s.maps[m])])
	if not s.maps.has(Config.MAP_SURFACE):
		return
	var fs: WorldData = s.maps[Config.MAP_SURFACE]
	check(Village.kind_of(fs) == Village.Kind.OAK and fs.altar_rect == Rect2i(62, 46, 3, 3) and s.last_altar[Config.MAP_SURFACE] == fs.altar_rect,
		"r114: the oak village, its altar at home")
	# The world's progress and its bosses.
	var p: WorldProgress = fs.progress
	check(p.altar_tier == 2 and p.boss_defeated and p.boss2_defeated, "r114: tier 2, both bosses defeated (%s)" % p.describe())
	check(p.day == 3 and p.day_tier == 2 and p.served == ([&"miller", &"farmer"] as Array[StringName]), "r114: day 3, the miller and the farmer served (%s)" % [p.served])
	check(s.boss != null and s.boss.state == WorldSave.BOSS_DEAD and s.boss.hits == PackedInt32Array([0, 9, 3, 0])
		and s.boss.fallen == ([false, true, false, false] as Array[bool]), "r114: the leader's record is a dead one, a pillar fallen and one cracked")
	check(s.boss2 != null and s.boss2.state == WorldSave.BOSS_DEAD and s.boss2.hits.size() == 4, "r114: the saint's record is a dead one")
	# The collection: rows 0, 1, 4, 6 and 7 of the table, not 2, 3 and 5.
	var col: Collection = fs.collection
	var rows: PackedStringArray = []
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var id: StringName = row["id"]
		if col.has(id):
			rows.append(String(id))
	check_eq(",".join(rows), "hunt_hare,hunt_deer,take_ash_owl,first_rare_essence,hunted_ten", "r114: its collection rows")
	check(col.count() == 5 and col.kills == 12, "r114: five rows, twelve kills (%d, %d)" % [col.count(), col.kills])
	# The chests: both full.
	var chests: Dictionary[Vector2i, Array] = {
		Vector2i(58, 39): [[&"sword_t2_fire", 1, none, 160], [&"bow_t1_ice", 1, none, 77], [&"holy_light_t2_earth", 1, none, 1], [&"pickaxe_t1_fire", 1, none, 120],
			[&"sickle_t2_ice", 1, none, 159], [&"armor_t1_earth", 1, none, 64], [&"armor_rare_fire", 1, none, 140], [&"armor_t2_ice", 1, none, 0],
			[&"sword_t1", 1, none, 41], [&"pickaxe_t2", 1, none, 9], [&"armor_t2", 1, none, 1], [&"bow_t2", 1, none, 0],
			[&"dust_fire", 10, none, 0], [&"dust_ice", 3, none, 0], [&"dust_earth", 7, none, 0], [&"crystal_fire", 5, none, 0]],
		Vector2i(54, 43): [[&"wild_healing", 5, ItemDB.Grade.FINE, 0], [&"ingot_copper", 3, none, 0], [&"log", 99, none, 0], [ItemDB.MONEY, 250, none, 0],
			[&"sword_t1_earth", 1, none, 1], [&"bow_t2_fire", 1, none, 160], [&"holy_light_t1_ice", 1, none, 60], [&"pickaxe_t2_earth", 1, none, 159],
			[&"sickle_t1_fire", 1, none, 120], [&"armor_t2_earth", 1, none, 65], [&"armor_rare_ice", 1, none, 139], [&"dust_earth", 10, none, 0],
			[&"dust_fire", 1, none, 0], [&"potion_healing", 10, ItemDB.Grade.COMMON, 0], [&"crystal_earth", 99, none, 0], [&"holy_water", 10, none, 0]]}
	check_eq(fs.held_chests(), [Vector2i(58, 39), Vector2i(54, 43)] as Array[Vector2i], "r114: two chests hold something")
	for at: Vector2i in chests:
		var chest: WorldData.Chest = fs.chest_at(at)
		if check(chest != null, "r114: the chest at %s" % at):
			var wrong: PackedStringArray = stacks_wrong(chest.slots, chests[at])
			check(wrong.is_empty(), "r114: the chest at %s holds its sixteen stacks (not: %s)" % [at, ", ".join(wrong)])
	# The ground: the bow, the bag with its seven stacks, four hides of the herd's dead.
	var bag: Vector2i = Vector2i(63, 56)
	check_eq(fs.footprints(WorldData.PLACEABLE_BAG), [Rect2i(bag, Vector2i.ONE)] as Array[Rect2i], "r114: one death bag")
	var in_bag: PackedStringArray = []
	for drop: WorldData.Drop in fs.drops_at(bag):
		in_bag.append("%s x%d" % [drop.item, drop.count])
	check_eq(", ".join(in_bag), "stone_a x2, log x2, rare_essence x1, money x9, stone_a x3, dust_ice x4, crystal_ice x2", "r114: what the bag holds")
	var bows: Array[WorldData.Drop] = fs.drops_at(bag + Vector2i(-1, 0))
	check(bows.size() == 1 and bows[0].item == &"bow_t1_fire" and bows[0].count == 1 and bows[0].grade == none, "r114: a bow with fire on it lies beside the bag")
	var hides: int = 0
	for id: int in fs.drops:
		hides += 1 if fs.drops[id].item == &"hide_worn" else 0
	check(fs.drops.size() == 12 and hides == 4 and fs.drop_serial == 13,
		"r114: twelve drops, four of them hides, the next drop id 13 (%d, %d, %d)" % [fs.drops.size(), hides, fs.drop_serial])
	# What stands and lives: the heretics by kind, the herd, the spread, the fields, the trees.
	var folk: Dictionary[int, String] = {Config.MAP_SURFACE: "knife", Config.MAP_DUNGEON: "crossbow firebomb+", Config.MAP_DUNGEON2: "firebomb flagellant+"}
	for m: int in folk:
		var kinds: PackedStringArray = []
		if s.arenas.has(m):
			for h: WorldSave.HereticRecord in s.arenas[m].heretics:
				kinds.append("%s%s" % [h.kind, "+" if h.elite else ""])
		check_eq(" ".join(kinds), folk[m], "r114: map %d's heretics (+ an elite)" % m)
	check(s.herd != null and s.herd.creatures.size() == 9 and s.herd.waiting.size() == 4, "r114: nine creatures, four deaths waiting")
	check(s.spread != null and s.spread.sources.size() == 5, "r114: the spread's five sources")
	check(s.farms[Config.MAP_SURFACE].plots.size() == 2 and s.forests[Config.MAP_SURFACE].hits.size() == 1 and s.forests[Config.MAP_SURFACE].regrow.size() == 1,
		"r114: two crops, a tree chopped, a stump growing back")
	check(fs.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_CIRCLE) > 0 and fs.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_RELIC) > 0,
		"r114: a magic circle and a relic bench stand")
	# Written again by this build (the maps and the world's own sections, no sims), it is the same world.
	var live: WorldSave.Live = WorldSave.Live.new()
	live.name = s.name
	live.maps = s.maps
	live.last_altar = s.last_altar
	live.ticks = s.ticks
	live.deaths = s.deaths
	live.prayers = s.prayers
	live.clock = s.clock
	live.spread = s.spread
	live.boss2 = s.boss2
	var again: WorldSave.Saved = WorldSave.read(WorldSave.capture(live))
	if check(again.ok() and again.fitted.is_empty(), "r114: written again by this build it reads: %s %s" % [again.error, " ".join(again.fitted)]):
		var gs: WorldData = again.maps[Config.MAP_SURFACE]
		var same: bool = again.maps.size() == 3 and gs.collection.bits() == col.bits() and gs.collection.kills == 12 and gs.drops.size() == 12
		for m: int in hashes:
			same = same and again.maps.has(m) and hash_as_saved(again.maps[m]) == hashes[m]
		for at: Vector2i in chests:
			same = same and gs.chest_at(at) != null and stacks_wrong(gs.chest_at(at).slots, chests[at]).is_empty()
		check(same, "r114: and holds the same maps, chests, drops and collection")
		check(gs.progress.altar_tier == 2 and gs.progress.boss_defeated and gs.progress.boss2_defeated and gs.progress.day == 3 and gs.progress.day_tier == 2
			and gs.progress.served == p.served and again.boss2 != null and again.boss2.state == WorldSave.BOSS_DEAD, "r114: the same progress, day and saint")
	# The character.
	var text: String = FileAccess.get_file_as_string(R114_CHARACTER)
	var json: Dictionary = JSON.parse_string(text)
	var version: float = json.get("version", 0.0)
	check(roundi(version) == 1 and str(json.get("format", "")) == CharacterSave.FORMAT, "r114: a character file of version 1")
	var c: CharacterSave.Result = CharacterSave.read(text.to_utf8_buffer())
	if not check(c.ok() and c.fitted.is_empty(), "r114: the character reads exactly: %s %s" % [c.error, " ".join(c.fitted)]):
		return
	var sheet: CharacterSave.Sheet = c.character
	check(sheet.name == "r114" and sheet.class_id == "paladin" and sheet.selected == 2 and sheet.hair == 2 and sheet.outfit == 3 and sheet.hp == Config.PLAYER_HP_MAX,
		"r114: a paladin, slot 3 in hand, its colours")
	var bag_rows: Array = [[&"stone_a", 2, none, 0], [&"log", 2, none, 0], [&"sword_t2_fire", 1, none, 133], [ItemDB.MONEY, 10, none, 0], [&"stone_a", 3, none, 0],
		[&"dust_ice", 4, none, 0], null, [&"sword", 1, none, 0], [&"crystal_ice", 3, none, 0], [ItemDB.MONEY, 137, none, 0],
		[&"wild_healing", 3, ItemDB.Grade.FINE, 0], [&"dust_fire", 4, none, 0], [&"rare_essence", 1, none, 0], [&"pickaxe_t1", 1, none, 41]]
	bag_rows.resize(Config.INVENTORY_SLOTS)
	var wrong_slots: PackedStringArray = stacks_wrong(sheet.stacks, bag_rows)
	check(wrong_slots.is_empty(), "r114: its slots: a sword with fire on it, worn (not: %s)" % ", ".join(wrong_slots))
	check(stack_is(sheet.armor, &"armor_t2_earth", 1, none, 77), "r114: armour with earth on it put on, worn (%s)" % sheet.armor)
	check(sheet.seen.size() == 50 and sheet.seen.has(&"sword_t2_fire") and sheet.seen.has(&"armor_t2_earth") and sheet.seen.has(&"dust_earth")
		and sheet.seen.has(Config.SAINT_RELIC), "r114: the fifty items it has held (%d)" % sheet.seen.size())
	check(sheet.bag_world == "r114" and sheet.bag_map == Config.MAP_SURFACE and sheet.bag_cell == bag, "r114: the bag it has not been told of is the world's")
	var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(sheet))
	check(back.ok() and back.fitted.is_empty() and back.character.describe() == sheet.describe() and stacks_wrong(back.character.stacks, bag_rows).is_empty()
		and stack_is(back.character.armor, &"armor_t2_earth", 1, none, 77) and back.character.seen == sheet.seen and back.character.hair == 2
		and back.character.outfit == 3 and back.character.bag_cell == bag, "r114: written again by this build it is the same character: %s" % back.error)


## The fixture's character: a miner with money, fine herbs, a worn sword, worn armour, the relic.
static func fixture_character() -> CharacterSave.Sheet:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "fixture"
	c.class_id = "miner"
	c.selected = 2
	c.stacks[0] = ItemStack.new(ItemDB.MONEY, 137, ItemDB.Grade.NONE)
	c.stacks[1] = ItemStack.new(&"wild_healing", 3, ItemDB.Grade.FINE)
	c.stacks[2] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 41)
	c.stacks[5] = ItemStack.new(Config.BOSS_RELIC, 1, ItemDB.Grade.NONE)
	c.stacks[Config.START_WEAPON_SLOT] = ItemStack.new(Combat.class_weapon("miner"), 1, ItemDB.Grade.NONE)
	c.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 23)
	c.seen.assign([Config.BOSS_RELIC, &"armor_t1", ItemDB.MONEY, &"sword_t1", &"wild_healing", Combat.class_weapon("miner")])
	return c


## The character file: what a hand may change (what is left out, a byte order mark, other keys, unknown ids in seen) and what is refused
## (broken text, the wrong header, impossible stacks, wrong types) without an engine error; the backup when the file does not load.
func _check_character_file() -> void:
	var good: Dictionary = {"format": "evensong-character", "version": 1, "name": "x", "class": "miner", "selected": 2,
		"slots": [{"item": "money", "count": 250, "grade": "none"}, null, {"item": "wild_healing", "count": 3, "grade": "fine"},
		{"item": "sword_t1", "count": 1, "grade": "none", "durability": 7}], "armor": {"item": "armor_t1", "count": 1, "durability": 12},
		"seen": ["money", "no_such_item", "sword_t1"], "note": "a friend's note"}
	var r: CharacterSave.Result = CharacterSave.read(JSON.stringify(good).to_ascii_buffer())
	if not check(r.ok(), "a hand-written character reads: %s" % r.error):
		return
	var c: CharacterSave.Sheet = r.character
	check(c.class_id == "miner" and c.selected == 2 and c.stacks.size() == Config.INVENTORY_SLOTS, "its class, selected slot, 24 slots")
	check(c.stacks[0] != null and c.stacks[0].id == ItemDB.MONEY and c.stacks[0].count == 250 and c.money() == 250, "a full stack of money")
	check(c.stacks[1] == null and c.stacks[4] == null and c.stacks[23] == null, "null and the slots not written are empty")
	check(c.stacks[2] != null and c.stacks[2].grade == ItemDB.Grade.FINE, "a fine herb")
	check(c.stacks[3] != null and c.stacks[3].durability == 7, "a worn sword")
	check(c.armor != null and c.armor.durability == 12, "the worn armour")
	var want_seen: Array[StringName] = [&"money", &"sword_t1"]
	check_eq(c.seen, want_seen, "seen: the unknown id skipped")
	var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
	check(back.ok() and back.character.describe() == c.describe() and str(back.character.stacks) == str(c.stacks), "it writes back the same")
	var lenient: Dictionary = {"format": "evensong-character", "version": 1, "class": "cleric",
		"slots": [{"item": "wild_buff", "count": 2}, {"item": "pickaxe_t1", "count": 1}]}
	var l: CharacterSave.Result = CharacterSave.read(JSON.stringify(lenient).to_ascii_buffer())
	check(l.ok() and l.character.stacks[0].grade == ItemDB.Grade.COMMON and l.character.selected == 0 and l.character.armor == null,
		"left out: the item's default grade, slot 0 selected, no armour: %s" % l.error)
	check(l.ok() and l.character.stacks[1].durability == ItemDB.get_def(&"pickaxe_t1").durability, "left out: full durability")
	var bom: PackedByteArray = PackedByteArray([0xEF, 0xBB, 0xBF])
	bom.append_array(JSON.stringify(good, "\t").to_ascii_buffer())
	check(CharacterSave.read(bom).ok(), "a UTF-8 byte order mark in front is skipped")
	var refused: Array[Array] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 17
	var junk: PackedByteArray = PackedByteArray()
	for i: int in 64:
		junk.append(rng.randi_range(0, 255))
	var text: String = JSON.stringify(good)
	refused.append(["empty", PackedByteArray()])
	refused.append(["random bytes", junk])
	refused.append(["cut short", text.left(text.length() / 2).to_ascii_buffer()])
	refused.append(["a non-ASCII byte", text.replace("\"x\"", "\"é\"").to_utf8_buffer()])
	refused.append(["a list, not an object", "[1, 2]".to_ascii_buffer()])
	refused.append(["nested too deep", ("[".repeat(5000) + "]".repeat(5000)).to_ascii_buffer()])
	refused.append(["larger than the limit", (text.left(text.length() - 1) + "," + "\"pad\": \"%s\"}" % " ".repeat(Config.CHARACTER_FILE_MAX_BYTES)).to_ascii_buffer()])
	for row: Array in [["format", "evensong-world"], ["format", 1], ["version", 0], ["version", 3], ["version", "1"], ["version", 1.5], ["class", "wizard"],
			["class", null], ["selected", 8], ["selected", -1], ["selected", "2"], ["slots", {}], ["slots", "x"], ["seen", "x"], ["armor", 5],
			["armor", {"item": "sword_t1", "count": 1}], ["armor", {"item": "armor_t1", "count": 1, "durability": -3}]]:
		var key: String = row[0]
		var d: Dictionary = good.duplicate(true)
		d[key] = row[1]
		refused.append(["%s = %s" % [key, JSON.stringify(row[1])], JSON.stringify(d).to_ascii_buffer()])
	var no_class: Dictionary = good.duplicate(true)
	no_class.erase("class")
	refused.append(["no class", JSON.stringify(no_class).to_ascii_buffer()])
	refused.append(["slots misspelt", JSON.stringify(good).replace("\"slots\"", "\"slott\"").to_ascii_buffer()])
	for row: Array in [["item", "no_such_item"], ["item", 7], ["count", 0], ["count", 1.5], ["count", "3"], ["count", -1],
			["grade", "fine"], ["grade", "epic"], ["grade", 1]]:
		var key: String = row[0]
		var d: Dictionary = good.duplicate(true)
		var slots: Array = d["slots"]
		var money: Dictionary = slots[0]
		money[key] = row[1]
		refused.append(["money's %s = %s" % [key, JSON.stringify(row[1])], JSON.stringify(d).to_ascii_buffer()])
	var huge: Dictionary = good.duplicate(true)
	var huge_slots: Array = huge["slots"]
	var huge_money: Dictionary = huge_slots[0]
	huge_money["count"] = 777777
	refused.append(["a count of 1e400 (infinite)", JSON.stringify(huge).replace("777777", "1e400").to_ascii_buffer()])
	for v: Variant in [-1, 2.5]:
		var d: Dictionary = good.duplicate(true)
		var slots: Array = d["slots"]
		var sword: Dictionary = slots[3]
		sword["durability"] = v
		refused.append(["the sword's durability = %s" % JSON.stringify(v), JSON.stringify(d).to_ascii_buffer()])
	var stack_not: Dictionary = good.duplicate(true)
	var stack_slots: Array = stack_not["slots"]
	stack_slots[1] = 5
	refused.append(["a slot that is no stack", JSON.stringify(stack_not).to_ascii_buffer()])
	var many: Dictionary = good.duplicate(true)
	var many_slots: Array = many["slots"]
	while many_slots.size() <= Config.INVENTORY_SLOTS:
		many_slots.append(null)
	refused.append(["%d slots" % many_slots.size(), JSON.stringify(many).to_ascii_buffer()])
	for row: Array in refused:
		var label: String = row[0]
		var b: PackedByteArray = row[1]
		var got: CharacterSave.Result = CharacterSave.read(b)
		check(not got.ok() and got.character == null, "character file %s: refused (%s)" % [label, got.error])
	var over: Dictionary = good.duplicate(true)
	var over_slots: Array = over["slots"]
	var over_money: Dictionary = over_slots[0]
	over_money["count"] = 0
	check(CharacterSave.read(JSON.stringify(over).to_ascii_buffer()).error.contains("count must be a whole number 1..250"),
		"the reason names the stack's limit (money 0: count must be a whole number 1..250)")
	_check_character_fitting(good)
	note("character file: %d refusals, e.g. '%s'" % [refused.size(), CharacterSave.read("[1, 2]".to_ascii_buffer()).error])
	# The backup when the file does not load.
	var path: String = _dir.path_join("characters/hand.json")
	_write(path, junk)
	_write(path + ".bak", CharacterSave.encode(c))
	var from_bak: CharacterSave.Result = CharacterSave.load_from(path)
	check(from_bak.ok() and from_bak.path == path + ".bak" and from_bak.skipped.contains("hand.json:"),
		"a broken character file and a good backup: the backup loads, the reason kept (%s)" % from_bak.skipped)
	_write(path, CharacterSave.encode(c).get_string_from_ascii().replace("\"sword_t1\"", "\"sword_t9\"").to_ascii_buffer())
	var newer: CharacterSave.Result = CharacterSave.load_from(path)
	check(not newer.ok() and newer.stands and newer.error.contains("sword_t9"),
		"a whole character file with an item this build does not know: refused, no older backup in its place (%s)" % newer.error)
	_write(path, junk)
	_write(path + ".bak", junk)
	var none: CharacterSave.Result = CharacterSave.load_from(path)
	check(not none.ok() and none.error.contains("hand.json:") and none.error.contains("hand.json.bak:"), "nothing loads: every file's reason")
	check_eq(CharacterSave.load_from(_dir.path_join("characters/nobody.json")).error, "missing", "no file: missing")


## M13 review: what a tuned 임시값 (a stack's size, an item's durability) or a hand edit leaves past this build's limits is fitted, not refused:
## the count cut to its stack, the durability to full, each noted (Result.fitted); this build never writes such a file (Main's write guard).
## And the collection: a character's carried history (its `seen`, what it holds) registers nothing in a world (● game-concept §4).
func _check_character_fitting(good: Dictionary) -> void:
	var over: Dictionary = good.duplicate(true)
	var slots: Array = over["slots"]
	var money: Dictionary = slots[0]
	money["count"] = 251
	var sword: Dictionary = slots[3]
	sword["durability"] = 999
	var armor: Dictionary = over["armor"]
	armor["durability"] = 5000
	var r: CharacterSave.Result = CharacterSave.read(JSON.stringify(over).to_ascii_buffer())
	if not check(r.ok(), "a character past this build's limits loads: %s" % r.error):
		return
	check(r.character.stacks[0].count == 250 and r.character.stacks[3].durability == ItemDB.get_def(&"sword_t1").durability
		and r.character.armor.durability == ItemDB.get_def(&"armor_t1").durability, "cut: money to 250, the sword and the armour to full")
	var notes: String = " | ".join(r.fitted)
	check(r.fitted.size() == 3 and notes.contains("money count 251 cut to its stack's 250") and notes.contains("sword_t1 durability 999")
		and notes.contains("armor_t1 durability 5000"), "each cut noted (%s)" % notes)
	check(CharacterSave.read(CharacterSave.encode(r.character)).fitted.is_empty(), "written again it reads exactly")
	check(CharacterSave.read(JSON.stringify(good).to_ascii_buffer()).fitted.is_empty(), "a file within the limits: nothing fitted")
	# The collection reads what came into the inventory in its world, not the character's history.
	var vet: CharacterSave.Sheet = CharacterSave.Sheet.new()
	vet.class_id = "archer"
	vet.stacks[0] = ItemStack.new(&"hide_fine", 1, ItemDB.Grade.NONE)
	vet.seen.assign([&"hide_fine", Config.RARE_MATERIAL])
	var inv: Inventory = Inventory.new()
	vet.to_inventory(inv)
	var col: Collection = Collection.new()
	col.note_inventory(inv)
	check(col.count() == 0 and inv.has_seen(Config.RARE_MATERIAL), "a veteran's carried hide and seen history register nothing (its recipes stay)")
	inv.add(&"hide_fine", 1)
	col.note_inventory(inv)
	check(col.has(&"first_hide_fine") and col.count() == 1, "the whole hide gained here registers its entry")
