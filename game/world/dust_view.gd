class_name DustView
extends Node2D
## R89: the ground the dusts changed (items/dust.gd) and what the earth dust shows, on every machine from the world's data. Ice: a pale plate over
## the stream's own wet pixels (VillageView.open_water_at, so the banks and the bridge stay), its floes by ice_flat.gdshader; burnt ground: the ash smears
## purification leaves (PurifyView.ash_texture), its fire the spread's embers (PurifyView.creep) as it burns. Ore sensed: a small star on each
## tile, over everything and in the dark, its ore's colour. No new picture files.

## What it has plates for (frozen lava is the lava's own picture: LavaView, Lava3D).
const PLATED: Array[int] = [WorldData.PLACEABLE_ICE, WorldData.PLACEABLE_BURNT]
const STAR_LIGHT: Color = Color8(0xe4, 0xee, 0xe8)
## How far (px) a frozen tile's plate reaches over the wet pixels of the bank beside it.
const BANK_PX: int = 6
const ORE_COLORS: Array[Color] = [Color.TRANSPARENT, Color8(0xe0, 0x86, 0x3a), Color8(0xd8, 0xbf, 0x96), Color8(0xe4, 0xee, 0xf4), Color8(0xe4, 0xee, 0xf4)]
## An elite's (mark, ShotMarks). PROVISIONAL (by eye).
const MARK: Color = Color8(0xff, 0x7a, 0x94)
const STAR: PackedStringArray = ["..o..", "..o..", "oooOo", "..o..", "..o.."]

var data: WorldData
var village: VillageView
var purify: PurifyView
var plates: Dictionary[Vector2i, Sprite2D] = {}
## Goes up when a plate comes or goes (Ice3D).
var revision: int = 0
var stars: Node2D
var sensed: Array[Vector2i] = []
var sense_left: int = 0
## Of a room in the rock (BuriedRoom.sensed): what lies there.
var buried: Dictionary[Vector2i, StringName] = {}
## Where an elite he is told of is under the ground (Talents.sunk).
var marked: Array[Vector2i] = []
static var _ice: Dictionary[Vector2i, Texture2D] = {}
static var _ice_size: Vector3i = Vector3i.ZERO  # the map's size and which village it holds


func _init() -> void:
	name = &"Dust"
	stars = Node2D.new()
	stars.name = &"Ore"
	stars.z_index = 60
	stars.material = FixtureView.unshaded_material()
	stars.draw.connect(_draw_stars)
	add_child(stars)


func setup(p_data: WorldData, p_village: VillageView, p_purify: PurifyView) -> void:
	data = p_data
	village = p_village
	purify = p_purify
	sensed.clear()
	buried.clear()
	marked.clear()
	sense_left = 0
	stars.queue_redraw()
	for c: Vector2i in plates.keys():
		_take(c)
	var on: Vector3i = Vector3i(data.size.x, data.size.y, Village.kind_of(data))
	if _ice_size != on:
		_ice.clear()  # the village lies elsewhere, or it is the other one (R92)
		_ice_size = on
	var grid: PackedByteArray = data.layers[WorldData.Layer.PLACEABLE]
	if grid.has(WorldData.PLACEABLE_ICE) or grid.has(WorldData.PLACEABLE_BURNT):
		for i: int in grid.size():
			update_cell(Vector2i(i % data.size.x, i / data.size.x), grid[i])


## Tile `c` holds what it holds now; `was`: its value before the edit.
func update_cell(c: Vector2i, was: int) -> void:
	var p: int = data.get_value(WorldData.Layer.PLACEABLE, c)
	if plates.has(c) and not PLATED.has(p):
		_take(c)
	if plates.has(c) or not PLATED.has(p):
		return
	var s: Sprite2D = Sprite2D.new()
	s.name = StringName("Dust_%d_%d" % [c.x, c.y])
	s.centered = false
	s.light_mask = Config.LIGHT_LAYER_WORLD
	if p == WorldData.PLACEABLE_ICE:
		s.texture = _ice_texture(c)
		s.position = Vector2(c * Config.TILE - Vector2i(BANK_PX, BANK_PX))
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = preload("res://world/ice_flat.gdshader")
		m.set_shader_parameter(&"corner", s.position)
		s.material = m
	else:
		var k: int = PurifyView.ash_index(c)
		s.texture = PurifyView.ash_texture(k)
		s.position = Vector2(c * Config.TILE + PurifyView.ash_offset(k))
		if was == WorldData.PLACEABLE_TREE and purify != null:
			purify.creep([c] as Array[Vector2i])
	add_child(s)
	plates[c] = s
	revision += 1
	_break_off(c)


## The ice of `c` and of the tiles beside it ends where the water goes on.
func _break_off(c: Vector2i) -> void:
	for at: Vector2i in [c, c + Vector2i.UP, c + Vector2i.RIGHT, c + Vector2i.DOWN, c + Vector2i.LEFT] as Array[Vector2i]:
		if is_ice(at):
			(plates[at].material as ShaderMaterial).set_shader_parameter(&"open", open_sides(at))


