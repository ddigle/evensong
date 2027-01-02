class_name DeepLook
extends RefCounted
## The colours and the light of the three wide dungeons' finished picture (Deep3D), and its files, by Which. All numbers here: IMPL, the look the art was made
## for (assets/concept/04-env/deep). The third dungeon has the second's until its own art is there.

enum Which {FIRST, SECOND, THIRD}

const FOLDER: String = DeepPieces.FOLDER
const SHADERS: String = "res://view3d/deep/"
const BACK: Array[Color] = [Color(0.022, 0.014, 0.022), Color(0.013, 0.015, 0.024), Color(0.016, 0.012, 0.014)]
## The light where no lamp is, its strength, and a breath of it from behind.
const AMBIENT: Array[Color] = [Color(0.66, 0.40, 0.62), Color(0.36, 0.44, 0.86), Color(0.50, 0.47, 0.60)]
const AMBIENT_FORCE: Array[float] = [0.17, 0.31, 0.27]
const SKY: Array[Color] = [Color(0.72, 0.62, 0.92), Color(0.78, 0.73, 0.88), Color(0.66, 0.68, 0.86)]
const SKY_FORCE: float = 0.15
const SKY_FROM: Vector3 = Vector3(-0.35, 0.85, -0.4)
## The haze: its colour, how thick, from and up to how far behind the player (units).
const HAZE: Array[Color] = [Color(0.26, 0.145, 0.165), Color(0.10, 0.18, 0.30), Color(0.17, 0.065, 0.05)]
const HAZE_THICK: float = 0.62
const HAZE_FROM: Vector2 = Vector2(2.0, 26.0)
const GLOW: Array[float] = [0.0, 0.5, 1.0, 1.0, 1.0, 0.6, 0.0]
## The blur: how strong, from how far behind and before the player it begins, over how much more it grows (units).
const BLUR: float = 0.05
const FAR: Vector2 = Vector2(7.0, 11.0)
const NEAR: Vector2 = Vector2(5.0, 7.0)
const CORNERS: Vector4 = Vector4(0.62, 1.05, 0.52, 1.2)
const SHINE: float = 1.0  ## the global of that name (cards' own glow)
## The rock deep inside, the dark along the walls' feet, what lies under it all.
const NIGHT: Array[Color] = [Color("#140a10"), Color("#090c18"), Color("#0b0809")]
const FOOT_SHADE: Array[Color] = [Color(0.038, 0.024, 0.02, 0.74), Color(0.03, 0.022, 0.034, 0.74), Color(0.012, 0.010, 0.014, 0.74)]
const UNDER: Array[Color] = [Color("#170f13"), Color("#12101b"), Color("#0c090b")]
const FLOOR: Array[Dictionary] = [
	{&"ink": Color("#17100F"), &"e0": Color("#4C3B30"), &"e1": Color("#5E4A3C"), &"e2": Color("#6B5646"), &"e3": Color("#7A6452"), &"grit": Color("#8A7764"),
		&"ash0": Color("#463C36"), &"ash1": Color("#5B5049"), &"moss0": Color("#3F4029"), &"moss1": Color("#575433"), &"pools": 0.0},
	{&"ink": Color("#0C0A10"), &"e0": Color("#40383F"), &"e1": Color("#50474E"), &"e2": Color("#5D545B"), &"e3": Color("#6A6168"), &"grit": Color("#7A7680"),
		&"ash0": Color("#3C3840"), &"ash1": Color("#4F4A52"), &"moss0": Color("#343B33"), &"moss1": Color("#4A5342"), &"pools": 1.0},
	{&"ink": Color("#070708"), &"e0": Color("#1E1F24"), &"e1": Color("#292A30"), &"e2": Color("#34353C"), &"e3": Color("#404149"), &"grit": Color("#555862"),
		&"ash0": Color("#25262B"), &"ash1": Color("#34353B"), &"moss0": Color("#232429"), &"moss1": Color("#2E2F35"), &"pools": 0.0}]
## The third's lava: five heats, what it throws on the stones, how much of it has a crust, how deep it lies (units), how far its shore frays (tiles).
const MELT: Dictionary[StringName, Variant] = {&"heat0": Color("#150B0A"), &"heat1": Color("#5E1409"), &"heat2": Color("#C0340B"), &"heat3": Color("#F5701A"),
	&"heat4": Color("#FFC558"), &"glow": Color("#FF4A12"), &"crust": 0.62, &"sea": 0.20, &"frays": 0.16}
