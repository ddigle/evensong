extends "res://tests/base_test.gd"
## The picture's ways and the map's (MapCam.key, on_map, in_picture, side; Combat.look_from): the same as they are for every camera there is, and each other's
## turn for one that has the ground turned under it. What goes by them: the keys, the stick, the words for the eight ways, who the mouse is on.

const C := preload("res://tests/test_combat.gd")

var _was: MapCam


func run() -> Array[String]:
	_was = MapCam.now
	_check_straight()
	_check_turned()
	_check_words()
	_check_hands()
	_check_mouse()
	_check_lines()
	_check_looks()
	_check_dashes()
	MapCam.now = _was
	Combat.look_from(null)
	return failures


static func _turned() -> MapCam:
	return MapCam.new(30.0, 28.0, 1.0, 1.0, 0.6, MapCam.SHARE).turned_by(1)


func _check_straight() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	for cam: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.CAVE] as Array[MapCam]:
		MapCam.now = cam
		var same: bool = cam.turns == 0
		for i: int in 2000:
			var v: Vector2 = Vector2(rng.randf_range(-900.0, 900.0), rng.randf_range(-900.0, 900.0))
			var w: Vector3 = Vector3(v.x, rng.randf(), v.y)
			same = same and cam.on_map(v) == v and cam.in_picture(v) == v and cam.turned(w) == w
		for i: int in 8:
			same = same and cam.key(Aim.SECTOR_OFFSETS[i]) == Aim.SECTOR_OFFSETS[i] and cam.side(i) == i and NamesKo.side(i) == NamesKo.COMPASS[i]
		check(same and cam.key(Vector2i.ZERO) == Vector2i.ZERO, "tilt %.1f: every way is its own, to the bit" % cam.tilt)
	for map: WorldData in [null, C.open_world()] as Array[WorldData]:
		Combat.look_from(map)
		check(Combat.lifted(14.0) == Vector2(0.0, -14.0) and Combat.lifted(1.0) == Vector2.UP, "up in the picture is north, a px for each")


func _check_turned() -> void:
	var cam: MapCam = _turned()
	check(cam.key(Vector2i.UP) == Vector2i(-1, -1) and cam.key(Vector2i.RIGHT) == Vector2i(1, -1), "up in the picture is northwest, right is northeast")
	check_eq(cam.key(Vector2i.ZERO), Vector2i.ZERO, "none is none")
	for i: int in 8:
		var way: Vector2 = Vector2.from_angle(i * PI / 4.0)
		check(Vector2(cam.key(Aim.SECTOR_OFFSETS[i])).normalized().is_equal_approx(cam.on_map(way)), "way %d: a key goes where the picture shows it" % i)
		check(cam.in_picture(way).is_equal_approx(Vector2.from_angle(cam.side(i) * PI / 4.0)), "way %d of the map: said as it is seen" % i)
	for i: int in 64:
		var v: Vector2 = Vector2.from_angle(i * 0.37) * (i + 1.0)
		check(cam.in_picture(cam.on_map(v)).is_equal_approx(v), "there and back (%s)" % v)
	var half: MapCam = _turned().turned_by(4)
	check(half.key(Vector2i(1, 1)) == Vector2i(-1, -1) and half.side(0) == 4 and _turned().turned_by(8).turns == 0, "halfway round, and all the way")


