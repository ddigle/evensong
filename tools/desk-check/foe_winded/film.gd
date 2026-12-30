extends SceneTree
## A crossbow, a firebomb and a priest with somebody at their heels (Config.HERETIC_BACK_OFF_TICKS): is it seen that one is out of breath, and is it not taken
## for a blow it took or for a stun? Each steps back, stands out of breath, then the same one is struck, and stunned, to lay beside it. The lines are in
## list.txt: in the first dungeon, and at night outside, where one meets them most.
## Pictures: OUT/<dungeon | night>_<kind>_<back | winded | struck | stunned>_<ticks>.png; words: a FILM line for each.

const KINDS: Array[StringName] = [HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.PRIEST]
const WINDED: PackedInt32Array = [3, 9, 15, 21, 27, 33]
const AFTER: PackedInt32Array = [1, 5, 9, 13]
const HEELS: float = 26.0
## The open dark floor it needs: tiles to the left and right, up and down.
const ROOM: Vector2i = Vector2i(5, 1)

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _main: Main
var _arena: Arena
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	for i: int in 120:
		await physics_frame  # till it is in the dungeon
	_arena = _main.arena_here()
	_arena.spawn_timer = -1000000  # nobody comes
	_arena.hauler = null
	_arena.mark = null
	var at: Vector2 = _open()
	_main.player.teleport(at)
	for i: int in 60:
		await physics_frame
	for kind: StringName in KINDS:
		_arena.heretics.clear()
		var h: HereticSim = _arena.spawn_heretic(at - Vector2(40, 0), kind)
		h.cooldown = 100000
		for i: int in 40:
			await _heels(h)
		await _shot("%s_back_40" % kind, h)
		while h.winded == 0:
			await _heels(h)
		for ticks: int in WINDED:
			while h.winded > Config.HERETIC_WINDED_TICKS - ticks:
				await _heels(h)
			await _shot("%s_winded_%02d" % [kind, ticks], h)
		h.pos = at
		h.backed = 0
		h.winded = 0
		_arena.hit_heretic(h, 1, _main.player.get_instance_id())
		await _after(h, "%s_struck" % kind)
		_arena.stun_heretic(h, 60)
		await _after(h, "%s_stunned" % kind)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done")
	quit()


func _after(h: HereticSim, name: String) -> void:
	var ticks: int = 0
	for to: int in AFTER:
		while ticks < to:
			await _heels(h)
			ticks += 1
		await _shot("%s_%02d" % [name, to], h)


## One tick, the player at its heels.
func _heels(h: HereticSim) -> void:
	_main.player.teleport(h.pos - Vector2(HEELS, 0))
	_main.player.vitals.hp = Config.PLAYER_HP_MAX
	await physics_frame


## The open dark floor nearest to where he came in.
func _open() -> Vector2:
	var d: WorldData = _arena.data
	var best: Vector2 = Vector2.INF
	var from: Vector2 = _main.player.sim_position
	for y: int in range(ROOM.y, d.size.y - ROOM.y):
		for x: int in range(ROOM.x, d.size.x - ROOM.x):
			var at: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if at.distance_to(from) < best.distance_to(from) and _free(d, Vector2i(x, y)):
				best = at
	if best == Vector2.INF:
		push_error("no open dark floor here")
		quit(1)
	return best


func _free(d: WorldData, middle: Vector2i) -> bool:
	if _main.boss_fight() != null and _main.boss_fight().room.holds(Arena.spawn_feet(middle)):
		return false
	for dy: int in range(-ROOM.y, ROOM.y + 1):
		for dx: int in range(-ROOM.x, ROOM.x + 1):
			var feet: Vector2 = Arena.spawn_feet(middle + Vector2i(dx, dy))
			if not Movement.can_stand(d, feet) or _arena.in_light(feet):
				return false
	return true


func _shot(name: String, h: HereticSim) -> void:
	name = ("night_" if _arena.data.map_id == Config.MAP_SURFACE else "dungeon_") + name
	print("FILM %s winded=%d state=%d pose=%s" % [name, h.winded, h.state, HereticArt.pose(h)])
	if _blind:
		return
	paused = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()
	paused = false