const FRONT: Array[float] = [1.0, 1.0, 0.3]  ## of the light the rock before a room has of its own (rock.gdshader)
const PAVING: PackedFloat32Array = [0.185, 0.161, 0.055]  ## how light the pavings are on the whole (measured: pave_c with ground.gdshader's drawn light)
const TONES: int = 64  ## the colours' table is so fine

## What the picture reads from the disk (paths()): own()'s, picture()'s and material()'s names.
const OWN: PackedStringArray = ["stones", "stones_n", "top", "top_n", "raw", "raw_n", "pave_c", "pave_s", "pave_o", "far", "tones", "relief"]
const SHARED: PackedStringArray = ["earth", "dice", "footing"]
const THINGS: PackedStringArray = ["things", "things_n"]  ## the first two have them together
const SHADER_NAMES: PackedStringArray = ["rock", "cut", "shade", "ground", "small", "things", "flame", "halo", "paint", "dust", "far", "day", "shaft", "warn", "warn_under", "warn_star", "glint", "corners", "sense"]

static var _there: int = -1  # not looked for yet
static var _third: int = -1
static var _melt: Shader
static var _stands: Dictionary[String, Shader] = {}

var which: Which
var _n: String


func _init(p_which: Which) -> void:
	which = p_which
	_n = str(which + 1)


## Whose look dungeon `map` has.
static func which_of(map: int) -> Which:
	if map == Config.MAP_DUNGEON3 and has_third():
		return Which.THIRD
	return Which.SECOND if Config.look_of(map) == Config.MAP_DUNGEON2 else Which.FIRST


## The third dungeon's own art is there.
static func has_third() -> bool:
	if _third < 0:
		_third = int(is_there() and ResourceLoader.exists(FOLDER + "stones3.png"))
	return _third == 1


## The art is there (it is not in a build without it: the dungeon is drawn as the old ones then).
static func is_there() -> bool:
	if _there < 0:
		_there = int(ResourceLoader.exists(FOLDER + "stones1.png") and ResourceLoader.exists(FOLDER + "pieces.json"))
	return _there == 1


func color(of: Array[Color]) -> Color:
	return of[which]


static func material(shader: String, with: Dictionary[StringName, Variant] = {}) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader(SHADERS + shader + ".gdshader")
	for k: StringName in with:
		m.set_shader_parameter(k, with[k])
	return m


static func picture(name: String) -> Texture2D:
	return load(FOLDER + name + ".png") as Texture2D


## The same of this dungeon: "stones" is stones1.png or stones2.png, "stones", "_n" stones1_n.png.
func own(name: String, more: String = "") -> Texture2D:
	return picture(name + _n + more)


## Whether the floor of the dungeon of `d` shows its lava itself: nobody else draws it then.
static func melts(d: WorldData) -> bool:
	return Deep3D.is_drawn(d) and which_of(d.map_id) == Which.THIRD


## What stands about.
func things(more: String = "") -> Texture2D:
	return own("things", more) if which == Which.THIRD else picture("things" + more)


## All its files, for whoever has them read before they are needed.
func paths() -> PackedStringArray:
	var out: PackedStringArray = []
	var third: bool = which == Which.THIRD
	for n: String in OWN + (THINGS + PackedStringArray(["melt"]) if third else PackedStringArray()):
		var cut: PackedStringArray = n.split("_")
		out.append(FOLDER + cut[0] + _n + ("_" + cut[1] if cut.size() > 1 else "") + ".png")
	for n: String in SHARED + (PackedStringArray() if third else THINGS):
		out.append(FOLDER + n + ".png")
	for n: String in SHADER_NAMES:
		out.append(SHADERS + n + ".gdshader")
	return out


func rock() -> ShaderMaterial:
	return material("rock", {&"atlas": own("stones"), &"ways": own("stones", "_n"), &"top_": own("top"), &"top_n": own("top", "_n"), &"raw_": own("raw"), &"raw_n": own("raw", "_n"),
		&"front_much": FRONT[which], &"laid_on": float(which == Which.THIRD), &"near_": 1.5, &"air": 0.30, &"night": color(NIGHT), &"lip": Vector2(0.9, 3.0)})


