extends SceneTree
## Films the evening the village's lamps are lit by hand (LampEvening), at the altar's step --tier=<0..2> (2): as it begins with all of them out; the first two
## seconds into it, before (in the river village its dark glass in three sizes, 75 to 130 %, and three colours, 50 to 200 %), as and after it is lit, and the ring
## on the ground in three widths; half a minute later the last, and all of them a moment after; then the night of another evening on which nobody lit any.
## Pictures: OUT/lamps_<n>_<what><tag>.png (--tag=<word>); words on stdout. For list.txt:
##   script|film.gd|--test-no-spawns --test-no-creatures --tag=oak
##   script|film.gd|--map=new --test-no-spawns --test-no-creatures --tag=river
const FAR: float = 1.4 * Config.TILE
var _out: String = ""
var _tag: String = ""
var _tier: int = 2
var _blind: bool = false
var _main: Main
var _n: int = 0
var _foot: Vector2 = Vector2.ZERO  # of the lamp he stands by


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = "_" + arg.get_slice("=", 1)
		elif arg.begins_with("--tier="):
			_tier = arg.get_slice("=", 1).to_int()
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	var d: WorldData = _main.world.data
	_main.world_progress().altar_tier = _tier
	for e: EditLog.WorldEdit in Village.raise_edits(d, _tier):
		_main.world.apply_edit(e)
	_main.world_progress().day = LampEvening.FROM_DAY
	await _wait(150)  # the houses come up
	_main.day_clock.set_ticks(LampEvening.FROM - 2)
	await _wait(30)
	await _shot("begins")
	var lamps: LampEvening = _main.lamp_evening
	_stand(lamps.posts[_nearest(lamps)].foot)
	await _wait(100)
	await _shot("out")
	await _glasses()
	_main.pick_up()
	for age: int in [10, 14, 40] as Array[int]:
		await _wait(age)
		await _shot("lit_%d" % age)
	await _rings()
	_main.day_clock.set_ticks(LampEvening.FROM + 25 * 60)
	while lamps.out.size() > 1:
		_stand(lamps.posts[_nearest(lamps)].foot)
		await _wait(6)
		_main.pick_up()
		if not _blind:
			await _wait(20)
	_stand(lamps.posts[lamps.out[0]].foot)
	await _wait(40)
	await _shot("last_out")
	_main.pick_up()
	await _wait(45)
	await _shot("all")
	_main.player.teleport(DungeonGen.arrival_below(Rect2i(d.altar_rect.position, d.altar_rect.size)) + Vector2(0.0, 2.0 * Config.TILE))
	await _wait(90)
	await _shot("altar")
	_main.world_progress().day = LampEvening.FROM_DAY + LampEvening.EVERY
	_main.world_progress().marks = 0
	_main.day_clock.set_ticks(LampEvening.UNTIL - 60)
	await _wait(50)
	await _shot("nobody")
	await _wait(60 + LampEvening.SELF_GAP * 9 + 60)
	await _shot("night")
	quit()


## The dark box before a lamp's glass in other sizes and colours (by eye): the river village alone has one.
func _glasses() -> void:
	var t: Town3D = View3D.live.town if View3D.live != null else null
	if t == null:
		return
	for wide: float in [0.75, 1.0, 1.3] as Array[float]:
		for dark: float in [0.5, 1.0, 2.0] as Array[float]:
			for n: MeshInstance3D in t._dark:
				if n != null:
					n.scale = Vector3.ONE * wide
					((n.mesh as BoxMesh).material as StandardMaterial3D).albedo_color = Color(Town3D.GLASS_OUT * dark, 1.0)
			await _wait(4)
			await _shot("glass_%d_%d" % [int(wide * 100.0), int(dark * 100.0)])
	for n: MeshInstance3D in t._dark:
		if n != null:
			n.scale = Vector3.ONE
			((n.mesh as BoxMesh).material as StandardMaterial3D).albedo_color = Town3D.GLASS_OUT


## The ring on the ground in other widths (px), each a third of a second old.
func _rings() -> void:
	if View3D.live == null:
		return
	for wide: float in [28.0, 40.0, 56.0] as Array[float]:
		View3D.live.rite.wave(_foot, wide, 1.0, Road3D.HUE, 0.0)
		await _wait(20)
		await _shot("ring_%d" % int(wide))
		await _wait(50)


## Before the lamp whose foot is at `foot`, or beside it, wherever there is room; he looks at it.
func _stand(foot: Vector2) -> void:
	_foot = foot
	for i: int in 16:
		var way: Vector2 = Vector2.from_angle(PI / 2.0 + ceili(i / 2.0) * (TAU / 16.0) * (1.0 if i % 2 == 0 else -1.0))
		if Movement.can_stand(_main.world.data, foot + way * FAR):
			_main.player.teleport(foot + way * FAR)
			_main.player.aim_sector = posmod(roundi((-way).angle() / (TAU / 8.0)), 8)
			return
	print("FILM no room by %s" % foot)


func _shot(what: String) -> void:
	_n += 1
	var lamps: LampEvening = _main.lamp_evening
	print("FILM lamps_%d_%s: tick=%d dark=%.2f me=%s lit=%d/%d %s prompt=%s notes=%s" % [_n, what, _main.day_clock.ticks, _main.day_clock.darkness(),
		Aim.feet_cell(_main.player.sim_position), lamps.lit(), lamps.total, _burn(), _main.prompt_for(_main.player), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/lamps_%d_%s%s.png" % [_out, _n, what, _tag])


## What the pictures really have: the river village's lights by the lamps' numbers (how many each has, how strong) and whose glass is dark; else the oak one's.
func _burn() -> String:
	var t: Town3D = View3D.live.town if View3D.live != null else null
	if t != null:
		var parts: PackedStringArray = []
		for i: int in t._posts.size():
			var its: Array = t._posts[i]
			var first: Town3D.Piece = its[0] if not its.is_empty() else null
			parts.append("%d:%dx%.2f%s%s" % [i, its.size(), first.lamp.light_energy if first != null else -1.0, "" if first != null and first.node.visible else " hidden",
				" dark" if i < t._dark.size() and t._dark[i] != null and t._dark[i].visible else ""])
		return "town halos=%d [%s]" % [t._halos.size(), ", ".join(parts)]
	return "flat %s" % [_main.world.village._lights.slice(0, 9).map(func(l: PointLight2D) -> float: return snappedf(l.energy, 0.01))]


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame


func _nearest(lamps: LampEvening) -> int:
	var best: int = lamps.out[0]
	for i: int in lamps.out:
		if lamps.posts[i].foot.distance_to(_main.player.sim_position) < lamps.posts[best].foot.distance_to(_main.player.sim_position):
			best = i
	return best
