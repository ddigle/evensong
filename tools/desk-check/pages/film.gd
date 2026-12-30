extends SceneTree
## Films the collection's pages: the class's own of who opens it, a page of another class, everybody's, and one with a row full. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-no-spawns --test-no-creatures --weather=clear --class=paladin
## Pictures: OUT/1_paladin.png and so on; the FILM lines say what each page says.
var _out: String = ""
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	for i: int in 90:
		await physics_frame
	var c: Collection = _main.world_collection()
	c.kills = 6
	c.did("paladin", &"purify", 63)
	c.did("paladin", &"elite", 2)
	c.did("paladin", &"taunt", 30)
	c.did("miner", &"dig", 410)
	c.did("miner", &"iron", 5)
	c.did("herbalist", &"brew", 10)
	c.did("herbalist", &"gather", 12)
	c.did("miner", &"reap", 14)
	c.did("cleric", &"cook", 1)
	for id: StringName in [&"hunt_hare", &"take_lamp_fox", &"first_hide_fine", &"shrine_broken", &"star_found"]:
		c.register(id)
	_main.toggle_collection()
	var panel: CollectionPanel = _main.hud.collection
	await _shot("1_paladin")
	panel.move_selection(1)
	await _shot("2_paladin_taunt")
	panel.turn_to("miner", 1)
	await _shot("3_miner_iron")
	panel.turn_to("archer", 4)
	await _shot("4_archer")
	panel.turn_to("herbalist", 2)
	await _shot("5_herbalist")
	panel.turn_to("", 2)
	await _shot("6_all")
	for i: int in range(3, Collection.page_rows("").size()):  # the rows added since: what each says
		panel.turn_to("", i)
		await _shot("7_all_%s" % panel.selected_row()["id"])
	c.did("miner", &"elite_down")
	c.did("miner", &"called")
	panel.turn_to("", 4)
	await _shot("8_all_more")
	for tier: int in [0, 1]:  # the second tier's rows, before and after the altar opens the second dungeon
		panel.altar = tier
		for id: String in ["paladin", "miner", "cleric", "herbalist"]:
			panel.turn_to(id, 4 if id != "herbalist" or tier > 0 else 3)
			await _shot("9_tier%d_%s" % [tier, id])
	quit()


func _shot(what: String) -> void:
	for i: int in 10:
		await process_frame
	var panel: CollectionPanel = _main.hud.collection
	var id: StringName = panel.selected_row()["id"]
	print("FILM %s page=%s %d/%d at=%s %s: %s" % [what, NamesKo.page(panel.page), panel.collection.page_count(panel.page), Collection.page_rows(panel.page).size(),
		NamesKo.entry(id), panel.collection.progress_of(id), NamesKo.entry_how(panel.selected_row())])
	if DisplayServer.get_name() != "headless" and not _out.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_out, what])
