class_name VillageFloor
extends Node2D
## R93: the oak village's painted floor (art/oak_village/ground.png), right over the ground and under the fields. A display cell of the ground's dual
## grid shows through as soon as one of its corners is not grass (the garden, soil tilled since, ash): the mask has a texel per display cell.
## It is cut into pieces of CHUNK cells, for a canvas item takes at most 15 lights.
## The glints on its water (GLINTS) lie on it, stepped by the wall clock.

const CHUNK: int = 8
const SHADER: String = """
shader_type canvas_item;
uniform sampler2D mask : filter_nearest;  // a texel per display cell, cell (-1, -1) first; 0 = the ground's own tile

void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
	ivec2 cell = ivec2(floor((px + 8.0) / 16.0));
	COLOR.a *= step(0.5, texelFetch(mask, cell, 0).r);
}
"""
## PROVISIONAL (the approved picture's): one glint a so many water cells, how long its round is and how much of it it shows (steps of STEP_MS).
const GLINTS_PER_CELL: float = 1.2
const GLINT_ROUND: int = 24
const GLINT_STEPS: int = 8
const STEP_MS: int = 110
const GLINT: Color = Color8(0x8f, 0xa9, 0xab)

var data: WorldData
var _layout: Village.Layout
var _origin: Vector2i = Vector2i.ZERO
var _mask: Image
var _mask_tex: ImageTexture
var _picture: Image
var _glints: Node2D
var _step: int = -1
var _spots: Array[Vector2i] = []


func _init() -> void:
	name = &"VillageFloor"


## The floor of the oak village `p_data` holds (nothing for another map).
func setup(p_data: WorldData) -> void:
	for n: Node in get_children():
		n.free()
	_mask = null
	_picture = null
	_glints = null
	_spots.clear()
	data = p_data
	_layout = Village.layout_of(data)
	var path: String = _layout.art + "ground.png"
	if _layout.kind == Village.Kind.OAK and not _layout.solids.is_empty() and ResourceLoader.exists(path):
		_build(load(path) as Texture2D)
	_follow_visibility()


func _build(tex: Texture2D) -> void:
	_origin = Village.origin_of(data)
	position = Vector2(_origin * Config.TILE)
	_mask = Image.create_empty(_layout.size.x + 1, _layout.size.y + 1, false, Image.FORMAT_L8)
	for y: int in _mask.get_height():
		for x: int in _mask.get_width():
			_mask.set_pixel(x, y, _shade_of(Vector2i(x, y)))
	_mask_tex = ImageTexture.create_from_image(_mask)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SHADER
	m.set_shader_parameter(&"mask", _mask_tex)
	var side: int = CHUNK * Config.TILE
	var whole: Rect2i = Rect2i(Vector2i.ZERO, Vector2i(tex.get_size()))
	for y: int in range(0, whole.size.y, side):
		for x: int in range(0, whole.size.x, side):
			var s: Sprite2D = Sprite2D.new()
			s.texture = tex
			s.material = m
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2(Rect2i(x, y, side, side).intersection(whole))
			s.position = Vector2(x, y)
			s.light_mask = Config.LIGHT_LAYER_WORLD
			add_child(s)
	_glints = Node2D.new()
	_glints.name = &"Glints"
	_glints.light_mask = Config.LIGHT_LAYER_WORLD
	_glints.draw.connect(_draw_glints)
	add_child(_glints)
	for i: int in roundi(_layout.water.size() * GLINTS_PER_CELL):
		var c: Vector2i = _layout.water[i % _layout.water.size()]
		_spots.append(c * Config.TILE + Vector2i(int(WangTable.hash01(i, 5) * Config.TILE), int(WangTable.hash01(i, 9) * Config.TILE)))


## Mask texel `t` (display cell t - (1, 1), its corners the village cells t - (1, 1) .. t): whether the painting shows there.
func _shade_of(t: Vector2i) -> Color:
	for i: int in 4:
		if data.terrain_at(_origin + t - Vector2i(i % 2, i / 2)) != Terrain.GRASS:
			return Color.BLACK
	return Color.WHITE


## The terrain at map vertex `v` changed.
func update_vertex(v: Vector2i) -> void:
	if _mask == null:
		return
	var at: Vector2i = v - _origin
	var changed: bool = false
	for i: int in 4:
		var t: Vector2i = at + Vector2i(i % 2, i / 2)
		if Rect2i(Vector2i.ZERO, _mask.get_size()).has_point(t) and _mask.get_pixelv(t) != _shade_of(t):
			_mask.set_pixelv(t, _shade_of(t))
			changed = true
	if changed:
		_mask_tex.update(_mask)


## Whether the painting shows over display cell `d` of the map.
func covers(d: Vector2i) -> bool:
	var t: Vector2i = d - _origin + Vector2i.ONE
	return _mask != null and Rect2i(Vector2i.ZERO, _mask.get_size()).has_point(t) and _mask.get_pixelv(t).r > 0.5


## Whether village px `v` is painted water (its blues are the only floor px with more blue than red).
func wet_at(v: Vector2i) -> bool:
	if _mask == null:
		return false
	if _picture == null:
		_picture = LightGen.to_rgba8((load(_layout.art + "ground.png") as Texture2D).get_image())
	if not Rect2i(Vector2i.ZERO, _picture.get_size()).has_point(v):
		return false
	var c: Color = _picture.get_pixelv(v)
	return c.a > 0.5 and c.b > c.r


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		_follow_visibility()


func _follow_visibility() -> void:
	set_process(_glints != null and is_visible_in_tree())


func _process(_delta: float) -> void:
	var s: int = Time.get_ticks_msec() / STEP_MS
	if s != _step:
		_step = s
		_glints.queue_redraw()


func _draw_glints() -> void:
	for i: int in _spots.size():
		var age: int = posmod(_step + int(WangTable.hash01(i, 3) * GLINT_ROUND), GLINT_ROUND)
		if age >= GLINT_STEPS or data.get_value(WorldData.Layer.PLACEABLE, _origin + _spots[i] / Config.TILE) != WorldData.PLACEABLE_VILLAGE_WATER:
			continue
		var from: Vector2i = _spots[i]
		var n: int = 2 + age / 3
		for q: int in n:
			if wet_at(from + Vector2i(q - 2, 0)) and wet_at(from + Vector2i(q + 2, 0)) and wet_at(from + Vector2i(q, 2)):
				_glints.draw_rect(Rect2(Vector2(from + Vector2i(q, 0)), Vector2.ONE), GLINT)
