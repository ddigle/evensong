extends "res://tests/base_test.gd"
## A wide dungeon's warnings (DeepWarn, R112): that the shape drawn on the floor on a telegraph's last tick is where the blow then lands. Everywhere round the
## shape stands somebody, the fight goes on by its own rules, and who is hurt is compared with DeepSign.covers(). The shader draws the same numbers.

const B = preload("res://tests/test_boss.gd")
const B2 = preload("res://tests/test_boss2.gd")
const C = preload("res://tests/test_combat.gd")
const K = preload("res://tests/test_kinds.gd")

const CROWD: int = 160
const EDGE_PX: float = 1.5  ## so near the edge a run's whole-px steps and the feet's place decide
const FAR_PX: float = 400.0

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_shapes()
	_check_circles()
	_check_runs()
	_check_lines()
	_check_boss()
	_check_quiet()
	_check_breath()
	_check_dark()
	_check_land()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "paladin", at)
	_nodes.append(p)
	return p


static func _of(all: Array[DeepSign], shape: DeepSign.Shape) -> Array[DeepSign]:
	return all.filter(func(s: DeepSign) -> bool: return s.shape == shape)


## Places round `signs`, in them and outside, none on an edge.
static func _places(signs: Array[DeepSign]) -> Array[Vector2]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var out: Array[Vector2] = []
	while out.size() < CROWD:
		var s: DeepSign = signs[rng.randi() % signs.size()]
		var at: Vector2 = s.at + s.dir * rng.randf_range(-0.2, 1.2) * s.length + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 1.7) * maxf(s.wide, 4.0)
		var clear: bool = true
		for o: DeepSign in signs:
			for k: int in 8:
				clear = clear and o.covers(at) == o.covers(at + Vector2.from_angle(TAU * k / 8.0) * EDGE_PX)
		if clear:
			out.append(at)
	return out


static func _covered(signs: Array[DeepSign], at: Vector2) -> bool:
	return signs.any(func(s: DeepSign) -> bool: return s.covers(at))


## The blow of `a`'s next `ticks` on a crowd round `signs`.
func _compare(a: Arena, signs: Array[DeepSign], ticks: int, what: String) -> void:
	if signs.is_empty():
		fail("%s: nothing is drawn" % what)
		return
	var crowd: Array[Player] = []
	for at: Vector2 in _places(signs):
		crowd.append(_player(a.data, at))
	for i: int in ticks:
		a.step(crowd)
	var in_it: int = 0
	var wrong: Array[Vector2] = []
	for p: Player in crowd:
		var covered: bool = _covered(signs, p.sim_position)
		in_it += int(covered)
		if covered != (p.vitals.hp < Config.PLAYER_HP_MAX):
			wrong.append(p.sim_position - signs[0].at)
	check(wrong.is_empty(), "%s: %d stand where the drawing and the blow differ (%s)" % [what, wrong.size(), wrong.slice(0, 4)])
	check(in_it > CROWD / 10 and in_it < CROWD * 9 / 10, "%s: some stand in it and some not (%d of %d)" % [what, in_it, CROWD])


func _check_shapes() -> void:
	_check_fills()
	var beam: DeepSign = DeepSign.lane(Vector2.ZERO, Vector2.RIGHT, 40.0, 8.0, 0.5)
	var body: DeepSign = DeepSign.run(Vector2.ZERO, Vector2.RIGHT, 40.0, 8.0, 0.5)
	check(beam.covers(Vector2(39, 7)) and not beam.covers(Vector2(41, 0)) and not beam.covers(Vector2(-1, 0)), "a beam's lane ends square")
	check(body.covers(Vector2(47, 0)) and body.covers(Vector2(-7, 0)) and not body.covers(Vector2(47, 7)), "a run's ends round")
	check(DeepSign.link(Vector2.ZERO, DeepSign.circle(Vector2(10, 0), 8.0, 0.0)) == null, "no line to what he stands on")


func _kind(kind: StringName, elite: bool = false) -> Array:
	var d: WorldData = C.open_world(Vector2i(48, 40))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(20, 20)), kind, elite)
	return [a, h]


