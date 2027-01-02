extends "res://tests/base_test.gd"
## 2-3 (● gameplay-design §3.7 R70; offline first): the corruption's slow spread (world/corruption_spread.gd). Its rate (one tile per
## active source every interval), where it never goes (the light + CROP_CORRUPTION_REACH_TILES, the start village, the rare zone, its
## reach), a broken small shrine stopping its zone and a broken dungeon shrine stopping the entrance, purified land taken again, its own
## random streams (the generator's golden hash and the arena's stream do not move), the shrines' placement (not in generate()), the
## arena's blows on them, the world file (format 3, SPRD; format 1 and 2 files still open) and the offline game (Main, --spread-fast, an
## old world given its shrines), 2-4a a session's host going on with a solo world's spread.

const TICK: float = 1.0 / 60.0
const SEED: int = 5
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const NetSavesTest := preload("res://tests/test_net_saves.gd")
const NetCombatTest := preload("res://tests/test_net_combat.gd")

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_spread_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_generator()
	_check_rate()
	_check_scan()
	_check_look_ahead()
	_check_limits(Village.Kind.NONE)
	_check_limits(Village.Kind.FRONT)
	_check_limits(Village.Kind.OAK)
	_check_limits(Village.Kind.NEAR)
	_check_limits(Village.Kind.RIVER)
	_check_shrine_break()
	_check_entrance()
	_check_purified_again()
	_check_streams()
	_check_arena()
	_check_real_blows()
	_check_shot_beside()
	_check_save()
	_check_session_host()
	await _check_main()
	await _check_old_world()
	SaveWorldTest._remove_dir(_dir)
	return failures


# --- helpers -------------------------------------------------------------------------------------------------------

