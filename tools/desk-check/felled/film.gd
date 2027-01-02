extends SceneTree
## What put him down, before the seconds left (Hud, Player.felled_by, NamesKo.down). For list.txt: the lines are alone, a crossbow; and with an ally up, the
## saint (then under its bar). He has 1 HP, so the first blow is the one. With --by=bloated a body swells beside him instead: its own words under the bars.
## Pictures: OUT/felled_<alone | burst | boss>.png as it came, felled_<...>_longest.png the widest line there is; words: what the line says.


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	var p: Player = main.player
	Main.ready_kit(p)
	if main.arena_here().boss == null or main.arena_here().boss.sim == null:
		p.teleport(_meadow(p.data))  # out of the altar's light, where nothing would shoot him
	for i: int in 30 if blind else 200:
		await physics_frame
	var boss: bool = main.hud.boss_ratio >= 0.0
	var bursts: bool = "--by=bloated" in OS.get_cmdline_user_args()
	if not boss:
		if bursts:
			main.arena_here().spawn_heretic(p.sim_position + Vector2(20, 0), HereticSim.BLOATED)
		else:
			main.arena_here().spawn_heretic(p.sim_position + Vector2(70, 0), HereticSim.CROSSBOW)
	for t: int in 1500:
		await physics_frame
		if p.vitals.life == Vitals.Life.DOWN:
			break
		p.vitals.hp = 1
	for i: int in 30:
		await physics_frame
	var name: String = "felled_" + ("boss" if boss else "burst" if bursts else "alone")
	await _shot(name)
	print("FELLED %s: %s, %s" % [name, p.felled_by, NamesKo.down(p.felled_by, Hud.down_seconds(p.vitals))])
	print("FELLED under the bars: %s" % main.hud.down_help())
	for what: StringName in NamesKo.FELLED_BY:
		if UiText.width(NamesKo.down(what, 30)) > UiText.width(NamesKo.down(p.felled_by, 30)):
			p.felled_by = what
	for i: int in 10:
		await physics_frame
	await _shot(name + "_longest")
	print("FELLED longest: %s, %d px" % [NamesKo.down(p.felled_by, 30), UiText.width(NamesKo.down(p.felled_by, 30))])
	quit()


## The nearest open ground beyond the altar's light.
static func _meadow(d: WorldData) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				if _open(d, Rect2i(mid + Vector2i(x - 6, y - 4), Vector2i(13, 9))):
					return Arena.spawn_feet(mid + Vector2i(x, y))
	return Arena.spawn_feet(mid)


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
