extends "res://tests/test_oak_village.gd"
## R110, the river village (Village.Kind.RIVER, --map=new; its layout is made by tools/village/river.py): what test_oak_village.gd asks of a village that grows, but
## for its pictures (it has none yet) and the building in it (all its ground but the store yard and the green is village floor); every way in it walked with the feet's own box at every
## tier and with the altar carried off; the heights of its ground against the plan's; thirty seeds.

const SEEDS: int = 30
const WALK_PX: int = 4
## The most the ground may rise or fall over a step of WALK_PX where one walks, the banks under planks apart (units; the stairs go up 1.2 in 3 tiles).
const STEEPEST: float = 0.11
## The same for a step over a ramp's side, from its top or its foot onto the ground beside it.
const RAMP_SIDE: float = 0.41
const HEIGHTS: String = "res://tests/fixtures/river_heights.json"
## A cell of the stairs up the hill.
const STAIRS: Vector2i = Vector2i(36, 15)
const ThinTown := preload("res://tools/thin_town.gd")


func _init() -> void:
	kind = Village.Kind.RIVER


func run() -> Array[String]:
	_check_flag()
	_check_stamp()
	_check_kept()
	_check_kinds()
	_check_layout()
	_check_raise()
	_check_places()
	_check_walks()
	_check_widths()
	_check_altar_away()
	_check_astride()
	_check_heights()
	_check_tread()
	_check_seeds()
	_check_saves()
	await _check_trial_worlds()
	await _check_kept_kind()
	await _check_kept_below()
	await _check_shows()
	await _check_main()
	await _check_session()
	_check_plain_guest()
	_check_below()
	return failures


## Its first cell is a barrel's, by a lamp: looked for, as the plan may shift.
func by_inn(d: WorldData) -> Vector2i:
	var l: Village.Layout = Village.layout(kind)
	for c: Vector2i in l.plot(&"inn").cells:
		for step: Vector2i in DungeonGen.STEPS:
			var at: Vector2i = c + step
			var alone: bool = l.floor_cells.has(at)
			for i: int in 25:
				var by: Vector2i = at + Vector2i(i % 5 - 2, i / 5 - 2)
				alone = alone and (not l.plot_at.has(by) or l.plot(&"inn").cells.has(by))
			if alone:
				return Village.origin_of(d) + at
	fail("no cell by the inn alone")
	return Village.origin_of(d)


## Nothing of it is drawn yet: a plot has no pieces to count.
func _check_shown(_w: GameWorld, _tier: int, _what: String) -> void:
	pass


func _check_flag() -> void:
	var usual: CliOptions = CliOptions.parse(PackedStringArray(["--seed=3"]))
	check(not usual.map_new and usual.village < 0 and not CliOptions.parse(PackedStringArray(["--map=old"])).map_new, "without --map=new: nothing new")
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--map=new"]))
	check(o.map_new and o.errors.is_empty(), "--map=new")
	for bad: Array in [["--map=far"], ["--map=new", "--village=oak"], ["--no-village", "--map=new"]]:
		check(not CliOptions.parse(PackedStringArray(bad)).errors.is_empty(), "%s is refused" % [bad])


## What the plan says and the game does with it.
func _check_layout() -> void:
	var d: WorldData = oak()
	var l: Village.Layout = Village.layout(kind)
	var o: Vector2i = Village.origin_of(d)
	check(Village.rect(d) == Rect2i(34, 26, 60, 44) and MapCam.of(d) == MapCam.LAND, "60 x 44 cells about the map's middle (%s), with the new maps' camera" % Village.rect(d))
	check(Village.grows(kind) and not Village.is_modelled(kind) and not Village.has_open_ground(kind), "it grows, has no models and no open ground to speak of")
	_check_yard(d)
	check(l.trees.is_empty(), "its trees are cells that block")
	check(l.fine.size() > 10, "%d cells are shut in part, by a cart, tubs, the dock's end" % l.fine.size())
	for c: Vector2i in l.fine:
		check(l.fine[c] > 0 and l.fine[c] < 0xffff and (l.solid.has(c) or l.plot_at.has(c)) and not l.ways.has(c) and not l.places.values().has(c), "%s: from the start or with a plot, on nobody's way" % c)
	check_eq(Village.south_gate(d), o + l.places["south"], "the south gate is where the road leaves it")
	for other: int in Village.KINDS:
		if other != kind:
			var at: Vector2i = Village.layout(other).anchor - Village.layout(other).altar + l.altar
			check(not l.water.has(at), "no water where village %d is told by it" % other)
			check(not Village.layout(other).water.has(l.anchor - l.altar + Village.layout(other).altar), "nor water of village %d where this one is" % other)
	check(l.solid.has(Village.layout(Village.Kind.NEAR).anchor - Village.layout(Village.Kind.NEAR).altar + l.altar), "a stone lies there in the pond")
	check_eq(l.slots.size(), Config.SPAWN_SLOTS.size(), "its own nine places to start on")
	var zone: SafeZone = SafeZone.for_world(d)
	for i: int in l.slots.size():
		var feet: Vector2 = d.altar_center_px() + Vector2(l.slots[i])
		check(zone.is_in_safe_zone(feet) and feet == AltarMove.slot_feet(d.altar_rect, d)[i], "place %d lies in the light" % i)
		for k: int in i:
			check(Vector2(l.slots[i] - l.slots[k]).length() >= 1.9 * Config.TILE, "places %d and %d lie apart" % [i, k])
	check_eq(l.soil.size(), 10, "ten garden cells")
	for c: Vector2i in l.soil:
		check(Village.start_soil(d, o + c) and Farming.crop_light(d, o + c) and Farming.plant_refusal(d, Arena.spawn_feet(o + c + Vector2i(-1, 0)), "herbalist",
			Farming.KIND_HEALING, o + c).is_empty(), "a crop grows on garden cell %s" % c)


## The store yard and the green: the only cells of it that are nothing (Village.Layout). A chest goes down in the yard from the first day; the light of the
## altar's first tier reaches it, so that fields can be tilled there beside the garden.
func _check_yard(d: WorldData) -> void:
	var yard: Array[Vector2i] = []
	var green: Array[Vector2i] = []
	for y: int in range(Village.rect(d).position.y, Village.rect(d).end.y):
		for x: int in range(Village.rect(d).position.x, Village.rect(d).end.x):
			var c: Vector2i = Vector2i(x, y)
			if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE and d.terrain_at(c) == Terrain.GRASS:
				(yard if c.x >= d.altar_rect.end.x else green).append(c)
	_check_green(d, green)
	check_eq(yard.size(), 6, "the store yard's cells of grass (%s)" % [yard])
	_check_mown(d, green + yard)
	var chests: int = 0
	var fields: int = 0
	var first: WorldData = oak()
	first.progress = WorldProgress.new()
	first.progress.altar_tier = 1
	for c: Vector2i in yard:
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
			chests += 1 if WorldItems.place_refusal(d, Arena.spawn_feet(c + by), WorldData.PLACEABLE_CHEST, c).is_empty() else 0
			fields += 1 if Farming.till_refusal(first, Arena.spawn_feet(c + by), c).is_empty() else 0
	check(chests >= 2, "a chest goes down there (%d ways)" % chests)
	check_eq(fields, 12, "and every cell of it is tilled once the altar has its first tier")


