extends "res://tests/base_test.gd"
## 2-3 (● gameplay-design §7 and §9 R75; offline first): the second dungeon. Its generator (its own seed stream, silver, corrupted floor, the
## room kept for boss 2; the first dungeon's bytes are test_dungeon's), its entrance on the surface's far side (placed by the offline game, sealed
## until the altar's tier 1, then a way down and a spread source), the world file (from format 4 on; a format 3 file and the format 1 fixture open and
## get a fresh one), the corrupted (the hounds' pack and lunge, the bloated's burst and pool, the root's spit, the miner's dig, the elites) and
## what clears a pool. 2-4b: a session has the map too (MAP_COUNT; tests/test_net_deep.gd plays it).

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const SpreadTest := preload("res://tests/test_spread.gd")
const NetSavesTest := preload("res://tests/test_net_saves.gd")
const NetCombatTest := preload("res://tests/test_net_combat.gd")
const NewWorldsTest := preload("res://tests/test_new_worlds.gd")
## A solo world the build before the second dungeon wrote (format 3: four spread sources, one shrine hurt, spread land, no second entrance).
const FIXTURE_V3: String = "res://tests/fixtures/saves/r74_world.evw"
const SEEDS: int = 20

var _nodes: Array[Node] = []
var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_dungeon2_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_generator()
	_check_entrance()
	_check_source()
	_check_spawns()
	_check_hound()
	_check_hound_corner()
	_check_bloated()
	_check_bloated_south_wall()
	_check_burst_foes()
	_check_spit_in_belly()
	_check_pool_clearing()
	_check_pool_clearing_south_wall()
	_check_root()
	_check_gulp()
	_check_elites()
	_check_views()
	_check_poses()
	_check_map()
	_check_art_seam()
	_check_session()
	await _check_main()
	await _check_belly_note()
	await _check_format3()
	SaveWorldTest._remove_dir(_dir)
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	_nodes.append(p)
	return p


# --- the map -------------------------------------------------------------------------------------------------------

func _check_generator() -> void:
	_check_rules(DungeonSet.OLD, SEEDS)
	_check_rules(DungeonSet.WIDE, 60)  # R112
	check_eq(DungeonGen.generate2(Config.DEFAULT_SEED).content_hash(), DungeonGen.GOLDEN_HASH2, "the seed's second dungeon, the same every time")
	check_eq(DungeonGen.seeds_digest(DungeonGen.SEEDS_DIGEST_COUNT, Config.MAP_DUNGEON2), DungeonGen.SEEDS_GOLDEN2, "and other seeds'")
	# silver is mined like the other ores
	var d1: WorldData = DungeonGen.generate2(1)
	var vein: Vector2i = Walls.NO_CELL
	for c: Vector2i in Walls.ore_cells(d1):
		if Walls.ore_at(d1, c) == Walls.ORE_SILVER:
			vein = c
	check_eq(Walls.max_hits(d1, vein), Config.WALL_HITS_SILVER, "a silver tile's hits")
	check_eq(Walls.ORE_ITEMS[Walls.ORE_SILVER], &"ore_silver", "it gives silver ore")
	check_eq(NamesKo.item(&"ore_silver"), "은광석", "its name")


func _check_rules(by: DungeonSet, seeds: int) -> void:
	var bad: PackedStringArray = []
	var size: Vector2i = by.sizes[Config.MAP_DUNGEON2]
	for s: int in range(1, seeds + 1):
		var built: Array = DungeonGen.build(s, size, Config.MAP_DUNGEON2)
		var d: WorldData = built[0]
		var l: DungeonGen.Layout = built[1]
		var room: Rect2i = DungeonGen.boss2_room(s, size)
		if d.map_id != Config.MAP_DUNGEON2 or d.size != size:
			bad.append("%d: map or size" % s)
		if room != l.rooms[l.boss_room] or room.size != by.saint_room or l.arrival_room == l.boss_room:
			bad.append("%d: the boss room %s" % [s, str(room)])
		if DungeonGen.exit_rect(d).size != Config.EXIT_FOOTPRINT or not Movement.can_stand(d, DungeonGen.arrival_point(d)) \
				or DungeonGen.shrine_rect(d).has_area():
			bad.append("%d: the stairs, the arrival, no shrine" % s)
		var start: Vector2i = Aim.feet_cell(DungeonGen.arrival_point(d))
		var walk: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
		var silver: int = 0
		for c: Vector2i in Walls.ore_cells(d):
			silver += 1 if Walls.ore_at(d, c) == Walls.ORE_SILVER else 0
		if silver == 0:
			bad.append("%d: no silver" % s)
		for y: int in range(room.position.y + 1, room.end.y):
			for x: int in range(room.position.x, room.end.x):
				if not walk.has(Vector2i(x, y)) or d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) != 0:
					bad.append("%d: the boss room is not empty and reached at %d,%d" % [s, x, y])
		for y: int in d.size.y:
			for x: int in d.size.x:
				var c: Vector2i = Vector2i(x, y)
				if Purify.is_corrupted(d, c) and (Walls.is_wall(d, c) or room.has_point(c) or not walk.has(c) \
						or maxi(absi(c.x - start.x), absi(c.y - start.y)) < by.patch_from):
					bad.append("%d: corrupted floor at %d,%d" % [s, x, y])
		if Purify.corrupted_count(d) < by.patches * 4:
			bad.append("%d: too little corrupted floor" % s)
		for c: Vector2i in Walls.ore_cells(DungeonGen.generate(s)):
			if Walls.ore_at(DungeonGen.generate(s), c) == Walls.ORE_SILVER:
				bad.append("%d: silver in the first dungeon" % s)
			break
	check(bad.is_empty(), "the second dungeon's rules over %d seeds, wide %s: %s" % [seeds, by.wide, ", ".join(bad.slice(0, 6))])


## A surface of `s` with its shrines and second entrance put down as the offline game does.
static func surface(s: int, village: int = Village.Kind.NONE) -> WorldData:
	var d: WorldData = SurfaceGen.generate(s, Config.MAP_SIZE, village)
	SpreadTest.put(d, SurfaceGen.ash_shrine_edits(SurfaceGen.ash_shrine_spots(d, d.ash_centres)))
	SpreadTest.put(d, SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(d)))
	return d


func _check_entrance() -> void:
	check(not SurfaceGen.entrance2_rect(SurfaceGen.generate(1)).has_area(), "generate() has no second entrance (the golden hashes stay)")
	var bad: PackedStringArray = []
	for i: int in 2 * SEEDS:
		var d: WorldData = surface(i / 2 + 1, i % 2 == 1)
		var rect: Rect2i = SurfaceGen.entrance2_rect(d)
		if rect.size != Config.ENTRANCE_FOOTPRINT:
			bad.append("%d: none" % i)
			continue
		var far: int = (d.altar_rect.position + d.altar_rect.size / 2 - rect.position).length_squared()
		if far < Config.ENTRANCE2_MIN_TILES * Config.ENTRANCE2_MIN_TILES or Village.near(d, rect.position, 0):
			bad.append("%d: near the altar or in the village" % i)
		var arrival: Vector2 = DungeonGen.arrival_below(rect)
		if not Movement.can_stand(d, arrival) or CorruptionSpread.guarded(d, Aim.feet_cell(arrival), CorruptionSpread.guard_zone(d)):
			bad.append("%d: its arrival" % i)
		var arch: Rect2i = Rect2i(FixtureView.arch_origin(rect, rect.end.y * Config.TILE - 1), FixtureView.FABLE_ENTRANCE2_SEALED.get_size())
		if not NewWorldsTest.Sight.new(d).before(arch, rect.end.y * Config.TILE).is_empty():
			bad.append("%d: a tree's picture over it" % i)
	check(bad.is_empty(), "the second entrance on %d surfaces: %s" % [2 * SEEDS, ", ".join(bad.slice(0, 6))])
	# sealed until the altar's tier 1
	var s: WorldData = surface(1)
	s.progress = WorldProgress.new()
	var way: Rect2i = SurfaceGen.entrance2_rect(s)
	var feet: Vector2 = DungeonGen.arrival_below(way)
	var why: Array[String] = []
	check(WorldItems.travel(s, feet, way.position, why) < 0 and why.has(WorldItems.WHY_SEALED), "sealed at the altar's tier 0: %s" % str(why))
	s.progress.altar_tier = Config.ENTRANCE2_TIER
	check_eq(WorldItems.travel(s, feet, way.position), Config.MAP_DUNGEON2, "open at tier %d: down to the second dungeon" % Config.ENTRANCE2_TIER)
	var below: WorldData = DungeonGen.generate2(1)
	check_eq(WorldItems.travel(below, DungeonGen.arrival_point(below), DungeonGen.exit_rect(below).position), Config.MAP_SURFACE, "and up again")


## The second entrance as a spread source: nothing while sealed, then a tile an interval, never in the light's margin or the village.
func _check_source() -> void:
	var d: WorldData = surface(5, Village.Kind.FRONT)
	d.progress = WorldProgress.new()
	var sp: CorruptionSpread = CorruptionSpread.new()
	sp.setup(d, DungeonGen.generate(5), 5, d.ash_centres)
	var last: CorruptionSpread.Source = sp.sources[-1]
	check(last.kind == CorruptionSpread.Kind.ENTRANCE and last.zone == CorruptionSpread.ENTRANCE2_ZONE and sp.sources.size() == 2 + Config.ASH_ZONE_COUNT,
		"the second entrance is the last source")
	SpreadTest.spread_ticks(sp, 10)
	check(d.layers[WorldData.Layer.CORRUPTION].count(CorruptionSpread.ENTRANCE2_ZONE) == 0, "sealed: it spreads nothing")
	d.progress.altar_tier = Config.ENTRANCE2_TIER
	SpreadTest.spread_ticks(sp, 60)
	var zone: SafeZone = CorruptionSpread.guard_zone(d)
	var taken: int = 0
	var wrong: int = 0
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if d.get_value(WorldData.Layer.CORRUPTION, c) == CorruptionSpread.ENTRANCE2_ZONE:
				taken += 1
				wrong += 1 if CorruptionSpread.guarded(d, c, zone) or Village.near(d, c, 0) else 0
	check(taken == 60 and wrong == 0, "open: a tile an interval, none guarded (%d taken, %d wrong)" % [taken, wrong])


# --- the corrupted -------------------------------------------------------------------------------------------------

## Whether every tile within `r` of `c` is open floor.
static func _open_round(d: WorldData, c: Vector2i, r: int) -> bool:
	for x: int in range(-r, r + 1):
		for y: int in range(-r - 1, r + 1):
			if not Movement.can_stand(d, Arena.spawn_feet(c + Vector2i(x, y))):
				return false
	return true


