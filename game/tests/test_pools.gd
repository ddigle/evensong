extends "res://tests/base_test.gd"
## Pools3D: in the turned look a corruption pool lies as far as it hurts, from when it has come up till it is gone, and the flat game draws none there. (How it
## looks is asked of a window.)


func run() -> Array[String]:
	var was: MapCam = MapCam.now
	var d: WorldData = WorldData.new(Vector2i(40, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	var flat: Flat3D = Flat3D.new()
	var pools: Pools3D = Pools3D.new()
	add_node(pools)
	var ground: Ground3D = Ground3D.new()
	pools.setup(ground, true)
	var v: HereticKindsView = HereticKindsView.new()
	v.arena = a
	a.add_pool(Vector2(200, 200), 22.0, 400, 30, 0)
	a.add_pool(Vector2(320, 200), 34.0, 400, 30, 0)
	a.add_pool(Vector2(200, 320), 22.0, 400, 30, 0, false, 60)
	MapCam.use(MapCam.OLD)
	pools.follow(a, flat)
	check(pools._cloths.is_empty() and v.lying().size() == 3, "every other look has the flat game's")
	MapCam.use(MapCam.MA)
	pools.follow(a, flat)
	check(v.lying().is_empty(), "the turned one has none of those")
	check_eq(pools._cloths.keys(), [a.pools[0].id, a.pools[1].id], "but its own, and not of the one still coming up")
	check(FileAccess.get_file_as_string("res://view3d/pool.gdshader").contains("PAST = %.1f;" % Pools3D.PAST), "its shader has the same margin")
	for i: int in 2:
		var m: MeshInstance3D = pools._cloths[a.pools[i].id]
		var far: float = a.pools[i].radius
		check_eq(_own(m).y, far, "its rim is where it hurts")
		var at: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var most: float = 0.0
		for p: Vector3 in at:
			most = maxf(most, absf(p.x) / Ground3D.PX)
		check(most >= far + 2.0, "and its ground goes past that (%.1f of %.0f)" % [most, far])
		check(Vector2(m.position.x, m.position.z).distance_to(Vector2(ground.at(a.pools[i].pos).x, ground.at(a.pools[i].pos).z)) < 0.01 and m.sorting_offset == Pools3D.FIRST,
				"it lies where it is, over our rings and under what burns")
	a.pools[2].age = 61
	a.pools[0].age = 100
	pools.follow(a, flat)
	check_eq(pools._cloths.size(), 3, "the third is up")
	var first: MeshInstance3D = pools._cloths[a.pools[0].id]
	check(_own(first).z == 1.0 and _own(first).w == 1.0, "all of the first is there (%s)" % _own(first))
	a.pools[0].age = a.pools[0].ticks - 9
	pools.follow(a, flat)
	check(is_equal_approx(_own(first).w, 0.2), "it dries as it ends (%s)" % _own(first))
	a.pools.remove_at(0)
	pools.follow(a, flat)
	check_eq(pools._cloths.size(), 2, "and is gone with its rule")
	pools.follow(null, flat)
	check(pools._cloths.is_empty(), "so are they all where nobody fights")
	MapCam.use(was)
	flat.free()
	return failures


static func _own(m: MeshInstance3D) -> Vector4:
	var o: Vector4 = m.get_instance_shader_parameter(&"own")
	return o
