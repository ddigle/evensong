extends "film.gd"
## How well is a boss's sign seen on a floor in warm lamplight, in the shade, by a lamp that a crystal colours, and under everybody's skills? In each of
## these the blow comes, the moment stands still, and is taken with each strength of the dark under the sign (warn.gdshader bare) and without the signs.
## With --fills instead: the same sign just begun, half full and about to land. In the ambush's room (no boss) it is the run and the flask, each alone, then three
## of them over one another, each as far on as SCENES says, and beside a lamp that a crystal colours.
## With --over (a boss's room): the same three over one another and over the boss's own, once without skills and then under everybody's; and what drawing them costs
## (COST: the picture's time on the card and its draw calls, with the signs, with no dark under them, and without them).
## With --grain besides any of these: not the dark is tried but how much of the stones' drawing a wide sign's tint takes (warn.gdshader grain), GRAIN; their
## pictures end in _g<in %>, and COST tells it apart.
## Pictures (the middle of the screen, AREA): OUT/faint_<fight>_<plain|skills|fire|ice|earth>_<ticks>_<bare in %|none>.png
## (with --fills <fight>_fills_<ticks>; the pack's, pack or pack2: run_<filled in %>, flask_<...>, three_<a|b|c>, three_a_<fire|ice>)
## Words: OUT/crowd_<class>_<fight><_fills|_over>.txt, "FAINT <fight>_<case>_<ticks> <x>,<y>,<sign>,<1: filled by now> ...": places in each of the signs, in the pictures'
## pixels. FAINT_FILLS: how full each is; COMING: when each of the pack's lands.
## In a build without the new dungeon's pictures (they are not in the repository) the signs lie on another floor and none is taken: FAINT_NONE says so.

const AGES: PackedInt32Array = [12, 24]
const BARE: PackedInt32Array = [0, 60, 75, 85]
const GRAIN: PackedInt32Array = [0, 50, 80, 100]
const AREA: Rect2i = Rect2i(360, 150, 1200, 760)
const COLOURED: Dictionary[String, StringName] = {"fire": &"crystal_fire", "ice": &"crystal_ice", "earth": &"crystal_earth"}
const LAMP_AT: Vector2 = Vector2(-26, 34)  ## from the middle of the fight (px): beside the local player
const STEP: int = 4
const LIT_AGE: int = 34  ## how long the danger has lasted when everybody's light is there (ticks)
const FILLS: Array[float] = [0.15, 0.5, 0.93]
## The run and the two flasks, how far on each is (0..1 of its own warning).
const SCENES: Dictionary[String, Vector3] = {"three_a": Vector3(0.93, 0.5, 0.15), "three_b": Vector3(0.1, 0.93, 0.6), "three_c": Vector3(0.5, 0.15, 0.93)}


## What comes in the ambush's room: from where and at what (px from the player), and how far on it is in the picture.
class Coming:
	var kind: StringName
	var from: Vector2
	var at: Vector2
	var fill: float
	var foe: HereticSim
	var spot: Vector2
	var start: int

	func _init(p_kind: StringName, p_from: Vector2, p_at: Vector2, p_fill: float) -> void:
		kind = p_kind
		from = p_from
		at = p_at
		fill = p_fill


func _round(round: String, middle: Vector2) -> void:
	if round != "quiet":
		return
	_main.hud.visible = false
	_main.first_dodge.knows = true  # no word over the head
	if View3D.live == null:  # without a screen: the course, and where things would be
		_main.add_child(View3D.new(_main))
		while View3D.live == null:
			await process_frame
	if _boss() == null:
		await _pack(middle)
		return
	if OS.get_cmdline_user_args().has("--over"):
		await _coming("%s_three_b" % _fight, middle, _three("three_b"), true)  # first: after the others their light is still there
		for name: String in SCENES:
			await _coming("%s_%s_lit" % [_fight, name], middle, _three(name), true, true)
		return
	if OS.get_cmdline_user_args().has("--fills"):
		var full: int = _boss().circles[0].telegraph if _fight == "burn" else BossSim.strike_tick(_boss().test_attack)
		await _case("fills", middle, PackedInt32Array(FILLS.map(func(f: float) -> int: return roundi(full * f))), [0, 75])
		return
	await _case("plain", middle, AGES, BARE)
	await _case("skills", middle, [AGES[-1], 34], [0, 75])
	if _fight in ["cleave", "slam"]:
		for name: String in COLOURED:
			var c: Vector2i = _lamp(middle + LAMP_AT)
			_drop(COLOURED[name], c + Vector2i.LEFT)
			await _case(name, middle, [AGES[-1]], [0, 75])
			_tidy(c)


func _course() -> String:
	var flags: PackedStringArray = OS.get_cmdline_user_args()
	return "_over" if flags.has("--over") else "_fills" if flags.has("--fills") else ""


