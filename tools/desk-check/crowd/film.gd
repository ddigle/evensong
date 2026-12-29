extends SceneTree
## Films all five classes casting at once, on a pack, on the leader and on the saint: in such a picture, is it seen where one stands oneself, what is
## about to hit, and who is down? The lines are in list.txt: the local player's class, --test-ally with the other four, and one attack of a boss
## (--test-boss-attack) or the ambush's room for the pack.
## The allies are offline ones, pressed by this script: their skills land by the game's own rules and are drawn as in a session. The same danger comes in every
## round at the same tick from the same place, so that only the skills differ. None of the foes dies, and of the players only the one put down.
## Pictures: OUT/<class>_<fight>_<quiet|one|two>_<up|down>_<ticks since the danger began>.png: quiet is the fight with no skill at all; one and two are the
## classes' signatures (R) and then their first (second) choice skills (3); in down one of the allies is.
## Words: OUT/crowd_<class>_<fight>.txt, for each picture where on it everything is, in its own pixels: me, each ally (down or not), and what is about to hit.
## With --ticks=-14,-11,-8 (flash.txt): the pictures at these ticks since the danger began instead, of the first half only, to look at one after another;
## with --no-flash as well: as they would be if a landing were held down like the rest (CastFx.FLASH).
## With --apart (apart.txt): the most crowded moment of `one` stands still and is taken again and again with one thing of it gone each time (only_: with nothing
## else of the skills), to see what a white
## spot or a wrong colour is made of. OUT/apart_<class>_<fight>_<what is gone>.png; the words say what there was.

const ROUNDS: PackedStringArray = ["quiet", "one", "two"]
## Each round has two halves of these ticks: R, then 3, the ally that goes down (the second half), the danger, the pictures (ticks since the danger).
const HALF: int = 170
const SIGNATURE_AT: int = 10
const CHOICE_AT: int = 50
const DOWN_AT: int = 44
const DANGER_AT: int = 60
const SHOTS: PackedInt32Array = [20, 34]
## --apart: other strengths of the same moment: how bright a sheet of light may be (ceiling.gdshaderinc low), how much of it a warning hides (warn.gdshader hides),
## what is left of the specks' light (CastFx.CROWD_BITS).
const TRIES: Array[Vector3] = [Vector3(1.0, 0.8, 0.42), Vector3(0.5, 0.8, 0.42), Vector3(0.35, 0.8, 0.42), Vector3(0.7, 0.0, 0.42), Vector3(0.7, 0.6, 0.42),
	Vector3(0.7, 0.92, 0.42), Vector3(0.7, 0.8, 0.7), Vector3(0.7, 0.8, 0.25), Vector3(0.5, 0.92, 0.3)]
## Where they stand round the middle of the fight (px): the bow and the healers farther out.
const STANDS: Dictionary[String, Vector2] = {"paladin": Vector2(-6, 18), "miner": Vector2(24, 8), "archer": Vector2(-78, 34), "cleric": Vector2(-34, 52),
	"herbalist": Vector2(56, 46)}
## Who goes down, by fight.
const DOWNED: Dictionary[String, String] = {"pack": "herbalist", "cleave": "miner", "volley": "cleric", "burn": "archer", "scatter": "miner", "cross": "herbalist",
	"slam": "archer"}
## The pack round the middle, and of it those that strike: from where (px from the player), in the order of PACK.
const PACK: Array[StringName] = [&"knife", &"flagellant", &"firebomb", &"crossbow", &"knife", &"knife", &"knife", &"flagellant", &"crossbow", &"priest", &"hound",
	&"hound", &"hound"]
const STRIKERS: Array[Vector2] = [Vector2(13, -7), Vector2(-46, -44), Vector2(78, -46), Vector2(-88, -14)]