static func put(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		EditLog.apply_to_data(d, e)


## A surface (with its start village when `village`) and its dungeon, the small shrines put down as the offline game does, and the spread on them.
static func spread_on(seed: int, village: int = Village.Kind.NONE) -> CorruptionSpread:
	var d: WorldData = SurfaceGen.generate(seed, Config.MAP_SIZE, village)
	put(d, SurfaceGen.ash_shrine_edits(SurfaceGen.ash_shrine_spots(d, d.ash_centres)))
	var sp: CorruptionSpread = CorruptionSpread.new()
	sp.setup(d, DungeonGen.generate(seed), seed, d.ash_centres)
	return sp


static func spread_ticks(sp: CorruptionSpread, n: int) -> void:
	for i: int in n:
		put(sp.data, sp.spread_now())


static func tile_centre(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE


# --- the generator and the placement --------------------------------------------------------------------------------

func _check_generator() -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	check_eq(d.content_hash(), SurfaceGen.GOLDEN_HASH, "generate() is as it was (the shrines are not in it)")
	check(d.footprints(WorldData.PLACEABLE_ASH_SHRINE).is_empty(), "no small shrine in a generated world")
	check_eq(d.ash_centres.size(), Config.ASH_ZONE_COUNT, "the generator names its ash zones' middles")
	var again: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	again.ash_centres.clear()  # as a loaded world has none
	again.ash_first.clear()
	check_eq(SurfaceGen.ash_zones_of(again), d.ash_centres, "a loaded world's zones come from generating its seed again")
	check(not d.ash_first.is_empty() and again.ash_first == d.ash_first, "and the tiles of its first ash")
	# seed 43's world made before the zones' middles kept off the start village keeps the zones it was made with, its shrines not down yet
	for before: bool in [false, true]:
		var made: WorldData = SurfaceGen.generate(43, Config.MAP_SIZE, Village.Kind.FRONT, before)
		var loaded: WorldData = SurfaceGen.generate(43, Config.MAP_SIZE, Village.Kind.FRONT, before)
		loaded.ash_centres.clear()
		check_eq(SurfaceGen.ash_zones_of(loaded), made.ash_centres, "a loaded village world has the zones it was made with (before the rule: %s)" % before)
	check_ne(SurfaceGen.generate(43, Config.MAP_SIZE, Village.Kind.FRONT).ash_centres, SurfaceGen.generate(43, Config.MAP_SIZE, Village.Kind.FRONT, true).ash_centres,
		"seed 43 is one the rule changed")
	for seed: int in [1, 2, 3, 7, 11, 35, 81]:
		for village: int in [Village.Kind.NONE, Village.Kind.FRONT, Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]:
			var w: WorldData = SurfaceGen.generate(seed, Config.MAP_SIZE, village)
			var spots: Array[Vector3i] = SurfaceGen.ash_shrine_spots(w, w.ash_centres)
			var ok: bool = spots.size() == w.ash_centres.size()
			for s: Vector3i in spots:
				ok = ok and SurfaceGen.ash_shrine_spot_ok(w, Vector2i(s.x, s.y)) and w.get_value(WorldData.Layer.CORRUPTION, Vector2i(s.x, s.y)) != 0
			check(ok, "seed %d village %s: a shrine on every zone's ash, on a free tile (%d of %d)" % [seed, village, spots.size(), w.ash_centres.size()])
			put(w, SurfaceGen.ash_shrine_edits(spots))
			check_eq(w.footprints(WorldData.PLACEABLE_ASH_SHRINE).size(), spots.size(), "seed %d: one-tile shrines put down" % seed)
	# the entrance is never wholly inside the light's margin (without the village, the seeds where it was): it has a tile to take
	var dead: PackedInt32Array = []
	for seed: int in [1, 2, 45, 48, 51, 58, 110]:
		var sp: CorruptionSpread = spread_on(seed)
		if sp.sources[0].kind != CorruptionSpread.Kind.ENTRANCE or sp.candidates(sp.sources[0], CorruptionSpread.guard_zone(sp.data)).is_empty():
			dead.append(seed)
	check(dead.is_empty(), "the entrance has a tile its corruption may take (seeds without one: %s)" % dead)
	# an old world's first solo load: no shrine by a saved body, on a spawn slot, or on the light's margin (an altar moved by a zone)
	var o: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var plain: Array[Vector3i] = SurfaceGen.ash_shrine_spots(o, o.ash_centres)
	var first: Vector2i = Vector2i(plain[0].x, plain[0].y)
	var bodies: Array[Vector2] = [Arena.spawn_feet(first)]
	var kept: Array[Vector3i] = SurfaceGen.ash_shrine_spots(o, o.ash_centres, bodies)
	check(kept.size() == plain.size() and maxi(absi(kept[0].x - first.x), absi(kept[0].y - first.y)) > 1 and kept[1] == plain[1],
		"a saved heretic's or creature's tile and the ring round it are kept clear (%s -> %s)" % [plain[0], kept[0]])
	var clear: Dictionary[Vector2i, bool] = SurfaceGen.shrine_keep_clear(o, [] as Array[Vector2])
	var slots_kept: bool = not clear.is_empty()
	for t: Vector2i in clear:
		slots_kept = slots_kept and not SurfaceGen.ash_shrine_spot_ok(o, t, clear)
	check(slots_kept, "the altar's spawn slots' tiles are kept clear (%d)" % clear.size())
	var z0: Vector3i = o.ash_centres[0]
	o.altar_rect = Rect2i(Vector2i(z0.x + 2, z0.y), Config.ALTAR_FOOTPRINT)
	var by_altar: Array[Vector3i] = SurfaceGen.ash_shrine_spots(o, o.ash_centres)
	var off_margin: bool = true
	for z: Vector3i in by_altar:
		off_margin = off_margin and z.z != z0.z and not CorruptionSpread.guarded(o, Vector2i(z.x, z.y), CorruptionSpread.guard_zone(o))
	check(off_margin and by_altar.size() == o.ash_centres.size() - 1, "an altar moved by a zone: that zone gets no shrine in the light's margin")


# --- the rule ------------------------------------------------------------------------------------------------------

func _check_rate() -> void:
	var sp: CorruptionSpread = spread_on(SEED)
	check_eq(sp.sources.size(), 1 + Config.ASH_ZONE_COUNT, "the entrance and a shrine per zone")
	check(sp.sources[0].kind == CorruptionSpread.Kind.ENTRANCE and sp.sources[0].zone == CorruptionSpread.ENTRANCE_ZONE, "the entrance first")
	var before: int = Purify.corrupted_count(sp.data)
	var early: int = 0
	for i: int in Config.SPREAD_INTERVAL_TICKS - 1:
		early += sp.step().size()
	check_eq(early, 0, "nothing in the first interval")
	var edits: Array[EditLog.WorldEdit] = sp.step()
	check_eq(edits.size(), 2 * sp.sources.size(), "every source takes one tile on the interval (CORRUPTION, then FLOOR)")
	var shaped: bool = true
	for k: int in range(0, edits.size(), 2):
		shaped = shaped and edits[k].layer == WorldData.Layer.CORRUPTION and edits[k + 1].layer == WorldData.Layer.FLOOR \
			and edits[k + 1].value == Terrain.ASH and edits[k].cell == edits[k + 1].cell and edits[k].value == sp.sources[k / 2].zone
	check(shaped, "each tile becomes its source's ash")
	put(sp.data, edits)
	for i: int in 9 * Config.SPREAD_INTERVAL_TICKS:
		put(sp.data, sp.step())
	check_eq(Purify.corrupted_count(sp.data) - before, 10 * sp.sources.size(), "ten intervals: ten tiles a source")
	for s: CorruptionSpread.Source in sp.sources:
		check_eq(s.taken, 10, "%s: ten tiles" % s.describe())


## The tiles a source may take, the rule written out plainly (CorruptionSpread.candidates reads the grids and must give the same list).
static func plain_scan(sp: CorruptionSpread, s: CorruptionSpread.Source, zone: SafeZone, taken: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var d: WorldData = sp.data
	var out: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if absi(x - s.rect.position.x) > 40 or tile_centre(c).distance_squared_to(s.centre_px()) > pow(s.radius_tiles() * Config.TILE, 2.0):
				continue
			var touches: bool = false
			for step: Vector2i in CorruptionSpread.STEPS:
				touches = touches or s.rect.has_point(c + step) or d.get_value(WorldData.Layer.CORRUPTION, c + step) == s.zone
			if touches and not taken.has(c) and d.get_value(WorldData.Layer.CORRUPTION, c) == 0 and d.terrain_at(c) == Terrain.GRASS \
					and not Village.near(d, c, SurfaceGen.VILLAGE_ASH_MARGIN) and d.get_value(WorldData.Layer.PLACEABLE, c) == 0 \
					and d.get_value(WorldData.Layer.WALL, c) == 0 and not d.has_floor_piece(c) and not CorruptionSpread.in_rare_zone(d, c) \
					and not CorruptionSpread.guarded(d, c, zone) and d.can_set_terrain(c, Terrain.ASH):
				out.append(c)
	return out


## The same list as the plain rule's while the land grows, with soil, walls, floor pieces and placeables left at its edge and tiles already taken.
func _check_scan() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var compared: int = 0
	var differ: int = 0
	for village: int in [Village.Kind.NONE, Village.Kind.FRONT, Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]:
		var sp: CorruptionSpread = spread_on(SEED, village)
		var d: WorldData = sp.data
		d.rare_zone = RareZone.place(d, SEED)
		var best: int = 1 << 30
		for again: int in 5:
			var t0: int = Time.get_ticks_usec()
			for s: CorruptionSpread.Source in sp.sources:
				sp.candidates(s, CorruptionSpread.guard_zone(d))
			best = mini(best, Time.get_ticks_usec() - t0)
		note("village %s: the scan of a fresh world's %d sources: %d us" % [village, sp.sources.size(), best])
		for k: int in 12:
			spread_ticks(sp, 25)
			for s: CorruptionSpread.Source in sp.sources:
				var zone: SafeZone = CorruptionSpread.guard_zone(d)
				var none: Dictionary[Vector2i, bool] = {}
				var all: Array[Vector2i] = plain_scan(sp, s, zone, none)
				var some: Dictionary[Vector2i, bool] = {}
				for n: int in mini(all.size(), 3):
					some[all[rng.randi_range(0, all.size() - 1)]] = true
				compared += all.size()
				differ += 0 if sp.candidates(s, zone) == all and sp.candidates(s, zone, some) == plain_scan(sp, s, zone, some) else 1
				if all.is_empty():
					continue
				var e: Vector2i = all[rng.randi_range(0, all.size() - 1)]
				match k % 4:
					0: d.set_value(WorldData.Layer.FLOOR, e + Vector2i(1, 1), Terrain.SOIL)
					1: d.set_value(WorldData.Layer.WALL, e, 1)
					2: d.set_value(WorldData.Layer.FLOOR_PIECE, e, 1)
					3: d.set_value(WorldData.Layer.PLACEABLE, e, WorldData.PLACEABLE_TORCH)
	check(differ == 0 and compared > 1000, "candidates() = the plain rule's list (%d tiles, %d lists differ)" % [compared, differ])


## Loop 12-23 (perf): step(), which looks for the sources' tiles in the ticks before the spread tick, takes the tiles spread_now() takes in one
## go: 300 spread ticks side by side, the ground changed on random ticks of the last ones (also under a tile already looked for).
func _check_look_ahead() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var ahead: CorruptionSpread = spread_on(SEED, Village.Kind.FRONT)
	var plain: CorruptionSpread = spread_on(SEED, Village.Kind.FRONT)
	for sp: CorruptionSpread in [ahead, plain] as Array[CorruptionSpread]:
		sp.data.rare_zone = RareZone.place(sp.data, SEED)
		sp.interval = 12
	var differ: int = 0
	var changed: int = 0
	var most: PackedInt32Array = []  # us, the longest step of each interval / the whole scan at once
	var at_once: PackedInt32Array = []
	for k: int in 300:
		most.append(0)
		for t: int in 12:
			if t >= 12 - ahead.sources.size() and rng.randi_range(0, 11) == 0:
				# A torch, soil or a wall on one of the tiles next to some source's land, as a player puts it there.
				var s: CorruptionSpread.Source = plain.sources[rng.randi_range(0, plain.sources.size() - 1)]
				var cands: Array[Vector2i] = plain.candidates(s, CorruptionSpread.guard_zone(plain.data))
				if not cands.is_empty():
					var c: Vector2i = cands[rng.randi_range(0, cands.size() - 1)]
					var layer: int = [WorldData.Layer.PLACEABLE, WorldData.Layer.FLOOR, WorldData.Layer.WALL][changed % 3]
					var value: int = [WorldData.PLACEABLE_TORCH, Terrain.SOIL, 1][changed % 3]
					ahead.data.set_value(layer, c, value)
					plain.data.set_value(layer, c, value)
					changed += 1
			var t0: int = Time.get_ticks_usec()
			var got: Array[EditLog.WorldEdit] = ahead.step()
			most[k] = maxi(most[k], Time.get_ticks_usec() - t0)
			var want: Array[EditLog.WorldEdit] = []
			if t == 11:
				t0 = Time.get_ticks_usec()
				want = plain.spread_now()
				at_once.append(Time.get_ticks_usec() - t0)
			differ += 0 if _told(got) == _told(want) else 1
			put(ahead.data, got)
			put(plain.data, want)
	check(differ == 0 and ahead.data.content_hash() == plain.data.content_hash(), "looked for ahead: the same tiles in the same order (%d ticks differ)" % differ)
	check(changed > 30 and ahead.stat("looked_ahead") > 300 and ahead.stat("looked_ahead") < ahead.stat("crept"),
		"most lists were ready, those on changed ground were looked for again (%d ready of %d taken, %d changes)" % [
		ahead.stat("looked_ahead"), ahead.stat("crept"), changed])
	most.sort()
	at_once.sort()
	note("the longest step of an interval: median %d us, p95 %d us; every source at once: median %d us, p95 %d us" % [most[150], most[285],
		at_once[150], at_once[285]])


static func _told(edits: Array[EditLog.WorldEdit]) -> PackedStringArray:
	var out: PackedStringArray = []
	for e: EditLog.WorldEdit in edits:
		out.append("%d %s %d" % [e.layer, e.cell, e.value])
	return out


## Where it never goes, with the land filled to its reach (`village`: a world with the start village).
func _check_limits(village: int) -> void:
	var sp: CorruptionSpread = spread_on(1, village)
	var d: WorldData = sp.data
	var a: Arena = Arena.new()
	a.setup(d, 1)
	var herd: Creatures = Creatures.new()
	herd.setup(d, 1, false)  # places the rare zone
	a.herd = herd
	var rare: RareZone = d.rare_zone
	if not check(rare != null, "the rare zone is placed"):
		return
	var was: PackedByteArray = d.layers[WorldData.Layer.CORRUPTION].duplicate()
	var was_floor: PackedByteArray = d.layers[WorldData.Layer.FLOOR].duplicate()
	var zone: SafeZone = SafeZone.for_world(d)
	var guard: SafeZone = CorruptionSpread.guard_zone(d)
	check(guard.center == zone.center and guard.radius == Config.safe_radius_px_at(1) and guard.radius > zone.radius,
		"village %s: the margin keeps from tier 1's light around the altar (R79: tier 2 cleanses instead)" % village)
	# guarded's per-axis reckoning = Farming.in_light on every tile of the square (the rule it stands for), around the light's edge
	var same: bool = true
	var reach: int = Config.CROP_CORRUPTION_REACH_TILES
	var ac: Vector2i = Vector2i(floori(guard.center.x / Config.TILE), floori(guard.center.y / Config.TILE))
	for gy: int in range(ac.y - 16, ac.y + 17):
		for gx: int in range(ac.x - 16, ac.x + 17):
			var brute: bool = false
			for oy: int in range(-reach, reach + 1):
				for ox: int in range(-reach, reach + 1):
					brute = brute or Farming.in_light(d, Vector2i(gx + ox, gy + oy), guard)
			same = same and brute == CorruptionSpread.guarded(d, Vector2i(gx, gy), guard)
	check(same, "village %s: guarded = a lit tile within the reach (Farming.in_light), tile by tile" % village)
	var withering: bool = false
	for y: int in d.size.y:
		for x: int in d.size.x:
			withering = withering or (Farming.in_light(d, Vector2i(x, y), zone) and Farming.near_corruption(d, Vector2i(x, y)))
	check(not withering, "village %s: no lit tile withers to start with" % village)
	spread_ticks(sp, 1200)
	check(sp.stat("full") > 0, "village %s: the sources fill their reach (%s)" % [village, sp.describe()])
	var bad_light: int = 0
	var bad_village: int = 0
	var bad_rare: int = 0
	var bad_reach: int = 0
	var bad_ground: int = 0
	var taken: int = 0
	var by_zone: Dictionary[int, CorruptionSpread.Source] = {}
	for s: CorruptionSpread.Source in sp.sources:
		by_zone[s.zone] = s
	var rare_r: int = rare.radius + Config.RARE_ZONE_ASH_CLEARANCE_TILES
	for i: int in was.size():
		var v: int = d.layers[WorldData.Layer.CORRUPTION][i]
		if v == was[i]:
			continue
		taken += 1
		var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		if CorruptionSpread.guarded(d, c, guard):
			bad_light += 1
		if Village.near(d, c, SurfaceGen.VILLAGE_ASH_MARGIN):
			bad_village += 1
		if maxi(absi(c.x - rare.center.x), absi(c.y - rare.center.y)) <= rare_r:
			bad_rare += 1
		var s: CorruptionSpread.Source = by_zone.get(v, null)
		if s == null or tile_centre(c).distance_to(s.centre_px()) > s.radius_tiles() * Config.TILE:
			bad_reach += 1
		if d.terrain_at(c) != Terrain.ASH or d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_NONE:
			bad_ground += 1
	check(taken > 600, "village %s: the spread took %d tiles" % [village, taken])
	check_eq(bad_light, 0, "village %s: none within the light + %d tiles" % [village, Config.CROP_CORRUPTION_REACH_TILES])
	check_eq(bad_village, 0, "village %s: none at the start village" % village)
	check_eq(bad_rare, 0, "village %s: none in the square the rare zone keeps clear of ash" % village)
	var replaced: RareZone = RareZone.place(d, 1)
	check(replaced != null and replaced.center == rare.center and replaced.radius == rare.radius,
		"village %s: the rare zone, placed again on a load, stays where it was" % village)
	check_eq(bad_reach, 0, "village %s: none past its source's reach" % village)
	check_eq(bad_ground, 0, "village %s: only bare tiles, now ash" % village)
	withering = false
	for y: int in d.size.y:
		for x: int in d.size.x:
			withering = withering or (Farming.in_light(d, Vector2i(x, y), zone) and Farming.near_corruption(d, Vector2i(x, y)))
	check(not withering, "village %s: a crop at the light's edge never withers from it" % village)
	var full_cells: Array[Vector2i] = Arena.surface_spawn_cells(d, zone)
	var now: PackedByteArray = d.layers[WorldData.Layer.CORRUPTION]
	var now_floor: PackedByteArray = d.layers[WorldData.Layer.FLOOR]
	d.layers[WorldData.Layer.CORRUPTION] = was  # the world before the spread, a moment
	d.layers[WorldData.Layer.FLOOR] = was_floor
	var grown: Array[Vector2i] = Arena.surface_spawn_cells(d, zone)
	d.layers[WorldData.Layer.CORRUPTION] = now
	d.layers[WorldData.Layer.FLOOR] = now_floor
	var added: Array[Vector2i] = []
	for i2: int in was.size():
		if d.layers[WorldData.Layer.CORRUPTION][i2] != was[i2]:
			added.append(Vector2i(i2 % d.size.x, i2 / d.size.x))
	Arena.add_spawn_cells_near(d, zone, added, grown)
	check(grown == full_cells, "village %s: the spawn tiles grown in place for the %d new tiles = built again (%d)" % [village, added.size(),
		full_cells.size()])
	# the altar raised (WorldProgress.raise_altar's wider light; 2-3: to tier 2 with its cleanse): the newly lit ring's crops do not wither either
	d.progress = WorldProgress.new()
	for tier: int in [1, 2]:
		d.progress.altar_tier = tier
		if tier == Config.ALTAR_CLEANSE_TIER:
			put(d, Purify.edits_for(d, CorruptionSpread.cleanse_cells(d, tier)))
		var wide: SafeZone = SafeZone.for_world(d)
		check(wide.radius > zone.radius, "a raised tier lights farther")
		withering = false
		for y: int in d.size.y:
			for x: int in d.size.x:
				withering = withering or (Farming.in_light(d, Vector2i(x, y), wide) and Farming.near_corruption(d, Vector2i(x, y)))
		check(not withering, "village %s: raised to tier %d, no lit tile withers from the spread (§3.7)" % [village, tier])
	d.altar_rect = Rect2i()
	check(sp.spread_now().is_empty() and sp.stat("waited") == 1, "the altar carried: the spread waits")


func _check_shrine_break() -> void:
	var sp: CorruptionSpread = spread_on(SEED)
	var i: int = 1
	var s: CorruptionSpread.Source = sp.sources[i]
	check(s.kind == CorruptionSpread.Kind.SHRINE and s.hp == Config.ASH_SHRINE_HP and sp.active(s), "a standing shrine at full HP")
	check(sp.damage(i, Config.ASH_SHRINE_HP - 1).is_empty() and s.hp == 1 and s.flash > 0, "a blow short of breaking")
	var edits: Array[EditLog.WorldEdit] = sp.damage(i, 30)
	check(edits.size() == 1 and edits[0].value == WorldData.PLACEABLE_ASH_SHRINE_BROKEN and s.hp == 0, "the last blow breaks it")
	put(sp.data, edits)
	check(not sp.active(s) and sp.shrine_at(s.rect.position) == -1 and sp.damage(i, 10).is_empty(), "broken: stopped, no more blows")
	var land: int = sp.land_of(s)
	spread_ticks(sp, 20)
	check_eq(sp.land_of(s), land, "its zone spreads no more")
	check_eq(sp.sources[2].taken, 20, "the other zones go on")
	var again: CorruptionSpread = CorruptionSpread.new()
	again.setup(sp.data, sp.dungeon, SEED, sp.data.ash_centres)
	check(again.sources[i].hp == 0 and not again.active(again.sources[i]), "a broken shrine stays broken (its tile says so)")


func _check_entrance() -> void:
	var sp: CorruptionSpread = spread_on(SEED)
	var e: CorruptionSpread.Source = sp.sources[0]
	spread_ticks(sp, 5)
	check_eq(sp.land_of(e), 5, "the entrance spreads while the dungeon's shrine stands")
	for r: Rect2i in sp.dungeon.footprints(WorldData.PLACEABLE_SHRINE):
		for y: int in range(r.position.y, r.end.y):
			for x: int in range(r.position.x, r.end.x):
				sp.dungeon.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_SHRINE_BROKEN)
	check(not sp.entrance_open() and not sp.active(e), "the dungeon's shrine broken: the entrance stops")
	spread_ticks(sp, 10)
	check_eq(sp.land_of(e), 5, "its land stays as it was")
	check_eq(sp.sources[1].taken, 15, "the shrines go on")


func _check_purified_again() -> void:
	var sp: CorruptionSpread = spread_on(SEED)
	spread_ticks(sp, 6)
	var s: CorruptionSpread.Source = sp.sources[1]
	var c: Vector2i = sp.newest[1]
	put(sp.data, Purify.edits_for(sp.data, [c]))
	check(sp.data.get_value(WorldData.Layer.CORRUPTION, c) == 0 and sp.data.terrain_at(c) == Terrain.GRASS, "purified back to grass")
	check_has(sp.candidates(s, SafeZone.for_world(sp.data)), c, "an active source may take the purified tile again")


func _check_streams() -> void:
	var a: CorruptionSpread = spread_on(SEED)
	var b: CorruptionSpread = spread_on(SEED)
	var same: bool = true
	for i: int in 30:
		put(a.data, a.spread_now())
		put(b.data, b.spread_now())
		same = same and a.newest == b.newest
	check(same, "the same world spreads the same way")
	var other: CorruptionSpread = spread_on(SEED + 1)
	spread_ticks(other, 3)
	check_ne(other.newest, a.newest, "another seed, other tiles")
	var arena: Arena = Arena.new()
	arena.setup(a.data, SEED)
	var state: int = arena.rng.state
	spread_ticks(a, 10)
	check_eq(arena.rng.state, state, "the spread draws nothing from the arena's stream")
	var full: CorruptionSpread = spread_on(SEED)
	var s: CorruptionSpread.Source = full.sources[1]
	full.data.set_value(WorldData.Layer.PLACEABLE, s.rect.position, WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	var st: int = s.rng.state
	spread_ticks(full, 4)
	check_eq(s.rng.state, st, "a stopped source draws nothing (the others' draws never move it)")


# --- the arena's blows ----------------------------------------------------------------------------------------------

func _check_arena() -> void:
	var sp: CorruptionSpread = spread_on(SEED)
	var s: CorruptionSpread.Source = sp.sources[1]
	var c: Vector2i = s.rect.position
	var from: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2.0, (c.y + 1) * Config.TILE + 6.0)
	var off: Arena = Arena.new()
	off.setup(sp.data, SEED)
	check(off.spread == null, "an arena has no spread unless the offline game or a session's host gives it one")
	check(off._melee_ash_shrines(from, Vector2.UP, 24.0, 90.0, 10).is_empty() and s.hp == Config.ASH_SHRINE_HP,
		"no spread: the shrine is inert")
	check(off.damage_ash_shrine(1, 10).is_empty() and s.hp == Config.ASH_SHRINE_HP, "no spread: no damage")
	var a: Arena = Arena.new()
	a.setup(sp.data, SEED)
	a.spread = sp
	a._melee_ash_shrines(from, Vector2.UP, 24.0, 90.0, 10)
	check_eq(s.hp, Config.ASH_SHRINE_HP - 10, "a swing from below hits it")
	a._melee_ash_shrines(from, Vector2.DOWN, 24.0, 90.0, 10)
	check_eq(s.hp, Config.ASH_SHRINE_HP - 10, "a swing the other way misses")
	check_eq(a.stat("ash_shrine_hits"), 1, "the arena counts the hit")
	var edits: Array[EditLog.WorldEdit] = a.damage_ash_shrine(1, Config.ASH_SHRINE_HP)
	check(edits.size() == 1 and a.stat("ash_shrine_broken") == 1, "and its break")
	check(a.damage_ash_shrine(1, Config.ASH_SHRINE_HP).is_empty() and a.stat("ash_shrine_broken") == 1 and sp.stat("shrine_broken") == 1,
		"a second blow before the break's edits are applied breaks it no more")
	check(sp.shrine_at(c) == -1 and not sp.active(s) and not sp.standing_shrines().has(1), "nor does it stand (to be hit, to spread) meanwhile")
	check_eq(NetProtocol.VERSION, WIRE_VERSION, "the protocol version")


## Nothing in the way on the six tiles south of `c` (a swing's or a shot's path).
static func clear_south(d: WorldData, c: Vector2i) -> void:
	for dy: int in range(1, 7):
		var t: Vector2i = c + Vector2i(0, dy)
		d.set_value(WorldData.Layer.PLACEABLE, t, WorldData.PLACEABLE_NONE)
		d.set_value(WorldData.Layer.VEGETATION, t, 0)
		d.set_value(WorldData.Layer.WALL, t, 0)


## A shot that passes a shrine's tile within Config.SHRINE_SHOT_PX strikes it, where it is nearest to it, unless it would meet somebody farther on; not past that, and not
## what a wall keeps it from.
func _check_shot_beside() -> void:
	var sp: CorruptionSpread = spread_on(SEED)
	var s: CorruptionSpread.Source = sp.sources[1]
	var c: Vector2i = s.rect.position
	for i: int in 17 * 17:
		var t: Vector2i = c + Vector2i(i % 17 - 8, i / 17 - 8)
		if t != c:
			for l: WorldData.Layer in [WorldData.Layer.PLACEABLE, WorldData.Layer.VEGETATION, WorldData.Layer.WALL] as Array[WorldData.Layer]:
				sp.data.set_value(l, t, 0)
	var a: Arena = Arena.new()
	a.setup(sp.data, SEED)
	a.spread = sp
	var px: Rect2 = Combat.tiles_px(s.rect)
	var mid: Vector2 = px.get_center()
	var p: Player = Player.new()
	p.setup(sp.data, "archer", mid)
	var wrong: PackedStringArray = []
	var tries: Array[int] = [0, 0, 0]
	for w: int in 32:
		var aim: int = Combat.AIM_STEPS * w / 32
		var dir: Vector2 = Combat.aim_vector(aim)
		for off: float in [-26.0, -20.0, -16.0, -12.0, 0.0, 10.0, 14.0, 18.0, 23.0, 30.0]:
			var near: Vector2 = mid + dir.orthogonal() * off  # its way's nearest point
			var passes: Callable = func(wide: float) -> bool: return range(-30, 31).any(func(n: int) -> bool: return px.grow(wide).has_point(near + dir * n))
			var onto: bool = passes.call(0.0)
			var beside: bool = passes.call(Config.SHRINE_SHOT_PX)
			if onto != passes.call(-1.0) or onto != passes.call(1.0) or beside != passes.call(Config.SHRINE_SHOT_PX - 1.0) or beside != passes.call(Config.SHRINE_SHOT_PX + 1.0):
				continue  # on the very edge
			for foe: bool in [false, true]:
				tries[0 if onto else 1 if beside else 2] += 1
				s.hp = Config.ASH_SHRINE_HP
				a.heretics.clear()
				var h: HereticSim = a.spawn_heretic(near + dir * 60.0 - Vector2(0, 2)) if foe else null
				var had: int = h.hp if foe else 0
				var shot: Arena.Shot = _flies(a, p, near - dir * 80.0, aim)
				var hit: bool = s.hp < Config.ASH_SHRINE_HP
				var want: bool = onto or beside and not foe
				if hit != want or foe and (h.hp < had) == onto or hit and not onto and shot.pos.distance_to(near) > Config.SHRINE_SHOT_PX:
					wrong.append("%d deg, %.0f px%s: %s at %s" % [w * 360 / 32, off, ", a foe beyond" if foe else "", shot.stopped_by, shot.pos - mid])
	check(mini(mini(tries[0], tries[1]), tries[2]) > 40 and wrong.is_empty(), "a shot strikes the shrine it passes close by, a foe beyond it first (%s tried, %d wrong: %s)" % [tries, wrong.size(), ", ".join(wrong.slice(0, 6))])
	a.heretics.clear()
	s.hp = Config.ASH_SHRINE_HP
	var east: int = Combat.aim_code(Vector2.RIGHT)
	for wall: Vector2i in [Vector2i(-2, 1), Vector2i(3, 1)] as Array[Vector2i]:
		sp.data.set_value(WorldData.Layer.WALL, c + wall, Walls.pack(Walls.KIND_ROCK, 0))
		var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(c + Vector2i(5, 1)))
		_flies(a, p, mid + Vector2(-80, 12), east)
		check_eq(s.hp < Config.ASH_SHRINE_HP, wall.x > 0, "a wall before it keeps it whole, one behind it keeps whoever stands there from being meant (%s)" % wall)
		check_eq(h.hp, h.max_hp(), "and him from being hit")
		a.heretics.clear()
		s.hp = Config.ASH_SHRINE_HP
		sp.data.set_value(WorldData.Layer.WALL, c + wall, 0)
	for wall: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)] as Array[Vector2i]:
		sp.data.set_value(WorldData.Layer.WALL, c + wall, Walls.pack(Walls.KIND_ROCK, 0))
	_flies(a, p, mid + Vector2(-40, 64), Combat.aim_code(Vector2(1, -1)))
	check_eq(s.hp, Config.ASH_SHRINE_HP, "past the corner that two walls close: not struck through them")
	for wall: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)] as Array[Vector2i]:
		sp.data.set_value(WorldData.Layer.WALL, c + wall, 0)
	var first: HereticSim = a.spawn_heretic(mid + Vector2(-50, 10))
	a.shots.clear()
	p.sim_position = mid + Vector2(-80, 12) + Vector2(0, Config.FEET_HEIGHT / 2.0)
	a.skill_shot(p, Skills.PIERCING_ARROW, east, 20, 400.0, 200.0, true)
	for n: int in 60:
		put(sp.data, a.step([] as Array[Player]))
	check(first.hp < first.max_hp() and s.hp < Config.ASH_SHRINE_HP, "the piercing arrow: who stands before it, and the shrine too")
	p.free()


