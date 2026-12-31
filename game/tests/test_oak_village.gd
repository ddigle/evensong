extends "res://tests/base_test.gd"
## R92 (●), the oak village (world/village.gd Kind.OAK, world/village_view.gd): every new world starts in it, and which of the
## two villages a world holds is read from its cells; a world of the front village is made exactly as before. Its plots are floor until the altar's
## tier raises them, by world edits, a whole plot at a time and never on anyone or anything; a save and a joiner's world carry them as they stand. Every
## door is reached with none and with all of them up. The view shows what stands, live, here and on a session's client.

const SEED: int = 4242
## WorldData.content_hash() of the front village's worlds as they were made before there was a second one (seed -> hash, x86_64 like SurfaceGen.GOLDEN_HASH).
const FRONT_HASHES: Dictionary[int, String] = {1: "536f374cdfdd6e64d4d672711ca2c6b5", 43: "831d25263af40c302bafd0a270bd8f00",
	4242: "bb3f55f172483e2fe4f90d1760aab61e"}
const TIER_PLOTS: Array[Array] = [[], [&"inn", &"smithy", &"lamps1"], [&"inn", &"smithy", &"lamps1", &"mill", &"house_w", &"house_e", &"lamps2"]]
const NewWorldsTest := preload("res://tests/test_new_worlds.gd")
const FineWalk := preload("res://tests/test_fine_walk.gd")
const NetCombatTest := preload("res://tests/test_net_combat.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const NONE: Array[Vector2] = []
## R105: md5 of the cells of a village that worlds were made with, by kind.
const KEPT: Dictionary[int, String] = {Village.Kind.OAK: "2a33276f020925233773686a6317d298", Village.Kind.RIVER: "6b95f05fac03fa3963f520e1531e5f46"}
## R106: WorldData.content_hash() of the oak village's worlds as they were made while it was the only one of its sort.
const OAK_HASHES: Dictionary[int, String] = {1: "0bb53663bbfc99af5a70d3c8d18b7f2b", 43: "8d5287896e9a612a8146a61276cdd9ea",
	4242: "81a2ee1c15684607516492dea3b2317d"}

## The village asked about (test_near_village.gd: the near one).
var kind: int = Village.Kind.OAK


func run() -> Array[String]:
	_check_stamp()
	_check_kept()
	_check_ways()
	_check_kinds()
	_check_raise()
	_check_waits()
	_check_places()
	_check_saves()
	await _check_view()
	await _check_main()
	await _check_session()
	return failures


func oak(s: int = SEED) -> WorldData:
	return SurfaceGen.generate(s, Config.MAP_SIZE, kind)


static func standing(d: WorldData) -> Array:
	var out: Array = []
	for p: Village.Plot in Village.layout_of(d).plots:
		if Village.raised(d, p.id):
			out.append(p.id)
	return out


## Plot `id`'s first cell on the map.
static func cell_of(d: WorldData, id: StringName) -> Vector2i:
	return Village.origin_of(d) + Village.layout_of(d).plot(id).cells[0]


## A cell at the inn's edge, and by no other plot.
func by_inn(d: WorldData) -> Vector2i:
	return cell_of(d, &"inn") + Vector2i(-1, 0)


func _check_stamp() -> void:
	var d: WorldData = oak()
	if not check(Village.kind_of(d) == kind and Village.present(d), "a world made with the oak village holds it"):
		return
	var l: Village.Layout = Village.layout(kind)
	var o: Vector2i = Village.origin_of(d)
	var want: Dictionary[Vector2i, int] = {}
	for c: Vector2i in l.solid:
		want[c] = WorldData.PLACEABLE_VILLAGE
	for c: Vector2i in l.water:
		want[c] = WorldData.PLACEABLE_VILLAGE_WATER
	for c: Vector2i in l.trees:
		want[c] = WorldData.PLACEABLE_TREE
	for c: Vector2i in l.floor_cells:
		want[c] = WorldData.PLACEABLE_VILLAGE_FLOOR
	check_eq(want.size(), l.solid.size() + l.water.size() + l.trees.size() + l.floor_cells.size(), "no cell of the layout is two things")
	for y: int in Config.ALTAR_FOOTPRINT.y:
		for x: int in Config.ALTAR_FOOTPRINT.x:
			want[l.altar + Vector2i(x, y)] = WorldData.PLACEABLE_ALTAR
	var wrong: int = 0
	var soil: int = 0
	for y: int in range(-1, l.size.y + 1):
		for x: int in range(-1, l.size.x + 1):
			var c: Vector2i = Vector2i(x, y)
			wrong += 0 if d.get_value(WorldData.Layer.PLACEABLE, o + c) == want.get(c, 0) else 1
			wrong += 0 if d.get_value(WorldData.Layer.VEGETATION, o + c) == 0 and d.terrain_at(o + c) != Terrain.ASH else 1
			soil += 1 if d.terrain_at(o + c) == Terrain.SOIL else 0
	check_eq(wrong, 0, "the map holds the layout, and nothing else of the generator's lies in it or beside it")
	check_eq(soil, l.soil.size(), "the garden is its soil")
	for p: Village.Plot in l.plots:
		var open: bool = true
		for c: Vector2i in p.cells:
			open = open and l.under.has(c) and not Movement.is_blocked(d, o + c)
		check(open and p.tier in [1, 2], "plot %s is village floor to start with" % p.id)
	check_eq(d.altar_rect, SurfaceGen.generate(SEED).altar_rect, "the altar stands where it stands without a village")
	check(Building.is_village(d, cell_of(d, &"inn")) and WorldItems.tile_refusal(d, cell_of(d, &"inn"), false) == WorldItems.WHY_VILLAGE,
		"nothing is built or put on a plot")
	var gate: Vector2i = Village.south_gate(d)
	check(gate.y == Village.rect(d).end.y - 1 and absi(gate.x - d.altar_rect.get_center().x) <= 1, "the south gate is the road's end (%s)" % gate)
	if not l.trees.is_empty():
		check_eq(Village.under(d, o + l.trees[0]), WorldData.PLACEABLE_NONE, "a felled tree of the wood leaves open ground")


## R105: worlds hold the village's cells and draw it from the layout, so what those cells are stays: a village laid out otherwise is a new
## Kind (R92), else the old worlds' houses block where none is drawn. Only what is looked at may change.
func _check_kept() -> void:
	var l: Village.Layout = Village.layout(kind)
	var plots: Array = []
	for p: Village.Plot in l.plots:
		if p.id != Belfry.PLOT:  # floor in every world till its people build there (test_belfry)
			plots.append([String(p.id), p.tier, p.cells])
	var cells: String = var_to_str([l.size, l.altar, l.anchor, l.slots, l.solid, l.water, l.floor_cells, l.soil, l.trees, plots, l.fine])
	if KEPT.has(kind):
		check_eq(cells.md5_text(), KEPT[kind], "the village's cells are those the worlds made before were given")
	if l.pieces.is_empty():
		return  # the river village's picture is one scene (Town3D)
	var looked: int = 0
	for e: Variant in l.pieces:
		var piece: Dictionary = e
		var spec: SolidArt.Spec = SolidArt.spec(StringName(str(piece["solid"])))
		looked += 1 if spec.size == Vector2i.ONE else 0
	check(looked >= 14, "%d of its pieces are only looked at (looks.py), without a flat picture that could hide anyone" % looked)


## Nothing can be put on the people's ways (they never look what stands there): every cell of them is village floor, and no wall or door goes
## down whose front would cover one, or a plot: the house stood up inside that front and shut the doorway for good.
func _check_ways() -> void:
	var d: WorldData = oak()
	var o: Vector2i = Village.origin_of(d)
	var open: Array[Vector2i] = []
	for e: Dictionary in Village.layout_of(d).villagers:
		var ways: Array = e["day"]
		for way: Array in ways + [e["evening"], e["home"]]:
			for at: Array in way:
				var c: Vector2i = Vector2i(Village.num(at[0]), Village.num(at[1]))
				if WorldItems.tile_refusal(d, o + c, true) != WorldItems.WHY_VILLAGE:
					open.append(c)
	check(open.is_empty(), "no chest goes down on a way (%s)" % str(open))
	var over: int = 0
	var fronts: int = 0
	var l: Village.Layout = Village.layout_of(d)
	for y: int in range(-1, l.size.y):
		for x: int in l.size.x:
			var c: Vector2i = o + Vector2i(x, y)
			for piece: StringName in [&"stone_wall", &"door"]:
				if not Building.refusal(d, feet_by(c), piece, c, 3).is_empty():
					continue
				fronts += 1
				var v: Vector2i = Vector2i(x, y + 1)
				over += 1 if l.plot_at.has(v) or l.ways.has(v) or piece == &"door" and l.plot_at.has(v + Vector2i.DOWN) else 0
	check(fronts > 100 and over == 0, "of the %d walls and doors that may go down here, %d cover a plot or a way" % [fronts, over])
	# One built before that rule keeps the plot waiting, and is told of like anything else in the way.
	var plot: Vector2i = o + l.plot(&"smithy").cells[0]
	d.set_value(WorldData.Layer.WALL, plot + Vector2i.UP, Walls.pack(Walls.KIND_DOOR_OPEN, 0))
	NewWorldsTest.put(d, Village.raise_edits(d, 1))
	check(not Village.raised(d, &"smithy") and str(Village.waiting_plots(d, 1)) == str([&"smithy"]), "a door over the smithy's plot: it waits (%s)" % [standing(d)])
	check_eq(Village.in_the_way(d, &"smithy"), &"wall", "and that is what is told")
	d.set_value(WorldData.Layer.WALL, plot + Vector2i.UP, 0)
	NewWorldsTest.put(d, Village.raise_edits(d, 1))
	check(Village.raised(d, &"smithy"), "taken down: it stands")


## Feet on the tile west of `c`: in reach, and out of the way of what is built there.
static func feet_by(c: Vector2i) -> Vector2:
	return Arena.spawn_feet(c + Vector2i(-1, 0))


func _check_kinds() -> void:
	for s: int in FRONT_HASHES:
		var f: WorldData = SurfaceGen.generate(s, Config.MAP_SIZE, Village.Kind.FRONT)
		check_eq(f.content_hash(), FRONT_HASHES[s], "seed %d: a front village world is made as it always was" % s)
		check(Village.kind_of(f) == Village.Kind.FRONT and Village.kind_of(oak(s)) == kind
			and Village.kind_of(SurfaceGen.generate(s)) == Village.Kind.NONE, "seed %d: each world's own village is told from its cells" % s)
		for tier: int in 3:
			check(Village.raise_edits(f, tier).is_empty() and not Village.waiting(f, tier), "the front village gains nothing at tier %d" % tier)
	for s: int in OAK_HASHES:
		check_eq(SurfaceGen.generate(s, Config.MAP_SIZE, Village.Kind.OAK).content_hash(), OAK_HASHES[s], "seed %d: an oak village world is made as it always was" % s)
	for a: int in Village.KINDS:  # kind_of asks in this order: no village has water where another is told by
		var at: Vector2i = Village.layout(a).anchor - Village.layout(a).altar
		for b: int in Village.KINDS:
			check(a == b or not Village.layout(b).water.has(at + Village.layout(b).altar), "village %d is not taken for village %d" % [b, a])
	var frozen: WorldData = oak()
	frozen.set_value(WorldData.Layer.PLACEABLE, Village.origin_of(frozen) + Village.layout_of(frozen).anchor, WorldData.PLACEABLE_ICE)
	check_eq(Village.kind_of(frozen), kind, "its pond frozen: still the oak village")
	var small: WorldData = SurfaceGen.generate(SEED, Vector2i(48, 40), kind)
	check(Village.kind_of(small) == Village.Kind.NONE and small.altar_rect.has_area(), "a map too small for it has none")
	# a client makes the host's world again to compare it (SessionClient.on_welcome), also after the village grew
	for k: int in [Village.Kind.FRONT, kind]:
		var host: WorldData = SurfaceGen.generate(SEED, Config.MAP_SIZE, k)
		var made_hash: String = host.content_hash()
		NewWorldsTest.put(host, Village.raise_edits(host, 2))
		var got: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(host))
		check(got != null and Village.kind_of(got) == k, "a joiner reads which village it got")
		check_eq(SurfaceGen.generate(got.world_seed, got.size, Village.kind_of(got)).content_hash(), made_hash, "and makes the same world from its seed")
	check_eq(CliOptions.parse(PackedStringArray(["--no-village"])).no_village, true, "--no-village: a plain surface")


