extends SceneTree
## Films how key 3 opens in a session (● R124), on the host's screen (a paladin) and on a guest's (an archer) at the same time. For list.txt, two lines that
## start together. No --test-choice: the host's window registers rows of both classes' pages, as playing would.
##   shut    two rows: the key is locked, and the guest's collection panel says how many are missing
##   opened  the third: each is told of his first skill, on his key 3
##   herd    the guest presses 3: his spirits run, on both screens
##   bulwark the host presses 3: his shield stands, on both
##   more    five rows: in the altar's light the guest is told of the second
##   chosen  and takes it in the panel (once his spirits are his again: a skill still coming back is not changed)
## Pictures: OUT/<host | guest>_<name>.png, each at the same tick of the day on both.
const FROM: int = 6000
const TIMES: Dictionary[String, int] = {"shut": FROM + 200, "opened": FROM + 380, "herd": FROM + 560, "bulwark": FROM + 760, "more": FROM + 1900, "chosen": FROM + 2020}
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	_main.player.test_aim = Vector2(0, 60) if _who == "guest" else Vector2(40, 40)
	if _who == "host":
		_rows(2)
		_main.day_clock.set_ticks(FROM)
		_main.net.host._phase_sent = -1
		var lit: Vector2 = _main.world.data.altar_center_px() + Vector2(0, 72)
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.teleport(lit + Vector2(40 if m == _main.net.local else -8, 0))
	while _main.day_clock.ticks < FROM or _main.day_clock.ticks > FROM + 150:
		await physics_frame
	await _till(FROM + 160)
	if _who == "guest":
		_main.toggle_collection()
	await _shot("shut")
	if _who == "guest":
		_main.toggle_collection()
	await _till(TIMES["opened"] - 60)
	_rows(3)
	await _shot("opened")
	await _till(TIMES["herd"] - 40)
	if _who == "guest":
		await _key()
	await _shot("herd")
	await _till(TIMES["bulwark"] - 40)
	if _who == "host":
		await _key()
	await _shot("bulwark")
	await _till(TIMES["more"] - 1000)  # what the rows bring is read first, then he is told of the second
	_main.hud._note_texts.clear()
	_main.hud._note_until.clear()
	_rows(5)
	await _shot("more")
	if _who == "guest":
		_main.toggle_collection()
		await _till(TIMES["chosen"] - 40)
		_main.choose_skill(_main.hud.choice.next())
	await _shot("chosen")
	print("FILM %s done bad=%d" % [_who, _main.net.bad_messages])
	await _wait(60)
	quit()


## The host's: both classes' pages have `n` rows from now on.
func _rows(n: int) -> void:
	if _who == "host":
		for page: String in ["paladin", "archer"]:
			_main.world_collection().put_test_page(page, n)


func _key() -> void:
	Input.action_press(&"skill_3")
	await _wait(3)
	Input.action_release(&"skill_3")


func _till(ticks: int) -> void:
	while _main.day_clock.ticks < ticks:
		await physics_frame


func _shot(what: String) -> void:
	await _till(TIMES[what])
	var p: Player = _main.player
	var here: Arena = _main.arena_here()
	var casts: Array = here.casts.list.map(func(c: ChoiceCasts.Cast) -> StringName: return c.skill) if here != null else []
	print("FILM %s_%s: tick=%d open=%d key3=%s why='%s' chosen=%d casts=%s panel=%s [%s | %s] notes=%s" % [_who, what, _main.day_clock.ticks, p.skills.door, p.skills.choice,
		Skills.refusal(p, Skills.Slot.CHOICE), _main.world_collection().chosen_at(Config.CLASSES.find(p.class_id())), casts, _main.hud.choice.visible,
		_main.hud.choice.says(0) if _main.hud.choice.visible else "", _main.hud.choice.says(1) if _main.hud.choice.visible else "", _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _who, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