## The same stone for what stands free in a room (DeepHall.pillar).
func standing(m: ShaderMaterial = rock()) -> ShaderMaterial:
	var file: String = m.shader.resource_path
	if not _stands.has(file):
		_stands[file] = Shader.new()
		_stands[file].code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define STANDS")
	m.shader = _stands[file]
	return m


func cut() -> ShaderMaterial:
	return material("cut", {&"atlas": own("stones"), &"ways": own("stones", "_n")})


func floor_of(ask: Texture2D, more: Texture2D, size: Vector2) -> ShaderMaterial:
	var m: ShaderMaterial = material("ground", {&"paint": own("pave", "_c"), &"shape": own("pave", "_s"), &"middle": own("pave", "_o"), &"soil": picture("earth"), &"dice": picture("dice"),
		&"ask": ask, &"more": more, &"size": size})
	var tones: Dictionary = FLOOR[which]
	for k: StringName in tones:
		m.set_shader_parameter(k, tones[k])
	if which == Which.THIRD:
		m.shader = melting()
		m.set_shader_parameter(&"melt", own("melt"))
		for k: StringName in MELT:
			m.set_shader_parameter(k, MELT[k])
	return m


## The floor's shader with lava in it: the other two dungeons' floors pay nothing for that.
static func melting() -> Shader:
	if _melt == null:
		_melt = Shader.new()
		_melt.code = View3D.shader(SHADERS + "ground.gdshader").code.replace("shader_type spatial;", "shader_type spatial;\n#define MELT")
	return _melt


## What the signs on the floor know of it (DeepWarn).
func under_signs(ask: Texture2D, size: Vector2) -> Dictionary[StringName, Variant]:
	return {&"paint": own("pave", "_c"), &"shape": own("pave", "_s"), &"ask": ask, &"size": size, &"paving": PAVING[which], &"pools": FLOOR[which][&"pools"]}


func small(more: Texture2D, size: Vector2) -> ShaderMaterial:
	return material("small", {&"stone": picture("footing"), &"dice": picture("dice"), &"more": more, &"size": size, &"ash0": FLOOR[which][&"ash0"], &"ash1": FLOOR[which][&"ash1"]})


func air_into(env: Environment, sky: DirectionalLight3D) -> void:
	env.background_color = color(BACK)
	env.ambient_light_color = color(AMBIENT)
	env.ambient_light_energy = AMBIENT_FORCE[which]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ssao_enabled = false
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	for i: int in GLOW.size():
		env.set_glow_level(i, GLOW[i])
	env.fog_depth_curve = 1.0
	env.fog_density = HAZE_THICK
	env.fog_light_color = color(HAZE)
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_color_correction = _table()
	sky.visible = true
	sky.shadow_enabled = false
	sky.light_color = color(SKY)
	sky.light_energy = SKY_FORCE
	sky.look_at_from_position(SKY_FROM.normalized() * 60.0, Vector3.ZERO)


func _table() -> ImageTexture3D:
	var img: Image = own("tones").get_image()
	img.convert(Image.FORMAT_RGB8)
	var slices: Array[Image] = []
	for i: int in TONES:
		slices.append(img.get_region(Rect2i(0, i * TONES, TONES, TONES)))
	var t: ImageTexture3D = ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, TONES, TONES, TONES, false, slices)
	return t


## The haze and the blur behind and before the player, who stands `deep` before the camera.
static func depth_into(env: Environment, cam: Camera3D, deep: float) -> void:
	env.fog_depth_begin = deep + HAZE_FROM.x
	env.fog_depth_end = deep + HAZE_FROM.y
	var b: CameraAttributesPractical = cam.attributes as CameraAttributesPractical
	if b != null:
		b.dof_blur_far_distance = deep + FAR.x
		b.dof_blur_near_distance = maxf(deep - NEAR.x, 0.05)


static func blur() -> CameraAttributesPractical:
	var b: CameraAttributesPractical = CameraAttributesPractical.new()
	b.dof_blur_amount = BLUR
	b.dof_blur_far_enabled = true
	b.dof_blur_far_transition = FAR.y
	b.dof_blur_near_enabled = true
	b.dof_blur_near_transition = NEAR.y
	return b


static func corners() -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = material("corners", {&"corner": CORNERS})
	return r
