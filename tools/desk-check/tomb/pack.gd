extends "many.gd"
## The tomb's fight as it is played (docs/design/foes.md, 발굴 5): opened for the four of --test-ally, who stand before it whole again each tick and hit
## nobody. For pack.txt:
##   script|pack.gd|--class=paladin --test-room=tomb --test-ally=archer,cleric,miner --test-no-creatures --weather=clear --test-no-spawns
## Words: every hound as it comes up, "PACK tick <since the opening> (<x>, <y>) of the room's <w>x<h>"; pictures OUT/pack_<ticks since the first came>.png.


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.current_map != Config.MAP_DUNGEON2:
		await physics_frame
	var a: Arena = _main.arenas[Config.MAP_DUNGEON2]
	if a.tomb == null:
		print("PACK: this world's second dungeon has no tomb")
		quit()
		return
	await _wait(a, 60)
	var t: Tomb = a.tomb
	var low: GameWorld = _main.current_world()
	var feet: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(t.rect.size.x, 0), Vector2i(t.rect.size.x, t.rect.size.y)]
	for i: int in _main.allies.size():
		var ally: Player = _main.allies[i]
		if ally.get_parent() != low.entities:
			ally.get_parent().remove_child(ally)
			low.entities.add_child(ally)
		ally.set_world(low.data, Arena.spawn_feet(t.rect.position + feet[i % feet.size()]))
	for press: int in 2:
		for e: EditLog.WorldEdit in t.press(a, _main.player):
			_main.current_world().apply_edit(e)
		await _wait(a, 30)
	var here: Callable = func(c: Vector2i) -> bool:
		return _main.players_on(Config.MAP_DUNGEON2).any(func(p: Player) -> bool: return Aim.feet_cell(p.sim_position) == c)
	var known: Dictionary[int, bool] = {}
	var first: int = -1
	for tick: int in 700:
		await _wait(a, 1)
		for h: HereticSim in a.heretics:
			if not known.has(h.id):
				known[h.id] = true
				first = tick if first < 0 else first
				print("PACK tick %d %s %s of the room's %s, tomb at %s, people %d" % [tick, h.kind, Aim.feet_cell(h.pos) - t.floor.position, t.floor.size, t.rect.position - t.floor.position, a.people])
		if first >= 0 and tick - first in [40, 100, 160, 200, 400]:
			print("PACK %d after the first, %d up:" % [tick - first, a.alive_heretics()])
			for y: int in t.floor.size.y:
				var line: String = ""
				for x: int in t.floor.size.x:
					var c: Vector2i = t.floor.position + Vector2i(x, y)
					var n: int = a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and Aim.feet_cell(h.pos) == c).size()
					line += "P" if here.call(c) else str(n) if n > 0 else "#" if t.rect.has_point(c) else "."
				print("PACK   " + line)
			if not _blind and not _out.is_empty():
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/pack_%d.png" % [_out, tick - first])
	quit()