## A bow's arrow of `p`'s let go with its ground point at `from` along `aim`, till it is over.
func _flies(a: Arena, p: Player, from: Vector2, aim: int) -> Arena.Shot:
	var shot: Arena.Shot = a._let_go(p, Combat.Kind.ARROW, &"bow", aim, 10, 400.0, 60, 0)
	shot.pos = from
	shot.origin = from
	for n: int in 80:
		if not shot.done:
			a._step_shot(shot, [] as Array[Player])
	a.shots.clear()
	return shot


## The real blows through Arena.player_attack: a paladin's sword swings break a shrine, an archer's arrow stops on one and hurts it.
func _check_real_blows() -> void:
	var sp: CorruptionSpread = spread_on(SEED)
	var s: CorruptionSpread.Source = sp.sources[1]
	var c: Vector2i = s.rect.position
	clear_south(sp.data, c)
	var a: Arena = Arena.new()
	a.setup(sp.data, SEED)
	a.spawning = false
	a.spread = sp
	var up: int = Combat.aim_code(Vector2.UP)
	var p: Player = Player.new()
	p.setup(sp.data, "paladin", Arena.spawn_feet(c + Vector2i(0, 1)))
	# A real click with the mouse on the shrine's lower half, the marker on it: the swing lands (the aim alone points past it).
	p.teleport(Vector2(p.sim_position.x, (c.y + 1) * Config.TILE + Config.FEET_HEIGHT))
	p.inventory.add(&"sword", 1)
	p.action_impact.connect(func(id: StringName, _anim: int, _cell: Vector2i) -> void: a.player_attack(p, id, p.action_aim))
	for t: int in PlayerSim.action_ticks(RigData.Anim.SWORD):
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, Vector2(c * Config.TILE) + Vector2(11, 10), true, t == 0, false, 1.0 / 60.0)
	check(p.action_cell == c and s.hp == Config.ASH_SHRINE_HP - Combat.attack_for(&"sword").damage, "a click on its lower half hits it (marked %s, hp %d)" % [p.action_cell, s.hp])
	s.hp = Config.ASH_SHRINE_HP
	p.teleport(Arena.spawn_feet(c + Vector2i(0, 1)))
	var swings: int = 0
	var broke: bool = false
	while not broke and swings < 30:
		for e: EditLog.WorldEdit in a.player_attack(p, &"sword", up):
			broke = broke or (e.layer == WorldData.Layer.PLACEABLE and e.cell == c and e.value == WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
		swings += 1
	check(broke and s.hp == 0, "sword swings from below break the shrine (%d swings)" % swings)
	check_eq(swings, ceili(float(Config.ASH_SHRINE_HP) / Combat.attack_for(&"sword").damage), "as many swings as its HP takes")
	p.free()
	var sp2: CorruptionSpread = spread_on(SEED)
	var s2: CorruptionSpread.Source = sp2.sources[1]
	clear_south(sp2.data, s2.rect.position)
	var a2: Arena = Arena.new()
	a2.setup(sp2.data, SEED)
	a2.spawning = false
	a2.spread = sp2
	var q: Player = Player.new()
	q.setup(sp2.data, "archer", Arena.spawn_feet(s2.rect.position + Vector2i(0, 4)))
	a2.player_attack(q, &"bow", up)
	if check_eq(a2.shots.size(), 1, "the archer lets an arrow go"):
		var shot: Arena.Shot = a2.shots[0]
		var none: Array[Player] = []
		for i: int in 120:
			if shot.done:
				break
			a2.step(none)
		check(shot.done and s2.hp == Config.ASH_SHRINE_HP - shot.damage, "the arrow stops on the shrine and hurts it (hp %d)" % s2.hp)
		# two arrows arriving the same step (a fan shot's), the first breaking it: the break's edits come after the step, the second
		# arrow breaks it no more (it stops on the still drawn shrine as on a wall)
		s2.hp = 1
		a2.player_attack(q, &"bow", up)
		a2.player_attack(q, &"bow", up)
		var both: Array[Arena.Shot] = a2.shots.slice(a2.shots.size() - 2)
		var broken_edits: int = 0
		for i2: int in 120:
			if both[0].done and both[1].done:
				break
			for e2: EditLog.WorldEdit in a2.step(none):
				broken_edits += 1 if e2.value == WorldData.PLACEABLE_ASH_SHRINE_BROKEN else 0
		check(both[0].done and both[1].done and broken_edits == 1 and a2.stat("ash_shrine_broken") == 1 and sp2.stat("shrine_broken") == 1,
			"two arrows the same step: one break (%d edits, %d breaks)" % [broken_edits, sp2.stat("shrine_broken")])
	q.free()


# --- the world file --------------------------------------------------------------------------------------------------

func _check_save() -> void:
	var sp: CorruptionSpread = spread_on(SEED)
	spread_ticks(sp, 7)
	sp.damage(2, 25)
	for i: int in 123:
		sp.step()
	var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: sp.data, Config.MAP_DUNGEON: sp.dungeon}
	var r: SaveWorldTest.Rig = SaveWorldTest.Rig.on_maps(maps, SEED)
	var live: WorldSave.Live = r.live()
	live.spread = WorldSave.spread_record(sp)
	var bytes: PackedByteArray = WorldSave.capture(live)
	var s: WorldSave.Saved = WorldSave.read(bytes)
	if not check(s.ok() and s.fitted.is_empty() and s.spread != null, "a world with its spread reads exactly: %s %s" % [s.error, " ".join(s.fitted)]):
		return
	check_eq(s.spread.sources.size(), sp.sources.size(), "every source")
	SaveWorldTest.Rig.on_maps(s.maps, SEED)  # the herd places the rare zone, as on sp.data
	var back: CorruptionSpread = CorruptionSpread.new()
	back.setup(s.maps[Config.MAP_SURFACE], s.maps[Config.MAP_DUNGEON], SEED, SurfaceGen.ash_zones_of(s.maps[Config.MAP_SURFACE]))
	WorldSave.apply_spread(back, s.spread)
	check_eq(back.clock, sp.clock, "the clock comes back")
	var same: bool = back.sources.size() == sp.sources.size()
	for i: int in mini(back.sources.size(), sp.sources.size()):
		same = same and back.sources[i].hp == sp.sources[i].hp and back.sources[i].rng.state == sp.sources[i].rng.state \
			and back.sources[i].zone == sp.sources[i].zone
	check(same, "every source's HP, stream and zone come back")
	check_eq(back.sources[2].hp, Config.ASH_SHRINE_HP - 25, "the hurt shrine's HP")
	# the zones come from the file, not from generating the seed again (a later generator's numbers could hand a shrine another zone)
	var shuffled: Array[Vector3i] = []
	for z: Vector3i in SurfaceGen.ash_zones_of(s.maps[Config.MAP_SURFACE]):
		shuffled.append(Vector3i(z.x, z.y, Config.ASH_ZONE_COUNT + 1 - z.z))
	var tuned: CorruptionSpread = CorruptionSpread.new()
	tuned.setup(s.maps[Config.MAP_SURFACE], s.maps[Config.MAP_DUNGEON], SEED, shuffled)
	var off_zone: bool = false
	for i: int in range(1, tuned.sources.size()):
		off_zone = off_zone or tuned.sources[i].zone != sp.sources[i].zone
	WorldSave.apply_spread(tuned, s.spread)
	var zoned: bool = off_zone
	for i: int in tuned.sources.size():
		zoned = zoned and tuned.sources[i].zone == sp.sources[i].zone
	check(zoned, "each source takes its zone from the file, whatever the zones generated now")
	var moved: bool = true
	for i: int in Config.SPREAD_INTERVAL_TICKS * 3:
		var x: Array[EditLog.WorldEdit] = sp.step()
		var y: Array[EditLog.WorldEdit] = back.step()
		put(sp.data, x)
		put(back.data, y)
		moved = moved and x.size() == y.size() and (x.is_empty() or sp.newest == back.newest)
	check(moved, "it goes on as it would have")
	# a format 2 file (before SPRD) and the format 1 fixture: no spread kept (fresh sources, nothing spread)
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(bytes, order)
	var v2: WorldSave.Saved = WorldSave.read(SaveWorldTest.rebuild(SaveWorldTest.as_old(sections, 2), WorldSave.TAGS_V2, 2))  # format-29: this build's sections in format 2's shape
	check(v2.ok() and v2.fitted.is_empty() and v2.spread == null, "a format 2 file reads, with no spread: %s" % v2.error)
	var v1: WorldSave.Saved = WorldSave.read(FileAccess.get_file_as_bytes(SaveWorldTest.FIXTURE_WORLD))
	check(v1.ok() and v1.spread == null, "the format 1 fixture reads, with no spread")
	var fresh: CorruptionSpread = spread_on(SEED)
	WorldSave.apply_spread(fresh, null)
	check(fresh.clock == 0 and fresh.sources[1].hp == Config.ASH_SHRINE_HP, "no record: the sources start fresh")
	live.spread = null
	check(WorldSave.read(WorldSave.capture(live)).spread == null, "no spread (a bare map) saves as none")
	var hostile: Dictionary[String, PackedByteArray] = sections.duplicate()
	hostile["SPRD"] = PackedByteArray([1, 0, 0, 0, 0, 99])
	check(not WorldSave.read(SaveWorldTest.rebuild(hostile, order)).ok(), "a SPRD with too many sources is refused")
	var sprd: PackedByteArray = sections["SPRD"].duplicate()
	sprd[7] = 0  # the first source's zone (after u8 1, u32 clock, u8 n, u8 kind)
	hostile["SPRD"] = sprd
	check(not WorldSave.read(SaveWorldTest.rebuild(hostile, order)).ok(), "a SPRD source of zone 0 is refused")