func _check_raise() -> void:
	for tier: int in 3:
		var d: WorldData = oak()
		var before: String = d.content_hash()
		var edits: Array[EditLog.WorldEdit] = Village.raise_edits(d, tier)
		check_eq(d.content_hash(), before, "raise_edits only reads")
		var cells: int = 0
		for p: Village.Plot in Village.layout_of(d).plots:
			cells += p.cells.size() if p.tier <= tier and p.id != Belfry.PLOT else 0
		check_eq(edits.size(), cells, "tier %d: every cell of its plots" % tier)
		NewWorldsTest.put(d, edits)
		check(standing(d) == TIER_PLOTS[tier] and not Village.waiting(d, tier), "tier %d: %s stand" % [tier, standing(d)])
		check(Village.raise_edits(d, tier).is_empty(), "and nothing more to do")
		check(Village.raised(d, &"") and not Village.raised(d, &"castle"), "what is there from the start stands, what is not known does not")
		check(Movement.is_blocked(d, cell_of(d, &"inn")) == (tier > 0) and Combat.blocks_line(d, cell_of(d, &"inn")) == (tier > 0), "it blocks when it stands")
		if tier == 1:
			NewWorldsTest.put(d, Village.raise_edits(d, 2))
			check_eq(standing(d), TIER_PLOTS[2], "then the next tier's")
			check(Village.raise_edits(d, 0).is_empty(), "nothing comes down")


