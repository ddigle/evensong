class_name Village
extends RefCounted
## 2-2c (game-concept §14, ● R68; gameplay-design §3.1): the start village. A new world (SurfaceGen.generate)
## gets a village stamped at its start: the altar on the plaza, at the place the altar of a world without
## the village takes (the map's middle), and the village's cells around it in the PLACEABLE layer (WorldData.PLACEABLE_VILLAGE, _WATER,
## _FLOOR). Saves and the world a joiner receives carry those cells as they are, so the village needs no other flag.
##
## R92 (●): there is FRONT (Kind), the front-village scene of the worlds made before, and OAK, the oak village. Which one a world holds is read
## back from its cells (`kind_of`): each layout's anchor is a water cell the others never have at that map place.
##
## A layout (DIRS, layout.json; assets/concept/04-env/start-village and oak-village, src/build.py) is in village cells, cell (0, 0) at
## `origin_for`: size, the altar's top-left cell, the anchor, the solid / water / floor cells, the spawn slots while the altar stands on
## its spot, and what VillageView draws (ground tiles, pieces with their feet, decor stamps, shade, lamps) in village px.
##
## R92, the oak village grows with the altar: a Plot is village floor until its tier is reached and nothing is on it, then raise_edits turns its
## cells into PLACEABLE_VILLAGE (world edits like any other: saved, and sent to a session's players). Whether it stands is read from the
## cells (`raised`), never from the tier, so the picture and what blocks cannot differ.

## R106: a third, NEAR: the oak village's houses drawn in round the square, so that they are seen from the altar. It works as OAK does (`grows`).
## The cells of a kind never change once worlds were made with it (tests/test_oak_village.gd): another layout is another kind.

## R110: a fourth, RIVER, a new world's since R130: laid out anew, on a hill and by a stream (layout.json by tools/village/river.py). It grows by the same
## plots with the same people (`grows`), but nothing of it is drawn yet, all its open ground but the store yard by the market is village floor and its
## trees are cells that block. People live in it now, so its cells stay as they are too. Those of a world made while it was on trial become these when it is
## read (refit).

enum Kind { NONE, FRONT, OAK, NEAR, RIVER }

const DIRS: Dictionary[int, String] = {Kind.FRONT: "res://art/village/", Kind.OAK: "res://art/oak_village/", Kind.NEAR: "res://art/near_village/",
	Kind.RIVER: "res://art/river_village/"}
## The kinds in the order `kind_of` asks for them, and --village's names for them (CliOptions; --map=new is RIVER's).
const KINDS: Array[int] = [Kind.FRONT, Kind.OAK, Kind.NEAR, Kind.RIVER]
const KIND_NAMES: Dictionary[String, int] = {"none": Kind.NONE, "front": Kind.FRONT, "oak": Kind.OAK, "near": Kind.NEAR}
## A plot that still waits (someone is on it) is tried again this often (Main and SessionHost). PROVISIONAL (not in docs).
const RAISE_RETRY_TICKS: int = 60
## A plot found waiting more than this many of those times running is told to the player (somebody passing over it is not). PROVISIONAL (not in docs).
const WAIT_NOTE_TRIES: int = 5
## IMPL: so many cells are looked at for a place for what lies on a plot (_beside).
const BESIDE_CELLS: int = 400

## The village a world made now gets (GameWorld.generate). --no-village and the test runner set Kind.NONE: tests place things on tiles of the plain
## surface and set a village where they are about one.
static var new_kind: int = Kind.RIVER if Config.river_is_usual() else Kind.OAK


## R92: one thing the oak village gains (a house with its yard, a round of lamps): its cells block once it stands, from altar tier `tier` on.
class Plot:
	var id: StringName = &""
	var tier: int = 0
	var cells: Array[Vector2i] = []


