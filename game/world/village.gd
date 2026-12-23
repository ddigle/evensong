class_name Village
extends RefCounted
## 2-2c (game-concept §14, ● R68; gameplay-design §3.1): the start village. A world made with the new picture set (ArtStyle.fable at
## generation, SurfaceGen.generate) gets the front-village scene stamped at its start: the altar on the plaza in front of the chapel, at
## the place the altar of a world without the village takes (the map's middle), and the village's cells around it in the PLACEABLE
## layer (WorldData.PLACEABLE_VILLAGE, _WATER, _FLOOR). Saves and the world a joiner receives carry those cells as they are, so the
## village needs no other flag: `present` reads its anchor cell (a pond cell) back.
##
## The layout (res://art/village/layout.json, assets/concept/04-env/start-village/src/build.py) is in village cells, cell (0, 0) at
## `origin`: size, the altar's top-left cell, the anchor, the solid / water / floor cells, the spawn slots while the altar stands on
## its spot, and what VillageView draws (ground tiles, pieces with their feet, decor stamps, shade, villagers) in village px.

const LAYOUT_PATH: String = "res://art/village/layout.json"


class Layout:
	var size: Vector2i = Vector2i.ZERO
	var altar: Vector2i = Vector2i.ZERO
	var anchor: Vector2i = Vector2i.ZERO
	## Feet offsets from the altar's centre (px) for Config.SPAWN_SLOTS' nine places while the altar stands on its village spot.
	var slots: Array[Vector2i] = []
	var solid: Array[Vector2i] = []
	var water: Array[Vector2i] = []
	var floor_cells: Array[Vector2i] = []
	## The start soil: the garden in front of the well (the person's choice: the altar's light holds no other open ground).
	var soil: Array[Vector2i] = []
	## The open cells where a standing figure is a quarter or more behind a piece drawn in front of it (under the oak, behind the chapel and
	## the houses; up to 3 cells outside the village too).
	var covered: Dictionary[Vector2i, bool] = {}
	## The cells that go back to VILLAGE_FLOOR when what stood on them leaves (the floor and the altar's spot).
	var under: Dictionary[Vector2i, bool] = {}
	## Raw entries for VillageView (see build.py).
	var cells: Array = []
	var sprites: Array = []
	var decor: Array = []
	var villagers: Array = []
	var shade: Array = []


static var _layout: Layout = null


static func layout() -> Layout:
	if _layout != null:
		return _layout
	var l: Layout = Layout.new()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	if not parsed is Dictionary:
		push_error("Village: %s missing" % LAYOUT_PATH)
		_layout = l
		return l
	var d: Dictionary = parsed
	l.size = _vec(d["size"])
	l.altar = _vec(d["altar"])
	l.anchor = _vec(d["anchor"])
	l.slots = _vecs(d["slots"])
	l.solid = _vecs(d["solid"])
	l.water = _vecs(d["water"])
	l.floor_cells = _vecs(d["floor"])
	l.soil = _vecs(d["soil"])
	for c: Vector2i in _vecs(d.get("covered", [])):
		l.covered[c] = true
	for c: Vector2i in l.floor_cells:
		l.under[c] = true
	for y: int in Config.ALTAR_FOOTPRINT.y:
		for x: int in Config.ALTAR_FOOTPRINT.x:
			l.under[l.altar + Vector2i(x, y)] = true
	l.cells = d["cells"]
	l.sprites = d["sprites"]
	l.decor = d["decor"]
	l.villagers = d["villagers"]
	l.shade = d["shade"]
	_layout = l
	return l


## The village's cell (0, 0) on a map of `size`: its altar spot lands where SurfaceGen puts the altar of a world without it.
static func origin_for(size: Vector2i) -> Vector2i:
	return (size - Config.ALTAR_FOOTPRINT) / 2 - layout().altar


## The village fits on a map of `size` (a cell of grass all round).
static func fits(size: Vector2i) -> bool:
	var o: Vector2i = origin_for(size)
	return layout().size != Vector2i.ZERO and o.x >= 1 and o.y >= 1 and o.x + layout().size.x <= size.x - 1 \
		and o.y + layout().size.y <= size.y - 1


