class_name SolidArt
extends RefCounted
## R93 (●): the solid models of the oak village and of every tree of the new picture set (res://art/oak_village/, assets/concept/04-env/oak-village):
## each baked from many sides into one atlas of palette indices, solids/<key>.png. Which side shows goes by where the thing's foot stands on the
## screen (`view_of`): K, how far it leans sideways a px of height, and B, how much of its height shows. The foot itself never moves, so
## collision, sorting and saves know nothing of it.
##   atlas   nk columns (K from -K_MAX to +K_MAX) x nb rows (B from B_MID + B_REACH down) of w x h frames, the foot at (ox, oy); a solid with
##           phases stacks further blocks of nb rows (frame_of)
##   shadow  shadows/<key>.png, 255 = shaded ground, the foot at (sx, sy)
##   palette palette.png: row 0 an index's colour, row 1 the same with alpha 255 where it shines by itself (windows, flames, lamp glass)
## One shader draws them all (a material per solid: its texture breaks the batch anyway). A shining pixel is drawn as an unshaded picture is
## (_glows, FixtureView): the darkness is divided out of it and no light is added. Wind moves whole px of a row (`sway`).

## The camera's reach the projection was made for: half the 480x270 view, whatever the window's aspect. K and B at that distance.
const HALF_VIEW: Vector2 = Vector2(240.0, 135.0)
const K_AT_EDGE: float = 0.19
const K_CLAMP: float = 1.25
const B_MID: float = 0.92
const B_AT_EDGE: float = 0.12
const B_CLAMP: float = 1.2
const K_MAX: float = K_AT_EDGE * K_CLAMP
const B_REACH: float = B_AT_EDGE * B_CLAMP
const SHADOW: Color = Color8(0x2a, 0x18, 0x20)
const SHADOW_ALPHA: float = 0.36
const TREES: int = 10
## PROVISIONAL (by eye): half a trunk's width (px), and how far up a house's box its lower corners are empty (Spec.covers).
const TRUNK_PX: float = 7.0
const CORNER_FREE: float = 0.25
## PROVISIONAL (by eye): how far the top of a tree with sway 1 goes to a side, and a flat plant's (px).
const SWAY_PX: float = 1.7
const PLANT_SWAY_PX: float = 1.3

const SHADER: String = """
shader_type canvas_item;
uniform sampler2D palette : filter_nearest;
uniform vec4 frame;  // w, h, ox, oy
uniform float top = 1.0;
uniform float sway = 0.0;  // px at the top
uniform vec3 dark = vec3(1.0);  // the darkness over the canvas (CanvasModulate)
varying flat vec2 at;
varying vec4 tint;
varying float shines;

void vertex() {
	at = MODEL_MATRIX[3].xy;
	tint = COLOR;
}

void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
	vec2 cell = floor(px / frame.xy) * frame.xy;
	vec2 p = px - cell;
	float up = frame.w - p.y;
	if (sway > 0.0 && up > 0.0) {
		float t = TIME * 1.25 - at.x * 0.022 - at.y * 0.013;
		float h = clamp(up / top, 0.0, 1.1);
		float gust = 0.6 + 0.4 * sin(TIME * 0.31 - at.x * 0.004);
		p.x -= round(sway * h * h * gust * (sin(t) + 0.35 * sin(t * 2.7 + up * 0.13)));
		// the leaves: clumps of the crown shiver by a px now and then
		vec2 clump = floor(vec2(p.x + 3.0 * floor(p.y / 4.0), p.y) / vec2(6.0, 4.0));
		float n = fract(sin(dot(clump + floor(at), vec2(12.9898, 78.233))) * 43758.5453);
		if (h > 0.45 && fract(TIME * 0.23 + n) < 0.12) {
			p.x += n > 0.5 ? 1.0 : -1.0;
		}
	}
	int i = 0;
	if (p.x >= 0.0 && p.x < frame.x) {
		i = int(texelFetch(TEXTURE, ivec2(cell + p), 0).r * 255.0 + 0.5);
	}
	vec4 c = texelFetch(palette, ivec2(i, 0), 0);
	shines = texelFetch(palette, ivec2(i, 1), 0).a > 0.5 ? 1.0 : 0.0;
	c.rgb = mix(c.rgb, c.rgb / max(dark, vec3(0.02)), shines);
	COLOR = c * tint;
}

void light() {
	LIGHT = vec4(LIGHT_COLOR.rgb * LIGHT_ENERGY * COLOR.rgb * (1.0 - shines), LIGHT_COLOR.a);
}
"""
## A flat plant (pictures/<name>.png, its own colours): the same wind by rows.
const PLANT_SHADER: String = """
shader_type canvas_item;
uniform float sway = 0.0;
varying flat vec2 at;
varying vec4 tint;

void vertex() {
	at = MODEL_MATRIX[3].xy;
	tint = COLOR;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV * size);
	float h = 1.0 - p.y / size.y;
	float t = TIME * 1.7 - at.x * 0.03 - at.y * 0.011;
	p.x -= round(sway * h * (sin(t) + 0.4 * sin(t * 2.3)));
	vec4 c = p.x >= 0.0 && p.x < size.x ? texelFetch(TEXTURE, ivec2(p), 0) : vec4(0.0);
	COLOR = c * tint;
}
"""
const SHADOW_SHADER: String = """
shader_type canvas_item;
render_mode unshaded;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = vec4(tint.rgb, tint.a * step(0.5, texture(TEXTURE, UV).r));
}
"""