## A solo world with its spread (shrines, spread land, a hurt shrine) opened by a session's host (tests/test_net_saves.gd's host rig). With
## --test-no-spread: its arenas have no spread (the shrines are inert there) and the world it writes keeps the file's SPRD and corruption as
## they were. 2-4a, without it: it takes the same tiles in the same order as the solo game would have (the saved streams go on), each as the
## surface's edits, and writes them.
func _check_session_host() -> void:
	var sp: CorruptionSpread = spread_on(Config.DEFAULT_SEED)
	spread_ticks(sp, 12)
	sp.damage(1, 20)
	var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: sp.data, Config.MAP_DUNGEON: sp.dungeon}
	var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.on_maps(maps, Config.DEFAULT_SEED)
	var live: WorldSave.Live = rig.live()
	live.spread = WorldSave.spread_record(sp)
	var file: PackedByteArray = WorldSave.capture(live)
	var saved: WorldSave.Saved = WorldSave.read(file)
	if not check(saved.ok() and saved.spread != null, "the solo world with its spread reads: %s" % saved.error):
		return
	var helper: NetSavesTest = NetSavesTest.new()
	helper.tree = tree
	var r: NetCombatTest.Rig = helper._rig_with("paladin", saved, null)
	var ha: Arena = r.host.arenas[Config.MAP_SURFACE]
	check(ha.spread == null and ha.damage_ash_shrine(1, 10).is_empty(), "--test-no-spread: the host runs no spread, the shrines are inert")
	check_eq(r.surface.data.footprints(WorldData.PLACEABLE_ASH_SHRINE).size(), Config.ASH_ZONE_COUNT, "its shrines stand in the session")
	var out: PackedByteArray = WorldSave.capture(r.host.live_world("rig", saved.ticks))
	var a: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(file)
	var b: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(out)
	var in_sprd: PackedByteArray = a.get("SPRD", PackedByteArray())
	var out_sprd: PackedByteArray = b.get("SPRD", PackedByteArray())
	check(in_sprd == out_sprd and in_sprd.size() > 1, "the host writes the file's SPRD back as it was")
	var o: WorldSave.Saved = WorldSave.read(out)
	check(o.ok() and o.maps[Config.MAP_SURFACE].layers[WorldData.Layer.CORRUPTION] == sp.data.layers[WorldData.Layer.CORRUPTION],
		"and its corruption")
	helper._free_rig(r)
	_check_session_goes_on(helper, file, sp)
	failures.append_array(helper.failures)


