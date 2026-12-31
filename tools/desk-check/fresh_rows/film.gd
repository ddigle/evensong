extends SceneTree
## The rows that what he got unlocked (FreshRows). One who knows iron and copper comes to the anvil with his first silver ore: the prompt beside it (prompt),
## the window on the ore's bar (ore), and the bar clicked three times in one place without the mouse moving: right after the first (bar_glow), when the light
## has gone (bar), after the third (bars: three silver bars, and nothing else made). Opened again: the rest of the new ones in view (again); and once more: none
## is marked (known). The same with a first iron bar at an anvil that is new to him (iron). For list.txt: a paladin and an herbalist.
## Pictures: OUT/<class>_<what>.png; it prints the rows in view, the new ones with a *, the line under them and what the bag has.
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
	await _wait(30 if _blind else 260)
	var bag: Inventory = _main.player.inventory
	if not _set_out():
		print("FRESH no ground for an anvil here")
		quit()
		return
	await _wait(30 if _blind else 120)
	bag.add(&"planks", 8)
	bag.add(&"ore_iron", 3)
	await _wait(8)
	await _open()
	await _click(&"ingot_iron", 1)
	await _shot("iron")
	bag.add(&"ingot_copper", 4)
	await _wait(80)
	_main.close_crafting()
	await _wait(4)
	await _open()
	_main.close_crafting()  # he has looked at them
	bag.add(&"ore_silver", 3)
	await _wait(8)
	await _shot("prompt")
	await _open()
	await _shot("ore")
	var at: Vector2 = await _click(&"ingot_silver", 1)
	await _shot("bar_glow")
	await _wait(80)
	await _shot("bar")
	for i: int in 2:
		_main.hud.crafting.click_at(at)
		await _wait(40)
	await _shot("bars")
	_main.close_crafting()
	await _wait(4)
	await _open()
	await _shot("again")
	_main.close_crafting()
	await _wait(4)
	await _open()
	await _shot("known")
	quit()


## An anvil and he before it, away from the altar, whose F would be told in place of the anvil's.
func _set_out() -> bool:
	var by: Vector2i = Aim.feet_cell(_main.player.sim_position)
	var hand: Inventory = Inventory.new()
	hand.add(&"anvil", 1)
	for r: int in range(7, 30):
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = by + Vector2i(x, y)
				var stand: Vector2 = Arena.spawn_feet(c + Vector2i(0, 1))
				if maxi(absi(x), absi(y)) != r or not Movement.can_stand(_main.world.data, stand):
					continue
				var puts: Array[EditLog.WorldEdit] = WorldItems.place(_main.world.data, stand, hand, 0, c).edits
				if puts.is_empty():
					continue
				for e: EditLog.WorldEdit in puts:
					_main.world.apply_edit(e)
				_main.player.teleport(stand)
				return true
	return false


func _click(id: StringName, ticks: int) -> Vector2:
	var panel: CraftingPanel = _main.hud.crafting
	var at: Vector2 = Vector2(panel.row_rect(panel.recipes.find(Crafting.recipe(id))).get_center())
	panel.selected = panel.row_at(at)
	panel.click_at(at)
	await _wait(ticks + 6)
	return at


func _open() -> void:
	_main.open_crafting(Crafting.station_of_kind_near(_main.current_world().data, _main.player.sim_position, Crafting.ANVIL))
	await _wait(4)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(what: String) -> void:
	var panel: CraftingPanel = _main.hud.crafting
	var ids: PackedStringArray = []
	if panel.is_open():
		for i: int in panel.recipes.size():
			if panel.in_view(i):
				ids.append(("*" if _main.fresh_rows.has(panel.recipes[i]) else "") + (">" if i == panel.selected else "") + panel.recipes[i].id)
	print("FRESH %s_%s: %s | %s | prompt %s | bag %s" % [_main.player.class_id(), what, " ".join(ids), panel.more_words() if panel.is_open() else PackedStringArray(),
		_main.hud.prompt, _main.player.inventory.describe()])
	if _blind:
		return
	for i: int in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _main.player.class_id(), what])
