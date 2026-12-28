class_name Town3D
extends Node3D
## R112 (view only): the river village as it is meant to be seen (Village.Kind.RIVER, --map=new): its painted land, houses, water, plants and
## lamps, one scene (art/river_village/town/town.scn, see its README line) laid where the village lies. The rules know nothing of it: what blocks and what
## can be tilled is the village's own (layout.json), and the same middle and heights (VillageLand) lie under both.
##
## Every thing in the scene stands there once. Its metadata say when it is seen: "levels", a bit for each altar tier (none: always); "of" and
## "at", the building it belongs to and that one's middle, by which it goes up with its plot; "hours", what changes with the hour: name -> [day,
## dusk, night], on a material the shader's parameters, on the scene the air's (air_into).

const FOLDER: String = "res://art/river_village/town/"
const SCENE: String = FOLDER + "town.scn"
## How far the village's land lies over the open land's floor, that runs under its rim (units).
const OVER: float = 0.03
## PROVISIONAL (by eye): between which of the hour's numbers (View3D: 0 day, 0.5 dusk, 1 night) one look passes into the next.
const TO_DUSK: Vector2 = Vector2(0.10, 0.42)
const TO_NIGHT: Vector2 = Vector2(0.58, 0.90)
## So many steps each of them has: between two nothing is set anew.
const STEPS: float = 48.0
## PROVISIONAL (by eye): how strong the blur is, from how far behind and before the player it begins and over how much more it grows (units).
const BLUR: float = 0.22
const FAR: Vector2 = Vector2(10.16, 7.90)
const NEAR: Vector2 = Vector2(4.40, 2.94)
## PROVISIONAL (by eye): the wood behind the village goes as the player comes near the edge (units from the altar's middle, to the north), for behind it the land is
## open; and so many units outside the village's other sides.
const AWAY: Vector2 = Vector2(-13.5, -17.5)
const AWAY_PAST: float = 2.0
## PROVISIONAL (by eye): the open land's yellow greens under the village's colours, so that it is one land with it.
const LEAF: Vector3 = Vector3(0.25, 0.98, 0.74)
const DAWN: Color = Color(0.80, 0.76, 0.84)
## The things of their own way (metadata "of").
const ALTAR: String = "altar_altar"
const FORGE: String = "build_ev_forge"
const BOAT: String = "yard_boat"
## What burns: a shader's file.
const FIRES: PackedStringArray = ["flame.gdshader", "glow.gdshader"]
## How often it looks whether a plot has gone up (seconds), and how long that takes to see (as VillageView's).
const LOOK_EVERY: float = 0.5
const RISE_SEC: float = 1.6
const RISE_FROM: float = 5.0
## The squares of the sheet that shows what lies on the land, and how fine it follows the heights (px).
const SHEET: int = 256
const SHEET_STEP: int = 8
## Where the altar's nine lamps show how a prayer goes: a row over its front (units from its middle), for the altar's own candles are other ones.
const LAMP_FROM: Vector3 = Vector3(-0.72, 1.02, 0.62)
const LAMP_STEP: float = 0.18


## A thing of the scene, and when it is seen.
class Piece:
	var node: Node3D
	var levels: int = 7
	var plot: StringName = &""  # the plot it goes up with
	var altar: bool = false
	var fire: bool = false  # burns only while the altar's light does
	var hours: Dictionary = {}
	var lamp: OmniLight3D
	var bright: float = 0.0  # its strength without its flicker
	var lit: bool = true  # by the hour
	var stands: bool = true
	var home: float = 0.0
	var come: float = 1.0  # how far it has come up


## Which two looks (0 day, 1 dusk, 2 night) are mixed now, and how much of the second.
var from: int = -1
var to: int = 0
var share: float = 0.0
## The scene's look of the air by the hour.
var air: Dictionary = {}
var tones: TownTones3D
var pieces: Array[Piece] = []
## The altar stands in its place, so this draws it (Solids3D does not).
var altar_here: bool = false
## What lies on its land (laid.gdshader).
var laid: ShaderMaterial
var _data: WorldData
var _tier: int = -1
var _raised: Dictionary[StringName, bool] = {}
var _altar_lit: float = -1.0
var _mats: Array[ShaderMaterial] = []
var _forge: Array[ShaderMaterial] = []
var _tones_of_fire: Dictionary[ShaderMaterial, Vector3] = {}
var _lamps: Array[Piece] = []
var _hull: Array[Piece] = []  # the boat's
var _rising: Array[Piece] = []
var _far: Array[Node3D] = []  # the wood behind the village
var _far_mats: Array[ShaderMaterial] = []
var _away: float = -1.0
var _altar_at: Rect2i = Rect2i()
var _clock: float = 0.0
var _look_in: float = 0.0
var _corners: ColorRect


