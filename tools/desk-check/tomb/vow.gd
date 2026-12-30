extends SceneTree
## Films the vow on the tomb's root (docs/design/gear-late.md, "결정이 갈 곳"): its row at the relic bench and what the card says, the words as it is taken on
## the surface, its line in the tomb's room before the tomb is opened, in the fight, broken by one blow too many, and kept. For vow.txt:
##   script|vow.gd|--class=paladin --test-gear=vow --test-no-creatures --weather=clear --test-no-spawns
## Pictures: OUT/vow_<row | taken | room | fight | broken | kept>.png
const VOW: StringName = &"unburied"
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind or not (current_scene as Main).crafting_open():
		await process_frame
	_main = current_scene
	var bench: Crafting.StationAt = _main.hud.crafting.station
	_main.close_crafting()
	_main.ensure_combat(Config.MAP_DUNGEON2)
	var t: Tomb = _main.arenas[Config.MAP_DUNGEON2].tomb
	if t == null:
		print("VOW: this world's second dungeon has no tomb")
		quit()
		return
	var p: Player = _main.player
	p.inventory.slots[p.inventory.selected] = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
	var at: Vector2 = p.sim_position
	for how: String in ["broken", "kept"]:
		_main.worlds[Config.MAP_DUNGEON2].apply_edits(Tomb.edits(t.rect, WorldData.PLACEABLE_TOMB_EMPTY))
		if _main.current_map != Config.MAP_SURFACE:
			_main.travel(Config.MAP_SURFACE)
			p.teleport(at)
		p.inventory.add(&"crystal_fire", 2)
		p.inventory.add(&"crystal_earth", 4)
		_main.open_crafting(bench)
		_main.hud.crafting.selected = maxi(_main.hud.crafting.recipes.find(Crafting.recipe(VOW)), 0)
		_main.hud.crafting.queue_redraw()
		if how == "broken":
			await _shot("row", 20)
		_main.craft_row(_main.hud.crafting.selected)
		_main.close_crafting()
		if how == "broken":
			await _shot("taken", 20)
		_main.travel(Config.MAP_DUNGEON2)
		p.teleport(Arena.spawn_feet(Vector2i(t.rect.position.x + 1, t.rect.end.y)))
		p.test_aim = Vector2(0, -36)  # the mouse of a desktop turns the sector
		_main.camera.follow()
		if how == "broken":
			await _shot("room", 60)
		_main.pick_up()
		await _wait(Tomb.SURE_FROM_TICKS + 2)
		_main.pick_up()
		if how == "broken":
			await _shot("fight", Config.TOMB_RISE_TICKS + 10)
			p.blows_taken += Vow.number(VOW, "blows", p.class_id()) + 1  # one more than it allows, whatever the hounds did
			await _shot("broken", 10)
			t.root = _main.arenas[Config.MAP_DUNGEON2].spawn_heretic(Arena.spawn_feet(t.floor.position), HereticSim.ROOT, true)
		else:
			await _wait(4)
			t.root = _main.arenas[Config.MAP_DUNGEON2].spawn_heretic(Arena.spawn_feet(t.floor.position), HereticSim.ROOT, true)
		_main.arenas[Config.MAP_DUNGEON2].hit_heretic(t.root, 9999)
		await _wait(4)
		if how == "kept":
			await _shot("kept", 20)
		for h: HereticSim in _main.arenas[Config.MAP_DUNGEON2].heretics:
			_main.arenas[Config.MAP_DUNGEON2].hit_heretic(h, 9999)
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int) -> void:
	await _wait(after)
	print("VOW %s: taken '%s', line '%s', names %s, map %d, notes %s" % [what, _main.vow.taken, _main.hud.tomb_line, _main.vow.names, _main.current_map, _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/vow_%s.png" % [_out, what])