class Spec:
	var key: StringName = &""
	var size: Vector2i = Vector2i.ONE
	var foot: Vector2i = Vector2i.ZERO
	var nk: int = 1
	var nb: int = 1
	var shadow_foot: Vector2i = Vector2i.ZERO
	var phases: int = 1
	var fps: float = 0.0
	## The highest point (px of height, not of the screen) and how much the wind moves it.
	var top: float = 0.0
	var sway: float = 0.0

	## Whether it covers point `p` (px from its foot, on the screen) of whoever stands behind it, near enough the middle view: a tree's crown and
	## trunk, or a house's box without its empty corners.
	func covers(p: Vector2, grow: float = 0.0) -> bool:
		var tall: float = minf(B_MID * top, foot.y)
		var lean: float = K_MAX * top
		if sway > 0.0:
			if absf(p.x) <= TRUNK_PX + grow and p.y <= 0.0 and p.y >= -tall * 0.4:
				return true
			var r: Vector2 = Vector2(maxf(size.x / 2.0 - lean * 0.6, 4.0), tall * 0.36) + Vector2(grow, grow)
			return ((p - Vector2(size.x / 2.0 - foot.x, -tall * 0.64)) / r).length_squared() <= 1.0
		var left: float = minf(lean - foot.x, 0.0) - grow
		var right: float = maxf(size.x - foot.x - lean, 0.0) + grow
		return p.x >= left and p.x <= right and p.y >= -tall - grow and p.y <= grow \
			and (p.y <= -tall * CORNER_FREE or absf(p.x) <= minf(-left, right) * 0.7)

	## A view (column, row) as (K, B).
	func lean_of(view: Vector2i) -> Vector2:
		return Vector2(2.0 * K_MAX * view.x / (nk - 1) - K_MAX if nk > 1 else 0.0,
			B_MID + B_REACH - 2.0 * B_REACH * view.y / (nb - 1) if nb > 1 else B_MID)


static var _specs: Dictionary[StringName, Spec] = {}
static var _loaded: bool = false
static var _textures: Dictionary[StringName, Texture2D] = {}
static var _shadows: Dictionary[StringName, Texture2D] = {}
static var _materials: Dictionary[StringName, ShaderMaterial] = {}
static var _plants: Dictionary[float, ShaderMaterial] = {}
static var _shader: Shader
static var _shadow_material: ShaderMaterial
static var _palette: Texture2D
static var _palette_image: Image
static var _dark: Color = Color.WHITE


## Solid `key` (null: there is none).
static func spec(key: StringName) -> Spec:
	if not _loaded:
		_loaded = true
		var list: Dictionary = Village.layout(Village.Kind.OAK).solids
		for k: String in list:
			var d: Dictionary = list[k]
			_specs[StringName(k)] = read(StringName(k), d)
	return _specs.get(key, null)


static func has(key: StringName) -> bool:
	return spec(key) != null


## One entry of layout.json's "solids".
static func read(key: StringName, d: Dictionary) -> Spec:
	var s: Spec = Spec.new()
	s.key = key
	s.size = Vector2i(Village.num(d["w"]), Village.num(d["h"]))
	s.foot = Vector2i(Village.num(d["ox"]), Village.num(d["oy"]))
	s.nk = maxi(Village.num(d["nk"]), 1)
	s.nb = maxi(Village.num(d["nb"]), 1)
	s.shadow_foot = Vector2i(Village.num(d.get("sx", 0)), Village.num(d.get("sy", 0)))
	s.phases = maxi(Village.num(d.get("phases", 1)), 1)
	s.fps = Village.real(d.get("fps", 0))
	s.top = Village.real(d.get("top", 0))
	s.sway = Village.real(d.get("sway", 0))
	return s


## Test only: solid `s` with its own pictures (no file read).
static func put(s: Spec, atlas: Texture2D, shadow: Texture2D = null) -> void:
	spec(s.key)
	_specs[s.key] = s
	_textures[s.key] = atlas
	_shadows[s.key] = shadow
	_materials.erase(s.key)


## Test only: forgets every solid (the next read is the file's again) and draws with `palette` (null: the file's).
static func reset(palette: Image = null) -> void:
	_loaded = false
	_specs.clear()
	_textures.clear()
	_shadows.clear()
	_materials.clear()
	_palette_image = palette
	_palette = ImageTexture.create_from_image(palette) if palette != null else null


static func texture(key: StringName) -> Texture2D:
	if not _textures.has(key):
		_textures[key] = _load("solids/%s.png" % key)
	return _textures[key]


