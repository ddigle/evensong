extends "res://tests/base_test.gd"
## What the surface has of a third way down (Config.MAP_DUNGEON3, docs/design/life-third.md): the pilgrims' road from it, and what the raise that opens it says
## and sounds like. A world without one, which is every world but a flagged one, has two roads as ever.

const KINDS: Array[int] = [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]
## as_ever's answer before there was a third way down (main at 8c5972d64).
const AS_EVER: String = "f81835e94e5d1094567ef9fd31eb82e6"


func run() -> Array[String]:
	check_eq(as_ever(), AS_EVER, "a world without a third way down: its roads, their lamps and who comes by them are as they were")
	for kind: int in KINDS:
		_check_roads(kind)
	_check_busiest()
	await _check_opens()
	return failures


func _world(kind: int, third: bool) -> WorldData:
	var d: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, kind as Village.Kind)
	d.progress = WorldProgress.new()
	_put(d, SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(d)))
	if third:
		_put(d, SurfaceGen.entrance2_edits(SurfaceGen.entrance3_spot(d), WorldData.PLACEABLE_ENTRANCE3))
	return d


func _put(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		d.set_value(e.layer, e.cell, e.value)


func _roads(all: Array[PilgrimRoad.Post]) -> Array[int]:
	var out: Array[int] = []
	for p: PilgrimRoad.Post in all:
		if not out.has(p.road):
			out.append(p.road)
	return out


func _check_roads(kind: int) -> void:
	var plain: WorldData = _world(kind, false)
	var d: WorldData = _world(kind, true)
	for tier: int in Config.ALTAR_TIER_MAX + 1:
		plain.progress.altar_tier = tier
		d.progress.altar_tier = tier
		check_eq(_roads(PilgrimRoad.posts(plain)), [[0], [0, 1], [0, 1]][tier], "village %d, tier %d, no third way down" % [kind, tier])
		check_eq(_roads(PilgrimRoad.posts(d)), [[0], [0, 1], [0, 1, 2]][tier], "village %d, tier %d: a road from each that is open" % [kind, tier])
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
	var theirs: Array[PilgrimRoad.Post] = all.filter(func(p: PilgrimRoad.Post) -> bool: return p.road == 2)
	check(theirs.size() >= PilgrimRoad.SHORTEST and PilgrimRoad.followed(all, PilgrimRoad.FIRST_DAY).is_empty(), "village %d: %d places on it, all dark: nobody comes" % [kind, theirs.size()])
	for i: int in 60:
		var left: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(PilgrimRoad.posts(d))
		if left.is_empty():
			break
		d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, left[0]), WorldData.PLACEABLE_LANTERN)
	all = PilgrimRoad.posts(d)
	check_eq(_comes_by(all), [0, 1, 2, 0], "village %d, all lit: by each in turn" % kind)
	theirs = PilgrimRoad.lit(all, 2)
	check(PilgrimRoad.way(d, theirs).size() > 1, "village %d: there is a way in by it" % kind)
	check(PilgrimRoad.guards(d, Villagers.feet(theirs[-1].lamp) + Vector2(20, 0)), "village %d: its lamps keep the night off" % kind)
	var stretches: Dictionary[int, bool] = {}
	for p: PilgrimRoad.Post in theirs:
		stretches[p.stretch] = true
	check_eq(PilgrimRoad.thank(d, 2, 0), stretches.size(), "village %d: a thanks for each stretch of it" % kind)
	check(PilgrimRoad.thank(d, 2, 0) == 0 and d.progress.road_place(2) >= 0 and d.progress.road_place(0) < 0 and d.progress.road_place(1) < 0, "once, and for that road only")
	for p: PilgrimRoad.Post in PilgrimRoad.lit(all, 1):
		d.set_value(WorldData.Layer.PLACEABLE, p.lamp, WorldData.PLACEABLE_NONE)
	check_eq(_comes_by(PilgrimRoad.posts(d)), [0, 2, 2, 0], "village %d, the second dark: by the next in its place, and the others keep their nights" % kind)


