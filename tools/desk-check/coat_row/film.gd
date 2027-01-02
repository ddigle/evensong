extends SceneTree
## Films the row under the leader's line while the merchant's potions are out, for who wears no armour: with nothing towards it (the words as they were), one iron
## of the two, what the bag brings, the money, all of it for the anvil; and last, for who has not been in the leader's room, what he is to be beaten for. For list.txt:
##   script|film.gd|--class=paladin --map=new --look=ma --seed=2 --time=9000 --weather=clear --test-no-spawns --test-no-creatures
## Pictures: OUT/coat_<nothing | one | bag | money | all | why>.png
const HAS: Dictionary[String, Dictionary] = {"nothing": {}, "one": {&"ore_iron": 1}, "bag": {&"log": 16}, "money": {&"money": 34}, "all": {&"ingot_iron": 2, &"ingot_copper": 1}}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).folk == null or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	main.player.local_input = false
	await _wait(90)
	var inv: Inventory = main.player.inventory
	main._next_met.assign([Crafting.WORKBENCH, Crafting.ANVIL])
	main.world_shop().stock[&"potion_healing"] = 0
	main._leader_met = true  # the armour's words alone
	for what: String in HAS:
		for i: int in inv.size():
			inv.slots[i] = null
		inv.add(&"sword_t1", 1)
		for id: StringName in HAS[what]:
			var n: int = HAS[what][id]
			inv.add(id, n)
		inv.changed.emit()
		await _wait(60)  # past Main.ERRAND_LOOK_TICKS
		await _shot(main, what, "" if blind else out)
	main._leader_met = false
	while main.hud.next_hint != NamesKo.HINT_WHY_LEADER:
		await physics_frame
	await _shot(main, "why", "" if blind else out)
	quit()


func _shot(main: Main, what: String, out: String) -> void:
	print("FILM coat_%s: %s | %s" % [what, " ".join(main.hud.next_step), main.hud.next_hint])
	if out.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/coat_%s.png" % [out, what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
