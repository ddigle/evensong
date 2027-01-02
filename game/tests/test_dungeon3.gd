extends "res://tests/base_test.gd"
## The third dungeon (docs/design/foes.md 8) as far as it is made: its map (the room kept for its boss, its ore, the lava), its way in on the surface, sealed
## until the altar's tier 2 and only where --third-dungeon put it down, its place in the world file. In a session: tests/test_net_third.gd.

const K := preload("res://tests/test_kinds.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const SpreadTest := preload("res://tests/test_spread.gd")
const D2 := preload("res://tests/test_dungeon2.gd")
const SEEDS: int = 20
const THIRD: int = Config.MAP_DUNGEON3

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_dungeon3_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_map(DungeonSet.OLD, SEEDS)
	_check_map(DungeonSet.WIDE, 60)
	_check_same()
	_check_lava()
	_check_ore()
	_check_entrance()
	_check_pictures()
	_check_source()
	_check_spawns()
	_check_file()
	await _check_flag()
	SaveWorldTest._remove_dir(_dir)
	return failures


func _check_map(by: DungeonSet, seeds: int) -> void:
	var bad: PackedStringArray = []
	var size: Vector2i = by.sizes[THIRD]
	var pools_least: int = 99
	var ore_least: int = 999
	var cut_off: int = 0
	var ore_all: int = 0
	var filled: int = 0
	for s: int in range(1, seeds + 1):
		var built: Array = DungeonGen.build(s, size, THIRD)
		var d: WorldData = built[0]
		var l: DungeonGen.Layout = built[1]
		var room: Rect2i = DungeonGen.kept_room(s, size, THIRD)
		if d.map_id != THIRD or d.size != size or room != l.rooms[l.boss_room] or room.size != by.saint_room or l.arrival_room == l.boss_room:
			bad.append("%d: map, size or the boss's room %s" % [s, room])
		if DungeonGen.exit_rect(d).size != Config.EXIT_FOOTPRINT or not Movement.can_stand(d, DungeonGen.arrival_point(d)) or DungeonGen.shrine_rect(d).has_area() \
				or Purify.corrupted_count(d) > 0:
			bad.append("%d: the stairs, the arrival, no altar, no corrupted floor" % s)
		var start: Vector2i = Aim.feet_cell(DungeonGen.arrival_point(d))
		var walk: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
		var lava: Dictionary[Vector2i, bool] = {}
		for y: int in d.size.y:
			for x: int in d.size.x:
				var c: Vector2i = Vector2i(x, y)
				if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_LAVA:
					lava[c] = true
					if Walls.is_wall(d, c) or Walls.is_face(d, c) or room.grow(Config.LAVA_OFF_WAY_TILES).has_point(c) or maxi(absi(c.x - start.x), absi(c.y - start.y)) < by.patch_from:
						bad.append("%d: lava at %s" % [s, c])
				elif DungeonGen._open(d, c) and not walk.has(c):
					bad.append("%d: nobody gets to %s" % [s, c])
		var pools: Array[Vector3] = DungeonGen.lava_pools(d)
		pools_least = mini(pools_least, pools.size())
		if pools.size() * 9 > lava.size() or lava.size() > pools.size() * 21:
			bad.append("%d: %d tiles of lava in %d pools: two of them touch" % [s, lava.size(), pools.size()])
		for p: Vector3 in pools:
			var tiles: Array[Vector2i] = DungeonGen.disc(Aim.cell_of(Vector2(p.x, p.y)), (p.z - DungeonGen.LAVA_OVER_PX) / Config.TILE)
			filled += 0 if DungeonGen._walked_round(d, tiles) else 1
		var ore: int = 0
		var standing: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, start)
		var frozen: Dictionary[Vector2i, bool] = standing.duplicate()
		frozen.merge(lava)
		for c: Vector2i in Walls.ore_cells(d):
			if Walls.ore_at(d, c) == Walls.ORE_THIRD:
				ore += 1
				cut_off += 1 if DungeonGen.minable_from(d, c, frozen) and not DungeonGen.minable_from(d, c, standing) else 0
			elif Walls.ore_at(d, c) == Walls.ORE_SILVER:
				bad.append("%d: silver" % s)
		ore_least = mini(ore_least, ore)
		ore_all += ore
	check(bad.is_empty(), "the third dungeon's rules over %d seeds, wide %s: %s" % [seeds, by.wide, ", ".join(bad.slice(0, 6))])
	check(pools_least >= by.lava / 4, "pools of lava: %d of %d at the least" % [pools_least, by.lava])
	check(ore_least >= (40 if by.wide else 25), "its ore: %d tiles at the least" % ore_least)
	check(cut_off * 20 >= ore_all and cut_off * 4 <= ore_all, "behind lava: %d of %d" % [cut_off, ore_all])
	note("third dungeon wide %s: at least %d pools, %d ore; %d of %d ore behind lava, %d side ways filled" % [by.wide, pools_least, ore_least, cut_off, ore_all, filled])