func _pack(middle: Vector2) -> void:
	for f: float in FILLS:
		await _coming("%s_run_%d" % [_fight, roundi(f * 100.0)], middle, [_run(f)])
		await _coming("%s_flask_%d" % [_fight, roundi(f * 100.0)], middle, [_flask(f)])
	for name: String in SCENES:
		await _coming("%s_%s" % [_fight, name], middle, _three(name))
	for name: String in ["fire", "ice"] as Array[String]:
		var c: Vector2i = _lamp(middle + LAMP_AT)
		_drop(COLOURED[name], c + Vector2i.LEFT)
		await _coming("%s_three_a_%s" % [_fight, name], middle, _three("three_a"))
		_tidy(c)


static func _run(fill: float) -> Coming:
	return Coming.new(&"flagellant", Vector2(-70, -30), Vector2.ZERO, fill)


static func _flask(fill: float) -> Coming:
	return Coming.new(&"firebomb", Vector2(80, -40), Vector2(12, 4), fill)


static func _three(name: String) -> Array[Coming]:
	var f: Vector3 = SCENES[name]
	return [_run(f.x), _flask(f.y), Coming.new(&"firebomb", Vector2(66, 54), Vector2(-20, 18), f.z)]


## Each of `all` begins so long before the picture that it is then as far on as it says; till then it stands in its place. `boss`: his blow comes with them,
## LIT_AGE ticks old in the picture; `lit`: under everybody's R and 3.
func _coming(name: String, middle: Vector2, all: Array[Coming], boss: bool = false, lit: bool = false) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	a.heretics.clear()
	a.bombs.clear()
	a.pools.clear()
	a.splashes.clear()
	for p: Player in _all:
		p.teleport(_near(p, middle + (STANDS[p.class_id()] if boss else Vector2.ZERO if p == _all[0] else Vector2(-110, 40))))
		if lit:
			_ready_to_press(p)
	var me: Vector2 = _all[0].sim_position
	var last: int = 90  # till a lamp has its colour
	for c: Coming in all:
		c.foe = a.spawn_heretic(_near(_all[0], me + c.from), c.kind)
		c.spot = c.foe.pos
		var takes: float = c.foe.telegraph()
		if c.kind == HereticSim.FIREBOMB:
			takes += Arena.bomb_spot(c.spot, me + c.at).distance_to(c.spot) / Config.THROW_SPEED * Config.NET_TICK_RATE
		c.start = last - roundi(takes * c.fill)
		_say("COMING %s %s begins %d, lands %d ticks after the picture" % [name, c.kind, c.start, roundi(takes * (1.0 - c.fill))])
	for age: int in last + 1:
		for h: HereticSim in a.heretics.duplicate():
			if not all.any(func(c: Coming) -> bool: return c.foe == h):
				a.heretics.erase(h)  # the room's own
		for c: Coming in all:
			if age > c.start:
				continue
			c.foe.pos = c.spot
			c.foe.state = HereticSim.State.CHASE
			if age == c.start:
				c.foe.attack_at = me + c.at
				a._start_attack(c.foe, me + c.at - c.spot)
		await physics_frame
		_keep()
		if boss and age == last - LIT_AGE:
			_danger(a)
		if lit:
			for p: Player in _all:
				_press(p, age - last + LIT_AGE + DANGER_AT, a, middle)
	await _take(name, a, [0, 75])
	if boss:
		await _cost(name)
	a.heretics.clear()
	_let_go()
	for i: int in 200 if lit else 0:
		await physics_frame
		_keep()


func _tidy(lamp: Vector2i) -> void:
	var w: GameWorld = _main.current_world()
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, lamp, WorldData.PLACEABLE_NONE))
	for id: int in w.data.drop_ids():
		w.apply_edit(EditLog.WorldEdit.drop_remove(id))


## A lamp on the free tile nearest to `at`.
func _lamp(at: Vector2) -> Vector2i:
	var w: GameWorld = _main.current_world()
	var c: Vector2i = Vector2i(_near(_all[0], at) / Config.TILE)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN))
	return c


func _drop(item: StringName, c: Vector2i) -> void:
	var w: GameWorld = _main.current_world()
	w.apply_edit(EditLog.WorldEdit.drop_put(WorldData.Drop.new(w.data.new_drop_id(), item, 1, 0, c * Config.TILE + Vector2i.ONE * (Config.TILE / 2))))


## The fires come under the same three in every case.
func _danger(a: Arena) -> void:
	for i: int in _all.size():
		_boss().sim.threat[_all[i].get_instance_id()] = 1000 - i
	super(a)


func _ready_to_press(p: Player) -> void:
	p.skills.choice = Skills.choices(p.class_id())[0]
	p.skills.resource = 100
	for slot: int in 4:
		p.skills.start_cooldown(slot, 0)
	_due[p] = [Skills.Slot.SIGNATURE, Skills.Slot.CHOICE] as Array[int]