## The scene is there (it is not in a build without the art: the village is drawn plain then).
static func is_drawn(kind: int) -> bool:
	return kind == Village.Kind.RIVER and ResourceLoader.exists(SCENE)


## The altar's middle in `data`'s village (units from the map's corner): the middle of the scene, and of the 3D world while it is drawn.
static func middle_of(data: WorldData) -> Vector3:
	var at: Vector2 = Vector2(Village.origin_of(data)) + Village.layout_of(data).land.middle + Vector2(0.5, 0.5)
	return Vector3(at.x, 0.0, at.y / Ground3D.A)


## Lays it on the village of `data`.
func setup(data: WorldData) -> void:
	name = &"Town3D"
	_data = data
	position = middle_of(data)
	var scene: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	add_child(scene)
	air = scene.get_meta(&"hours")
	tones = TownTones3D.new(FOLDER)
	var known: Dictionary[Material, bool] = {}
	for n: Node3D in scene.get_children() as Array[Node]:
		var p: Piece = _piece(n)
		pieces.append(p)
		if p.lamp != null:
			_lamps.append(p)
		var g: GeometryInstance3D = n as GeometryInstance3D
		if n.has_meta(&"far"):
			_far.append(n)
		if g == null or g.material_override == null or known.has(g.material_override):
			continue
		known[g.material_override] = true
		var m: ShaderMaterial = g.material_override as ShaderMaterial
		if m != null and m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u["name"] == "away"):
			_far_mats.append(m)
		if m != null and m.has_meta(&"hours"):
			_mats.append(m)
			var by: Dictionary = m.get_meta(&"hours")
			if str(n.get_meta(&"of", "")) == FORGE and by.has("lit_tone"):
				_forge.append(m)


## Goes over to `data` if its village lies where this one does, and says whether it did: a guest gets the surface as new data each time he comes
## back up, and nothing here but the state look() reads is of one world. Call come() after it.
func take(data: WorldData) -> bool:
	if middle_of(data) != position:
		return false
	_data = data
	return true


## It is in the picture, for the first time or again: as the world is now.
func come() -> void:
	RenderingServer.global_shader_parameter_set(&"leaf_tint", LEAF)
	from = -1
	_away = -1.0
	_altar_lit = -1.0
	for p: Piece in _rising:
		p.node.position.y = p.home
	_rising.clear()
	look(true)


func _piece(n: Node3D) -> Piece:
	var p: Piece = Piece.new()
	p.node = n
	p.levels = n.get_meta(&"levels", 7)
	p.home = n.position.y
	var of: String = n.get_meta(&"of", "")
	p.altar = of == ALTAR
	if p.levels != 7 and n.has_meta(&"at"):
		var at: Vector3 = n.get_meta(&"at")
		p.plot = _plot_at(Vector2(at.x, at.z))
	if n.has_meta(&"hours"):
		p.hours = n.get_meta(&"hours")
	p.lamp = n as OmniLight3D
	var g: GeometryInstance3D = n as GeometryInstance3D
	var m: ShaderMaterial = g.material_override as ShaderMaterial if g != null else null
	var shader: String = m.shader.resource_path.get_file() if m != null else ""
	p.fire = p.altar and (p.lamp != null or FIRES.has(shader))
	if of == BOAT and shader != "ring.gdshader":  # the rings lie on the water
		_hull.append(p)
	return p


## The plot of the building whose middle is `at` (tiles from the altar's); &"": what comes with the tier.
func _plot_at(at: Vector2) -> StringName:
	var l: Village.Layout = Village.layout_of(_data)
	var c: Vector2i = Vector2i((at + l.land.middle + Vector2(0.5, 0.5)).floor())
	return l.plot_at[c].id if l.plot_at.has(c) else &""


## Shows what the world has now: the altar's tier, the plots that stand, the altar in its place or not. `at_once`: nothing rises.
func look(at_once: bool = false) -> void:
	_look_in = LOOK_EVERY
	var tier: int = clampi(WorldProgress.tier_of(_data), 0, 2)
	var l: Village.Layout = Village.layout_of(_data)
	var changed: bool = tier != _tier
	_tier = tier
	for p: Village.Plot in l.plots:
		var up: bool = Village.raised(_data, p.id)
		changed = changed or _raised.get(p.id, false) != up
		_raised[p.id] = up
	_altar_at = _data.altar_rect
	var here: bool = _altar_at.has_area() and _altar_at.position == Village.origin_of(_data) + l.altar
	changed = changed or altar_here != here
	altar_here = here
	if not changed:
		return
	for p: Piece in pieces:
		var was: bool = p.stands
		p.stands = _due(p)
		if p.stands and not was and not at_once and not p.plot.is_empty() and p.lamp == null:
			p.come = 0.0
			_rising.append(p)
		_show(p)


