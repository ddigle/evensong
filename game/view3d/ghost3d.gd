class_name Ghost3D
extends Node3D
## View only: what the selected piece, station or carried altar would look like where it would go (BuildGhost, AltarGhost), standing there as it will, half see-through:
## in its own colours where it may go, deep red where not. What lies flat (outlines, refused tiles, a floor piece, the light's edge) the flat ghosts draw on the ground.

## A little over and before what stands there already (another wall, the same station): two faces in one place flicker.
const LIFT: Vector3 = Vector3(0.0, 0.02, 0.02)

var ground: Ground3D
var build: BuildGhost
var altar: AltarGhost
var shown: MeshInstance3D
## The target's brackets (TargetMarker) on the top of the wall or shut door they are for: it stands over the ground they are drawn on.
var brackets: MeshInstance3D
var top_at: Vector3 = Vector3.INF  # where they lie, or would (AimMark3D, which shows it instead through a dotted camera); INF: no such wall there
var _brackets: Dictionary[TargetMarker.Look, PlaneMesh] = {}
var _mats: Dictionary[Texture2D, ShaderMaterial] = {}
var _walls: Dictionary[bool, ArrayMesh] = {}


func setup(p_ground: Ground3D, p_build: BuildGhost, p_altar: AltarGhost) -> void:
	ground = p_ground
	build = p_build
	altar = p_altar
	build.stands = true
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


var data: WorldData  # the map shown (View3D)


## `tier`: the altar's; `solid`: it stands as a solid in this world (an old front village's is a flat picture: AltarGhost's outline alone shows).
func follow(tier: int, solid: bool = true) -> void:
	shown.visible = false
	if altar.is_visible_in_tree() and altar.rect.has_area():
		var rows: Dictionary = Village.layout(Village.Kind.OAK).altars
		if solid and rows.has(str(tier)):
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


func _show_prop(tex: Texture2D, origin: Vector2i) -> void:
	var is_a: Array = Cards3D.bodies()[tex]
	var key: StringName = is_a[0]
	var px: Vector2 = is_a[1]
	_show(Solids3D.mesh(key, "props"), "props", ground.at(Vector2(origin) + px), build.allowed)


## Solid `m` of `file` ("": the walls' sheet) at `at`.
func _show(m: ArrayMesh, file: String, at: Vector3, allowed: bool) -> void:
	var tex: Texture2D = BuildView.sheet() if file.is_empty() else load(Solids3D.DIR + file + ".png") as Texture2D
	if not _mats.has(tex):
		_mats[tex] = ShaderMaterial.new()
		_mats[tex].shader = View3D.shader("res://view3d/ghost.gdshader")
		_mats[tex].set_shader_parameter(&"atlas", tex)
	_mats[tex].set_shader_parameter(&"refused", 0.0 if allowed else 1.0)
	shown.mesh = m
	shown.scale = MapCam.now.model() if file == "props" else Vector3.ONE
	shown.material_override = _mats[tex]
	shown.position = at + LIFT
	shown.visible = m != null
