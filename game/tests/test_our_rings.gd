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
	_check_prayer(rings, flat)
	_check_light(rings, flat)
	_check_blows(rings, a, flat)
	_check_saint(rings, a, flat, ground)
	_check_leader(rings, a, flat)
	_check_snare(rings, a, flat, ground)
	_check_hidden(d, a, flat, ground)
	MapCam.use(MapCam.OLD)
	flat.free()
	return failures


## What a blow of ours leaves on the ground: all of the ground within its reach, where it landed, as old as the blow, and gone with it.
func _check_blows(rings: OurRings3D, a: Arena, flat: Flat3D) -> void:
	var slam: Arena.Burst = a.add_burst(Arena.BurstKind.SLAM, Vector2(200, 200), 40.0)
	var heavy: Arena.Burst = a.add_burst(Arena.BurstKind.HEAVY, Vector2(300, 200), 24.0)
	heavy.aim = Combat.AIM_STEPS / 4
	heavy.age = Config.SKILL_BURST_TICKS / 2
	rings.follow(a, flat)
	var at: Dictionary[Arena.Burst, Vector2] = {slam: Vector2(200, 200), heavy: Vector2(300, 215)}
	for b: Arena.Burst in at:
		var m: MeshInstance3D = rings._rings[OurRings3D.BLOW | b.id]
		check_eq(m.get_instance_shader_parameter(&"kind"), int(OurRings3D.BLOWS[b.kind]), "burst %d: its own picture" % b.kind)
		check_eq((m.material_override as ShaderMaterial).shader.resource_path.get_file(), "our_blow.gdshader", "by the blows' shader")
		var where: Vector3 = rings._at[OurRings3D.BLOW | b.id]
		check_eq(Vector2(where.x, where.y), at[b], "where it landed")
		var off: PackedVector2Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var least: float = INF
		var most: float = 0.0
		for p: Vector2 in off:
			least = minf(least, p.length())
			most = maxf(most, p.length())
		check(least == 0.0 and most > b.radius + 2.0 and most < b.radius + 8.0, "all the ground within its reach (%.1f to %.1f)" % [least, most])
		check(absf(_own(m).z - (b.age + 0.5) / Config.SKILL_BURST_TICKS) < 1e-3 and _own(m).y == b.radius, "as old as the blow (%s)" % _own(m))
	a.bursts.clear()
	rings.follow(a, flat)
	check(rings._rings.is_empty(), "and gone with it")
	var source: String = FileAccess.get_file_as_string("res://view3d/our_blow.gdshader")
	for kind: int in OurRings3D.BLOWS:
		check(source.contains("kind == %d" % OurRings3D.BLOWS[kind]), "burst %d: the shader has a picture for it" % kind)
	check(source.contains("kind == %d" % OurRings3D.Kind.SNARE), "and for what a snare can take")
	for kind: int in SkillVfx.BURSTS:
		check_eq(OurRings3D.BLOWS.has(kind), SkillVfx.GROUND.has(SkillVfx.BURSTS[kind][0]), "burst %d: none is left with the flat game's" % kind)


