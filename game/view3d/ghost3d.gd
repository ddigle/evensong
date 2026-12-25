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


func leave() -> void:
	if is_instance_valid(build):
		build.stands = false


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
			_show(_walls[door], "", ground.at(at) * Vector3(1, 0, 1) + Vector3(0, ground.bed(at + Vector2(0.5, 1.4) * Config.TILE), 0), build.allowed)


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
		_mats[tex].shader = load("res://view3d/ghost.gdshader") as Shader
		_mats[tex].set_shader_parameter(&"atlas", tex)
	_mats[tex].set_shader_parameter(&"refused", 0.0 if allowed else 1.0)
	shown.mesh = m
	shown.material_override = _mats[tex]
	shown.position = at + LIFT
	shown.visible = m != null
