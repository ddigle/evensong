extends SceneTree
## Films the vow of the day (docs/design/gear-late.md, "오늘의 차림"): its row at the relic bench and the card, what is said as he takes it and as he comes
## down with silver still in the bag, the line at the ambush room, in the fight, broken, and kept; then the line at the roaming pack. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-gear=vow --test-altar-tier=2 --test-no-creatures --weather=clear
## Pictures: OUT/day_<row | taken | down | room | fight | broken | kept | pack>.png
const AMBUSH: StringName = &"ambush_in_iron"
const PACK: StringName = &"pack_in_iron"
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
	var a: Arena = _main.arenas[Config.MAP_DUNGEON2]
	var p: Player = _main.player
	var inv: Inventory = p.inventory
	var home: Vector2 = p.sim_position
	inv.clear()
	inv.slots[0] = ItemStack.new(&"sword_t1", 1, 0)
	inv.slots[1] = ItemStack.new(&"sword_t2", 1, 0)
	inv.put_on(Gear.PART_TOP, ItemStack.new(&"armor_t1", 1, 0))
	inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t1", 1, 0))
	_main.vow.days = 4
	if not await _take(AMBUSH, true):
		return
	_main.travel(Config.MAP_DUNGEON2)
	await _shot("down", 60)
	var room: Rect2i = a.ambush.places[0].floor
	for how: String in ["broken", "kept"]:
		p.teleport(Arena.spawn_feet(room.position + Vector2i(1, 1)))
		p.test_aim = Vector2(0, -36)  # the mouse of a desktop turns the sector
		_main.camera.follow()
		if how == "broken":
			await _shot("room", 60)
		inv.slots[1] = null
		a.elite_rest = 0
		a.ambush.places[0].rest = 0
		p.teleport(Arena.spawn_feet(room.get_center()))
		_main.camera.follow()
		await _wait(Config.AMBUSH_WARN_TICKS + 120)
		if how == "broken":
			await _shot("fight", 1)
			inv.slots[1] = ItemStack.new(&"sword_t2", 1, 0)
			await _shot("broken", 10)
		for i: int in 2000:
			a.ambush.next_in = mini(a.ambush.next_in, 1)
			p.vitals.hp = Config.PLAYER_HP_MAX
			for h: HereticSim in a.heretics.duplicate():
				a.hit_heretic(h, 9999)
			await physics_frame
			if not a.ambush.on:
				break
		if how == "kept":
			await _shot("kept", 20)
			break
		_main.travel(Config.MAP_SURFACE)
		p.teleport(home)
		a.ambush.places[0].rest = 0
		if not await _take(AMBUSH, false):
			return
		_main.travel(Config.MAP_DUNGEON2)
	_main.travel(Config.MAP_SURFACE)
	p.teleport(home)
	_main.world_progress().day += Config.DAY_EVERY
	inv.slots[1] = ItemStack.new(&"sword_t2", 1, 0)
	if a.roamers.stops.size() > 1 and await _take(PACK, false):
		_main.travel(Config.MAP_DUNGEON2)
		var stop: Vector2i = a.roamers.stops[0].get_center()
		a.roamers.lead = a.spawn_heretic(Arena.spawn_feet(stop), HereticSim.HOUND, true)
		a.roamers.others = [a.spawn_heretic(Arena.spawn_feet(stop + Vector2i(2, 0)), HereticSim.HOUND, false),
			a.spawn_heretic(Arena.spawn_feet(stop + Vector2i(-2, 0)), HereticSim.HOUND, false)] as Array[HereticSim]
		a.roamers.packs += 1
		inv.slots[1] = null  # they see him at once: with silver on him it would be over
		p.teleport(Arena.spawn_feet(stop + Vector2i(0, 4)))
		_main.camera.follow()
		await _shot("pack", 30)
	quit()


## Turns the days till the bench offers `id`, and takes it.
func _take(id: StringName, shown: bool) -> bool:
	for i: int in Config.DAY_VOWS.size():
		_main.open_crafting(_bench)
		var panel: CraftingPanel = _main.hud.crafting
		var at: int = panel.recipes.find(Crafting.recipe(id))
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
	print("DAY: %s has no day here" % id)
	quit()
	return false


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int) -> void:
	await _wait(after)
	print("DAY %s: taken '%s', line '%s', days %d, names %s, map %d, notes %s" % [what, _main.vow.taken, _main.hud.tomb_line, _main.vow.days, _main.vow.names, _main.current_map, _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/day_%s.png" % [_out, what])
