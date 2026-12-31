extends SceneTree
## Films a guest who fells three elite hounds in a session and cuts their talent into his bow at the anvil, on the host's screen and on his own. For list.txt, two
## lines that start together:
##   script|count.gd|--host=24693 --net-start=1 --map=new --time=9000 --weather=clear --class=paladin --test-no-spawns --test-no-creatures --bot=wait:99999
##   script|count2.gd|--join=127.0.0.1:24693 --class=archer --bot=wait:99999
## Pictures: OUT/client_count_<elite | open | rows | cut>.png and OUT/host_count_elite.png.
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	if _who == "host":
		await _host()
	else:
		await _client()
	quit()


func _host() -> void:
	var h: SessionHost = _main.net.host
	var a: Arena = h.arenas[Config.MAP_SURFACE]
	var guest: NetMember = null
	for slot: int in _main.net.slots():
		if _main.net.members[slot].player != _main.player:
			guest = _main.net.members[slot]
	var g: Player = guest.player
	var inv: Inventory = g.inventory
	var at: int = inv.selected
	inv.slots[at] = ItemStack.new(&"bow_t2", 1, 0)
	inv.note_seen(&"bow_t2")
	for id: StringName in Element.CRYSTALS + ([&"ingot_silver"] as Array[StringName]):
		inv.add(id, 4)
		inv.note_seen(id)
	guest.inventory_dirty = true
	var cell: Vector2i = _free(a.data, Aim.feet_cell(g.sim_position), Config.ANVIL_FOOTPRINT)
	h.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_ANVIL), Config.MAP_SURFACE, true)
	_main.player.teleport(g.sim_position + Vector2(-24, 8))
	await _wait(60)
	for i: int in Config.TALENT_ELITES:
		var foe: HereticSim = a.spawn_heretic(g.sim_position + Vector2(44, 10), HereticSim.HOUND, true)
		a.stun_heretic(foe, 100000)
		await _wait(40)
		if i == 0:
			await _shot("elite", 0)
		a.hit_heretic(foe, 9999, g.get_instance_id())
		await _wait(150)
	print("TALENTS host: %s felled by his guest, his own %s" % [g.talents.felled, _main.talents.felled])
	for i: int in 1500:
		await physics_frame
		if inv.slots[at] != null and inv.slots[at].rune != Talents.NONE:
			break
	print("TALENTS host: his guest's bow has %d, silver left %d" % [inv.slots[at].rune, inv.count_of(&"ingot_silver")])
	await _wait(400)


func _client() -> void:
	while _main.arena_here() == null or _main.arena_here().heretics.is_empty():
		await physics_frame
	await _shot("elite", 30)
	while not _main.talents.open(Talents.LEADER):
		await physics_frame
	print("TALENTS client: open, %s" % _main.talents.felled)
	await _shot("open", 20)
	await _wait(60)
	var anvil: Crafting.StationAt = Crafting.station_of_kind_near(_main.player.data, _main.player.sim_position, Crafting.ANVIL)
	if anvil == null:
		print("TALENTS client: no anvil near")
		return
	_main.open_crafting(anvil)
	var panel: CraftingPanel = _main.hud.crafting
	panel.set_process_input(false)  # the desktop's mouse frames no row in the picture
	var row: int = panel.recipes.find(Crafting.recipe(&"talent_%d_bow_t2" % Talents.LEADER))
	print("TALENTS client: its row is %d of %d, in view %s" % [row, panel.recipes.size(), panel.in_view(row)])
	if row < 0:
		return
	panel.selected = row
	panel._keep_in_view()
	panel.queue_redraw()
	await _shot("rows", 20)
	_main.craft_row(row)
	for i: int in 300:
		await physics_frame
		if _bow() == Talents.LEADER:
			break
	print("TALENTS client: his bow has %d" % _bow())
	await _shot("cut", 20)
	await _wait(60)


func _bow() -> int:
	var s: ItemStack = _main.player.inventory.slots[_main.player.inventory.selected]
	return s.rune if s != null else -1


func _shot(name: String, after: int) -> void:
	await _wait(after)
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_count_%s.png" % [_out, _who, name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame


## The nearest place for `size` over `me` that nothing stands on.
static func _free(d: WorldData, me: Vector2i, size: Vector2i) -> Vector2i:
	for far: int in range(1, 4):
		for x: int in range(-far, far + 1):
			var r: Rect2i = Rect2i(me + Vector2i(x, -far - size.y + 1), size)
			var clear: bool = true
			for i: int in size.x * size.y:
				var c: Vector2i = r.position + Vector2i(i % size.x, i / size.x)
				clear = clear and c != me and Movement.can_stand(d, Vector2(c * Config.TILE) + Vector2(8, 8))
			if clear:
				return r.position
	print("TALENTS no room for an anvil at %s" % me)
	return me + Vector2i(0, -2)
