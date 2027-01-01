class_name Prints3D
extends Node3D
## View only, through a camera whose picture is of whole dots (MapCam.dotted): a rare creature's tracks (RareTracks, TracksView). The flat game's picture of a
## print, turned, was nine coarse squares under the grass. Here each is pressed into the ground, its rim pushed up and the kind's own light in the grass round
## it, and the grass lies down there (Decor3D.press), or it hid them. It writes no depth, so whoever stands on them is before them.

const SHEET: String = "res://art/fable/prints_f01.png"
const KINDS: Array[StringName] = [&"lamp_fox", &"silver_stag", &"ash_owl"]  ## the picture's columns
const CELL: int = 44  ## dots, four to a px
const IDS: int = -1000  ## and below: no ghost has them (Ghost3D.under) and nothing that was dropped
const FIRST: float = -150.0  ## before all else that is laid on the ground

var laid: Array[MeshInstance3D] = []
var _look: ShaderMaterial
var _prints: Array[RareTracks.Print] = []
var _kind: StringName = &""


func _init() -> void:
	name = &"Prints"
	_look = ShaderMaterial.new()
	_look.shader = View3D.shader("res://view3d/prints.gdshader")
	_look.set_shader_parameter(&"picture", load(SHEET))
	var hues: PackedColorArray = []
	for k: StringName in KINDS:
		hues.append(TracksView.SHIMMER[k])
	_look.set_shader_parameter(&"hues", hues)


## `v`: what the map shown has of them (null: it has none).
func follow(v: TracksView, ground: Ground3D, flat: Flat3D) -> void:
	var on: bool = v != null and v.visible and MapCam.now.dotted
	visible = on
	if not on:
		return
	if v.prints != _prints or v.kind != _kind:
		_prints = v.prints
		_kind = v.kind
		for m: MeshInstance3D in laid:
			m.queue_free()
		laid.clear()
		for p: RareTracks.Print in _prints:
			var m: MeshInstance3D = BurningGround3D.cloth(ground, p.at, CELL / 2.0 / MapCam.DOTS_PX, _look)
			m.sorting_offset = FIRST
			m.set_instance_shader_parameter(&"spot", p.at)
			add_child(m)
			laid.append(m)
	flat.tell_signs([_look] as Array[ShaderMaterial])
	for i: int in laid.size():
		laid[i].set_instance_shader_parameter(&"own", Vector4(_prints[i].way.x, _prints[i].way.y, KINDS.find(_kind), v.modulate.a))


## Where the grass is to lie down for them (Decor3D.press), `most` at the most.
func under(most: int) -> Dictionary[int, Vector2]:
	var out: Dictionary[int, Vector2] = {}
	for i: int in mini(laid.size(), most) if visible else 0:
		out[IDS - i] = _prints[i].at
	return out
