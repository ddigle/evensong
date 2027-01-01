class_name BenchTown
extends RefCounted
## --bench-parts in the river village (R112): what its picture's GPU time goes into, by what its own scene is made of (Town3D.pieces, told apart by their shaders);
## the parts BenchParts knows are not there or draw next to nothing. And --bench-without=<...>: the village without some of its savings from the start.
## A row with ~ is not off but drawn another way ("on" is as the game has it): what it "saves" below 0 is what the saving is worth.

## squares   the scene in one piece each, all plants and leaves throwing shadows (Town3D.WHOLE; only in a build that has it)
## steps     the old maps' steps (View3D.EASE_SCALES)
## shade     the sun's shadows with their soft edge on the small steps too
## blur      the blur as the engine has it (finer, a hexagon)
## corners   the darker corners laid over the whole picture
## even      the edges of the turned look's dots where they are no whole px of the window (View3D._even): smoothed as the engine does it
## folk      the trees' shade laid once more over the folk by day (Town3D._spare_folk): without it they stand in the whole of it, and that layer is not drawn
## reach     the sun's shadows for all the air before the turned look's camera (View3D._shade_reach)
const SAVINGS: PackedStringArray = ["squares", "steps", "shade", "blur", "corners", "even", "reach", "halves", "folk"]

## Shaders by the row they are weighed in; what is not here is a house or a thing of the yards.
const KINDS: Dictionary[String, Array] = {
	"ground": ["ground", "bank", "rock"],
	"water": ["water", "fall", "spout", "well", "well_foam", "spring_foam", "spring_mist", "mist", "crest", "drops", "sparkle", "ring"],
	"trees (leaves, trunks)": ["leaf", "wood"],
	"plants": ["plants", "sprigs"],
	"light in the air, glows": ["shaft", "shaft_gain", "halo", "halo_house", "halo_shed", "glow", "flame", "ember"],
	"pools of light (all over)": ["pools"],
	"shade at the feet": ["under", "contact", "foot", "rock_foot", "wedge", "shine"],
}
const HOUSES: String = "houses, yards"
const CASTERS: String = "what only throws shadows"

var _v: View3D
var _by: Dictionary[String, Array] = {}
var _hidden: Dictionary[String, Array] = {}
var _bench: BenchParts


func _init(v: View3D, bench: BenchParts) -> void:
	_v = v
	_bench = bench
	for p: Town3D.Piece in v.town.pieces:
		var g: GeometryInstance3D = p.node as GeometryInstance3D
		if g == null:
			continue
		var kind: String = kind_of(g)
		if not _by.has(kind):
			_by[kind] = []
		_by[kind].append(g)


static func kind_of(g: GeometryInstance3D) -> String:
	if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return CASTERS
	var m: ShaderMaterial = g.material_override as ShaderMaterial
	var shader: String = m.shader.resource_path.get_file().get_basename() if m != null else ""
	for kind: String in KINDS:
		if KINDS[kind].has(shader):
			return kind
	return HOUSES


func rows() -> Dictionary[String, Callable]:
	var root: Window = _v.get_window()
	var scale: float = root.scaling_3d_scale
	var out: Dictionary[String, Callable] = {"nothing": func(_on: bool) -> void: pass}
	for kind: String in _by:
		out[kind] = func(on: bool) -> void: _show(kind, _by[kind], on)
	var t: Town3D = _v.town
	var lamps: Array = t.pieces.filter(func(p: Town3D.Piece) -> bool: return p.lamp != null).map(func(p: Town3D.Piece) -> Node3D: return p.node)
	var laid: Array = t.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and (n as MeshInstance3D).material_override == t.laid)
	out["the village's lamps"] = func(on: bool) -> void: _show("lamps", lamps, on)
	out["what the flat game lays"] = func(on: bool) -> void: _show("laid", laid, on)
	out["cards (people)"] = func(on: bool) -> void: _v.cards.visible = on
	out["darker corners"] = func(on: bool) -> void: _show("corners", [t._corners], on)
	if _v.env.glow_enabled:
		out["glow"] = func(on: bool) -> void: _v.env.glow_enabled = on
	if _v.cam.attributes != null:
		var soft: CameraAttributes = _v.cam.attributes
		out["blur"] = func(on: bool) -> void: _v.cam.attributes = soft if on else null
		out["~blur, as the engine has it"] = func(on: bool) -> void: View3D.set_ways(true, on)
	if View3D.plain_shade():
		out["~shadows, soft edge"] = func(on: bool) -> void: View3D.set_ways(on, true)
	else:
		out["the shadows' soft edge"] = func(on: bool) -> void: View3D.set_kinds(not on)
	out["~ground, all of it all over"] = func(on: bool) -> void: _ground(on)
	out["sun shadow"] = func(on: bool) -> void: _v.sun.shadow_enabled = on
	if MapCam.now.dotted:  # its size goes by its dots, frame by frame
		out["~sun shadow, all before it"] = func(on: bool) -> void: View3D.wide_shade = not on
		out["~sun shadow, half as fine"] = func(on: bool) -> void: _coarse_shade(on)
		var larger: float = MapCam.larger
		if larger == 1.0:
			out["dots an eighth larger, even"] = func(on: bool) -> void: MapCam.larger = larger if on else MapCam.LARGER
		return out
	out["scale x0.8"] = func(on: bool) -> void: root.scaling_3d_scale = scale if on else scale * 0.8
	out["scale x0.25 (left: the rest)"] = func(on: bool) -> void: root.scaling_3d_scale = scale if on else scale * 0.25
	return out


func _coarse_shade(on: bool) -> void:
	var size: int = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")
	var small: bool = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits")
	RenderingServer.directional_shadow_atlas_set_size(size if on else size / 2, small)


## Hides `nodes`, or shows again those of them that were seen.
func _show(name: String, nodes: Array, on: bool) -> void:
	if not on:
		_hidden[name] = nodes.filter(func(n: Node) -> bool: return n.get(&"visible"))
	for n: Node in _hidden[name]:
		n.set(&"visible", on)


## The ground's shader with the work of its edges everywhere, as it was.
func _ground(on: bool) -> void:
	var known: Dictionary[ShaderMaterial, bool] = {}
	for g: GeometryInstance3D in _by["ground"]:
		var m: ShaderMaterial = g.material_override as ShaderMaterial
		if not known.has(m) and (not on or _bench._was.has(m)) and (on or m.shader.resource_path.ends_with("/ground.gdshader")):
			known[m] = true
			_bench._other(m, "EDGE = 0.5", "EDGE = 1e9", on)