func _check_circles() -> void:
	for kind: StringName in [HereticSim.BLOATED, HereticSim.FIREBOMB] as Array[StringName]:
		var made: Array = _kind(kind)
		var a: Arena = made[0]
		var h: HereticSim = made[1]
		h.attack_at = h.pos + Vector2(140, 30)  # farther than it can throw
		a._start_attack(h, h.attack_at - h.pos)
		var nobody: Array[Player] = []
		while h.state_ticks < h.telegraph() - 1:
			a.step(nobody)
		var before: Array[DeepSign] = _of(DeepWarn.signs(a), DeepSign.Shape.CIRCLE)
		_check_flat(a, kind)
		if kind == HereticSim.FIREBOMB:
			while a.bombs.is_empty() or a.bombs[0].progress() < 0.9:
				a.step(nobody)
			var flying: Array[DeepSign] = _of(DeepWarn.signs(a), DeepSign.Shape.CIRCLE)
			check(flying.size() == 1 and before.size() == 1 and flying[0].at.distance_to(before[0].at) < 0.01 and flying[0].fill > before[0].fill,
				"the flask in the air: the same circle, fuller")
			_check_flat(a, &"flask")
			_check_drawn_anew(a, &"flask")
		_compare(a, before, 12, kind)


## Outside a new dungeon the same circles are on the ground.
func _check_flat(a: Arena, what: StringName) -> void:
	var there: Array[Vector4] = HereticKindsView.reaches(a)
	var here: Array[DeepSign] = _of(DeepWarn.signs(a), DeepSign.Shape.CIRCLE)
	if check(there.size() == 1 and here.size() == 1, "%s: one circle in either picture (%s)" % [what, there]):
		check(there[0].is_equal_approx(Vector4(here[0].at.x, here[0].at.y, here[0].wide, here[0].fill)) and there[0].w > 0.0,
			"%s: the same in both (%s; %s %s %s)" % [what, there[0], here[0].at, here[0].wide, here[0].fill])


## What fills the circles up: each view's own, and those of the others that reach them, are counted together.
func _check_fills() -> void:
	var ground: Node2D = Node2D.new()
	add_node(ground)
	var f: WarnFills = WarnFills.under(ground)
	var mat: ShaderMaterial = f.material
	f.fill([Vector3(100, 100, 20), Vector3(110, 100, 8)], [Vector3(130, 100, 20), Vector3(400, 100, 20)])
	check(f.visible and f.show_behind_parent, "drawn under the rings")
	check_eq([mat.get_shader_parameter(&"others"), mat.get_shader_parameter(&"count")], [1, 3], "the far one is left out")
	check(f._box.encloses(Rect2(80, 80, 40, 40)), "all of the largest is in the picture (%s)" % f._box)
	f.fill([] as Array[Vector3], [Vector3(130, 100, 20)])
	check(not f.visible, "none of its own: nothing drawn")


## Its picture is drawn again on every tick on which a circle fills.
func _check_drawn_anew(a: Arena, what: StringName) -> void:
	var view: HereticKindsView = HereticKindsView.new()
	view.arena = a
	var had: Array = view._ground_key()
	check_eq(view._ground_key(), had, "%s: nothing new, nothing drawn" % what)
	a._step_kind_fx([] as Array[Player])
	check(view._ground_key() != had, "%s: fuller, drawn again" % what)


func _check_runs() -> void:
	for kind: StringName in [HereticSim.FLAGELLANT, HereticSim.HOUND] as Array[StringName]:
		for walled: bool in [false, true]:
			var signs: Array[DeepSign] = []
			var places: Array[Vector2] = []
			var wrong: Array[Vector2] = []
			for i: int in 48:  # one at a time: the first it hits ends the run
				var made: Array = _kind(kind)
				var a: Arena = made[0]
				var h: HereticSim = made[1]
				if walled:
					for y: int in range(14, 30):
						C.wall(a.data, Vector2i(23, y))
				a._start_attack(h, Vector2(3, 1))
				h.state_ticks = h.telegraph() - 1
				signs = _of(DeepWarn.signs(a), DeepSign.Shape.LANE)
				if places.is_empty():
					places = _places(signs)
				var p: Player = _player(a.data, places[i])
				if walled and p.sim_position.x > 23 * Config.TILE - 6:
					continue  # behind the wall
				var one: Array[Player] = [p]
				while h.state == HereticSim.State.ATTACK and not h.stunned():
					a.step(one)
				if _covered(signs, places[i]) != (p.vitals.hp < Config.PLAYER_HP_MAX):
					wrong.append(places[i] - h.home)
			check(signs.size() == 1 and wrong.is_empty(), "%s, a wall %s: %d differ (%s)" % [kind, walled, wrong.size(), wrong.slice(0, 4)])


