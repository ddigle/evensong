extends SceneTree
## Films the bare one of the day's vows (docs/design/gear-late.md, "오늘의 차림"): its row at the relic bench and the card, what is said as he takes it, the ambush
## room with his armour still on (its marks in the bag), sprung so, then bare: the fight with the bag open, broken by the hat, and kept. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-gear=vow --test-altar-tier=2 --test-no-creatures --weather=clear
## Pictures: OUT/bare_<row | taken | room | dressed | fight | broken | kept>.png
const AMBUSH: StringName = &"ambush_bare"
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _bench: Crafting.StationAt


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind or not (current_scene as Main).crafting_open():
		await process_frame
	_main = current_scene
	_bench = _main.hud.crafting.station
	_main.close_crafting()
	_main.ensure_combat(Config.MAP_DUNGEON2)
	var p: Player = _main.player
	var inv: Inventory = p.inventory
	var home: Vector2 = p.sim_position
	inv.clear()
	inv.slots[0] = ItemStack.new(&"sword_t2", 1, 0)
	inv.slots[1] = ItemStack.new(&"potion_healing", 5, 1)
	inv.slots[2] = ItemStack.new(&"torch", 6, 0)
	inv.slots[10] = ItemStack.new(&"armor_rare", 1, 0)
	_dress(true)
	_main.vow.days = 3
	if not await _take(true):
		return
	await _spring("room", "dressed")
	_dress(false)
	await _win("")
	await _spring("", "fight")
	Gear.equip(inv, inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"hat_t2"), true)
	await _shot("broken", 10)
	await _win("")
	_main.travel(Config.MAP_SURFACE)
	p.teleport(home)
	_dress(false)
	if not await _take(false):
		return
	await _spring("", "")
	await _win("kept")
	quit()


## His silver on him (`on`), or in his bag.
func _dress(on: bool) -> void:
	var inv: Inventory = _main.player.inventory
	for part: int in [Gear.PART_TOP, Gear.PART_HAT] as Array[int]:
		if on:
			inv.put_on(part, ItemStack.new(&"armor_t2" if part == Gear.PART_TOP else &"hat_t2", 1, 0))
		elif inv.piece(part) != null:
			Gear.unequip(inv, part)


## To the first ambush room's edge (a picture `edge` there, the bag open), and into the middle of it (`sprung`: another, once some of them are there).
func _spring(edge: String, sprung: String) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[Config.MAP_DUNGEON2]
	var room: Rect2i = a.ambush.places[0].floor
	if _main.current_map != Config.MAP_DUNGEON2:
		_main.travel(Config.MAP_DUNGEON2)
	a.elite_rest = 0
	a.ambush.places[0].rest = 0
	p.test_aim = Vector2(0, -36)  # the mouse of a desktop turns the sector
	if not edge.is_empty():
		p.teleport(Arena.spawn_feet(room.position + Vector2i(1, 1)))
		_main.camera.follow()
		_main.hud.set_open(true)
		await _shot(edge, 60)
		_main.hud.set_open(false)
	p.teleport(Arena.spawn_feet(room.get_center()))
	_main.camera.follow()
	await _wait(30)
	if sprung == "dressed":
		await _shot(sprung, 1)
		return
	await _wait(Config.AMBUSH_WARN_TICKS + 90)
	if not sprung.is_empty():
		_main.hud.set_open(true)
		await _shot(sprung, 10)
		_main.hud.set_open(false)


func _win(shown: String) -> void:
	var a: Arena = _main.arenas[Config.MAP_DUNGEON2]
	for i: int in 2000:
		a.ambush.next_in = mini(a.ambush.next_in, 1)
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		for h: HereticSim in a.heretics.duplicate():
			a.hit_heretic(h, 9999)
		await physics_frame
		if not a.ambush.on:
			break
	if not shown.is_empty():
		await _shot(shown, 20)


## Turns the days till the bench offers it, and takes it.
func _take(shown: bool) -> bool:
	for i: int in Config.DAY_VOWS.size():
		_main.open_crafting(_bench)
		var panel: CraftingPanel = _main.hud.crafting
		var at: int = panel.recipes.find(Crafting.recipe(AMBUSH))
		if at >= 0:
			panel.selected = at
			panel._keep_in_view()
			panel.queue_redraw()
			if shown:
				await _shot("row", 20)
			_main.craft_row(at)
			_main.close_crafting()
			if shown:
				await _shot("taken", 20)
			return true
		_main.close_crafting()
		_main.world_progress().day += Config.DAY_EVERY
	print("BARE: no day for it here")
	quit()
	return false


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int) -> void:
	await _wait(after)
	print("BARE %s: taken '%s' begun %s, line '%s', days %d, map %d, notes %s" % [what, _main.vow.taken, _main.vow.begun, _main.hud.tomb_line, _main.vow.days, _main.current_map, _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/bare_%s.png" % [_out, what])
