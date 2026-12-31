extends "res://tests/base_test.gd"
## With the ground turned (MapCam.turns) what is drawn upright of a blow goes the way the blow goes in the picture: the blade of a skill round him and the stones where it
## lands, the bits off a shield and an armour, the rays on the side he was struck from, the chip beside the wall, what bursts behind the leader; a heretic's coal
## hangs at his hand. And it is heard from there. With the ground as it was all of it is as the map says.

const C := preload("res://tests/test_combat.gd")


func run() -> Array[String]:
	var was: MapCam = MapCam.now
	for look: MapCam in [MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.now = look
		_check_blade()
		_check_bits()
		_check_heard()
		_check_coal()
	MapCam.now = was
	return failures


func _check_blade() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var all: Node2D = add_node(Node2D.new()) as Node2D  # it lays what is on the ground beside the world's things
	var world: Node2D = Node2D.new()
	all.add_child(world)
	var v: CombatView = CombatView.new()
	world.add_child(v)
	v.setup(a, world)
	for way: Vector2i in Aim.SECTOR_OFFSETS:
		var to: Vector2 = Vector2(way).normalized()
		for kind: int in [Arena.BurstKind.CRUSH, Arena.BurstKind.SWEEP, Arena.BurstKind.HEAVY]:
			for age: int in [0, Config.SKILL_BURST_TICKS - 2]:
				a.bursts.clear()
				var b: Arena.Burst = a.add_burst(kind, Vector2(320, 320), SkillVfx.drawn_radius(SkillVfx.burst_sheet(kind, 26.0)))
				b.aim = Combat.aim_code(MapCam.now.on_map(to))
				b.arc_deg = 120.0
				b.age = age
				v.sync()
				var n: Node2D = v.bursts[b.id]
				var sp: Sprite2D = n.get_node(^"Sprite") as Sprite2D
				var what: String = "%d turns, %s, kind %d at %d" % [MapCam.now.turns, way, kind, age]
				check(absf(angle_difference(sp.rotation, to.angle())) < deg_to_rad(2.0), what + ": turned to where it goes in the picture (%.0f)" % rad_to_deg(sp.rotation))
				var lands: Vector2 = MapCam.now.in_picture(n.position - b.pos)
				check((sp.position + lands).length() < 1.5, what + ": round him still (%s, %s)" % [sp.position, lands])
				if kind == Arena.BurstKind.HEAVY and age > 0:
					check(lands.length() > 10.0 and lands.normalized().dot(to) > 0.99, what + ": the stones where it lands")


func _check_bits() -> void:
	var f: Feel = add_node(Feel.new()) as Feel
	var at: Vector2 = Vector2(320, 320)
	for way: Vector2i in Aim.SECTOR_OFFSETS:
		var to: Vector2 = Vector2(way).normalized()
		var from: Vector2 = at + MapCam.now.on_map(to) * 20.0
		var what: String = "%d turns, %s" % [MapCam.now.turns, way]
		check_eq(Feel.side_of(from, at), way, what + ": the side he is struck from")
		f._frame = -1
		f._shards(at, at.direction_to(from))
		var bits: Array[Feel.Shard] = []
		for c: Node in f.get_children():
			if c is Feel.Shard and not c.is_queued_for_deletion():
				bits.append(c)
				c.queue_free()
		check(bits.size() == Feel.SHARDS.size() and bits[1].way.dot(to) > 0.99, what + ": the shards fly off toward him who struck")
		if way.x != 0:
			var p: Player = Player.new()
			p.setup(C.open_world(Vector2i(40, 40)), "miner", from)
			check(signf(f._side_away(p, at)) == -signf(way.x), what + ": the chip on the other side of the wall's tile")
			p.free()
		var off: Vector2 = MapCam.now.on_map(to * Vector2(4.0, 20.0))
		check_eq(LeaderArt.behind(at + off, at), way.y < 0, what + " of the leader: whether it is behind him")


func _check_heard() -> void:
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	var cam: Camera2D = Camera2D.new()
	add_node(cam)
	cam.global_position = Vector2(300, 300)
	cam.make_current()
	cam.force_update_scroll()
	var middle: Vector2 = cam.get_screen_center_position()
	for way: Vector2i in Aim.SECTOR_OFFSETS:
		var to: Vector2 = Vector2(way).normalized() * 80.0
		check(sfx._heard_at(middle + MapCam.now.on_map(to)).distance_to(middle + to) < 0.1, "%d turns, %s: heard from where it is seen" % [MapCam.now.turns, way])
	cam.queue_free()
	sfx.queue_free()


func _check_coal() -> void:
	var h: Heretic = add_node(Heretic.new()) as Heretic
	h.facing = RigData.Dir.EAST
	var at: Vector3 = Embers3D.off(h).rotated(Vector3.UP, -MapCam.now.yaw)  # as the camera has it
	check(absf(at.x - Embers3D.HAND.x * Ground3D.PX) < 0.001 and absf(at.z) < 0.001, "%d turns: his coal is to the picture's right of him (%s)" % [MapCam.now.turns, at])