## A bolt's line goes from feet to feet as far as the bolt flies.
func _check_lines() -> void:
	for kind: StringName in [HereticSim.CROSSBOW, HereticSim.ROOT] as Array[StringName]:
		for elite: bool in [false, true]:
			var made: Array = _kind(kind, elite)
			var a: Arena = made[0]
			var h: HereticSim = made[1]
			C.wall(a.data, Vector2i(26, 21))
			a._start_attack(h, Vector2(6, 1))
			h.state_ticks = h.telegraph() - 1
			var lines: Array[DeepSign] = _of(DeepWarn.signs(a), DeepSign.Shape.LINE)
			var nobody: Array[Player] = []
			a.step(nobody)
			var shot: Array[BossFight.Bolt] = a.bolts + a.spits
			check_eq(shot.size(), lines.size(), "%s, elite %s: a line for each" % [kind, elite])
			for i: int in 200:
				a.step(nobody)
			for i: int in mini(shot.size(), lines.size()):
				var end: Vector2 = lines[i].at + lines[i].dir * lines[i].length
				var flew: Vector2 = shot[i].pos + h.pos - shot[i].origin
				check(end.distance_to(flew) <= Config.SHOT_STEP_PX + HereticKindsView.REACH_STEP_PX, "%s: line %d ends at %s, the bolt at %s" % [kind, i, end, flew])


func _check_boss() -> void:
	for what: int in [BossSim.Attack.CLEAVE, BossSim.Attack.BURN, BossSim.Attack.SCATTER, BossSim.Attack.CROSS, BossSim.Attack.SLAM] as Array[int]:
		for turn: int in 2:  # the cross stands straight, then aslant
			var a: Arena = B2.saint_on() if what in BossSim.SAINT_ATTACKS else B.fight_on(B.open_dungeon(), B.test_room())
			var b: BossSim = a.boss.sim
			var p: Player = _player(a.data, b.pos + Vector2(30, 20))
			var party: Array[Player] = [p]
			a.boss.wake(party)
			b.crosses = turn
			b.recover = 9999
			a.boss.begin_attack(what, p, party)
			b.recover = 9999
			var last: int = BossSim.attack_int(what, "telegraph") - 1
			p.vitals.hp = Config.PLAYER_HP_MAX
			for i: int in last:
				a.step(party)
				b.recover = 9999
			p.teleport(Vector2(FAR_PX, FAR_PX) * 2.0)
			var signs: Array[DeepSign] = DeepWarn.signs(a).filter(func(s: DeepSign) -> bool: return s.shape in [DeepSign.Shape.ARC, DeepSign.Shape.CIRCLE, DeepSign.Shape.LANE])
			check(signs.all(func(s: DeepSign) -> bool: return s.great and s.fill > 0.9), "%s: full just before" % BossSim.ATTACK_NAMES[what])
			_compare(a, signs, 1, BossSim.ATTACK_NAMES[what])
	_check_volley()
	_check_fall()
	_check_crowd()
	_check_bomb()


