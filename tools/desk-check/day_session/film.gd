extends SceneTree
## Films the vow of the day in a session (docs/design/gear-late.md, "오늘의 차림"), on the host's screen and on a client's at the same time: both take the bare one
## of the ambush at the relic bench, whose card says that a session counts the days alone; they spring it together with the bag open, the host strikes them all
## down, and each is told that he kept it. For list.txt, two lines that start together:
##   script|film.gd|--host=24676 --net-start=1 --class=paladin --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24676 --class=archer --weather=clear --bot=wait:99999
## Pictures: OUT/<host | client>_day_<row | taken | room | fight | kept>.png
const VOW: StringName = &"ambush_bare"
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
	while _main.net.slots().size() < 2 or _main.world_progress().altar_tier < Config.ENTRANCE2_TIER:
		await physics_frame
	await _wait(120)
	if _who == "host":
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			var inv: Inventory = m.player.inventory
			inv.clear()
			inv.slots[0] = ItemStack.new(StringName("%s_t2" % Combat.class_weapon(m.class_id)), 1, 0)
			inv.slots[1] = ItemStack.new(&"potion_healing", 5, 1)
			inv.slots[12] = ItemStack.new(&"armor_t2", 1, 0)
			inv.slots[13] = ItemStack.new(&"hat_t2", 1, 0)
			m.inventory_dirty = true
		_build()
		while _main._day_vow() != VOW:
			_main.world_progress().day += Config.DAY_EVERY
		_main.world_progress().revision += 1  # told to the client
	await _wait(180)
	await _takes()
	if _who == "host":
		await _host()
	else:
		await _client()
	quit()


## A relic bench within everyone's reach, or one for each; the grass there goes.
func _build() -> void:
	var d: WorldData = _main.worlds[Config.MAP_SURFACE].data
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
				_main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_RELIC), Config.MAP_SURFACE, true)
			break


func _takes() -> void:
	var bench: Crafting.StationAt = Crafting.station_of_kind_near(_main.player.data, _main.player.sim_position, Crafting.RELIC)
	if bench == null:
		print("TOMB %s: no bench near" % _who)
		return
	if _main._day_vow() != VOW:
		print("TOMB %s: day %d offers '%s'" % [_who, _main.world_progress().day, _main._day_vow()])
	_main.open_crafting(bench)
	var panel: CraftingPanel = _main.hud.crafting
	panel.selected = maxi(panel.recipes.find(Crafting.recipe(VOW)), 0)
	panel._keep_in_view()
	panel.queue_redraw()
	await _shot("row", 20)
	_main.craft_row(panel.selected)
	_main.close_crafting()
	await _shot("taken", 20)


func _host() -> void:
	var h: SessionHost = _main.net.host
	var a: Arena = h.arenas[Config.MAP_DUNGEON2]
	var room: Rect2i = a.ambush.places[0].floor
	await _wait(120)
	for slot: int in _main.net.slots():
		h.move_to_map(_main.net.members[slot], Config.MAP_DUNGEON2)
	await _wait(60)
	var n: int = 0
	for slot: int in _main.net.slots():
		_main.net.members[slot].player.teleport(Arena.spawn_feet(room.position + Vector2i(1 + n, 1)))
		n += 1
	_main.player.test_aim = Vector2(0, -36)
	_main.camera.follow()
	await _shot("room", 60)
	await _wait(60)
	a.elite_rest = 0
	n = 0
	for slot: int in _main.net.slots():
		_main.net.members[slot].player.teleport(Arena.spawn_feet(room.get_center() + Vector2i(2 * n, 0)))
		n += 1
	_main.camera.follow()
	while not _main.vow.begun:
		await physics_frame
	_main.hud.set_open(true)
	await _shot("fight", Config.AMBUSH_WARN_TICKS + 90)
	_main.hud.set_open(false)
	for i: int in 3000:
		a.ambush.next_in = mini(a.ambush.next_in, 1)
		for slot: int in _main.net.slots():
			_main.net.members[slot].player.vitals.hp = Config.PLAYER_HP_MAX
		for foe: HereticSim in a.heretics.duplicate():
			a.hit_heretic(foe, 9999, _main.player.get_instance_id())
		await physics_frame
		if not a.ambush.on:
			break
	await _shot("kept", 20)
	await _wait(240)


func _client() -> void:
	while _main.current_map != Config.MAP_DUNGEON2 or _main.hud.tomb_line.is_empty():
		await physics_frame
	await _shot("room", 40)
	while not _main.vow.begun:
		await physics_frame
	_main.hud.set_open(true)
	await _shot("fight", Config.AMBUSH_WARN_TICKS + 80)
	_main.hud.set_open(false)
	while _main.vow.days == 0 and not _main.vow.taken.is_empty():
		await physics_frame
	await _shot("kept", 20)
	await _wait(120)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int) -> void:
	await _wait(after)
	print("TOMB %s %s: taken '%s' begun %s, line '%s', days %d, map %d, crystals %d, notes %s" % [_who, what, _main.vow.taken, _main.vow.begun, _main.hud.tomb_line, _main.vow.days,
		_main.current_map, _main.player.inventory.count_of(&"crystal_earth"), _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_day_%s.png" % [_out, _who, what])