func _check_spawns() -> void:
	var d: WorldData = DungeonGen.generate2(1)
	var a: Arena = K.game_arena(d, null)
	check(a.mix_key() == "dungeon2" and a.cap() == Config.CORRUPTED_CAP and a.spawns_now(), "the second dungeon spawns the corrupted")
	var room: Rect2i = DungeonGen.boss2_room(1)
	var in_room: int = 0
	for c: Vector2i in a.spawn_cells:
		in_room += 1 if room.has_point(c) else 0
	check_eq(in_room, 0, "never in boss 2's room")
	var p: Player = player(d, "paladin", DungeonGen.arrival_point(d))
	var ps: Array[Player] = [p]
	var seen: Dictionary[StringName, int] = {}
	var wrong: PackedStringArray = []
	var most: int = 0
	for i: int in 160:
		var h: HereticSim = a.try_spawn(ps)
		most = maxi(most, a.alive_heretics())
		if h == null:
			a.heretics.clear()
			continue
		seen[h.kind] = seen.get(h.kind, 0) + 1
		if not h.corrupted() or h.rooted() and not Purify.is_corrupted(d, Aim.feet_cell(h.pos)):
			wrong.append(h.describe())
	check(seen.size() == 3 and wrong.is_empty(), "only the three kinds, the roots on corrupted floor: %s %s" % [str(seen), ", ".join(wrong.slice(0, 3))])
	check(most <= Config.CORRUPTED_CAP + 2, "at most a pack past the cap (%d)" % most)
	a.heretics.clear()
	# A room walled off by the players: nobody comes there (they filled the cap for good and the rest of the dungeon stood empty).
	var shut: WorldData = DungeonGen.generate2(1)
	var middle: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in a.spawn_cells:
		if middle.x < 0 and Arena.spawn_feet(c).distance_to(p.sim_position) > 200.0 and _open_round(shut, c, 3):
			middle = c
	for x: int in range(-3, 4):
		for y: int in range(-3, 4):
			if maxi(absi(x), absi(y)) == 3:
				shut.set_value(WorldData.Layer.WALL, middle + Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
	var closed: Arena = K.game_arena(shut, null)
	closed.spawn_cells = [middle]
	check(middle.x >= 0 and closed.try_spawn(ps) == null, "nobody comes in a walled-off room (%s)" % middle)
	for side: Vector2i in [Vector2i(0, 3), Vector2i(0, -3), Vector2i(3, 0), Vector2i(-3, 0)] as Array[Vector2i]:
		shut.set_value(WorldData.Layer.WALL, middle + side, 0)
	check(closed.try_spawn(ps) != null, "with a way out they do")
	var lead: HereticSim = a.spawn_heretic(Arena.spawn_feet(a.spawn_cells[a.spawn_cells.size() / 2]), HereticSim.HOUND)
	check(a.spawn_pack(lead, ps) == 2 and a.alive_heretics() == 3, "a hound comes with two more")
	# seed 2: a lead just outside boss 2's room brings nobody into it
	var by_room: Arena = K.game_arena(DungeonGen.generate2(2), null)
	var beside: Vector2i = Vector2i(24, 26)
	check(by_room.spawn_cells.has(beside), "a spawn tile next to boss 2's room")
	by_room.spawn_pack(by_room.spawn_heretic(Arena.spawn_feet(beside), HereticSim.HOUND), [] as Array[Player])
	var strays: PackedStringArray = []
	for h: HereticSim in by_room.heretics:
		if DungeonGen.boss2_room(2).has_point(Aim.feet_cell(h.pos)) or not by_room.spawn_cells.has(Aim.feet_cell(h.pos)):
			strays.append(h.describe())
	check(strays.is_empty() and by_room.alive_heretics() > 1, "the pack keeps to the spawn tiles, out of the room: %s" % ", ".join(strays))
	var no_deep: PackedInt32Array = []
	for s: int in range(1, SEEDS + 1):
		var other: Arena = K.game_arena(DungeonGen.generate2(s), null)
		var deep: int = 0
		for c: Vector2i in other.spawn_cells:
			deep += 1 if other.deep_cells().has(c) else 0
		if deep < 50:
			no_deep.append(s)
	check(no_deep.is_empty(), "every seed has deep spawn tiles, where elites come (too few: %s)" % str(no_deep))
	var old: Arena = K.game_arena(DungeonGen.generate(1), null)
	var first_kinds: Dictionary[StringName, bool] = {}
	for i: int in 200:
		first_kinds[old.roll_kind(i)] = true
	check(not first_kinds.has(HereticSim.HOUND) and not first_kinds.has(HereticSim.BLOATED) and not first_kinds.has(HereticSim.ROOT),
		"the first dungeon keeps its heretics: %s" % str(first_kinds.keys()))


func _check_hound() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.HOUND)
	var p: Player = player(d, "paladin", h.pos + Vector2(120, 0))
	var ps: Array[Player] = [p]
	check(h.base_speed() > Config.WALK_SPEED, "a hound outruns a walking player")
	var waited: int = 0
	while h.state != HereticSim.State.ATTACK and waited < 200:
		K.ticks(a, ps, 1)
		waited += 1
	check(h.telegraphing() and h.pos.distance_to(p.sim_position) <= h.num("charge_range_px") + 2.0, "it runs up and crouches (%d ticks)" % waited)
	var from: Vector2 = h.pos
	var hp: int = p.vitals.hp
	K.ticks(a, ps, h.telegraph())
	check(p.vitals.hp == hp and h.pos == from, "the crouch warns: no bite yet")
	K.ticks(a, ps, 20)
	check_eq(hp - p.vitals.hp, h.num_i("damage"), "the lunge bites once")
	check(h.state != HereticSim.State.ATTACK and h.cooldown > 0, "then it waits")
	# At its side of a player who stands still it stands too, looking at them (from many starts: some stopped a part of a step off).
	var turns: int = 0
	for i: int in 24:
		var a4: Arena = K.kind_arena(d)
		var h4: HereticSim = a4.spawn_heretic(C.feet(Vector2i(12, 10)) + Vector2(i * 0.17, i * 0.11), HereticSim.HOUND)
		var still: Array[Player] = [player(d, "paladin", h4.pos + Vector2(20, 14))]
		h4.cooldown = 1000
		K.ticks(a4, still, 120)
		for t: int in 20:
			var was: Vector2 = h4.pos
			K.ticks(a4, still, 1)
			turns += 1 if h4.pos != was else 0
	check_eq(turns, 0, "beside a still player no hound steps to and fro")
	# A room (x 4..13, y 4..15) and a corridor three tiles wide east of it (y 8..10): every one of a pack comes in after the player.
	var dc: WorldData = C.open_world(Vector2i(40, 20))
	for y: int in range(2, 18):
		for x: int in range(2, 38):
			if not (Rect2i(4, 4, 10, 12).has_point(Vector2i(x, y)) or Rect2i(14, 8, 20, 3).has_point(Vector2i(x, y))):
				C.wall(dc, Vector2i(x, y))
	var came: int = 0
	for from5: Vector2i in [Vector2i(9, 9), Vector2i(10, 8), Vector2i(11, 10), Vector2i(12, 9)] as Array[Vector2i]:
		var ac: Arena = K.kind_arena(dc)
		var inside: Array[Player] = [player(dc, "paladin", C.feet(Vector2i(17, 10)))]
		for k: int in 3:
			ac.spawn_heretic(C.feet(from5) + Vector2(k * 3.0, 0.0), HereticSim.HOUND).cooldown = 100000
		K.ticks(ac, inside, 420)
		for hc: HereticSim in ac.heretics:
			came += 1 if hc.pos.distance_to(inside[0].sim_position) <= hc.num("charge_range_px") + 2.0 else 0
	check_eq(came, 12, "into a corridor: the whole pack comes up to the player")
	# Its side is in the wall there: it waits beside him, never on his very place.
	var near: float = INF
	for i: int in 3:
		var an: Arena = K.kind_arena(dc)
		var tight: Array[Player] = [player(dc, "paladin", C.feet(Vector2i(20, 9 + i % 2)))]
		for k: int in 3:
			an.spawn_heretic(tight[0].sim_position + Vector2(k * 2.0 - 2.0, 0.0), HereticSim.HOUND).cooldown = 100000
		K.ticks(an, tight, 120)
		for hn: HereticSim in an.heretics:
			near = minf(near, hn.pos.distance_to(tight[0].sim_position))
	check(near >= Config.HERETIC_REST_NEAR_PX, "in a corridor a waiting hound stands beside him (%.1f px)" % near)
	# He stands flush with the corridor's south wall: who comes from the room is on his line within half a pixel, not caught on the corner.
	var stuck: PackedStringArray = []
	for kind: StringName in [HereticSim.KNIFE, HereticSim.HOUND, HereticSim.FLAGELLANT, HereticSim.BLOATED] as Array[StringName]:
		for i: int in 16:
			var af: Arena = K.kind_arena(dc)
			var flush: Array[Player] = [player(dc, "paladin", Vector2(17 * 16 + 8, 11 * 16))]
			var hf: HereticSim = af.spawn_heretic(Vector2(160.0 + i * 1.37, 177.0 + i * 0.41), kind)
			hf.cooldown = 100000
			K.ticks(af, flush, 420)
			if absf(hf.pos.x - (14 * 16 - Config.FEET_HALF_WIDTH)) < 0.1:  # its box against the corner
				stuck.append("%s %d %s" % [kind, i, hf.pos])
	check_eq(stuck, PackedStringArray(), "a player along the wall: nobody is caught on the corner of the corridor")
	# An open one-tile door (x 20) in a long wall, he stands inside off its middle, in plain view: whoever sees him comes in to him (sight is a
	# line, the body 10 px wide: it hung on the jamb). So round a lone block, he close behind its edge.
	var dd: WorldData = C.open_world(Vector2i(40, 40))
	for x: int in range(6, 35):
		if x != 20:
			C.wall(dd, Vector2i(x, 20))
	C.wall(dd, Vector2i(20, 9))
	var outside: PackedStringArray = []
	var walks: int = 0
	for px: float in [-7.0, -5.0, -3.5, 0.0, 3.5, 5.0, 7.0]:
		for case: Array in [[Vector2(328 + px, 300), Vector2(328 - px * 0.4, 390)], [Vector2(328 + px, 290), Vector2(328 + px * 0.2, 380)],
				[Vector2(328 + signf(px) * 5.0 + px, 140), Vector2(328 + signf(px) * 5.0 + px * 1.3, 215)]] as Array[Array]:
			var him: Vector2 = case[0]
			var it_at: Vector2 = case[1]
			if not Combat.ground_clear(dd, it_at, him):
				continue
			for kind: StringName in [HereticSim.KNIFE, HereticSim.FLAGELLANT] as Array[StringName]:
				var ad: Arena = K.kind_arena(dd)
				var host: Array[Player] = [player(dd, "paladin", him)]
				var foe: HereticSim = ad.spawn_heretic(it_at, kind)
				foe.cooldown = 100000
				K.ticks(ad, host, 300)
				walks += 1
				if foe.pos.distance_to(him) > Config.HERETIC_ATTACK_RANGE_PX + 1.0:
					outside.append("%s %s from %s stands at %s" % [kind, him, it_at, foe.pos])
	# Walking home past a lone block, its home about 45 degrees behind it: it slides past, it does not swing under it for good.
	var lone: WorldData = C.open_world(Vector2i(30, 30))
	C.block_row(lone, 9, 11, 12)
	var swings: PackedStringArray = []
	for i: int in 40:
		for k: int in 5:
			var start: Vector2 = Vector2(110.0 + i * 0.77, 217.0 - k * 3.1)
			var home: Vector2 = Vector2(196.0 + k, 137.0 - k * 0.3)
			var al: Arena = K.kind_arena(lone)
			var back: HereticSim = al.spawn_heretic(start, HereticSim.KNIFE)
			back.home = home
			back.state = HereticSim.State.RETURN
			K.ticks(al, [] as Array[Player], 300)
			if back.state == HereticSim.State.RETURN:
				swings.append("from %s: at %s" % [start, back.pos])
	check_eq(swings, PackedStringArray(), "home past a lone block: everyone gets there")
	check(walks >= 24 and outside.is_empty(), "through a door and round a block all %d get to him (not: %s)" % [walks, outside])
	# stepped aside, it misses; a wall only stops it
	var a2: Arena = K.kind_arena(d)
	var h2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.HOUND)
	var p2: Player = player(d, "paladin", h2.pos + Vector2(36, 0))
	var two: Array[Player] = [p2]
	K.ticks(a2, two, 3)
	p2.sim_position += Vector2(0, 40)
	hp = p2.vitals.hp
	K.ticks(a2, two, h2.telegraph() + 12)
	check(p2.vitals.hp == hp and h2.pos.x > 12 * 16 + 30, "its way is locked: a step aside dodges the lunge")
	var dw: WorldData = C.open_world(Vector2i(40, 20))
	for y: int in range(6, 14):
		C.wall(dw, Vector2i(14, y))
	var a3: Arena = K.kind_arena(dw)
	var h3: HereticSim = a3.spawn_heretic(C.feet(Vector2i(13, 10)), HereticSim.HOUND)
	a3._start_attack(h3, Vector2.RIGHT)
	var none: Array[Player] = []
	for i: int in h3.telegraph() + 4:
		a3.step(none)
	check(a3.stat("charge_walls") == 1 and not h3.stunned(), "into a wall: stopped, not stunned")
	_check_hound_tripped()
	_check_hound_rests()