## What the picture's tool mows (tools/thin_town.gd) is the ground where things are put down, and what it leaves there is a lawn.
func _check_mown(d: WorldData, bare: Array[Vector2i]) -> void:
	var open: Dictionary[Vector2i, bool] = ThinTown.open_cells()
	var mine: Array[Vector2i] = []
	for c: Vector2i in bare:
		mine.append(c - Village.origin_of(d))
	check(open.size() == mine.size() and open.has_all(mine), "it mows the %d cells where one may put things down (%d)" % [mine.size(), open.size()])
	var atlas: Image = Image.create_empty(32, 16, false, Image.FORMAT_RGBA8)
	atlas.fill_rect(Rect2i(0, 0, 16, 16), Color8(128, 0, 0))  # leaves
	atlas.fill_rect(Rect2i(16, 0, 16, 16), Color8(128, 64, 0))  # petals
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = load("res://view3d/town/plants.gdshader")
	look.set_shader_parameter(&"atlas", ImageTexture.create_from_image(atlas))
	var land: VillageLand = Village.layout(Village.Kind.RIVER).land
	var on: Vector2 = Vector2(mine[0]) - land.middle
	var off: Vector2 = Vector2(Village.layout(Village.Kind.RIVER).floor_cells[0]) - land.middle
	var rows: PackedFloat32Array = []
	for p: Array in [[on, 9, 0], [on, 10, 0], [on, 6, 16], [on, 8, 16], [on, 6, 16, 12], [off, 14, 0], [off, 14, 16]]:  # where, dots high, x in the atlas, dots over the ground
		var at: Vector2 = p[0]
		var high: int = p[1]
		var from: int = p[2]
		var up: int = p[3] if p.size() > 3 else 0
		rows.append_array([0.25, 0, 0, at.x, 0, high / ThinTown.DOTS, 0, land.height_at((at + land.middle + Vector2(0.5, 0.5)) * Config.TILE) + up / ThinTown.DOTS, 0, 0, 1, at.y, 1, 1, 1, 1, from, 0, 0, 0])
	var n: MultiMeshInstance3D = MultiMeshInstance3D.new()
	n.multimesh = MultiMesh.new()
	n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	n.multimesh.use_colors = true
	n.multimesh.use_custom_data = true
	n.multimesh.instance_count = 7
	n.multimesh.buffer = rows
	n.material_override = look
	check_eq(ThinTown.mow(n, open), 3, "the tall grass, the flower and one that stood on a bush go")
	var left: Array[int] = []
	for i: int in n.multimesh.instance_count:
		left.append(roundi(n.multimesh.buffer[i * ThinTown.STRIDE + 5] * ThinTown.DOTS))
	check_eq(left, [9, 6, 14, 14] as Array[int], "short grass and buds stay, and all beside the cells")
	check_eq(ThinTown.mow(n, open), 0, "mown again: nothing")
	n.free()