## What the corrupted saint's blows leave: his slam's and his clots' circles as wide as they hurt, a beam's strip from where it starts to where it ends, each as
## long as it is seen, and over the pool that lies there.
func _check_saint(rings: OurRings3D, a: Arena, flat: Flat3D, ground: Ground3D) -> void:
	a.boss = BossFight.new()
	var due: Dictionary[StringName, int] = {&"slam": OurRings3D.Kind.SAINT_SLAM, &"land": OurRings3D.Kind.SAINT_LANDS, &"rise": -1}
	for what: StringName in due:
		var f: BossFight.Flash = BossFight.Flash.new()
		f.id = a.boss.flashes.size() + 1
		f.what = what
		f.pos = Vector2(200, 100 + 60 * f.id)
		f.radius = 48.0 if what == &"slam" else 22.0
		f.age = 6
		a.boss.flashes.append(f)
	var beams: Array[BossFight.Beam] = []
	for i: int in 3:
		var b: BossFight.Beam = BossFight.Beam.new()
		b.id = i + 1
		b.from = Vector2(320, 320)
		b.dir = Vector2.from_angle(TAU / 8.0 * i)
		b.length = 128.0 - 30.0 * i
		b.half_width = 8.0
		b.show = 18
		b.shown = 9
		b.struck = i < 2
		beams.append(b)
	a.boss.beams = beams
	rings.follow(a, flat)
	check_eq(rings._rings.size(), 4, "his slam, his clot and the two beams that struck; no root, no warning")
	for f: BossFight.Flash in a.boss.flashes.slice(0, 2):
		var m: MeshInstance3D = rings._rings[OurRings3D.FLASH | f.id]
		check_eq(m.get_instance_shader_parameter(&"kind"), due[f.what], "%s: its own picture" % f.what)
		check(_own(m).y == f.radius and absf(_own(m).z - 6.5 / OurRings3D.FLASH_TICKS) < 1e-3, "%s: as wide as it hurts, as old as it is (%s)" % [f.what, _own(m)])
		check(m.sorting_offset > Pools3D.FIRST, "%s: a pool does not hide it" % f.what)
	for b: BossFight.Beam in beams.slice(0, 2):
		var m: MeshInstance3D = rings._rings[OurRings3D.BEAM | b.id]
		check(_own(m).y == b.length and _own(m).w == b.half_width and absf(_own(m).z - 9.5 / 18.0) < 1e-3, "a beam: as long and wide as it hurts (%s)" % _own(m))
		var parts: Array = m.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = parts[Mesh.ARRAY_TEX_UV]
		var size: Rect2 = Rect2(uv[0], Vector2.ZERO)
		var off: float = 0.0
		for i: int in at.size():
			size = size.expand(uv[i])
			off = maxf(off, (m.position + at[i] - Vector3(0.0, OurRings3D.UP, 0.0)).distance_to(ground.at(b.from + b.dir * uv[i].x + b.dir.rotated(PI / 2.0) * uv[i].y)))
		check_eq(size, Rect2(0.0, -b.half_width - OurRings3D.OVER_PX, b.length, (b.half_width + OurRings3D.OVER_PX) * 2.0), "and its strip")
		check(off < 1e-4, "which lies along it on the ground (%.4f off)" % off)
	a.boss.flashes[0].age = OurRings3D.FLASH_TICKS
	a.boss.beams.clear()
	rings.follow(a, flat)
	check_eq(rings._rings.keys(), [OurRings3D.FLASH | 2], "each goes when it is over")
	a.boss = null
	rings.follow(a, flat)
	var source: String = FileAccess.get_file_as_string("res://view3d/our_blow.gdshader")
	for kind: int in range(OurRings3D.Kind.SLAM, OurRings3D.Kind.size()):
		check(source.contains("kind == %d" % kind), "%s: the shader has a picture for it" % OurRings3D.Kind.find_key(kind))


## The leader's: the fire of his staff's blow over the fan it hurts, from the tick it does and as long as its strip, the other way round where he is drawn so; and
## under the flames of a circle that went up all of that circle.
func _check_leader(rings: OurRings3D, a: Arena, flat: Flat3D) -> void:
	a.boss = BossFight.new()
	var b: BossSim = BossSim.new()
	b.pos = Vector2(200, 200)
	b.state = BossSim.State.ATTACK
	b.attack = BossSim.Attack.CLEAVE
	b.attack_dir = Vector2.from_angle(0.7)
	a.boss.sim = b
	var strike: int = BossSim.strike_tick(b.attack)
	var seen: Array[int] = []
	for t: int in strike + OurRings3D.SWEEP_TICKS + 4:
		b.state_ticks = t
		rings.follow(a, flat)
		if rings._rings.has(OurRings3D.SWEEP):
			seen.append(t - strike)
	check_eq(seen, range(OurRings3D.SWEEP_TICKS), "his sweep: from the tick it hurts, and as long as it is seen")
	check_eq(OurRings3D.SWEEP_TICKS, LeaderArt.frames(LeaderArt.SWEEP) * LeaderArt.FRAME_TICKS, "as long as the flat game's")
	b.state_ticks = strike + 4
	rings.follow(a, flat)
	var own: Vector4 = _own(rings._rings[OurRings3D.SWEEP])
	check(absf(own.x - 0.7) < 1e-4 and own.y == BossSim.attack_num(b.attack, "reach_px") and absf(own.w - deg_to_rad(BossSim.attack_num(b.attack, "arc_deg") / 2.0)) < 1e-4,
		"over the fan it hurts (%s)" % own)
	b.attack = BossSim.Attack.VOLLEY
	for erupted: bool in [false, true]:
		var c: BossFight.Circle = BossFight.Circle.new()
		c.id = 5 + int(erupted)
		c.pos = Vector2(260, 200)
		c.radius = 18.0
		c.telegraph = 60
		c.show = 24
		c.age = 72 if erupted else 50
		c.erupted = erupted
		a.boss.circles.append(c)
	rings.follow(a, flat)
	check_eq(rings._rings.keys(), [OurRings3D.BLAZE | 6], "of his circles the one that went up, and no other blow has the sweep")
	own = _own(rings._rings[OurRings3D.BLAZE | 6])
	check(own.y == 18.0 and absf(own.z - 12.5 / 24.0) < 1e-3, "as wide as it hurt, as old as it is (%s)" % own)
	a.boss = null
	rings.follow(a, flat)