func _check_volley() -> void:
	var a: Arena = B.fight_on(B.open_dungeon(), B.test_room())
	var p: Player = _player(a.data, a.boss.sim.pos + Vector2(60, 20))
	var party: Array[Player] = [p]
	a.boss.wake(party)
	a.boss.begin_attack(BossSim.Attack.VOLLEY, p, party)
	var lines: Array[DeepSign] = _of(DeepWarn.signs(a), DeepSign.Shape.LINE)
	check_eq(lines.size(), a.boss.sim.volley_dirs.size(), "a line for each of the volley's bolts")
	for i: int in lines.size():
		check(lines[i].dir == a.boss.sim.volley_dirs[i] and lines[i].length <= BossSim.attack_num(BossSim.Attack.VOLLEY, "range_px"), "bolt %d's way" % i)


func _check_fall() -> void:
	var a: Arena = B.fight_on(B.open_dungeon(), B.test_room([Vector2i(17, 12)] as Array[Vector2i]))
	a.boss.set_pillar_state(0, 0, 2, false)
	a.boss.sim.pos = a.boss.sim.home
	_compare(a, _of(DeepWarn.signs(a), DeepSign.Shape.CIRCLE), 2, "a pillar's debris")


## The dark lies under every sign's light and nowhere twice: one drawn over another once hid the one about to land, at the player's feet.
func _check_dark() -> void:
	var w: DeepWarn = DeepWarn.new()
	var stars: DeepStars = DeepStars.new()
	_nodes.append_array([w, stars] as Array[Node])
	var light: ShaderMaterial = w.material_override
	check(light.next_pass == w.under and w.under.render_priority < light.render_priority, "the dark before all the light")
	check(light.render_priority < stars.material_override.render_priority, "the stars over both")
	check(w.under.shader.code.contains("stencil_mode read, write, compare_greater, 1;"), "and once at any place, and not over the folk, who leave a 2")
	check(light.shader.code.contains("stencil_mode read, compare_not_equal, 2;"), "nor the light")
	_check_star(w)
	w.follow(null, Vector2.INF, 0.4)
	check_eq(w.under.get_shader_parameter(&"lit"), 0.4, "it goes by the skills' light")
	check_eq(light.get_shader_parameter(&"lit"), 0.4, "as the light over it does")
	w.lies_on({&"paving": 0.2})
	check_eq([light.get_shader_parameter(&"paving"), w.under.get_shader_parameter(&"paving")], [0.2, null], "the light alone takes the floor's drawing: a dark that did would go by who lay first")
	check_eq(light.get_shader_parameter(&"wide"), DeepWarn.STONES_FROM * DeepWarn.PX, "and only the wide ones'")
	check(HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px") < DeepWarn.STONES_FROM and HereticSim.kind_num(HereticSim.FLAGELLANT, "hit_radius_px") < DeepWarn.STONES_FROM,
		"not the flask's nor the run's: there it hid how full they are")
	check(BossSim.attack_num(BossSim.Attack.SLAM, "radius_px") >= DeepWarn.STONES_FROM, "but the saint's slam")


## The flash of who is about to strike stands before him: with the light of the signs it would be left out wherever he is (his card's mark).
func _check_star(w: DeepWarn) -> void:
	var light: ShaderMaterial = w.material_override
	check(w.under.next_pass == w.star and w.star.next_pass == null and w.star.render_priority >= light.render_priority, "the flashes have a pass of their own, not under the others")
	var code: String = w.star.shader.code
	check(not code.contains("stencil_mode") and code.contains("#define STAR\n#include"), "that asks for nobody")
	var drawn: String = FileAccess.get_file_as_string("res://view3d/deep/warn.gdshaderinc")
	check_has(drawn, "#elif defined(STAR)\n\tif (abs(c_.x - 6.0) > 0.5) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }", "nothing but the flashes is in it")
	check_has(drawn, "#else\n\tif (abs(c_.x - 6.0) < 0.5) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }", "and they are not in the light too")
	var nearer: float = drawn.get_slice("nearer = look_dots > 1.5 ? ", 1).get_slice(" ", 0).to_float()
	var cam: MapCam = MapCam.now
	for s: DeepSign in [DeepSign.flash(Vector2(160, 160), DeepWarn.FLASH_UP, DeepWarn.FLASH_SIZE.x + DeepWarn.FLASH_SIZE.y), DeepSign.flash(Vector2(160, 160), DeepWarn.FLASH_UP_BOSS, 0.42 * 1.5)] as Array[DeepSign]:
		MapCam.use(MapCam.MA)
		var at: Transform3D = DeepWarn.flash_lies(MapCam.now, s, Vector2.ONE)
		var back: Vector3 = MapCam.now.back()
		MapCam.use(cam)
		for v: float in [-1.0, 0.0, 1.0] as Array[float]:
			var p: Vector3 = at.origin + at.basis.z.normalized() * v * s.wide
			var up: float = (p - Vector3(160, 0, 160) * DeepWarn.PX).dot(back.cross(at.basis.x).normalized())  # on his card, upright where he stands, what is seen at the same place
			var his: Vector3 = Vector3(160, 0, 160) * DeepWarn.PX + Vector3.UP * absf(up) / Vector3(back.x, 0.0, back.z).length()
			check(p.dot(back) + nearer > his.dot(back) + 0.5, "%.1f of a star %.0f px up is before him (%.2f, %.2f)" % [v, s.up, p.dot(back) + nearer, his.dot(back) + 0.5])
		check(at.origin.dot(back) + nearer < 160.0 * DeepWarn.PX * (back.x + back.z) + s.up * DeepWarn.PX * back.y + 1.0, "and behind who stands a tile before him")