## The green (river.py's "green"): lawn south of the plaza that is nothing either, for the stations and their chests. A chest stands only in the village or the
## light and a station takes from the chests within Config.CRAFT_CHEST_TILES of it: while all the lawn was the village's floor the yard's six cells were all
## there was, one chest and one station at most (12-29). It lies flat at the meadow's height, off the people's ways and places, and nearer the altar's home
## than creatures come up while the altar stands there (Creatures.spawn_ok; the lawn over the stream is not, and stays shut: with the altar carried off the
## green is grass like any other). The second tier's light is on all of it, and every cell of it is tilled then.
func _check_green(d: WorldData, green: Array[Vector2i]) -> void:
	var l: Village.Layout = Village.layout(kind)
	var o: Vector2i = Village.origin_of(d)
	check_eq(green.size(), 33, "the green south of the plaza")
	check(Village.has_green(kind) and not Village.has_open_ground(kind) and not Village.has_green(Village.Kind.OAK) and not Village.has_green(Village.Kind.FRONT)
		and not Village.has_green(Village.Kind.NEAR), "the river village alone has a green, and no open ground beyond it")
	var kept: Array[Vector2i] = []
	for place: Vector2i in l.places.values():
		kept.append(o + place)
	var off: PackedStringArray = []
	var far: int = 0
	var dark: int = 0
	var fields: int = 0
	var second: WorldData = oak()
	second.progress = WorldProgress.new()
	second.progress.altar_tier = 2
	var quiet: float = float((Config.SAFE_RADIUS_TILES + Config.CREATURE_SPAWN_LIGHT_CLEARANCE_TILES) * Config.TILE)
	for c: Vector2i in green:
		var by: bool = false
		for k: Vector2i in kept:
			by = by or maxi(absi(k.x - c.x), absi(k.y - c.y)) <= 1
		if l.ways.has(c - o) or by or absf(l.land.height_at(_mid(c - o))) > 0.001 or Village.plot_at(d, c) != null or c.y < d.altar_rect.end.y or c.x >= d.altar_rect.end.x:
			off.append(str(c - o))
		far += 1 if Arena.spawn_feet(c).distance_to(d.altar_center_px()) >= quiet else 0
		dark += 1 if not Farming.in_light(second, c) else 0
		for from: Vector2i in DungeonGen.STEPS:
			if Farming.till_refusal(second, Arena.spawn_feet(c + from), c).is_empty():
				fields += 1
				break
	check(off.is_empty(), "each cell of it is flat low lawn south of the altar, off the ways, the places and the plots (%s)" % [off])
	check_eq([far, dark, fields], [0, 0, green.size()], "with the altar at home no creature comes up on it; the second tier's light is on all of it, and all of it is tilled then")
	# All five stations and two chests at once, put down by the game's own rules by one who stands beside, each on the first cell that leaves every piece a
	# cell to stand against (no puzzle: packed tight it holds a little more): each can be walked up to from the start, and every station has a chest it
	# takes from.
	var w: WorldData = oak()
	var down: Dictionary[Rect2i, StringName] = {}
	for id: StringName in [&"workbench", &"storage_chest", &"anvil", &"relic_bench", &"storage_chest", &"alchemy_table", &"magic_circle"] as Array[StringName]:
		for c: Vector2i in green:
			var rect: Rect2i = _put(w, id, c)
			if not rect.has_area():
				continue
			down[rect] = id
			if id == &"storage_chest":
				w.chest_at(rect.position)  # opened once: Crafting.chests_about looks at those only
			if down.keys().all(func(r: Rect2i) -> bool: return not _beside(w, r).is_empty()):
				break
			down.erase(rect)
			w.chests.erase(rect.position)
			for y: int in range(rect.position.y, rect.end.y):
				for x: int in range(rect.position.x, rect.end.x):
					w.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_NONE)
	check_eq(down.size(), 7, "the five stations and two chests all go down on it (%s)" % [down.values()])
	var reached: Dictionary[Vector2i, bool] = {}
	for p: Vector2i in _walked(w, AltarMove.slot_feet(w.altar_rect, w)[0]):
		reached[p / Config.TILE] = true
	var lone: PackedStringArray = []
	for rect: Rect2i in down:
		var walked_to: bool = _beside(w, rect).any(func(c: Vector2i) -> bool: return reached.has(c))
		var station: StringName = Crafting.station_kind(w.get_value(WorldData.Layer.PLACEABLE, rect.position))
		var fed: bool = true
		if down[rect] != &"storage_chest":
			var at: Crafting.StationAt = Crafting.StationAt.new()
			at.kind = station
			at.rect = rect
			fed = not Crafting.chests_near(w, at).is_empty()
		if not walked_to or not fed:
			lone.append("%s at %s" % [down[rect], rect.position - o])
	check(lone.is_empty(), "each of them is walked up to from the start, and every station has a chest it takes from (%s)" % [lone])
	check_eq(NamesKo.refusal(WorldItems.WHY_VILLAGE, "place", true), "마을 땅에는 놓을 수 없습니다 · 광장 남쪽 풀밭에 놓으세요", "the village's ground names it")
	check(NamesKo.refusal(WorldItems.WHY_VILLAGE, "place") == NamesKo.REFUSALS[WorldItems.WHY_VILLAGE] and NamesKo.refusal(WorldItems.WHY_EMPTY, "use", true) == NamesKo.REFUSALS_FOR["use"][WorldItems.WHY_EMPTY]
		and NamesKo.refusal(WorldItems.WHY_SELF, "place", true) == NamesKo.REFUSALS[WorldItems.WHY_SELF], "and elsewhere, or for another reason, the words are as they were")
	for why: String in [WorldItems.WHY_VILLAGE, Building.WHY_PAVED, Storage.WHY_HOME, Storage.WHY_PAVED] as Array[String]:
		check(NamesKo.refusal(why, "", true).contains("광장 남쪽 풀밭") and not NamesKo.refusal(why).contains("광장 남쪽 풀밭"),
			"%s: the green is named, in a village that has one only" % why)
	var bag: Inventory = Inventory.new()
	bag.add(&"workbench", 1)
	check_eq(Main.next_step(bag, true, null, [] as Array[StringName], false, false, false, false, [] as Array[StringName], {} as Dictionary[StringName, Array], true)[1],
		NamesKo.next_place_bench_green(), "the workbench in the bag: the green south of the plaza is named")
	check(NamesKo.next_place(Crafting.ANVIL, true, true).contains("광장 남쪽 풀밭") and NamesKo.next_place(Crafting.ANVIL, true).contains("마을 밖"), "and for the anvil")
	var smith: Inventory = Inventory.new()
	smith.add(Crafting.ANVIL, 1)
	var met: Array[StringName] = [Crafting.WORKBENCH]
	check_eq(Main.next_step(smith, true, WorldProgress.new(), met, false, false, false, false, [] as Array[StringName], {} as Dictionary[StringName, Array], true)[1],
		NamesKo.next_place(Crafting.ANVIL, true, true), "an anvil made and in the bag: the step says the green too (Main.next_step)")
	var late: WorldProgress = WorldProgress.new()
	late.altar_tier = Main.NEXT_STEP_LAST_TIER
	late.boss2_defeated = true
	var relic_bag: Inventory = Inventory.new()
	relic_bag.add(Config.SAINT_RELIC, 1)
	relic_bag.add(Crafting.station_icon(Crafting.RELIC), 1)
	var gone: Array[StringName] = [Crafting.RELIC]
	var said: PackedStringArray = Main.tier2_step(relic_bag, late, Config.MAP_SURFACE, Vector2i.ZERO, false, false, gone, false, true, {} as Dictionary[StringName, Array], true)
	check(said.size() == 2 and said[1] == NamesKo.next_place(Crafting.station_icon(Crafting.RELIC), true, true), "and for the relic bench of the second raise (%s)" % [said])
	var anvil_bag: Inventory = Inventory.new()
	anvil_bag.add(Config.SAINT_RELIC, 1)
	anvil_bag.add(Crafting.ANVIL, 1)
	var both: Array[StringName] = [Crafting.RELIC, Crafting.ANVIL]
	said = Main.tier2_step(anvil_bag, late, Config.MAP_SURFACE, Vector2i.ZERO, false, false, both, false, true, {} as Dictionary[StringName, Array], true)
	check(said.size() == 2 and said[1] == NamesKo.next_place(Crafting.ANVIL, true, true), "and for its anvil, taken up again (%s)" % [said])


## Item `id` put down on `c` of `w` by one who stands on a cell beside it, as a player does (WorldItems.place): where it stands now (no area: refused).
func _put(w: WorldData, id: StringName, c: Vector2i) -> Rect2i:
	for by: Vector2i in DungeonGen.STEPS:
		var feet: Vector2 = Arena.spawn_feet(c + by)
		if not Movement.can_stand(w, feet):
			continue
		var hand: Inventory = Inventory.new()
		hand.add(id, 1)
		var edits: Array[EditLog.WorldEdit] = WorldItems.place(w, feet, hand, 0, c).edits
		for e: EditLog.WorldEdit in edits:
			EditLog.apply_to_data(w, e)
		if not edits.is_empty():
			return w.footprint_at(c)
	return Rect2i()