## An animal a snare can take has its ring, as wide as it is, which blinks; one that is held has a rope to the hand that threw it, and the flat game draws neither.
func _check_snare(rings: OurRings3D, a: Arena, flat: Flat3D, ground: Ground3D) -> void:
	var herd: Creatures = Creatures.mirror(a.data)
	var fox: CreatureSim = CreatureSim.new()
	fox.id = 3
	fox.kind = &"lamp_fox"
	fox.hp = fox.hp_max()
	fox.pos = Vector2(240, 200)
	herd.list.append(fox)
	a.herd = herd
	var rope: Snare3D = add_node(Snare3D.new()) as Snare3D
	rope.setup(ground)
	rings.follow(a, flat)
	check(not rings._rings.has(OurRings3D.SNARE | fox.id), "in good health: no ring")
	fox.hp = 4
	for beat: int in 2:
		fox.clock = CreatureView.GLOW_STEP_TICKS * beat
		rings.follow(a, flat)
		var m: MeshInstance3D = rings._rings[OurRings3D.SNARE | fox.id]
		check(_own(m).y == fox.num_f("hit_radius_px") + CreatureView.GLOW_MARGIN_PX and _own(m).z == float(beat), "its ring, and it blinks (%s)" % _own(m))
	rope.follow(herd, 1.0)
	check_eq(rope.shown(), 0, "no rope: nobody threw one")
	var thrower: Vector2 = Vector2(210, 180)
	herd.hold(fox, 20, Combat.body_point(thrower))
	for t: int in Capture.LEAVES_TICK - 1:
		rope.follow(herd, 1.0)
		check_eq(rope.shown(), 0, "his arm is not out yet")
	for t: int in 10:
		rope.follow(herd, 1.0)
		var look: ShaderMaterial = rope._ropes[0].material_override
		var from: Vector3 = look.get_shader_parameter(&"from")
		var way: Vector3 = look.get_shader_parameter(&"way")
		var whole: Vector3 = ground.at(fox.pos) - ground.at(thrower)
		var on: Vector2 = Vector2(way.x, way.z)
		check(Vector2(from.x, from.z).is_equal_approx(Vector2(ground.at(thrower).x, ground.at(thrower).z)), "from where he stands")
		check(absf(on.angle_to(Vector2(whole.x, whole.z))) < 0.01, "straight to the animal, however the ground is turned")
		check((t >= Snare3D.FLIES) == on.is_equal_approx(Vector2(whole.x, whole.z)), "tick %d: it is there when it has flown" % t)
	check_eq(rope.shown(), 1, "one rope")
	var view: CreatureView = add_node(CreatureView.new()) as CreatureView
	view.show_sim(fox)
	check(view.rope_to != Vector2i.ZERO and not view.halo.visible, "the flat game's are left out")
	fox.hold_ticks = 0
	rope.follow(herd, 1.0)
	check(rope.shown() == 0 and rope._since.is_empty(), "let go: none")
	a.herd = null
	rings.follow(a, flat)
	check(rings._rings.is_empty(), "no animals, no ring")