var _main: Main
var _log: FileAccess
var _fight: String = "pack"
var _shots: Dictionary[String, Image] = {}
var _due: Dictionary[Player, Array] = {}  ## the keys each has yet to press in this half
var _no: Dictionary[String, String] = {}  ## why one could not be, by class
var _all: Array[Player] = []
var _strikers: Array[HereticSim] = []
var _held: StringName = &""  ## the key the local player holds, and since when
var _pressed_at: int = -9


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var f: BossFight = _boss()
	_fight = "pack" if f == null else String(BossSim.ATTACK_NAMES[f.test_attack])
	_all = [_main.player]
	_all.append_array(_main.allies)
	if not OS.get_environment("OUT").is_empty():
		_log = FileAccess.open("%s/crowd_%s_%s.txt" % [OS.get_environment("OUT"), _all[0].class_id(), _fight], FileAccess.WRITE)
	SkillAim.on = false
	var middle: Vector2 = _main.player.sim_position if f == null else f.room.home_tile * float(Config.TILE)
	for p: Player in _all:
		_ready_one(p, _near(p, middle + STANDS[p.class_id()]))
	_all[0].test_aim = middle - _all[0].sim_position - Vector2(0, 8)
	_main.camera.follow()
	for i: int in 200:
		_keep()
		await process_frame
	for round: String in ROUNDS if not _apart() else PackedStringArray(["one"]):
		await _round(round, middle)
		for path: String in _shots:
			_shots[path].save_png(path)
		_shots.clear()
	quit()


## The boss fought here, null in the pack's fight.
func _boss() -> BossFight:
	var o: CliOptions = CliOptions.current()
	return _main.boss_fight() if o.boss2 or o.test_boss else null


## `p` stands at `at` on the player's map with its weapon and what its signature costs, and what it does lands as the local player's.
func _ready_one(p: Player, at: Vector2) -> void:
	var w: GameWorld = _main.current_world()
	if p != _main.player:
		if p.get_parent() != w.entities:
			p.get_parent().remove_child(p)
			w.entities.add_child(p)
		p.set_world(w.data, at)
		p.gear_on = true
		_main._connect_skills(p)
		p.action_impact.connect(func(item: StringName, _anim: int, _cell: Vector2i) -> void:
			if Skills.is_skill(item):
				_main.skill_impact(p, item)
			elif Combat.attack_for(item) != null:
				_main._attack(p, item))
	p.teleport(at)
	Main.ready_kit(p)
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 20)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))


func _round(round: String, middle: Vector2) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	a.heretics.clear()
	a.shots.clear()
	a.splashes.clear()
	a.flasks.clear()
	for p: Player in _all:
		if not p.vitals.alive():
			p.vitals.reset(Config.PLAYER_HP_MAX)
		p.teleport(_near(p, middle + STANDS[p.class_id()]))
		p.skills.choice = Skills.choices(p.class_id())[1 if round == "two" else 0]
	if _boss() == null:
		for i: int in PACK.size():
			var far: float = 34.0 if i < 8 else 74.0
			a.spawn_heretic(_near(_all[0], middle + Vector2(far, 0.0).rotated(TAU * i / 7.0 + 0.4)), PACK[i])
		_strikers = a.heretics.slice(0, STRIKERS.size())
	for half: int in 1 if _ticks() != SHOTS else 2:
		for p: Player in _all:
			p.skills.resource = 100
			var due: Array[int] = []
			if round != "quiet":
				due = [Skills.Slot.SIGNATURE, Skills.Slot.CHOICE]
			_due[p] = due
			for slot: int in 4:
				p.skills.start_cooldown(slot, 0)
		var from: int = Engine.get_physics_frames()
		for age: int in HALF:
			while Engine.get_physics_frames() < from + age:
				await physics_frame
			_keep()
			if half == 1 and age == DOWN_AT:
				for p: Player in _all:
					if p.class_id() == DOWNED[_fight]:
						p.vitals.invuln_ticks = 0
						p.take_hit(Config.PLAYER_HP_MAX * 10)
			if age == DANGER_AT:
				_danger(a)
			for p: Player in _all:
				_press(p, age, a, middle)
			if _apart() and half == 1 and age == DANGER_AT + SHOTS[-1]:
				await _take_apart()
				return
			if _ticks().has(age - DANGER_AT):
				await _shot("%s_%s_%s_%s_%d" % [_all[0].class_id(), _fight, round, ["up", "down"][half], age - DANGER_AT], a)
		_say("CROWD %s %s %d not used: %s %s" % [_fight, round, half, _due.values(), _no])
	_let_go()