## Whoever or whatever is on a plot keeps that plot, and only that one, down.
func _check_waits() -> void:
	var rest: Array = [&"smithy", &"lamps1"]
	var d: WorldData = oak()
	var c: Vector2i = cell_of(d, &"inn")
	var on: Array[Vector2] = [Arena.spawn_feet(c)]
	for who: Array in [["a creature", on, NONE, NONE], ["a player", NONE, on, NONE], ["a guest beside it", NONE, NONE, [Arena.spawn_feet(c + Vector2i(-1, 0))] as Array[Vector2]]]:
		var bodies: Array[Vector2] = who[1]
		var players: Array[Vector2] = who[2]
		var predicted: Array[Vector2] = who[3]
		var w: WorldData = oak()
		NewWorldsTest.put(w, Village.raise_edits(w, 1, bodies, players, predicted))
		check(standing(w) == rest and Village.waiting(w, 1), "%s: the inn waits (%s)" % [who[0], standing(w)])
		NewWorldsTest.put(w, Village.raise_edits(w, 1))
		check_eq(standing(w), TIER_PLOTS[1], "gone: it stands")
	var beside: Array[Vector2] = [Arena.spawn_feet(c + Vector2i(-1, 0))]
	check_eq(Village.raise_edits(d, 1, beside).size(), Village.raise_edits(d, 1).size(), "a creature beside it does not hold it up")
	# What lies there does not keep a neighbour away for good: it is by the house then, all of it, where one can walk to it.
	var heap: WorldData = oak()
	for at: Vector2i in Village.layout_of(heap).plot(&"smithy").cells + Village.layout_of(heap).plot(&"inn").cells:
		EditLog.apply_to_data(heap, EditLog.WorldEdit.drop_put(WorldData.Drop.new(heap.new_drop_id(), &"stone_a", 2, 0,
			(Village.origin_of(heap) + at) * Config.TILE + Vector2i(8, 8))))
	var lay: int = heap.drops.size()
	NewWorldsTest.put(heap, Village.raise_edits(heap, 1))
	check_eq(standing(heap), TIER_PLOTS[1], "items dropped there: the houses rise all the same")
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(heap, Aim.feet_cell(AltarMove.slot_feet(heap.altar_rect, heap)[0]))
	var lost: Array[String] = []
	for id: int in heap.drop_ids():
		var at: Vector2i = heap.drops[id].cell()
		if heap.drops[id].count != 2 or not walk.has(at) or Village.plot_at(heap, at) != null or Village.covered(heap, at):
			lost.append("%s walk=%s hidden=%s" % [at - Village.origin_of(heap), walk.has(at), Village.covered(heap, at)])
	check(lay > 30 and heap.drops.size() == lay and lost.is_empty(), "and the %d things lie beside them, on no plot and behind no house (%s)" % [lay, lost])
	# A few of them, in every village that grows: each by itself, on the villagers' ways, where no bush grows over it.
	for kind: int in [Village.Kind.RIVER, Village.Kind.OAK, Village.Kind.NEAR]:
		var few: WorldData = SurfaceGen.generate(3, Config.MAP_SIZE, kind)
		var o: Vector2i = Village.origin_of(few)
		# Where the anvil comes to stand: a way runs just north of it, which its picture hides (the river's stands off the ways: any of the plot).
		var floor_of: Array[Vector2i] = Village.layout(kind).plot(&"smithy").cells
		var anvil: Array[Vector2i] = floor_of.filter(func(c: Vector2i) -> bool: return Village.layout(kind).ways.has(c + Vector2i.UP))
		check(anvil.is_empty() == (kind == Village.Kind.RIVER), "village %d: setup: a way behind the anvil" % kind)
		if anvil.is_empty():
			anvil = floor_of.slice(0, 2)
		for i: int in 4:
			EditLog.apply_to_data(few, EditLog.WorldEdit.drop_put(WorldData.Drop.new(few.new_drop_id(), &"stone_a", 1, 0,
				(o + anvil[i % anvil.size()]) * Config.TILE + Vector2i(8, 8))))
		var were: int = few.drops.size()
		NewWorldsTest.put(few, Village.raise_edits(few, 1))
		var ways_got: Dictionary[Vector2i, bool] = {}
		for id: int in few.drop_ids():
			var at: Vector2i = few.drops[id].cell()
			if Village.layout(kind).ways.has(at - o) and not Village.covered(few, at) and not Movement.is_blocked(few, at + Vector2i.DOWN):
				ways_got[at] = true
		check(Village.raised(few, &"smithy") and few.drops.size() == were and ways_got.size() == 4, "village %d: four things on four cells of the ways, none behind the anvil (%s)" % [kind, ways_got.keys()])
	# Nowhere to lay it: it stays, and so does the plot as it is.
	var shut: WorldData = oak()
	var ground: Array[Vector2i] = Village.layout_of(shut).plot(&"smithy").cells
	var ring: Dictionary[Vector2i, int] = {}
	for at: Vector2i in ground:
		for y: int in range(-1, 2):
			for x: int in range(-1, 2):
				var by: Vector2i = Village.origin_of(shut) + at + Vector2i(x, y)
				if not ground.has(at + Vector2i(x, y)) and not ring.has(by):
					ring[by] = shut.get_value(WorldData.Layer.PLACEABLE, by)
					shut.set_value(WorldData.Layer.PLACEABLE, by, WorldData.PLACEABLE_VILLAGE)
	var lone: WorldData.Drop = WorldData.Drop.new(shut.new_drop_id(), &"stone_a", 1, 0, (Village.origin_of(shut) + ground[0]) * Config.TILE + Vector2i(8, 8))
	EditLog.apply_to_data(shut, EditLog.WorldEdit.drop_put(lone))
	NewWorldsTest.put(shut, Village.raise_edits(shut, 1))
	check(not Village.raised(shut, &"smithy") and shut.drops[lone.id].same_as(lone), "no ground about to lay it on: it stays, the smithy waits")
	for by: Vector2i in ring:
		shut.set_value(WorldData.Layer.PLACEABLE, by, ring[by])
	NewWorldsTest.put(shut, Village.raise_edits(shut, 1))
	check(Village.raised(shut, &"smithy") and shut.drops.size() == 1 and not shut.drops[lone.id].same_as(lone), "ground again: it is laid there")
	NewWorldsTest.put(d, Village.raise_edits(d, 1, on))
	for p: int in [WorldData.PLACEABLE_BAG, WorldData.PLACEABLE_MERCHANT, WorldData.PLACEABLE_ALTAR]:
		d.set_value(WorldData.Layer.PLACEABLE, c, p)
		check(Village.raise_edits(d, 1).is_empty(), "placeable %s there: it waits" % WorldData.PLACEABLE_NAMES[p])
		check_eq(Village.in_the_way(d, &"inn"), {WorldData.PLACEABLE_BAG: &"bag", WorldData.PLACEABLE_ALTAR: &"altar"}.get(p, &""), "and that is what is told")
	d.set_value(WorldData.Layer.PLACEABLE, c, Village.under(d, c))
	NewWorldsTest.put(d, Village.raise_edits(d, 1))
	check_eq(standing(d), TIER_PLOTS[1], "lifted: it stands")
	# The altar moved beside the inn's plot: its spawn slots keep the plot open, and it comes home again.
	var m: WorldData = oak()
	NewWorldsTest.put(m, AltarMove.pickup_edits(m))
	m.refresh_altar_rect()
	var inn: Village.Plot = Village.layout_of(m).plot(&"inn")
	var tried: int = 0
	var held: int = 0
	for y: int in range(10, 20):
		for x: int in range(5, 20):
			var rect: Rect2i = Rect2i(Village.origin_of(m) + Vector2i(x, y), Config.ALTAR_FOOTPRINT)
			if not AltarMove.place_refusal(m, rect).is_empty():
				continue
			NewWorldsTest.put(m, AltarMove.place_edits(rect))
			m.refresh_altar_rect()
			tried += 1
			var up: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(m))
			NewWorldsTest.put(up, Village.raise_edits(up, 1))
			held += 0 if Village.raised(up, inn.id) else 1
			if not Village.raised(up, inn.id):
				check_eq(Village.in_the_way(up, inn.id), &"altar", "the altar at %s is told of" % rect.position)
			for f: Vector2 in AltarMove.slot_feet(rect, up):
				check(Movement.can_stand(up, f) and (Building.reaches(up, Aim.feet_cell(f), {} as Dictionary[Vector2i, bool])
					or FineWalk._gets_away(up, f, Config.BUILD_SEAL_REACH_TILES * Config.TILE)),
					"the altar at %s: its slot at %s is open and not walled in" % [rect.position, f])
			NewWorldsTest.put(m, AltarMove.pickup_edits(m))
			m.refresh_altar_rect()
	check(tried > 0 and held > 0, "%d altar places round the inn's plot, %d keep it down" % [tried, held])
	# The merchant never takes a plot, wherever the altar goes: he would keep it for good.
	var plots: int = 0
	var on_way: int = 0
	var seen: int = 0
	for y: int in range(2, 32, 3):
		for x: int in range(2, 48, 3):
			var rect: Rect2i = Rect2i(Village.origin_of(m) + Vector2i(x, y), Config.ALTAR_FOOTPRINT)
			if not AltarMove.place_refusal(m, rect).is_empty():
				continue
			NewWorldsTest.put(m, AltarMove.place_edits(rect))
			m.refresh_altar_rect()
			var to: Vector2i = Merchant.target(m)
			seen += 1 if to != Walls.NO_CELL else 0
			on_way += 1 if to != Walls.NO_CELL and Village.layout_of(m).ways.has(to - Village.origin_of(m)) else 0
			plots += 1 if to != Walls.NO_CELL and Village.plot_at(m, to) != null else 0
			NewWorldsTest.put(m, AltarMove.pickup_edits(m))
			m.refresh_altar_rect()
	check(seen > 10 and plots == 0, "for %d altar places the merchant stands off the plots (%d on one)" % [seen, plots])
	check_eq(on_way, 0, "and off the ways and stops of the villagers, who would stand inside him")


