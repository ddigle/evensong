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
		check_eq(_roads(PilgrimRoad.posts(plain)), [[0], [0, 1], [0, 1], [0, 1]][tier], "village %d, tier %d, no third way down" % [kind, tier])
		check_eq(_roads(PilgrimRoad.posts(d)), [[0], [0, 1], [0, 1, 2], [0, 1, 2]][tier], "village %d, tier %d: a road from each that is open" % [kind, tier])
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


## The raise that opens it: the line says where from then on, a note to who is below; and that is no end of the game. In a world without one it is.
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
		_check_card(d, third)
		main.world_progress().altar_tier = Config.ENTRANCE3_TIER
		main.world.altar_tier_changed()
		var said: PackedStringArray = _raised(main)
		main._update_next_step()
		var way: Vector2i = SurfaceGen.entrance3_rect(d).get_center() - Aim.feet_cell(main.player.sim_position)
		var line: PackedStringArray = PackedStringArray(["", NamesKo.next_enter(Config.MAP_DUNGEON3, way)])
		check(said.has(NamesKo.altar_raised(Config.ENTRANCE3_TIER)) and said.has(NamesKo.ALTAR_TOP) != third, "third %s: the end is told of without one only: %s" % [third, said])
		check((main.hud.next_step == line) == third and main._next_done != third and not said.has(NamesKo.entrance_open(Config.MAP_DUNGEON3, way)), "third %s: the line says where: %s" % [third, main.hud.next_step])
		if third:
			check(line[1].ends_with(" 먼 곳의 갈라진 땅에 들어가기"), line[1])
			_check_row(main, line)
		_check_villagers(d, third)
		main.travel(Config.MAP_DUNGEON)
		said = _raised(main)
		check(Array(said).any(func(t: String) -> bool: return t.ends_with("땅이 갈라졌습니다")) == third and not main.hud.next_step.has(line[1]), "third %s: a note to who is below: %s" % [third, said])
		if third:
			_check_stage(main)
		main.get_parent().remove_child(main)
		main.free()


## The third stage's line from there on (Main.tier3_stage): what waits down there, its relic, the raise with it; and that one is the end.
func _check_stage(main: Main) -> void:
	var p: WorldProgress = main.world_progress()
	var inv: Inventory = main.player.inventory
	main.travel(Config.MAP_DUNGEON3)
	main._update_next_step()
	check_eq(main.hud.next_step, PackedStringArray(["", NamesKo.next_demon()]), "down there: who waits")
	p.boss3_defeated = true
	main._update_next_step()
	check(not main._next_done and not main.hud.next_step.has(NamesKo.next_demon()), "down, the relic in nobody's bag: nothing of it, and it is not over (%s)" % main.hud.next_step)
	inv.add(Config.DEMON_RELIC, 1)
	main._standing.append(Crafting.RELIC)
	main._update_next_step()
	check(main.hud.next_step.size() == 2 and not main._next_done, "its relic: on to the bench (%s)" % main.hud.next_step)
	check_eq(Main.tier3_step(inv, p, Config.MAP_DUNGEON3), PackedStringArray(["", NamesKo.NEXT_RAISE3]), "which stands: raise")
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == Config.DEMON_RELIC:
			inv.remove(i, 1)
	check_eq(Main.tier3_step(inv, p, Config.MAP_SURFACE, Vector2i.ZERO, false, true), PackedStringArray(["", NamesKo.NEXT_RELIC_STORED]), "it lies in a chest: out with it")
	check_eq(Main.tier3_step(inv, p, Config.MAP_SURFACE, Vector2i.ZERO, true), Main.relic_step(inv), "on the ground: pick it up")
	var d: WorldData = main.world.data
	var drop: WorldData.Drop = WorldData.Drop.new()
	drop.item = Config.DEMON_RELIC
	d.drops[99999] = drop
	check(main._relic_lies(inv, p, Config.DEMON_RELIC) and not main._relic_lies(inv, p, Config.SAINT_RELIC), "and it is found there, not the one that is used")
	d.drops.erase(99999)
	p.altar_tier = Config.ALTAR_TIER_MAX
	main.world.altar_tier_changed()
	var said: PackedStringArray = _raised(main, Config.ALTAR_TIER_MAX)
	check(said.has(NamesKo.ALTAR_TOP) and said.has(NamesKo.altar_raised(Config.ALTAR_TIER_MAX)), "raised: the end is told of (%s)" % [said])
	main._update_next_step()
	check(main._next_done, "and the line is over")


