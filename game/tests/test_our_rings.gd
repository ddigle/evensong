extends "res://tests/base_test.gd"
## OurRings3D: in the turned look a ring of our own side's skills lies as far out as it reaches, goes with whom it is on and ends with it, and the flat game
## draws none of them there (test_skill_art). (How it looks is asked of a window.)


func run() -> Array[String]:
	var d: WorldData = WorldData.new(Vector2i(40, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	var flat: Flat3D = Flat3D.new()
	var ground: Ground3D = Ground3D.new()
	var rings: OurRings3D = OurRings3D.new()
	add_node(rings)
	rings.setup(d, ground)
	var radius: float = Skills.num_f(&"blessing", "radius_px")
	var z: Arena.Zone = a.add_zone(Arena.ZoneKind.BLESSING, Vector2(200, 200), radius, 600, 60, 1, 0)
	var s: Arena.Strike = a.add_strike(Arena.StrikeKind.ROCKS, Vector2(320, 200), 28.0, 40, 0, 0, 0)
	MapCam.use(MapCam.OLD)
	rings.follow(a, flat)
	check_eq(rings.get_child_count(), 0, "every other look has the flat game's")
	MapCam.use(MapCam.MA)
	z.age = 100
	rings.follow(a, flat)
	check_eq(rings.get_child_count(), 2, "a ring each")
	var his: MeshInstance3D = rings._rings[z.id * 2]
	var rocks: MeshInstance3D = rings._rings[s.id * 2 + 1]
	check_eq(his.get_instance_shader_parameter(&"kind"), int(OurRings3D.Kind.BLESSING), "his is the blessing's")
	check_eq(rocks.get_instance_shader_parameter(&"kind"), int(OurRings3D.Kind.ROCKS), "the other the rockfall's")
	_check_band(his, radius)
	_check_band(rocks, 28.0)
	var was: Vector3 = his.position
	z.pos += Vector2(32, 0)
	rings.follow(a, flat)
	check(rings._rings[z.id * 2] == his and is_equal_approx(his.position.distance_to(was), 2.0), "it goes with him (%s, %s)" % [was, his.position])
	_check_band(his, radius)
	check_eq(_own(his).w, 1.0, "all of it is there")
	z.age = z.duration - 5
	s.age = 20
	rings.follow(a, flat)
	check(_own(his).w < 1.0 and _own(his).w > 0.5, "it fades before it ends, and is there to its last heal (%s)" % _own(his))
	check(_own(rocks).z > 0.4 and _own(rocks).z < 0.6, "half the time is gone (%s)" % _own(rocks))
	var mist: Arena.Zone = a.add_zone(Arena.ZoneKind.MIST, Vector2(200, 260), 32.0, 300, 30, 4, 0)
	for age: int in [0, Sent.TICKS - 1, Sent.TICKS] as Array[int]:
		mist.age = age
		rings.follow(a, flat)
		check_eq(rings._rings.has(mist.id * 2), age == Sent.TICKS, "the mist's only when its bottle broke (%d)" % age)
	check(_own(rings._rings[mist.id * 2]).w < 0.2, "and from there it comes")
	a.zones.clear()
	a.strikes.clear()
	rings.follow(a, flat)
	check(rings._rings.is_empty() and rings._at.is_empty(), "and it goes with what it was for")
	rings.follow(null, flat)
	MapCam.use(MapCam.OLD)
	flat.free()
	return failures


static func _own(m: MeshInstance3D) -> Vector4:
	var v: Vector4 = m.get_instance_shader_parameter(&"own")
	return v


## The rules' circle lies within the band all the way round.
func _check_band(m: MeshInstance3D, radius: float) -> void:
	var laid: Array = m.mesh.surface_get_arrays(0)
	var off: PackedVector2Array = laid[Mesh.ARRAY_TEX_UV]
	var at: PackedVector3Array = laid[Mesh.ARRAY_VERTEX]
	var astray: float = 0.0
	for i: int in at.size():
		astray = maxf(astray, (Vector2(at[i].x, at[i].z) / Ground3D.PX).distance_to(off[i]))
	check(astray < 0.01, "each corner lies where it says it is (%.3f px off)" % astray)
	var least: float = INF
	var most: float = 0.0
	for p: Vector2 in off:
		least = minf(least, p.length())
		most = maxf(most, p.length())
	check(least < radius - 6.0 and most > radius + 2.0 and most < radius + 8.0, "the band is about the circle of %.0f (%.1f to %.1f)" % [radius, least, most])
	check_eq(_own(m).y, radius, "and the line on it is where the rules have it")