## Every door and end of the road is reached from the plaza, with no plot up, with each alone and with all; no open ground gets shut in by a plot; the
## people's ways (layout villagers) cross nothing solid; the merchant stays reachable.
func _check_places() -> void:
	var l: Village.Layout = Village.layout(kind)
	var plain: WorldData = oak()
	NewWorldsTest.put(plain, Merchant.settle_edits(plain))
	var o: Vector2i = Village.origin_of(plain)
	var home: Vector2i = Aim.feet_cell(AltarMove.slot_feet(plain.altar_rect, plain)[0])
	var first: Dictionary[Vector2i, bool] = DungeonGen.reachable(plain, home)
	var sets: Array[Array] = [[], TIER_PLOTS[1], TIER_PLOTS[2]]
	for p: Village.Plot in l.plots:
		sets.append([p.id])
	for up: Array in sets:
		var d: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(plain))
		for id: StringName in up:
			for c: Vector2i in l.plot(id).cells:
				d.set_value(WorldData.Layer.PLACEABLE, o + c, WorldData.PLACEABLE_VILLAGE)
		var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, home)
		var missed: PackedStringArray = []
		for place: String in l.places:
			if not walk.has(o + l.places[place]):
				missed.append(place)
		check(missed.is_empty(), "with %s up: every door is reached (not %s)" % [up, ", ".join(missed)])
		var shut: Array[Vector2i] = []
		for c: Vector2i in first:
			if not walk.has(c) and not Movement.is_blocked(d, c) and not walks_out(d, c, walk):
				shut.append(c - o)
		check(shut.is_empty(), "with %s up: no ground is shut in (%s)" % [up, shut])
		for f: Vector2 in AltarMove.slot_feet(d.altar_rect, d):
			check(Movement.can_stand(d, f), "with %s up: spawn slot %s is standable" % [up, f])
		check(Merchant.reachable(d, Merchant.tile_of(d)), "with %s up: the merchant is reached" % str(up))
		var crossed: int = 0
		for e: Variant in l.villagers:
			var v: Dictionary = e
			var ways: Array = v["day"]
			ways = ways.duplicate()
			ways.append(v["evening"])
			ways.append(v["home"])
			for way: Array in ways:
				for at: Array in way:
					crossed += 1 if Movement.is_blocked(d, o + Vector2i(Village.num(at[0]), Village.num(at[1]))) else 0
		check_eq(crossed, 0, "with %s up: nobody's way crosses anything solid" % str(up))
	_check_first_chest(plain, first)


