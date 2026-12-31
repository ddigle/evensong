extends SceneTree
## What a blow shows where it lands, in the turned look and in the other: his on a foe, one with silver, one on him from the right, one his oath took part of, one a
## priest's shield took. South of the river village, by day and by night. OUT/<ma | was>_<day | night>_<what>_<ms after>.png
const FIELD: Vector2i = Vector2i(60, 74)
var _main: Main
var _look: String
var _kept: Array[Array] = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	_look = "%s_%s" % ["ma" if MapCam.now.dotted else "was", CliOptions.current().time_pin]
	var p: Player = _main.player
	p.local_input = false
	var at: Vector2 = Arena.spawn_feet(FIELD)
	print("EVENSONG_FILM %s stands %s" % [_look, Arena.terrain_can_stand(p.data, at)])
	p.teleport(at)
	await _wait(240)
	var right: Vector2 = MapCam.now.on_map(Vector2.RIGHT)
	var a: Arena = _main.arena_here()
	a.spawn_heretic(at + right * 24.0, HereticSim.KNIFE)
	var h: HereticSim = a.heretics[-1]
	h.stun_ticks = 100000
	p.tick_controls(Vector2i.ZERO, h.pos, true, false, false, 1.0 / 60.0, false)
	await _wait(60)
	var view: Heretic = _main.combat_views[_main.current_map].heretics[h.id]
	for what: String in ["hit", "metal", "struck", "oath", "held"] as Array[String]:
		match what:
			"hit":
				Feel.foe_hit(view, h.pos, 12, false, false)
			"metal":
				Feel._live._spark(h.pos - Vector2(0, Feel.BODY_UP), Feel.SPARK_FOE, 1.0, h.pos)
				for turn: float in Feel.METAL_BITS:
					Feel._live._bit(h.pos, Feel.BODY_UP, Vector2.RIGHT.rotated(turn), Feel.MAIL_COLOURS[&"mail_silver"])
			"struck":
				Feel._live._struck(p.sim_position, Vector2i.RIGHT, false)
			"oath":
				Feel._live._struck(p.sim_position, Vector2i.RIGHT, true)
			"held":
				Feel._live._shards(h.pos, right)
		await _film(what)
		await _wait(50)
	for row: Array in _kept:
		var shot: Image = row[1]
		shot.save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, row[0]])
	print("EVENSONG_FILM done")
	quit()


## Frames of it as they are shown: written down only at the end, for its own clock is the wall's.
func _film(what: String) -> void:
	var from: int = Time.get_ticks_msec()
	var last: int = -1
	while Time.get_ticks_msec() - from < 300:
		await RenderingServer.frame_post_draw
		var gone: int = Time.get_ticks_msec() - from
		if gone / 36 != last:
			last = gone / 36
			_kept.append(["%s_%03d" % [what, last * 36], root.get_texture().get_image().get_region(Rect2i(760, 340, 480, 360))])


func _wait(n: int) -> void:
	for i: int in n:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