func _check_words() -> void:
	MapCam.now = _turned()
	check(NamesKo.side(Procession.compass(Vector2.UP)) == "북동쪽" and NamesKo.ring_grew(Vector2.UP) == NamesKo.RING_GREW.format({"way": "북동쪽"}), "the map's north is up and right")
	var green: PackedStringArray = [NamesKo.next_place_bench_green(), NamesKo.next_place(&"relic_bench", true, true)]
	check(Array(green).all(func(s: String) -> bool: return s.contains("광장 남서쪽 풀밭") and UiText.width(s) + 2 * Hud.NEXT_STEP_PAD <= MapCam.MA.screen().x / 2),
		"the river village's green is said where it is seen, and still fits its line: %s" % green)
	for why: String in NamesKo.REFUSALS_GREEN:
		var said: String = NamesKo.refusal(why, "", true)
		check(said.contains("광장 남서쪽 풀밭") and UiText.width(said) <= 480 - 2 * InfoCard.MARGIN, "and by a refusal: %s" % said)
	var ways: PackedStringArray = []
	for line: String in FileAccess.get_file_as_string("res://ui/names_ko.gd").split("\n"):
		if not line.begins_with("const COMPASS") and not line.strip_edges().begins_with("#") and ["동쪽", "서쪽", "남쪽", "북쪽"].any(func(w: String) -> bool: return line.contains(w)):
			ways.append(line.strip_edges().left(60))
	check(ways.is_empty(), "no line has a way of the map in it: %s" % ways)
	check_eq(NamesKo.deer_tomorrow(RigData.Dir.WEST), NamesKo.DEER_TOMORROW.format({"way": "북서쪽"}), "its west up and left")
	check_eq(NamesKo.road_out(Vector2.RIGHT), NamesKo.ROAD_OUT.format({"way": "남동쪽", "key": GameSettings.action_label(&"interact")}), "its east down and right")
	# Nobody reads COMPASS himself (NamesKo.side): the word would be the map's, not the picture's.
	var by_itself: PackedStringArray = []
	var dirs: PackedStringArray = ["res://"]
	var read: int = 0
	while not dirs.is_empty():
		var dir: String = dirs[0]
		dirs.remove_at(0)
		for sub: String in DirAccess.get_directories_at(dir):
			if sub != "tests" and not sub.begins_with("."):
				dirs.append(dir.path_join(sub))
		for file: String in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				read += 1
				for i: int in FileAccess.get_file_as_string(dir.path_join(file)).count("COMPASS["):
					by_itself.append(file)
	check(read > 100 and by_itself == PackedStringArray(["names_ko.gd"]), "%d files read, COMPASS[ in: %s" % [read, by_itself])
	MapCam.now = MapCam.LAND
	for dir: int in 4:
		check_eq(NamesKo.deer_tomorrow(dir), NamesKo.DEER_TOMORROW.format({"way": ["남쪽", "동쪽", "북쪽", "서쪽"][dir]}), "straight: as it was")


## The keys walk and the right stick aims where the picture shows it.
func _check_hands() -> void:
	var cam: MapCam = _turned()
	var p: Player = Player.new()
	p.setup(C.open_world(), "paladin", Vector2(100, 160))
	add_node(p)
	MapCam.now = cam
	Input.action_press("move_right")
	check_eq(Player.read_input(), Vector2i(1, -1), "right in the picture")
	check_eq(Player.read_input(true), Vector2i(1, 0), "a prayer's answer is the arrow itself")
	Input.action_release("move_right")
	var aim: Vector2 = Pad._aim
	var tilt: float = Pad._tilt
	Pad._tilt = 1.0
	for i: int in 32:
		Pad._aim = Vector2.from_angle(TAU * i / 32.0)
		var over: Vector2 = Pad.aim_point(p) - Pad._aim_from(p)
		check(absf(Ground3D.on_screen(cam.in_picture(over)).angle_to(Pad._aim)) < 0.002 and absf(over.length() - Pad.AIM_FAR_PX) < 0.01, "the stick's way %d: seen to go so, as far each way" % i)
	Pad._aim = Vector2.ZERO
	p.facing = RigData.Dir.EAST
	p.shown.keep(p.facing)
	check((Pad.aim_point(p) - Pad._aim_from(p)).normalized().is_equal_approx(Vector2.RIGHT), "at rest: the way he faces, which is the map's")
	Pad._aim = aim
	Pad._tilt = tilt
	# A glance at something on the map (PlayerCamera): the straight camera's own, turned.
	var straight: MapCam = _turned().turned_by(0)
	for i: int in 16:
		var at: Vector2 = Vector2.from_angle(TAU * i / 16.0) * 1200.0  # off the screen every way (it shows more of the ground up and down than aside)
		MapCam.now = cam
		var goes: Vector2 = PlayerCamera._shift(Vector2(20.0, -30.0), at, Vector2(640, 360))
		MapCam.now = straight
		check(goes.distance_to(cam.on_map(PlayerCamera._shift(cam.in_picture(Vector2(20.0, -30.0)), cam.in_picture(at), Vector2(640, 360)))) < 0.01 and goes.length() > 1.0,
			"a glance %d goes where the picture shows it (%s)" % [i, goes])
	MapCam.now = cam


