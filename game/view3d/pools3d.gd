class_name Pools3D
extends Node3D
## View only, through a camera whose picture is of whole dots (MapCam.dotted): the corruption pools (Arena.pools). The flat game's picture, turned, was a plate with a
## thick rim, and on the grass a pond. Here it is something thick that lies on the ground: black, its rim aglow as far as it hurts (Arena.Fire.radius), scum going
## round on it and bubbles that swell and burst. One still coming up (Arena.Fire.rising) is a warning, and that is drawn elsewhere (DeepWarn).
## Like the burnt ground (BurningGround3D) it writes no depth and gives way to the flat warnings (Flat3D.signs).

const PAST: float = 6.0  ## how far past the rim its light goes and a bubble may reach (px)
const COMES: float = 8.0  ## ticks till it has run as far as it hurts. PROVISIONAL (by eye)
const HOT_ABOVE: float = 1.45  ## how much brighter its rim is on the surface, where the trees' shade is laid over the whole picture (BurningGround3D.HOT_ABOVE)
const FIRST: float = -50.0  ## drawn after our own rings (OurRings3D.FIRST), before what burns

var _ground: Ground3D
var _look: ShaderMaterial
var _cloths: Dictionary[int, MeshInstance3D] = {}  # by the pool's id: it does not move


func setup(ground: Ground3D, above: bool) -> void:
	_ground = ground
	_look = ShaderMaterial.new()
	_look.shader = View3D.shader("res://view3d/pool.gdshader")
	_look.set_shader_parameter(&"hot", HOT_ABOVE if above else 1.0)


## `a`: the fight on the map shown (null: none).
func follow(a: Arena, flat: Flat3D) -> void:
	var lie: Dictionary[int, Arena.Fire] = {}
	if a != null and MapCam.now.dotted:
		for pool: Arena.Fire in a.pools:
			if not pool.rising():
				lie[pool.id] = pool
	for id: int in _cloths.keys():
		if not lie.has(id):
			_cloths[id].queue_free()
			_cloths.erase(id)
	if lie.is_empty():
		return
	flat.tell_signs([_look] as Array[ShaderMaterial])
	for id: int in lie:
		var pool: Arena.Fire = lie[id]
		if not _cloths.has(id):
			_cloths[id] = BurningGround3D.cloth(_ground, pool.pos, pool.radius + PAST, _look)
			_cloths[id].sorting_offset = FIRST
			add_child(_cloths[id])
		var there: float = clampf((pool.age - pool.rise + 1.0) / COMES, 0.0, 1.0)
		var left: float = clampf(float(pool.ticks - pool.age) / HereticKindsView.POOL_FADE_TICKS, 0.0, 1.0)
		_cloths[id].set_instance_shader_parameter(&"own", Vector4(BurningGround3D.phase(id), pool.radius, there, left))
		_cloths[id].set_instance_shader_parameter(&"dark", HereticKindsView.dimmed(id))