## Over a land (DeepWarn.over) a sign lies as high as the ground is, and its colour on the flat picture is the one that signed.gdshaderinc leaves out.
func _check_land() -> void:
	var hill: Ground3D = Ground3D.new()
	var hm: PackedFloat32Array = []
	for y: int in 41:
		for x: int in 41:
			hm.append(float(x))  # px: it rises to the right
	hill.set_heights(hm, 41, 41, 4.0, Vector2(160, 160), Vector2(64, 32))
	var w: DeepWarn = DeepWarn.new()
	_nodes.append(w)
	w.over(hill)
	var light: ShaderMaterial = w.material_override
	check(light.next_pass == w.under and w.under.render_priority < light.render_priority and w.under.render_priority > 22, "after all that the village lays over the picture, the dark first")
	check(w.star.render_priority >= light.render_priority, "and the flashes")
	check_eq(w.star.get_shader_parameter(&"land"), light.get_shader_parameter(&"land"), "as high as the ground is")
	var tex: ImageTexture = light.get_shader_parameter(&"land")
	var at: Vector4 = light.get_shader_parameter(&"land_at")
	check_eq(w.under.get_shader_parameter(&"land"), tex, "the dark lies as the light does")
	check_eq(w.under.get_shader_parameter(&"land_at"), at, "and as wide")
	var near: Vector3 = hill.rest(hill.origin)
	var far: Vector3 = hill.rest(hill.origin + hill.size)
	check(at.is_equal_approx(Vector4(near.x, near.z, far.x - near.x, far.z - near.z)), "from corner to corner (%s)" % at)
	var img: Image = tex.get_image()
	for p: Vector2 in [Vector2(144, 112), Vector2(100, 60), Vector2(200, 180)] as Array[Vector2]:
		var q: Vector2i = Vector2i(((p - hill.origin) / hill.size * Vector2(img.get_size() - Vector2i.ONE)).round())  # warn.gdshaderinc's land_high
		check(absf(img.get_pixelv(q).r * Ground3D.PX - hill.at(p).y) < 0.07, "%s: as high as the ground (%.2f, %.2f)" % [p, img.get_pixelv(q).r * Ground3D.PX, hill.at(p).y])
	w.raised(Rect2(72, 40, 16, 16))
	check(w._high.get_pixel(3, 3).r * Ground3D.PX >= Ground3D.DECK_TOP - 0.001 and w._high.get_pixel(3, 12).r < 4.0, "planks over it: up there, and there alone")
	var code: String = FileAccess.get_file_as_string("res://view3d/deep/warn.gdshaderinc")
	check(code.contains("RUNS_OUT = %.1f;" % (Ground3D.FADE_PX * Ground3D.PX)) and code.contains("ICE = %.2f;" % Ground3D.ICE_TOP), "the numbers that both know")
	check(code.contains(" + flat_origin / vec2(16.0, 16.0 * ground_depth);"), "asked where the land is, wherever the picture's own world is laid (on a hill the signs were under the ground)")
	var flat: DeepWarn = DeepWarn.new()
	_nodes.append(flat)
	flat.over(Ground3D.new())
	check_eq((flat.material_override as ShaderMaterial).get_shader_parameter(&"land"), null, "a flat land: nothing to ask")
	check(WarnMask.MARK == Color(0, 0, 1) and FileAccess.get_file_as_string("res://view3d/signed.gdshaderinc").contains("c.b > 0.99 && c.r + c.g < 0.01"), "the colour nobody sees")


