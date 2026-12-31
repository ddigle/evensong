extends SceneTree
## A real fight in the usual look, five foes at a time (three for the bow and the staff; one of a wave an elite), to see what a prepared scene does not show: a hand that goes at the nearest foe,
## strikes, casts one skill after another and dodges about every second blow plays for half a minute, and pictures are taken where it matters: as a skill lands (3 ticks
## after), as he is struck (2 after), with four foes or more close about him, as one falls (3 after). A class and a place a line in list.txt.
## Pictures: OUT/fight_<class>_<place>_<n>.png, SHEET of them two in a row, each dot of the picture one px. The lines "FIGHT": what each shows, how much of it is burnt
## out (%), and how the fight went. He is healed before he falls.
const TICKS: int = 32 * 60
const MOST: Dictionary[String, int] = {"lands": 1, "comes": 1, "struck": 3, "close": 3, "falls": 3}  # of the first two for each skill
const GAP: int = 40  # ticks between two pictures
const SHEET: int = 6
const CELL: Vector2i = Vector2i(960, 540)
const FIELD: Vector2i = Vector2i(60, 74)  # out of the altar's light, where they come at him
const CLOSE_PX: float = 44.0
const KEYS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_signature"]
const KINDS: Array[StringName] = [HereticSim.KNIFE, HereticSim.CROSSBOW, HereticSim.KNIFE, HereticSim.FIREBOMB, HereticSim.HOUND]
var _main: Main
var _blind: bool = false
var _place: String = "surface"
var _sheet: Image
var _taken: int = 0
var _counts: Dictionary[String, int] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var below: bool = CliOptions.current().start_map != Config.MAP_SURFACE
	while below and _main.current_map == Config.MAP_SURFACE:
		await process_frame
	_main.first_dodge.knows = true
	var p: Player = _main.player
	Main.ready_kit(p)
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 40)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	if below:
		_place = "cave"
		p.teleport(_room(_main.arena_here()))
	else:
		p.teleport(Vector2(FIELD * Config.TILE))
	var own: Array[StringName] = Skills.choices(p.class_id())
	await _wait(120)
	var a: Arena = _main.arena_here()
	var due: Dictionary[String, int] = {}
	var hp: int = p.vitals.hp
	var alive: int = 0
	var fell: int = 0
	var struck: int = 0
	var cast: Array[StringName] = []
	var last: int = -GAP
	var from: int = Engine.get_physics_frames()
	var next_skill: int = 40
	var slot: int = 0
	var chosen: int = 0
	var it: StringName = &""  # the skill that landed last
	var waves: int = 0
	var afar: bool = p.class_id() in ["archer", "cleric"]
	for t: int in TICKS:
		var foes: Array[HereticSim] = a.heretics.filter(func(h: HereticSim) -> bool: return h.alive())
		if foes.size() < alive:
			fell += alive - foes.size()
			due["falls"] = t + 3
		if foes.size() <= 1:
			for i: int in KINDS.size() if not afar else 3:  # five at once cut every long draw
				var at: Vector2 = p.sim_position + Vector2.from_angle(TAU * (i + 0.3 * waves) / KINDS.size()) * 84.0
				if Movement.can_stand(a.data, at.round()):
					a.spawn_heretic(at.round(), KINDS[i], i == waves % (3 if afar else KINDS.size()))
			waves += 1
			foes = a.heretics.filter(func(h: HereticSim) -> bool: return h.alive())
		alive = foes.size()
		if p.vitals.hp < hp:
			struck += 1
			due["struck"] = t + 2
		if p.vitals.hp < 35:
			p.vitals.hp = Config.PLAYER_HP_MAX
		hp = p.vitals.hp
		if foes.filter(func(h: HereticSim) -> bool: return h.pos.distance_to(p.sim_position) < CLOSE_PX).size() >= 4 and not due.has("close"):
			due["close"] = t
		_play(p, foes, t)
		if t >= next_skill:
			p.skills.resource = Skills.resource_cap(p.class_id())
			if slot == Skills.Slot.CHOICE and not own.is_empty():
				p.skills.choice = own[chosen % own.size()]
				chosen += 1
			p.skills.start_cooldown(slot, 0)
			Input.action_press(KEYS[slot])
			next_skill = t + 75
		elif t == next_skill - 72:
			Input.action_release(KEYS[slot])
			slot = (slot + 1) % KEYS.size()
		if p.action_skill != &"" and p.action_tick == Skills.impact_tick(p.action_skill) + 1:
			due["lands"] = t + 2
			if not cast.has(p.action_skill):
				cast.append(p.action_skill)
			it = p.action_skill
			var later: int = Skills.num_i(p.action_skill, "delay_ticks")
			if later > 6:
				due["comes"] = t + later + 2
		for why: String in due.keys():
			if t < due[why]:
				continue
			due.erase(why)
			var what: String = "%s %s" % [why, it] if why in ["lands", "comes"] else why
			if t - last >= (GAP if why == what else 8) and _counts.get(what, 0) < MOST[why]:
				last = t
				_counts[what] = _counts.get(what, 0) + 1
				await _shot(p, "%s at %d" % [what, t])
		await physics_frame
	_save(p)
	print("FIGHT done %s %s: %d waves, %d fell, struck %d times, skills %s, pictures %d, %d ticks" % [p.class_id(), _place, waves, fell, struck, cast, _taken, Engine.get_physics_frames() - from])
	quit()