## Everything of the roads in worlds of two ways down, told as one hash: each place, how each is lit, whom each pilgrim follows, where the night is kept off and
## what is thanked for; dark, half lit and whole, at every tier.
static func as_ever() -> String:
	var says: PackedStringArray = []
	for kind: int in KINDS:
		for s: int in [1, 2, 3]:
			for tier: int in 3:
				var d: WorldData = SurfaceGen.generate(s, Config.MAP_SIZE, kind as Village.Kind)
				d.progress = WorldProgress.new()
				d.progress.altar_tier = tier
				for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(d)):
					d.set_value(e.layer, e.cell, e.value)
				for lamps: int in [0, 4, 60]:
					for i: int in lamps:
						var left: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(PilgrimRoad.posts(d))
						if left.is_empty():
							break
						d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, left[0]), WorldData.PLACEABLE_LANTERN)
					var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
					for p: PilgrimRoad.Post in all:
						says.append("%s %d %d %s %s" % [p.at, p.road, p.stretch, p.lamp, PilgrimRoad.guards(d, Villagers.feet(p.at))])
					for i: int in 3:
						says.append("by %s" % [PilgrimRoad.followed(all, PilgrimRoad.FIRST_DAY + i * PilgrimRoad.COMES_EVERY).map(func(p: PilgrimRoad.Post) -> Vector2i: return p.lamp)])
				says.append("%d %d %x" % [PilgrimRoad.thank(d, 0, 0), PilgrimRoad.thank(d, 1, 0), d.progress.road])
	return "\n".join(says).md5_text()


## The roads of four pilgrims, one after another.
func _comes_by(all: Array[PilgrimRoad.Post]) -> Array[int]:
	var out: Array[int] = []
	for i: int in 4:
		out.append(PilgrimRoad.followed(all, PilgrimRoad.FIRST_DAY + i * PilgrimRoad.COMES_EVERY)[0].road)
	return out


## Who puts the lamps out comes by the road with the most of them, of two alike the later.
func _check_busiest() -> void:
	var of: Dictionary[PackedInt32Array, int] = {PackedInt32Array([1, 0, 0]): 0, PackedInt32Array([2, 2, 0]): 1, PackedInt32Array([3, 1, 2]): 0,
		PackedInt32Array([1, 2, 2]): 2, PackedInt32Array([0, 0, 1]): 2, PackedInt32Array([3, 3, 1]): 1}
	for lamps: PackedInt32Array in of:
		var burning: Array[PilgrimRoad.Post] = []
		for road: int in lamps.size():
			for i: int in lamps[road]:
				burning.append(PilgrimRoad.Post.new())
				burning[-1].road = road
		check_eq(Snuffer.busiest(burning), of[lamps], "lamps %s" % [lamps])


## The raise that opens it: a note says where, and that is no end of the game; in a world without one it is.
func _check_opens() -> void:
	for third: bool in [false, true]:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns"] + (["--third-dungeon"] if third else [])))
		add_node(main)
		main.set_physics_process(false)
		await await_frames(1)
		var d: WorldData = main.world.data
		check_eq(SurfaceGen.opened_by(d, Config.ENTRANCE2_TIER), [Config.MAP_DUNGEON2], "tier 1 opens the second")
		check_eq(SurfaceGen.opened_by(d, Config.ENTRANCE3_TIER), [Config.MAP_DUNGEON3] if third else [], "tier 2 the third, where there is one")
		main.world_progress().altar_tier = Config.ENTRANCE3_TIER
		main.world.altar_tier_changed()
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main._on_altar_raised(Config.ENTRANCE3_TIER, 0)
		var said: PackedStringArray = main.hud._note_texts
		var where: String = NamesKo.entrance_open(Config.MAP_DUNGEON3, SurfaceGen.entrance3_rect(d).get_center() - Aim.feet_cell(main.player.sim_position))
		check(said.has(NamesKo.altar_raised(Config.ENTRANCE3_TIER)) and said.has(NamesKo.ALTAR_TOP) != third, "third %s: the end is told of without one only: %s" % [third, said])
		check(Array(said).any(func(t: String) -> bool: return t.ends_with("땅이 갈라졌습니다")) == third and (not third or said[0] == where), "third %s: where it opened, the newest: %s" % [third, said])
		main.get_parent().remove_child(main)
		main.free()
