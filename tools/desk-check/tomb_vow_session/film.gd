extends SceneTree
## Films the vow on the tomb's root in a session (docs/design/gear-late.md, "무덤의 다짐"), on the host's screen and on a client's at the same time: both take it at
## the relic bench, the host opens the tomb with both in its room. The first time he does it all alone: his is kept and the client, who stood by, hears how far
## he was from his part. Then crystals shut it, the client takes it again and does half: kept. For list.txt, two lines that start together:
##   script|film.gd|--host=24675 --net-start=1 --class=paladin --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24675 --class=archer --weather=clear --bot=wait:99999
## Pictures: OUT/<host | client>_tomb_<row | taken | room | fight | over1 | fight2 | over2>.png
const VOW: StringName = &"unburied"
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
	if _who == "host":
		_main.world_progress().altar_tier = Config.ENTRANCE2_TIER
		_main.world_progress().defeat_boss()
	while _main.net.slots().size() < 2 or _main.world_progress().altar_tier < Config.ENTRANCE2_TIER:
		await physics_frame
	await _wait(120)
	if _who == "host":
		_build()
	await _wait(120)
	await _takes(true)
	if _who == "host":
		await _host()
	else:
		await _client()
	quit()


## A relic bench within everyone's reach on `map`, or one for each; the grass there goes.
func _build(map: int = Config.MAP_SURFACE) -> void:
	var d: WorldData = _main.worlds[map].data
	var size: Vector2i = WorldItems.FOOTPRINT_OF[WorldData.PLACEABLE_RELIC]
	for slot: int in _main.net.slots():
		var feet: Vector2i = Aim.feet_cell(_main.net.members[slot].player.sim_position)
		if Crafting.station_of_kind_near(d, _main.net.members[slot].player.sim_position, Crafting.RELIC) != null:
			continue
		for i: int in 35:
			var at: Rect2i = Rect2i(feet + Vector2i(i % 7 - 4, i / 7 - 2), size)
			var tiles: Array[Vector2i] = []
			for x: int in size.x:
				tiles.append(at.position + Vector2i(x, 0))
			if _main.net.slots().any(func(o: int) -> bool: return at.has_point(Aim.feet_cell(_main.net.members[o].player.sim_position))) \
					or not tiles.all(func(c: Vector2i) -> bool: return not Movement.is_blocked(d, c)):
				continue
			for c: Vector2i in tiles:
				_main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_RELIC), map, true)
			break


func _takes(shown: bool) -> void:
	var bench: Crafting.StationAt = Crafting.station_of_kind_near(_main.player.data, _main.player.sim_position, Crafting.RELIC)
	if bench == null:
		print("TOMB %s: no bench near" % _who)
		return
	_main.open_crafting(bench)
	_main.hud.crafting.selected = maxi(_main.hud.crafting.recipes.find(Crafting.recipe(VOW)), 0)
	_main.hud.crafting.queue_redraw()
	if shown:
		await _shot("row", 20)
	_main.craft_row(_main.hud.crafting.selected)
	_main.close_crafting()
	if shown:
		await _shot("taken", 20)


func _host() -> void:
	var h: SessionHost = _main.net.host
	var a: Arena = h.arenas[Config.MAP_DUNGEON2]
	var t: Tomb = a.tomb
	await _wait(120)
	for slot: int in _main.net.slots():
		h.move_to_map(_main.net.members[slot], Config.MAP_DUNGEON2)
	await _wait(60)
	var ids: Array[int] = []
	for slot: int in _main.net.slots():
		var p: Player = _main.net.members[slot].player
		p.teleport(Arena.spawn_feet(Vector2i(t.rect.position.x + 1 + ids.size(), t.rect.end.y)))
		ids.append(p.get_instance_id())
	_main.player.test_aim = Vector2(0, -36)
	_main.camera.follow()
	_build(Config.MAP_DUNGEON2)  # for the second time
	await _wait(60)
	await _shot("room", 60)
	for time: int in [1, 2]:
		await _press_twice()
		await _shot("fight" if time == 1 else "fight2", 30)
		t.root = a.spawn_heretic(Arena.spawn_feet(t.floor.position), HereticSim.ROOT, true)
		if time == 2:
			a.hit_heretic(t.root, t.root.hp / 2, ids[1])
		a.hit_heretic(t.root, 9999, ids[0])
		await _shot("over%d" % time, 40)
		if time == 1:
			for id: StringName in Element.CRYSTALS:
				_main.player.inventory.add(id, 2)
			await _wait(120)
			for e: EditLog.WorldEdit in t.renew(a, _main.player):
				h.apply_world_edit(e, Config.MAP_DUNGEON2, true)
			await _wait(180)  # the client takes his anew
	await _wait(120)


func _press_twice() -> void:
	var a: Arena = _main.net.host.arenas[Config.MAP_DUNGEON2]
	for i: int in 2:
		for e: EditLog.WorldEdit in a.tomb.press(a, _main.player):
			_main.net.host.apply_world_edit(e, Config.MAP_DUNGEON2, true)
		await _wait(Tomb.SURE_FROM_TICKS + 4 if i == 0 else 4)


func _client() -> void:
	while _main._tomb_was != WorldData.PLACEABLE_TOMB_SEALED:
		await physics_frame
	await _shot("room", 100)
	for time: int in [1, 2]:
		await _till(WorldData.PLACEABLE_TOMB_OPEN)
		await _shot("fight" if time == 1 else "fight2", 16)
		await _till(WorldData.PLACEABLE_TOMB_EMPTY)
		await _shot("over%d" % time, 30)
		if time == 1:
			await _till(WorldData.PLACEABLE_TOMB_SEALED)
			await _wait(20)
			await _takes(false)
	await _wait(120)


func _till(state: int) -> void:
	while _main._tomb_was != state:
		await physics_frame


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int) -> void:
	await _wait(after)
	print("TOMB %s %s: taken '%s' begun %s, line '%s', names %s, map %d, room %s, notes %s" % [_who, what, _main.vow.taken, _main.vow.begun, _main.hud.tomb_line, _main.vow.names,
		_main.current_map, _main._tomb_place.floor if _main._tomb_place != null else Rect2i(), _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_tomb_%s.png" % [_out, _who, what])
