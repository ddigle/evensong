extends "film.gd"
## What is seen the moment a shot stops, on a wall and on a foe at once, as far off to either side. For stops.txt; OUT/stuck_<map>_<what>.png:
##   stop_<light | arrow>_both: the whole picture a few ticks after both have landed
##   stop_<light | arrow>_<wall | foe | air>: seven moments of the one place in a row, 3 ticks apart (air: its way was over). `wall` is the one to ask about, with
##   nothing said: "what happened here?" (it should be read as stopped by the wall, not as a hit)
const SPEED: float = 300.0
const CUT: Vector2i = Vector2i(360, 300)
const MOMENTS: int = 7
const STEP: int = 3


func _course(_f: BossFight) -> void:
	var d: WorldData = _main.current_world().data
	_main.player.teleport(_open(d, _main.player.sim_position))
	await _wait(500)
	var me: Vector2 = Combat.body_point(_main.player.sim_position)
	var far: float = 0.0
	while far < 400.0 and not Combat.blocks_line(d, Aim.cell_of(me + Vector2(far, 0.0))):
		far += 1.0
	if far > 100.0:  # nearer, that both are in the picture and large
		_main.player.teleport(_main.player.sim_position + Vector2(far - 72.0, 0.0))
		me = Combat.body_point(_main.player.sim_position)
		far = 72.0
		await _wait(60)
	var a: Arena = _main.arena_here()
	var foe: HereticSim = a.spawn_heretic(_main.player.sim_position - Vector2(far, 0.0))
	for light: bool in [true, false]:
		var what: String = "light" if light else "arrow"
		for where: String in ["both", "air"]:
			foe.hp = Config.HERETIC_HP
			foe.pos = _main.player.sim_position - Vector2(far, 0.0)
			foe.stun_ticks = 600
			await _wait(30)
			var lands: int = roundi(far / SPEED * 60.0)
			if where == "both":
				_send(light, me, Vector2.RIGHT, 100)
				_send(light, me, Vector2.LEFT, 100)
			else:
				lands = 12
				_send(light, me, Vector2(1.0, 0.8).normalized(), lands)
			await _wait(lands - STEP * 2)
			var rows: Dictionary[String, Image] = {}
			var ends: Vector2 = me + Vector2(1.0, 0.8).normalized() * lands * SPEED / 60.0
			for i: int in MOMENTS:
				var whole: Image = await _look()
				if where == "both":
					_put(rows, "wall", whole, me + Vector2(far, 0.0), i)
					_put(rows, "foe", whole, foe.pos - Vector2(0.0, 4.0), i)
					if i == 3 and whole != null:
						whole.save_png("%s/stuck_%s_stop_%s_both.png" % [OS.get_environment("OUT"), _tag, what])
				else:
					_put(rows, "air", whole, ends, i)
				await _wait(STEP)
			_say("%s, %s: %d there, foe %d hp, %d bits fly" % [what, where, _stuck().arrows.size(), foe.hp, View3D.live.debris.get_child_count()])
			for k: String in rows:
				rows[k].save_png("%s/stuck_%s_stop_%s_%s.png" % [OS.get_environment("OUT"), _tag, what, k])
			await _wait(40)
			_clear()


func _send(light: bool, from: Vector2, way: Vector2, left: int) -> void:
	_fly(from, way, false, SPEED, left)
	var s: Arena.Shot = _main.arena_here().shots[-1]
	s.item = &"holy_light" if light else &"bow"
	s.kind = Combat.Kind.BOLT if light else Combat.Kind.ARROW
	s.damage = 8
	s.owner_id = _main.player.get_instance_id()


func _look() -> Image:
	if _blind:
		return null
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## The place round world px `at` of picture `whole`, as the `i`th of row `name`.
func _put(rows: Dictionary[String, Image], name: String, whole: Image, at: Vector2, i: int) -> void:
	if whole == null:
		return
	if not rows.has(name):
		rows[name] = Image.create_empty(CUT.x * MOMENTS + 8 * (MOMENTS - 1), CUT.y, false, whole.get_format())
	var v: View3D = View3D.live
	var on: Vector2 = v.cam.unproject_position(v.to_global(v.ground.at(at, Config.SHOT_DRAW_LIFT_PX))) / v.cam.get_viewport().get_visible_rect().size * Vector2(whole.get_size())
	var from: Vector2i = (Vector2i(on) - CUT / 2).clamp(Vector2i.ZERO, whole.get_size() - CUT)
	rows[name].blit_rect(whole, Rect2i(from, CUT), Vector2i(i * (CUT.x + 8), 0))