## What the rock of a wide dungeon hides of a ring is seen through it, fainter and told of the warnings as the rest is; on the surface, through houses and trees, it is not.
func _check_hidden(d: WorldData, a: Arena, flat: Flat3D, ground: Ground3D) -> void:
	var map: int = d.map_id
	for under: bool in [true, false] as Array[bool]:
		d.map_id = Config.MAP_DUNGEON if under else Config.MAP_SURFACE
		var rings: OurRings3D = OurRings3D.new()
		add_node(rings)
		rings.setup(d, ground)
		var z: Arena.Zone = a.add_zone(Arena.ZoneKind.BLESSING, Vector2(200, 200), 64.0, 600, 60, 1, 0)
		rings.follow(a, flat)
		var look: ShaderMaterial = rings._rings[z.id * 2].material_override
		check_eq(look.next_pass != null, under, "map %d: what is hidden of it" % d.map_id)
		if look.next_pass != null:
			var hidden: ShaderMaterial = look.next_pass
			check(hidden.shader.code.contains("depth_test_inverted") and hidden.shader.code.contains("stencil_mode read, compare_not_equal, 2;"), "only what is hidden, and not over the folk (test_look_ma: they leave the mark)")
			check_eq(hidden.get_shader_parameter(&"flat_size"), look.get_shader_parameter(&"flat_size"), "it knows where the warnings are")
			check_eq(Ready3D.ON[hidden.shader.resource_path], Ready3D.ON[look.shader.resource_path], "and is made ready on the same")
		a.zones.clear()
	d.map_id = map


## A prayer's circle: the rules' own, its dashes creep on while one may join and stop where they are when the turns begin.
func _check_prayer(rings: OurRings3D, flat: Flat3D) -> void:
	var view: PrayerView = PrayerView.new()
	view.show_circle(true, Vector2(240, 240), 30)
	check(view.shown and not view.visible, "here the flat game draws no circle")
	rings.follow(null, flat, null, view)
	var m: MeshInstance3D = rings._rings[OurRings3D.PRAYER]
	check_eq(m.get_instance_shader_parameter(&"kind"), int(OurRings3D.Kind.PRAYER), "it is the prayer's")
	_check_band(m, Config.PRAYER_CIRCLE_RADIUS_PX)
	var from: float = _own(m).z
	for s: int in [31, 0, 1, 2] as Array[int]:
		view.show_circle(true, Vector2(240, 240), s)
		for i: int in 40:
			rings.follow(null, flat, null, view)
	check(absf((_own(m).z - from) * (PrayerView.DASH + PrayerView.GAP) - 4.0) < 0.01, "four steps on, over the end of its count too (%s)" % _own(m))
	view.show_circle(true, Vector2(240, 240), 20)
	rings.follow(null, flat, null, view)
	var there: float = _own(m).z
	view.show_circle(true, Vector2(240, 240), 0)
	rings.follow(null, flat, null, view)
	check(absf(_own(m).z - there) < 1e-3, "the turns begin: they stay as they are")
	view.show_circle(false)
	rings.follow(null, flat, null, view)
	check(rings._rings.is_empty(), "and it goes with the prayer")
	view.free()


## The altar that is carried: how far its light would reach, where it would stand, and whether it may.
func _check_light(rings: OurRings3D, flat: Flat3D) -> void:
	var carried: AltarGhost = add_node(AltarGhost.new()) as AltarGhost
	carried.radius = 144.0
	rings.follow(null, flat, null, null, carried)
	check(rings._rings.is_empty(), "nothing is carried: no ring")
	for may: bool in [true, false] as Array[bool]:
		carried.show_at(Rect2i(14, 14, 3, 3), may)
		rings.follow(null, flat, null, null, carried)
		var m: MeshInstance3D = rings._rings[OurRings3D.LIGHT]
		check_eq(m.get_instance_shader_parameter(&"kind"), int(OurRings3D.Kind.LIGHT), "it is the light's")
		_check_band(m, 144.0)
		check_eq(_own(m).z, 0.0 if may else 1.0, "and says whether it may stand there")
		check_eq(rings._at[OurRings3D.LIGHT], Vector3(248, 248, 144), "round its middle")
	carried.radius = 192.0
	rings.follow(null, flat, null, null, carried)
	_check_band(rings._rings[OurRings3D.LIGHT], 192.0)  # its tier went up meanwhile
	carried.show_at(Rect2i(), false)
	rings.follow(null, flat, null, null, carried)
	check(rings._rings.is_empty(), "set down: it goes")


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