## 2-4a: `file` (solo spread `sp` as it was written) hosted with its spread on, against `sp` going on by itself.
func _check_session_goes_on(helper: NetSavesTest, file: PackedByteArray, sp: CorruptionSpread) -> void:
	var r: NetCombatTest.Rig = helper._rig_with("paladin", WorldSave.read(file), null, func(o: CliOptions) -> void:
		o.test_no_spread = false
		o.spread_fast = true)
	var hs: CorruptionSpread = r.host.spread
	if not check(hs != null and r.host.arenas[Config.MAP_SURFACE].spread == hs, "the host runs the spread, its surface's arena hits the shrines"):
		helper._free_rig(r)
		return
	check(r.host.arenas[Config.MAP_DUNGEON].spread == null, "the dungeon's arena has none")
	check_eq(hs.sources[1].hp, sp.sources[1].hp, "the hurt shrine as the file had it")
	sp.interval = hs.interval
	var edits_before: int = r.s.log_for(Config.MAP_SURFACE).size()
	var taken: int = 0
	var same: bool = true
	for i: int in Config.SPREAD_FAST_INTERVAL_TICKS * 10:
		var solo: Array[EditLog.WorldEdit] = sp.step()
		put(sp.data, solo)
		helper._tick(r)
		if not solo.is_empty():
			taken += sp.newest.size()
			same = same and hs.newest == sp.newest
	check(same and taken > 10, "ten spread ticks take the tiles a solo game would have taken (%d)" % taken)
	check(r.surface.data.layers[WorldData.Layer.CORRUPTION] == sp.data.layers[WorldData.Layer.CORRUPTION], "the corruption is the solo game's")
	check_eq(r.s.log_for(Config.MAP_SURFACE).size() - edits_before, taken * 2, "every tile went out as the surface's two edits")
	var o: WorldSave.Saved = WorldSave.read(WorldSave.capture(r.host.live_world("rig", 1)))
	var written: Dictionary[Vector2i, String] = {}
	if check(o.ok() and o.spread != null, "the world the host writes reads, with its spread: %s" % o.error):
		for s: WorldSave.SpreadSourceRecord in o.spread.sources:
			written[s.cell] = "%d %d" % [s.rng_state, s.hp]
	var kept: int = 0
	for s: WorldSave.SpreadSourceRecord in WorldSave.spread_record(sp).sources:
		if written.get(s.cell, "") == "%d %d" % [s.rng_state, s.hp]:
			kept += 1
	check(kept == sp.sources.size() and written.size() == kept + 1,
		"each source as the solo game has it now (%d), and the second entrance the host put down" % kept)
	helper._free_rig(r)


