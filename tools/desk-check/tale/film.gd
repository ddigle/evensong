extends SceneTree
## Films the farmer telling his tale (VillageTales): its beginning, the new scarecrow, a bag too full for the gift, the end with the notes. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/tale_<begins | gives | full | ends>.png
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.folk == null:
		await physics_frame
	_main.player.local_input = false
	var p: WorldProgress = _main.world_progress()
	var inv: Inventory = _main.player.inventory
	_main.put_test_favour(&"farmer", false)
	await _wait(60)
	p.served.append(&"farmer")
	await _part(p, 3, "begins")
	p.tales[&"farmer"] = 8
	await _part(p, 8, "gives")
	p.served.clear()
	for i: int in inv.size():
		if inv.slots[i] == null:
			inv.slots[i] = ItemStack.new(&"sword", 1, 0)
	await _part(p, 11, "full")
	for i: int in inv.size():
		if inv.slots[i] != null and inv.slots[i].id == &"sword":
			inv.slots[i] = null
	_main.hud._note_until.fill(1)
	await _part(p, 11, "ends")
	quit()


func _part(p: WorldProgress, favours: int, name: String) -> void:
	p.tales[&"farmer"] = favours
	_main.talk_to(&"farmer")
	await _wait(75)  # the seeds and the money are in the bag, the bubble is whole
	var said: PackedStringArray = []
	for v: VillagerView in _main.folk.views:
		if v.id == &"farmer":
			said = v.bubble.lines
	print("FILM tale_%s favours=%d seeds=%d notes=%s: %s" % [name, p.tale(&"farmer"), _main.player.inventory.count_of(&"seed_healing"), _main.hud._note_texts, " ".join(said)])
	for t: String in _main.hud._note_texts:
		print("FILM   note %d px" % UiText.width(t))
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/tale_%s.png" % [_out, name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