class Layout:
	var kind: int = Kind.NONE
	## Where its pictures lie (the front one's decor.png and props/; the oak one's: SolidArt).
	var art: String = ""
	var size: Vector2i = Vector2i.ZERO
	var altar: Vector2i = Vector2i.ZERO
	## How the 3D view looks at the map with this village (MapCam.of).
	var cam: MapCam = MapCam.OLD
	var anchor: Vector2i = Vector2i.ZERO
	## Where the road leaves it in the south, for a village whose lowest row is floor all along (x < 0: the middle of that row's floor, south_gate).
	var gate: Vector2i = Vector2i(-1, -1)
	## Feet offsets from the altar's centre (px) for Config.SPAWN_SLOTS' nine places while the altar stands on its village spot.
	var slots: Array[Vector2i] = []
	var solid: Array[Vector2i] = []
	var water: Array[Vector2i] = []
	var floor_cells: Array[Vector2i] = []
	## The start soil: the village's garden (the person's choice, R69: the altar's light holds no other open ground).
	var soil: Array[Vector2i] = []
	## R92: the wood round the oak village, real trees (WorldData.PLACEABLE_TREE).
	var trees: Array[Vector2i] = []
	## The open cells where a standing figure is a quarter or more behind a piece drawn in front of it (under the oak, behind the chapel and
	## the houses; up to 3 cells outside the village too).
	var covered: Dictionary[Vector2i, bool] = {}
	## The river village's: the open cells where a small animal is hidden by two fifths or more behind a house, a stall or a crown, as either camera has it
	## (hidden.json, which tools/village/hidden.gd makes of the scene). For what is only seen (VillageBeasts); the rules ask `covered`.
	var hidden: Dictionary[Vector2i, bool] = {}
	## The river village's: its cells of stone and of planks (steps.json, which tools/village/steps.py makes of the plan), for what a foot on them sounds like.
	var trodden: Dictionary[Vector2i, StringName] = {}
	## The cells that go back to VILLAGE_FLOOR when what stood on them leaves (the floor and the altar's spot).
	var under: Dictionary[Vector2i, bool] = {}
	## The cells of `solid` (false) and `water` (true).
	var solid_at: Dictionary[Vector2i, bool] = {}
	## R92: the plots in the file's order, and which one a cell is of.
	var plots: Array[Plot] = []
	var plot_at: Dictionary[Vector2i, Plot] = {}
	## Every cell the villagers walk or stand on, in any hour (they never look what is there).
	var ways: Dictionary[Vector2i, bool] = {}
	## R93: which 4x4 px sub-cells of a village cell block (bit = row * WorldData.FINE + column); a solid cell without an entry blocks whole.
	var fine: Dictionary[Vector2i, int] = {}
	## Raw entries for VillageView and the villagers (see build.py). The front village's own: cells, sprites, decor, shade.
	var villagers: Array = []
	var cells: Array = []
	var sprites: Array = []
	var decor: Array = []
	var shade: Array = []
	## R93, the oak village's: its models (SolidArt), where they stand, the small plants, the mill's sails, the chimneys, the altar's three
	## (Altar), and its lights [x, y, z, radius, plot].
	var solids: Dictionary = {}
	var pieces: Array = []
	var pictures: Array = []
	var sails: Dictionary = {}
	var smoke: Array = []
	var altars: Dictionary = {}
	var lamps: Array = []
	var glows: Array = []
	## How high its ground lies, where that is worked out and not baked with its models (null: Solids3D.heights_into, or flat).
	var land: VillageLand = null
	## R93: village cells everyone must be able to reach (the doors, the roads' ends, the dock, the well ..): the tests'.
	var places: Dictionary[String, Vector2i] = {}

	func plot(id: StringName) -> Plot:
		for p: Plot in plots:
			if p.id == id:
				return p
		return null


static var _layouts: Dictionary[int, Layout] = {}
## kind_of's two cells by map size: the index of FRONT's and OAK's anchor in the PLACEABLE layer (-1: that village does not fit).
static var _anchors: Dictionary[Vector2i, PackedInt32Array] = {}
static var _fine: Dictionary[Vector3i, Dictionary] = {}