## The knife warns nobody on the ground in the flat game, so it does not here.
func _check_crowd() -> void:
	var all: Array[DeepSign] = []
	for i: int in DeepWarn.MOST + 20:
		all.append(DeepSign.circle(Vector2(1000 - i * 5, 0), 10.0, 0.5))
	var great: DeepSign = DeepSign.circle(Vector2(5000, 0), 10.0, 0.5)
	great.great = true
	all.append(great)
	var kept: Array[DeepSign] = DeepWarn.foremost(all, Vector2.ZERO)
	check_eq(kept.size(), DeepWarn.MOST, "no more signs than there is room for")
	check(kept.has(great), "a boss's is never left out")
	check(kept.has(all[DeepWarn.MOST + 19]) and not kept.has(all[0]), "of the others the farthest are")


## Where a flask comes down is reckoned to the bit as before its warning asked too.
func _check_bomb() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var other: int = 0
	for i: int in 20000:
		var from: Vector2 = Vector2(rng.randf_range(0, 1500), rng.randf_range(0, 1500))
		var at: Vector2 = from + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0, Config.THROW_RANGE_PX * 2.0)
		var was: Vector2 = at
		if at.distance_to(from) > Config.THROW_RANGE_PX:
			was = from + (at - from).normalized() * Config.THROW_RANGE_PX
		other += int(Arena.bomb_spot(from, at) != was)
	check_eq(other, 0, "flasks that come down elsewhere")


## The ground's breath (Breath): its circle fills up as any other's, and once the pool lies there the sign is gone.
func _check_breath() -> void:
	var made: Array = _kind(HereticSim.KNIFE)
	var a: Arena = made[0]
	a.heretics.clear()
	a.pools.clear()
	var at: Vector2 = Vector2(400.0, 300.0)
	a.add_pool(at + Vector2(60.0, 0.0), 22.0, 300, 30, 4)
	a.add_pool(at, Config.BREATH_POOL_PX, Config.BREATH_LIES_TICKS, Config.BREATH_INTERVAL_TICKS, Config.BREATH_DAMAGE, false, Config.BREATH_RISE_TICKS)
	var fill: float = 0.0
	for t: int in Config.BREATH_RISE_TICKS - 1:
		var signs: Array[DeepSign] = DeepWarn.signs(a)
		if not check(signs.size() == 1 and signs[0].at == at and signs[0].covers(at + Vector2(Config.BREATH_POOL_PX - EDGE_PX, 0.0))
				and not signs[0].covers(at + Vector2(Config.BREATH_POOL_PX + EDGE_PX, 0.0)) and signs[0].fill > fill, "a breath's circle on tick %d" % t):
			return
		fill = signs[0].fill
		if t == 10:
			_check_flat(a, &"breath")
			_check_drawn_anew(a, &"breath")
			continue
		a._step_kind_fx([] as Array[Player])
	a._step_kind_fx([] as Array[Player])
	check(a.pools.size() == 2 and DeepWarn.signs(a).is_empty(), "the pool lies: no sign")


func _check_quiet() -> void:
	for kind: StringName in [HereticSim.KNIFE, HereticSim.PRIEST] as Array[StringName]:
		var made: Array = _kind(kind)
		var a: Arena = made[0]
		var h: HereticSim = made[1]
		a._start_attack(h, Vector2.RIGHT)
		h.state_ticks = 4
		check(DeepWarn.signs(a).is_empty(), "%s: no sign on the ground" % kind)
