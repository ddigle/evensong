class_name WorldRules
extends RefCounted
## 2-4a: the world set-up the offline game (core/main.gd) and a session's host (net/session_host.gd) share, as static functions: what both put
## into a world or an arena before play, so the two cannot drift apart. Each caller keeps its own way of logging and applying later edits, the
## boss, the herd and the views.


## 2-3: what the surface `w` still lacks, put down now as edits, straight into the world and unlogged (a host does it before anyone can join):
## the rare zone (RareZone.place from `world_seed`: the herd's own placement, Creatures.setup keeps it; placed before the shrines and the
## first spread, so neither moves it, CorruptionSpread.in_rare_zone, also while the surface's arena is not set up yet), the ash zones' small
## shrines when the surface has none, standing or broken (SurfaceGen.ash_shrine_edits: on the zones' middles as its seed generated them, no
## random numbers), and R75's second entrance when it has none (a new world, or one saved before them: by the map, not the file's version).
## `third`: and the third dungeon's (has_third), after the second's. `saved`: the file opened (null: none), whose heretics and creatures the new pieces
## keep off. Returns the log lines.
static func place_spread(w: GameWorld, world_seed: int, saved: WorldSave.Saved, third: bool = false) -> PackedStringArray:
	var lines: PackedStringArray = []
	if w.data.rare_zone == null:
		w.data.rare_zone = RareZone.place(w.data, world_seed)
	if w.data.footprints(WorldData.PLACEABLE_ASH_SHRINE).is_empty() \
			and w.data.footprints(WorldData.PLACEABLE_ASH_SHRINE_BROKEN).is_empty():
		var zones: Array[Vector3i] = SurfaceGen.ash_zones_of(w.data)
		var spots: Array[Vector3i] = SurfaceGen.ash_shrine_spots(w.data, zones, saved_surface_bodies(saved))
		for e: EditLog.WorldEdit in SurfaceGen.ash_shrine_edits(spots):
			w.apply_edit(e)
		lines.append("EVENSONG_SPREAD shrines placed n=%d zones=%d" % [spots.size(), zones.size()])
	if not SurfaceGen.entrance2_rect(w.data).has_area():
		var way2: Rect2i = SurfaceGen.entrance2_spot(w.data, saved_surface_bodies(saved))
		for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(way2):
			w.apply_edit(e)
		lines.append("EVENSONG_MAP entrance2 placed at=%d,%d" % [way2.position.x, way2.position.y] if way2.has_area() \
			else "EVENSONG_MAP entrance2 found no place")
	if third and not SurfaceGen.entrance3_rect(w.data).has_area():
		var way3: Rect2i = SurfaceGen.entrance3_spot(w.data, saved_surface_bodies(saved))
		for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(way3, WorldData.PLACEABLE_ENTRANCE3):
			w.apply_edit(e)
		lines.append("EVENSONG_MAP entrance3 placed at=%d,%d" % [way3.position.x, way3.position.y] if way3.has_area() \
			else "EVENSONG_MAP entrance3 found no place")
	return lines


## Whether the world whose surface is `surface` has the third dungeon: --third-dungeon puts it there (until its boss is made no other world gets one: with
## its way in and no boss the last stage would have no end), and then it stays, flag or not.
static func has_third(surface: WorldData, saved: WorldSave.Saved, flags: CliOptions) -> bool:
	return flags.third_dungeon or saved != null and saved.maps.has(Config.MAP_DUNGEON3) or surface != null and SurfaceGen.entrance3_rect(surface).has_area()


## Whether the third way down on `surface` is open and what waits under it still stands.
static func third_waits(surface: WorldData) -> bool:
	return surface != null and surface.open_to(Config.MAP_DUNGEON3) and not WorldProgress.boss3_dead(surface) and SurfaceGen.entrance3_rect(surface).has_area()


## Puts the sealed tomb (Tomb) down in the second dungeon's world `w` if it has none yet (a new world, a file from before it), off whoever the file
## opened has there. Alone and on a host (a guest gets the host's map). Returns the log's line ("": it was there).
static func place_tomb(w: GameWorld, saved: WorldSave.Saved) -> String:
	if Tomb.on(w.data).has_area():
		return ""
	var bodies: Array[Vector2] = []
	var ar: WorldSave.ArenaRecord = saved.arenas.get(Config.MAP_DUNGEON2, null) if saved != null else null
	if ar != null:
		for h: WorldSave.HereticRecord in ar.heretics:
			bodies.append(h.pos)
			bodies.append(h.home)
	var at: Rect2i = Tomb.spot(w.data, QuietRooms.tombs(w.data.world_seed, w.data.size, Config.MAP_DUNGEON2), bodies)
	for e: EditLog.WorldEdit in Tomb.edits(at, WorldData.PLACEABLE_TOMB_SEALED):
		w.apply_edit(e)
	return "EVENSONG_MAP tomb placed at=%d,%d" % [at.position.x, at.position.y] if at.has_area() else "EVENSONG_MAP tomb found no place"


