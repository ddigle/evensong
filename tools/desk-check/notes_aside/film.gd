extends SceneTree
## Films the notes beside the open crafting panel while a villager speaks under them (Hud._keep_off_speech): before anybody speaks, the villager's words with
## the notes moved under them, and after the bubble is gone; then the words of somebody who stands under the panel itself (SpeechBubble._fold). For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/aside_<alone | speaks | after | below>.png; where both stand on stdout.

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
	if not await _find(his, 0, 90):
		print("FILM aside: no place to stand where the words come up at the top left")
	his.bubble.hush()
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
	main.close_crafting()
	await _wait(5)
	if not await _find(his, 260, 480):
		print("FILM aside: no place to stand where the words come up at the top right")
	main.toggle_hand()
	await _wait(20)
	await _shot("below", his)
	quit()


## Stands where his bubble comes up at the top of the screen, its left end between `from` and `to`.
func _find(his: VillagerView, from: int, to: int) -> bool:
	for down: int in range(60, 260, 10):
		for east: int in range(80, 180, 20):
			var at: Vector2 = his.position + Vector2(east if from == 0 else -east, down)
			if not Movement.can_stand(main.world.data, at):
				continue
			main.player.teleport(at)
			main.camera.follow()
			his.bubble.say(NamesKo.VILLAGER_THANKS[&"innkeeper"][0])
			await _wait(3)
			var b: Rect2i = his.bubble.on_screen()
			if b.position.y < (34 if from == 0 else 70) and b.position.x >= from and b.position.x < to:
				return true
	return false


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
