extends SceneTree
## Films the empty tomb of the second dungeon (docs/design/foes.md, 발굴 5): what F would do at it, too few crystals, the first F with what the crystals do
## and which go, and the tomb shut again by the second. For renew.txt:
##   script|renew.gd|--class=paladin --test-room=tomb --test-no-creatures --weather=clear --test-no-spawns
## Pictures: OUT/renew_<empty | few | offer | shut>.png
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
	while _main.current_map != Config.MAP_DUNGEON2:
		await physics_frame
	await _wait(60)
	var a: Arena = _main.arenas[Config.MAP_DUNGEON2]
	if a.tomb == null:
		print("RENEW: this world's second dungeon has no tomb")
		quit()
		return
	for e: EditLog.WorldEdit in Tomb.edits(a.tomb.rect, WorldData.PLACEABLE_TOMB_EMPTY):
		_main.current_world().apply_edit(e)
	_main.player.test_aim = Vector2(0, -36)  # the mouse of a desktop turns the sector
	await _shot("empty")
	var inv: Inventory = _main.player.inventory
	inv.add(&"crystal_fire", 2)
	inv.add(&"crystal_ice", 1)
	_main.pick_up()
	await _shot("few")
	inv.add(&"crystal_ice", 1)
	inv.add(&"crystal_earth", 2)
	_main.hud.clear_refusal()
	_main.pick_up()
	await _shot("offer")
	_main.pick_up()
	await _shot("shut")
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	await _wait(Tomb.SURE_FROM_TICKS + 10)
	var at: Vector2i = _main.arenas[Config.MAP_DUNGEON2].tomb.rect.position
	print("RENEW %s: tomb %d, prompt %s, refused '%s', notes %s" % [what, _main.player.data.get_value(WorldData.Layer.PLACEABLE, at), _main.prompt_for(_main.player),
		_main.hud.refused_now(), _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/renew_%s.png" % [_out, what])
