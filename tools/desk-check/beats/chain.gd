extends SceneTree
## His plain blows one after another, then none (TallSheet.Move.back: from the end of each into the start of the next, and back to how he stands only after the last): which frame of
## which movement his figure shows, tick by tick (no window needed), and with one (OUT), pictures: each blow as it lands, its last tick, and the way back. chain.txt.
## In a session (the last two lines of it, together) the host strikes, and the guest's machine tells what it shows of him.
const BLOWS: int = 4
const FROM: int = 6000
const WAY: Vector2 = Vector2(40, 0)
var _main: Main
var _out: String = ""
var _n: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT") if DisplayServer.get_name() != "headless" else ""
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	if View3D.live == null and DisplayServer.get_name() == "headless":
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.folk == null:
		await process_frame
	_main.camera.lead_on = false
	_main.first_dodge.knows = true
	var me: Player = _main.player
	var who: Player = me
	var strikes: bool = true
	if _main.net.role != NetSession.Role.OFFLINE:
		while _main.net.slots().size() < 2:
			await physics_frame
		await _wait(120)
		strikes = _main.net.is_host()
		for slot: int in _main.net.slots():
			if not strikes and _main.net.members[slot] != _main.net.local:
				who = _main.net.members[slot].player
		if strikes:
			_main.day_clock.set_ticks(FROM)
			_main.net.host._phase_sent = -1
			for slot: int in _main.net.slots():
				_main.net.members[slot].player.teleport(_main.world.data.altar_center_px() + Vector2(0, 72 if _main.net.members[slot] == _main.net.local else 104))
		while _main.day_clock.ticks < FROM + 200 or _main.day_clock.ticks > FROM + 400:
			await physics_frame
	else:
		await _wait(200)
	me.test_aim = WAY
	var each: int = Player.action_ticks(ItemDB.get_def(Combat.class_weapon(who.class_id())).action)
	var land: int = Combat.impact_tick(Combat.class_weapon(who.class_id()))
	if strikes:
		Input.action_press(&"use_item")
	var runs: PackedStringArray = []
	var was: String = ""
	var long: int = 0
	var began: int = -1
	for t: int in each * BLOWS + 90:
		await physics_frame
		if who.action_anim >= 0 and began < 0:
			began = t
		if began < 0:
			continue
		var since: int = t - began
		if strikes and since == each * (BLOWS - 1) + 5:
			Input.action_release(&"use_item")
		var f: TallFigure = who.character.tall
		var now: String = "%s %d" % [f._in, f._shown] if f != null and who.character.action >= 0 or f != null and f._comes_back() else "stands"
		if now != was:
			if not was.is_empty():
				runs.append("%s x%d" % [was, long])
			was = now
			long = 0
		long += 1
		if since % each in [land, each - 1] and since < each * BLOWS or since - each * BLOWS in [2, 8, 20]:
			await _shot("%d" % since)
	print("CHAIN %s of %s: %s, %s" % ["own" if who == me else "a friend's", who.class_id(), ", ".join(runs), was])
	await _wait(60)
	quit()


func _shot(what: String) -> void:
	_n += 1
	if _out.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/chain_%s_%02d_%s.png" % [_out, _main.player.class_id(), _n, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