## The cells against footprint `rect` (not its corners) where one can stand.
func _beside(w: WorldData, rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(rect.position.y - 1, rect.end.y + 1):
		for x: int in range(rect.position.x - 1, rect.end.x + 1):
			var c: Vector2i = Vector2i(x, y)
			var edge: bool = (x < rect.position.x or x >= rect.end.x) != (y < rect.position.y or y >= rect.end.y)
			if edge and Movement.can_stand(w, Arena.spawn_feet(c)):
				out.append(c)
	return out


## The feet's places (a lattice of WALK_PX) reached from `from` in and about the village.
static func _walked(d: WorldData, from: Vector2) -> Dictionary[Vector2i, bool]:
	var box: Rect2i = Village.rect(d).grow(2)
	var area: Rect2i = Rect2i(box.position * Config.TILE, box.size * Config.TILE)
	var seen: Dictionary[Vector2i, bool] = {Vector2i(from): true}
	var open: Array[Vector2i] = [Vector2i(from)]
	while not open.is_empty():
		var p: Vector2i = open.pop_back()
		for s: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = p + s * WALK_PX
			if not seen.has(n) and area.has_point(n) and Movement.can_stand(d, Vector2(n)):
				seen[n] = true
				open.append(n)
	return seen


## From every place to start on, all doors, work places, garden cells and the three roads: at every tier, and with the altar gone.
func _check_walks() -> void:
	var l: Village.Layout = Village.layout(kind)
	for tier: int in 4:
		var d: WorldData = oak()
		NewWorldsTest.put(d, Village.raise_edits(d, mini(tier, 2)))
		var o: Vector2i = Village.origin_of(d)
		var starts: Array[Vector2] = AltarMove.slot_feet(d.altar_rect, d)
		var what: String = "tier %d" % tier
		var goals: Dictionary[String, Vector2i] = l.places.duplicate()
		for e: Dictionary in l.villagers:
			var ways: Array = e["day"]
			for i: int in ways.size():
				goals["%s %d" % [e["id"], i]] = Villagers._cell(ways[i][-1])
			goals["%s evening" % e["id"]] = Villagers._cell(e["evening"][-1])
		for c: Vector2i in l.soil:
			goals["garden %s" % c] = c
		if tier == 3:
			what = "the altar gone"
			NewWorldsTest.put(d, AltarMove.pickup_edits(d))
			d.refresh_altar_rect()
			for i: int in Config.ALTAR_FOOTPRINT.x * Config.ALTAR_FOOTPRINT.y:
				var c: Vector2i = l.altar + Vector2i(i % Config.ALTAR_FOOTPRINT.x, i / Config.ALTAR_FOOTPRINT.x)
				goals["its spot %s" % c] = c
				check_eq(d.get_value(WorldData.Layer.PLACEABLE, o + c), WorldData.PLACEABLE_VILLAGE_FLOOR, "its cell %s is floor" % c)
		var seen: Dictionary[Vector2i, bool] = _walked(d, starts[0])
		var cells: Dictionary[Vector2i, bool] = {}
		for p: Vector2i in seen:
			cells[Aim.feet_cell(Vector2(p))] = true
		for s: Vector2 in starts:
			check(Movement.can_stand(d, s) and seen.has(Vector2i(s)), "%s: start %s is on the same ground" % [what, s])
		var missed: PackedStringArray = []
		for g: String in goals:
			if not cells.has(o + goals[g]):
				missed.append(g)
		check(missed.is_empty(), "%s: %d places are walked to (not %s)" % [what, goals.size(), ", ".join(missed)])
		var cut: Array[Vector2i] = []
		for c: Vector2i in l.floor_cells + l.soil:
			if not cells.has(o + c) and not Movement.is_blocked(d, o + c):
				cut.append(c)
		check(cut.is_empty(), "%s: no open cell is cut off (%s)" % [what, cut])
		for way: Array in [["west", Vector2i.LEFT], ["east", Vector2i.RIGHT], ["south", Vector2i.DOWN]]:
			var side: String = way[0]
			var out: Vector2i = way[1]
			check(cells.has(o + l.places[side] + out), "%s: the %s road leads out" % [what, side])
		var crossed: int = 0
		for c: Vector2i in l.ways:
			crossed += 0 if cells.has(o + c) and l.under.has(c) and not l.plot_at.has(c) else 1
		check_eq(crossed, 0, "%s: nobody's way crosses anything solid or a plot" % what)
		if tier == 0:
			for e: Dictionary in l.villagers:
				_check_ways_of(e, l)


## With every house up two people walk side by side (four cells in a square, none shut even in part) from the altar to all doors, the bridges' far sides,
## the dock and the three roads.
func _check_widths() -> void:
	var d: WorldData = oak()
	NewWorldsTest.put(d, Village.raise_edits(d, 2))
	var l: Village.Layout = Village.layout(kind)
	var o: Vector2i = Village.origin_of(d)
	var from: Vector2i = o + l.places["altar_front"]
	var seen: Dictionary[Vector2i, bool] = {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var c: Vector2i = open.pop_back()
		for s: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + s
			if seen.has(n) or not Village.rect(d).encloses(Rect2i(n, Vector2i(2, 2))):
				continue
			if not (Movement.is_blocked(d, n) or Movement.is_blocked(d, n + Vector2i.RIGHT) or Movement.is_blocked(d, n + Vector2i.DOWN) or Movement.is_blocked(d, n + Vector2i.ONE)):
				seen[n] = true
				open.append(n)
	var narrow: PackedStringArray = []
	for id: String in l.places:
		var reached: bool = false
		for i: int in 16:
			reached = reached or seen.has(o + l.places[id] + Vector2i(i % 4 - 2, i / 4 - 2))
		if not reached:
			narrow.append(id)
	check(seen.size() > 400 and narrow.is_empty(), "two abreast to every place (not %s)" % ", ".join(narrow))


## A villager's ways hang together: from the door to the first spot, round the spots, to the altar and home.
func _check_ways_of(e: Dictionary, l: Village.Layout) -> void:
	var day: Array = e["day"]
	var at: Vector2i = Villagers._cell(e["door"])
	for way: Array in day + [e["evening"], e["home"]]:
		var broken: int = 0
		for c: Array in way:
			broken += 1 if (Villagers._cell(c) - at).length_squared() > (0 if c == way[0] else 1) else 0
			at = Villagers._cell(c)
		check_eq(broken, 0, "%s: each way begins where the last ended and goes cell by cell" % e["id"])
	check(at == Villagers._cell(e["door"]) and str(day[-1][-1]) == str(day[0][-1]), "%s comes home" % e["id"])
	check(StringName(str(e["group"])).is_empty() or l.plot(StringName(str(e["group"]))) != null, "%s's house is a plot" % e["id"])


## The altar carried off and set down elsewhere in the village: it goes down on the floor, the merchant finds a place off the plots and ways, the way
## home stays open.
func _check_altar_away() -> void:
	var d: WorldData = oak()
	NewWorldsTest.put(d, Village.raise_edits(d, 2))
	NewWorldsTest.put(d, Merchant.settle_edits(d))
	check(Merchant.tile_of(d) != Walls.NO_CELL and Merchant.reachable(d, Merchant.tile_of(d)), "the merchant stands by the altar")
	check(not Village.covered(d, Merchant.tile_of(d)) and Village.covered(d, Merchant.preferred_tile(d)), "not behind the signpost, where he would be first")
	var home: Rect2i = d.altar_rect
	var before: PackedByteArray = d.layers[WorldData.Layer.PLACEABLE].duplicate()
	NewWorldsTest.put(d, AltarMove.pickup_edits(d))
	d.refresh_altar_rect()
	var tried: int = 0
	var bad: int = 0
	for y: int in range(1, 42):
		for x: int in range(1, 58):
			var rect: Rect2i = Rect2i(Village.origin_of(d) + Vector2i(x, y), Config.ALTAR_FOOTPRINT)
			if not AltarMove.place_refusal(d, rect).is_empty():
				continue
			tried += 1
			NewWorldsTest.put(d, AltarMove.place_edits(rect))
			d.refresh_altar_rect()
			var to: Vector2i = Merchant.target(d)
			bad += 1 if to == Walls.NO_CELL or Village.plot_at(d, to) != null or Village.layout_of(d).ways.has(to - Village.origin_of(d)) else 0
			NewWorldsTest.put(d, AltarMove.pickup_edits(d))
			d.refresh_altar_rect()
	check(tried >= 5 and bad == 0, "%d other places for the altar, the merchant badly off at %d" % [tried, bad])
	check_eq(AltarMove.place_refusal(d, home), "", "it may come home")
	NewWorldsTest.put(d, AltarMove.place_edits(home))
	d.refresh_altar_rect()
	check(d.layers[WorldData.Layer.PLACEABLE] == before, "and all is as it was")


## VillageLand against the plan: its own height of every cell; where one walks the ground goes on without a step; the water lies over its bed; a few
## numbers by hand.
func _check_heights() -> void:
	var l: Village.Layout = Village.layout(kind)
	var land: VillageLand = l.land
	if not check(land != null and Village.layout(Village.Kind.OAK).land == null, "it has its heights, the others theirs"):
		return
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HEIGHTS))
	var plan: Array = file["height"]
	var wet: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in l.water:
		for y: int in range(-1, 2):
			for x: int in range(-1, 2):
				wet[c + Vector2i(x, y)] = true
	var asked: int = 0
	var off: PackedStringArray = []
	for y: int in l.size.y:
		for x: int in l.size.x:
			var c: Vector2i = Vector2i(x, y)
			var want: float = plan[y][x]
			var got: float = land.height_at(_mid(c))
			if wet.has(c):
				if got > want + 0.006 or got < want - VillageLand.BED - 0.006:  # the plan's cells know no beds
					off.append("%s %.3f, %.3f" % [c, got, want])
				continue
			asked += 1
			if absf(got - want) > 0.006:
				off.append("%s %.3f, %.3f" % [c, got, want])
	check(asked > 2000 and off.is_empty(), "%d cells lie as high as the plan has them (%s)" % [asked, ", ".join(off.slice(0, 8))])
	var levels: Dictionary[float, String] = {0.0: "altar_front", land.up: "mill"}
	for h: float in levels:
		check(absf(land.height_at(_mid(l.places[levels[h]])) - h) < 0.001, "%s lies at %.1f" % [levels[h], h])
	for r: Vector4 in land.ramps:
		var foot: Vector2 = (Vector2((r.x + r.y) / 2.0, r.w) + land.middle + Vector2(0.5, 0.5)) * Config.TILE
		var run: float = (r.w - r.z) * Config.TILE
		for part: float in [0.0, 0.25, 0.5, 1.0]:
			check(absf(land.height_at(foot - Vector2(0.0, run * part)) - land.up * part) < 0.001, "ramp at %s: %d %% of the way up" % [foot, roundi(part * 100.0)])
	check(land.height_at(_mid(l.anchor)) == -VillageLand.BED, "the pond's bed")
	check(land.height_at(Vector2(-4000.0, 300.0)) == 0.0 and land.height_at(Vector2(4000.0, 300.0)) == 0.0, "flat far off to the sides")
	# where the feet go
	var d: WorldData = oak()
	var o: Vector2 = Vector2(Village.origin_of(d) * Config.TILE)
	var worst: float = 0.0
	var side: float = 0.0
	var at: Vector2 = Vector2.ZERO
	for p: Vector2i in _walked(d, AltarMove.slot_feet(d.altar_rect, d)[0]):
		var v: Vector2 = Vector2(p) - o
		if wet.has(Vector2i((v / Config.TILE).floor())) or not Village.rect(d).has_point(Aim.feet_cell(Vector2(p))):  # north of it the plan's hill runs on
			continue
		for s: Vector2 in [Vector2(WALK_PX, 0), Vector2(0, WALK_PX)] as Array[Vector2]:
			if Movement.can_stand(d, o + v + s):
				var step: float = absf(land.height_at(v + s) - land.height_at(v))
				if s.y == 0.0 and _over_ramp_side(land, v, v + s):
					side = maxf(side, step)
				elif step > worst:
					worst = step
					at = v
	check(worst > 0.05 and worst <= STEEPEST, "nobody walks up or down a step (the most over %d px: %.3f at %s)" % [WALK_PX, worst, at])
	check(side <= RAMP_SIDE, "but for a ramp's side (%.3f)" % side)


