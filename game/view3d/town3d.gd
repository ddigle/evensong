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
const SCENE: String = Config.RIVER_TOWN
## The same before tools/thin_town.gd cut it into squares, if a test build has it (--bench-without=squares).
const WHOLE: String = FOLDER + "town_whole.scn"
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
## PROVISIONAL (by eye): the wood behind the village goes once the player is so near the edge (units from the altar's middle, to the north), for behind it the
## land is open, or outside the village's other sides: within so long (seconds), wherever he then stands (half gone it was dots hanging in the haze). It is
## back once he is so far on the inner side again (units). The line lies between the third and the fourth row from the north one can stand on: before the fall
## the wood is the picture's background.
const AWAY: float = -14.3
const AWAY_SEC: float = 0.5
const AWAY_BACK: float = 1.0
## PROVISIONAL (by eye): past the village's north edge the wood along it, on the village's own land, goes too (far.gdshaderinc's `north`), within so long
## (seconds); it is back once he is so far inside the edge again (units), so that a walk along it does not make it flicker.
const NORTH_SEC: float = 0.3
const NORTH_BACK: float = 1.0
## PROVISIONAL (by eye): the open land's yellow greens under the village's colours, so that it is one land with it.
const LEAF: Vector3 = Vector3(0.25, 0.98, 0.74)
const DAWN: Color = Color(0.80, 0.76, 0.84)
## PROVISIONAL (by eye): the light on the edges of leaves at night, by its names in their shaders. The scene's own is still the low sun's yellow, with which
## the treetops stood lime green in the moonlight.
const MOON: Dictionary[String, Vector3] = {"rim": Vector3(0.14, 0.45, 0.58), "crown_rim": Vector3(0.16, 0.55, 0.45), "moon_edge": Vector3(0.14, 0.34, 0.26)}
const GROWS: PackedStringArray = ["leaf.gdshader", "plants.gdshader", "sprigs.gdshader"]
## So much more of the light do people, beasts and things take by day (card.gdshader's folk_lift), and no more than they get at dusk and at night: the day's sun
## and sky are weighed for the village's own shaders, and white cloth had 0.6 of its paint in the sun, 0.4 under a tree. PROVISIONAL: as bright as what three
## chose blind on 12-30, which was 1.5 with a card's own shadow on it (card.gdshader's BEHIND): without that shadow 1.3 is, over nine places in sun and shade.
const DAY_LIFT: float = 1.3
## The things of their own way (metadata "of").
## How far from the camera the sun's shadows are drawn: where the picture is of whole dots View3D says it for every picture (_on_dots), and its camera stands farther off than the scene's own
## does. Told once more with the hour, there was no shade at all in every picture of a new tick from the dusk's first to its last, and at dawn: it flickered.
const SHADE_FAR: Array[String] = ["sun/directional_shadow_max_distance", "sun/directional_shadow_fade_start"]
const ALTAR: String = "altar_altar"
const FORGE: String = "build_ev_forge"
const BOAT: String = "yard_boat"
## The old scarecrow stands in the wheat ("of"), a mesh of its own, so near to the farmer's VillageTales.RIVER_AT (its nodes' numbers are new ones in each scene).
const WHEAT: String = "yard_wheat"
const SCARECROW_NEAR: float = 0.05
## So near to LampEvening.RIVER_AT is the light of that lamp (units).
const POST_NEAR: float = 0.1
## What burns: a shader's file.
const FIRES: PackedStringArray = ["flame.gdshader", "glow.gdshader"]
## The soft light in the air about each lamp (one square each in one mesh, told in pictures of the old look: some lie beside their lamp, one hung far before the
## chapel's door that it was seen at). So near is the light it belongs to, so far before that it stands (units), and where the door's is from and to.
const AIR: String = "shaft.gdshader"
const AIR_NEAR: float = 0.75
const AIR_BEFORE: float = 0.3
## What such a light is told to be from then on (1: any lamp's, air.gdshaderinc): it leaves out what is as deep as its lamp (shaft.gdshader).
const AIR_LAMP: float = 0.9
const AIR_BELOW: float = 1.25  # a little longer downward, as told
const AIR_OF_DOOR: Array[Vector3] = [Vector3(2.26, 1.22, -1.94), Vector3(2.26, 1.2, -5.0)]
## The lamps' halos, one square each in few meshes; and the dark box before a lamp's glass that is out: a little larger than that (units; by eye).
const HALOS: String = "halos.gdshader"
## What leaves a warning on the ground in sight (told.gdshaderinc): the low plants, the grass between the stones, and the shade of the trees.
const TOLD: Array[String] = [BEDS, "tuft.gdshader", "sprigs.gdshader", POOLS]
const POOLS: String = "pools.gdshader"
## The shade at the feet of houses, things and stones: what darkens the ground lies under the fog, as the figures' own does (FootShade3D).
const FEET: Array[String] = ["foot.gdshader", "under.gdshader", "rock_foot.gdshader"]
const BEDS: String = "plants.gdshader"
## How high the land is: told.gdshaderinc's names, and POOLS's.
const TOLD_LAND: Dictionary[StringName, StringName] = {&"told_land": &"ground", &"told_box": &"box", &"told_hill": &"hill"}
const GLASS: Vector3 = Vector3(0.255, 0.30, 0.255)
const GLASS_OUT: Color = Color(0.075, 0.065, 0.08)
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
## Through a camera of whole dots each is a lamp in a cup (Flames3D) and stands on the stone: the first's foot, by that front's edge (the top is 0.95 to 0.98 up
## there, and ends at 0.34).
const CUP_FROM: Vector3 = Vector3(-0.72, 0.97, 0.3)
## The corners' band has so many parts (a multiple of 8: it reaches the picture's four), and corners.gdshader's lower edge begins here.
const RING: int = 40
const FOOT_FROM: float = 0.88
## PROVISIONAL (by the desktop's first frames): so many of its things come into a new picture in each frame, for the graphics card has to get
## each one's shaders ready then; the picture is dark meanwhile.
const UNVEIL: int = 40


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
	var burns: float = 1.0  # one of the village's lamps, on their evening (show_lamps)
	var stands: bool = true
	var home: float = 0.0
	var place: Vector3 = Vector3.ZERO  # in the scene
	var come: float = 1.0  # how far it has come up