## The same blow in every round: the boss's one attack from its home, or the pack's strikers, each from its own place, all at the local player.
func _danger(a: Arena) -> void:
	var me: Player = _all[0]
	var f: BossFight = _boss()
	if f != null:
		f.sim.pos = f.sim.home
		f.sim.crosses = 1  # the cross's x
		f.circles.clear()
		f.begin_attack(f.test_attack, me, _main.players_on(_main.current_map))
		return
	for i: int in _strikers.size():
		var h: HereticSim = _strikers[i]
		h.pos = _near(me, me.sim_position + STRIKERS[i])
		h.stun_ticks = 0
		a._start_attack(h, me.sim_position - h.pos)


## The keys of one tick: R and 3 on the fight, the weapon the rest of the time. The local player's are the game's own keys.
func _press(p: Player, age: int, a: Arena, middle: Vector2) -> void:
	var mine: bool = p == _all[0]
	if mine:
		if Engine.get_physics_frames() <= _pressed_at + 1:
			return  # a key pressed in a tick is seen by the game in the next one
		_let_go()
	if not p.vitals.alive():
		return
	var f: BossFight = _boss()
	var at: Vector2 = f.sim.pos if f != null else middle
	var slot: int = -1
	var due: Array[int] = _due[p]
	if not due.is_empty() and age >= (SIGNATURE_AT if due[0] == Skills.Slot.SIGNATURE else CHOICE_AT):
		slot = due[0]
		p.vitals.invuln_ticks = 2  # no blow cuts it off
		if p.skills.cooldown(slot) > 0:
			due.pop_front()  # it has landed
			return
		var no: String = Skills.refusal(p, slot)
		if not no.is_empty():
			if no != Skills.WHY_BUSY:
				_no[p.class_id()] = "%s: %s" % [Skills.slot_skill(p, slot), no]
			return
		if p.skills.choice == Skills.STAR_RAIN:
			for h: HereticSim in a.heretics:
				a.casts.note(p.get_instance_id(), h)
	elif age % 6 != 0 or p.mid_action() or not due.is_empty() and age > CHOICE_AT - 24:
		return
	if mine:
		_held = &"use_item" if slot < 0 else &"skill_signature" if slot == Skills.Slot.SIGNATURE else &"skill_3"
		_pressed_at = Engine.get_physics_frames()
		Input.action_press(_held)
	else:
		p.tick_controls(Vector2i.ZERO, at - Vector2(0, 8), true, slot < 0, false, 1.0 / 60.0, false, false, slot >= 0, slot)


func _let_go() -> void:
	if not _held.is_empty():
		Input.action_release(_held)
	_held = &""


## Nobody dies of it: the foes and the boss keep two thirds, the players most of theirs (the one put down is out of it). And between the dangers nobody strikes.
func _keep() -> void:
	if View3D.live != null and OS.get_cmdline_user_args().has("--no-flash"):
		View3D.live.casts._flashed = 0.2
	for h: HereticSim in _main.arenas[_main.current_map].heretics:
		if h.alive():
			h.hp = maxi(h.hp, h.max_hp() * 2 / 3)
			h.cooldown = maxi(h.cooldown, 30)
	var f: BossFight = _boss()
	if f != null and f.sim.state != BossSim.State.DEAD:
		f.sim.hp = maxi(f.sim.hp, f.sim.hp_max * 2 / 3)
		f.sim.recover = 60
		f.sim.stun_immune = 60
	for p: Player in _all:
		if p.vitals.alive():
			p.vitals.hp = maxi(p.vitals.hp, 70)


