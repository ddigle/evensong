extends SceneTree
## What stands over the heads through the camera of whole dots: the signs of the effects next to each one's bar, on foes held in their places. For list.txt.
## Pictures: OUT/<surface | cave>_<row | near | crowd>.png: a row across the picture (poison; a stun; a stun, poison and slow; slow and taunt; a stunned elite;
## poison unhurt), one right before the player with two on one place beside him, and five in a heap. The player has two of his own.
## The lines "OVER <picture>": each foe's marks, whether the stars go round, where his bar and his marks' lower edge are.
enum E { POISON = 1, STUN = 2, SLOW = 4, TAUNT = 8, ELITE = 16, WHOLE = 32 }
const ROW: Array[int] = [E.POISON, E.STUN, E.STUN | E.POISON | E.SLOW, E.SLOW | E.TAUNT, E.STUN | E.ELITE, E.POISON | E.WHOLE]
const KINDS: Array[StringName] = [&"knife", &"crossbow", &"knife", &"flagellant", &"priest", &"hound"]
const NEAR: Array[Vector2] = [Vector2(0, 20), Vector2(56, 0), Vector2(56, 0), Vector2(-60, -6), Vector2(-30, -34), Vector2(30, -44)]
const CROWD: Array[Vector2] = [Vector2(40, 0), Vector2(52, 8), Vector2(46, -10), Vector2(62, -4), Vector2(34, 12), Vector2(-50, 0)]
var _main: Main
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var cave: bool = OS.get_cmdline_user_args().has("--start-map=dungeon")
	while cave and _main.current_map != Config.MAP_DUNGEON:
		await process_frame
	_main.camera.lead_on = false
	var a: Arena = _main.arena_here()
	_main.player.teleport(_open(a))
	await _wait(150)
	var row: Array[Vector2] = []
	for i: int in ROW.size():
		row.append(Vector2(-105 + 42 * i, -26))
	var places: Dictionary[String, Array] = {"row": row, "near": NEAR, "crowd": CROWD}
	for what: String in places:
		await _picture(a, "%s_%s" % ["cave" if cave else "surface", what], places[what])
	print("OVER done")
	quit()


func _picture(a: Arena, name: String, places: Array) -> void:
	var p: Player = _main.player
	a.heretics.clear()
	var at: Array[Vector2] = []
	for i: int in ROW.size():
		var off: Vector2 = places[i]
		at.append((p.sim_position + MapCam.now.on_map(off)).round())
		var h: HereticSim = a.spawn_heretic(at[i], KINDS[i], ROW[i] & E.ELITE != 0)
		h.hp = h.max_hp() if ROW[i] & E.WHOLE else ceili(h.max_hp() * 0.6)
	var foes: Array[HereticSim] = a.heretics.duplicate()
	for t: int in 40:  # they stand, whatever they would do
		p.vitals.reset()
		p.vitals.buff_ticks = 300
		p.vitals.poison_ticks = 300
		for i: int in foes.size():
			foes[i].pos = at[i]
			foes[i].cooldown = 60
			foes[i].stun_ticks = 60 if ROW[i] & E.STUN else 0
			foes[i].poison_ticks = 60 if ROW[i] & E.POISON else 0
			foes[i].slow_pct = 40 if ROW[i] & E.SLOW else 0
			foes[i].slow_ticks = 60 if ROW[i] & E.SLOW else 0
			foes[i].taunt_by = p.get_instance_id() if ROW[i] & E.TAUNT else 0
			foes[i].taunt_ticks = 60 if ROW[i] & E.TAUNT else 0
		await physics_frame
	var words: PackedStringArray = []
	for h: HereticSim in foes:
		var v: Heretic = _main.combat_views[_main.current_map].heretics.get(h.id)
		words.append("gone" if v == null else "%s%s %d/%d" % [v.marks.shown, "*" if v.stun_stars.visible else "", v.bar_y(), v._marks_y()])
	print("OVER %s: %s" % [name, " | ".join(words)])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


## The widest open ground of the map (a place a foe may come up at), or of what is near where he came in.
func _open(a: Arena) -> Vector2:
	var best: Vector2 = _main.player.sim_position
	var most: int = -1
	var from: Vector2 = best
	for k: int in mini(a.spawn_cells.size(), 4000):
		var at: Vector2 = Arena.spawn_feet(a.spawn_cells[k])
		if _main.current_map == Config.MAP_SURFACE and at.distance_to(from) > 600.0:
			continue
		var free: int = 0
		for x: int in range(-110, 111, 22):
			for y: int in [-46, -24, 0, 24] as Array[int]:
				free += int(Arena.terrain_can_stand(a.data, at + MapCam.now.on_map(Vector2(x, y))))
		if free > most:
			most = free
			best = at
		if free == 44:
			break
	print("OVER open: %d of 44" % most)
	return best


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
