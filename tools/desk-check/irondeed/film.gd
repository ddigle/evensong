extends SceneTree
## Films the names of the iron weapon (docs/design/gear-late.md, "철 무기의 이름"): what is said as the sword is made, its card with the next deed, the ambush
## beaten with it, the gear window's row with the name, the line on earth at the leader's door, and the silver sword that goes by the same name. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-no-creatures --weather=clear
## Pictures: OUT/iron_<made | card | named | row | door | silver>.png
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(60)
	var bag: Inventory = _main.player.inventory
	bag.clear()
	bag.add(&"ingot_iron", 2)
	bag.add(&"planks", 1)
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	_main.open_crafting(at)
	_quiet()
	_main.craft_row(_main.hud.crafting.recipes.find(Crafting.recipe(&"sword_t1")))
	_main.close_crafting()
	await _shot("made", 60, _notes)
	bag.selected = bag.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"sword_t1")
	_main.hud.set_open(true)
	await _shot("card", 40, _card)
	_main.hud.set_open(false)

	_main.ensure_combat(Config.MAP_DUNGEON)
	var a: Arena = _main.arenas[Config.MAP_DUNGEON]
	_main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=ambush"])))
	var there: Dictionary[int, int] = {}  # each falls a second and a half after it came
	for t: int in 30 * 60:
		await physics_frame
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		if a.ambush.beaten > 0:
			break
		for h: HereticSim in a.heretics:
			if h.alive() and a.ambush.came.has(h):
				there[h.id] = there.get(h.id, 0) + 1
				if there[h.id] > 90:
					a.hit_heretic(h, 999, _main.player.get_instance_id())
	await _wait(4)
	_quiet()  # his name waits till what came with the deed has been read
	await _shot("named", 60, _notes)
	_quiet()
	_main.hud.set_open(true)
	await _wait(20)
	_main.hud.hover_point = Rect2(_main.hud.worn.named()).get_center()
	await _shot("row", 10, _card)
	_main.hud.hover_point = Vector2(-1, -1)
	_main.hud.set_open(false)

	var f: BossFight = a.boss
	var door: Rect2 = f.room.floor_px()
	var near: Vector2 = Vector2.ZERO
	for y: int in range(floori(door.position.y / Config.TILE) - 4, ceili(door.end.y / Config.TILE) + 4):
		for x: int in range(floori(door.position.x / Config.TILE) - 4, ceili(door.end.x / Config.TILE) + 4):
			var feet: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if near == Vector2.ZERO and not door.has_point(feet) and Movement.can_stand(a.data, feet):
				near = feet
	_quiet()
	_main.player.teleport(near)
	_main.camera.follow()
	await _shot("door", 60, _notes)

	bag.slots[bag.selected] = ItemStack.new(&"sword_t2", 1, 0)
	_quiet()
	_main.hud.set_open(true)
	await _wait(20)
	_main.hud.hover_point = Rect2(_main.hud.worn.named()).get_center()
	await _shot("silver", 10, _card)
	quit()


func _notes() -> String:
	return str(_main.hud._note_texts)


func _card() -> String:
	var c: InfoCard.Content = _main.hud.card_now()
	return "%s | %s" % [_main.hud.worn.called(_main.hud.worn._weapon), c.blocks.map(func(block: Array) -> String: return str(block[0][0]))] if c != null else "no card"


func _quiet() -> void:
	_main.hud._note_texts.clear()
	_main.hud._note_until.clear()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int, said: Callable) -> void:
	await _wait(after)
	print("IRON %s: %s" % [what, said.call()])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/iron_%s.png" % [_out, what])
