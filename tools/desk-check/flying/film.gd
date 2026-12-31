extends SceneTree
## What flies and falls, on the open ground south of the river village: the piercing arrow, the holy light, the thrown potions and where they break, the arrows
## and the rocks out of the sky, a crossbowman's fire. OUT/<ma | was>_<what>.png
const FIELD: Vector2i = Vector2i(60, 74)
var _main: Main
var _look: String


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	_look = "ma" if MapCam.now.dotted else "was"
	if "--time=night" in OS.get_cmdline_user_args() or "--time=night" in OS.get_cmdline_args():
		_look += "_night"
	var at: Vector2 = Arena.spawn_feet(FIELD)
	print("EVENSONG_FILM stands: %s" % Arena.terrain_can_stand(p.data, at))
	p.teleport(at)
	await _wait(200)
	var a: Arena = _main.arena_here()
	for i: int in [0, 1, 3, 5] as Array[int]:
		var way: Vector2 = Vector2.from_angle(TAU * i / 8.0)
		for light: bool in [false, true] as Array[bool]:
			a.player_attack(p, &"bow", Combat.aim_code(way))
			var s: Arena.Shot = a.shots[-1]
			if light:
				s.kind = Combat.Kind.BOLT
				s.speed = 260.0
			else:
				s.pierce = true
			for k: int in 3:
				await _wait(5)
				await _shot("%s_%d_%d" % ["light" if light else "pierce", i, k])
			await _wait(60)
	var items: Array[StringName] = [&"potion_healing", &"potion_buff", &"potion_poison"]
	for i: int in items.size():
		if Potions.effect_of(items[i]) < 0:
			print("EVENSONG_FILM no potion %s" % items[i])
			continue
		a.throw_potion(p, items[i], 0, at + Vector2(90.0, -10.0 + 30.0 * i))
		for k: int in 5:
			await _wait(5)
			await _shot("flask_%d_%d" % [i, k])
		await _wait(60)
	var bomb: Arena.Flask = Arena.Flask.new()
	bomb.id = 9001
	bomb.item = &"firebomb"
	bomb.origin = Combat.body_point(at + Vector2(-10.0, -60.0))
	bomb.pos = bomb.origin
	bomb.target = Combat.body_point(at + Vector2(90.0, 0.0))
	bomb.born = a.now
	bomb.grade = 1
	a.bombs.append(bomb)
	for k: int in 5:
		await _wait(5)
		await _shot("bomb_%d" % k)
	await _wait(60)
	for kind: int in [Arena.StrikeKind.ARROWS, Arena.StrikeKind.ROCKS] as Array[int]:
		a.add_strike(kind, at + Vector2(50.0, 0.0), 32.0 if kind == Arena.StrikeKind.ARROWS else 28.0, 40, 1, 0, p.get_instance_id())
		await _wait(26)
		for k: int in 4:
			await _wait(3)
			await _shot("%s_%d" % ["rain" if kind == Arena.StrikeKind.ARROWS else "rocks", k])
		await _wait(60)
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	var im: Image = root.get_texture().get_image()
	im.get_region(Rect2i(460, 190, 1000, 700)).save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