func _case(name: String, middle: Vector2, ages: PackedInt32Array, tries: PackedInt32Array) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	for p: Player in _all:
		p.teleport(_near(p, middle + STANDS[p.class_id()]))
		_ready_to_press(p)
		if name != "skills":
			_due[p] = [] as Array[int]
	for i: int in 100:  # what was there before is over, and a lamp has its colour
		await physics_frame
		_keep()
	for age: int in DANGER_AT + ages[-1] + 1:
		await physics_frame
		_keep()
		if age == DANGER_AT:
			_danger(a)
		if name == "skills":
			for p: Player in _all:
				_press(p, age, a, middle)
		if ages.has(age - DANGER_AT):
			await _take("%s_%s_%d" % [_fight, name, age - DANGER_AT], a, tries)
	_let_go()
	for i: int in 200 if name == "skills" else 60:
		await physics_frame
		_keep()


func _take(name: String, a: Arena, tries: PackedInt32Array) -> void:
	var line: String = "FAINT %s" % name
	var signs: Array[DeepSign] = DeepWarn.signs(a)
	_say("FAINT_FILLS %s %s" % [name, signs.filter(func(s: DeepSign) -> bool: return s.shape != DeepSign.Shape.FLASH).map(func(s: DeepSign) -> String: return "%s %.2f" % [DeepSign.Shape.keys()[s.shape], s.fill])])
	for i: int in signs.size():
		var r: Rect2i = Rect2i(signs[i].at, Vector2i.ZERO).grow(ceili(signs[i].wide + signs[i].length))
		for y: int in range(r.position.y, r.end.y, STEP):
			for x: int in range(r.position.x, r.end.x, STEP):
				if signs[i].covers(Vector2(x, y)):
					var s: Vector2i = Vector2i(_ground_px(Vector2(x, y))) - AREA.position
					line += " %d,%d,%d,%d" % [s.x, s.y, i, int(_is_full(signs[i], Vector2(x, y)))]
	_say(line)
	if View3D.live.delve == null:
		_say("FAINT_NONE %s: no picture taken. This build is without the wide dungeon's pictures (art/deep)" % name)
		return
	paused = true
	var signs_drawn: DeepWarn = View3D.live.delve.warn
	var look: ShaderMaterial = signs_drawn.material_override
	_say("FAINT_AT %s lit %.2f image %s scale %s" % [name, look.get_shader_parameter(&"lit"), root.get_texture().get_size(), root.get_final_transform().get_scale()])
	if _grains():
		for t: int in GRAIN:
			look.set_shader_parameter(&"grain", t / 100.0)
			await _still("faint_%s_g%d" % [name, t])
		look.set_shader_parameter(&"grain", null)
	for t: int in tries if not _grains() else PackedInt32Array():
		look.set_shader_parameter(&"bare", t / 100.0)
		if look.next_pass != null:
			(look.next_pass as ShaderMaterial).set_shader_parameter(&"bare", t / 100.0)
		await _still("faint_%s_%d" % [name, t])
	signs_drawn.visible = false
	await _still("faint_%s_none" % name)
	signs_drawn.visible = true
	paused = false


static func _grains() -> bool:
	return OS.get_cmdline_user_args().has("--grain")


func _cost(name: String) -> void:
	if View3D.live.delve == null:
		return
	paused = true
	var drawn: DeepWarn = View3D.live.delve.warn
	var under: Material = drawn.material_override.next_pass
	var view: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var ways: Array[String] = ["whole", "no_dark", "none"]
	if _grains():
		ways = ["whole", "grain", "none"]
	for how: String in ways + ways:
		drawn.visible = how != "none"
		drawn.material_override.next_pass = under if how in ["whole", "grain"] else null
		(drawn.material_override as ShaderMaterial).set_shader_parameter(&"grain", 1.0 if how == "grain" else 0.0 if _grains() else null)
		for i: int in 10:
			await process_frame
		var gpu: float = 0.0
		for i: int in 60:
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view) / 60.0
		_say("COST %s %s signs=%d gpu=%.3f ms draws=%d" % [name, how, drawn.multimesh.visible_instance_count, gpu,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	drawn.visible = true
	drawn.material_override.next_pass = under
	(drawn.material_override as ShaderMaterial).set_shader_parameter(&"grain", null)
	paused = false


## Whether what fills the sign has come as far as `at` (warn.gdshader done).
static func _is_full(s: DeepSign, at: Vector2) -> bool:
	if s.length > 0.0:
		return (at - s.at).dot(s.dir) + s.wide <= s.fill * (s.length + s.wide * 2.0)
	return at.distance_to(s.at) <= s.fill * s.wide


func _still(name: String) -> void:
	for i: int in 2:
		await process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_shots["%s/%s.png" % [OS.get_environment("OUT"), name]] = root.get_texture().get_image().get_region(AREA)


## Where on the screen's picture the bare ground at `p` is.
func _ground_px(p: Vector2) -> Vector2:
	var v: View3D = View3D.live
	return v.cam.unproject_position(v.ground.at(p) + v.position) * root.get_final_transform().get_scale()
