extends "res://tests/base_test.gd"
## Sent: what is seen to leave the hand for a skill whose place the rules have at once: the rain's arrows go up, the mist's bottle and the forest's seed fly there,
## and only there are they seen and heard to break. The rules know nothing of it, and the flat game shows all of it at once as ever.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const FRAME: float = 1.0 / 60.0

var _a: Arena
var _p: Player
var _none: Array[Player] = []


func run() -> Array[String]:
	var was: MapCam = MapCam.now
	for look: MapCam in [MapCam.MA, MapCam.OLD] as Array[MapCam]:
		MapCam.now = look
		_check_arrows(look == MapCam.MA)
		_check_bottle(look == MapCam.MA)
		_check_heard(look == MapCam.MA)
	MapCam.now = was
	return failures


func _setup(class_id: String) -> void:
	var d: WorldData = C.open_world(Vector2i(40, 30))
	_a = K.kind_arena(d)
	_p = Player.new()
	_p.setup(d, class_id, C.feet(Vector2i(20, 15)))
	add_node(_p)


func _rising(s: Stuck3D) -> Array[Stuck3D.Arrow]:
	return s.flying.filter(func(one: Stuck3D.Arrow) -> bool: return one.trail == Stuck3D.Trail.RAIN and int(one.picture) != ShotArt.DIRS / 4)


func _check_arrows(dotted: bool) -> void:
	_setup("archer")
	var s: Stuck3D = add_node(Stuck3D.new()) as Stuck3D
	s.setup(_a.data, Ground3D.new())
	var rain: Arena.Strike = _a.add_strike(Arena.StrikeKind.ARROWS, _p.sim_position + Vector2(100, 0), 32.0, 15, 1, 0, _p.get_instance_id())
	var high: float = 0.0
	for age: int in rain.delay:
		rain.age = age
		s.follow(_a, null, FRAME)
		var up: Array[Stuck3D.Arrow] = _rising(s)
		if not dotted or age > Sent.TICKS:
			check(up.is_empty(), "none (%d)" % age)
			continue
		check_eq(up.size(), mini(age + 1, Sent.ARROWS), "one after another (%d)" % age)
		check(up[0].high > high and absf(up[0].picture - ShotArt.DIRS * 0.75) <= 2.0, "up, and it points there (%.1f, %d)" % [up[0].high, up[0].picture])
		high = up[0].high
		if age == 0:
			check(up[0].at == _p.sim_position and up[0].high == Config.SHOT_DRAW_LIFT_PX, "from him who shot (%s)" % up[0].at)
	check(high > 180.0 or not dotted, "out of the picture (%.0f px)" % high)
	_a.strikes.clear()
	s.follow(_a, null, FRAME)
	check(s._left.is_empty(), "and it is forgotten")
	_a.add_strike(Arena.StrikeKind.ARROWS, _p.sim_position, 32.0, 15, 1, 0, 0)
	_a.add_strike(Arena.StrikeKind.ROCKS, _p.sim_position, 32.0, 15, 1, 0, _p.get_instance_id())
	s.follow(_a, null, FRAME)
	check(_rising(s).is_empty(), "nobody is here who shot, and rocks come down alone")


func _check_bottle(dotted: bool) -> void:
	_setup("herbalist")
	var ground: Ground3D = Ground3D.new()
	var s: Stuck3D = add_node(Stuck3D.new()) as Stuck3D
	s.setup(_a.data, ground)
	var splash: Splash3D = add_node(Splash3D.new()) as Splash3D
	var z: Arena.Zone = _a.add_zone(Arena.ZoneKind.MIST, _p.sim_position + Vector2(90, 0), 32.0, 300, 30, 4, _p.get_instance_id())
	var blessing: Arena.Zone = _a.add_zone(Arena.ZoneKind.BLESSING, _p.sim_position, 32.0, 300, 30, 4, _p.get_instance_id())
	var last: float = -INF
	for age: int in Sent.TICKS + Config.SPLASH_SHOW_TICKS + 1:
		z.age = age
		s.follow(_a, null, FRAME)
		splash.follow(_a, ground)
		var flies: bool = dotted and age < Sent.TICKS
		check(Sent.flies(z) == flies and not Sent.flies(blessing), "on its way (%d)" % age)
		check_eq(s.flying.size(), int(flies), "one bottle (%d)" % age)
		if flies:
			check(s.flying[0].at.x > last and s.flying[0].at.x < z.pos.x and int(s.flying[0].picture - Stuck3D.FLASKS) / ShotArt.FLASK_FRAMES == Potions.Effect.HEAL, "nearer, one that heals")
			last = s.flying[0].at.x
		check_eq(splash.broken.size(), int(dotted and age >= Sent.TICKS and age < Sent.TICKS + Config.SPLASH_SHOW_TICKS), "it breaks there (%d)" % age)
	check(Sent.TICKS < Skills.num_i(Skills.HEALING_MIST, "interval_ticks"), "before it heals")
	check(Sent.TICKS < Skills.num_i(Skills.NIGHT_FOREST, "delay_ticks"), "and the seed before the forest")


func _check_heard(dotted: bool) -> void:
	_setup("herbalist")
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	var ears: SfxEars = SfxEars.new()
	ears.hear(_a, true)
	var z: Arena.Zone = _a.add_zone(Arena.ZoneKind.MIST, _p.sim_position, 32.0, 300, 30, 4, _p.get_instance_id())
	z.id = -5  # a guest's own, and another thing of his begins before it gets there
	for age: int in Sent.TICKS + 20:
		z.age = age
		sfx.clock_ms += 17
		if age == 3:
			_a.add_zone(Arena.ZoneKind.BLESSING, _p.sim_position, 32.0, 300, 30, 4, _p.get_instance_id()).id = -6
		ears.hear(_a, true)
		var there: bool = not dotted or age >= Sent.TICKS
		check_eq(sfx.played.get(&"mist", 0), int(there), "the mist is heard there, once (%d)" % age)
		check_eq(sfx.played.get(&"flask_break", 0), int(there and dotted), "and the bottle (%d)" % age)
	check_eq(sfx.played.get(&"blessing", 0), 1, "the other at once")