## `walk`: the cells reached from the plaza.
func _check_first_chest(d: WorldData, walk: Dictionary[Vector2i, bool]) -> void:
	var spot: Vector2i = NewWorldsTest.chest_spot(d, walk, NewWorldsTest.Sight.new(d))
	check(spot != Walls.NO_CELL, "a first chest goes down in sight (at %s)" % (spot - Village.origin_of(d)))


## R93: whether someone on cell `c` gets by single px to a cell of `walk`: past a turned wall there is room the cells know nothing of.
static func walks_out(d: WorldData, c: Vector2i, walk: Dictionary[Vector2i, bool]) -> bool:
	var open: Array[Vector2i] = [Vector2i(Arena.spawn_feet(c))]
	for y: int in Config.TILE:
		for x: int in Config.TILE:
			if not Movement.can_stand(d, Vector2(open[0])):
				open[0] = c * Config.TILE + Vector2i(x, y)
	if not Movement.can_stand(d, Vector2(open[0])):
		return true  # nobody stands there
	var seen: Dictionary[Vector2i, bool] = {open[0]: true}
	while not open.is_empty():
		var p: Vector2i = open.pop_back()
		if walk.has(Aim.feet_cell(Vector2(p))):
			return true
		for n: Vector2i in [p + Vector2i.UP, p + Vector2i.DOWN, p + Vector2i.LEFT, p + Vector2i.RIGHT]:
			if not seen.has(n) and Movement.can_stand(d, Vector2(n)):
				seen[n] = true
				open.append(n)
	return false