## Its leap over, a hound stands there for "rest" ticks, blow or stun or none, and leaps again no sooner nor later than it did (its cooldown stands
## still while it is stunned or staggers); an elite after its second leap only, a flagellant never.
func _check_hound_rests() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var rest: int = roundi(float(Config.HERETIC_KINDS[HereticSim.HOUND]["rest"]))
	for row: Array in [["", HereticSim.HOUND, rest], ["elite", HereticSim.HOUND, rest], ["blow", HereticSim.HOUND, rest + HereticSim.hurt_ticks()],
			["stun", HereticSim.HOUND, rest], ["", HereticSim.FLAGELLANT, 0]]:
		var how: String = row[0]
		var kind: StringName = row[1]
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), kind, how == "elite")
		var p: Player = player(d, "paladin", h.pos + Vector2(40, 0))
		var ps: Array[Player] = [p]
		a._start_attack(h, Vector2.RIGHT)
		p.sim_position += Vector2(0, 90)  # aside: it leaps past him
		for i: int in 400:
			K.ticks(a, ps, 1)
			if h.lunged:
				break
		check(h.lunged and h.state == HereticSim.State.CHASE and a.stat("charges_again") == int(how == "elite"), "%s %s: the last leap is over" % [kind, how])
		if how == "blow":
			a.hit_heretic(h, 1)
		elif how == "stun":
			a.stun_heretic(h, 20)
		var at: Vector2 = h.pos
		var stood: int = 0
		while h.pos == at and stood < 200:
			K.ticks(a, ps, 1)
			stood += 1
		check_eq(stood - 1, row[2], "%s %s: it stands where it landed" % [kind, how])
		p.sim_position = h.pos + Vector2(40, 0)
		var waited: int = stood
		while h.state != HereticSim.State.ATTACK and waited < 400:
			K.ticks(a, ps, 1)
			waited += 1
		if kind == HereticSim.HOUND and (how == "" or how == "elite"):
			check_eq(waited, h.cooldown_ticks(), "%s %s: and leaps again when it always did" % [kind, how])


## A hound under a wall's face, a hair too high to pass its end though it sees the player beyond: it walks out from there and bites (it leapt
## into the corner for good).
func _check_hound_corner() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	for x: int in range(18, 23):
		C.wall(d, Vector2i(x, 19))
	var a: Arena = K.kind_arena(d)
	a.next_id = 3  # its side of him is past him, in the open
	var h: HereticSim = a.spawn_heretic(Vector2(377.0, 338.0), HereticSim.HOUND)
	var p: Player = player(d, "paladin", Vector2(279.0, 338.0))
	var ps: Array[Player] = [p]
	var hp: int = p.vitals.hp
	for i: int in 300:
		if p.vitals.hp < hp:
			break
		K.ticks(a, ps, 1)
	check(p.vitals.hp < hp, "a hound hung on a wall's corner comes out and bites (%s from him)" % (h.pos - p.sim_position))
	p.free()


## docs/design/combat.md §6: the herbalist's sweep drops a hound in its crouch or its leap; walking, or by another's blow, it only takes the blow.
## The hound picks its own distance (an elite: the iron sickle kills an ordinary one outright): of the sweeps begun in its crouch two in three
## drop it before it bites.
func _check_hound_tripped() -> void:
	for row: Array in [["miner", 5], ["herbalist", -1]]:
		var cls: String = row[0]
		var into: int = row[1]
		var a: Arena = K.kind_arena(C.open_world(Vector2i(40, 20)))
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.HOUND, true)
		var p: Player = player(a.data, cls, h.pos + Vector2(18, 0))
		if into >= 0:
			a._start_attack(h, Vector2.LEFT)
			h.state_ticks = into
		check(_swept(a, p, h).hits == 1 and h.alive() and not h.stunned() and h.slowed() == (cls == "herbalist"), "%s: only the blow" % cls)
	var dropped: int = 0
	var crouch: int = 0
	var far: int = 0
	for pressed: int in roundi(float(Config.HERETIC_KINDS[HereticSim.HOUND]["telegraph"])):
		crouch += 1
		var a: Arena = K.kind_arena(C.open_world(Vector2i(40, 20)))
		var p: Player = player(a.data, "herbalist", C.feet(Vector2i(20, 10)))
		var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(-100, 6), HereticSim.HOUND, true)
		var ps: Array[Player] = [p]
		for i: int in 400:
			K.ticks(a, ps, 1)
			if h.state == HereticSim.State.ATTACK:
				break
		far = maxi(far, roundi(h.pos.distance_to(p.sim_position)))
		K.ticks(a, ps, pressed + Skills.impact_tick(Skills.SWEEP))
		if p.vitals.hp < Config.PLAYER_HP_MAX:
			continue  # bitten first: the sweep is cut off
		_swept(a, p, h)
		if h.stunned():
			dropped += 1
			K.ticks(a, ps, 5)
			check(h.state != HereticSim.State.ATTACK and p.vitals.hp == Config.PLAYER_HP_MAX, "pressed %d ticks into the crouch: it lies, no bite" % pressed)
	check(far > Skills.num_i(Skills.SWEEP, "reach_px") and dropped * 3 >= crouch * 2 - 2, "it crouches %d px off; %d of %d dropped" % [far, dropped, crouch])


## `p`'s weapon skill (the sweep, the heavy strike) lands toward `h`.
func _swept(a: Arena, p: Player, h: HereticSim) -> Skills.Landed:
	p.action_aim = Combat.aim_code(h.pos - p.sim_position)
	p.action_slot = 0
	p.action_skill_slot = Skills.Slot.WEAPON
	return Skills.land(p, Skills.SWEEP if p.class_id() == "herbalist" else Skills.HEAVY_STRIKE, a, [p] as Array[Player])


func _check_bloated() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.BLOATED)
	var p: Player = player(d, "paladin", h.pos + Vector2(50, 0))
	var ps: Array[Player] = [p]
	var waited: int = 0
	while h.state != HereticSim.State.ATTACK and waited < 200:
		K.ticks(a, ps, 1)
		waited += 1
	check(h.telegraphing() and waited > 30, "slow, it walks up and swells (%d ticks)" % waited)
	K.ticks(a, ps, h.telegraph() - 2)
	check(h.alive() and h.swell() > 0.9 and p.vitals.hp == Config.PLAYER_HP_MAX, "the swell warns")
	K.ticks(a, ps, 2)
	check(not h.alive() and p.vitals.hp == Config.PLAYER_HP_MAX - h.num_i("damage"), "it bursts on the one beside it (hp %d)" % p.vitals.hp)
	check(a.stat("killed") == 0 and a.pools.size() == 1 and d.pools.size() == 1, "by itself: no kill; a pool lies there")
	var hp: int = p.vitals.hp
	p.sim_position = h.pos
	K.ticks(a, ps, h.num_i("pool_interval") * 2)
	check_eq(hp - p.vitals.hp, 2 * h.num_i("pool_damage"), "standing in it hurts every interval")
	hp = p.vitals.hp
	p.sim_position = h.pos + Vector2(h.num("pool_radius_px") + 4.0, 0)
	K.ticks(a, ps, h.num_i("pool_interval") * 2)
	check_eq(p.vitals.hp, hp, "beside it: nothing")
	K.ticks(a, ps, h.num_i("pool_ticks"))
	check(a.pools.is_empty() and d.pools.is_empty(), "it dries up")
	# killed from afar its body swells and bursts where it fell
	var h2: HereticSim = a.spawn_heretic(C.feet(Vector2i(30, 10)), HereticSim.BLOATED)
	a.hit_heretic(h2, 999, p.get_instance_id())
	check(not h2.alive() and h2.burst_in > 0 and a.stat("killed") == 1 and a.pools.is_empty(), "killed, it swells first")
	K.ticks(a, ps, h2.num_i("death_swell") + 1)
	check(a.pools.size() == 1 and a.pools[0].pos == h2.pos and h2.burst_in == 0, "then bursts")
	# killed as it swells it swells on from there, and bursts no sooner than any other
	var h4: HereticSim = a.spawn_heretic(C.feet(Vector2i(30, 14)), HereticSim.BLOATED)
	a._start_attack(h4, Vector2.RIGHT)
	h4.state_ticks = h4.telegraph() * 3 / 4
	var was: float = h4.swell()
	a.hit_heretic(h4, 999, p.get_instance_id())
	check(was > 0.7 and is_equal_approx(h4.swell(), was) and h4.burst_in == h4.num_i("death_swell"), "killed as it swells: as wide as it was (%.2f, %.2f)" % [was, h4.swell()])
	var shrank: int = 0
	while h4.burst_in > 1:
		var before: float = h4.swell()
		K.ticks(a, ps, 1)
		shrank += int(h4.swell() <= before)
	check(shrank == 0 and h4.swell() > 0.95 and h4.swell() < 1.0, "and wider with every tick (%.2f)" % h4.swell())
	# its circle is white as long before the burst as that of any other killed one
	var white: Array[int] = []
	for of: float in [0.0, 0.5, 0.97]:
		h4.swelled = of
		white.append(0)
		for left: int in range(1, h4.num_i("death_swell") + 1):
			h4.burst_in = left
			white[-1] += int(h4.swell() > HereticSim.ABOUT_TO + 0.001)
	check(white[0] > 0 and white[1] == white[0] and white[2] == white[0], "white for the same last ticks (%s)" % [white])
	h4.burst_in = 0
	a.on_emptied()
	check(a.pools.is_empty() and d.pools.is_empty(), "an emptied map keeps no pool")
	# a stun breaks the swell
	var h3: HereticSim = a.spawn_heretic(C.feet(Vector2i(20, 5)), HereticSim.BLOATED)
	a._start_attack(h3, Vector2.RIGHT)
	a.stun_heretic(h3, 30)
	check(h3.state != HereticSim.State.ATTACK and h3.swell() == 0.0, "a stun breaks its swell")


