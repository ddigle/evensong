extends SceneTree
## Films the smith's tale (VillageTales): its beginning, the new grindstone, the end with the notes; then the grindstone itself: what F says there, the note
## and the card once it was used, the refusal of a second time. For list.txt, once for each village:
##   script|film.gd|--map=new --seed=9 --time=9000 --test-altar-tier=2 --give=sword_t1 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/smith_<village>_<begins | gives | ends | before | honed | card | again>.png
var _out: String = ""
var _blind: bool = false
var _main: Main
var _village: String = ""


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
	_village = str(Village.Kind.keys()[Village.kind_of(_main.world.data)]).to_lower()
	var p: WorldProgress = _main.world_progress()
	_main.put_test_favour(&"smith", false)
	await _wait(60)
	p.served.append(&"smith")
	await _part(p, 3, "begins")
	await _part(p, 8, "gives")
	p.served.clear()
	await _part(p, 11, "ends")
	_main.hud._note_until.fill(1)
	await _wait(420)  # his bubble is gone
	_main.put_test_tale(&"smith")
	var inv: Inventory = _main.player.inventory
	for i: int in inv.hotbar_size:
		if inv.slots[i] != null and inv.slots[i].id == &"sword_t1":
			inv.select(i)
	await _wait(60)
	await _shot("before")
	_main.hud._note_until.fill(1)
	await _wait(5)
	_main.pick_up()
	await _wait(8)
	await _shot("honed")
	await _wait(50)
	_main.hud.set_open(true)
	_main.hud.hover_point = Vector2(Hud.slot_origin(inv.selected, inv.hotbar_size, _main.hud.view_size())) + Vector2(9, 9)
	await _wait(20)
	await _shot("card")
	_main.hud.hover_point = Vector2(-1, -1)
	_main.hud.set_open(false)
	_main.hud._note_until.fill(1)
	await _wait(20)
	_main.pick_up()
	await _wait(20)
	await _shot("again")
	quit()


func _part(p: WorldProgress, favours: int, name: String) -> void:
	p.tales[&"smith"] = favours
	_main.talk_to(&"smith")
	await _wait(75)  # what he gives is in the bag, the bubble is whole
	await _shot(name)


func _shot(name: String) -> void:
	var said: PackedStringArray = []
	for v: VillagerView in _main.folk.views:
		if v.id == &"smith" and v.bubble != null and v.bubble.visible:
			said = v.bubble.lines
	var held: ItemStack = _main.player.inventory.selected_stack()
	var card: InfoCard.Content = _main.hud.card_now()
	print("FILM smith_%s_%s: said=%s | F=%s | notes=%s | refused=%s | held=%s keeps=%d | card=%s | posts=%d" % [_village, name, " ".join(said), _main.hud.prompt,
		" / ".join(_main.hud._note_texts), _main.hud.refused_now(), held.id if held != null else &"", held.tempered if held != null else 0,
		card.blocks if card != null else [], _main.player.inventory.count_of(&"lantern")])
	for t: String in _main.hud._note_texts:
		print("FILM   note %d px" % UiText.width(t))
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/smith_%s_%s.png" % [_out, _village, name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