## Which two looks (0 day, 1 dusk, 2 night) are mixed now, and how much of the second.
var from: int = -1
var to: int = 0
var share: float = 0.0
## The scene's look of the air by the hour.
var air: Dictionary = {}
var tones: TownTones3D
var pieces: Array[Piece] = []
## Null: a build without its pictures.
var tower: Tower3D
## The altar is this scene's (Solids3D draws none): in its place, and through a camera of whole dots wherever it was carried (AltarMove), `altar_off` from there.
var altar_here: bool = false
var altar_off: Vector3 = Vector3.ZERO
var _ground: Ground3D
## The scene's old scarecrow (null: not found), and whether the farmer's new one stands in its place (VillageView): it is not drawn then.
var scarecrow: Piece
var scarecrow_new: Callable = Callable()
var _scarecrow_gone: bool = false
static var _pools_on_folk: Shader
## Of TOLD, its materials (Flat3D.tell_signs).
var told: Array[ShaderMaterial] = []
## Of its low plants: what gives way to who walks there.
var beds: Array[ShaderMaterial] = []
## What lies on its land (laid.gdshader).
var laid: ShaderMaterial
## Where rain may stand on it, and where it is paved (Puddles.bars).
var bars: Image
var _data: WorldData
var _tier: int = -1
var _raised: Dictionary[StringName, bool] = {}
var roofs: int = 0  ## the buildings of Roofs.AT that stand, a bit each; but for the tower
var _altar_lit: float = -1.0
var _mats: Array[ShaderMaterial] = []
var _forge: Array[ShaderMaterial] = []
var _tones_of_fire: Dictionary[ShaderMaterial, Vector3] = {}
var _lamps: Array[Piece] = []
## The village's own lamps by LampEvening's numbers, how bright they burn beside the hour's own (empty: as ever), the halos' materials, and what stands dark
## before the glass of one that is out.
var _posts: Array[Array] = []
var _burning: PackedFloat32Array = []
var _halos: Array[ShaderMaterial] = []
var _dark: Array[MeshInstance3D] = []
var _hull: Array[Piece] = []  # the boat's
var _rising: Array[Piece] = []
var _far: Array[Node3D] = []  # the wood behind the village
var _far_mats: Array[ShaderMaterial] = []
var _is_away: bool = false
var _away: float = -1.0  # -1: not looked at yet, then there is nothing to fade
var _past_north: bool = false
var _north: float = -1.0  # -1: not looked at yet, then there is nothing to fade
var _altar_at: Rect2i = Rect2i()
var _clock: float = 0.0
var _look_in: float = 0.0
var _corners: Control
var _scene: Node3D
var _unveiled: int = 0  # so many of `pieces` are in the picture
static var _asked: String = ""  # the scene that is read on another thread
static var _heights: int = -1  # the task that works out its land's heights (VillageLand.work_out)


## The scene is there (it is not in a build without the art: the village is drawn plain then).
static func is_drawn(kind: int) -> bool:
	return kind == Village.Kind.RIVER and ResourceLoader.exists(SCENE)