## A look from the eye onto a figure's picture, for any camera: so far beside him and so far up him, as the rules' box has it (Combat.shot_hits_body).
func _check_mouse() -> void:
	var cards: Cards3D = add_node(Cards3D.new()) as Cards3D
	cards.ground = Ground3D.new()
	for feet: Vector2 in [Vector2(300, 200), Vector2(306, 212), Vector2(290, 214)] as Array[Vector2]:
		var c: Cards3D.Card = Cards3D.Card.new()
		c.node = add_node(Heretic.new()) as Node2D
		c.mesh = add_node(MeshInstance3D.new()) as MeshInstance3D
		c.at = feet
		cards._alive.append(c)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	for cam: MapCam in [MapCam.LAND, MapCam.CAVE, _turned()] as Array[MapCam]:
		MapCam.now = cam
		Combat._up = cam.on_map(Vector2.UP)
		var eye: Vector3 = cards.ground.at(Vector2(300, 205)) + cam.back() * 40.0
		var met: int = 0
		var off: PackedStringArray = []
		for i: int in 600:
			var c: Cards3D.Card = cards._alive[i % 3]
			var aside: float = rng.randf_range(-Config.BODY_HIT_RADIUS_PX - 4.0, Config.BODY_HIT_RADIUS_PX + 4.0)
			var high: float = rng.randf_range(-4.0, Config.BODY_HIT_HEIGHT_PX + 4.0)
			var spot: Vector3 = cards.ground.at(c.at) + (cam.turned(Vector3.RIGHT) * aside + Vector3.UP * high / cam.rise) * Ground3D.PX
			var dir: Vector3 = eye.direction_to(spot)
			var on_floor: Vector2 = Ground3D.px_of(eye - dir * (eye.y / dir.y))
			var got: Vector2 = cards.pointed_at(eye, dir, on_floor)
			var inside: bool = absf(aside) < Config.BODY_HIT_RADIUS_PX - 0.01 and high > 0.01 and high < Config.BODY_HIT_HEIGHT_PX - 0.01
			if got == Vector2.INF:
				if inside:
					off.append("missed %.1f, %.1f of %s" % [aside, high, c.at])
				continue
			met += 1
			var ground: Vector2 = got - Combat.lifted(Config.SHOT_DRAW_LIFT_PX)
			if not cards._alive.any(func(o: Cards3D.Card) -> bool: return Combat.shot_hits_box(ground, o.at, Config.BODY_HIT_RADIUS_PX + 0.01, Config.BODY_HIT_HEIGHT_PX + 0.01)):
				off.append("%s is on nobody" % got)
		check(met > 300 and off.is_empty(), "tilt %.1f, turned %d: %d met, %d off: %s" % [cam.tilt, cam.turns, met, off.size(), ", ".join(off.slice(0, 3))])
		# One alone: the very point.
		var all: Array[Cards3D.Card] = cards._alive.duplicate()
		cards._alive.assign([all[0]])
		for at: Vector2 in [Vector2(0, 14), Vector2(-5, 3), Vector2(5, 24)] as Array[Vector2]:
			var spot: Vector3 = cards.ground.at(all[0].at) + (cam.turned(Vector3.RIGHT) * at.x + Vector3.UP * at.y / cam.rise) * Ground3D.PX
			var got: Vector2 = cards.pointed_at(eye, eye.direction_to(spot), Vector2(300, 100) if cam.turns == 0 else all[0].at + cam.on_map(Vector2(0, -90)))
			check(got.distance_to(all[0].at + cam.on_map(Vector2(at.x, -at.y))) < 0.01, "turned %d: %s of him is %s" % [cam.turns, at, got])
		cards._alive.assign(all)
	Combat.look_from(null)