## The layout of village `kind` (Kind.NONE: an empty one).
static func layout(kind: int) -> Layout:
	if _layouts.has(kind):
		return _layouts[kind]
	var l: Layout = Layout.new()
	_layouts[kind] = l
	if not DIRS.has(kind):
		return l
	l.kind = kind
	l.art = DIRS[kind]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(l.art + "layout.json"))
	if not parsed is Dictionary:
		push_error("Village: %slayout.json missing" % l.art)
		return l
	var d: Dictionary = parsed
	l.size = _vec(d["size"])
	l.altar = _vec(d["altar"])
	l.cam = MapCam.LAND if kind == Kind.RIVER else MapCam.OLD
	l.anchor = _vec(d["anchor"])
	l.gate = _vec(d.get("gate", [-1, -1]))
	l.slots = _vecs(d["slots"])
	l.solid = _vecs(d["solid"])
	l.water = _vecs(d["water"])
	l.floor_cells = _vecs(d["floor"])
	l.soil = _vecs(d["soil"])
	for c: Vector2i in l.solid:
		l.solid_at[c] = false
	for c: Vector2i in l.water:
		l.solid_at[c] = true
	l.trees = _vecs(d.get("trees", []))
	for c: Vector2i in _vecs(d.get("covered", [])):
		l.covered[c] = true
	if kind == Kind.RIVER:
		var by_look: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(l.art + "hidden.json"))
		for c: Vector2i in _vecs(by_look["cells"]):
			l.hidden[c] = true
		var by_foot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(l.art + "steps.json"))
		var rows: Array = by_foot["rows"]
		for y: int in rows.size():
			var row: String = rows[y]
			for x: int in row.length():
				if row[x] != ".":
					l.trodden[Vector2i(x, y)] = &"step_stone" if row[x] == "o" else &"step_wood"
	for c: Vector2i in l.floor_cells:
		l.under[c] = true
	for y: int in Config.ALTAR_FOOTPRINT.y:
		for x: int in Config.ALTAR_FOOTPRINT.x:
			l.under[l.altar + Vector2i(x, y)] = true
	var groups: Array = d.get("groups", [])
	for e: Variant in groups:
		var g: Dictionary = e
		var p: Plot = Plot.new()
		p.id = StringName(str(g["id"]))
		p.tier = num(g["tier"])
		p.cells = _vecs(g["cells"])
		l.plots.append(p)
		for c: Vector2i in p.cells:
			l.plot_at[c] = p
	if Belfry.AT.has(kind):
		var site: Plot = Plot.new()
		site.id = Belfry.PLOT
		site.tier = Config.ALTAR_TIER_MAX
		site.cells = Belfry.cells(kind)
		l.plots.append(site)
		for c: Vector2i in site.cells:
			l.plot_at[c] = site
	l.villagers = d["villagers"]
	VillagerWork.fit(kind, l.villagers)
	for e: Variant in l.villagers:
		var who: Dictionary = e
		var walks: Array = who.get("day", [])
		for way: Variant in walks + [who.get("evening", []), who.get("home", [])]:
			for c: Vector2i in _vecs(way):
				l.ways[c] = true
	l.cells = d.get("cells", [])
	l.sprites = d.get("sprites", [])
	l.decor = d.get("decor", [])
	l.shade = d.get("shade", [])
	l.solids = d.get("solids", {})
	l.pieces = d.get("pieces", [])
	l.pictures = d.get("pictures", [])
	l.sails = d.get("sails", {})
	l.smoke = d.get("smoke", [])
	l.altars = d.get("altars", {})
	l.lamps = d.get("lamps", [])
	l.glows = d.get("glows", [])
	if d.has("land"):
		var land: Dictionary = d["land"]
		l.land = VillageLand.of(land)
	var spots: Dictionary = d.get("places", {})
	for k: String in spots:
		l.places[k] = _vec(spots[k])
	var masks: Dictionary = d.get("fine", {})
	for k: String in masks:
		l.fine[Vector2i(k.get_slice(",", 0).to_int(), k.get_slice(",", 1).to_int())] = num(masks[k])
	return l


## Test only: `l` is the village of its kind from now on (null: the files' again).
static func test_layout(l: Layout) -> void:
	if l == null:
		_layouts.clear()
	else:
		_layouts[l.kind] = l
	_anchors.clear()
	_fine.clear()


## The village's cell (0, 0) on a map of `size`: its altar spot lands where SurfaceGen puts the altar of a world without it.
static func origin_for(size: Vector2i, kind: int) -> Vector2i:
	return (size - Config.ALTAR_FOOTPRINT) / 2 - layout(kind).altar


## Village `kind` fits on a map of `size` (a cell of grass all round).
static func fits(size: Vector2i, kind: int) -> bool:
	var l: Layout = layout(kind)
	var o: Vector2i = origin_for(size, kind)
	return l.size != Vector2i.ZERO and o.x >= 1 and o.y >= 1 and o.x + l.size.x <= size.x - 1 and o.y + l.size.y <= size.y - 1


## Which village `data` holds (Kind.NONE: none, or another map). Asked in hot loops: a few bytes of the PLACEABLE layer.
static func kind_of(data: WorldData) -> int:
	if data == null or data.map_id != Config.MAP_SURFACE:
		return Kind.NONE
	if not _anchors.has(data.size):
		var found: PackedInt32Array = []
		for kind: int in KINDS:
			found.append(_anchor_index(data.size, kind))
		_anchors[data.size] = found
	var at: PackedInt32Array = _anchors[data.size]
	for i: int in at.size():
		if at[i] >= 0 and _is_water(data.layers[WorldData.Layer.PLACEABLE][at[i]]):
			return KINDS[i]
	return Kind.NONE


## Whether `kind` is a village that grows with the altar, with people who live in it (R92): what the rules ask.
static func grows(kind: int) -> bool:
	return is_modelled(kind) or kind == Kind.RIVER


## Whether `kind` is drawn from the oak village's sort of solids, its floor one picture and its heights baked with them (R93): what the pictures ask.
static func is_modelled(kind: int) -> bool:
	return kind == Kind.OAK or kind == Kind.NEAR