func _due(p: Piece) -> bool:
	if p.altar and not altar_here:
		return false
	if p.plot.is_empty():
		return p.levels & (1 << _tier) != 0
	return _raised[p.plot]


func _show(p: Piece) -> void:
	p.node.visible = p.stands and p.lit and (not p.fire or _altar_lit > 0.0)


## The player's feet are at `at` (units from the map's corner).
func seen_from(at: Vector3) -> void:
	var p: Vector2 = Vector2(at.x - position.x, at.z - position.z)
	var r: Rect2i = Village.rect(_data)
	var out: float = maxf(maxf(r.position.x - at.x, at.x - r.end.x), at.z - r.end.y / Ground3D.A)
	var k: float = snappedf(maxf(smoothstep(AWAY.x, AWAY.y, p.y), smoothstep(0.0, AWAY_PAST, out)), 1.0 / STEPS)
	if k == _away:
		return
	_away = k
	for n: Node3D in _far:
		n.visible = k < 1.0
	for m: ShaderMaterial in _far_mats:
		m.set_shader_parameter(&"away", k)


## Whether the place `at` (units from the map's corner) is in the village.
func has_in_it(at: Vector3) -> bool:
	return Rect2(Village.rect(_data)).has_point(Vector2(at.x, at.z * Ground3D.A))


## How much of the altar's light is there (0 .. 1).
func set_altar_light(much: float) -> void:
	if much == _altar_lit:
		return
	_altar_lit = much
	for p: Piece in pieces:
		if p.fire:
			_show(p)


## Where the altar's lamp `i` shows how the prayer goes (units from the map's corner).
func lamp_at(i: int) -> Vector3:
	return position + LAMP_FROM + Vector3(LAMP_STEP * i, 0.0, 0.0)


## The hour `v` (View3D's): the looks it lies between.
func set_hour(v: float) -> void:
	var k: float = snappedf(smoothstep(TO_DUSK.x, TO_DUSK.y, v), 1.0 / STEPS)
	var m: float = snappedf(smoothstep(TO_NIGHT.x, TO_NIGHT.y, v), 1.0 / STEPS)
	var night: bool = m > 0.0
	var part: float = m if night else k
	if from == int(night) and share == part:
		return
	from = int(night)
	to = from + 1
	share = part
	for w: ShaderMaterial in _mats:
		var by: Dictionary = w.get_meta(&"hours")
		for what: String in by:
			w.set_shader_parameter(what, _now(by, what))
	for p: Piece in pieces:
		for what: String in p.hours:
			if what == "visible":
				p.lit = _now(p.hours, what)
				_show(p)
			else:
				p.node.set(what, _now(p.hours, what))
		if p.lamp != null:
			p.bright = p.lamp.light_energy
	for w: ShaderMaterial in _forge:
		_tones_of_fire[w] = w.get_shader_parameter(&"lit_tone")
	tones.mix(from, to, share)
	if _corners != null:
		_shade_corners()


## Whether the hour's picture glows (View3D: the cheap one never does).
func glows() -> bool:
	return from < 0 or _now(air, "env/glow_enabled")


## The hour's glow (but not whether there is one: glows()), haze and sun into the view's own.
func air_into(env: Environment, sun: DirectionalLight3D, dawn: bool) -> void:
	for k: String in air:
		if k.begins_with("env/") and k != "env/glow_enabled":
			env.set(k.trim_prefix("env/"), _now(air, k))
		elif k.begins_with("sun/"):
			sun.set(k.trim_prefix("sun/"), _now(air, k))
	var way: Vector3 = _now(air, "from")
	way = way.normalized()
	sun.look_at_from_position(way * 60.0, Vector3.ZERO)
	RenderingServer.global_shader_parameter_set(&"town_sun", way)
	env.fog_light_color = env.fog_light_color.lerp(DAWN, float(dawn) * 0.5)
	env.background_color = env.fog_light_color


## Lays what the flat game draws on the ground (and the ice on the water) over the land: `flat`'s pictures, on `ground`'s heights.
func lay(ground: Ground3D, flat: Flat3D) -> void:
	var known: bool = laid != null  # the land keeps its heights
	if not known:
		laid = ShaderMaterial.new()
		laid.shader = load("res://view3d/town/laid.gdshader") as Shader
		laid.set_shader_parameter(&"rim_lies", Village.layout_of(_data).land.water + Vector2.ONE * VillageLand.RIM_UP)
	laid.set_shader_parameter(&"flat_view", flat.under.get_texture())
	laid.set_shader_parameter(&"signs", flat.signs.get_texture())
	if known:
		return
	var r: Rect2i = Village.rect(_data)
	r = Rect2i(r.position * Config.TILE, r.size * Config.TILE)
	for y: int in range(r.position.y, r.end.y, SHEET):
		for x: int in range(r.position.x, r.end.x, SHEET):
			var n: MeshInstance3D = MeshInstance3D.new()
			n.mesh = ground.floor_mesh(Rect2i(x, y, SHEET, SHEET).intersection(r), SHEET_STEP, Rect2i())
			n.position = -position  # it goes by places from the map's corner
			n.material_override = laid
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(n)