## Whether village px `a` and `b` lie on the two sides of a ramp's edge.
static func _over_ramp_side(land: VillageLand, a: Vector2, b: Vector2) -> bool:
	for r: Vector4 in land.ramps:
		var box: Rect2 = Rect2((Vector2(r.x, r.z) + land.middle + Vector2(0.5, 0.5)) * Config.TILE, Vector2(r.y - r.x, r.w - r.z) * Config.TILE)
		if box.has_point(a) != box.has_point(b):
			return true
	return false


static func _mid(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE


## What a step sounds like: the cobbles round the altar and the stairs up the hill are stone, the bridges and the dock wood, the lawn and the earth grass; a
## floor piece somebody lays is stone, as all below ground is.
func _check_tread() -> void:
	var d: WorldData = oak()
	var l: Village.Layout = Village.layout(kind)
	var o: Vector2i = Village.origin_of(d)
	var planks: int = 0
	for c: Vector2i in l_cells():
		if l.land.decks.any(func(deck: Rect2) -> bool: return deck.grow(-0.3).has_point(Vector2(c) - l.land.middle)):
			planks += 1
			check_eq(Village.tread(d, Arena.spawn_feet(o + c)), &"step_wood", "the planks at %s" % c)
	check(planks >= 12, "two bridges and a dock (%d cells)" % planks)
	check_eq(Village.tread(d, Arena.spawn_feet(o + l.places["altar_front"])), &"step_stone", "before the altar")
	check_eq(Village.tread(d, Arena.spawn_feet(o + STAIRS)), &"step_stone", "on the stairs")
	var lawn: Vector2i = o + l.places["west"]
	check_eq(Village.tread(d, Arena.spawn_feet(lawn)), &"step_grass", "on the way out in the west")
	d.set_value(WorldData.Layer.FLOOR_PIECE, lawn, WorldData.FLOOR_PIECE_STONE)
	check_eq(Village.tread(d, Arena.spawn_feet(lawn)), &"step_stone", "the same place with a floor piece on it")
	check_eq(Village.tread(d, Vector2(o - Vector2i(3, 0)) * Config.TILE), &"step_grass", "outside the village")
	d.map_id = Config.MAP_DUNGEON
	check_eq(Village.tread(d, Vector2(200, 200)), &"step_stone", "below ground")
	check_eq(Village.tread(null, Vector2.ZERO), &"step_grass", "nowhere yet")


## Both entrances, the ash zones with their shrines, the rare zone, the merchant, a first chest, on thirty seeds and those that were wrong once.
func _check_seeds() -> void:
	var seeds: PackedInt32Array = NewWorldsTest.WRONG_WITH.duplicate()
	for s: int in range(1, SEEDS + 1):
		if not seeds.has(s):
			seeds.append(s)
	for s: int in seeds:
		var d: WorldData = NewWorldsTest.new_world(s, kind)
		var bad: PackedStringArray = NewWorldsTest.problems(d, s)
		check(bad.is_empty() and d.rare_zone != null and Village.kind_of(d) == kind, "seed %d: %s" % [s, ", ".join(bad)])


## Worlds made with --map=new while it was on trial (tests/fixtures/saves/r112_river_<tier>.evw, written by the build of PR #288 with the village's first
## plan) open whole, in the village as it is laid out now: its cells, nobody and nothing in a wall, what lay there still there; and again from their own file.
func _check_trial_worlds() -> void:
	var dir: String = OS.get_temp_dir().path_join("evensong_test_trial_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	for tier: int in [0, 2] as Array[int]:
		var world: String = "Trial%d" % tier
		var what: String = "trial world, tier %d" % tier
		SaveWorldTest._write(SaveStore.new(dir).world_path(world), FileAccess.get_file_as_bytes("res://tests/fixtures/saves/r112_river_%d.evw" % tier))
		var want: WorldData = oak()
		NewWorldsTest.put(want, Village.raise_edits(want, tier))
		var first: String = ""
		for turn: int in 2:
			var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
			main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + dir, "--world=" + world, "--test-no-spawns", "--look=old"]))
			add_node(main)
			main.set_physics_process(false)
			await await_frames(1)
			var d: WorldData = main.world.data
			var o: Vector2i = Village.origin_of(d)
			check(main.loaded != null and Village.kind_of(d) == kind and MapCam.of(d) == MapCam.LAND, "%s opens, with its camera" % what)
			check_eq(main.worlds[Config.MAP_DUNGEON].data.size, Config.WIDE_DUNGEON_SIZE, "%s: its dungeon is a wide one" % what)
			var wrong: PackedStringArray = []
			for i: int in l_cells().size():
				var c: Vector2i = o + l_cells()[i]
				var got: int = d.get_value(WorldData.Layer.PLACEABLE, c)
				if got != want.get_value(WorldData.Layer.PLACEABLE, c) and Farming.field_at(d, c) == null and got != WorldData.PLACEABLE_MERCHANT and got != WorldData.PLACEABLE_BAG:
					wrong.append("%s %d" % [c - o, got])
			check(wrong.is_empty(), "%s: its cells are the village's of now (%d not: %s)" % [what, wrong.size(), ", ".join(wrong.slice(0, 5))])
			check_eq(standing(d), TIER_PLOTS[tier], "%s: its houses" % what)
			for f: Vector2 in AltarMove.slot_feet(d.altar_rect, d):
				check(Movement.can_stand(d, f), "%s: a place to start on at %s" % [what, f])
			check(Merchant.tile_of(d) != Walls.NO_CELL and Merchant.reachable(d, Merchant.tile_of(d)), "%s: the merchant is reached" % what)
			for h: HereticSim in main.arenas[Config.MAP_SURFACE].heretics:
				check(Movement.can_stand(d, h.pos), "%s: a heretic stands free" % what)
			var logs: int = 0
			for id: int in d.drops:
				var drop: WorldData.Drop = d.drops[id]
				logs += drop.count
				check(not Movement.is_blocked(d, drop.cell()), "%s: %s lies on open ground" % [what, drop.describe()])
			var bags: Array[Rect2i] = d.footprints(WorldData.PLACEABLE_BAG)
			check_eq(logs, 5 if tier == 2 else 0, "%s: what lay there" % what)
			check(bags.size() == (1 if tier == 2 else 0) and (bags.is_empty() or d.drops_at(bags[0].position).size() == 1), "%s: and the bag, with what is in it" % what)
			var crops: int = 0
			for y: int in l_size().y:
				for x: int in l_size().x:
					crops += 1 if Farming.field_at(d, o + Vector2i(x, y)) != null else 0
			check_eq(crops, 2 if tier == 2 else 0, "%s: its crops" % what)
			if turn == 0:
				first = d.content_hash()
			else:
				check_eq(d.content_hash(), first, "%s: from its new file the same" % what)
			main.get_parent().remove_child(main)
			main.free()
	SaveWorldTest._remove_dir(dir)


