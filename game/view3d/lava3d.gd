class_name Lava3D
extends Node3D
## View only, through a camera whose picture is of whole dots (MapCam.dotted): the third dungeon's pools of lava (DungeonGen.lava_pools), laid as the ground a
## firebomb left burning is (BurningGround3D.cloth, its shader, without the flames) until they have a look of their own. They do not move, so they are laid once.

var _look: ShaderMaterial


func setup(data: WorldData, ground: Ground3D) -> void:
	var pools: Array[Vector3] = DungeonGen.lava_pools(data)
	if pools.is_empty():
		return
	_look = ShaderMaterial.new()
	_look.shader = View3D.shader("res://view3d/burning_ground.gdshader")
	for i: int in pools.size():
		var m: MeshInstance3D = BurningGround3D.cloth(ground, Vector2(pools[i].x, pools[i].y), pools[i].z + BurningGround3D.LIGHT_PX, _look)
		m.sorting_offset = Pools3D.FIRST
		add_child(m)
		m.set_instance_shader_parameter(&"own", Vector4(BurningGround3D.phase(i), pools[i].z, 1.0, 0.0))


func follow(flat: Flat3D) -> void:
	if _look != null:
		flat.tell_signs([_look] as Array[ShaderMaterial])