## What is said as the altar reaches tier `tier`.
func _raised(main: Main, tier: int = Config.ENTRANCE3_TIER) -> PackedStringArray:
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	var had: String = NamesKo.RELIC_GOT[WorldProgress.RELICS[tier - 1]]
	main.hud.note(had, Config.NOTE_GOAL_MS)
	main._on_altar_raised(tier, 0)
	check(not main.hud._note_texts.has(had), "raised to %d: its relic asks for it no more" % tier)
	return main.hud._note_texts


## Under that line stands what stands alone in a world without it: the village's, then the silver he has not got.
func _check_row(main: Main, line: PackedStringArray) -> void:
	main._village_calls = &"smith"
	main._update_next_step()
	check(main.hud.next_step == line and main.hud.next_hint == Main.asks_row(&"smith"), "who asks for something: %s" % main.hud.next_hint)
	main._village_calls = &""
	main._aside_looked = -Main.ERRAND_LOOK_TICKS
	main._update_next_step()
	check(main.hud.next_step == line and main.hud.next_hint.contains("은광석 0/"), "nobody: the silver, and where it is: %s" % main.hud.next_hint)


## The raise's card: a seal breaks with the first in every world, with the second where there is a third way down, with the third never.
func _check_card(d: WorldData, third: bool) -> void:
	for r: Crafting.Recipe in Crafting.recipes():
		if r.is_upgrade() and not r.inputs.is_empty() and r.from_tier() < Config.ALTAR_TIER_MAX:
			var c: InfoCard.Content = InfoCard.of_recipe(r, "paladin", Inventory.new(), null, d)
			var opens: bool = r.from_tier() == 0 or third and r.from_tier() == 1
			var does: String = NamesKo.recipe_does(r, "paladin", opens)
			check(c.says(does) and does.contains("봉인") == opens, "third %s, from tier %d: %s: %s" % [third, r.from_tier(), does, c.blocks])
			check(InfoCard.height_of(c, InfoCard.rows_of(c).size()) <= InfoCard.BESIDE_MAX_H, "third %s, from tier %d: it fits" % [third, r.from_tier()])


## The four say their lines of it while it is open and what waits there stands, and the two the saint's fall left that no longer fit are not said then. The
## innkeeper has hers before anything else, once, from the morning after.
func _check_villagers(d: WorldData, third: bool) -> void:
	var p: WorldProgress = d.progress
	p.boss2_defeated = true
	for down: bool in [false, true]:
		p.boss3_defeated = down
		var of: Array[String] = []
		var after: Array = []
		for id: StringName in VillagerTalk.IDS:
			for row: Array in NamesKo.VILLAGER_LINES[id]:
				var when: Dictionary = row[1]
				if when.has("ground") and VillagerTalk._holds(when, DayClock.Phase.DAY, p, d, Weather.Kind.CLEAR):
					of.append("%s %s" % [id, when["ground"]])
				if when.has("demon") and VillagerTalk._holds(when, DayClock.Phase.DAY, p, d, Weather.Kind.CLEAR):
					after.append(id)
		check_eq(after, Array(VillagerTalk.IDS) if down else [], "a word of its fall from each, once it is down")
		check_eq(of, ["farmer true", "innkeeper true", "smith true", "miller true"] if third and not down else ["farmer false", "miller false"], "third %s, its boss down %s" % [third, down])
	p.boss3_defeated = false
	var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(d.world_seed, true, d)
	p.day_tier = Config.ENTRANCE3_TIER - 1
	check_eq(visit.tells_of_ground(&"innkeeper", p), "", "the day it opened: not yet")
	p.day_tier = Config.ENTRANCE3_TIER
	check_eq(visit.tells_of_ground(&"farmer", p), "", "the innkeeper's to say")
	var inv: Inventory = Inventory.new()
	check((visit.talk(&"innkeeper", p, inv, DayClock.Phase.DAY).text == NamesKo.GROUND_OPEN) == third, "third %s: the first she says" % third)
	check(visit.talk(&"innkeeper", p, inv, DayClock.Phase.DAY).text != NamesKo.GROUND_OPEN, "once")