func _shot(name: String, a: Arena) -> void:
	var line: String = "CROWD %s casts=%d strikes=%d zones=%d" % [name, a.casts.list.size(), a.strikes.size(), a.zones.size()]
	for c: ChoiceCasts.Cast in a.casts.list:
		line += " %s%+d" % [c.skill, c.age - c.lands_at(0)]
	if View3D.live != null:
		await RenderingServer.frame_post_draw
		line += " held=%.2f" % View3D.live.casts.held
		var image: Image = root.get_texture().get_image()
		_shots["%s/%s.png" % [OS.get_environment("OUT"), name]] = image
		line += " image=%s view=%s" % [image.get_size(), View3D.live.get_viewport().get_visible_rect().size]
	for i: int in _all.size():
		line += " %s%s=%s" % ["me:" if i == 0 else "", _all[i].class_id() + ("" if _all[i].vitals.alive() else ":down"), _at(_all[i].sim_position)]
	for h: HereticSim in a.heretics:
		if h.alive():
			line += " %s%s=%s" % [h.kind, "!" if h.state == HereticSim.State.ATTACK else "", _at(h.pos)]
	for s: Arena.Splash in a.splashes:
		line += " fire!=%s" % _round_at(s.pos, Config.HERETIC_KINDS[&"firebomb"]["fire_radius_px"])
	var f: BossFight = _boss()
	if f != null:
		line += " boss=%s" % _at(f.sim.pos)
		if f.sim.state == BossSim.State.ATTACK:
			line += " blow!=%s@%d" % [_fight, f.sim.state_ticks]
			if _fight == "cleave":
				line += _round_at(f.sim.pos, BossSim.attack_num(f.sim.attack, "reach_px")) + "to" + _at(f.sim.pos + f.sim.attack_dir * 36.0)
			elif _fight == "slam":
				line += _round_at(f.sim.pos, BossSim.attack_num(f.sim.attack, "radius_px"))
			for d: Vector2 in f.sim.volley_dirs:
				line += " way!=%s" % _at(f.sim.pos + d * 80.0)
		for c: BossFight.Circle in f.circles:
			line += " circle!=%s" % _round_at(c.pos, c.radius)
		for b: BossFight.Bolt in f.bolts:
			line += " bolt!=%s" % _at(b.pos)
		for m: BossFight.Beam in f.beams:
			line += " beam!=%s-%s" % [_at(m.from), _at(m.from + m.dir * m.length)]
	_say(line)


static func _apart() -> bool:
	return OS.get_cmdline_user_args().has("--apart")


static func _ticks() -> PackedInt32Array:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ticks="):
			var out: PackedInt32Array = []
			for t: String in arg.get_slice("=", 1).split(","):
				out.append(t.to_int())
			return out
	return SHOTS