static func third(s: int, by: DungeonSet = DungeonSet.WIDE) -> WorldData:
	return DungeonGen.build(s, by.sizes[THIRD], THIRD)[0]


func _check_same() -> void:
	check_eq(third(Config.DEFAULT_SEED, DungeonSet.OLD).content_hash(), DungeonGen.GOLDEN_HASH3, "the seed's third dungeon, the same every time")
	check_eq(DungeonGen.seeds_digest(DungeonGen.SEEDS_DIGEST_COUNT, THIRD), DungeonGen.SEEDS_GOLDEN3, "and other seeds'")
	check_eq(third(Config.DEFAULT_SEED).content_hash(), DungeonGen.WIDE_GOLDEN[THIRD], "the wide one's too")
	check_eq(DungeonGen.seeds_digest(DungeonGen.SEEDS_DIGEST_COUNT, THIRD, DungeonSet.WIDE), DungeonGen.WIDE_SEEDS_GOLDEN[THIRD], "and other seeds' wide ones")
	var of: Dictionary[String, bool] = {}
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, THIRD]:
		var d: WorldData = DungeonGen.build(1, DungeonSet.WIDE.sizes[THIRD], map)[0]
		of[d.layers[WorldData.Layer.WALL].hex_encode().md5_text()] = true
	check_eq(of.size(), 3, "three dungeons of one seed, and no two alike")


## It stops a walk and nothing else, as the village's stream does.
func _check_lava() -> void:
	var d: WorldData = third(1)
	var pool: Vector3 = DungeonGen.lava_pools(d)[0]
	var middle: Vector2i = Aim.cell_of(Vector2(pool.x, pool.y))
	check_eq(d.blocked_bits_at(middle), WorldData.BLOCK_WATER | WorldData.BLOCK_WALK, "nobody walks on it, a shot and a look go over it")
	check(not Movement.can_stand(d, Arena.spawn_feet(middle)) and Arena.terrain_blocked(d, middle), "neither folk nor foes")
	var grid: PackedByteArray = d.blocked_grid()
	check_eq(grid[middle.y * d.size.x + middle.x], d.blocked_bits_at(middle), "the grid says the same")
	d.set_value(WorldData.Layer.PLACEABLE, middle, WorldData.PLACEABLE_VILLAGE_WATER)
	check_eq(d.blocked_bits_at(middle), grid[middle.y * d.size.x + middle.x], "as the stream")


func _check_ore() -> void:
	var d: WorldData = third(1)
	var at: Vector2i = Walls.NO_CELL
	for c: Vector2i in Walls.ore_cells(d):
		at = c if Walls.ore_at(d, c) == Walls.ORE_THIRD and Walls.hardness(d, c) != Walls.UNBREAKABLE else at
	check_eq([Walls.max_hits(d, at), Walls.hardness(d, at), Walls.ORE_ITEMS[Walls.ORE_THIRD]], [Config.WALL_HITS_THIRD, Config.HARDNESS_THIRD, &"ore_third"], "its ore's hits, hardness and item")
	check(Config.WALL_HITS_THIRD <= Walls.HITS_MAX, "a wall can count so many")
	check(ItemDB.has(&"ore_third") and ItemIcons.texture_for(&"ore_third") != null and NamesKo.item(&"ore_third") != "ore_third", "an item with a picture and a name")
	for of: bool in [CaveView.ORES.has(Walls.ORE_THIRD), DeepVeins.VEINS.has(Walls.ORE_THIRD), Deep3D.GLINTS.has(Walls.ORE_THIRD), DustView.ORE_COLORS.size() == Walls.ORE_NAMES.size(),
			Debris3D.ORES.size() == Walls.ORE_NAMES.size(), DeepCut.lump(Walls.ORE_THIRD, 3, 4) == DeepCut.lump(Walls.ORE_SILVER, 3, 4)] as Array[bool]:
		check(of, "every list of the ores has it")


## A surface of `s` with its shrines and both later entrances.
static func surface(s: int, village: int = Village.Kind.NONE) -> WorldData:
	var d: WorldData = D2.surface(s, village)
	SpreadTest.put(d, SurfaceGen.entrance2_edits(SurfaceGen.entrance3_spot(d), WorldData.PLACEABLE_ENTRANCE3))
	return d


