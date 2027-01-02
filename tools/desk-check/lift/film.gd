extends SceneTree
## Films a friend got up by one who holds the attack down all the while (docs/design/combat.md "싸우면서 일으키기"), on both screens. For list.txt, two lines
## that start together:
##   script|film.gd|--host=24673 --net-start=1 --class=archer --test-no-spawns --test-no-creatures --weather=clear
##   script|film2.gd|--join=127.0.0.1:24673 --class=paladin --weather=clear
## The host's archer lies down beside the guest, who strikes on for a while and then holds F as well. Pictures, OUT/<host | client>_<moment>.png: strikes
## (before F), stands (half a second of the five: no blow, the gold bar begun), nearly (four and a half), up. Its words say how many blows he began before and after.
const ROOM: Rect2i = Rect2i(-4, -4, 12, 9)
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _kept: Dictionary[String, Image] = {}
var _blows: int = 0
var _fallen: Player


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	var he: Player = null
	var fallen: Player = null
	for slot: int in _main.net.slots():
		var p: Player = _main.net.members[slot].player
		if p.class_id() == "paladin":
			he = p
		else:
			fallen = p
	if _who == "host":
		he.teleport(_meadow(he.data))
		fallen.teleport(he.sim_position + Vector2(16, 0))
	_fallen = fallen
	await _wait(60)
	if _who == "client":
		for i: int in he.inventory.hotbar_size:
			var s: ItemStack = he.inventory.stack_at(i)
			if s != null and Gear.base(s.id) == Combat.class_weapon("paladin"):
				he.inventory.select(i)
	else:
		fallen.take_hit(Config.PLAYER_HP_MAX)
	while fallen.vitals.life != Vitals.Life.DOWN:
		await physics_frame
	if _who == "client":
		Input.action_press(&"use_item")
	while he.action_anim < 0:  # the other window is there too only now
		await physics_frame
	await _watch(he, 120)
	await _shot("strikes")
	if _who == "client":
		Input.action_press(&"interact")
	while fallen.vitals.revive_ticks <= 0:  # (the blow he was at)
		await _watch(he, 1)
	_blows = 0
	await _watch(he, 30)
	await _shot("stands")
	while fallen.vitals.life == Vitals.Life.DOWN and fallen.vitals.revive_ticks < Config.REVIVE_TICKS * 9 / 10:
		await _watch(he, 1)
	await _shot("nearly")
	for i: int in 200:
		if fallen.vitals.life == Vitals.Life.DOWN:
			await _watch(he, 1)
	await _shot("up" if fallen.vitals.alive() else "down_still")
	_blows = 0
	Input.action_release(&"interact")
	await _watch(he, 120)
	await _shot("strikes_again")
	Input.action_release(&"use_item")
	for what: String in _kept:
		_kept[what].save_png("%s/%s_%s.png" % [_out, _who, what])
	await _wait(60)
	quit()


func _watch(he: Player, ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
		_blows += int(he.action_anim >= 0 and he.action_tick == 0)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	print("FILM %s %s, blows %d, raised %d" % [_who, what, _blows, _fallen.vitals.revive_ticks])
	if not _blind:
		await RenderingServer.frame_post_draw
		_kept[what] = root.get_texture().get_image()


## Open ground out of the light (blows/film.gd).
static func _meadow(d: WorldData) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				var c: Vector2i = mid + Vector2i(x, y)
				if _open(d, Rect2i(c + ROOM.position, ROOM.size)):
					return Arena.spawn_feet(c)
	return Arena.spawn_feet(mid)


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true