## docs/design/combat.md §6: a burst hurts its own pack in its circle too, for who killed the body; not past a wall, not a far one.
func _check_burst_foes() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.BLOATED)
	var p: Player = player(d, "archer", h.pos + Vector2(-100, 0))
	var near: HereticSim = a.spawn_heretic(h.pos + Vector2(0, 20), HereticSim.ROOT)
	var next: HereticSim = a.spawn_heretic(h.pos + Vector2(-24, 0), HereticSim.BLOATED)
	var far: HereticSim = a.spawn_heretic(h.pos + Vector2(0, h.num("burst_radius_px") + 4.0), HereticSim.ROOT)
	var walled: HereticSim = a.spawn_heretic(h.pos + Vector2(28, 0), HereticSim.ROOT)
	for y: int in range(7, 14):
		C.wall(d, Vector2i(13, y))
	next.hp = h.num_i("damage")
	a.hit_heretic(h, 999, p.get_instance_id())
	a._burst_body(h, [p] as Array[Player])
	check_eq([near.max_hp() - near.hp, far.max_hp() - far.hp, walled.max_hp() - walled.hp], [h.num_i("damage"), 0, 0], "beside it, past its circle, past a wall")
	check(near.threat_of(p.get_instance_id()) == h.num_i("damage"), "it counts for the one who killed the body")
	check(not next.alive() and next.burst_in > 0, "a weak bloated one beside it dies and swells in turn")
	# Whose it is: the poisoner's when the poison killed it, whoever shot it before; nobody's when it burst by itself.
	var other: Player = player(d, "herbalist", h.pos + Vector2(-100, 0))
	for by_itself: bool in [false, true]:
		a.heretics.clear()
		var body: HereticSim = a.spawn_heretic(C.feet(Vector2i(24, 10)), HereticSim.BLOATED)
		var hurt: HereticSim = a.spawn_heretic(body.pos + Vector2(0, 20), HereticSim.ROOT)
		a.hit_heretic(body, 1, p.get_instance_id())
		if by_itself:
			a._start_attack(body, Vector2.RIGHT)
			K.ticks(a, [other] as Array[Player], body.telegraph() + 1)
		else:
			a.poison_heretic(body, 999, 600, other.get_instance_id())
			K.ticks(a, [other] as Array[Player], Config.POISON_INTERVAL_TICKS + body.num_i("death_swell") + 2)
		check(not body.alive() and hurt.hp < hurt.max_hp(), "setup: it burst beside the root (by itself: %s)" % by_itself)
		check_eq([hurt.threat_of(p.get_instance_id()), hurt.threat_of(other.get_instance_id())], [0, 0 if by_itself else body.num_i("damage")],
			"by itself %s: whose burst it is" % by_itself)


## Config.SPIT_BURSTS_BLOATED: a root's spit ends in the bloated one that stands between it and whom it spits at, who takes nothing of it; that one swells and bursts, for
## him. Another foe there, or a bloated one beside the way, and it goes on to him.
func _check_spit_in_belly() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for row: Array in [[HereticSim.BLOATED, 0.0, true], [HereticSim.BLOATED, 30.0, false], [HereticSim.ROOT, 0.0, false], [HereticSim.HOUND, 0.0, false]]:
		var kind: StringName = row[0]
		var beside: float = row[1]
		var ends: bool = row[2]
		var what: String = "%s %d px beside its way" % [kind, beside]
		var a: Arena = K.kind_arena(d)
		var root: HereticSim = a.spawn_heretic(C.feet(Vector2i(8, 10)), HereticSim.ROOT)
		var p: Player = player(d, "paladin", root.pos + Vector2(120, 0))
		var between: HereticSim = a.spawn_heretic(root.pos + Vector2(60, beside), kind)
		between.elite = true
		between.hp = between.max_hp()
		a.stun_heretic(between, 100000)
		var ps: Array[Player] = [p]
		var spit: BossFight.Bolt = null
		for i: int in 400:
			K.ticks(a, ps, 1)
			spit = a.spits[0] if spit == null and not a.spits.is_empty() else spit
			if spit != null and spit.done:
				break
		check(spit != null and spit.done, "%s: setup: it spat" % what)
		check_eq(spit.stopped_by, "foe" if ends else "player", "%s: where the spit ends" % what)
		check_eq(NetProtocol.FOE_BOLT_STOPS[NetProtocol.foe_bolt_end_of(spit, 1).why], "spent" if ends else "player", "%s: as a guest is told (\"gone\" has no splash)" % what)
		check_eq(p.vitals.hp, Config.PLAYER_HP_MAX - (0 if ends else root.num_i("damage")), "%s: what he takes of it" % what)
		check_eq([between.alive(), between.burst_in > 0, a.stat("elite_kills")], [not ends, ends, int(ends)], "%s: whether it swells, one elite killed" % what)
		check(not ends or between.killer == p.get_instance_id() and absf(spit.pos.x - between.pos.x) <= Config.BODY_HIT_RADIUS_PX + 2.0, "%s: for him, and in its belly (%s)" % [what, spit.pos])
		K.ticks(a, ps, between.num_i("death_swell") + 1 if ends else 1)
		check_eq([a.stat("bodies_burst"), a.pools.size()], [int(ends), int(ends)], "%s: and it bursts as a killed one" % what)
	# The last of an ambush (HereticSim.untried) lets it by till it has begun an attack.
	for tried: bool in [false, true]:
		var a3: Arena = K.kind_arena(d)
		var spits: HereticSim = a3.spawn_heretic(C.feet(Vector2i(8, 10)), HereticSim.ROOT)
		var p3: Player = player(d, "paladin", spits.pos + Vector2(120, 0))
		var last: HereticSim = a3.spawn_heretic(spits.pos + Vector2(60, 0), HereticSim.BLOATED)
		last.untried = true
		if tried:
			a3._start_attack(last, Vector2.RIGHT)
		a3.stun_heretic(last, 100000)
		for i: int in 400:
			K.ticks(a3, [p3] as Array[Player], 1)
			if p3.vitals.hp < Config.PLAYER_HP_MAX or not last.alive():
				break
		check_eq([last.alive(), p3.vitals.hp < Config.PLAYER_HP_MAX], [not tried, not tried], "an ambush's last, its first attack begun: %s" % tried)
	# A spit whose root fell meanwhile is his still.
	var a2: Arena = K.kind_arena(d)
	var far: HereticSim = a2.spawn_heretic(C.feet(Vector2i(8, 10)), HereticSim.ROOT)
	var p2: Player = player(d, "paladin", far.pos + Vector2(120, 0))
	var body: HereticSim = a2.spawn_heretic(far.pos + Vector2(80, 0), HereticSim.BLOATED)
	a2.stun_heretic(body, 100000)
	for i: int in 400:
		K.ticks(a2, [p2] as Array[Player], 1)
		if not a2.spits.is_empty():
			a2.hit_heretic(far, 999, 0)
		if not body.alive():
			break
	check(not far.alive() and body.killer == p2.get_instance_id(), "the root dead, its spit still counts for him it was meant for")


## Audit 1211 #3, #23: against blocking tiles to the south (walked flush: the feet on their tile line). A bloated one's burst hurts the player
## flush on them; one killed flush on them bursts and leaves its pool there, and both hurt who stands north of it on open floor, never one just
## past the row.
func _check_bloated_south_wall() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	C.block_row(d, 12, 4, 36)
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "paladin", C.walk_south(d, C.feet(Vector2i(16, 11))))
	check(p.sim_position.y == 12.0 * Config.TILE, "setup: flush on the row (%s)" % p.sim_position)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(13, 11)), HereticSim.BLOATED)
	var ps: Array[Player] = [p]
	var waited: int = 0
	while h.alive() and waited < 400:
		K.ticks(a, ps, 1)
		waited += 1
	check(not h.alive() and a.stat("bodies_burst") == 1, "setup: it walked up and burst (%d ticks)" % waited)
	check_eq(p.vitals.hp, Config.PLAYER_HP_MAX - h.num_i("damage"), "its burst hurts the player flush on the wall")
	var h2: HereticSim = a.spawn_heretic(C.walk_south(d, C.feet(Vector2i(30, 11))), HereticSim.BLOATED)
	var north: Player = player(d, "paladin", h2.pos + Vector2(0, -10))
	var past: Player = player(d, "paladin", h2.pos + Vector2(0, 20))
	var two: Array[Player] = [north, past]
	a.hit_heretic(h2, 999, north.get_instance_id())
	K.ticks(a, two, h2.num_i("death_swell") + 1)
	check(h2.pos.y == 12.0 * Config.TILE and a.pools.size() == 2 and a.pools[1].pos == h2.pos, "setup: killed flush on the row, it burst there")
	check_eq(north.vitals.hp, Config.PLAYER_HP_MAX - h2.num_i("damage"), "its burst hurts the player north of it")
	var hp: int = north.vitals.hp
	K.ticks(a, two, h2.num_i("pool_interval") * 2)
	check_eq(hp - north.vitals.hp, 2 * h2.num_i("pool_damage"), "and so does its pool, every interval")
	check_eq(past.vitals.hp, Config.PLAYER_HP_MAX, "never the one past the row, though in both circles")


## Audit 1211 #94: a pool whose middle lies on a wall's tile line (a body burst flush on it) is cleared by a holy burst from the open floor on its
## side, never from past the wall.
func _check_pool_clearing_south_wall() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for x: int in range(4, 36):
		C.wall(d, Vector2i(x, 12))
	var a: Arena = K.kind_arena(d)
	var at: Vector2 = C.walk_south(d, C.feet(Vector2i(12, 11)))
	put_pool(a, at)
	put_pool(a, at + Vector2(200, 0))
	check(at.y == 12.0 * Config.TILE and a.pools.size() == 2, "setup: two pools, their middles on the wall's line")
	var cleric: Player = player(d, "cleric", C.feet(Vector2i(8, 8)))
	var ps: Array[Player] = [cleric]
	cleric.action_target = at + Vector2(200, 36)  # below the wall's face row, in reach
	check_eq(Skills.land(cleric, Skills.HOLY_BURST, a, ps).cleansed, 0, "a holy burst past the wall does not clear it")
	cleric.action_target = at + Vector2(0, -8)
	var r: Skills.Landed = Skills.land(cleric, Skills.HOLY_BURST, a, ps)
	check(r.ok() and r.cleansed == 1 and a.pools.size() == 1 and a.pools[0].pos == at + Vector2(200, 0),
		"one from the open floor north of it does (%d cleared)" % r.cleansed)