# --- the offline game ------------------------------------------------------------------------------------------------

func _flags(args: Array) -> CliOptions:
	var all: PackedStringArray = ["--save-dir=" + _dir]
	for a: Variant in args:
		all.append(str(a))
	var o: CliOptions = CliOptions.parse(all)
	check(o.errors.is_empty(), "flags %s parse: %s" % [str(args), ", ".join(o.errors)])
	return o


func _open(args: Array) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = _flags(args)
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	if main.player != null:
		main.player.local_input = false
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


func _check_main() -> void:
	var main: Main = await _open(["--world=Creep", "--seed=%d" % SEED, "--spread-fast", "--test-no-spawns"])
	var w: GameWorld = main.world
	if not check(main.spread != null and main.spread.data == w.data, "offline: the surface spreads"):
		_quit(main)
		return
	check_eq(main.spread.interval, Config.SPREAD_FAST_INTERVAL_TICKS, "--spread-fast")
	check_eq(w.data.footprints(WorldData.PLACEABLE_ASH_SHRINE).size(), Config.ASH_ZONE_COUNT, "a new world gets its shrines")
	check(main.ensure_combat(Config.MAP_SURFACE) and main.arenas[Config.MAP_SURFACE].spread == main.spread, "the surface's arena hits them")
	var before: int = Purify.corrupted_count(w.data)
	var sa: Arena = main.arenas[Config.MAP_SURFACE]
	main._physics_process(TICK)  # the arena in step with the world
	var synced: int = sa.stat("world_synced")
	for i: int in Config.SPREAD_FAST_INTERVAL_TICKS * 4:
		main._physics_process(TICK)
	check_eq(main.spread.sources.size(), 2 + Config.ASH_ZONE_COUNT, "R75: the second entrance is a source too")
	check_eq(Purify.corrupted_count(w.data) - before, 4 * (1 + Config.ASH_ZONE_COUNT), "four spread ticks in play (the sealed second entrance: none)")
	main._physics_process(TICK)
	check(sa.spawn_cells == Arena.surface_spawn_cells(w.data, SafeZone.for_world(w.data)), "the heretics' spawn tiles follow the spread land")
	check(sa.stat("spawn_cells_added") == 4 and sa.stat("world_synced") == synced,
		"grown in place each spread tick, never built again over all the corruption (%d, %d)" % [sa.stat("spawn_cells_added"),
		sa.stat("world_synced") - synced])
	var lit: Vector2i = main.spread.sources[1].rect.position
	var fire: PointLight2D = w.fixtures.light_nodes.get(lit, null)
	if check(fire != null and fire.get_parent() == w.lighting.torches, "the shrine's fire light goes with the torches' (Lighting/Torches)"):
		w.lighting.show_daylight(0.37)
		check(is_equal_approx(fire.energy, Config.ASH_SHRINE_LIGHT_ENERGY * DayClock.torch_scale_at(0.37)), "the day clock's torch share")
		w.lighting.set_evening(false)
		check(not fire.is_visible_in_tree(), "off with the evening (F4)")
		w.lighting.set_evening(true)
	var fx: Dictionary[String, int] = w.fixtures.verify()
	check(fx["mismatches"] == 0 and fx["ash_shrines"] == Config.ASH_ZONE_COUNT, "the shrines are drawn: %s" % str(fx))
	check(w.purify_view.creeps.size() > 0, "the newest tiles shimmer")
	main.spread.damage(1, 7)
	var state: int = main.spread.sources[2].rng.state
	main.save_now("test")
	_quit(main)
	var s: WorldSave.Saved = WorldSave.load_from(SaveStore.new(_dir).world_path("Creep"))
	check(s.ok() and s.spread != null and s.spread.sources.size() == 2 + Config.ASH_ZONE_COUNT, "the world file keeps the spread")
	var again: Main = await _open(["--world=Creep", "--test-no-spawns"])
	check(again.spread != null and again.spread.sources[1].hp == Config.ASH_SHRINE_HP - 7 and again.spread.sources[2].rng.state == state,
		"reopened: the hurt shrine and the streams as saved")
	check_eq(again.world.data.footprints(WorldData.PLACEABLE_ASH_SHRINE).size(), Config.ASH_ZONE_COUNT, "no second set of shrines")
	check_eq(again.spread.interval, Config.SPREAD_INTERVAL_TICKS, "without the flag: the slow interval")
	var last: Vector2i = again.spread.sources[3].rect.position
	for e: EditLog.WorldEdit in again.spread.damage(3, Config.ASH_SHRINE_HP):
		again.world.apply_edit(e)
	check(not again.world.fixtures.light_nodes.has(last) and again.world.fixtures.verify()["mismatches"] == 0, "broken: its fire light goes")
	_quit(again)