## The haze and the blur behind and before the player, who stands `deep` before the camera; `mist` 0..1 brings the haze near.
func depth_into(env: Environment, cam: Camera3D, deep: float, mist: float) -> void:
	var haze: Vector2 = _now(air, "fog")
	env.fog_depth_begin = deep + haze.x * (1.0 - mist)
	env.fog_depth_end = deep + haze.y * lerpf(1.0, 0.7, mist)
	var blur: CameraAttributesPractical = cam.attributes as CameraAttributesPractical
	if blur != null:
		blur.dof_blur_far_distance = deep + FAR.x
		blur.dof_blur_near_distance = maxf(deep - NEAR.x, 0.05)


## What lies over the 3D picture, under the HUD: `layer` gets the darker corners. `env` gets the colours' table.
func finish(layer: CanvasLayer, env: Environment) -> void:
	_corners = ColorRect.new()
	_corners.set_anchors_preset(Control.PRESET_FULL_RECT)
	_corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://view3d/town/corners.gdshader") as Shader
	_corners.material = m
	layer.add_child(_corners)
	env.adjustment_enabled = true
	env.adjustment_color_correction = tones.table


func _shade_corners() -> void:
	var m: ShaderMaterial = _corners.material as ShaderMaterial
	m.set_shader_parameter(&"corner", _now(air, "pane/corner"))
	m.set_shader_parameter(&"foot", _now(air, "pane/foot"))


## With the blur or, cheaply, without it.
func set_cheap(cheap: bool, cam: Camera3D) -> void:
	if cheap:
		cam.attributes = null
	elif cam.attributes == null:
		var blur: CameraAttributesPractical = CameraAttributesPractical.new()
		blur.dof_blur_amount = BLUR
		blur.dof_blur_far_enabled = true
		blur.dof_blur_far_transition = FAR.y
		blur.dof_blur_near_enabled = true
		blur.dof_blur_near_transition = NEAR.y
		cam.attributes = blur


func _now(by: Dictionary, what: String) -> Variant:
	var three: Array = by[what]
	return mixed(three)


## What a [day, dusk, night] is now: numbers, colours and directions pass into each other, a picture or a yes and no changes half way.
func mixed(by: Array) -> Variant:
	var a: Variant = by[from]
	var b: Variant = by[to]
	if typeof(a) == typeof(b) and typeof(a) in [TYPE_FLOAT, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4, TYPE_COLOR]:
		return lerp(a, b, share)
	return b if share >= 0.5 else a


## Once a frame.
func follow(delta: float) -> void:
	_clock += delta
	RenderingServer.global_shader_parameter_set(&"town_clock", _clock)
	tones.follow()
	_look_in -= delta
	if _look_in <= 0.0 or _altar_at != _data.altar_rect:
		look()
	var fire: float = lerpf(1.0, _breath(), 0.75)
	for w: ShaderMaterial in _forge:
		w.set_shader_parameter(&"breath", _breath())
		w.set_shader_parameter(&"lit_tone", _tones_of_fire.get(w, Vector3.ZERO) * fire)
	for p: Piece in _lamps:
		if p.node.visible:
			var ph: float = p.node.position.x * 3.1 + p.node.position.z
			p.lamp.light_energy = p.bright * (1.0 + 0.045 * sin(_clock * 5.1 + ph) + 0.03 * sin(_clock * 9.7 + ph * 2.0)) * (_altar_lit if p.altar else 1.0)
	for p: Piece in _hull:
		p.node.position.y = p.home + 0.018 * sin(1.3 * _clock)
		p.node.rotation = Vector3(0.030 * sin(1.1 * _clock), 0.02 * sin(0.37 * _clock), 0.014 * sin(1.57 * _clock + 1.0))
	for i: int in range(_rising.size() - 1, -1, -1):
		var p: Piece = _rising[i]
		p.come = minf(p.come + delta / RISE_SEC, 1.0)
		p.node.position.y = p.home - RISE_FROM * pow(1.0 - p.come, 1.6)
		if p.come == 1.0:
			_rising.remove_at(i)


## How bright the forge's fire is: the bellows go slowly, the flames quickly.
func _breath() -> float:
	return 1.0 + 0.22 * sin(1.55 * _clock) + 0.13 * sin(2.75 * _clock + 1.0) + 0.07 * sin(6.3 * _clock + 0.4) * sin(0.9 * _clock)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"leaf_tint", Vector3.ONE)
	_corners = null  # another's child
	if tones != null:
		tones.leave()