## A pool at `at` on the arena's map (a bloated one killed and burst there).
static func put_pool(a: Arena, at: Vector2) -> void:
	var h: HereticSim = a.spawn_heretic(at, HereticSim.BLOATED)
	var none: Array[Player] = []
	a._burst_body(h, none)
	a.heretics.erase(h)


func _check_pool_clearing() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var at: Vector2 = C.feet(Vector2i(12, 10))
	put_pool(a, at)
	put_pool(a, at + Vector2(200, 0))
	# the cleric's holy burst
	var cleric: Player = player(d, "cleric", at + Vector2(-40, 0))
	cleric.action_target = at + Vector2(10, 0)
	var ps: Array[Player] = [cleric]
	var r: Skills.Landed = Skills.land(cleric, Skills.HOLY_BURST, a, ps)
	check(r.ok() and r.cleansed == 1 and a.pools.size() == 1 and d.pools.size() == 1, "the holy burst clears the pool it reaches (%d left)" % a.pools.size())
	var shown: bool = false
	for b: Arena.Burst in a.bursts:
		shown = shown or b.kind == Arena.BurstKind.POOL_CLEAN
	check(shown, "and shows it")
	# the paladin's channel: on clean floor only the pool lets it start
	var by: Vector2 = a.pools[0].pos
	check_eq(Purify.channel_refusal(d, "paladin", by + Vector2(120, 0)), Purify.WHY_NOTHING, "nothing near: no channel")
	check_eq(Purify.channel_refusal(d, "paladin", by + Vector2(20, 0)), "", "by a pool the paladin may purify")
	check_eq(Purify.channel_refusal(d, "miner", by), Purify.WHY_PALADIN, "only he")
	var done: Purify.Result = Purify.channel_done(d, Aim.feet_cell(by + Vector2(20, 0)))
	check(done.ok() and done.edits.is_empty() and a.cleanse_pools_on(done.area) == 1 and a.pools.is_empty(), "his purification clears it")
	check(not Purify.channel_done(d, Aim.feet_cell(by)).ok(), "then nothing is left to purify")
	# holy water
	put_pool(a, at)
	var inv: Inventory = Inventory.new()
	inv.add(Purify.HOLY_WATER, 1)
	var poured: Purify.Result = Purify.pour(d, at + Vector2(0, 16), inv, 0, Aim.feet_cell(at))
	check(poured.ok() and a.cleanse_pools_on(poured.area) == 1, "so does holy water")


func _check_root() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.ROOT)
	var at: Vector2 = h.pos
	var p: Player = player(d, "paladin", at + Vector2(100, 0))
	var ps: Array[Player] = [p]
	K.ticks(a, ps, 1)
	check(h.telegraphing() and a.spits.is_empty(), "a root aims first")
	K.ticks(a, ps, h.telegraph())
	check_eq(a.spits.size(), 1, "then spits")
	K.ticks(a, ps, 60)
	check_eq(Config.PLAYER_HP_MAX - p.vitals.hp, h.num_i("damage"), "the spit hits")
	# nothing moves it: a taunt, a blow's push, the slam's, its target walking off
	h.taunt_by = p.get_instance_id()
	h.taunt_ticks = 120
	a.knock_heretic(h, Vector2.RIGHT, Vector2.RIGHT)
	a._push(h, Vector2.RIGHT, 24.0)
	p.sim_position = at + Vector2(140, 30)
	K.ticks(a, ps, 100)
	check(h.pos == at and not h.walking, "it never moves")
	# the miner digs it out
	var full: int = h.max_hp()
	h.hp = full
	var miner: Player = player(d, "miner", at + Vector2(16, 16))
	var t: Vector2i = Aim.feet_cell(at)
	check_eq(a.dig_roots(p, Mining.PICKAXE, t), 0, "another class's pickaxe does not dig it out")
	check_eq(a.dig_roots(miner, Mining.PICKAXE, t + Vector2i(1, 0)), 1, "the miner's on the tile next to it does")
	check_eq(full - h.hp, h.num_i("dig_damage"), "for much more than a swing")
	check(h.num_i("dig_damage") > 2 * Combat.attack_for(Mining.PICKAXE).damage, "(more than twice the pickaxe's blow)")
	check_eq(a.dig_roots(miner, Mining.PICKAXE, t + Vector2i(3, 0)), 0, "two tiles off: nothing")
	check_eq(a.dig_roots(miner, Mining.PICKAXE, t), 1, "again")
	check(not h.alive(), "two digs kill it")
	var cult: HereticSim = a.spawn_heretic(at)
	check(a.dig_roots(miner, Mining.PICKAXE, t) == 0 and cult.hp == cult.max_hp(), "a heretic is not dug out")


## Gulp: a full mouth struck from before it swallows its spit; not too early, not from behind, not by who struck too early; a friend beside him has a chance of his own.
func _check_gulp() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for elite: bool in [false, true] as Array[bool]:
		for row: Array in [
				["full, from before it", [[Gulp.FULL_FROM, 0.0]], true],
				["a little to the side", [[Gulp.FULL_FROM, 40.0]], true],
				["from its side", [[Gulp.FULL_FROM, 60.0]], false],
				["from behind", [[Gulp.FULL_FROM, 180.0]], false],
				["too early", [[Gulp.FULL_FROM / 2.0, 0.0]], false],
				["too early, and again", [[Gulp.FULL_FROM / 2.0, 0.0], [Gulp.FULL_FROM, 0.0]], false],
				["early from behind, then into it", [[Gulp.FULL_FROM / 2.0, 180.0], [Gulp.FULL_FROM, 0.0]], true]]:
			var said: String = "%s%s" % ["an elite, " if elite else "", row[0]]
			var a: Arena = K.kind_arena(d)
			var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.ROOT, elite)
			h.trick = false
			var p: Player = player(d, "paladin", h.pos + Vector2(20, 0))
			var ps: Array[Player] = [p]
			K.ticks(a, ps, 1)
			var took: int = 0
			for blow: Array in row[1]:
				var part: float = blow[0]
				var side: float = blow[1]
				while h.state_ticks < ceili(h.telegraph() * part):
					K.ticks(a, ps, 1)
				p.sim_position = h.pos + h.attack_dir.rotated(deg_to_rad(side)) * 20.0
				var had: int = h.hp
				a.striking = HereticSim.Struck.BY_HAND
				a.hit_heretic(h, 3, p.get_instance_id())
				a.striking = HereticSim.Struck.AFAR
				took += had - h.hp
			var gulped: bool = row[2]
			var blows: Array = row[1]
			check_eq(took, 3 * blows.size() + (h.num_i("damage") if gulped else 0), "%s: what it takes" % said)
			check_eq(a.bursts.any(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.GULP), gulped, "%s: it bursts in its mouth" % said)
			check_eq(Gulp.spoiled(h, p), blows[0][0] < Gulp.FULL_FROM and blows[0][1] == 0.0, "%s: whether it opens only half way" % said)
			K.ticks(a, ps, h.telegraph())
			check_eq(a.stat("spits"), 0 if gulped else 3 if elite else 1, "%s: what leaves it" % said)
			if gulped:
				check(h.cooldown > 0 and h.state == HereticSim.State.CHASE, "%s: it waits as after a spit" % said)
				while not h.telegraphing():
					K.ticks(a, ps, 1)
				K.ticks(a, ps, h.telegraph())
				check(a.stat("spits") > 0, "%s: the next one leaves it" % said)
			else:  # the next one is another chance for him
				while not (Gulp.full(h) and a.stat("attacks") > 1):
					K.ticks(a, ps, 1)
				p.sim_position = h.pos + h.attack_dir * 20.0
				a.striking = HereticSim.Struck.BY_HAND
				a.hit_heretic(h, 3, p.get_instance_id())
				check_eq(a.stat("gulps"), 1, "%s: the next one is swallowed" % said)
	# nobody has them all who stands before it and never stops, whatever he swings
	for every: int in [PlayerSim.action_ticks(RigData.Anim.SWORD), PlayerSim.action_ticks(RigData.Anim.PICKAXE), PlayerSim.action_ticks(RigData.Anim.SWORD) / Config.THIEF_PACE]:
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.ROOT, true)
		h.trick = false
		var p: Player = player(d, "paladin", h.pos + Vector2(20, 0))
		var ps: Array[Player] = [p]
		a.striking = HereticSim.Struck.BY_HAND
		for t: int in 6000:
			K.ticks(a, ps, 1)
			p.vitals.hp = Config.PLAYER_HP_MAX
			h.hp = h.max_hp()
			if t % every == 0:
				a.hit_heretic(h, 3, p.get_instance_id())
		check(a.stat("attacks") > 10 and a.stat("gulps") * 2 < a.stat("attacks"), "a blow every %d ticks: %d of %d spits swallowed" % [every, a.stat("gulps"), a.stat("attacks")])
	# an arrow by the way it flies, wherever the archer is by then; what another foe does in a player's name: nothing. In a session's arena as alone
	for row: Array in [["an arrow into it", -1.0, false, true], ["an arrow into its back", 1.0, false, false], ["a burst beside it", 0.0, false, false],
			["an arrow into it, in a session", -1.0, true, true]]:
		var a: Arena = K.kind_arena(d)
		a.logging = row[2]
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.ROOT)
		var p: Player = player(d, "archer", h.pos + Vector2(100, 0))
		var ps: Array[Player] = [p]
		K.ticks(a, ps, 1 + ceili(h.telegraph() * Gulp.FULL_FROM))
		var way: float = row[1]
		if way != 0.0:
			var bow: Combat.Attack = Combat.attack_for(&"bow")
			var s: Arena.Shot = Arena.Shot.new()
			s.dir = h.attack_dir * way
			s.pos = Combat.body_point(h.pos) - s.dir * 10.0
			s.speed = bow.speed
			s.left = 60
			s.damage = bow.damage
			s.item = &"bow"
			s.owner_id = p.get_instance_id()
			a.shots.append(s)
			p.sim_position = h.pos + Vector2(0, 90)
			K.ticks(a, ps, 6)
			check(h.hp < h.max_hp(), "setup: %s struck it" % row[0])
		else:
			a.hit_heretic(h, 3, p.get_instance_id())
		check_eq(a.stat("gulps"), 1 if row[3] else 0, "%s: swallowed" % row[0])
	# who struck too early has spoiled it for himself alone
	var two: Arena = K.kind_arena(d)
	var root: HereticSim = two.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.ROOT)
	var both: Array[Player] = [player(d, "paladin", root.pos + Vector2(20, 0)), player(d, "miner", root.pos + Vector2(20, 4))]
	two.striking = HereticSim.Struck.BY_HAND
	K.ticks(two, both, 5)
	two.hit_heretic(root, 3, both[0].get_instance_id())
	K.ticks(two, both, Gulp.full_at(root) - root.state_ticks)
	check(Gulp.spoiled(root, both[0]) and not Gulp.spoiled(root, both[1]) and not Gulp.spoiled(root, null), "half open for him, full for his friend")
	two.hit_heretic(root, 3, both[0].get_instance_id())
	check_eq(two.stat("gulps"), 0, "his second blow does nothing")
	two.hit_heretic(root, 3, both[1].get_instance_id())
	check_eq(two.stat("gulps"), 1, "his friend's first does")


