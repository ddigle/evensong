class_name Ready3D
extends Node3D
## View only: what a fight draws for the first time made the picture stand still for 0.1 to 0.2 s (the first fire on the ground, the first ring, the first who falls:
## measured on the desktop, the game new to it), for the engine gets a shader ready when something is first drawn with it. So one of each is here from a map's
## start: hidden, which is enough for the engine to get it ready on other threads. What is drawn in 2D has to be drawn for that, so it is once, in a
## picture nobody sees. The title reads the shaders (read_ahead), so the slowest part is done before a world is opened.
##
## A NEW SHADER IS ONE LINE HERE: in ON, by what it is drawn on, when it comes only as something happens; in FLAT when it is a 2D one that does; in THERE when
## the map's first picture has it, or a node that is there from then (hidden will do). test_ready3d says which is missing.
##
## The export's own way (shader_baker) is no help here (○, looked at 2027-01-01): an export without a window bakes nothing and does not say so, what Direct3D 12
## needs can be baked by an editor on Windows only, and a shader that only code loads is left out. To be looked at again when a build is made on Windows.

## What the mesh has of each corner, for the engine gets a shader ready for each such kind apart. An index, a MultiMesh or particles make no difference.
enum On {
	PLACE,  ## the place alone: Rite3D._sheet
	CLOTH,  ## and where it is on the picture: BurningGround3D.cloth, Star3D.strip, OurRings3D
	ENGINE,  ## all that PlaneMesh, QuadMesh, BoxMesh and SphereMesh have
	CARD,  ## Cards3D.unit
	BUILT,  ## CastFx.voxels and CastFx.Maker
	SOLID,  ## Solids3D.mesh
	FELLED,  ## Felled.mesh
	SPRITE,  ## Sprite3D
}
## What is drawn in 2D: the engine has a way of its own for each of these.
enum Flat {RECT, LINE, SHAPE, PICTURE_SHAPE, ARC}

const ON: Dictionary[String, Array] = {
	"res://view3d/bits.gdshader": [On.ENGINE],
	"res://view3d/burning.gdshader": [On.SOLID],
	"res://view3d/burning_ground.gdshader": [On.CLOTH],
	"res://view3d/card.gdshader": [On.CARD],
	"res://view3d/card_behind.gdshader": [On.CARD],
	"res://view3d/card_soft.gdshader": [On.CARD],
	"res://view3d/casts/beam.gdshader": [On.ENGINE],
	"res://view3d/casts/dome.gdshader": [On.ENGINE],
	"res://view3d/casts/ghost.gdshader": [On.CARD],
	"res://view3d/casts/mark.gdshader": [On.ENGINE],
	"res://view3d/casts/rose.gdshader": [On.ENGINE],
	"res://view3d/casts/rose_floor.gdshader": [On.ENGINE],
	"res://view3d/casts/solid.gdshader": [On.BUILT],
	"res://view3d/drop_glint.gdshader": [On.ENGINE],
	"res://view3d/fine_icon.gdshader": [On.SPRITE],
	"res://view3d/ghost.gdshader": [On.SOLID],
	"res://view3d/ghost_floor.gdshader": [On.ENGINE],
	"res://view3d/ghost_near.gdshader": [On.SOLID],
	"res://view3d/ghost_seen.gdshader": [On.SOLID],
	"res://view3d/ice.gdshader": [On.ENGINE],
	"res://view3d/lava_crust.gdshader": [On.CLOTH],
	"res://view3d/more_ring.gdshader": [On.CLOTH],
	"res://view3d/our_blow.gdshader": [On.CLOTH],
	"res://view3d/our_ring.gdshader": [On.CLOTH],
	"res://view3d/pool.gdshader": [On.CLOTH],
	"res://view3d/pour.gdshader": [On.ENGINE],
	"res://view3d/prints.gdshader": [On.CLOTH],
	"res://view3d/raise_light.gdshader": [On.ENGINE],
	"res://view3d/raise_ring.gdshader": [On.CLOTH],
	"res://view3d/rite.gdshader": [On.PLACE],
	"res://view3d/snare.gdshader": [On.CLOTH],
	"res://view3d/solid.gdshader": [On.FELLED],  # on SOLID it is there
	"res://view3d/speck.gdshader": [On.ENGINE],
	"res://view3d/star.gdshader": [On.CLOTH],
	"res://view3d/ward.gdshader": [On.CLOTH],
}
const FLAT: Dictionary[String, Array] = {
	"res://combat/warn_fills.gdshader": [Flat.RECT],
	"res://view3d/finer.gdshader": [Flat.RECT],
	"res://view3d/glow_mark.gdshader": [Flat.RECT],
}
const THERE: PackedStringArray = [
	"res://view3d/aim_mark.gdshader", "res://view3d/aim_mark_behind.gdshader", "res://view3d/burning_flames.gdshader", "res://view3d/crumbs.gdshader",
	"res://view3d/drip.gdshader", "res://view3d/embers.gdshader", "res://view3d/even.gdshader", "res://view3d/fine_arrow.gdshader",
	"res://view3d/fine_fire.gdshader", "res://view3d/fine_flight.gdshader", "res://view3d/fine_lie.gdshader", "res://view3d/fine_splash.gdshader", "res://view3d/fine_spilt.gdshader",
	"res://view3d/fine_under.gdshader",
	"res://view3d/fog.gdshader", "res://view3d/fog_dots.gdshader", "res://view3d/foot_shade.gdshader", "res://view3d/ground.gdshader", "res://view3d/gust.gdshader",
	"res://view3d/lens.gdshader", "res://view3d/lens_sharp.gdshader", "res://view3d/over.gdshader", "res://view3d/over_far.gdshader",
	"res://view3d/over_near.gdshader", "res://view3d/petals.gdshader", "res://view3d/rain.gdshader", "res://view3d/signs.gdshader",
	"res://view3d/splash.gdshader", "res://view3d/stuck.gdshader", "res://view3d/water.gdshader",
	"res://world/ice_flat.gdshader", "res://world/patch.gdshader", "res://world/paved_flat.gdshader", "res://world/wet_shade.gdshader", "res://world/wild_edge.gdshader",
]
## And all in these: a whole village's, a wide dungeon's.
const THERE_ALL: PackedStringArray = ["res://view3d/town/", "res://view3d/deep/"]