## R92: raises what the oak village on surface `w` is due at the altar's tier now and nothing is in the way of (Village.raise_edits, whose `bodies`,
## `players` and `predicted` these are), each edit through `put` (GameWorld.apply_edit, or a host's own that sends it). Returns the log's line, "" when
## nothing changed. Cheap to ask every second: a village with all its due plots standing, the front one and none at all end at once.
static func raise_village(w: GameWorld, bodies: Array[Vector2], players: Array[Vector2], predicted: Array[Vector2], put: Callable) -> String:
	if w == null or w.data == null:
		return ""
	var tier: int = WorldProgress.tier_of(w.data)
	var edits: Array[EditLog.WorldEdit] = Village.raise_edits(w.data, tier, bodies, players, predicted)
	if edits.is_empty():
		return ""
	for e: EditLog.WorldEdit in edits:
		put.call(e)
	var up: PackedStringArray = []
	for p: Village.Plot in Village.layout_of(w.data).plots:
		if Village.raised(w.data, p.id):
			up.append(String(p.id))
	return "tier=%d cells=%d standing=%s waiting=%s" % [tier, edits.size(), ",".join(up), Village.waiting(w.data, tier)]


## 2-3: the corruption spread on surface `surface` (its pieces put down: place_spread) with the first dungeon `dungeon` (null: unknown, its
## entrance stays active), its sources fresh (a loaded world's take their saved state after: WorldSave.apply_spread). `fast`: --spread-fast.
static func make_spread(surface: WorldData, dungeon: WorldData, fast: bool) -> CorruptionSpread:
	var sp: CorruptionSpread = CorruptionSpread.new()
	sp.setup(surface, dungeon, surface.world_seed, SurfaceGen.ash_zones_of(surface))
	if fast:
		sp.interval = Config.SPREAD_FAST_INTERVAL_TICKS
	return sp


## 2-3: the feet positions of saved world `saved`'s surface heretics and creatures (null: none). place_spread reads them from the file opened,
## before its caller puts them back: a shrine put down on an old world's first load keeps off them (SurfaceGen.shrine_keep_clear).
static func saved_surface_bodies(saved: WorldSave.Saved) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if saved == null:
		return out
	var ar: WorldSave.ArenaRecord = saved.arenas.get(Config.MAP_SURFACE, null)
	if ar != null:
		for h: WorldSave.HereticRecord in ar.heretics:
			out.append(h.pos)
	if saved.herd != null:
		for c: WorldSave.CreatureRecord in saved.herd.creatures:
			out.append(c.pos)
	return out


## What every arena that is played (offline, a host's) has switched on, after Arena.setup: threat, natural spawns unless --test-no-spawns, the
## heretic kinds and elites, the surface's clock `day` (a dungeon's arena never reads it: Arena.night_now) and, on the map `spread` is on, its
## small shrines to hit (null: none).
static func setup_arena(a: Arena, day: DayClock, spread: CorruptionSpread, o: CliOptions) -> void:
	a.threat_on = true
	a.spawning = not o.test_no_spawns
	a.regen_on = not o.test_no_regen  # R81
	a.kinds_on = true
	a.day = day
	if spread != null and spread.data == a.data:
		a.spread = spread
	a.tricks_on = true
	if a.map_id == Config.MAP_SURFACE:
		a.procession = Procession.new()
		a.snuffer = Snuffer.new()
	if a.map_id < Config.MAP_DUNGEON2:  # where there are altars
		a.watch = ShrineWatch.new()
	if a.map_id == Config.MAP_DUNGEON:
		a.watch.floor = QuietRooms.altar(a.data.world_seed, a.data.size, a.map_id)
	if QuietRooms.AMBUSHES.has(a.map_id):
		a.ambush = Ambush.new()
		a.ambush.setup(QuietRooms.ambushes(a.data.world_seed, a.data.size, a.map_id), QuietRooms.middles(a.data.world_seed, a.data.size, a.map_id))
		if QuietRooms.chapel(a.data.world_seed, a.data.size, a.map_id).has_area():
			a.chapel = Chapel.new()
			a.chapel.floor = QuietRooms.chapel(a.data.world_seed, a.data.size, a.map_id)
			a.chapel.door = QuietRooms.chapel_door(a.data.world_seed, a.data.size, a.map_id)
	if a.map_id == Config.MAP_DUNGEON2 and Config.ROAM:
		a.roamers = Roamers.new()
		a.roamers.setup(QuietRooms.roams(a.data.world_seed, a.data.size, a.map_id))
	if a.map_id in DayMark.MAPS:
		a.mark = DayMark.new()
	if a.map_id == Config.MAP_DUNGEON:
		a.runner = Runner.new()
		a.hauler = Hauler.new()
		a.first_visit = FirstVisit.new()
		a.roof = LooseRoof.over(a.data)
	if Tomb.on(a.data).has_area():
		a.tomb = Tomb.new()
		a.tomb.setup(Tomb.on(a.data), QuietRooms.tombs(a.data.world_seed, a.data.size, a.map_id))
	if a.map_id == Config.MAP_DUNGEON2 and Config.BREATH:
		a.breath = Breath.new()
	if a.map_id == Config.MAP_DUNGEON2:
		a.find = DayFind.new()
	if a.map_id == Config.MAP_DUNGEON3 and Config.LAVA_SPILLS:
		a.spill = LavaSpill.new()
		a.spill.setup(a.data.world_seed, DungeonGen.lava_pools(a.data))


## A test flag's heretics on tiles `cells` of arena `a` (--test-heretic, --test-dungeon-heretic), each of its --test-heretic-kind.
static func put_test_heretics(a: Arena, cells: Array[Vector2i], o: CliOptions) -> void:
	for i: int in cells.size():
		var row: Array = o.test_heretic_kind(i)
		var kind: StringName = row[0]
		var elite: bool = row[1]
		var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(cells[i]), kind, elite)
		if row.size() > 2:
			h.trick = row[2]
			if row[3]:
				h.poison_damage = 1
				h.poison_ticks = 60 * 60
				h.poison_timer = Config.POISON_INTERVAL_TICKS