## Whoever has his feet on the line a crossbow lays down or within 5 px of it is hit by its bolt, whichever way it goes, and nobody 24 px to either side.
func _check_lines() -> void:
	MapCam.now = MapCam.OLD
	check(BossFightView.line_off() == Vector2(0.0, -Config.SHOT_DRAW_LIFT_PX), "straight: it goes where the bolt is drawn")
	MapCam.now = _turned()
	Combat._up = MapCam.now.on_map(Vector2.UP)
	var wrong: PackedStringArray = []
	for i: int in 16:
		var dir: Vector2 = Vector2.from_angle(i * TAU / 16.0)
		var from: Vector2 = Vector2(400, 300)
		var feet: Vector2 = from + dir * 60.0 + BossFightView.line_off() - Combat.body_point(Vector2.ZERO)
		for aside: float in [-24.0, -5.0, 0.0, 5.0, 24.0]:
			var hit: bool = false
			for d: int in 121:
				hit = hit or Combat.shot_hits_body(from + dir * d, feet + dir.orthogonal() * aside)
			if hit != (absf(aside) < 10.0):
				wrong.append("%d degrees, %d px beside it" % [roundi(rad_to_deg(dir.angle())), int(aside)])
	check(wrong.is_empty(), "turned: who stands on the line is hit, and who is well beside it is not (%s)" % ", ".join(wrong))
	Combat.look_from(null)


## Whoever dashes while he aims another way is drawn going the way he dashes, and the rules have him face the mouse all along; over, he is drawn to the mouse again.
func _check_dashes() -> void:
	const TICK: float = 1.0 / Config.NET_TICK_RATE
	const OWN: Dictionary[int, int] = {0: RigData.Dir.EAST, 2: RigData.Dir.SOUTH, 4: RigData.Dir.WEST, 6: RigData.Dir.NORTH}  # Aim.Sector's straight ones
	var d: WorldData = C.open_world(Vector2i(60, 60))
	for turned: bool in [false, true]:
		MapCam.now = _turned() if turned else MapCam.LAND
		var wrong: PackedStringArray = []
		var backward: int = 0
		for class_id: String in ["paladin", "archer"] as Array[String]:
			for way: int in 8:
				for mouse: int in 8:
					for strikes: bool in [false, true]:
						var p: Player = Player.new()
						p.setup(d, class_id, Vector2(480, 480))
						p.inventory.slots[0] = ItemStack.new(Combat.class_weapon(class_id), 1, ItemDB.Grade.NONE)
						p.inventory.select(0)
						var what: String = "%s %s dashes %d, the mouse at %d%s: " % ["turned" if turned else "straight", class_id, way, mouse, ", striking" if strikes else ""]
						var to: Vector2 = Vector2(Aim.SECTOR_OFFSETS[mouse]).normalized() * 90.0
						for i: int in 8:
							p.tick_controls(Vector2i.ZERO, Combat.aim_origin(p.sim_position) + to, true, strikes and i == 0, strikes, TICK)
						var stood: Array[int] = [p.shown.sector, p.character.direction, p.character.side]
						p.tick_controls(Aim.SECTOR_OFFSETS[way], Combat.aim_origin(p.sim_position) + to, true, false, false, TICK, true)
						if not p.vitals.dashing():
							wrong.append(what + "no dash")
						while p.vitals.dashing():
							var faces: Vector2 = Vector2(PlayerSim.facing_vector(p.facing))
							backward += int(faces.dot(Vector2(Aim.SECTOR_OFFSETS[way])) < 0.0)
							if faces.dot(to) < 0.0:
								wrong.append(what + "the rules turned him from the mouse")
							if p.shown.sector != way or p.character.side != (MapCam.now.side(way) if turned else -1):
								wrong.append(what + "shown %d" % p.shown.sector)
							var seen: int = MapCam.now.side(way)
							var pictures: Array = [OWN[seen]] if seen % 2 == 0 else [OWN[way]] if turned else [OWN[seen - 1], OWN[(seen + 1) % 8]]
							if not pictures.has(p.character.direction):
								wrong.append(what + "the picture %d" % p.character.direction)
							p.tick_controls(Vector2i.ZERO, Combat.aim_origin(p.sim_position) + to, true, false, false, TICK)
						p.tick_controls(Vector2i.ZERO, Combat.aim_origin(p.sim_position) + to, true, false, false, TICK)
						var after: Array[int] = [p.shown.sector, p.character.direction, p.character.side]
						if after != stood:
							wrong.append(what + "after it %s, not %s" % [after, stood])
						for i: int in Config.DASH_COOLDOWN_TICKS + Config.DASH_TICKS:
							p.tick_controls(Vector2i.ZERO, Combat.aim_origin(p.sim_position) + to, true, false, false, TICK)
						p.vitals.stamina = Config.STAMINA_MAX
						p.tick_controls(Aim.SECTOR_OFFSETS[way], Combat.aim_origin(p.sim_position) + to, true, false, false, TICK, true)
						while p.vitals.dashing():  # and the mouse let be before it is over: he stands as the rules have him
							p.tick_controls(Vector2i.ZERO, Combat.aim_origin(p.sim_position) + to, false, false, false, TICK)
						var plain: WayShown = WayShown.new()
						plain.sector = p.shown.sector
						if p.character.direction != (plain.picture(p.facing) if turned else p.facing) or absi(posmod(p.shown.sector - WayShown.OF_FACING[p.facing] + 4, 8) - 4) > 1:
							wrong.append(what + "left standing, the picture %d, he looks %d" % [p.character.direction, p.shown.sector])
						p.free()
		check(wrong.is_empty() and backward > 0, "%s: a dash is drawn the way it goes (%d ticks of them with his back to the mouse): %d wrong %s" % [
			"turned" if turned else "straight", backward, wrong.size(), wrong.slice(0, 6)])


