extends SceneTree
## Films the night the fireflies lead him (docs/design/life-hours.md "가"): the swarm by its first place, the string on its way, the ring as it goes round, with half
## of its mushrooms and when all have come up. For list.txt:
##   script|film.gd|--test-fireflies --class=paladin --map=new --look=ma --seed=2 --test-no-spawns --test-no-creatures
## Pictures: OUT/fireflies_<far | near | string | ring | half | whole>.png. The FILM lines: the tick, which place, the mushrooms so far, the notes.

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).folk == null or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	main.player.local_input = false
	var n: FireflyNight = main.fireflies
	await _wait(FireflyNight.FADE_TICKS + 90)
	var altar: Vector2 = main.world.data.altar_center_px()
	await _shot(main, "far")
	_stand(main, n.middle(0) + n.middle(0).direction_to(altar) * 4.0 * Config.TILE)
	await _wait(60)
	await _shot(main, "near")
	_stand(main, n.middle(0) + n.middle(0).direction_to(altar) * 2.5 * Config.TILE)
	await _wait(FireflyNight.STRING_TICKS)
	await _shot(main, "string")
	await _wait(200)
	_stand(main, n.middle(1))
	await _wait(400)
	_stand(main, n.middle(2) + n.middle(2).direction_to(altar) * 5.0 * Config.TILE)
	while n.ring_from < 0:
		await physics_frame
	await _wait(FireflyNight.SPIN_TICKS - 10)
	await _shot(main, "ring")
	await _wait(FireflyNight.EACH_TICKS * 4)
	await _shot(main, "half")
	await _wait(FireflyNight.EACH_TICKS * 4 + 40)
	await _shot(main, "whole")
	quit()


func _stand(main: Main, at: Vector2) -> void:
	main.player.teleport(at)
	main.camera.follow()


func _shot(main: Main, what: String) -> void:
	var n: FireflyNight = main.fireflies
	var up: int = WildGrowth.RING.filter(func(off: Vector2i) -> bool: return WildGrowth.family(WorldItems.gatherable_at(main.world.data, n.spots[-1] + off)) == &"mushroom").size()
	print("FILM fireflies_%s: tick=%d leg=%d ring=%d mushrooms=%d | %s" % [what, main.day_clock.ticks, n.leg, n.ring_from, up, " / ".join(main.hud._note_texts)])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/fireflies_%s.png" % [_out, what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