## What the hand does this tick: toward the nearest to where its weapon reaches (a bow and a staff from afar, backing off), aim at his body, strike, and away from every
## other blow that is about to fall.
func _play(p: Player, foes: Array[HereticSim], t: int) -> void:
	var it: HereticSim = null
	for h: HereticSim in foes:
		if it == null or h.pos.distance_to(p.sim_position) < it.pos.distance_to(p.sim_position):
			it = h
	if it == null:
		return
	var off: Vector2 = it.pos - p.sim_position
	var afar: bool = p.class_id() in ["archer", "cleric"]
	var want: Vector2 = Vector2(48.0, 90.0) if afar else Vector2(6.0, 18.0)
	var go: Vector2 = off.normalized() if off.length() > want.y else -off.normalized() if off.length() < want.x else off.normalized().orthogonal() * (1.0 if t / 90 % 2 == 0 else -1.0)
	var way: Vector2 = MapCam.now.in_picture(go)
	for key: Array in [[&"move_left", way.x < -0.4], [&"move_right", way.x > 0.4], [&"move_up", way.y < -0.4], [&"move_down", way.y > 0.4]] as Array[Array]:
		var act: StringName = key[0]
		if key[1]:
			Input.action_press(act)
		else:
			Input.action_release(act)
	p.test_aim = off + Combat.lifted(12.0)
	if off.length() < want.y + 8.0:
		Input.action_press(&"use_item")
	else:
		Input.action_release(&"use_item")
	var falls: bool = foes.any(func(h: HereticSim) -> bool:
		return h.state == HereticSim.State.ATTACK and h.state_ticks == h.telegraph() - 6 and (afar or h.id % 2 == 0) and h.pos.distance_to(p.sim_position) < CLOSE_PX)
	if falls:
		Input.action_press(&"dash")
	else:
		Input.action_release(&"dash")


## The feet of the first tile with 13 x 13 free tiles round it.
static func _room(a: Arena) -> Vector2:
	for c: Vector2i in a.spawn_cells:
		var free: bool = true
		for y: int in 13:
			for x: int in 13:
				free = free and Movement.can_stand(a.data, Arena.spawn_feet(c + Vector2i(x - 6, y - 6)))
		if free:
			return Arena.spawn_feet(c)
	print("FIGHT bad, no room")
	return Arena.spawn_feet(a.spawn_cells[0])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame


func _shot(p: Player, why: String) -> void:
	var burnt: int = 0
	if not _blind:
		paused = true
		for i: int in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var all: Image = root.get_texture().get_image()
		all.convert(Image.FORMAT_RGB8)
		all.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
		var px: PackedByteArray = all.get_data()
		for i: int in range(0, px.size(), 12):
			burnt += int(maxi(maxi(px[i], px[i + 1]), px[i + 2]) >= 250)
		burnt = roundi(100.0 * burnt / (px.size() / 12))
		if _sheet == null:
			_sheet = Image.create_empty(CELL.x * 2, CELL.y * SHEET / 2, false, Image.FORMAT_RGB8)
		_sheet.blit_rect(all, Rect2i(Vector2i.ZERO, CELL), Vector2i(_taken % SHEET % 2 * CELL.x, _taken % SHEET / 2 * CELL.y))
		paused = false
	print("FIGHT %s_%s_%d.%d: %s, burnt %d" % [p.class_id(), _place, _taken / SHEET, _taken % SHEET, why, burnt])
	_taken += 1
	if _taken % SHEET == 0:
		_save(p)


func _save(p: Player) -> void:
	if _sheet != null:
		_sheet.save_png("%s/fight_%s_%s_%d.png" % [OS.get_environment("OUT"), p.class_id(), _place, (_taken - 1) / SHEET])
	_sheet = null