## Whether `kind` has open grass of its own to build on, more than a yard for a chest, and trees to fell (R92): what the next step's words ask (Main).
static func has_open_ground(kind: int) -> bool:
	return kind == Kind.OAK or kind == Kind.NEAR


## Whether `kind` has a green: a piece of its own lawn left open (the river village, south of its plaza: tools/village/river.py), enough for the stations
## and their chests; it takes what open grass takes. What the next step's words and a refusal's ask (Main): the rest of its ground takes nothing.
static func has_green(kind: int) -> bool:
	return kind == Kind.RIVER


static func _anchor_index(size: Vector2i, kind: int) -> int:
	if not fits(size, kind):
		return -1
	var c: Vector2i = origin_for(size, kind) + layout(kind).anchor
	return c.y * size.x + c.x


## R93: the sub-cells of the cells that do not block whole in the village `data` holds (WorldData.fine), by cell index. Kept per map size and
## village: read it, never write it.
static func fine_cells(data: WorldData) -> Dictionary[int, int]:
	var kind: int = kind_of(data)
	var key: Vector3i = Vector3i(data.size.x, data.size.y, kind)
	if not _fine.has(key):
		var out: Dictionary[int, int] = {}
		if kind != Kind.NONE:
			var o: Vector2i = origin_for(data.size, kind)
			var masks: Dictionary[Vector2i, int] = layout(kind).fine
			for c: Vector2i in masks:
				out[(o.y + c.y) * data.size.x + o.x + c.x] = masks[c]
		out.make_read_only()  # all maps of a kind and size have this very one
		_fine[key] = out
	return _fine[key]


static func _is_water(p: int) -> bool:
	return p == WorldData.PLACEABLE_VILLAGE_WATER or p == WorldData.PLACEABLE_ICE  # R89: frozen a while


## Whether `data` holds a village (the surface of a world made with one).
static func present(data: WorldData) -> bool:
	return kind_of(data) != Kind.NONE


## The layout of the village `data` holds (an empty one without it), and its cell (0, 0) on that map.
static func layout_of(data: WorldData) -> Layout:
	return layout(kind_of(data))


static func origin_of(data: WorldData) -> Vector2i:
	return origin_for(data.size, kind_of(data))


## R82 (start-2): the village's south gate, the middle of the floor cells on its bottom row (where the path leaves it) or Layout.gate, in map
## cells; (-1, -1) without the village.
static func south_gate(data: WorldData) -> Vector2i:
	if not present(data):
		return Vector2i(-1, -1)
	var l: Layout = layout_of(data)
	if l.gate.x >= 0:
		return origin_of(data) + l.gate
	var lo: int = l.size.x
	var hi: int = -1
	for c: Vector2i in l.floor_cells:
		if c.y == l.size.y - 1:
			lo = mini(lo, c.x)
			hi = maxi(hi, c.x)
	if hi < 0:
		return Vector2i(-1, -1)
	return origin_of(data) + Vector2i((lo + hi) / 2, l.size.y - 1)


## R82 (p2-base-3): cell `c` is one of the garden's start soil cells (Layout.soil; false without the village).
static func start_soil(data: WorldData, c: Vector2i) -> bool:
	var kind: int = kind_of(data)
	return kind != Kind.NONE and layout(kind).soil.has(c - origin_for(data.size, kind))


## The village's cells (empty without it).
static func rect(data: WorldData) -> Rect2i:
	var kind: int = kind_of(data)
	return Rect2i(origin_for(data.size, kind), layout(kind).size) if kind != Kind.NONE else Rect2i()


## Cell `c` lies in the village or within `margin` cells of it (false without one).
static func near(data: WorldData, c: Vector2i, margin: int = 0) -> bool:
	var kind: int = kind_of(data)
	return kind != Kind.NONE and Rect2i(origin_for(data.size, kind), layout(kind).size).grow(margin).has_point(c)


## Whether someone standing on cell `c` is hidden behind a piece of the village (Layout.covered; false without one).
static func covered(data: WorldData, c: Vector2i) -> bool:
	var kind: int = kind_of(data)
	return kind != Kind.NONE and layout(kind).covered.has(c - origin_for(data.size, kind))


## Whether what stands on cell `c` is hidden in the picture (Layout.hidden).
static func hidden(data: WorldData, c: Vector2i) -> bool:
	var kind: int = kind_of(data)
	return kind != Kind.NONE and layout(kind).hidden.has(c - origin_for(data.size, kind))


## The sound of a step at `feet` (world px): stone below ground and on a floor piece somebody laid, the river village's own stone and planks, grass
## anywhere else.
static func tread(data: WorldData, feet: Vector2) -> StringName:
	if data == null:
		return &"step_grass"
	var c: Vector2i = Vector2i((feet / Config.TILE).floor())
	if data.map_id != Config.MAP_SURFACE or data.has_floor_piece(c):
		return &"step_stone"
	var kind: int = kind_of(data)
	return layout(kind).trodden.get(c - origin_for(data.size, kind), &"step_grass") if kind != Kind.NONE else &"step_grass"