## Whether there is nothing to wait for before `data` is shown; else the village's scene is asked for and comes on another thread. Where frames
## are counted nothing waits: setup() reads it.
static func is_read(data: WorldData) -> bool:
	if data.map_id != Config.MAP_SURFACE or not is_drawn(Village.kind_of(data)):
		return true
	return not ask() or _has_come()


static func _has_come() -> bool:
	if _heights >= 0 and WorkerThreadPool.is_task_completed(_heights):
		WorkerThreadPool.wait_for_task_completion(_heights)
		_heights = -1
	return _heights < 0 and ResourceLoader.load_threaded_get_status(_asked) != ResourceLoader.THREAD_LOAD_IN_PROGRESS


## Has the scene read on another thread, before anyone needs it (the start menu does, for the worlds to come); false: there is no need, or no way.
static func ask() -> bool:
	if not _asked.is_empty():
		return true
	if _counts_frames() or not ResourceLoader.exists(scene_file()):
		return false
	if ResourceLoader.load_threaded_request(scene_file(), "", true) == OK:
		_asked = scene_file()
		var l: Village.Layout = Village.layout(Village.Kind.RIVER)
		_heights = WorkerThreadPool.add_task(l.land.work_out.bind(Vector2(l.size * Config.TILE)))
	return not _asked.is_empty()


## The world that was picked has another village: what ask() had read goes, as soon as it is there.
static func let_go() -> void:
	while not _asked.is_empty() and not _has_come():
		await (Engine.get_main_loop() as SceneTree).process_frame
	if not _asked.is_empty():
		_read()


static func scene_file() -> String:
	return WHOLE if CliOptions.current().bench_without.has("squares") and ResourceLoader.exists(WHOLE) else SCENE


static func _read() -> PackedScene:
	var file: String = _asked
	_asked = ""
	return (ResourceLoader.load_threaded_get(file) if not file.is_empty() else load(scene_file())) as PackedScene


## The altar's middle in `data`'s village (units from the map's corner): the middle of the scene, and of the 3D world while it is drawn.
static func middle_of(data: WorldData) -> Vector3:
	var at: Vector2 = Vector2(Village.origin_of(data)) + Village.layout_of(data).land.middle + Vector2(0.5, 0.5)
	return Vector3(at.x, 0.0, at.y / Ground3D.A)


## Of FEET: under the fog, where one sheet of it lies over the whole picture.
static func _lay_low(g: GeometryInstance3D) -> void:
	var m: ShaderMaterial = g.material_override as ShaderMaterial
	if MapCam.now.dotted and m != null and m.shader.resource_path.get_file() in FEET:
		g.sorting_offset = FootShade3D.BEFORE_FOG


## Lays it on the village of `data`.
func setup(data: WorldData) -> void:
	name = &"Town3D"
	_data = data
	position = middle_of(data)
	var scene: Node3D = _read().instantiate() as Node3D
	_scene = scene
	add_child(scene)
	air = scene.get_meta(&"hours")
	tones = TownTones3D.new(FOLDER)
	var known: Dictionary[Material, bool] = {}
	var shade: ShaderMaterial = ShaderMaterial.new()
	shade.shader = preload("res://view3d/town/trunk_shadow.gdshader")
	var land: ShaderMaterial = null
	for n: Node3D in scene.get_children() as Array[Node]:
		var p: Piece = _piece(n)
		pieces.append(p)
		if p.lamp != null:
			_lamps.append(p)
			_know_post(p)
		var g: GeometryInstance3D = n as GeometryInstance3D
		if n.has_meta(&"far"):
			_far.append(n)
		if g != null and g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and g.material_override is BaseMaterial3D:
			g.material_override = shade
		if g == null or g.material_override == null:
			continue
		_lay_low(g)
		if known.has(g.material_override):
			continue
		known[g.material_override] = true
		var m: ShaderMaterial = g.material_override as ShaderMaterial
		if m != null and m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u["name"] == "away"):
			_far_mats.append(m)
		if m != null and m.shader.resource_path.get_file() in TOLD:
			told.append(m)
			if m.shader.resource_path.get_file() == BEDS:
				beds.append(m)
			if m.shader.resource_path.get_file() == POOLS:
				land = m
		if m != null and m.shader.resource_path.get_file() == HALOS:
			_halos.append(m)
		if m != null and m.has_meta(&"hours"):
			_mats.append(m)
			var by: Dictionary = m.get_meta(&"hours")
			if m.shader.resource_path.get_file() in GROWS:
				_moonlit(by)
			if str(n.get_meta(&"of", "")) == FORGE and by.has("lit_tone"):
				_forge.append(m)
	for m: ShaderMaterial in told if land != null else [] as Array[ShaderMaterial]:  # they ask how high the land is as the shade does
		for what: StringName in TOLD_LAND:
			if land.get_shader_parameter(TOLD_LAND[what]) != null:
				m.set_shader_parameter(what, land.get_shader_parameter(TOLD_LAND[what]))
	if land != null and MapCam.now.dotted and not CliOptions.current().bench_without.has("folk"):
		_spare_folk(land)
	if MapCam.now.turns != 0:
		_hang_air()
	if Tower3D.is_there():
		wear(load(Tower3D.SCENE) as PackedScene)
	print("EVENSONG_TOWN scarecrow %s" % (scarecrow.node.name if scarecrow != null else &"not found"))
	_unveiled = pieces.size()
	if not _counts_frames():
		_unveiled = 0
		for k: int in range(pieces.size() - 1, -1, -1):
			pieces[k].node.owner = null
			scene.remove_child(pieces[k].node)


