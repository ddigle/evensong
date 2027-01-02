class_name Ghost3D
extends Node3D
## View only: what the selected piece, station or carried altar would look like where it would go (BuildGhost, AltarGhost), standing there as it will, half see-through:
## in its own colours where it may go, deep red where not. What lies flat (outlines, refused tiles, a floor piece, the light's edge) the flat ghosts draw on the ground.
## Through a camera of whole dots (MapCam.dotted) it is clear rather than full of holes (ghost_seen.gdshader), what lies flat is laid here too, dot by dot, and the
## outline is AimMark3D's (`place`) and the edge of the altar's light OurRings3D's: nothing is left to the flat ghost.

## A little over and before what stands there already (another wall, the same station): two faces in one place flicker.
const LIFT: Vector3 = Vector3(0.0, 0.02, 0.02)
## How much of it is there, through a camera of whole dots, and how much brighter it is than it is drawn. PROVISIONAL (by eye). In a wide dungeon (`deep`), whose
## warnings it is drawn over, it all but goes while there is one (`threat`).
const THERE: float = 0.66
const THERE_DEEP: float = 0.76
const THERE_THREAT: float = 0.3
const GAIN_DEEP: float = 1.6
const FIRST: float = -200.0  ## IMPL: what lies flat is the ground's: under the pools (Pools3D), the fires and the fight's signs (units, MeshInstance3D.sorting_offset)

var ground: Ground3D
var build: BuildGhost
var altar: AltarGhost
var town: Town3D  # whose altar is another (null: none)
var shown: MeshInstance3D
## The target's brackets (TargetMarker) on the top of the wall or shut door they are for: it stands over the ground they are drawn on.
var brackets: MeshInstance3D
var top_at: Vector3 = Vector3.INF  # where they lie, or would (AimMark3D, which shows it instead through a dotted camera); INF: no such wall there
var _brackets: Dictionary[TargetMarker.Look, PlaneMesh] = {}
var _mats: Dictionary[Texture2D, ShaderMaterial] = {}
var _near: Dictionary[Texture2D, ShaderMaterial] = {}  # through a camera of whole dots, what is drawn before each (ghost_near.gdshader)
var _walls: Dictionary[bool, ArrayMesh] = {}
var _altars: Dictionary[int, Array] = {}  # by tier, the village's own (Town3D.altar_model), its colours as light as another solid's
var laid: Array[MeshInstance3D] = []  # a tile each: the floor piece, or what is in a station's way
var deep: bool = false
var threat: bool = false
var _slab: ShaderMaterial
var _red: ShaderMaterial


func setup(p_ground: Ground3D, p_build: BuildGhost, p_altar: AltarGhost) -> void:
	ground = p_ground
	build = p_build
	altar = p_altar
	build.stands = true
	build.lies = MapCam.now.dotted
	altar.outlined = MapCam.now.dotted
	shown = MeshInstance3D.new()
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.visible = false
	add_child(shown)
	brackets = MeshInstance3D.new()
	brackets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brackets.visible = false
	add_child(brackets)


static func _bracket_mesh(look: TargetMarker.Look) -> PlaneMesh:
	var img: Image = Image.create_empty(Config.TILE, Config.TILE, false, Image.FORMAT_RGBA8)
	var px: Array[Array] = TargetMarker.pixels(look)
	for p: Vector2i in px[1]:
		img.set_pixelv(p, TargetMarker.EDGE)
	for p: Vector2i in px[0]:
		img.set_pixelv(p, TargetMarker.color_of(look))
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = ImageTexture.create_from_image(img)
	var m: PlaneMesh = PlaneMesh.new()
	m.size = Vector2(Config.TILE, Config.TILE / Ground3D.A) * Ground3D.PX
	m.material = mat
	return m


## `target`: Main's, on world `d`.
func point(target: TargetMarker, d: WorldData) -> void:
	var c: Vector2i = Vector2i(target.position) / Config.TILE
	if not Walls3D.topped(d, c) and Walls3D.topped(d, c + Vector2i.UP) and BuildView.shows_face(d, c + Vector2i.UP):
		c += Vector2i.UP  # its face, over this tile: a right click there takes that wall down
	brackets.visible = target.visible and Walls3D.topped(d, c)
	top_at = Vector3.INF
	if brackets.visible:
		if not _brackets.has(target.look):
			_brackets[target.look] = _bracket_mesh(target.look)
		brackets.mesh = _brackets[target.look]
		var on: Vector2 = Walls3D.foot_of(d, c).get_center()
		var top: float = Walls3D.top_of(d, ground, c)
		brackets.position = Vector3(on.x * Ground3D.PX, top + LIFT.y / 2.0, on.y / Ground3D.A * Ground3D.PX)
		top_at = brackets.position
		brackets.visible = not MapCam.now.dotted


