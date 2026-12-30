extends SceneTree
## Films how a class meets its key 3 alone: the word as the third row of its page opens the first skill among foes, and the first press of each of its
## skills, with nobody near and with foes round its place. Prints a line a press: whether it went, what the line over the skill row said, the cooldown.
##   script|first.gd|--class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=9000
## The rows are entered by hand, the foes stand still; what opens, what is said and what goes is the game's own.
## Pictures: OUT/<class>_word_<ticks>_<lit | plain>.png (the slot's frame, Hud.show_new_choice, and the same moment without it), OUT/<skill>_<alone | foes>_<1_early | 2_before | 3_blow | 4_after>.png

const WORD_AT: PackedInt32Array = [20, 150]
## Round the place it comes down on, or in the line of one that runs.
const ROUND: Array[Vector2] = [Vector2(-22, -8), Vector2(20, 6), Vector2(2, 24), Vector2(56, -4)]
const ALONG: Array[Vector2] = [Vector2(-56, 2), Vector2(-30, -6), Vector2(-6, 6), Vector2(-30, 44)]
const ROOM: Rect2i = Rect2i(-3, -5, 14, 10)

var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(120)
	var p: Player = _main.player
	p.teleport(_meadow(p.data))
	_main.camera.follow()
	_rows(2)
	await _wait(300)
	_foes(p.sim_position + Vector2(40, 0), ROUND)
	await _wait(20)
	_rows(3)
	var t: int = 0
	for at: int in WORD_AT:
		await _wait(at - t)
		t = at
		print("FIRST %s word +%d: key3=%s notes=%s" % [p.class_id(), at, p.skills.choice, _main.hud._note_texts])
		_main.hud.show_new_choice()  # its frame lit, then the same without it
		await _wait(2)
		print("FIRST %s frame lit=%s" % [p.class_id(), _main.hud.new_choice_lit(Time.get_ticks_msec())])
		await _shot("%s_word_%03d_lit" % [p.class_id(), at])
		_main.hud._new_from = -Hud.SKILL_NEW_MS
		await _wait(2)
		await _shot("%s_word_%03d_plain" % [p.class_id(), at])
	_arena().heretics.clear()
	_rows(5)
	await _wait(60)
	for id: StringName in Skills.choices(p.class_id()):
		for foes: bool in [false, true] as Array[bool]:
			await _press(id, foes)
	quit()


func _press(id: StringName, foes: bool) -> void:
	var p: Player = _main.player
	var a: Arena = _arena()
	var runs: bool = Skills.num_f(id, "reach_px") > 0.0
	var off: Vector2 = Vector2(96 if runs else 72 if Skills.at_point(id) else 40, 0)
	p.skills.choice = id
	p.skills.start_cooldown(Skills.Slot.CHOICE, 0)
	p.test_aim = off
	_main.hud._skill_text = ""
	if foes:
		_foes(p.sim_position + (off if runs or Skills.at_point(id) else Vector2.ZERO), ALONG if runs else ROUND)
		for h: HereticSim in a.heretics:
			if id == Skills.STAR_RAIN:
				a.casts.note(p.get_instance_id(), h)
	await _wait(20)
	var hits: int = a.stats.get("cast_hits", 0)
	Input.action_press(&"skill_3")
	await _wait(2)
	Input.action_release(&"skill_3")
	var said: String = _main.hud._skill_text
	var name: String = "%s_%s" % [id, "foes" if foes else "alone"]
	for i: int in 70:
		if not a.casts.list.is_empty():
			break
		await _wait(1)
	if a.casts.list.is_empty():
		await _shot(name + "_1_early")
	else:
		var c: ChoiceCasts.Cast = a.casts.list[0]
		var first: int = c.lands_at(0)
		var last: int = c.lands_at(c.spots.size() - 1)
		for at: Array in [["1_early", mini(8, first)], ["2_before", first - 1], ["3_blow", first + 4], ["4_after", last + 30]]:
			while c.age < at[1] and a.casts.list.has(c):
				await _wait(1)
			await _shot("%s_%s" % [name, at[0]])
	print("FIRST %s: went=%s said=%s cooldown=%d hits=%d" % [name, not a.casts.list.is_empty(), said, p.skills.cooldown(Skills.Slot.CHOICE), a.stats.get("cast_hits", 0) - hits])
	while not a.casts.list.is_empty():
		await _wait(1)
	a.heretics.clear()


func _arena() -> Arena:
	return _main.arenas[_main.current_map]


func _rows(n: int) -> void:
	for i: int in Collection.page_rows(_main.player.class_id()).slice(0, n):
		_main.world_collection().register(Collection.id_at(i))


func _foes(at: Vector2, offs: Array[Vector2]) -> void:
	for off: Vector2 in offs:
		_arena().spawn_heretic(at + off, HereticSim.KNIFE)


func _shot(what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, what])


## The foes stay on their spots till the first blow.
func _wait(n: int) -> void:
	for i: int in n:
		var a: Arena = _arena()
		if a.casts.list.is_empty() or a.casts.list[0].done == 0:
			for h: HereticSim in a.heretics:
				h.state = HereticSim.State.ATTACK
				h.state_ticks = 6
		await physics_frame


static func _meadow(d: WorldData) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				if _open(d, Rect2i(mid + Vector2i(x, y) + ROOM.position, ROOM.size)):
					return Arena.spawn_feet(mid + Vector2i(x, y))
	return Arena.spawn_feet(mid)


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true
