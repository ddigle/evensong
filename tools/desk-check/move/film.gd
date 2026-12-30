extends SceneTree
## Films an element moved off an iron sword onto a silver one: the anvil's note that the circle can do it, the circle as it opens (what it costs is on
## the card before the press), the row under it that takes crystals, and after the press. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/move_<anvil | opens | crystals | after>.png
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	await _wait(60)
	var inv: Inventory = _main.player.inventory
	if not _set_out():
		print("FILM no ground for an anvil and a circle here")
		quit()
		return
	await _wait(60)  # the picture is dark at first where he is put
	inv.clear()
	inv.add(&"sword_t1", 1)
	inv.stack_at(0).id = &"sword_t1_fire"
	inv.note_seen(&"sword_t1_fire")
	inv.add(&"crystal_fire", 2)
	inv.add(&"ingot_silver", 10)
	inv.add(&"planks", 4)
	_main.hud._note_until.fill(1)
	await _wait(20)
	await _press(Crafting.ANVIL, &"sword_t2", "")
	await _wait(20)
	await _shot("anvil")
	_main.close_crafting()
	_main.hud._note_until.fill(1)
	await _wait(20)
	await _press(Crafting.CIRCLE, &"sword_t2_fire_from_sword_t1", "opens")
	_main.hud._note_until.fill(1)
	await _wait(20)
	await _shot("after")
	quit()


## The anvil and the circle on the first ground round the player that takes both, and the player under them.
func _set_out() -> bool:
	var by: Vector2i = Aim.feet_cell(_main.player.sim_position)
	for r: int in range(2, 12):
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = by + Vector2i(x, y)
				var stand: Vector2 = Arena.spawn_feet(c + Vector2i(1, 1))
				if maxi(absi(x), absi(y)) != r or _down(&"anvil", c).is_empty() or _down(&"magic_circle", c + Vector2i(3, 0)).is_empty() \
						or not Movement.can_stand(_main.world.data, stand):
					continue
				for e: EditLog.WorldEdit in _down(&"anvil", c) + _down(&"magic_circle", c + Vector2i(3, 0)):
					_main.world.apply_edit(e)
				_main.player.teleport(stand)
				return true
	return false


func _down(id: StringName, c: Vector2i) -> Array[EditLog.WorldEdit]:
	var hand: Inventory = Inventory.new()
	hand.add(id, 1)
	return WorldItems.place(_main.world.data, Arena.spawn_feet(c + Vector2i(0, 1)), hand, 0, c).edits


## Opens the station of `kind` and presses row `id`; `name`: a picture as it opened, and one with the frame a row on.
func _press(kind: StringName, id: StringName, name: String) -> void:
	var at: Crafting.StationAt = Crafting.station_of_kind_near(_main.world.data, _main.player.sim_position, kind)
	if at == null:
		print("FILM no %s in reach" % kind)
		return
	_main.open_crafting(at)
	await _wait(20)
	var panel: CraftingPanel = _main.hud.crafting
	if not name.is_empty():
		await _shot(name)
		panel.move_selection(1)
		await _wait(5)
		await _shot("crystals")
	_main.craft_row(panel.recipes.find(Crafting.recipe(id)))


func _shot(name: String) -> void:
	var card: InfoCard.Content = _main.hud.card_now()
	var row: Crafting.Recipe = _main.hud.crafting.selected_recipe()
	print("FILM move_%s: row=%s | notes=%s | card=%s | bag=%s" % [name, row.id if row != null else &"", " / ".join(_main.hud._note_texts), card.blocks if card != null else [],
		_main.player.inventory.slots.filter(func(s: ItemStack) -> bool: return s != null).map(func(s: ItemStack) -> StringName: return s.id)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/move_%s.png" % [_out, name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