## Laid out anew, a village whose altar stands across its edge (AltarMove lets it) has it at home again, whole and once.
func _check_astride() -> void:
	var want: WorldData = oak()
	var tried: int = 0
	for at: Vector2i in [Vector2i(59, 24), Vector2i(59, 33), Vector2i(3, 43), Vector2i(34, 43), Vector2i(43, 43), Vector2i(59, 43)] as Array[Vector2i]:
		var d: WorldData = oak()
		var o: Vector2i = Village.origin_of(d)
		var home: Rect2i = d.altar_rect
		NewWorldsTest.put(d, AltarMove.pickup_edits(d))
		d.refresh_altar_rect()
		var rect: Rect2i = Rect2i(o + at, Config.ALTAR_FOOTPRINT)
		if not AltarMove.place_refusal(d, rect).is_empty():
			continue
		tried += 1
		NewWorldsTest.put(d, AltarMove.place_edits(rect))
		NewWorldsTest.put(d, [EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, o + Village.layout(kind).solid[0], WorldData.PLACEABLE_VILLAGE_FLOOR)] as Array[EditLog.WorldEdit])
		d.refresh_altar_rect()
		check(d.altar_rect == rect and Village.refit(d), "an altar at %s, and the village is laid out anew" % at)
		check(d.altar_rect == home and d.layers[WorldData.Layer.PLACEABLE] == want.layers[WorldData.Layer.PLACEABLE], "the altar of %s is at home and nowhere else" % at)
	check(tried >= 3, "%d places across the edge" % tried)