func leave() -> void:
	if is_instance_valid(build):
		build.stands = false
		build.lies = false
	if is_instance_valid(altar):
		altar.outlined = false


## The tiles that what is shown would take (none: nothing is), and whether it may go there.
func place() -> Rect2i:
	if altar.is_visible_in_tree() and altar.rect.has_area():
		return altar.rect
	return build.tiles() if build.is_visible_in_tree() else Rect2i()


## What else is outlined then: where the altar stood (AltarGhost.home; none: nothing).
func home() -> Rect2i:
	return altar.home if altar.is_visible_in_tree() and altar.home != altar.rect else Rect2i()


## Where the grass lies down for it (Decor3D.press: by any number that is no instance's), as it will be gone once that stands there: the middles of its tiles. It goes
## with him from tile to tile, so a number is a tile's turn and not its place.
func under() -> Dictionary[int, Vector2]:
	var out: Dictionary[int, Vector2] = {}
	var tiles: Rect2i = place() if MapCam.now.dotted else Rect2i()
	for i: int in tiles.get_area():
		out[-1 - i] = (Vector2(tiles.position + Vector2i(i % tiles.size.x, i / tiles.size.x)) + Vector2.ONE / 2.0) * Config.TILE
	return out


## What gives way to a warning (Flat3D.tell_signs).
func told() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	if shown.visible and MapCam.now.dotted:
		out.append(shown.material_override.next_pass)
	for m: MeshInstance3D in laid:
		if m.visible and not out.has(m.material_override):
			out.append(m.material_override)
	return out


func may() -> bool:
	return altar.allowed if altar.is_visible_in_tree() and altar.rect.has_area() else build.allowed


var data: WorldData  # the map shown (View3D)


## `tier`: the altar's; `solid`: it stands as a solid in this world (an old front village's is a flat picture: AltarGhost's outline alone shows).
func follow(tier: int, solid: bool = true) -> void:
	shown.visible = false
	if altar.is_visible_in_tree() and altar.rect.has_area():
		tier = mini(tier, Altar.TIER_ART.size() - 1)  # the third has no look of its own yet
		var rows: Dictionary = Village.layout(Village.Kind.OAK).altars
		var own: Array = _own_altar(tier)
		if not own.is_empty():
			var mesh: ArrayMesh = own[0]
			var tex: Texture2D = own[1]
			_show(mesh, "", ground.at(AltarMove.centre_px(altar.rect)), altar.allowed, tex)
		elif solid and rows.has(str(tier)):
			var row: Dictionary = rows[str(tier)]
			_show(Solids3D.mesh(StringName(str(row["base"]))), "solids", ground.at((Vector2(altar.rect.position) + Vector2(altar.rect.size) * Vector2(0.5, 1.0)) * Config.TILE), altar.allowed)
	elif build.is_visible_in_tree():
		if build.placeable != WorldData.PLACEABLE_NONE:
			_show_prop(FixtureView.furniture_texture(build.placeable), FixtureView.furniture_origin(build.placeable, build.rect))
		elif build.piece == Building.LANTERN:
			_show_prop(FixtureView.FABLE_POST, FixtureView.post_origin(build.cell))
		elif Walls.is_wall_kind(Building.wall_kind_of(build.piece)):
			var door: bool = build.piece == Building.DOOR
			if not _walls.has(door):
				_walls[door] = Walls3D.alone(door)
			var at: Vector2 = Vector2(build.cell * Config.TILE)
			var high: float = Walls3D.stands(ground, Walls3D.foot_to_be(data, build.cell)).y if data != null else ground.bed(at)
			_show(_walls[door], "", ground.at(at) * Vector3(1, 0, 1) + Vector3(0, high, 0), build.allowed)
	_lay()


## The village's own altar of tier `tier`, where it is drawn elsewhere too (Town3D.altar_off).
func _own_altar(tier: int) -> Array:
	if town == null or not MapCam.now.dotted:
		return []
	if not _altars.has(tier):
		var of: Array = town.altar_model(tier)
		if not of.is_empty():
			var mesh: ArrayMesh = of[0]
			of[0] = _lighter(mesh)
		_altars[tier] = of
	return _altars[tier]


