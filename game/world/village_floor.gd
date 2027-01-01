class_name VillageFloor
extends Node2D
## R93: the oak and the near village's painted floor (ground.png of the layout's folder), right over the ground and under the fields. A display cell of the ground's dual
## grid with a corner that is not grass (the garden, soil tilled since, ash) shows its own tile, but for the tile's grass, which stays painted: the
## mask has a texel per display cell, with the tile drawn there.
## It is cut into pieces of CHUNK cells, for a canvas item takes at most 15 lights.
## The glints on its water (GLINTS) lie on it, stepped by the wall clock.
## The river village's painting is 3D land (Town3D). There this cuts the ground's grass and the garden's own soil out of the picture, so that what
## is left of it (other soil, ash, what lies on the ground) can be laid over that land.

const CHUNK: int = 8
const SHADER: String = """
shader_type canvas_item;
uniform sampler2D mask : filter_nearest;  // a texel per display cell, cell (-1, -1) first; r 0 = the ground's own tile, at (g, b) of `tiles`
uniform sampler2D tiles : filter_nearest;

void fragment() {
	ivec2 px = ivec2(floor(UV / TEXTURE_PIXEL_SIZE)) + 8;
	vec4 m = texelFetch(mask, px / 16, 0);
	if (m.r < 0.5) {
		vec3 c = texelFetch(tiles, ivec2(m.gb * 255.0 + 0.5) * 16 + px % 16, 0).rgb;
		COLOR.a *= step(0.75 * c.r, c.g) * step(1.35 * c.b, c.g);  // grass is the green of the two sets' tiles
	}
}
"""
const BARE_SHADER: String = """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D mask : filter_nearest;  // as above
uniform sampler2D tiles : filter_nearest;

void fragment() {
	ivec2 px = ivec2(floor(UV / TEXTURE_PIXEL_SIZE)) + 8;
	vec4 m = texelFetch(mask, px / 16, 0);
	if (m.r < 0.5) {
		vec3 c = texelFetch(tiles, ivec2(m.gb * 255.0 + 0.5) * 16 + px % 16, 0).rgb;
		if (c.g < 0.75 * c.r || c.g < 1.35 * c.b) {
			discard;
		}
	}
	COLOR = vec4(0.0);
}
"""
## PROVISIONAL (the approved picture's): one glint a so many water cells, how long its round is and how much of it it shows (steps of STEP_MS).
const GLINTS_PER_CELL: float = 1.2
const GLINT_ROUND: int = 24
const GLINT_STEPS: int = 8
const STEP_MS: int = 110
const GLINT: Color = Color8(0x8f, 0xa9, 0xab)

var data: WorldData
var _ground: GroundView
var _layout: Village.Layout
var _origin: Vector2i = Vector2i.ZERO
var _mask: Image
var _mask_tex: ImageTexture
var _picture: Image
var _glints: Node2D
var _step: int = -1
var _spots: Array[Vector2i] = []
var _bare: bool = false  # nothing is painted here, the grass is cut out
var _fine: bool = false


func _init() -> void:
	name = &"VillageFloor"


## The painted floor of the village `p_data` holds (nothing for another map), over `p_ground` as it is drawn now.
func setup(p_data: WorldData, p_ground: GroundView) -> void:
	_ground = p_ground
	for n: Node in get_children():
		n.free()
	_mask = null
	_picture = null
	_glints = null
	_spots.clear()
	data = p_data
	_layout = Village.layout_of(data)
	_bare = Town3D.is_drawn(_layout.kind)
	var path: String = _layout.art + "ground.png"
	if _bare:
		_build(ImageTexture.create_from_image(Image.create_empty(_layout.size.x * Config.TILE, _layout.size.y * Config.TILE, false, Image.FORMAT_L8)))
	if Village.is_modelled(_layout.kind) and not _layout.solids.is_empty() and ResourceLoader.exists(path):
		_build(load(path) as Texture2D)
	visible = not (_bare and _fine)
	_follow_visibility()


## View only: whether the ground itself leaves out what is painted in the village's land (wild_edge.gdshader): then there is nothing to cut.
func run_fine(on: bool) -> void:
	_fine = on
	visible = not (_bare and _fine)


## Whether tile `c` of `p_data` is soil in the painted land of a 3D village: the start's garden.
static func paints(p_data: WorldData, c: Vector2i) -> bool:
	return Town3D.is_drawn(Village.kind_of(p_data)) and Village.start_soil(p_data, c)


func _build(tex: Texture2D) -> void:
	_origin = Village.origin_of(data)
	position = Vector2(_origin * Config.TILE)
	_mask = Image.create_empty(_layout.size.x + 1, _layout.size.y + 1, false, Image.FORMAT_RGB8)
	for y: int in _mask.get_height():
		for x: int in _mask.get_width():
			_mask.set_pixel(x, y, _shade_of(Vector2i(x, y)))
	_mask_tex = ImageTexture.create_from_image(_mask)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = BARE_SHADER if _bare else SHADER
	m.set_shader_parameter(&"mask", _mask_tex)
	var tiles: TileSetAtlasSource = _ground.table.tile_set.get_source(TilesetBuilder.SRC_ATLAS) as TileSetAtlasSource
	m.set_shader_parameter(&"tiles", tiles.texture)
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
	if _bare:
		return
	_glints = Node2D.new()
	_glints.name = &"Glints"
	_glints.light_mask = Config.LIGHT_LAYER_WORLD
	_glints.draw.connect(_draw_glints)
	add_child(_glints)
	for i: int in roundi(_layout.water.size() * GLINTS_PER_CELL):
		var c: Vector2i = _layout.water[i % _layout.water.size()]
		_spots.append(c * Config.TILE + Vector2i(int(WangTable.hash01(i, 5) * Config.TILE), int(WangTable.hash01(i, 9) * Config.TILE)))


## Mask texel `t` (display cell t - (1, 1), its corners the village cells t - (1, 1) .. t): white where all of the painting shows, else
## which tile the ground has there.
func _shade_of(t: Vector2i) -> Color:
	for i: int in 4:
		var corner: Vector2i = t - Vector2i(i % 2, i / 2)
		var land: int = data.terrain_at(_origin + corner)
		if land != Terrain.GRASS and not (_bare and land == Terrain.SOIL and _layout.soil.has(corner)):
			var drawn: Vector3i = _ground.drawn_at(_origin + t - Vector2i.ONE)
			if drawn.x == TilesetBuilder.SRC_ASH_MACRO:  # R107: the mask knows the sets' own tiles
				var ash: Vector2i = _ground.table.entries[GroundView.ASH_KEY].coords[0]
				return Color8(0, ash.x, ash.y)
			return Color8(0, maxi(drawn.y, 0), maxi(drawn.z, 0))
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


## Whether the painting shows over all of display cell `d` of the map.
func covers(d: Vector2i) -> bool:
	var t: Vector2i = d - _origin + Vector2i.ONE
	return _mask != null and Rect2i(Vector2i.ZERO, _mask.get_size()).has_point(t) and _mask.get_pixelv(t).r > 0.5


## Whether village px `v` is painted water (its blues are the only floor px with more blue than red).
func wet_at(v: Vector2i) -> bool:
	if _mask == null:
		return false
	if _bare:
		return _layout.land.is_wet(Vector2(v) + Vector2(0.5, 0.5))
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