## Beyond which sides of tile `c` there is open water: 1 each, north, east, south, west.
func open_sides(c: Vector2i) -> Vector4:
	var open: Array[float] = []
	for n: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT] as Array[Vector2i]:
		open.append(1.0 if data.get_value(WorldData.Layer.PLACEABLE, c + n) == WorldData.PLACEABLE_VILLAGE_WATER else 0.0)
	return Vector4(open[0], open[1], open[2], open[3])


## Whether tile `c` shows ice (burnt ground is a plate too).
func is_ice(c: Vector2i) -> bool:
	return plates.has(c) and data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_ICE


func _take(c: Vector2i) -> void:
	var s: Sprite2D = plates[c]
	plates.erase(c)
	revision += 1
	remove_child(s)
	s.free()
	_break_off(c)


func _ice_texture(c: Vector2i) -> Texture2D:
	if not _ice.has(c):
		_ice[c] = ImageTexture.create_from_image(ice_image(data, c, village.open_water_at if village != null else Callable(), Village.origin_of(data)))
	return _ice[c]


## The plate of tile `c` with BANK_PX round it: the wet pixels (`wet`, by village px; none given: the tile alone) of the tile, and of the banks
## beside it (a neighbour that is stream has its own plate). Red: the frost along the bank.
static func ice_image(d: WorldData, c: Vector2i, wet: Callable, origin: Vector2i) -> Image:
	var t: int = Config.TILE
	var side: int = t + 2 * BANK_PX
	var img: Image = Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	var stream: Array[bool] = []
	for i: int in 9:
		stream.append(i != 4 and d.get_value(WorldData.Layer.PLACEABLE, c + Vector2i(i % 3 - 1, i / 3 - 1)) in [WorldData.PLACEABLE_ICE, WorldData.PLACEABLE_VILLAGE_WATER])
	var on: Array[bool] = []
	on.resize(side * side)
	for y: int in side:
		for x: int in side:
			var px: Vector2i = Vector2i(x - BANK_PX, y - BANK_PX)
			var n: Vector2i = Vector2i(1 if px.x >= t else (-1 if px.x < 0 else 0), 1 if px.y >= t else (-1 if px.y < 0 else 0))
			if stream[(n.y + 1) * 3 + n.x + 1]:
				continue
			on[y * side + x] = wet.call((c - origin) * t + px) if wet.is_valid() else n == Vector2i.ZERO
	for y: int in side:
		for x: int in side:
			if not on[y * side + x]:
				continue
			var dry: bool = (y > 0 and not on[(y - 1) * side + x] and not stream[1]) or (x > 0 and not on[y * side + x - 1] and not stream[3])
			img.set_pixel(x, y, Color(1.0 if dry else 0.0, 0.0, 0.0))
	return img


## The ore on `cells` shows from now for Config.SENSE_TICKS, and what lies buried (`p_buried`).
func sense(cells: Array[Vector2i], p_buried: Dictionary[Vector2i, StringName] = {}) -> void:
	sensed = cells
	buried = p_buried
	sense_left = Config.SENSE_TICKS
	stars.queue_redraw()


## The tiles of `now`, a star on each till it is told others.
func mark(now: Array[Vector2i]) -> void:
	if now != marked:
		marked = now
		stars.queue_redraw()


func _physics_process(_delta: float) -> void:
	if sense_left <= 0:
		return
	sense_left -= 1
	if sense_left == 0:
		sensed.clear()
		buried.clear()
	if sense_left % 6 == 0:
		stars.queue_redraw()


func _draw_stars() -> void:
	for c: Vector2i in sensed:
		var ore: int = Walls.ore_at(data, c)
		if ore != Walls.ORE_NONE:  # else mined meanwhile
			_draw_star(c, posmod(sense_left / 12 + c.x * 3 + c.y * 5, 4) != 0, ORE_COLORS[ore])
	for c: Vector2i in buried:
		if Walls.is_wall(data, c):  # they glow as one, the crystal in its own colour and with longer rays
			_draw_star(c, posmod(sense_left / 24, 2) == 0, buried_colour(c), Element.CRYSTALS.has(buried[c]))
	for c: Vector2i in marked:
		_draw_star(c, true, MARK, true)


func buried_colour(c: Vector2i) -> Color:
	return Star3D.HUES.get(buried[c], ORE_COLORS[Walls.ORE_IRON])


func _draw_star(c: Vector2i, big: bool, colour: Color, rays: bool = false) -> void:
	var at: Vector2 = Vector2(c * Config.TILE) + Vector2(5, 5)
	for y: int in STAR.size():
		for x: int in STAR[y].length():
			var core: bool = absi(x - 2) + absi(y - 2) <= 1
			if STAR[y][x] == "." or (not big and not core):
				continue
			stars.draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), STAR_LIGHT if x == 2 and y == 2 else colour)
	if rays and big:
		for d: Vector2 in [Vector2(-4, 0), Vector2(4, 0), Vector2(0, -4), Vector2(0, 4)] as Array[Vector2]:
			for i: int in 2:
				stars.draw_rect(Rect2(at + Vector2(2, 2) + d - d.sign() * i, Vector2.ONE), colour)