## The altar's footprint on its village spot (every village's altar has the same place on the map).
static func altar_rect_for(size: Vector2i, kind: int) -> Rect2i:
	return Rect2i(origin_for(size, kind) + layout(kind).altar, Config.ALTAR_FOOTPRINT)


## The altar's footprint on the spot of the village `data` holds.
static func altar_home(data: WorldData) -> Rect2i:
	return altar_rect_for(data.size, kind_of(data))


## SurfaceGen: village `kind`: the altar on the plaza, the village's cells, R92 its trees, and the garden's start soil (in place of SurfaceGen
## step 2; no random numbers). Its plots are floor: they stand from their tier on (raise_edits).
static func stamp(data: WorldData, kind: int) -> void:
	var l: Layout = layout(kind)
	var o: Vector2i = origin_for(data.size, kind)
	data.altar_rect = altar_rect_for(data.size, kind)
	for y: int in range(data.altar_rect.position.y, data.altar_rect.end.y):
		for x: int in range(data.altar_rect.position.x, data.altar_rect.end.x):
			data.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_ALTAR)
	for c: Vector2i in l.solid:
		data.set_value(WorldData.Layer.PLACEABLE, o + c, WorldData.PLACEABLE_VILLAGE)
	for c: Vector2i in l.water:
		data.set_value(WorldData.Layer.PLACEABLE, o + c, WorldData.PLACEABLE_VILLAGE_WATER)
	for c: Vector2i in l.floor_cells:
		data.set_value(WorldData.Layer.PLACEABLE, o + c, WorldData.PLACEABLE_VILLAGE_FLOOR)
	for c: Vector2i in l.trees:
		data.set_value(WorldData.Layer.PLACEABLE, o + c, WorldData.PLACEABLE_TREE)
	for c: Vector2i in l.soil:
		data.set_terrain(o + c, Terrain.SOIL)
	data.layers_changed()  # R93: its fine cells


## R112: `data` holds the river village as an earlier plan had it (a world made with --map=new while it was on trial, before R130): its cells become those of now.
## A plot stands if all its cells do (raise_edits brings back what the altar's tier has); an altar set down elsewhere in the village, or across its edge, comes home; a bag
## and what lies on the ground go from a cell that is shut now to the nearest open one, the merchant looks for his place again, a crop stays where it
## grows. False: its cells are those of now, and nothing is touched.
static func refit(data: WorldData) -> bool:
	if kind_of(data) != Kind.RIVER or not _is_stale(data):
		return false
	var l: Layout = layout(Kind.RIVER)
	var o: Vector2i = origin_for(data.size, Kind.RIVER)
	var home: Rect2i = altar_home(data)
	var want: Dictionary[Vector2i, int] = {}
	for y: int in l.size.y:
		for x: int in l.size.x:
			want[o + Vector2i(x, y)] = WorldData.PLACEABLE_NONE
	for c: Vector2i in l.under:
		want[o + c] = WorldData.PLACEABLE_VILLAGE_FLOOR
	for c: Vector2i in l.solid:
		want[o + c] = WorldData.PLACEABLE_VILLAGE
	for c: Vector2i in l.water:
		want[o + c] = WorldData.PLACEABLE_VILLAGE_WATER
	for p: Plot in l.plots:
		if raised(data, p.id):
			for c: Vector2i in p.cells:
				want[o + c] = WorldData.PLACEABLE_VILLAGE
	if data.altar_rect.has_area() and rect(data).intersects(data.altar_rect):
		for i: int in data.altar_rect.get_area():
			var c: Vector2i = data.altar_rect.position + Vector2i(i % data.altar_rect.size.x, i / data.altar_rect.size.x)
			if not want.has(c):
				data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE)
		for i: int in home.size.x * home.size.y:
			want[home.position + Vector2i(i % home.size.x, i / home.size.x)] = WorldData.PLACEABLE_ALTAR
	var bags: Array[Vector2i] = []
	for c: Vector2i in want:
		var now: int = data.get_value(WorldData.Layer.PLACEABLE, c)
		var open: bool = open_for(want[c])
		var thing: bool = not open_for(now) and now != WorldData.PLACEABLE_VILLAGE and not _is_water(now)
		if now == want[c] or _is_water(now) and _is_water(want[c]) or open and (thing and now != WorldData.PLACEABLE_ALTAR
				or data.get_value(WorldData.Layer.VEGETATION, c) != 0):
			continue
		if now == WorldData.PLACEABLE_BAG:
			bags.append(c)
		data.set_value(WorldData.Layer.PLACEABLE, c, want[c])
		data.set_value(WorldData.Layer.VEGETATION, c, 0)
		data.set_terrain(c, Terrain.SOIL if l.soil.has(c - o) else Terrain.GRASS)
	data.refresh_altar_rect()
	data.layers_changed()
	var gone_to: Dictionary[Vector2i, Vector2i] = {}
	for c: Vector2i in bags:
		gone_to[c] = open_by(data, c)
		data.set_value(WorldData.Layer.PLACEABLE, gone_to[c], WorldData.PLACEABLE_BAG)
	for id: int in data.drops:
		var d: WorldData.Drop = data.drops[id]
		var c: Vector2i = d.cell()
		if not gone_to.has(c):
			gone_to[c] = open_by(data, c) if want.has(c) and not open_for(want[c]) else c
		if gone_to[c] != c:
			d.pos = gone_to[c] * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2
	return true