func l_size() -> Vector2i:
	return Village.layout(kind).size


func l_cells() -> Array[Vector2i]:
	var l: Village.Layout = Village.layout(kind)
	return l.solid + l.water + l.floor_cells


## Takes all of `id` out of `inv` again: what a check put there for its own words.
static func _take(inv: Inventory, id: StringName) -> void:
	for slot: int in inv.size():
		var stack: ItemStack = inv.stack_at(slot)
		if stack != null and stack.id == id:
			inv.remove(slot, stack.count)


## The option is a new world's: the game started with it opens a saved oak world as it was, and gives a world it makes the river.
func _check_kept_kind() -> void:
	var dir: String = OS.get_temp_dir().path_join("evensong_test_river_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: NewWorldsTest.new_world(SEED, Village.Kind.OAK), Config.MAP_DUNGEON: DungeonGen.generate(SEED)}
	var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.on_maps(maps, SEED)
	var bytes: PackedByteArray = WorldSave.capture(rig.live())
	SaveWorldTest._write(SaveStore.new(dir).world_path("Kept"), bytes)
	var cells: PackedByteArray = WorldSave.read(bytes).maps[Config.MAP_SURFACE].layers[WorldData.Layer.PLACEABLE]
	Village.new_kind = kind
	var made: Dictionary[int, String] = {}
	for world: String in ["Kept", "Made", "Made"]:  # the second time without the option: from its file
		var from_file: bool = world == "Made" and not made.is_empty()
		if from_file:
			Village.new_kind = Village.Kind.OAK
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + dir, "--world=" + world, "--test-no-spawns", "--look=old"] + ([] if from_file else ["--map=new"])))
		add_node(main)
		main.set_physics_process(false)
		await await_frames(1)
		var d: WorldData = main.world.data
		var set_of: DungeonSet = DungeonSet.OLD if world == "Kept" else DungeonSet.WIDE  # R112
		check(not main.worlds.has(Config.MAP_DUNGEON3), "%s: the third dungeon is in no world without its flag" % world)
		for map: int in set_of.sizes:
			if map != Config.MAP_DUNGEON3:
				check_eq(main.worlds[map].data.size, set_of.sizes[map], "%s: dungeon %d's size" % [world, map])
		if world == "Kept":
			check(main.loaded != null and Village.kind_of(d) == Village.Kind.OAK and MapCam.of(d) == MapCam.OLD and MapCam.of(main.worlds[Config.MAP_DUNGEON].data) == MapCam.OLD, "--map=new on a saved world: its own village")
			check(d.layers[WorldData.Layer.PLACEABLE] == cells, "cell for cell")
		elif from_file:
			check(main.loaded != null and MapCam.of(d) == MapCam.LAND, "the new one again, from its file")
			for map: int in made:
				var w: WorldData = main.worlds[map].data
				check(w.content_hash() == made[map] and MapCam.of(w) == MapCam.CAVE, "dungeon %d as it was made, with its camera" % map)
				var by_seed: BossRoom.Layout = BossRoom.for_seed(w.world_seed, w.size) if map == Config.MAP_DUNGEON else BossRoom.for_saint(w.world_seed, w.size)
				check_eq(main.arenas[map].boss.room.describe(), by_seed.describe(), "and its boss's room")
		else:
			for map: int in DungeonSet.WIDE.sizes:
				if map != Config.MAP_DUNGEON3:
					made[map] = main.worlds[map].data.content_hash()
			check(main.loaded == null and Village.kind_of(d) == kind, "and a new one beside it gets the river's")
		main.get_parent().remove_child(main)
		main.free()
	Village.new_kind = Village.Kind.NONE
	SaveWorldTest._remove_dir(dir)


## R112: saved down there and opened again without --map=new: he is below, in the dungeon as he left it, with its camera.
func _check_kept_below() -> void:
	var dir: String = OS.get_temp_dir().path_join("evensong_test_below_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var flags: PackedStringArray = ["--save-dir=" + dir, "--world=w", "--character=me", "--test-no-spawns", "--look=old", "--class=miner"]
	Village.new_kind = kind
	var hole: Vector2i = Vector2i(77, 57)  # past the old dungeon's edge
	var left: String = ""
	for turn: int in 2:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(flags)
		add_node(main)
		await await_frames(2)
		var d: WorldData = main.worlds[Config.MAP_DUNGEON].data
		if turn == 0:
			check(main.travel(Config.MAP_DUNGEON), "setup: he goes down")
			check(Walls.is_wall(d, hole), "setup: rock at %s" % hole)
			EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.WALL, hole, 0))
			left = d.content_hash()
			Village.new_kind = Village.Kind.OAK
			flags.remove_at(flags.size() - 1)  # a saved one has his class
		else:
			var view: View3D = View3D.new(main)
			main.add_child(view)
			await await_frames(2)
			check(main.loaded != null and main.current_map == Config.MAP_DUNGEON and d.content_hash() == left, "he is below again, in the dungeon as he left it")
			var seen: Vector2 = main.camera.get_viewport_rect().size
			check(MapCam.now == MapCam.CAVE and main.camera.zoom.is_equal_approx(seen / MapCam.CAVE.view_of(seen)), "with its camera (%s)" % main.camera.zoom)
		main.get_parent().remove_child(main)
		main.free()
	Village.new_kind = Village.Kind.NONE
	SaveWorldTest._remove_dir(dir)