## The trees' shade (`pools`) is laid over the finished picture, the folk in it too, on top of the sun's shadow: laid once more where their cards' mark is
## (Cards3D.marking), it gives them back as much of it as they keep of the sun (View3D.SPARED).
func _spare_folk(pools: ShaderMaterial) -> void:
	if _pools_on_folk == null:
		_pools_on_folk = Shader.new()
		_pools_on_folk.code = pools.shader.code.replace("shader_type spatial;", "shader_type spatial;\nstencil_mode read, compare_equal, 2;\n#define ON_FOLK").replace(
			"#include \"", "#include \"res://view3d/town/")
	var on: ShaderMaterial = pools.duplicate() as ShaderMaterial
	on.shader = _pools_on_folk
	pools.next_pass = on
	for all: Array[ShaderMaterial] in [_mats, _far_mats, told] as Array[Array]:
		if all.has(pools):
			all.append(on)
	if pools.has_meta(&"hours"):
		on.set_meta(&"hours", pools.get_meta(&"hours"))


## The light in the air of every lamp, as the turned look has it.
func _hang_air() -> void:
	var lights: PackedVector3Array = []
	for p: Piece in _lamps:
		lights.append(p.lamp.position)
	var hung: Dictionary[Mesh, ArrayMesh] = {}
	for p: Piece in pieces:
		var g: MeshInstance3D = p.node as MeshInstance3D
		var m: ShaderMaterial = g.material_override as ShaderMaterial if g != null else null
		if m == null or m.shader.resource_path.get_file() != AIR:
			continue
		if not hung.has(g.mesh):
			hung[g.mesh] = air_about(g.mesh, lights, MapCam.now)
		g.mesh = hung[g.mesh]