## Whether a cell of the river village in `data` is what its layout does not have there: nothing in play changes its walls, its water or its floor (but for the plots).
static func _is_stale(data: WorldData) -> bool:
	var l: Layout = layout(Kind.RIVER)
	var o: Vector2i = origin_for(data.size, Kind.RIVER)
	for y: int in l.size.y:
		for x: int in l.size.x:
			var v: Vector2i = Vector2i(x, y)
			var now: int = data.get_value(WorldData.Layer.PLACEABLE, o + v)
			if l.solid_at.has(v):
				if now != WorldData.PLACEABLE_VILLAGE and not l.solid_at[v] or not _is_water(now) and l.solid_at[v]:
					return true
			elif _is_water(now) or now == WorldData.PLACEABLE_VILLAGE and not l.plot_at.has(v) or now == WorldData.PLACEABLE_VILLAGE_FLOOR and not l.under.has(v):
				return true
	return false


## The open cell nearest to `c` where nothing stands and no plot will (`c` itself when there is none).
static func open_by(data: WorldData, c: Vector2i) -> Vector2i:
	for r: int in range(1, 16):
		var best: Vector2i = c
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var n: Vector2i = c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and open_for(data.get_value(WorldData.Layer.PLACEABLE, n)) and not Movement.is_blocked(data, n) \
						and plot_at(data, n) == null and (best == c or (n - c).length_squared() < (best - c).length_squared()):
					best = n
		if best != c:
			return best
	return c


# --- R92: the oak village's plots ---------------------------------------------------------------------------------------------------

## The plot map cell `c` is of (null: none).
static func plot_at(data: WorldData, c: Vector2i) -> Plot:
	var l: Layout = layout_of(data)
	return l.plot_at.get(c - origin_for(data.size, l.kind), null) if not l.plots.is_empty() else null


## Whether the front of a wall or a door may not come down over map cell `c`: a plot's (the house would stand up inside it and shut the door
## for good) or one of the villagers' ways.
static func keeps_clear(data: WorldData, c: Vector2i) -> bool:
	var kind: int = kind_of(data)
	if not grows(kind):
		return false
	var l: Layout = layout(kind)
	var v: Vector2i = c - origin_for(data.size, kind)
	return l.plot_at.has(v) or l.ways.has(v)


## Whether plot `id` of `data`'s village stands: every cell of it blocks. &"" (what is there from the start) always does.
static func raised(data: WorldData, id: StringName) -> bool:
	if id.is_empty():
		return true
	var l: Layout = layout_of(data)
	var p: Plot = l.plot(id)
	if p == null:
		return false
	var o: Vector2i = origin_for(data.size, l.kind)
	for c: Vector2i in p.cells:
		if data.get_value(WorldData.Layer.PLACEABLE, o + c) != WorldData.PLACEABLE_VILLAGE:
			return false
	return true


## Whether plot `p` of `data`'s village is to stand at altar tier `tier`: the bell tower's once the villagers have begun it (Belfry).
static func _is_due(data: WorldData, p: Plot, tier: int) -> bool:
	return p.tier <= tier and (p.id != Belfry.PLOT or Belfry.stage(WorldProgress.of(data)) > 0)


## The map cells of plot `id` of `data`'s village (none: it has no such plot).
static func tiles_of(data: WorldData, id: StringName) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var p: Plot = layout_of(data).plot(id)
	if p != null:
		for c: Vector2i in p.cells:
			out.append(origin_of(data) + c)
	return out


## Whether a plot due at altar tier `tier` does not stand yet.
static func waiting(data: WorldData, tier: int) -> bool:
	return not waiting_plots(data, tier).is_empty()