func _check_saves() -> void:
	for tier: int in 3:
		var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: oak(), Config.MAP_DUNGEON: DungeonGen.generate(SEED)}
		var d: WorldData = maps[Config.MAP_SURFACE]
		var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.on_maps(maps, SEED)
		d.progress.altar_tier = tier
		NewWorldsTest.put(d, Village.raise_edits(d, tier))
		var saved: WorldSave.Saved = WorldSave.read(WorldSave.capture(rig.live()))
		if not check(saved.ok(), "tier %d: the world is saved and read: %s" % [tier, saved.error]):
			continue
		var back: WorldData = saved.maps[Config.MAP_SURFACE]
		check(back.layers[WorldData.Layer.PLACEABLE] == d.layers[WorldData.Layer.PLACEABLE] and Village.kind_of(back) == kind
			and standing(back) == TIER_PLOTS[tier], "tier %d: it comes back as it stood (%s)" % [tier, standing(back)])
		check(WorldProgress.tier_of(back) == tier and Village.raise_edits(back, tier).is_empty(), "tier %d: and nothing is raised again" % tier)


# --- the view -----------------------------------------------------------------------------------------------------------------------

## How many pieces of plot `id` (its group; `until`: those before it) the view shows, of how many.
func _shown(v: VillageView, id: StringName, until: bool = false) -> Vector2i:
	var n: Vector2i = Vector2i.ZERO
	for part: VillageView.Part in v._parts:
		if (part.until if until else part.group) == id:
			n += Vector2i(1 if part.node.visible else 0, 1)
	return n