func _check_elites() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	# the hound lunges twice
	var a: Arena = K.kind_arena(d)
	var hound: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.HOUND, true)
	check_eq(hound.max_hp(), roundi(HereticSim.kind_num(HereticSim.HOUND, "hp")) * Config.HERETIC_ELITE_HP_PCT / 100, "an elite's HP")
	var p: Player = player(d, "paladin", hound.pos + Vector2(40, 0))
	var ps: Array[Player] = [p]
	K.ticks(a, ps, hound.telegraph() + hound.num_i("elite_gap") + 40)
	check(a.stat("charges_again") == 1 and a.stat("attacks") == 1 and a.stat("charge_hits") == 2, "the elite hound lunges again (%s)" % str(a.stats))
	# the bloated's pool is bigger
	var none: Array[Player] = []
	var b: Arena = K.kind_arena(d)
	var fat: HereticSim = b.spawn_heretic(C.feet(Vector2i(20, 10)), HereticSim.BLOATED, true)
	b._burst_body(fat, none)
	check(b.pools[0].radius == fat.num("elite_pool_radius_px") and b.pools[0].radius > fat.num("pool_radius_px"), "the elite's pool is bigger")
	# the root spits a fan; its kill pays
	var c: Arena = K.kind_arena(d)
	var root: HereticSim = c.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.ROOT, true)
	var q: Player = player(d, "paladin", root.pos + Vector2(120, 0))
	var qs: Array[Player] = [q]
	K.ticks(c, qs, root.telegraph() + 1)
	check(c.spits.size() == 3 and absf(c.spits[0].dir.angle_to(c.spits[2].dir)) > deg_to_rad(root.num("elite_spread_deg")), "the elite root spits three")
	c.hit_heretic(root, 999)
	var dropped: Dictionary[StringName, int] = {}
	var cells: Dictionary[Vector2i, bool] = {}
	for e: EditLog.WorldEdit in c.step(qs):
		if e.drop != null:
			dropped[e.drop.item] = e.drop.count
			cells[e.drop.cell()] = true
	for row: Array in Config.CORRUPTED_ELITE_DROPS:
		var item: StringName = row[0]
		var got: int = dropped.get(item, 0)
		if item == Config.ANY_CRYSTAL:  # R89: one of the three
			for id: StringName in dropped:
				got += dropped[id] if Element.CRYSTALS.has(id) else 0
		check_eq(got, row[1], "a corrupted elite drops %s" % item)
	check_eq(cells.size(), 1, "all of it on one tile (one F)")


## The three kinds from their own sheets, the spits and the pools, and what a spit leaves when it ends.
func _check_views() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var entities: Node2D = Node2D.new()
	var ground: Node2D = Node2D.new()
	add_node(entities)
	add_node(ground)
	var view: HereticKindsView = HereticKindsView.new()
	view.setup(a, entities, ground)
	for k: StringName in [HereticSim.HOUND, HereticSim.BLOATED, HereticSim.ROOT]:
		for elite: bool in [false, true]:
			var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), k, elite)
			var body: Heretic = Heretic.new()
			entities.add_child(body)
			a._start_attack(h, Vector2.RIGHT)
			for t: int in h.telegraph() + 2:
				h.state_ticks = t
				body.show_sim(h)
			var sheet: String = body.body.texture.resource_path
			check(sheet.begins_with(HereticArt.CORRUPTED_DIR + String(k)) and sheet.contains("_elite") == elite, "%s drawn from its own sheet: %s" % [k, sheet])
			check(is_equal_approx(body.rig.scale.y, Heretic.ELITE_SCALE if elite else 1.0), "%s: drawn at its size (R84: an elite the same)" % k)
	put_pool(a, C.feet(Vector2i(14, 10)))
	a._spit(a.heretics[-1])
	view.sync()
	check(view.spits.size() == 3 and a.pools.size() == 1, "the spits are drawn")
	for n: Node2D in view.spits.values():
		check(n.get_child_count() > 0, "a spit: its picture")
	for b: BossFight.Bolt in a.spits:
		b.done = true  # it hit something or is spent (Arena._step_bolt)
	a.spits.clear()
	view.sync()
	check(view.spits.is_empty() and view.splashes.size() == 3, "and go, with a splash each")
	for t: int in 60:
		view.sync()
	check(view.splashes.is_empty(), "that plays once")
	a.add_burst(Arena.BurstKind.GULP, a.heretics[-1].pos, float(Config.TILE))
	view.sync()
	view.sync()
	check_eq(view.splashes.size(), 1, "a spit swallowed: a splash at the mouth, once")
	for t: int in 60:
		view.sync()
	check(view.splashes.is_empty(), "and it goes, whether the burst is there still or not")
	a.bursts.clear()
	a._spit(a.heretics[-1])
	view.sync()
	a.on_emptied()
	view.sync()
	check(view.spits.is_empty() and view.splashes.is_empty(), "the map left with spits in the air: gone, no splash")
	# Review (12-12): its figures hidden (the local player left the map; CombatView's catch-up syncs it so before it shows again): a spit that
	# ended out of sight leaves no splash to play on the return, and one playing as the map was left is dropped.
	a._spit(a.heretics[-1])
	view.sync()
	entities.visible = false
	a.spits[0].done = true
	a.spits.clear()
	view.sync()
	check(view.spits.is_empty() and view.splashes.is_empty(), "a spit that ended out of sight: no splash")
	entities.visible = true
	a._spit(a.heretics[-1])
	view.sync()
	a.spits[0].done = true
	a.spits.clear()
	view.sync()
	check_eq(view.splashes.size(), 1, "in sight: its splash")
	entities.visible = false
	view.sync()
	check(view.splashes.is_empty(), "the map left while it plays: dropped")
	entities.visible = true
	a._spit(a.heretics[-1])
	view.sync()
	a.spits[0].done = true
	a.spits.clear()
	view.sync()  # cleared below with a splash still showing
	# Playtest dungeon2-9: a pool with a corrupted body in it darkens over a few syncs (the body reads on it) and comes back once it is empty.
	put_pool(a, C.feet(Vector2i(24, 10)))
	var pool: Arena.Fire = a.pools[-1]
	for h: HereticSim in a.heretics:
		h.state = HereticSim.State.DEAD  # the bodies above stood on (10, 10): nobody near the pool
	check(not HereticKindsView.occupied(a, pool), "an empty pool")
	var stander: HereticSim = a.spawn_heretic(pool.pos + Vector2(3, 2), HereticSim.BLOATED)
	view.sync()
	var dim: float = view.pool_dim.get(pool.id, 0.0)
	check(dim > 0.0 and dim < 1.0, "a bloated one in it: the pool starts to darken (%.2f)" % dim)
	for t: int in ceili(1.0 / HereticKindsView.OCCUPIED_STEP):
		view.sync()
	check_eq(view.pool_dim.get(pool.id, 0.0), 1.0, "then is dark under it")
	stander.state = HereticSim.State.DEAD
	for t: int in ceili(1.0 / HereticKindsView.OCCUPIED_STEP) + 1:
		view.sync()
	check_eq(view.pool_dim.get(pool.id, 0.0), 0.0, "and lit again once nobody stands in it")
	view.clear()
	for n: Node2D in [entities, ground]:
		n.get_parent().remove_child(n)
		n.free()


## The poses: the hound's leap held through the lunge, then its bite; the bloated one's swell from its sheet, alive or killed, its
## widest column just before the burst, then the heap; the root's spit column on the spit. A pool's picture by its size.
func _check_poses() -> void:
	var hound: HereticSim = K.posed(HereticSim.HOUND, false, HereticSim.State.ATTACK, 0)
	var tel: int = hound.telegraph()
	var seen: Array = []
	for t: int in tel + 18:
		hound.state_ticks = t
		var p: Array = HereticArt.pose(hound)
		if not seen.has(p):
			seen.append(p)
	check_eq(seen, [["attack", 1], ["attack", 2], ["attack", 3], ["attack", 4], ["attack", 5]], "the crouch, its hold, the leap held")
	var a: Arena = K.kind_arena(C.open_world(Vector2i(40, 20)))
	var none: Array[Player] = []
	a._end_charge(hound, false, none)
	check_eq(HereticArt.pose(hound), ["attack", 6], "the lunge over: the bite")
	hound.cooldown -= HereticArt.LAND_TICKS
	check_eq(HereticArt.pose(hound), ["attack", 7], "it rests low on its legs")
	hound.cooldown = hound.cooldown_ticks() - hound.num_i("rest")
	check_eq(HereticArt.pose(hound), ["idle", hound.frame()], "then on its feet")
	hound.has_target = true
	a._start_attack(hound, Vector2.RIGHT)
	a.stun_heretic(hound, 5)
	hound.stun_ticks = 0
	check_eq(hound.state, HereticSim.State.CHASE, "stunned out of its crouch")
	check_eq(HereticArt.pose(hound), ["idle", hound.frame()], "no bite after the stun")
	var bloated: HereticSim = K.posed(HereticSim.BLOATED, false, HereticSim.State.ATTACK, 0)
	check_eq(HereticArt.pose(bloated), ["attack", 1], "the bloated one starts to swell")
	bloated.state_ticks = bloated.telegraph() - 1
	check_eq(HereticArt.pose(bloated), ["attack", 6], "its widest just before it bursts")
	bloated.hp = 0
	bloated.state = HereticSim.State.DEAD
	bloated.state_ticks = 0
	bloated.burst_in = bloated.num_i("death_swell")
	check_eq(HereticArt.pose(bloated), ["attack", 1], "killed: its body swells the same way")
	bloated.burst_in = 1
	check_eq(HereticArt.pose(bloated), ["attack", 6], "to its widest")
	bloated.burst_in = 0
	bloated.state_ticks = 999
	check_eq(HereticArt.pose(bloated), ["death", 6], "burst: the heap")
	var root: HereticSim = K.posed(HereticSim.ROOT, false, HereticSim.State.ATTACK, 0)
	root.state_ticks = root.telegraph()
	check_eq(HereticArt.pose(root), ["attack", 5], "the root's spit column on the spit")
	check(HereticKindsView.pool_fx(bloated.num("pool_radius_px")) == "pool" and HereticKindsView.pool_fx(bloated.num("elite_pool_radius_px")) == "pool_big",
		"a pool's picture by its size")