## R112: the wide dungeons under it, saved and read again or sent to a guest: tile for tile, and by their size alone the boss has the room it had.
func _check_below() -> void:
	var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: NewWorldsTest.new_world(SEED, kind)}
	for map: int in DungeonSet.WIDE.sizes:
		var built: Array = DungeonGen.build(SEED, DungeonSet.WIDE.sizes[map], map)
		maps[map] = built[0]
	var two: WorldData = maps[Config.MAP_DUNGEON2]
	maps.erase(Config.MAP_DUNGEON2)
	var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.on_maps(maps, SEED)
	var room: String = rig.arenas[Config.MAP_DUNGEON].boss.room.describe()
	check_eq(room, BossRoom.for_seed(SEED, Config.WIDE_DUNGEON_SIZE).describe(), "the leader's room is the wide dungeon's (%s)" % room)
	var s: WorldSave.Saved = WorldSave.read(WorldSave.capture(rig.live()))
	if check(s.ok(), "saved and read: %s" % s.error):
		var again: SaveWorldTest.Rig = SaveWorldTest.Rig.loaded(s)
		check_eq(again.maps[Config.MAP_DUNGEON].content_hash(), maps[Config.MAP_DUNGEON].content_hash(), "the dungeon as it was")
		check_eq(again.arenas[Config.MAP_DUNGEON].boss.room.describe(), room, "and the leader's room")
		check(again.arenas[Config.MAP_DUNGEON].spawn_cells == rig.arenas[Config.MAP_DUNGEON].spawn_cells, "and where heretics come")
	for d: WorldData in [maps[Config.MAP_DUNGEON], two] as Array[WorldData]:
		var sent: WorldSnapshot.Packed = WorldSnapshot.encode(d)
		var got: WorldData = WorldSnapshot.unpack(sent.bytes, sent.raw_size)
		check(got != null and got.content_hash() == d.content_hash() and MapCam.of(got) == MapCam.CAVE, "map %d sent to a guest: the same, with its camera" % d.map_id)
	var a: Arena = Arena.new()
	a.setup(two, SEED)
	a.boss = BossFight.new()
	a.boss.setup_for(a, Config.MAP_DUNGEON2, SEED)
	check_eq(a.boss.room.room, DungeonGen.boss2_room(SEED, two.size), "the saint's room is the one kept for it")


## The option is the host's alone: a guest whose game was started without it gets the host's village, cell for cell.
func _check_plain_guest() -> void:
	Village.new_kind = kind
	var helper: NetCombatTest = NetCombatTest.new()
	helper.tree = tree
	var r: NetCombatTest.Rig = helper._rig("paladin")
	Village.new_kind = Village.Kind.OAK
	var c: NetCombatTest.Client = helper._join(r, 101, "archer")
	check(c.s.active and Village.kind_of(c.surface.data) == kind, "a guest without --map=new gets the host's village")
	for layer: int in [WorldData.Layer.PLACEABLE, WorldData.Layer.FLOOR]:
		check(c.surface.data.layers[layer] == r.surface.data.layers[layer], "layer %d as the host has it" % layer)
	var far: Vector2i = Config.WIDE_DUNGEON_SIZE - Vector2i.ONE  # R112: a bag fallen past where an old dungeon ends
	c.s.client.on_stash(NetProtocol.encode_stash(Config.MAP_DUNGEON, far))
	check_eq(c.s.bad_messages, 0, "he is told of a bag at %s" % far)
	helper._free_rig(r)
	helper.cleanup()
	Village.new_kind = Village.Kind.NONE


## The bell tower at each stage: in the village's own pictures where the build has them, and else in the plain solids', bell and all.
func _check_tower(main: Main, view: View3D) -> void:
	var own: bool = view.town != null and view.town.tower != null
	for stage: int in range(1, Belfry.STAGES + 2):
		main.world_progress().tales[Belfry.KEY] = stage * Belfry.SIXTEEN
		main.raise_village()
		main.world.village.show_belfry(main.world_progress())
		main.world.village.settle()
		await await_frames(2)
		var keys: Array[StringName] = []
		for e: SolidStage.Seen in view.solids.shown:
			if e.spec != null and (Solids3D.TOWERS.has(e.spec.key) or e.spec.key == Solids3D.BELL):
				keys.append(e.spec.key)
				check(view.solids.shown[e].visible != own, "stage %d: %s is seen, or its own picture is" % [stage, e.spec.key])
		var due: Array[StringName] = [Solids3D.TOWERS[stage - 1]]
		if stage > Belfry.STAGES:
			due.append(Solids3D.BELL)
		check_eq(keys, due, "stage %d of the bell tower stands there" % stage)
		check(not own or view.town.tower.at == stage - 1, "stage %d: its own picture" % stage)
	main.world_progress().tales.erase(Belfry.KEY)


## Plain ground for now, in the 2D scene and in the 3D view, its plots rising while it shows; and the map's own depth.
func _check_shows() -> void:
	Village.new_kind = kind
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--look=old"]))
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	check(View3D.live == view and MapCam.now == MapCam.LAND and Ground3D.A == 1.0 and Village.kind_of(main.world.data) == kind, "it is drawn, a tile as deep as it is wide")
	check((main.world.village_floor.get_child_count() == 0) != Town3D.is_drawn(kind) and view.ice == null and main.world.village._seen.is_empty(), "with no pictures of another village's")
	check(main.world.altar.seen != null, "but the altar's")
	# What Main says there names the green (Village.has_green): a refusal, the first hour's step and the second raise's.
	main.say_refused(WorldItems.WHY_VILLAGE, "place", false)
	check_eq(main.hud.refused_now(), NamesKo.refusal(WorldItems.WHY_VILLAGE, "place", true), "a refusal on its ground names the green (Main.say_refused)")
	main.player.inventory.add(Crafting.WORKBENCH, 1)
	main._update_next_step()
	check(main.hud.next_step.size() == 2 and main.hud.next_step[1] == NamesKo.next_place_bench_green(), "a workbench in his bag: the next step names it (%s)" % [main.hud.next_step])
	_take(main.player.inventory, Crafting.WORKBENCH)
	var relic_bench: StringName = Crafting.station_icon(Crafting.RELIC)
	main.world_progress().altar_tier = Main.NEXT_STEP_LAST_TIER  # past the first hour: the second raise's steps (Main.tier2_step)
	main.player.inventory.add(Config.SAINT_RELIC, 1)
	main.player.inventory.add(relic_bench, 1)
	main._update_next_step()
	check(main.hud.next_step.size() == 2 and main.hud.next_step[1] == NamesKo.next_place(relic_bench, true, true), "past the first hour, the relic bench in his bag: the green again (%s)" % [main.hud.next_step])
	_take(main.player.inventory, Config.SAINT_RELIC)
	_take(main.player.inventory, relic_bench)
	main.world_progress().altar_tier = 2
	main.world.altar_tier_changed()
	main.raise_village()
	await await_frames(3)
	check_eq(standing(main.world.data), TIER_PLOTS[2], "its plots rise")
	if Belfry.AT.has(kind):
		await _check_tower(main, view)
	var water: Vector2i = Village.origin_of(main.world.data) + Village.layout(kind).anchor
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, water, WorldData.PLACEABLE_ICE))
	await await_frames(2)
	check_eq(Village.kind_of(main.world.data), kind, "its water frozen: still itself")
	main.queue_free()
	await await_frames(2)
	Village.new_kind = Village.Kind.NONE
