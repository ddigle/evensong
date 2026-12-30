extends SceneTree
## Films gear going on as it is made (Main._watch_up, docs/design/gear.md 발굴 "만든 것을 바로 쥔다"): it flies to its slot, lands, and is on him or where his old
## weapon was; made once more it stays in the bag. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/up_<sword | armor | hat>_<1 | 2 | 3>.png (on its way, landed, up), up_again.png (the second sword), up_stands.png (the window shut)
const FLYING: int = 10
const LANDED: int = 24
const UP: int = 40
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
	await _wait(200)  # the picture comes up out of the dark at the start
	var inv: Inventory = _main.player.inventory
	inv.clear()
	inv.slots[1] = ItemStack.new(&"sword", 1, 0)
	inv.slots[0] = ItemStack.new(&"pickaxe", 1, 0)
	inv.select(0)
	for id: StringName in [&"sword_t1", &"sword_t1", &"armor_t2", &"hat_t1"] as Array[StringName]:
		for i: Crafting.Ingredient in Crafting.recipe(id).inputs:
			inv.add(i.item, i.count)
	var stands: Vector2i = Aim.feet_cell(_main.player.sim_position) + Vector2i(1, -1)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, stands, WorldData.PLACEABLE_ANVIL))
	_main.open_crafting(Crafting.station_near(_main.world.data, _main.player.sim_position))
	await _wait(10)
	for one: Array in [["sword", &"sword_t1"], ["again", &"sword_t1"], ["armor", &"armor_t2"], ["hat", &"hat_t1"]]:
		var what: String = one[0]
		var id: StringName = one[1]
		_main.craft_row(_main.hud.crafting.recipes.find(Crafting.recipe(id)))
		var from: int = _main._ticks_run
		for shot: Array in [[FLYING, "1"], [LANDED, "2"], [UP, "3"]]:
			var at: int = shot[0]
			while _main._ticks_run < from + at:
				await physics_frame
			print("EVENSONG_FILM %s %d: %s; top=%s hat=%s; %s" % [what, _main._ticks_run - from, inv.describe(), _on(Gear.PART_TOP), _on(Gear.PART_HAT), _main.hud._note_texts])
			if what != "again":
				await _shot("%s_%s" % [what, shot[1]])
			elif at == UP:
				await _shot(what)
		await _wait(Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
	_main.close_crafting()
	await _wait(20)
	await _shot("stands")
	quit()


func _on(part: int) -> String:
	var s: ItemStack = _main.player.inventory.piece(part)
	return "-" if s == null else String(s.id)


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(what: String) -> void:
	await process_frame
	await process_frame
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join("up_%s.png" % what))
	print("EVENSONG_FILM shot %s" % what)
