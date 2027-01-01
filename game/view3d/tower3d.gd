class_name Tower3D
extends Node3D
## The new village's bell tower (● R126) in its own pictures, where the plain solids (Solids3D.TOWERS, BELL) would stand: stage for stage it goes by theirs, comes
## up as they do, and its bell swings as theirs does. SCENE goes with the village's art (no part of the repository); a build without it shows the solids.
## The scene: each thing has the stage it belongs to as metadata "state", the bell is "belfry_bell"; (0, 0, 0) is the plot's middle. Materials that change with the
## hour have "hours", as the village's own (Town3D).

const SCENE: String = "res://art/river_village/belfry/belfry.scn"
const BELL: StringName = &"belfry_bell"
## From this stage on nothing grows on its plot, so far from the middle (units: 3 x 2 tiles but for a hand's breadth at the rim).
const CLEARED: int = 1
## From this one on it is under its roof.
const ROOFED: int = 3
const PLOT: Vector2 = Vector2(1.45, 0.95)

## The stage that shows (-1: none does).
var at: int = -1
## The village's low plants (town/plants.gdshader).
var plants: Array[ShaderMaterial] = []
var _parts: Array[Node3D] = []
var _bell: ShaderMaterial
var _rev: int = -1
var _solids: Solids3D
var _tower: SolidStage.Seen
var _swings: SolidStage.Seen


static func is_there() -> bool:
	return ResourceLoader.exists(SCENE)


func setup(from: PackedScene) -> void:
	name = &"Tower3D"
	var scene: Node3D = from.instantiate() as Node3D
	add_child(scene)
	for n: Node3D in scene.get_children() as Array[Node]:
		_parts.append(n)
		n.visible = false
		if n.name == BELL:
			_bell = (n as GeometryInstance3D).material_override as ShaderMaterial


## The materials that change with the hour.
func by_hour() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for n: Node3D in _parts:
		var g: GeometryInstance3D = n as GeometryInstance3D
		var m: ShaderMaterial = g.material_override as ShaderMaterial if g != null else null
		if m != null and m.has_meta(&"hours") and not out.has(m):
			out.append(m)
	return out


## Whether this draws `e`.
static func holds(e: SolidStage.Seen) -> bool:
	return e.spec != null and (e.spec.key == Solids3D.BELL or Solids3D.TOWERS.has(e.spec.key))


## Once a frame, after the solids have.
func follow(solids: Solids3D) -> void:
	if solids != _solids or solids.stage.revision != _rev:
		_solids = solids
		_rev = solids.stage.revision
		_tower = null
		_swings = null
		for e: SolidStage.Seen in solids.shown:
			if holds(e):
				if e.spec.key == Solids3D.BELL:
					_swings = e
				else:
					_tower = e
	var on: int = -1
	if _tower != null and is_instance_valid(_tower.sprite) and _tower.sprite.is_visible_in_tree():
		on = Solids3D.TOWERS.find(_tower.spec.key)
		position = solids.shown[_tower].position - (get_parent() as Node3D).position
	if on != at:
		at = on
		for n: Node3D in _parts:
			n.visible = Village.num(n.get_meta(&"state", -2)) == at
		for m: ShaderMaterial in plants:
			m.set_shader_parameter(&"bare", Vector4(position.x, position.z, PLOT.x, PLOT.y) if at >= CLEARED else Vector4.ZERO)
	if _bell != null and at >= 0:
		_bell.set_shader_parameter(&"rest", solids.lean(_swings))