static func _lighter(m: ArrayMesh) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	for i: int in m.get_surface_count():
		var parts: Array = m.surface_get_arrays(i)
		var hues: PackedColorArray = parts[Mesh.ARRAY_COLOR]
		for k: int in hues.size():
			hues[k] = Color(hues[k].r * 2.0, hues[k].g * 2.0, hues[k].b * 2.0)
		parts[Mesh.ARRAY_COLOR] = hues
		parts[Mesh.ARRAY_TEX_UV2] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return out


func _lay() -> void:
	var at: Array[Vector2i] = []
	var floor_: bool = build.placeable == WorldData.PLACEABLE_NONE and build.piece == Building.STONE_FLOOR
	if MapCam.now.dotted and build.is_visible_in_tree():
		if floor_:
			at.append(build.cell)
		elif build.placeable != WorldData.PLACEABLE_NONE:
			at = build.bad
	if _slab == null and not at.is_empty():
		_slab = _flat_look(1.0)
		_red = _flat_look(0.0)
		_red.set_shader_parameter(&"refused", 1.0)
	while laid.size() < at.size():
		var m: MeshInstance3D = MeshInstance3D.new()
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(Config.TILE, Config.TILE / Ground3D.A) * Ground3D.PX
		m.mesh = plane
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.sorting_offset = FIRST
		add_child(m)
		laid.append(m)
	for i: int in laid.size():
		laid[i].visible = i < at.size()
		if laid[i].visible:
			var mid: Vector2 = (Vector2(at[i]) + Vector2.ONE / 2.0) * Config.TILE
			laid[i].transform = Transform3D(ground.lies(mid, Config.TILE / 2.0), ground.at(mid) + Vector3(0.0, AimMark3D.UP, 0.0))
			laid[i].material_override = _slab if floor_ else _red
			laid[i].set_instance_shader_parameter(&"corner", Vector2(at[i] * Config.TILE))
			(laid[i].material_override as ShaderMaterial).set_shader_parameter(&"gain", GAIN_DEEP if deep else 1.0)
	if floor_ and _slab != null:
		_slab.set_shader_parameter(&"refused", 0.0 if build.allowed else 1.0)


static func _flat_look(piece: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader("res://view3d/ghost_floor.gdshader")
	m.set_shader_parameter(&"slabs", Walls3D.sheet())
	m.set_shader_parameter(&"piece", piece)
	return m


func _show_prop(tex: Texture2D, origin: Vector2i) -> void:
	var is_a: Array = Cards3D.bodies()[tex]
	var key: StringName = is_a[0]
	var px: Vector2 = is_a[1]
	_show(Solids3D.mesh(key, "props"), "props", ground.at(Vector2(origin) + px), build.allowed)


## Solid `m` of `file` ("": the walls' sheet) at `at`; `picture`: its own.
func _show(m: ArrayMesh, file: String, at: Vector3, allowed: bool, picture: Texture2D = null) -> void:
	var tex: Texture2D = picture if picture != null else Walls3D.sheet() if file.is_empty() else Solids3D.sheet(file)
	if not _mats.has(tex):
		_mats[tex] = ShaderMaterial.new()
		_mats[tex].shader = View3D.shader("res://view3d/ghost_seen.gdshader" if MapCam.now.dotted else "res://view3d/ghost.gdshader")
		Solids3D.wear(_mats[tex], tex)
		if MapCam.now.dotted:
			_mats[tex].render_priority = AimMark3D.TURN + 2
			var near: ShaderMaterial = ShaderMaterial.new()
			near.shader = View3D.shader("res://view3d/ghost_near.gdshader")
			near.set_shader_parameter(&"atlas", tex)
			near.render_priority = AimMark3D.TURN + 1
			near.next_pass = _mats[tex]
			_near[tex] = near
	_mats[tex].set_shader_parameter(&"refused", 0.0 if allowed else 1.0)
	shown.mesh = m
	shown.scale = MapCam.now.model() if file == "props" else Vector3.ONE
	if MapCam.now.dotted:
		_mats[tex].set_shader_parameter(&"there", THERE if not deep else THERE_THREAT if threat else THERE_DEEP)
		_mats[tex].set_shader_parameter(&"gain", GAIN_DEEP if deep else 1.0)
	shown.material_override = _near.get(tex, _mats[tex])
	shown.position = at + LIFT
	shown.visible = m != null