## Whether `data` holds the village (the surface of a world made with it).
static func present(data: WorldData) -> bool:
	if data == null or data.map_id != Config.MAP_SURFACE or not fits(data.size):
		return false
	return data.get_value(WorldData.Layer.PLACEABLE, origin_for(data.size) + layout().anchor) in [WorldData.PLACEABLE_VILLAGE_WATER,
		WorldData.PLACEABLE_ICE]  # R89: frozen a while


## R82 (start-2): the village's south gate, the middle of the floor cells on its bottom row (where the path leaves it), in map cells;
## (-1, -1) without the village.
static func south_gate(data: WorldData) -> Vector2i:
	if not present(data):
		return Vector2i(-1, -1)
	var l: Layout = layout()
	var lo: int = l.size.x
	var hi: int = -1
	for c: Vector2i in l.floor_cells:
		if c.y == l.size.y - 1:
			lo = mini(lo, c.x)
			hi = maxi(hi, c.x)
	if hi < 0:
		return Vector2i(-1, -1)
	return origin_for(data.size) + Vector2i((lo + hi) / 2, l.size.y - 1)


## R82 (p2-base-3): cell `c` is one of the garden's start soil cells in front of the well (Layout.soil; false without the village).
static func start_soil(data: WorldData, c: Vector2i) -> bool:
	return present(data) and layout().soil.has(c - origin_for(data.size))


## The village's cells (empty without it).
static func rect(data: WorldData) -> Rect2i:
	return Rect2i(origin_for(data.size), layout().size) if present(data) else Rect2i()


## Cell `c` lies in the village or within `margin` cells of it (false without one).
static func near(data: WorldData, c: Vector2i, margin: int = 0) -> bool:
	return present(data) and Rect2i(origin_for(data.size), layout().size).grow(margin).has_point(c)


## Whether someone standing on cell `c` is hidden behind a piece of the village (Layout.covered; false without one).
static func covered(data: WorldData, c: Vector2i) -> bool:
	return present(data) and layout().covered.has(c - origin_for(data.size))


## The altar's footprint on its village spot.
static func altar_rect_for(size: Vector2i) -> Rect2i:
	return Rect2i(origin_for(size) + layout().altar, Config.ALTAR_FOOTPRINT)


## SurfaceGen: the altar on the plaza, the village's cells and the garden's start soil (in place of SurfaceGen step 2; no random
## numbers).
static func stamp(data: WorldData) -> void:
	var l: Layout = layout()
	var o: Vector2i = origin_for(data.size)
	data.altar_rect = altar_rect_for(data.size)
	for y: int in range(data.altar_rect.position.y, data.altar_rect.end.y):
		for x: int in range(data.altar_rect.position.x, data.altar_rect.end.x):
			data.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_ALTAR)
	for c: Vector2i in l.solid:
		data.set_value(WorldData.Layer.PLACEABLE, o + c, WorldData.PLACEABLE_VILLAGE)
	for c: Vector2i in l.water:
		data.set_value(WorldData.Layer.PLACEABLE, o + c, WorldData.PLACEABLE_VILLAGE_WATER)
	for c: Vector2i in l.floor_cells:
		data.set_value(WorldData.Layer.PLACEABLE, o + c, WorldData.PLACEABLE_VILLAGE_FLOOR)
	for c: Vector2i in l.soil:
		data.set_terrain(o + c, Terrain.SOIL)


## What cell `c` holds once the altar, a death bag or the merchant leaves it: the village floor where the village's paths, cobble and
## the altar's spot are, else nothing.
static func under(data: WorldData, c: Vector2i) -> int:
	if present(data) and layout().under.has(c - origin_for(data.size)):
		return WorldData.PLACEABLE_VILLAGE_FLOOR
	return WorldData.PLACEABLE_NONE


## The altar, a death bag and the merchant may stand on an empty cell or the village floor (they write `under` back when they leave).
## Tilling, building and putting things down still need an empty cell.
static func open_for(placeable: int) -> bool:
	return placeable == WorldData.PLACEABLE_NONE or placeable == WorldData.PLACEABLE_VILLAGE_FLOOR


## The spawn slots' feet offsets (px from the altar's centre) for an altar on `altar_rect`: the layout's on the village spot (the
## plaza is narrow), Config.SPAWN_SLOTS anywhere else.
static func slot_offsets(data: WorldData, altar_rect: Rect2i) -> Array[Vector2i]:
	if present(data) and altar_rect == altar_rect_for(data.size) and layout().slots.size() == Config.SPAWN_SLOTS.size():
		return layout().slots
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