func _check_view() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	add_node(w)
	await await_frames(1)
	var l: Village.Layout = Village.layout(kind)
	for tier: int in 3:
		var d: WorldData = oak()
		NewWorldsTest.put(d, Village.raise_edits(d, tier))
		w.load_data(d)
		_check_shown(w, tier, "loaded at tier %d" % tier)
	check(w.fixtures.lamp_light == null, "its lamps are not the front village's one")
	# A plot rises while the world shows: its last cell brings the picture, faded in; its stakes go.
	var v: VillageView = w.village
	w.load_data(oak())
	var edits: Array[EditLog.WorldEdit] = Village.raise_edits(w.data, 2)
	for i: int in edits.size() - 1:
		w.apply_edit(edits[i])
	var last: StringName = Village.plot_at(w.data, edits[edits.size() - 1].cell).id
	check(_shown(v, last).x == 0 and _shown(v, &"inn").x == _shown(v, &"inn").y, "a plot shows with its last cell (%s not yet)" % last)
	check(not v._puffs.is_empty() and (w.entities.get_node(^"Village_inn") as Sprite2D).self_modulate.a < 1.0, "it rises in dust")
	w.apply_edit(edits[edits.size() - 1])
	_check_shown(w, 2, "raised live")
	await tree.create_timer(VillageView.RISE_SEC * 1.4).timeout
	await await_frames(2)
	check(v._puffs.is_empty() and v._tweens.is_empty() and (w.entities.get_node(^"Village_inn") as Sprite2D).self_modulate.a == 1.0, "and stands whole after it")
	# what hangs on the houses
	var hung: int = 0
	for e: SolidStage.Seen in v._seen:
		for h: SolidStage.Hung in e.hung:
			hung += 1 if e.spec != null and e.sprite.visible == (h.node as CanvasItem).visible else 0
	check_eq(hung, 1 + l.smoke.size(), "the sails and every chimney's smoke belong to a house and show with it")
	w.visible = false
	check(not w.village_floor.is_processing(), "nothing steps while it is hidden")
	w.visible = true
	check(w.village_floor.is_processing(), "and on again")
	# lights by the hour
	w.lighting.show_daylight(1.0)
	var night: int = 0
	for light: PointLight2D in v._lights:
		night += 1 if light.enabled and light.visible and light.energy > 0.0 else 0
	check_eq(night, l.lamps.size() + l.glows.size(), "every lamp and window shines at night with all up")
	w.lighting.show_daylight(0.0)
	check(v._lights.all(func(light: PointLight2D) -> bool: return not light.enabled), "none by day")
	check(_most_lights(v) <= 10, "at most %d of them over one piece of the ground (Godot draws 16 on an item)" % _most_lights(v))
	# a plant goes with its grass, and so does the painted floor there
	var o: Vector2i = Village.origin_of(w.data)
	var at: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in v._plants:
		if _plant_shows(v, c) and w.data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE:
			at = c
			break
	check(w.village_floor.covers(at), "the painted floor shows over plain grass")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, at, Terrain.SOIL))
	check(not _plant_shows(v, at) and not w.village_floor.covers(at) and not w.village_floor.covers(at - Vector2i.ONE), "tilled, the flowers there go and the soil shows")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, at, Terrain.GRASS))
	check(_plant_shows(v, at) and w.village_floor.covers(at), "and are back on grass")
	var over: Vector2i = at + Vector2i(0, -1)
	var stood: int = w.data.get_value(WorldData.Layer.WALL, over)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, over, Walls.KIND_STONE))
	check(not _plant_shows(v, at), "a wall on the tile above: its face comes down over them")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, over, stood))
	check(_plant_shows(v, at), "and they are back when it is gone")
	for c: Vector2i in l.soil:
		check(not w.village_floor.covers(o + c), "the garden shows its own soil")
	check(v.wet_at(l.anchor * Config.TILE + Vector2i(8, 8)) and v.open_water_at(l.anchor * Config.TILE + Vector2i(8, 8)), "the pond's water is told from its picture")
	check(not v.open_water_at(jetty_px(l)), "not under the dock")
	# the front village as before, without its two still figures
	w.load_data(SurfaceGen.generate(SEED, Config.MAP_SIZE, Village.Kind.FRONT))
	var fl: Village.Layout = Village.layout(Village.Kind.FRONT)
	var stand: int = fl.sprites.filter(func(e: Dictionary) -> bool: return e.get("flat", false) != true).size()
	check(v.standing.size() == stand and v._lights.is_empty() and v._seen.is_empty(), "the front village: its %d pieces, no solids" % stand)
	check(w.entities.get_node_or_null(^"Villager") == null, "its still villagers are gone (R92)")
	w.load_data(SurfaceGen.generate(SEED))
	check(v.standing.is_empty() and v.get_child_count() == 0 and w.village_floor.get_child_count() == 0 and v._seen.is_empty(), "no village: nothing")
	check(w.entities.get_node_or_null(^"Village_oak") == null and w.lighting.torches.get_node_or_null(^"VillageLamp") == null, "its pieces and lights are gone")


func _check_shown(w: GameWorld, tier: int, what: String) -> void:
	var wrong: PackedStringArray = []
	for p: Village.Plot in Village.layout(kind).plots:
		if p.id == Belfry.PLOT:
			continue
		var up: bool = p.tier <= tier
		var own: Vector2i = _shown(w.village, p.id)
		var stakes: Vector2i = _shown(w.village, p.id, true)
		if own.y == 0 or own.x != (own.y if up else 0) or stakes.x != (0 if up else stakes.y):
			wrong.append("%s %s stakes %s" % [p.id, own, stakes])
	check(wrong.is_empty(), "%s: a plot's pieces, shade and lights show when it stands, its stakes until then (%s)" % [what, ", ".join(wrong)])
	var always: Vector2i = _shown(w.village, &"")
	check(always.x + _hidden_stakes(tier) == always.y, "%s: the rest is always there" % what)


func _hidden_stakes(tier: int) -> int:
	var n: int = 0
	for e: Dictionary in Village.layout(kind).pieces:
		if e.has("until") and Village.layout(kind).plot(StringName(str(e["until"]))).tier <= tier:
			n += 1
	return n


static func _plant_shows(v: VillageView, c: Vector2i) -> bool:
	var sp: Sprite2D = v._plants[c][0]
	return sp.visible


## A village px on the dock's boards.
static func jetty_px(l: Village.Layout) -> Vector2i:
	for e: Dictionary in l.pieces:
		if str(e["solid"]).trim_prefix(SolidArt.NEAR) == "jetty":
			var img: Image = LightGen.to_rgba8((load(l.art + "jetty.png") as Texture2D).get_image())
			var at: Vector2i = Vector2i(Village.num(e["x"]), Village.num(e["y"])) - SolidArt.spec(StringName(str(e["solid"]))).foot
			for y: int in img.get_height():
				for x: int in img.get_width():
					if img.get_pixel(x, y).a > 0.5 and l.water.has((at + Vector2i(x, y)) / Config.TILE):
						return at + Vector2i(x, y)
	return Vector2i.ZERO


