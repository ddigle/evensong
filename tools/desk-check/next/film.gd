extends SceneTree
## Films the row under the next step's line: the price and the money for it (with a recipe pinned under both rows), the longest it gets when short, the iron sold
## out with the merchant's weapon meanwhile, that gone too, and the leader's line with the dungeon's side and the potions. For list.txt:
##   script|film.gd|--bot=wait:1 --map=new --seed=8 --time=2000 --test-no-spawns --test-no-creatures
##   script|film.gd|--bot=wait:1 --map=new --seed=8 --time=2000 --test-no-spawns --test-no-creatures --class=herbalist
## Pictures: OUT/next_<buy | pinned | short | weapon | out | leader | both | herbs | herbs_had | leader_out>.png
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).bot == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(90)
	var inv: Inventory = _main.player.inventory
	var shop: Shop = _main.world_shop()
	inv.seen[Crafting.WORKBENCH] = true
	var at: Vector2i = Merchant.tile_of(_main.world.data)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at + Vector2i(3, 2), WorldData.PLACEABLE_WORKBENCH))
	_main.player.teleport(Arena.spawn_feet(at + Vector2i(0, 1)))
	_main.camera.follow()
	inv.add(ItemDB.MONEY, 11)
	await _wait(Main.STATIONS_LOOK_TICKS + 30)
	await _shot("buy")
	_main.hud.pin_saved(Crafting.recipe(Crafting.ANVIL))
	await _shot("pinned")
	_main.hud.pin_saved(null)
	inv.add(&"stone_a", 10)
	inv.add(&"planks", 2)
	shop.stock[&"ore_iron"] = 0
	inv.add(ItemDB.MONEY, 9)
	inv.add(&"log", 6)
	await _shot("short")
	inv.add(ItemDB.MONEY, 10)
	await _shot("weapon")
	shop.stock[Main.weapon_wanted(inv, _main.player.class_id())] = 0
	await _shot("out")
	inv.seen[Main.weapon_wanted(inv, _main.player.class_id())] = true
	await _shot("leader")
	if _main.player.class_id() == "herbalist":  # the potions and the herbs by turns; with the potions had, the herbs his mist takes
		_main._ticks_run = Main.HINT_TURN_TICKS
		await _shot("both")
		inv.add(&"potion_healing", Main.LEADER_POTIONS)
		inv.add(&"wild_healing", 2)
		await _shot("herbs")
		inv.add(&"wild_healing", 1)
		await _shot("herbs_had")
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == &"potion_healing":
			inv.slots[i] = null
	shop.stock[&"potion_healing"] = 0
	await _shot("leader_out")
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	_main.hud._note_until.fill(1)
	await _wait(20)
	print("FILM next_%s: %s // %s | pin=%s" % [what, " ".join(_main.hud.next_step), _main.hud.next_hint, " ".join(_main.hud.pin_line())])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/next_%s.png" % [_out, what])
