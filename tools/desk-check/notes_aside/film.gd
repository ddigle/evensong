extends SceneTree
## Films the notes beside the open crafting panel while a villager speaks under them (Hud._keep_off_speech): before anybody speaks, the villager's words with
## the notes moved under them, and after the bubble is gone. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/aside_<alone | speaks | after>.png; where both stand on stdout.

var main: Main
var out: String = ""
var blind: bool = true


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	out = OS.get_environment("OUT")
	blind = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	main = current_scene
	main.player.local_input = false
	while main.folk == null:
		await physics_frame
	await _wait(90)
	var his: VillagerView = main.folk.views.filter(func(v: VillagerView) -> bool: return v.id == &"innkeeper")[0]
	for e: Vector2 in [Vector2(120.0, 70.0), Vector2(110.0, 50.0), Vector2(100.0, 30.0), Vector2(90.0, 60.0)] as Array[Vector2]:
		if Movement.can_stand(main.world.data, his.position + e):
			main.player.teleport(his.position + e)
			break
	main.camera.follow()
	main.player.inventory.add(&"log", 3)
	await _wait(30)
	main.toggle_hand()
	await _wait(5)
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main.hud.note(NamesKo.DUSK, 60000)
	main.hud.note(NamesKo.NEW_RECIPE % NamesKo.item(&"planks"), 60000)
	await _wait(20)
	await _shot("alone", his)
	his.bubble.say(NamesKo.VILLAGER_THANKS[&"innkeeper"][0])
	await _wait(20)
	await _shot("speaks", his)
	his.bubble.hush()
	await _wait(20)
	await _shot("after", his)
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, his: VillagerView) -> void:
	var hud: Hud = main.hud
	print("FILM aside_%s: panel %s, notes at %s [%s], speech %s" % [what, main.crafting_open(), hud.notes_at(), " / ".join(hud._note_texts),
		his.bubble.on_screen() if his.bubble.talking() else "none"])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/aside_%s.png" % [out, what])
