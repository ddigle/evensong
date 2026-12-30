extends SceneTree
## Films where the first dungeon's roof is loose (LooseRoof) before anything falls: does it read as "what hangs over this may come down"? At each place the
## player stands a few steps off, three moments of the trickling dust, then the same view without any of it; and once from farther off. For list.txt.
## Pictures: OUT/<new | old>_<place>_<a | b | c | bare | far>.png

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
	await _wait(90)
	_main.hud.visible = false
	var a: Arena = _main.arena_here()
	a.spawn_timer = -1000000  # nobody comes
	a.hauler = null
	a.mark = null
	a.heretics.clear()
	var map: String = "new" if DungeonSet.of(a.data.size) == DungeonSet.WIDE else "old"
	var sites: Array[Vector2i] = LooseRoof.sites(a.data.world_seed, a.data.size)
	for i: int in sites.size():
		_stand(a, sites[i], 3.5)
		await _wait(60)
		for moment: String in ["a", "b", "c"]:
			await _shot("%s_%d_%s" % [map, i, moment], 23)
		_show(false)
		await _shot("%s_%d_bare" % [map, i], 10)
		_show(true)
		_stand(a, sites[i], 7.0)
		await _shot("%s_%d_far" % [map, i], 60)
	print("FILM %s done, %d places %s" % [map, sites.size(), sites])
	quit()


## `tiles` off the place, to its right if there is ground.
func _stand(a: Arena, site: Vector2i, tiles: float) -> void:
	for k: int in 32:
		var way: float = TAU / 32.0 * ((k + 1) / 2) * (1 if k % 2 == 0 else -1)
		var to: Vector2 = LooseRoof.middle(site) + Vector2.from_angle(way) * tiles * Config.TILE
		if Movement.can_stand(a.data, to) and Combat.line_clear(a.data, to, LooseRoof.middle(site)):
			_main.player.teleport(to)
			return


func _show(on: bool) -> void:
	if View3D.live != null and View3D.live.crumbs != null:
		View3D.live.crumbs.visible = on
	for c: Node in _main.current_world().entities.get_parent().find_children("HereticKindsGroundLit*", "Node2D", true, false):
		for s: Node in c.get_children():
			if s is Sprite2D:
				(s as Sprite2D).self_modulate = Color.WHITE if on else Color.TRANSPARENT


func _wait(ticks: int) -> void:
	for t: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(name: String, after: int) -> void:
	await _wait(after)
	print("FILM %s at %s" % [name, Aim.feet_cell(_main.player.sim_position)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