## `mesh` (air.gdshaderinc says what its vertices tell) with the light of each lamp round the one of `lights` it belongs to, before `cam`; what belongs to no
## single lamp (the altar's, the gate's, the forge's), the shafts and their dust stay as they are.
static func air_about(mesh: Mesh, lights: PackedVector3Array, cam: MapCam) -> ArrayMesh:
	var all: Array = mesh.surface_get_arrays(0)
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var told: PackedColorArray = all[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = all[Mesh.ARRAY_TEX_UV]
	var by: PackedInt32Array = all[Mesh.ARRAY_INDEX]
	var out: PackedVector3Array = at.duplicate()
	var tells: PackedColorArray = told.duplicate()
	var back: Vector3 = cam.back()
	var right: Vector3 = cam.turned(Vector3.RIGHT)
	var up: Vector3 = back.cross(right)
	for t: int in range(0, by.size(), 3):
		var i: int = by[t]
		var a: Vector2 = uv[by[t + 1]] - uv[i]
		var b: Vector2 = uv[by[t + 2]] - uv[i]
		var area: float = a.cross(b)
		if told[i].g < 0.75 or absf(area) < 0.001:
			continue
		var to_a: Vector3 = at[by[t + 1]] - at[i]
		var to_b: Vector3 = at[by[t + 2]] - at[i]
		var across: Vector3 = (to_a * b.y - to_b * a.y) / area
		var along: Vector3 = (to_b * a.x - to_a * b.x) / area
		var home: Vector3 = _home_of(at[i] - across * uv[i].x - along * uv[i].y, lights)
		if home == Vector3.INF:
			continue
		home += back * AIR_BEFORE
		for k: int in 3:
			var q: Vector2 = uv[by[t + k]]
			tells[by[t + k]].g = AIR_LAMP
			out[by[t + k]] = home + (right * q.x + up * q.y * (1.0 if q.y > 0.0 else AIR_BELOW)) * across.length()
	all[Mesh.ARRAY_VERTEX] = out
	all[Mesh.ARRAY_COLOR] = tells
	var hung: ArrayMesh = ArrayMesh.new()
	hung.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return hung


## Where the lamp is whose light in the air was told at `at` (INF: there is none).
static func _home_of(at: Vector3, lights: PackedVector3Array) -> Vector3:
	if at.distance_to(AIR_OF_DOOR[0]) < 0.1:
		return AIR_OF_DOOR[1]
	var home: Vector3 = Vector3.INF
	var near: float = AIR_NEAR
	for l: Vector3 in lights:
		if l.distance_to(at) < near:
			near = l.distance_to(at)
			home = l
	return home


## Lays MOON on the nights of a material's hours `by`.
static func _moonlit(by: Dictionary) -> void:
	for what: String in MOON:
		if by.has(what):
			var three: Array = by[what]
			by[what] = [three[0], three[1], MOON[what]]


## Lets some more of a new village into the picture, once a frame; whether some is still missing.
func unveil() -> bool:
	if _unveiled >= pieces.size():
		return false
	var till: int = mini(_unveiled + UNVEIL, pieces.size())
	for i: int in range(_unveiled, till):
		_scene.add_child(pieces[i].node)
	_unveiled = till
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for i: int in range(_unveiled, pieces.size()):
			pieces[i].node.free()


## Where frames are counted (no window, a screenshot, a film) nothing comes by and by.
static func _counts_frames() -> bool:
	return DisplayServer.get_name() == "headless" or not CliOptions.current().screenshot.is_empty() or not Engine.get_write_movie_path().is_empty()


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
	_north = -1.0
	_altar_lit = -1.0
	for p: Piece in _rising:
		p.node.position.y = p.home
	_rising.clear()
	look(true)


## The bell tower in the village's own pictures.
func wear(scene_of_it: PackedScene) -> void:
	tower = Tower3D.new()
	tower.setup(scene_of_it)
	for m: ShaderMaterial in _mats:
		if m.shader.resource_path.get_file() == BEDS:
			tower.plants.append(m)
	add_child(tower)
	_mats.append_array(tower.by_hour())


func _piece(n: Node3D) -> Piece:
	var p: Piece = Piece.new()
	p.node = n
	p.levels = n.get_meta(&"levels", 7)
	p.home = n.position.y
	p.place = n.position
	var of: String = n.get_meta(&"of", "")
	p.altar = of == ALTAR
	if p.levels != 7 and n.has_meta(&"at"):
		var at: Vector3 = n.get_meta(&"at")
		p.plot = _plot_at(Vector2(at.x, at.z))
	if n.has_meta(&"hours"):
		p.hours = n.get_meta(&"hours")
	p.lamp = n as OmniLight3D
	p.bright = p.lamp.light_energy if p.lamp != null else 0.0
	if of == WHEAT and n is MeshInstance3D and Vector2(n.position.x, n.position.z).distance_to(VillageTales.RIVER_AT[&"farmer"]) < SCARECROW_NEAR:
		scarecrow = p
	var g: GeometryInstance3D = n as GeometryInstance3D
	var m: ShaderMaterial = g.material_override as ShaderMaterial if g != null else null
	var shader: String = m.shader.resource_path.get_file() if m != null else ""
	p.fire = p.altar and (p.lamp != null or FIRES.has(shader))
	if of == BOAT and shader != "ring.gdshader":  # the rings lie on the water
		_hull.append(p)
	return p


## The same with the tower, once it is under its roof.
func roofs_now() -> int:
	return roofs | (1 << Roofs.TOWER if tower != null and tower.at >= Tower3D.ROOFED else 0)


## Whether one whose feet are at `at` (the scene's own units) is behind something that stands now (Roofs).
func hides(at: Vector3) -> bool:
	return Roofs.behind(at, roofs_now()) > Roofs.HIDES or Roofs.behind_post(at, _tier) > Roofs.HIDES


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
	roofs = Roofs.standing(_data)
	_altar_at = _data.altar_rect
	var here: bool = _altar_at.has_area() and _altar_at.position == Village.origin_of(_data) + l.altar
	var off: Vector3 = Vector3.ZERO
	if _altar_at.has_area() and not here and _ground != null and MapCam.now.dotted:
		here = true
		off = _ground.rest(_data.altar_center_px()) - position
	changed = changed or altar_here != here or altar_off != off
	altar_here = here
	altar_off = off
	var gone: bool = _gone_scarecrow()
	changed = changed or gone != _scarecrow_gone
	_scarecrow_gone = gone
	if not changed:
		return
	for p: Piece in pieces:
		var was: bool = p.stands
		p.stands = _due(p)
		if p.stands and not was and not at_once and not p.plot.is_empty() and p.lamp == null:
			p.come = 0.0
			_rising.append(p)
		if p.altar:
			p.node.position = p.place + altar_off
		_show(p)


func _gone_scarecrow() -> bool:
	return scarecrow_new.is_valid() and scarecrow_new.call()


func _due(p: Piece) -> bool:
	if p == scarecrow and _scarecrow_gone:
		return false
	if p.altar and not altar_here:
		return false
	if p.plot.is_empty():
		return p.levels & (1 << _tier) != 0
	return _raised[p.plot]


func _show(p: Piece) -> void:
	p.node.visible = p.stands and p.lit and (not p.fire or _altar_lit > 0.0)


## The player's feet are at `at` (units from the map's corner); `delta`: seconds since the last look.
func seen_from(at: Vector3, delta: float) -> void:
	var p: Vector2 = Vector2(at.x - position.x, at.z - position.z)
	var r: Rect2i = Village.rect(_data)
	var out: float = maxf(maxf(r.position.x - at.x, at.x - r.end.x), at.z - r.end.y / Ground3D.A)
	var edge: float = r.position.y / Ground3D.A
	_past_north = at.z < edge + (NORTH_BACK if _past_north and _north >= 0.0 else 0.0)
	var goal: float = 1.0 if _past_north else 0.0
	if _north != goal:
		_north = goal if _north < 0.0 else move_toward(_north, goal, delta / NORTH_SEC)
		for m: ShaderMaterial in _far_mats:
			m.set_shader_parameter(&"north", _north)
	var back: float = AWAY_BACK if _is_away and _away >= 0.0 else 0.0
	_is_away = p.y < AWAY + back or out > -back
	goal = 1.0 if _is_away else 0.0
	if _away == goal:
		return
	var k: float = goal if _away < 0.0 else move_toward(_away, goal, delta / AWAY_SEC)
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


## The scene's own altar of tier `tier`, as what it will be elsewhere is drawn (Ghost3D): its mesh, whose corners' colours are twice as dark as another
## solid's, and its picture; empty: there is none.
func altar_model(tier: int) -> Array:
	for p: Piece in pieces:
		var m: MeshInstance3D = p.node as MeshInstance3D if p.altar and p.levels & (1 << tier) != 0 else null
		var look: ShaderMaterial = m.material_override as ShaderMaterial if m != null else null
		if look != null and look.shader.resource_path.get_file() == "altar.gdshader" and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			var atlas: Texture2D = look.get_shader_parameter(&"atlas")
			return [m.mesh, atlas]
	return []


## Where the altar's lamp `i` shows how the prayer goes (units from the map's corner).
func lamp_at(i: int) -> Vector3:
	return position + altar_off + (CUP_FROM if Flames3D.draws() else LAMP_FROM) + Vector3(LAMP_STEP * i, 0.0, 0.0)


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
		_to_hour(p)
	for w: ShaderMaterial in _forge:
		_tones_of_fire[w] = w.get_shader_parameter(&"lit_tone")
	tones.mix(from, to, share)
	if _corners != null:
		_shade_corners()


func _to_hour(p: Piece) -> void:
	for what: String in p.hours:
		if what == "visible":
			p.lit = _now(p.hours, what)
			_show(p)
		else:
			p.node.set(what, _now(p.hours, what))
	if p.lamp != null:
		if p.hours.has("light_energy"):  # else what it has now is no strength of its own: it flickers, or is out
			p.bright = p.lamp.light_energy
		p.lamp.light_energy = p.bright * _share(p)  # this very frame is drawn with it (View3D: follow comes before)


## Whether the hour's picture glows (View3D: the cheap one never does).
func glows() -> bool:
	return from < 0 or _now(air, "env/glow_enabled")


## The hour's glow (but not whether there is one: glows()), haze and sun into the view's own.
func air_into(env: Environment, sun: DirectionalLight3D, dawn: bool) -> void:
	for k: String in air:
		if k.begins_with("env/") and k != "env/glow_enabled":
			env.set(k.trim_prefix("env/"), _now(air, k))
		elif k.begins_with("sun/") and not (k in SHADE_FAR and MapCam.now.dotted):
			sun.set(k.trim_prefix("sun/"), _now(air, k))
	var way: Vector3 = _now(air, "from")
	way = way.normalized()
	sun.look_at_from_position(way * 60.0, Vector3.ZERO)
	RenderingServer.global_shader_parameter_set(&"town_sun", way)
	env.fog_light_color = env.fog_light_color.lerp(DAWN, float(dawn) * 0.5)
	env.background_color = env.fog_light_color


## Lays what the flat game draws on the ground (and the ice on the water) over the land: `flat`'s pictures, on `ground`'s heights.
func lay(ground: Ground3D, flat: Flat3D, builds: BuildView, fields: FieldView) -> void:
	_ground = ground
	look(true)
	var known: bool = laid != null  # the land keeps its heights
	if not known:
		laid = ShaderMaterial.new()
		laid.shader = View3D.shader("res://view3d/town/laid.gdshader")
		laid.render_priority = -1  # on the ground itself: under the feet's shade (FootShade3D) and all else one looks through
		var ends: ShaderMaterial = ShaderMaterial.new()
		ends.shader = View3D.shader("res://view3d/town/zone_rim.gdshader")
		ends.render_priority = -2  # lights the land, not what lies on it
		laid.next_pass = ends
		for m: ShaderMaterial in [laid, ends] as Array[ShaderMaterial]:
			m.set_shader_parameter(&"rim_lies", Village.layout_of(_data).land.water + Vector2.ONE * VillageLand.RIM_UP)
		bars = Puddles.bars(_data)
		laid.set_shader_parameter(&"bars", ImageTexture.create_from_image(bars))
		var whole: Rect2 = Rect2(Village.rect(_data))
		laid.set_shader_parameter(&"bars_at", Vector4(whole.position.x, whole.position.y, whole.size.x, whole.size.y) * Config.TILE)
	laid.set_shader_parameter(&"flat_view", flat.under.get_texture())
	flat.lend_signs(laid)
	flat.lend_ash(laid, builds, fields)
	laid.set_shader_parameter(&"veins", View3D.ASH_VEINS)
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


## Its beds give way to who walks through them (`feet`: Decor3D.feet), where the picture is drawn in dots.
func tread(feet: PackedVector4Array, many: int) -> void:
	for m: ShaderMaterial in beds:
		m.set_shader_parameter(&"trod_n", many if MapCam.now.dotted else 0)
		if MapCam.now.dotted:
			m.set_shader_parameter(&"trod_by", feet)


## The haze and the blur behind and before the player, who stands `deep` before the camera; `mist` 0..1 brings the haze near.
func depth_into(env: Environment, cam: Camera3D, deep: float, mist: float) -> void:
	var haze: Vector2 = _now(air, "fog")
	env.fog_depth_begin = deep + haze.x * (1.0 - mist)
	env.fog_depth_end = deep + haze.y * lerpf(1.0, 0.7, mist)
	if laid != null:
		laid.set_shader_parameter(&"haze_of", Color(env.fog_light_color, env.fog_light_energy))
		laid.set_shader_parameter(&"haze_at", Vector4(env.fog_depth_begin, env.fog_depth_end, env.fog_depth_curve, env.fog_density))
	var blur: CameraAttributesPractical = cam.attributes as CameraAttributesPractical
	if blur != null:
		blur.dof_blur_far_distance = deep + FAR.x
		blur.dof_blur_near_distance = maxf(deep - NEAR.x, 0.05)


## What lies over the 3D picture, under the HUD: `layer` gets the darker corners. `env` gets the colours' table.
func finish(layer: CanvasLayer, env: Environment) -> void:
	_corners = Control.new()
	_corners.set_anchors_preset(Control.PRESET_FULL_RECT)
	_corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corners.draw.connect(_draw_corners.bind(_corners))
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader("res://view3d/town/corners.gdshader")
	_corners.material = m
	layer.add_child(_corners)
	env.adjustment_enabled = true
	env.adjustment_color_correction = tones.table


## Only where they are darker, not the middle, which the graphics card would write anew for nothing.
func _draw_corners(on: Control) -> void:
	var tone: Vector3 = _now(air, "pane/corner")
	var foot: float = _now(air, "pane/foot")
	var points: PackedVector2Array = ring(tone.x, foot)
	var index: PackedInt32Array = []
	for i: int in range(0, points.size() - 2, 2):
		index.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
	for i: int in points.size():
		points[i] *= on.size
	var white: PackedColorArray = []
	white.resize(points.size())
	white.fill(Color.WHITE)
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), index, points, white)