## For a picture without it (tools/desk-check/first_use).
static var off: bool = false
static var _meshes: Dictionary[On, Mesh] = {}

var _told: int = 0  # View3D.edges_told as these were made


## One shader a frame, from the title on. They stay (View3D.shader), and it goes on when the title is left.
static func read_ahead(tree: SceneTree) -> void:
	if off or DisplayServer.get_name() == "headless":
		return
	for path: String in ON.keys() + FLAT.keys():
		await tree.process_frame
		_read(path)
	Cards3D.clear().get_rid()
	Cards3D.through().get_rid()


## The engine begins to work on a shader once somebody has its id.
static func _read(path: String) -> Shader:
	var s: Shader = View3D.shader(path)
	s.get_rid()
	return s


func _ready() -> void:
	name = &"Ready3D"
	visible = false
	make()


## The engine has thrown away what it had ready (View3D._tell_edge: the light picture was picked): all of it once more.
func _process(_delta: float) -> void:
	if _told != View3D.edges_told:
		make()


func make() -> void:
	_told = View3D.edges_told
	for n: Node in get_children():
		n.queue_free()
	if off:
		return
	for path: String in ON.keys() + FLAT.keys():
		_read(path)  # all of them before the first is waited for
	for path: String in ON:
		for on: On in ON[path]:
			add_child(_one(_read(path), on))
	add_child(_one(Cards3D.clear(), On.CARD))
	add_child(_one(Cards3D.through(), On.CARD))
	add_child(Flats.picture())


static func _one(s: Shader, on: On) -> GeometryInstance3D:
	var out: GeometryInstance3D
	if on == On.SPRITE:
		out = Sprite3D.new()
		(out as Sprite3D).texture = PlaceholderTexture2D.new()
	else:
		out = MeshInstance3D.new()
		(out as MeshInstance3D).mesh = mesh(on)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = s
	out.material_override = m
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


static func mesh(on: On) -> Mesh:
	if not _meshes.has(on):
		_meshes[on] = QuadMesh.new() if on == On.ENGINE else Cards3D.unit() if on == On.CARD else _corner(on)
	return _meshes[on]


## One triangle that has what a mesh of kind `on` has of each corner.
static func _corner(on: On) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	if on == On.CLOTH or on == On.SOLID or on == On.FELLED:
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	if on == On.BUILT or on == On.SOLID or on == On.FELLED:
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
		a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
		a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	if on == On.FELLED:
		a[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Felled.LEAF if on == On.FELLED else 0)
	return m


## Draws with one 2D shader all that it is drawn with in the game.
class Flats:
	extends Node2D
	const SIDE: int = 8
	var what: Array = []

	## A picture of its own in which each is drawn once.
	static func picture() -> SubViewport:
		var v: SubViewport = SubViewport.new()
		v.size = Vector2i(SIDE, SIDE)
		v.disable_3d = true
		v.transparent_bg = true
		v.gui_disable_input = true
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		for path: String in FLAT:
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = View3D.shader(path)
			v.add_child(_of(m, FLAT[path]))
		v.add_child(_of(FixtureView.unshaded_material(), Flat.values()))
		v.add_child(_of(null, Flat.values()))
		return v

	static func _of(m: Material, all: Array) -> Flats:
		var f: Flats = Flats.new()
		f.material = m
		f.what = all
		return f

	func _draw() -> void:
		var three: PackedVector2Array = [Vector2.ZERO, Vector2(SIDE, 0), Vector2(0, SIDE)]
		for one: Flat in what:
			match one:
				Flat.RECT:
					draw_rect(Rect2(0, 0, SIDE, SIDE), Color.WHITE)
				Flat.LINE:
					draw_line(Vector2.ZERO, Vector2(SIDE, SIDE), Color.WHITE, 2.0)
				Flat.SHAPE:
					draw_colored_polygon(three, Color.WHITE)
				Flat.PICTURE_SHAPE:
					draw_colored_polygon(three, Color.WHITE, three)
				Flat.ARC:
					draw_arc(Vector2(SIDE, SIDE) / 2.0, SIDE / 4.0, 0.0, TAU, 8, Color.WHITE, 2.0)