## What stands still is taken whole, then without one kind of thing, without one skill's picture, and with other strengths (TRIES).
func _take_apart() -> void:
	paused = true
	var v: View3D = View3D.live
	if v == null:
		return
	var kinds: Dictionary[String, Array] = {}
	for n: Node in v.casts.find_children("*", "Node3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		var kind: String = "lamps" if n is OmniLight3D else "bits" if n is GPUParticles3D else ""
		if kind.is_empty() and g != null and g.material_override is ShaderMaterial:
			kind = (g.material_override as ShaderMaterial).shader.resource_path.get_file().get_basename()
		elif kind.is_empty() and g != null:
			kind = "others"
		if not kind.is_empty():
			var those: Array = kinds.get_or_add(kind, [])
			those.append(n)
	for n: Node in v.glints.get_children():
		var sparks: Array = kinds.get_or_add("sparks", [])
		sparks.append(n)
	for kind: String in kinds:
		_say("APART %s %d" % [kind, kinds[kind].size()])
		for n: Node3D in kinds[kind]:
			if n is OmniLight3D:
				_say("APART   %s %.1f of %.1f at %s" % [n.get_class(), (n as OmniLight3D).light_energy, (n as OmniLight3D).omni_range, _at(v.ground_under(v.cam.unproject_position(n.global_position)))])
			elif n is GPUParticles3D:
				_say("APART   bits %s" % ((n as GPUParticles3D).process_material as ParticleProcessMaterial).color)
	await _again("whole")
	for kind: String in kinds:
		await _without(kinds[kind], kind)
		var others: Array = []
		for o: String in kinds:
			others.append_array(kinds[o] if o != kind else [])
		await _without(others, "only_" + kind)
	await _without([v.cards], "people")
	for id: int in v.casts._shows:
		await _without([v.casts._shows[id].root], "show_%d_%s" % [id, _skill_of(id)])
	for w: Node in v.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (w as WorldEnvironment).environment
		_say("APART glow %s intensity %.2f strength %.2f bloom %.2f from %.2f tonemap %d white %.1f" % [env.glow_enabled, env.glow_intensity, env.glow_strength, env.glow_bloom,
			env.glow_hdr_threshold, env.tonemap_mode, env.tonemap_white])
		env.glow_enabled = false
		await _again("glow")
		env.glow_enabled = true
	var signs: ShaderMaterial = v.delve.warn.material_override as ShaderMaterial if v.delve != null else null
	_say("APART crowd %.2f lit %.2f signs %s" % [v.casts.crowd, v.casts.lit, signs != null])
	for t: Vector3 in TRIES:
		for path: String in [CastFx.BEAM, CastFx.MARK, Casts3D.DOME, Casts3D.ROSE_FLOOR]:
			v.casts.shader(path).set_shader_parameter(&"low", t.x)
		if signs != null:
			signs.set_shader_parameter(&"hides", t.y)
		CastFx._bit_mat(false).albedo_color = Color(t.z, t.z, t.z)
		await _again("try_%d_%d_%d" % [roundi(t.x * 100.0), roundi(t.y * 100.0), roundi(t.z * 100.0)])


func _skill_of(id: int) -> String:
	for c: ChoiceCasts.Cast in _main.arenas[_main.current_map].casts.list:
		if c.id == id:
			return c.skill
	return "gone"


func _without(gone: Array, what: String) -> void:
	var were: Array[Node3D] = []
	for n: Node3D in gone:
		if n.visible:
			were.append(n)
			n.visible = false
	await _again(what)
	for n: Node3D in were:
		n.visible = true


func _again(what: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/apart_%s_%s_%s.png" % [OS.get_environment("OUT"), _all[0].class_id(), _fight, what])


func _say(line: String) -> void:
	print(line)
	if _log != null:
		_log.store_line(line)
		_log.flush()


## Where on the picture the ground at `p` is.
func _at(p: Vector2) -> String:
	if View3D.live == null:
		return "%d,%d" % [p.x, p.y]
	var s: Vector2 = View3D.live.on_screen(p)
	return "%d,%d" % [s.x, s.y]


## A circle on the ground: its middle, its left and right ends, its top and bottom.
func _round_at(p: Vector2, r: float) -> String:
	return "%s(%s %s %s %s)" % [_at(p), _at(p - Vector2(r, 0)), _at(p + Vector2(r, 0)), _at(p - Vector2(0, r)), _at(p + Vector2(0, r))]


## The nearest place to `at` where one can stand.
static func _near(p: Player, at: Vector2) -> Vector2:
	for ring: int in 8:
		for k: int in maxi(ring * 8, 1):
			var to: Vector2 = at + Vector2(ring * 8.0, 0).rotated(TAU * k / maxf(ring * 8.0, 1.0))
			if Movement.can_stand(p.data, to):
				return to
	return at