## Its way in has pictures and bodies of its own where its art is, and the second's where it is not (the repository).
func _check_pictures() -> void:
	var own: bool = FixtureView.has_way3()
	var bodies: Dictionary[Texture2D, Array] = Cards3D.bodies()
	for k: int in 3:
		for under: bool in [false, true] as Array[bool]:
			var second: Texture2D = FixtureView.way_texture(Config.MAP_DUNGEON2, k > 0, k == 2, under)
			var third: Texture2D = FixtureView.way_texture(THIRD, k > 0, k == 2, under)
			check(third != null and (third != second) == own and third.get_size() == second.get_size(), "state %d%s: %s picture, on the same canvas" % [k, ", round it" if under else "", "its own" if own else "the second's"])
			check(under or bodies.has(third) and Solids3D.mesh(_name_at(bodies[third], 0), _text_at(bodies[third], 3)) != null, "state %d has a body" % k)


static func _text_at(of: Array, k: int) -> String:
	return str(of[k])


static func _name_at(of: Array, k: int) -> StringName:
	return StringName(str(of[k]))


func _check_entrance() -> void:
	var bad: PackedStringArray = []
	for i: int in 2 * SEEDS:
		var d: WorldData = surface(i / 2 + 1, i % 2)
		var rect: Rect2i = SurfaceGen.entrance3_rect(d)
		if rect.size != Config.ENTRANCE_FOOTPRINT:
			bad.append("%d: none" % i)
			continue
		if (d.altar_rect.position + d.altar_rect.size / 2 - rect.position).length() < Config.ENTRANCE2_MIN_TILES or Village.near(d, rect.position, 0) \
				or (SurfaceGen.entrance2_rect(d).position - rect.position).length() < Config.ENTRANCE3_FROM_SECOND_TILES:
			bad.append("%d: near the altar, the village or the second" % i)
		if not Movement.can_stand(d, DungeonGen.arrival_below(rect)):
			bad.append("%d: its arrival" % i)
	check(bad.is_empty(), "the third entrance on %d surfaces: %s" % [2 * SEEDS, ", ".join(bad.slice(0, 6))])
	var s: WorldData = surface(1)
	s.progress = WorldProgress.new()
	s.progress.altar_tier = Config.ENTRANCE3_TIER - 1
	var way: Rect2i = SurfaceGen.entrance3_rect(s)
	var feet: Vector2 = DungeonGen.arrival_below(way)
	var why: Array[String] = []
	check(WorldItems.travel(s, feet, way.position, why) < 0 and why.has(WorldItems.WHY_SEALED) and s.open_to(Config.MAP_DUNGEON2), "sealed while the second is open: %s" % str(why))
	s.progress.altar_tier = Config.ENTRANCE3_TIER
	check_eq(WorldItems.travel(s, feet, way.position), THIRD, "open at tier %d: down to the third dungeon" % Config.ENTRANCE3_TIER)
	var below: WorldData = third(1, DungeonSet.OLD)
	check_eq(WorldItems.travel(below, DungeonGen.arrival_point(below), DungeonGen.exit_rect(below).position), Config.MAP_SURFACE, "and up again")


## The corruption comes out of it from when it opens until its boss is dead.
func _check_source() -> void:
	var d: WorldData = surface(1)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = Config.ENTRANCE3_TIER - 1
	var sp: CorruptionSpread = WorldRules.make_spread(d, null, false)
	var src: CorruptionSpread.Source = sp.sources.back()
	check(src.zone == CorruptionSpread.ENTRANCE3_ZONE and src.zone != Procession.ZONE and not sp.active(src), "sealed: it rests")
	d.progress.altar_tier = Config.ENTRANCE3_TIER
	check(sp.active(src), "open: it spreads")
	d.progress.boss3_defeated = true
	check(not sp.active(src) and FixtureView.entrance2_name(d, THIRD) == &"Entrance3Cleansed" and FixtureView.entrance2_name(d) == &"Entrance2Open", "its boss dead: no more, and it is drawn so")
	check(Purify.stopped_source(d, SurfaceGen.entrance3_rect(d).position + Vector2i(0, 2)), "what is cleansed there stays clean")


## Until its own three are made: the second's hounds and bloated ones, by its numbers.
func _check_spawns() -> void:
	var a: Arena = K.game_arena(third(1), null)
	check(a.mix_key() == "dungeon3" and a.cap() == Config.CORRUPTED_CAP and a.spawns_now() and a.boss == null, "heretics come, no boss does")
	var room: Rect2i = DungeonGen.kept_room(1, a.data.size, THIRD)
	check(not a.spawn_cells.is_empty() and a.spawn_cells.all(func(c: Vector2i) -> bool: return not room.has_point(c) and a.data.get_value(WorldData.Layer.PLACEABLE, c) == 0), "never in the kept room or in lava")
	var kinds: Dictionary[StringName, int] = {}
	for id: int in range(1, 200):
		kinds[a.roll_kind(id)] = 1
	check(kinds.size() == 3 and kinds.has(HereticSim.HORNED) and kinds.has(HereticSim.SHADOW) and kinds.has(HereticSim.SCORCHER), "three kinds: %s" % str(kinds.keys()))