## The plots due at altar tier `tier` that do not stand yet.
static func waiting_plots(data: WorldData, tier: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for p: Plot in layout_of(data).plots:
		if _is_due(data, p, tier) and not raised(data, p.id):
			out.append(p.id)
	return out


## The edits that raise every plot due at altar tier `tier` that nothing is in the way of now, a whole plot or none of it (_clear). `bodies`: the feet of
## everyone on the surface (players, heretics, creatures); `players`: the players' alone (none may be walled in); `predicted`: those whose
## own machine walks them ahead of the host (a session's clients: Building.clear_of_others). What lies on its ground moves aside (_beside). The data is
## read, not written.
static func raise_edits(data: WorldData, tier: int, bodies: Array[Vector2] = [], players: Array[Vector2] = [],
		predicted: Array[Vector2] = []) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	var l: Layout = layout_of(data)
	if l.plots.is_empty() or not waiting(data, tier):
		return out
	var o: Vector2i = origin_for(data.size, l.kind)
	var spots: Array[Vector2] = WorldItems.reserved_feet(data)
	var going_up: Dictionary[Vector2i, bool] = {}  # with the plots raised before it in this list
	for p: Plot in l.plots:
		if not _is_due(data, p, tier) or raised(data, p.id):
			continue
		var cells: Array[Vector2i] = []
		for c: Vector2i in p.cells:
			cells.append(o + c)
		if not _clear(data, cells, going_up, bodies, players, predicted, spots):
			continue
		var moved: Array[EditLog.WorldEdit] = []
		var taken: Dictionary[Vector2i, bool] = {}
		var lie: int = 0
		for id: int in data.drop_ids():
			if not cells.has(data.drops[id].cell()):
				continue
			lie += 1
			var to: Vector2i = _beside(data, data.drops[id].cell(), taken)
			if to != Walls.NO_CELL:
				taken[to] = true
				var drop: WorldData.Drop = data.drops[id].copy()
				drop.pos = to * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2
				moved.append(EditLog.WorldEdit.drop_put(drop))
		if moved.size() < lie:
			continue
		out.append_array(moved)
		for c: Vector2i in cells:
			going_up[c] = true
			if data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_VILLAGE:
				out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_VILLAGE))
	return out


## What on the map keeps plot `id` from rising: &"bag" (somebody's death bag), &"wall" (the front of a wall or door), &"altar" (the altar, or a place by it where
## players appear), &"" (none of these: someone stands there).
static func in_the_way(data: WorldData, id: StringName) -> StringName:
	var p: Plot = layout_of(data).plot(id)
	if p == null:
		return &""
	var cells: Array[Vector2i] = []
	for c: Vector2i in p.cells:
		cells.append(origin_of(data) + c)
	for c: Vector2i in cells:
		var on: int = data.get_value(WorldData.Layer.PLACEABLE, c)
		if on == WorldData.PLACEABLE_MERCHANT:
			return &""
		if on == WorldData.PLACEABLE_BAG or on == WorldData.PLACEABLE_ALTAR:
			return &"bag" if on == WorldData.PLACEABLE_BAG else &"altar"
		if Walls.is_face(data, c):
			return &"wall"
	var spots: Array[Vector2] = WorldItems.reserved_feet(data)
	return &"altar" if not _clear(data, cells, {} as Dictionary[Vector2i, bool], [] as Array[Vector2], [] as Array[Vector2], [] as Array[Vector2], spots) else &""


## Where what lies on plot cell `c` goes as the house rises: the nearest cell of the villagers' ways one walks to from there, where no bush grows over it
## and neither a house nor what stands just south of it (the smith's anvil, a rail) hides it, each thing on its own (`taken`: those given away already);
## else the nearest ground that is no plot's. Never a corner that the houses shut in (NO_CELL: none about).
static func _beside(data: WorldData, c: Vector2i, taken: Dictionary[Vector2i, bool]) -> Vector2i:
	var ways: Dictionary[Vector2i, bool] = layout_of(data).ways
	var from_cell: Vector2i = origin_of(data)
	var other: Vector2i = Walls.NO_CELL
	var seen: Dictionary[Vector2i, bool] = {c: true}
	var next: Array[Vector2i] = [c]
	while not next.is_empty() and seen.size() < BESIDE_CELLS:
		var from: Vector2i = next.pop_front()
		for way: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP] as Array[Vector2i]:
			var to: Vector2i = from + way
			if seen.has(to) or not data.in_bounds(to) or Movement.is_blocked(data, to):
				continue
			seen[to] = true
			next.append(to)
			var open: bool = plot_at(data, to) == null \
				and [WorldData.PLACEABLE_NONE, WorldData.PLACEABLE_VILLAGE_FLOOR].has(data.get_value(WorldData.Layer.PLACEABLE, to))
			var before: Vector2i = to + Vector2i.DOWN
			var on_way: bool = ways.has(to - from_cell) and not covered(data, to) and not taken.has(to) and data.drops_at(to).is_empty() \
				and plot_at(data, before) == null and not Movement.is_blocked(data, before)
			if open and (on_way or other == Walls.NO_CELL) and _opens(data, to):
				if on_way:
					return to
				other = to
	return other