## A band from the picture's edge in to where corners.gdshader begins (`from`: 1 = the corner; `foot`: how dark the lower edge is), outer and inner points by turns
## (0 .. 1 of the picture).
static func ring(from: float, foot: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var into: float = clampf(from * sqrt(0.5), 0.0, 0.5)
	if CliOptions.current().bench_without.has("corners"):
		into = 0.0
	for i: int in RING + 1:
		var way: Vector2 = Vector2.from_angle(TAU * i / RING)
		var inner: Vector2 = Vector2(0.5, 0.5) + way * into
		if foot > 0.0:
			inner.y = minf(inner.y, FOOT_FROM)
		out.append(Vector2(0.5, 0.5) + way * 0.5 / maxf(absf(way.x), absf(way.y)))
		out.append(inner)
	return out


func _shade_corners() -> void:
	var m: ShaderMaterial = _corners.material as ShaderMaterial
	m.set_shader_parameter(&"corner", _now(air, "pane/corner"))
	m.set_shader_parameter(&"foot", _now(air, "pane/foot"))
	_corners.queue_redraw()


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


## card.gdshader's folk_lift at this hour (DAY_LIFT).
func lift() -> float:
	return mixed([DAY_LIFT, 1.0, 1.0])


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


## The altar was taken up or set down: known before Solids3D asks whose it is, or both would stand there for a frame or two.
func mind_altar() -> void:
	if _altar_at != _data.altar_rect:
		look()


## Once a frame.
func follow(delta: float) -> void:
	_clock += delta
	RenderingServer.global_shader_parameter_set(&"town_clock", _clock)
	tones.follow()
	_look_in -= delta
	if _look_in <= 0.0 or _altar_at != _data.altar_rect or _gone_scarecrow() != _scarecrow_gone:
		look()
	var fire: float = lerpf(1.0, _breath(), 0.75)
	for w: ShaderMaterial in _forge:
		w.set_shader_parameter(&"breath", _breath())
		w.set_shader_parameter(&"lit_tone", _tones_of_fire.get(w, Vector3.ZERO) * fire)
	for p: Piece in _lamps:
		if p.node.visible:
			var ph: float = p.node.position.x * 3.1 + p.node.position.z
			p.lamp.light_energy = p.bright * (1.0 + 0.045 * sin(_clock * 5.1 + ph) + 0.03 * sin(_clock * 9.7 + ph * 2.0)) * _share(p)
	for p: Piece in _hull:
		p.node.position.y = p.home + 0.018 * sin(1.3 * _clock)
		p.node.rotation = Vector3(0.030 * sin(1.1 * _clock), 0.02 * sin(0.37 * _clock), 0.014 * sin(1.57 * _clock + 1.0))
	for i: int in range(_rising.size() - 1, -1, -1):
		var p: Piece = _rising[i]
		p.come = minf(p.come + delta / RISE_SEC, 1.0)
		p.node.position.y = p.home - RISE_FROM * pow(1.0 - p.come, 1.6)
		if p.come == 1.0:
			_rising.remove_at(i)


## How much of its own light `p` gives now.
func _share(p: Piece) -> float:
	return p.burns * (maxf(_altar_lit, 0.0) if p.altar else 1.0)


## Which of LampEvening's lamps `p` is the light of, by where it stands.
func _know_post(p: Piece) -> void:
	_posts.resize(LampEvening.RIVER_AT.size())
	for i: int in _posts.size():
		if not p.altar and Vector2(p.node.position.x, p.node.position.z).distance_to(LampEvening.RIVER_AT[i]) < POST_NEAR:
			_posts[i].append(p)


## How bright each of the village's lamps burns beside its own light at this hour (LampEvening.bright; empty: all as ever): its light, its halo, and what stands
## dark before its glass.
func show_lamps(bright: PackedFloat32Array) -> void:
	if bright == _burning:
		return
	_burning = bright
	var less: Array[Vector4] = []
	for i: int in _posts.size():
		var burns: float = bright[i] if i < bright.size() else 1.0
		var at: Vector3 = Vector3.ZERO
		for p: Piece in _posts[i]:
			p.burns = burns
			at = p.node.position
		less.append(Vector4(at.x, at.y, at.z, 1.0 - burns))
		while _dark.size() <= i:
			_dark.append(null)
		var out: bool = burns <= 0.0 and not _posts[i].is_empty()
		if out and _dark[i] == null:
			_dark[i] = _dark_glass(at)
		if _dark[i] != null:
			_dark[i].visible = out
	for m: ShaderMaterial in _halos:
		m.set_shader_parameter(&"lamps", less)


func _dark_glass(at: Vector3) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = GLASS
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = GLASS_OUT
	box.material = m
	var n: MeshInstance3D = MeshInstance3D.new()
	n.name = &"LampOut"
	n.mesh = box
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at
	add_child(n)
	return n


## How bright the forge's fire is: the bellows go slowly, the flames quickly.
func _breath() -> float:
	return 1.0 + 0.22 * sin(1.55 * _clock) + 0.13 * sin(2.75 * _clock + 1.0) + 0.07 * sin(6.3 * _clock + 0.4) * sin(0.9 * _clock)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"leaf_tint", Vector3.ONE)
	_corners = null  # another's child
	if tones != null:
		tones.leave()
