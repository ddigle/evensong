extends SceneTree
## Films the quiet thing of the day in the second dungeon (DayFind; --test-room=find:0 the ore before a cracked rock, find:1 the lantern that is out, find:2 the pilgrim's load): how it
## looks from the middle of its room and from beside it, and what F does there.
## Pictures: OUT/find<kind>_<old | new>_<1_room | 2_beside | 3_after | 4_lit>.png

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _main: Main
var _spot: DayFind.Spot


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.player == null or not _main.is_node_ready() or _main.current_map != Config.MAP_DUNGEON2:
		await physics_frame
	_spot = DayFind.of_day(_main.player.data, _main.world_progress().day)
	if _spot == null or DayFind.fits(_main.player.data, _spot):
		print("FILM no such thing in this world")
		quit(1)
		return
	var p: Player = _main.player
	p.local_input = false
	_main.arenas[Config.MAP_DUNGEON2].breath = null
	await _shot("1_room", 90)
	var lamp: bool = _spot.kind == DayFind.Kind.LAMP
	p.teleport(Arena.spawn_feet(_spot.floor_cell() + Vector2i.DOWN))
	p.aim_sector = Aim.SECTOR_OFFSETS.find(Vector2i.UP)
	_main.camera.follow()
	await _shot("2_beside", 60)
	if lamp:
		_main.toggle_door(_spot.cell)
	else:
		_main.pick_up()
	await _shot("3_after", 60)
	if lamp:
		p.teleport(Arena.spawn_feet(_spot.room.get_center() + Vector2i.DOWN))
		_main.camera.follow()
		await _shot("4_lit", 60)
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(what: String, ticks: int) -> void:
	await _wait(ticks)
	var d: WorldData = _main.player.data
	print("FILM %s %s: player at %s, it at %s; there %d, wall %d, %d drops; prompt %s; says %s; silver %d" % [DayFind.Kind.keys()[_spot.kind], what,
		Aim.feet_cell(_main.player.sim_position), _spot.cell, d.get_value(WorldData.Layer.PLACEABLE, _spot.cell), d.get_value(WorldData.Layer.WALL, _spot.cell),
		d.drops_at(_spot.floor_cell()).size(), _main.prompt_for(_main.player), _main.hud._note_texts, _main.player.inventory.count_of(&"ore_silver")])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/find%d_%s_%s.png" % [_out, _spot.kind, "new" if DungeonSet.of(d.size).wide else "old", what])