## Without one the file is what it was (its place holds the one byte), with one it comes back.
func _check_file() -> void:
	var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: D2.surface(Config.DEFAULT_SEED), Config.MAP_DUNGEON: DungeonGen.generate(Config.DEFAULT_SEED)}
	var live: WorldSave.Live = SaveWorldTest.Rig.on_maps(maps, Config.DEFAULT_SEED).live()
	var bytes: PackedByteArray = WorldSave.capture(live)
	check_eq(SaveWorldTest.sections_of(bytes)["MAP3"], PackedByteArray([WorldSave.NO_MAP]), "no third dungeon: none in the file")
	check(WorldSave.read(bytes).ok() and not WorldSave.read(bytes).maps.has(THIRD), "and none out of it")
	live.maps[THIRD] = third(Config.DEFAULT_SEED, DungeonSet.OLD)
	var back: WorldSave.Saved = WorldSave.read(WorldSave.capture(live))
	check(back.ok() and back.maps.has(THIRD) and back.maps[THIRD].content_hash() == live.maps[THIRD].content_hash(), "with one it comes back: %s" % back.error)


func _open(args: Array[String]) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + _dir] + args))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	if main.player != null:
		main.player.local_input = false
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


## No world gets it by itself: a new one without the flag has no way in, no third map and none in its file, and one that has it keeps it without the flag.
func _check_flag() -> void:
	var main: Main = await _open(["--world=Plain", "--test-no-spawns"])
	check(not main.worlds.has(THIRD) and not SurfaceGen.entrance3_rect(main.world.data).has_area() and not main.arenas.has(THIRD), "without --third-dungeon there is none")
	main.save_now("test")
	_quit(main)
	var file: PackedByteArray = FileAccess.get_file_as_bytes(SaveStore.new(_dir).world_path("Plain"))
	check_eq(SaveWorldTest.sections_of(file)["MAP3"], PackedByteArray([WorldSave.NO_MAP]), "nor in its file")
	main = await _open(["--world=Plain", "--test-no-spawns"])
	check(not main.worlds.has(THIRD), "nor when it is opened again")
	_quit(main)
	main = await _open(["--world=Third", "--third-dungeon", "--test-no-spawns"])
	var way: Rect2i = SurfaceGen.entrance3_rect(main.world.data)
	if not check(way.has_area() and main.worlds.has(THIRD) and main.worlds[THIRD].data.size == DungeonSet.under(main.world.data).sizes[THIRD], "with it there is (%s)" % [way]):
		_quit(main)
		return
	main.world_progress().altar_tier = Config.ENTRANCE3_TIER - 1
	main.world.altar_tier_changed()
	main.player.teleport(main.world.arrival_point(THIRD))
	main.player.aim_sector = Aim.Sector.NORTH
	check(main.world.fixtures.nodes[way.position].name == &"Entrance3Sealed" and main.world.fixtures.verify()["mismatches"] == 0, "drawn sealed")
	var said: PackedStringArray = main.prompt_for(main.player)
	check(said.size() == 2 and said[1].contains("봉인됨") and said[1].contains("%d" % Config.ENTRANCE3_TIER), "the prompt says so: %s" % str(said))
	check(main.pick_up() and main.current_map == Config.MAP_SURFACE, "F at the seal is refused")
	main.world_progress().altar_tier = Config.ENTRANCE3_TIER
	main.world.altar_tier_changed()
	check(main.world.fixtures.nodes[way.position].name == &"Entrance3Open" and main.world.fixtures.verify()["mismatches"] == 0, "then open")
	said = main.prompt_for(main.player)
	check(said.size() == 2 and said[1].contains(NamesKo.BELOW[THIRD]), "and says where to: %s" % str(said))
	check(main.pick_up() and main.current_map == THIRD and main.boss_fight() != null and main.boss_fight().id == BossSim.DEMON, "F goes down, to its boss")
	var below: GameWorld = main.worlds[THIRD]
	check(below.visible and below.view_check()["mismatches"] + below.view_check()["overlay_mismatches"] == 0 and below.lava_view.pools.size() > 0, "it is drawn, its lava too")
	await await_frames(2)
	var mined: Vector2i = Walls.ore_cells(below.data)[0]
	below.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.ORE, mined, 0))
	var hash: String = below.data.content_hash()
	main.travel(Config.MAP_SURFACE)
	check_eq(Aim.feet_cell(main.player.sim_position), Aim.feet_cell(DungeonGen.arrival_below(way)), "back up: in front of its own entrance")
	main.travel(THIRD)
	main.save_now("test")
	_quit(main)
	main = await _open(["--world=Third", "--test-no-spawns"])
	check(main.worlds.has(THIRD) and main.worlds[THIRD].data.content_hash() == hash and SurfaceGen.entrance3_rect(main.world.data) == way, "opened without the flag: as it was left")
	_quit(main)
