extends SceneTree
## Films what a guest's own blows look like on his screen (NetCombat.OwnBlow): he strikes the foe west of him until it falls, as the host strikes the one east. For
## list.txt, two lines that start together. His words tell of every loss he sees: of which foe, whose he takes it for, what it shakes; his foe's should all be his, the
## host's none, and the fallen should slide away from who struck it.
## Pictures: OUT/<host | guest>_<his | hosts>_<which loss>_<ticks since>.png.
const AGES: PackedInt32Array = [1, 4]
const FALL_AGES: PackedInt32Array = [1, 8, 24]
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _kept: Dictionary[String, Image] = {}
var _spot: Vector2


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
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	await _wait(120)
	var foes: Array[HereticSim] = []
	if _who == "host":
		foes = _place()
	await _wait(60)
	_main.net.bots.bot.parse("select:%d;aim:-40,0;wait:%d;use:400;wait:99999" % [Main.weapon_slot(_main.player.inventory, _main.player.class_id()) + 1, 10 if _who == "guest" else 37])
	var was: Dictionary[int, int] = {}
	var losses: Dictionary[int, int] = {}
	var due: Array[Array] = []
	var tick: int = 0
	while tick < 420:
		for i: int in foes.size():
			if foes[i].alive():
				foes[i].pos = _spot + Vector2(-16 if i == 0 else 26, 0)
				foes[i].cooldown = 60
		await physics_frame
		tick += 1
		for h: HereticSim in _main.arena_here().heretics:
			if h.hp < was.get(h.id, h.hp):
				losses[h.id] = losses.get(h.id, 0) + 1
				var whose: String = "his" if h.pos.x < _main.net.members[_guest()].player.sim_position.x else "hosts"
				print("FILM %s: a loss of the foe that is %s: hp %d, %s, how %d, from %s, felt %.2f" % [_who, whose, h.hp,
					"mine" if h.hurt_by == _main.player.get_instance_id() else "another's", h.hurt_how, h.hurt_from - h.pos, PlayerCamera.live().felt()])
				for age: int in AGES if h.alive() else FALL_AGES:
					due.append([tick + age, "%s_%s_%d_%d" % [_who, whose, losses[h.id], age]])
			was[h.id] = h.hp
		for d: Array in due.duplicate():
			var at: int = d[0]
			var name: String = d[1]
			if at <= tick:
				due.erase(d)
				if not _blind:
					await RenderingServer.frame_post_draw
					_kept[name] = root.get_texture().get_image()
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM %s done, %d pictures, bad=%d" % [_who, _kept.size(), _main.net.bad_messages])
	await _wait(60)
	quit()


func _guest() -> int:
	for slot: int in _main.net.slots():
		if (_main.net.members[slot] == _main.net.local) == (_who == "guest"):
			return slot
	return -1


## The guest where he is, the host east of him, a foe beside each: the guest's first.
func _place() -> Array[HereticSim]:
	var a: Arena = _main.arena_here()
	a.heretics.clear()
	_spot = _main.net.members[_guest()].player.sim_position
	_main.player.teleport(_spot + Vector2(44, 0))
	return [a.spawn_heretic(_spot + Vector2(-16, 0), HereticSim.KNIFE), a.spawn_heretic(_spot + Vector2(26, 0), HereticSim.KNIFE)]


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