## The second dungeon: its own tiles and silver, the corrupted floor as a dual grid that stops at the walls and follows a purify and a
## wall; its entrance's own pictures, the seal glowing.
func _check_map() -> void:
	var d: WorldData = DungeonGen.generate2(Config.DEFAULT_SEED)
	var view: CaveView = CaveView.new()
	_nodes.append(view)
	view.setup(d)
	check(view.table.tile_set.resource_path == TilesetBuilder.DUNGEON2_FABLE_PATH and view.chunk_layer(Vector2i.ZERO).modulate == Color.WHITE, "its own tiles, no tint")
	check(CaveView.tileset_path(Config.MAP_DUNGEON) == TilesetBuilder.DUNGEON1_FABLE_PATH, "the first dungeon has its own")
	var v: Dictionary[String, int] = view.verify()
	check(v["missing"] + v["mismatches"] + v["overlay_mismatches"] == 0 and view.patches.size() == Purify.corrupted_count(d), "drawn as the data says: %s" % v)
	# Every silver tile, mirrored (quality pass 1211: ore_flipped) or not, until both kinds were seen: its own picture, and its glint unshaded
	# on an ore pixel, mirrored with it.
	var silver_seen: Dictionary[bool, bool] = {}
	var silver_ok: bool = true
	for c: Vector2i in Walls.ore_cells(d):
		if Walls.ore_at(d, c) == Walls.ORE_SILVER:
			var ore_sp: Sprite2D = view.ores[c]
			var glint: Sprite2D = ore_sp.get_node_or_null(^"Glint") as Sprite2D
			var bright: Vector2i = Vector2i(glint.position) if glint != null else Vector2i.ZERO
			if glint != null and ore_sp.flip_h:  # the glint's bright end, back in the unmirrored picture
				bright.x = Config.TILE - 2 - bright.x
			silver_ok = silver_ok and CaveView.SILVER.has(ore_sp.texture.resource_path) and glint != null \
				and (glint.material as CanvasItemMaterial).light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED \
				and glint.flip_h == ore_sp.flip_h and ore_sp.texture.get_image().get_pixelv(bright).a > 0.5
			silver_seen[ore_sp.flip_h] = true
			if silver_seen.size() == 2:
				break
	check(silver_ok and silver_seen.size() == 2,
		"silver twinkles unshaded on its ore, mirrored or not (playtest dungeon2-11: told from iron under a torch; seen %s)" % silver_seen)
	# Polish 3 (1211): no silver picture reaches the tile's top row (with the floor north of its wall that row is the floor's, the lump sat on
	# the lip; fable-dungeon2 build.py ORE_TOP, as variant d), and none goes below row 11 (a faced wall shows rows 0-10)
	var rows: Array[Vector2i] = []
	for path: String in CaveView.SILVER:
		var used: Rect2i = (load(path) as Texture2D).get_image().get_used_rect()
		rows.append(Vector2i(used.position.y, used.end.y - 1))
	check(rows.all(func(r: Vector2i) -> bool: return r.x >= 1 and r.y <= 11), "the silver variants' rows (top, bottom) inside 1..11: %s" % [rows])
	for c: Vector2i in Walls.ore_cells(d):
		if Walls.ore_at(d, c) != Walls.ORE_SILVER:
			check(view.ores[c].get_node_or_null(^"Glint") == null, "other ore does not")
			break
	check(CaveView.glint_on(0) and not CaveView.glint_on(CaveView.SILVER_GLINT_ON_MS), "the twinkle is short")
	var over: int = 0
	for at: Vector2i in view.patch_cells:
		var img: Image = view.patch_cells[at].texture.get_image()
		for i: int in 4:
			var c: Vector2i = at + CaveView.CORNERS[i]
			if (Walls.is_wall(d, c) or Walls.is_face(d, c)) and not img.get_region(Rect2i(CaveView.CORNERS[i] * 8, Vector2i(8, 8))).is_invisible():
				over += 1
	check_eq(over, 0, "no corrupted floor over a wall or its face")
	var stain: Vector2i = view.patches.keys()[0]
	d.set_value(WorldData.Layer.CORRUPTION, stain, 0)
	view.redraw_patch(stain)
	check(not view.patches.has(stain) and view.verify()["overlay_mismatches"] == 0, "a purified tile is drawn clean")
	stain = view.patches.keys()[0]
	d.set_value(WorldData.Layer.WALL, stain, Walls.pack(Walls.KIND_ROCK, 0))
	view.redraw_wall(stain)
	check(not view.patches.has(stain) and view.verify()["overlay_mismatches"] == 0, "a wall on it covers it")
	var sealed: Texture2D = FixtureView.entrance2_texture(false)
	check(sealed == FixtureView.FABLE_ENTRANCE2_SEALED and FixtureView.entrance2_texture(true) == FixtureView.FABLE_ENTRANCE2_OPEN
		and sealed.get_size() == FixtureView.FABLE_ENTRANCE.get_size(), "the second entrance's own pictures on the first one's canvas")
	var s: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	SpreadTest.put(s, SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(s)))
	var layers: Array[Node2D] = [Node2D.new(), Node2D.new(), Node2D.new()]
	_nodes.append_array(layers)
	var fx: FixtureView = FixtureView.new()
	_nodes.append(fx)
	fx.setup(s, layers[0], layers[1], layers[2])
	var n: Node2D = fx.nodes[SurfaceGen.entrance2_rect(s).position]
	var arch: Sprite2D = n.get_node(^"Arch") as Sprite2D
	check(n.name == &"Entrance2Sealed" and arch.texture == sealed and arch.modulate == Color.WHITE and n.get_node_or_null(^"Seal") != null
		and (n.get_node(^"Seal") as Sprite2D).material == FixtureView.unshaded_material(), "drawn sealed, the seal glowing")


## The corrupted's own manifest (HereticArt.CORRUPTED_MANIFEST, its files relative to its folder): here a hound made of the
## flagellant's rows. With it the kind is drawn from those sheets, uncoloured and in its own shape.
func _check_art_seam() -> void:
	var before: Dictionary = HereticArt.manifest()
	HereticArt._manifest = before.duplicate(true)
	var kinds: Dictionary = HereticArt._manifest["kinds"]
	var fx: Dictionary = HereticArt._manifest["fx"]
	kinds.erase("hound")
	fx.erase("spit")
	var like: Dictionary = kinds["flagellant"]
	var rows: Dictionary = like["anims"]
	var anims: Dictionary = rows.duplicate(true)
	anims["attack"] = anims["windup"]
	HereticArt._add_manifest({"kinds": {"hound": {"anims": anims}, "knife": {}}, "fx": {"spit": fx["flask"]}}, HereticArt.DIR)
	check(HereticArt.has_kind(HereticSim.HOUND) and not HereticArt.anim_row(HereticSim.KNIFE, "walk").is_empty(), "a kind added, the heretics' own kept")
	var h: HereticSim = HereticSim.new()
	h.make(HereticSim.HOUND, false)
	var view: Heretic = Heretic.new()
	_nodes.append(view)
	view.show_sim(h)
	check(view.body.texture.resource_path == HereticArt.DIR + "heretic_flagellant_f01_idle.png" and view.body.modulate == Color.WHITE \
		and view.rig.scale == Vector2.ONE, "drawn from its own sheet")
	h.state = HereticSim.State.ATTACK
	h.state_ticks = h.telegraph() + 1
	view.show_sim(h)
	check_eq(view.fable_anim, "charge", "its lunge the charge loop")
	check(HereticArt.texture(HereticArt.text(HereticArt.fx_row("spit"), "file")) != null, "an effect's file too")
	HereticArt._manifest = before


## 2-4b: a session has three maps, the second dungeon too (v19); its host plays the solo world's second dungeon and writes it back.
func _check_session() -> void:
	check(Config.MAP_COUNT == 4 and NetProtocol.valid_map(Config.MAP_DUNGEON2) and NetProtocol.valid_map(Config.MAP_DUNGEON3) and not NetProtocol.valid_map(Config.MAP_COUNT)
		and NetProtocol.VERSION == WIRE_VERSION, "a session has three maps, and the third dungeon where the host has it")
	var below: WorldData = DungeonGen.generate2(Config.DEFAULT_SEED)
	var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: surface(Config.DEFAULT_SEED), Config.MAP_DUNGEON: DungeonGen.generate(Config.DEFAULT_SEED)}
	var live: WorldSave.Live = SaveWorldTest.Rig.on_maps(maps, Config.DEFAULT_SEED).live()
	check(WorldSave.read(WorldSave.capture(live)).ok(), "a world without a second dungeon saves and reads")
	live.maps[Config.MAP_DUNGEON2] = below
	var saved: WorldSave.Saved = WorldSave.read(WorldSave.capture(live))
	if not check(saved.ok() and saved.maps.has(Config.MAP_DUNGEON2), "the solo world with it reads: %s" % saved.error):
		return
	var helper: NetSavesTest = NetSavesTest.new()
	helper.tree = tree
	helper.rig_dungeon2 = true
	var r: NetCombatTest.Rig = helper._rig_with("paladin", saved, null)
	var a2: Arena = r.host.arenas.get(Config.MAP_DUNGEON2, null)
	check(a2 != null and a2.kinds_on and a2.boss != null and a2.boss.saint()
		and r.host.s.world_of(Config.MAP_DUNGEON2).data.content_hash() == below.content_hash(),
		"the host plays the file's second dungeon (its kinds; 2-4c: its saint)")
	var out: WorldSave.Saved = WorldSave.read(WorldSave.capture(r.host.live_world("rig", saved.ticks)))
	check(out.ok() and out.maps.has(Config.MAP_DUNGEON2) and out.maps[Config.MAP_DUNGEON2].content_hash() == below.content_hash(),
		"and writes it back as it was: %s" % out.error)
	helper._free_rig(r)
	saved.maps.erase(Config.MAP_DUNGEON2)
	r = helper._rig_with("paladin", saved, null)
	check(r.host.s.world_of(Config.MAP_DUNGEON2).data.content_hash() == below.content_hash(),
		"a world a room made before v19 gets the seed's (as offline)")
	helper._free_rig(r)
	failures.append_array(helper.failures)


# --- the offline game ------------------------------------------------------------------------------------------------

func _open(args: Array) -> Main:
	var all: PackedStringArray = ["--save-dir=" + _dir]
	for a: Variant in args:
		all.append(str(a))
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(all)
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	if main.player != null:
		main.player.local_input = false
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


## The second dungeon of `world_seed` as generated, and the sealed tomb where `d` has it (WorldRules.place_tomb; none there: not the same).
static func _with_tomb(world_seed: int, d: WorldData) -> String:
	var fresh: WorldData = DungeonGen.generate2(world_seed)
	for e: EditLog.WorldEdit in Tomb.edits(Tomb.on(d), WorldData.PLACEABLE_TOMB_SEALED):
		EditLog.apply_to_data(fresh, e)
	return fresh.content_hash() if Tomb.on(d).has_area() else ""