## A world saved before the spread (the format 1 fixture) gets its shrines on opening, where its seed's zones were.
func _check_old_world() -> void:
	var path: String = SaveStore.new(_dir).world_path("Old")
	var old: PackedByteArray = FileAccess.get_file_as_bytes(SaveWorldTest.FIXTURE_WORLD)
	SaveWorldTest._write(path, old)
	var d0: WorldData = WorldSave.read(old).maps[Config.MAP_SURFACE]
	var want: Array[Vector2i] = []
	for z: Vector3i in SurfaceGen.ash_shrine_spots(d0, SurfaceGen.ash_zones_of(d0), WorldRules.saved_surface_bodies(WorldSave.read(old))):
		want.append(Vector2i(z.x, z.y))
	var main: Main = await _open(["--world=Old", "--test-no-spawns"])
	if not check(main.spread != null, "the old world spreads"):
		_quit(main)
		return
	var d: WorldData = main.world.data
	var got: Array[Vector2i] = []
	for r: Rect2i in d.footprints(WorldData.PLACEABLE_ASH_SHRINE):
		got.append(r.position)
	got.sort()
	want.sort()
	check(want.size() == Config.ASH_ZONE_COUNT and got == want, "its shrines are put down where its seed's zones were: %s" % str(got))
	check(main.spread.clock == 0 and main.spread.sources[1].hp == Config.ASH_SHRINE_HP, "fresh sources, nothing spread yet")
	main.save_now("test")
	_quit(main)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var s: WorldSave.Saved = WorldSave.read(bytes)
	check(s.ok() and bytes.decode_u16(4) == WorldSave.FORMAT_VERSION and s.spread != null, "saved again as format %d" % WorldSave.FORMAT_VERSION)
