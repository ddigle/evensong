class_name MoreRing3D
extends Node3D
## View only: the ring on the floor of an ambush won (AmbushRing): twelve footprints in a round, that go out one by one as its time does; stepped on, they are embers and steps run round on
## them till the wave comes. more_ring.gdshader draws them, in the picture's own dots. It follows the ground; a warning is over it.

const HALF_PX: float = 26.0  ## of the cloth it is on
const FADE_SEC: float = 0.35  ## PROVISIONAL (by eye): how long it comes and goes

var ring: MeshInstance3D
var there: float = 0.0
var _at: Vector2i
var _ground: Ground3D
var _look: ShaderMaterial


func setup(ground: Ground3D) -> void:
	name = &"MoreRing3D"
	_ground = ground
	_look = ShaderMaterial.new()
	_look.shader = View3D.shader("res://view3d/more_ring.gdshader")


## One frame on map `map`, at tick `tick` of this machine's.
func follow(of: AmbushRing, map: int, tick: int, flat: Flat3D, delta: float) -> void:
	var now: int = of.shown(map, tick)
	if now != Ambush.Ring.NONE and (ring == null or _at != of.at):
		_lay(of.at)
	there = move_toward(there, float(now != Ambush.Ring.NONE), delta / FADE_SEC)
	if ring == null:
		return
	if there <= 0.0:
		ring.queue_free()
		ring = null
		return
	if now != Ambush.Ring.NONE:
		_look.set_shader_parameter(&"left", of.left(tick) if now == Ambush.Ring.OPEN else 1.0)
		_look.set_shader_parameter(&"waits", now == Ambush.Ring.PROMISED)
	_look.set_shader_parameter(&"there", there)
	flat.tell_signs([_look] as Array[ShaderMaterial])


func _lay(at: Vector2i) -> void:
	if ring != null:
		ring.queue_free()
	_at = at
	there = 0.0
	_look.set_shader_parameter(&"spot", WayMap.middle_of(at))
	ring = BurningGround3D.cloth(_ground, WayMap.middle_of(at), HALF_PX, _look)
	add_child(ring)