## The format 1 fixture (a world from before the second dungeon) opened offline: it gets its entrance and a fresh second dungeon, F at the seal
## refuses, the altar's tier 1 opens it, the trip there and back; saved and opened again everything stands where it was.
func _check_main() -> void:
	var path: String = SaveStore.new(_dir).world_path("Old")
	SaveWorldTest._write(path, FileAccess.get_file_as_bytes(SaveWorldTest.FIXTURE_WORLD))
	var main: Main = await _open(["--world=Old", "--test-no-spawns"])
	var way: Rect2i = SurfaceGen.entrance2_rect(main.world.data)
	if not check(way.has_area() and main.worlds.has(Config.MAP_DUNGEON2), "an old world gets the second entrance and dungeon"):
		_quit(main)
		return
	var below: GameWorld = main.worlds[Config.MAP_DUNGEON2]
	check(below.data.content_hash() == _with_tomb(main.world.data.world_seed, below.data) and not below.visible, "its seed's and the tomb, hidden")
	main.world_progress().altar_tier = 0
	main.world.altar_tier_changed()
	main.player.teleport(main.world.arrival_point(Config.MAP_DUNGEON2))
	main.player.aim_sector = Aim.Sector.NORTH
	check(main.world.fixtures.verify()["mismatches"] == 0 and main.world.fixtures.nodes[way.position].name == &"Entrance2Sealed", "drawn sealed")
	check(main.pick_up() and main.current_map == Config.MAP_SURFACE, "F at the seal is refused")
	var said: PackedStringArray = main.prompt_for(main.player)
	check(said.size() == 2 and said[1].contains("봉인됨"), "the prompt says so: %s" % str(said))
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	main.world.altar_tier_changed()
	check(main.world.fixtures.nodes[way.position].name == &"Entrance2Open" and main.world.fixtures.verify()["mismatches"] == 0, "tier 1: drawn open")
	check(main.pick_up() and main.current_map == Config.MAP_DUNGEON2, "F goes down")
	check(main.player.data == below.data and below.visible, "the player stands in the second dungeon")
	check(below.view_check()["mismatches"] + below.view_check()["overlay_mismatches"] == 0 and below.cave.patches.size() > 0, "it is drawn, its corrupted floor too")
	check(main.arenas[Config.MAP_DUNGEON2].kinds_on and main.arenas[Config.MAP_DUNGEON2].boss.saint(), "its arena: the kinds, the corrupted saint (R77)")
	var stain: Vector2i = below.cave.patches.keys()[0]
	var corrupted: int = Purify.corrupted_count(below.data)
	main.apply_purify(below, Purify.channel_done(below.data, stain), "channel", stain, main.player)
	check(not below.cave.patches.has(stain) and Purify.corrupted_count(below.data) < corrupted and below.view_check()["overlay_mismatches"] == 0,
		"its floor can be purified like the ash, and is drawn clean")
	await await_frames(2)
	var mined: String = below.data.content_hash()
	main.travel(Config.MAP_SURFACE)
	check_eq(Aim.feet_cell(main.player.sim_position), Aim.feet_cell(DungeonGen.arrival_below(way)), "back up: in front of the second entrance")
	# a client that lost its host plays on without this map: the open entrance says it is closed
	main.worlds.erase(Config.MAP_DUNGEON2)
	main.player.aim_sector = Aim.Sector.NORTH
	said = main.prompt_for(main.player)
	check(said.size() == 2 and said[1].contains("닫혀 있음"), "no second dungeon here: the prompt says closed: %s" % str(said))
	check(main.pick_up() and main.current_map == Config.MAP_SURFACE and ", ".join(main.hud._note_texts).contains("닫혀"), "and F says so too")
	# 2-4b: a client has an empty world for it (filled by its map entry); one that lost its host before going down plays on with it empty
	main.add_dungeon(false, Config.MAP_DUNGEON2)
	var empty: GameWorld = main.worlds[Config.MAP_DUNGEON2]
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	said = main.prompt_for(main.player)
	check(empty.data == null and said.size() == 2 and said[1].contains("닫혀 있음"), "an empty second dungeon: the prompt says closed: %s" % str(said))
	check(main.pick_up() and main.current_map == Config.MAP_SURFACE and main.hud._note_texts.size() == 1 and main.hud._note_texts[0].contains("닫혀"),
		"and F says so too: %s" % str(main.hud._note_texts))
	main.remove_child(empty)
	empty.free()
	main.worlds[Config.MAP_DUNGEON2] = below
	var rare: Vector2i = main.world.data.rare_zone.center
	main.save_now("test")
	_quit(main)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var s: WorldSave.Saved = WorldSave.read(bytes)
	check(s.ok() and bytes.decode_u16(4) == WorldSave.FORMAT_VERSION and s.maps.size() == 3 and s.maps[Config.MAP_DUNGEON2].content_hash() == mined, "saved with its three maps: %s" % s.error)
	var again: Main = await _open(["--world=Old", "--test-no-spawns"])
	check(SurfaceGen.entrance2_rect(again.world.data) == way and again.world.data.footprints(WorldData.PLACEABLE_ENTRANCE2).size() == 1, "reopened: the entrance where it was")
	check_eq(again.worlds[Config.MAP_DUNGEON2].data.content_hash(), mined, "the second dungeon as it was left")
	check_eq(again.world.data.rare_zone.center, rare, "the rare zone did not move")
	_quit(again)


static func corrupted_by(d: WorldData, zone: int) -> int:
	return d.layers[WorldData.Layer.CORRUPTION].count(zone)


## The solo game says once what it was when a root's spit burst a bloated one, and only of one in his sight (Main._note_belly).
func _check_belly_note() -> void:
	var main: Main = await _open(["--world=Belly", "--no-save", "--test-no-spawns", "--class=paladin"])
	main.travel(Config.MAP_DUNGEON2)
	main.ensure_combat(Config.MAP_DUNGEON2)
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	var at: Vector2 = main.player.sim_position
	var far: Vector2 = a.boss.sim.home
	for row: Array in [[far, "foe", 0], [at, "player", 0], [at, "foe", 1], [at, "foe", 1]]:
		var where: Vector2 = row[0]
		var root: HereticSim = a.spawn_heretic(where, HereticSim.ROOT)
		a._start_attack(root, Vector2.RIGHT)
		a._spit(root)
		var spit: BossFight.Bolt = a.spits[-1]
		main.combat_views[Config.MAP_DUNGEON2].sync(main.players_on(Config.MAP_DUNGEON2))
		a._stop_bolt(spit, str(row[1]))
		a.spits.clear()
		main.combat_views[Config.MAP_DUNGEON2].sync(main.players_on(Config.MAP_DUNGEON2))
		main._guide_tick()
		check_eq(main.hud._note_texts.count(NamesKo.SPIT_BURST), row[2], "a spit that ended by \"%s\" %s: said so often" % [row[1], "far off" if where == far else "in sight"])
	# A guest's machine hears only that it came to its end, and sees who stands there.
	var view: HereticKindsView = main.combat_views[Config.MAP_DUNGEON2].kinds_view
	for kind: StringName in [HereticSim.HOUND, HereticSim.BLOATED]:
		a.heretics.clear()
		a.spawn_heretic(at, kind)
		var heard: BossFight.Bolt = BossFight.Bolt.new()
		heard.stopped_by = "spent"
		for up: float in [0.0, Config.BODY_HIT_HEIGHT_PX - 2.0]:
			heard.pos = at + Combat.lifted(up) - Combat.lifted(Config.SHOT_DRAW_LIFT_PX)
			check_eq(view.in_belly(heard), kind == HereticSim.BLOATED, "a guest: a spit that ended %.0f px up a %s" % [up, kind])
		heard.pos = at + Vector2(60, 0)
		check(not view.in_belly(heard), "a guest: one that ended beside a %s" % kind)
	_quit(main)


## The format 3 fixture opened offline: its spread goes on as saved beside the new source. The seal broken, the second entrance spreads and the
## miner digs at a root below; saved and opened again, the land it took, the five sources and the corrupted below are as they were.
func _check_format3() -> void:
	var old: PackedByteArray = FileAccess.get_file_as_bytes(FIXTURE_V3)
	var v3: WorldSave.Saved = WorldSave.read(old)
	if not check(old.decode_u16(4) == 3 and v3.ok() and SaveWorldTest.only_his_goods(v3) and v3.maps.size() == 2 and v3.spread.sources.size() == 4,
			"the format 3 fixture reads exactly, without a second dungeon: %s %s" % [v3.error, " ".join(v3.fitted)]):
		return
	var path: String = SaveStore.new(_dir).world_path("Three")
	SaveWorldTest._write(path, old)
	var main: Main = await _open(["--world=Three", "--spread-fast", "--test-no-spawns"])
	var sp: CorruptionSpread = main.spread
	var kept: bool = sp.sources.size() == 5 and sp.clock == v3.spread.clock
	for i: int in 4:
		kept = kept and sp.sources[i].rng.state == v3.spread.sources[i].rng_state and sp.sources[i].hp == v3.spread.sources[i].hp \
			and sp.sources[i].rect.position == v3.spread.sources[i].cell
	check(kept and sp.sources[1].hp == Config.ASH_SHRINE_HP - 20, "its four sources and clock go on as saved")
	var below: GameWorld = main.worlds[Config.MAP_DUNGEON2]
	check(sp.sources[4].zone == CorruptionSpread.ENTRANCE2_ZONE and not sp.active(sp.sources[4]) \
		and below.data.content_hash() == _with_tomb(v3.world_seed, below.data), "a fresh fifth, sealed, and a fresh second dungeon")
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	main.world.altar_tier_changed()
	for i: int in Config.SPREAD_FAST_INTERVAL_TICKS * 6:
		main._physics_process(1.0 / 60.0)
	var taken: int = corrupted_by(main.world.data, CorruptionSpread.ENTRANCE2_ZONE)
	check(taken >= 5, "open, the second entrance spreads in play (%d tiles)" % taken)
	# below: a root a real pickaxe swing of the miner digs at, an elite hound
	main.spawn("miner")
	main.travel(Config.MAP_DUNGEON2)
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	var t: Vector2i = Aim.feet_cell(main.player.sim_position) + Vector2i(1, 1)
	var root: HereticSim = a.spawn_heretic(Arena.spawn_feet(t), HereticSim.ROOT)
	var hound: HereticSim = a.spawn_heretic(Arena.spawn_feet(a.spawn_cells[0]), HereticSim.HOUND, true)
	main.player.aim_sector = Aim.sector(root.pos - main.player.sim_position, main.player.aim_sector)
	main._on_action_impact(Mining.PICKAXE, RigData.Anim.PICKAXE, t)
	check(a.stat("roots_dug") == 1 and root.max_hp() - root.hp >= root.num_i("dig_damage"), "the miner's swing digs at the root (hp %d)" % root.hp)
	root.hp = 7
	hound.hp = 31
	main.travel(Config.MAP_SURFACE)
	var land: PackedByteArray = main.world.data.layers[WorldData.Layer.CORRUPTION].duplicate()
	var state: int = sp.sources[4].rng.state
	main.save_now("test")
	_quit(main)
	var again: Main = await _open(["--world=Three", "--test-no-spawns"])
	check(again.world.data.layers[WorldData.Layer.CORRUPTION] == land and again.world.data.footprints(WorldData.PLACEABLE_ASH_SHRINE).size() == Config.ASH_ZONE_COUNT,
		"reopened: the spread land and the small shrines as they were")
	check(again.spread.sources.size() == 5 and again.spread.sources[4].rng.state == state and again.spread.active(again.spread.sources[4]) \
		and again.spread.sources[4].zone == CorruptionSpread.ENTRANCE2_ZONE, "the second entrance's source too, open")
	var found: PackedStringArray = []
	for h: HereticSim in again.arenas[Config.MAP_DUNGEON2].heretics:
		found.append("%s %s %d %s" % [h.kind, h.elite, h.hp, h.pos])
	check_eq(found, PackedStringArray(["root false 7 %s" % root.pos, "hound true 31 %s" % hound.pos]), "and the corrupted below")
	_quit(again)