## The most of the village's lights that touch one 256 px square of the ground (a TileMapLayer's quadrant, one item to the renderer).
func _most_lights(v: VillageView) -> int:
	var most: int = 0
	for y: int in range(0, Config.MAP_SIZE.y, 16):
		for x: int in range(0, Config.MAP_SIZE.x, 16):
			var n: int = 0
			for light: PointLight2D in v._lights:
				var half: Vector2 = light.texture.get_size() / 2.0
				n += 1 if Rect2(Vector2(x, y) * Config.TILE, Vector2(256, 256)).intersects(Rect2(light.position - half, half * 2.0)) else 0
			most = maxi(most, n)
	return most


# --- the running game ---------------------------------------------------------------------------------------------------------------

## A new game: the altar goes up and the houses come, the player's own plot when he has left it.
func _check_main() -> void:
	Village.new_kind = kind  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	main.set_physics_process(false)
	await await_frames(2)
	var d: WorldData = main.world.data
	if check(Village.kind_of(d) == kind and standing(d).is_empty(), "a new game starts in the oak village, tier 0"):
		main.player.local_input = false
		var home: Vector2 = main.player.sim_position
		main.player.teleport(Arena.spawn_feet(cell_of(d, &"smithy")))
		main.world_progress().altar_tier = 1
		main.world.altar_tier_changed()
		main.raise_village()
		check(Village.raised(d, &"inn") and not Village.raised(d, &"smithy"), "tier 1: the inn stands, the smithy waits for the player on its ground")
		for i: int in Village.RAISE_RETRY_TICKS + 1:
			main._physics_process(1.0 / 60.0)
		check(not Village.raised(d, &"smithy"), "as long as he is there")
		var why: String = NamesKo.plot_waits([&"smithy"] as Array[StringName])
		check(not main.hud._note_texts.has(why), "a moment on it is not spoken of")
		for i: int in Village.RAISE_RETRY_TICKS * Village.WAIT_NOTE_TRIES:
			main._physics_process(1.0 / 60.0)
		check_eq(main.hud._note_texts.count(why), 1, "a while on it: the HUD says what is in the way (%s)" % why)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		for i: int in Village.RAISE_RETRY_TICKS * (Village.WAIT_NOTE_TRIES + 2):
			main._physics_process(1.0 / 60.0)
		check(not main.hud._note_texts.has(why), "once")
		main.world_progress().day += 1
		for i: int in Village.RAISE_RETRY_TICKS * (Village.WAIT_NOTE_TRIES + 2):
			main._physics_process(1.0 / 60.0)
		check_eq(main.hud._note_texts.count(why), 1, "and again the next day: a neighbour is missing")
		main.player.teleport(home)
		var at: Vector2i = cell_of(d, &"smithy")
		main.world.apply_edit(EditLog.WorldEdit.drop_put(WorldData.Drop.new(d.new_drop_id(), &"stone_a", 1, 0, at * Config.TILE + Vector2i(8, 8))))
		for i: int in Village.RAISE_RETRY_TICKS * 2 + 1:
			main._physics_process(1.0 / 60.0)
		check_eq(main.hud._note_texts.count(NamesKo.DROPS_MOVED), 1, "a stone lay there: he is told where it went, once")
		check_eq(standing(d), TIER_PLOTS[1], "a second after he left it stands too")
		check(Merchant.tile_of(d) != Walls.NO_CELL and Merchant.reachable(d, Merchant.tile_of(d)), "the merchant is there and reached")
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


## A session: the host's village stands as its tier says before anyone joins; what rises later reaches its players as the surface's edits, never on
## a guest; a guest makes the same world from the seed.
func _check_session() -> void:
	Village.new_kind = kind  # the runner makes plain worlds
	var helper: NetCombatTest = NetCombatTest.new()
	helper.tree = tree
	var r: NetCombatTest.Rig = helper._rig("paladin")
	var d: WorldData = r.surface.data
	check(Village.kind_of(d) == kind and standing(d).is_empty(), "a host's new world is the oak village's")
	r.s.generator_hash = SurfaceGen.generate(d.world_seed, d.size, kind).content_hash()  # NetSession.start's, before the merchant came
	var c: NetCombatTest.Client = helper._join(r, 101, "archer")
	check(c.s.active and Village.kind_of(c.surface.data) == kind, "a guest gets it")
	check(c.s.client.generator_match, "and its own generator makes the host's world")
	var m: NetMember = NetCombatTest.hm(r, c)
	m.player.teleport(Arena.spawn_feet(by_inn(d)))
	r.host.world_progress().altar_tier = 1
	var at: int = r.s.log_for(Config.MAP_SURFACE).size()
	r.host.raise_village(true)
	check_eq(standing(d), [&"smithy", &"lamps1"], "a guest at the inn's edge: it waits, his machine may have him on it already")
	m.player.teleport(r.surface.spawn_point(3))
	helper._tick(r, Village.RAISE_RETRY_TICKS + 5)
	check_eq(standing(d), TIER_PLOTS[1], "he left: it stands within a second")
	check_eq(r.s.log_for(Config.MAP_SURFACE).size() - at, Village.raise_edits(oak(), 1).size(), "each cell one edit")
	check(standing(c.surface.data) == TIER_PLOTS[1] and c.surface.data.layers[WorldData.Layer.PLACEABLE] == d.layers[WorldData.Layer.PLACEABLE], "the guest's world has it")
	_check_shown(c.surface, 1, "the guest's screen")
	helper._free_rig(r)
	helper.cleanup()
	Village.new_kind = Village.Kind.NONE
	await await_frames(1)