## Whether one gets away from cell `c` with every plot built on: more than a yard's worth of ground is walked to from it.
static func _opens(data: WorldData, c: Vector2i) -> bool:
	var seen: Dictionary[Vector2i, bool] = {c: true}
	var next: Array[Vector2i] = [c]
	while not next.is_empty() and seen.size() < BESIDE_CELLS:
		var from: Vector2i = next.pop_front()
		for way: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP] as Array[Vector2i]:
			var to: Vector2i = from + way
			if not seen.has(to) and data.in_bounds(to) and not Movement.is_blocked(data, to) and plot_at(data, to) == null:
				seen[to] = true
				next.append(to)
	return seen.size() >= BESIDE_CELLS


## Whether the plot of map cells `cells` may stand now: only village floor on them (no death bag, merchant or altar; no front of a wall or door
## built above it before keeps_clear, either), no feet of `bodies` nor of a
## spot where players appear (`spots`; an altar moved beside it), the clearance from `predicted`, and nobody walled in by it and
## `going_up`: no such spot, no player, not the merchant (Building.seals, Merchant.reachable).
static func _clear(data: WorldData, cells: Array[Vector2i], going_up: Dictionary[Vector2i, bool], bodies: Array[Vector2],
		players: Array[Vector2], predicted: Array[Vector2], spots: Array[Vector2]) -> bool:
	for c: Vector2i in cells:
		var p: int = data.get_value(WorldData.Layer.PLACEABLE, c)
		if (p != WorldData.PLACEABLE_VILLAGE_FLOOR and p != WorldData.PLACEABLE_VILLAGE) or Walls.is_face(data, c):
			return false
		var px: Rect2 = Rect2(Vector2(c * Config.TILE), Vector2(Config.TILE, Config.TILE))
		for list: Array[Vector2] in [bodies, players, spots] as Array[Array]:
			for feet: Vector2 in list:
				if px.intersects(Movement.feet_box(feet)):
					return false
	if not Building.clear_of_others(cells, predicted):
		return false
	var all: Array[Vector2i] = cells.duplicate()
	all.append_array(going_up.keys())
	var walkers: Array[Vector2] = spots.duplicate()
	walkers.append_array(players)
	if Building.seals(data, all, walkers):
		return false
	var him: Vector2i = Merchant.tile_of(data)
	return him == Walls.NO_CELL or Merchant.reachable(data, him, all) or not Merchant.reachable(data, him)


## What cell `c` holds once the altar, a death bag or the merchant leaves it: the village floor where the village's paths, cobble and
## the altar's spot are, else nothing.
static func under(data: WorldData, c: Vector2i) -> int:
	var kind: int = kind_of(data)
	if kind != Kind.NONE and layout(kind).under.has(c - origin_for(data.size, kind)):
		return WorldData.PLACEABLE_VILLAGE_FLOOR
	return WorldData.PLACEABLE_NONE


## The altar, a death bag and the merchant may stand on an empty cell or the village floor (they write `under` back when they leave).
## Tilling, building and putting things down still need an empty cell.
static func open_for(placeable: int) -> bool:
	return placeable == WorldData.PLACEABLE_NONE or placeable == WorldData.PLACEABLE_VILLAGE_FLOOR


## The spawn slots' feet offsets (px from the altar's centre) for an altar on `altar_rect`: the layout's on the village spot (the
## plaza is narrow), Config.SPAWN_SLOTS anywhere else.
static func slot_offsets(data: WorldData, altar_rect: Rect2i) -> Array[Vector2i]:
	var kind: int = kind_of(data)
	if kind != Kind.NONE and altar_rect == altar_rect_for(data.size, kind) and layout(kind).slots.size() == Config.SPAWN_SLOTS.size():
		return layout(kind).slots
	return Config.SPAWN_SLOTS


static func _vec(v: Variant) -> Vector2i:
	var a: Array = v
	return Vector2i(num(a[0]), num(a[1]))


static func _vecs(v: Variant) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var a: Array = v
	for e: Variant in a:
		out.append(_vec(e))
	return out


## A JSON number as an int.
static func num(v: Variant) -> int:
	if v is float or v is int:
		var f: float = v
		return roundi(f)
	return 0


## A JSON number.
static func real(v: Variant) -> float:
	if v is float or v is int:
		var f: float = v
		return f
	return 0.0