## With the ground turned the rules' four ways are the picture's diagonals (WayShown): what is drawn, a standing dash and a controller at rest go by the
## way he went or struck, one of eight. Straight, all is the rules'.
func _check_looks() -> void:
	const TICK: float = 1.0 / Config.NET_TICK_RATE
	const PICTURES: Dictionary[Vector2i, int] = {Vector2i.RIGHT: RigData.Dir.EAST, Vector2i.LEFT: RigData.Dir.WEST, Vector2i.UP: RigData.Dir.NORTH,
		Vector2i.DOWN: RigData.Dir.SOUTH}
	var d: WorldData = C.open_world(Vector2i(60, 60))
	for turned: bool in [false, true]:
		MapCam.now = _turned() if turned else MapCam.LAND
		for before: Vector2i in Aim.SECTOR_OFFSETS:  # whichever way he came
			for seen: Vector2i in Aim.SECTOR_OFFSETS:
				var p: Player = Player.new()
				p.setup(d, "archer", Vector2(480, 480))
				var way: Vector2i = MapCam.now.key(seen)
				var idle: Vector2 = Vector2(480, 480)
				for i: int in 10:
					p.tick_controls(MapCam.now.key(before), idle, false, false, false, TICK)
				var changes: int = 0
				p.tick_controls(way, idle, false, false, false, TICK)
				for i: int in 60:
					var was: int = p.character.direction
					p.tick_controls(way, idle, false, false, false, TICK)
					changes += int(p.character.direction != was)
				var what: String = "%s, %s after %s" % ["turned" if turned else "straight", seen, before]
				if not turned:
					check(p.character.direction == p.facing and p.looks() == PlayerSim.facing_vector(p.facing) and changes == 0, what + ": the rules' facing")
					p.free()
					continue
				check(p.looks() == way and changes <= 1, "%s: he looks where he goes (%s), and stays so (%d changes)" % [what, p.looks(), changes])
				if PICTURES.has(seen):
					check_eq(p.character.direction, PICTURES[seen], what + ": the picture's own side of him")
				if seen.x != 0 and seen.y != 0:
					for i: int in 3:  # the two keys are never let go in one tick
						p.tick_controls(MapCam.now.key(Vector2i(seen.x, 0)), idle, false, false, false, TICK)
				p.tick_controls(Vector2i.ZERO, idle, false, false, false, TICK)
				check_eq(p.looks(), way, what + ": and standing")
				var pad: bool = Pad.on
				Pad.on = true
				check(Combat.aim_origin(p.sim_position).direction_to(Pad.aim_point(p)).is_equal_approx(Vector2(way).normalized()) \
						or p.sim_position.direction_to(Pad.aim_point(p)).is_equal_approx(Vector2(way).normalized()), what + ": a stick at rest points there")
				Pad.on = pad
				var from: Vector2 = p.sim_position
				p.tick_controls(Vector2i.ZERO, idle, false, false, false, TICK, true)
				check(p.vitals.dashing() and p.sim_position.distance_to(from) > 1.0 and from.direction_to(p.sim_position).dot(Vector2(way).normalized()) > 0.999, what + ": a standing dash goes there")
				while p.vitals.dashing():
					p.tick_controls(Vector2i.ZERO, idle, false, false, false, TICK)
				from = p.sim_position
				p.tick_controls(Vector2i.ZERO, idle, false, false, false, TICK, true)
				check(not p.vitals.dashing() and p.sim_position == from and not p.walking, what + ": one that does not go moves him not a step")
				p.free()
	# Straight to the picture's right the mouse is on the edge between two of the rules' four.
	var q: Player = Player.new()
	q.setup(d, "archer", Vector2(480, 480))
	var flips: int = 0
	var rules: int = 0
	for i: int in 60:
		var at: Vector2 = q.sim_position + MapCam.now.on_map(Vector2.from_angle(deg_to_rad(4.0 if i % 2 == 0 else -4.0))) * 80.0
		var drawn: int = q.character.direction
		var faces: int = q.facing
		q.tick_controls(Vector2i.ZERO, at, true, false, false, TICK)
		if i > 0:
			flips += int(q.character.direction != drawn)
			rules += int(q.facing != faces)
	check(flips == 0 and rules > 10 and q.character.direction == RigData.Dir.EAST, "a mouse shaking there: the rules turn %d times, the picture %d" % [rules, flips])
	q.free()
	# A blow straight to one side of the picture, the mouse near or far: the rules face from the feet to the tile, the blow goes from the body, and near by the two
	# lie a quarter apart now and then. He is seen to strike there all the same.
	Combat._up = MapCam.now.on_map(Vector2.UP)
	var wrong: PackedStringArray = []
	var apart: int = 0
	for class_id: String in ["archer", "paladin"] as Array[String]:
		for seen: Vector2i in PICTURES:
			for far: int in range(12, 90, 12):
				for deg: int in range(-32, 33, 8):
					for before: Vector2i in [-seen, Vector2i(seen.y, seen.x)] as Array[Vector2i]:
						var s: Player = Player.new()
						s.setup(d, class_id, Vector2(480, 480))
						s.inventory.slots[0] = ItemStack.new(Combat.class_weapon(class_id), 1, ItemDB.Grade.NONE)
						s.inventory.select(0)
						s.tick_controls(MapCam.now.key(before), Vector2(480, 480), false, false, false, TICK)
						var to: Vector2 = MapCam.now.on_map(Vector2(seen).rotated(deg_to_rad(deg))) * far
						if (Combat.aim_origin(s.sim_position) + to).distance_to(s.sim_position) < 16.0:  # on himself
							s.free()
							continue
						s.tick_controls(Vector2i.ZERO, Combat.aim_origin(s.sim_position) + to, true, true, true, TICK)
						s.tick_controls(Vector2i.ZERO, Combat.aim_origin(s.sim_position) + to, true, false, false, TICK)
						if s.action_anim < 0:
							wrong.append("no blow")
						var off: int = absi(posmod(Aim.sector(Combat.aim_vector(s.action_aim), 0) - WayShown.OF_FACING[s.facing] + 4, 8) - 4)
						apart += int(off == 2)
						if absi(posmod(s.shown.sector - Aim.sector(Combat.aim_vector(s.action_aim), 0) + 4, 8) - 4) > 1:
							wrong.append("%s %s %d px %d deg: a body of eight ways looks %d" % [class_id, seen, far, deg, s.shown.sector])
						var drawn: Array[int] = [s.character.direction]
						for i: int in 60:  # to its end and after it: he does not turn
							s.tick_controls(Vector2i.ZERO, Combat.aim_origin(s.sim_position) + to, false, false, false, TICK)
							if not drawn.has(s.character.direction):
								drawn.append(s.character.direction)
						if s.action_anim >= 0:
							wrong.append("the blow has no end")
						if drawn != [PICTURES[seen]]:
							wrong.append("%s %s %d px %d deg from %s: %s" % [class_id, seen, far, deg, before, drawn])
						s.free()
	check(wrong.is_empty() and apart > 0, "a blow straight to a side of the picture is seen to go there (%d times a quarter from the rules' facing): %d wrong %s" % [apart, wrong.size(), wrong.slice(0, 6)])
	Combat.look_from(null)