## Its shadow on the ground (null: it throws none).
static func shadow_texture(key: StringName) -> Texture2D:
	if not _shadows.has(key):
		var path: String = "shadows/%s.png" % key
		_shadows[key] = _load(path) if ResourceLoader.exists(Village.DIRS[Village.Kind.OAK] + path) else null
	return _shadows[key]


static func _load(path: String) -> Texture2D:
	return load(Village.DIRS[Village.Kind.OAK] + path) as Texture2D


static func palette() -> Texture2D:
	if _palette == null:
		_palette = _load("palette.png")
	return _palette


## Index `i`'s colour (transparent: 0), and whether it shines by itself: what the shader looks up.
static func color_of(i: int) -> Color:
	return _palette_pixels().get_pixel(i, 0)


static func shines(i: int) -> bool:
	return _palette_pixels().get_pixel(i, 1).a > 0.5


static func _palette_pixels() -> Image:
	if _palette_image == null:
		_palette_image = LightGen.to_rgba8(palette().get_image())
	return _palette_image


static func material(key: StringName) -> ShaderMaterial:
	if _materials.has(key):
		return _materials[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var s: Spec = spec(key)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter(&"palette", palette())
	m.set_shader_parameter(&"frame", Vector4(s.size.x, s.size.y, s.foot.x, s.foot.y))
	m.set_shader_parameter(&"top", maxf(s.top * B_MID, 1.0))
	m.set_shader_parameter(&"sway", s.sway * SWAY_PX)
	m.set_shader_parameter(&"dark", Vector3(_dark.r, _dark.g, _dark.b))
	_materials[key] = m
	return m


static func plant_material(sway: float) -> ShaderMaterial:
	if not _plants.has(sway):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = PLANT_SHADER
		m.set_shader_parameter(&"sway", sway * PLANT_SWAY_PX)
		_plants[sway] = m
	return _plants[sway]


static func shadow_material() -> ShaderMaterial:
	if _shadow_material == null:
		_shadow_material = ShaderMaterial.new()
		_shadow_material.shader = Shader.new()
		_shadow_material.shader.code = SHADOW_SHADER
	return _shadow_material


## The darkness the shown map draws its canvas with (Lighting.shade_now): shining pixels are divided by it. Cheap when nothing changed.
static func set_dark(c: Color) -> void:
	if c.is_equal_approx(_dark):
		return
	_dark = c
	for m: ShaderMaterial in _materials.values():
		m.set_shader_parameter(&"dark", Vector3(c.r, c.g, c.b))


# --- which side shows ----------------------------------------------------------------------------------------------------------------

## (K, B) of a thing whose foot is `off` px from the camera's middle.
static func lean_at(off: Vector2) -> Vector2:
	return Vector2(clampf(off.x / HALF_VIEW.x, -K_CLAMP, K_CLAMP) * K_AT_EDGE, B_MID - clampf(off.y / HALF_VIEW.y, -B_CLAMP, B_CLAMP) * B_AT_EDGE)


## The view (column, row) of solid `s` nearest to that.
static func view_of(s: Spec, off: Vector2) -> Vector2i:
	return Vector2i(roundi((clampf(off.x / HALF_VIEW.x, -K_CLAMP, K_CLAMP) / K_CLAMP + 1.0) * 0.5 * (s.nk - 1)),
		roundi((clampf(off.y / HALF_VIEW.y, -B_CLAMP, B_CLAMP) / B_CLAMP + 1.0) * 0.5 * (s.nb - 1)))


## Solid `key` seen from the middle, in its colours.
static func middle_view(key: StringName) -> Image:
	var s: Spec = spec(key)
	var img: Image = texture(key).get_image()
	var at: Vector2i = Vector2i((s.nk - 1) / 2, (s.nb - 1) / 2) * s.size
	var out: Image = Image.create_empty(s.size.x, s.size.y, false, Image.FORMAT_RGBA8)
	for y: int in s.size.y:
		for x: int in s.size.x:
			out.set_pixel(x, y, color_of(img.get_pixel(at.x + x, at.y + y).r8))
	return out


## The atlas frame of view `v` in phase `phase`.
static func frame_of(s: Spec, v: Vector2i, phase: int = 0) -> int:
	return (phase * s.nb + v.y) * s.nk + v.x


## Which tree the one on tile `c` of a `map`-sized surface is, by tile, so it never changes and every machine draws the same. In the oak village's
## place as its ground.png was painted (build.py: the leaves lying under each are its own).
static func tree_key(c: Vector2i, map: Vector2i) -> StringName:
	var v: Vector2i = c - Village.origin_for(map, Village.Kind.OAK)
	if Rect2i(Vector2i.ZERO, Village.layout(Village.Kind.OAK).size).has_point(v):
		return _tree_keys[(v.x * 7 + v.y * 13) % TREES]
	return _tree_keys[mini(int(WangTable.hash01(c.x * 5 + 3, c.y * 7 + 1) * TREES), TREES - 1)]


static var _tree_keys: Array[StringName] = [&"tree_0", &"tree_1", &"tree_2", &"tree_3", &"tree_4", &"tree_5", &"tree_6", &"tree_7", &"tree_8", &"tree_9"]
