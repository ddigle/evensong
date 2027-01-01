extends SceneTree
## The archer's arrows and a crossbow's bolts on the open ground south of the river village: in the air, in a tree, in the ground and knocked away.
## And what a bow and the holy light let go with each element on them (--look=ma), a foe's bolt by it in the picture after.
## OUT/<ma | was>[_night]_<fly_0 .. fly_7 | <element>_<bow | light>_<0 | 3> | ground | bolt | bolt_ground | knocked>.png
const FIELD: Vector2i = Vector2i(60, 74)
const FAR: float = 88.0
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
	_look = ("ma" if MapCam.now.dotted else "was") + ("_night" if OS.get_cmdline_user_args().has("--time=night") else "")
	var at: Vector2 = Arena.spawn_feet(FIELD)
	print("EVENSONG_FILM stands: %s" % Arena.terrain_can_stand(p.data, at))
	p.teleport(at)
	await _wait(200)
	var a: Arena = _main.arena_here()
	for i: int in 8:
		var way: Vector2 = Vector2.from_angle(TAU * i / 8.0)
		a.player_attack(p, &"bow", Combat.aim_code(way))
		await _wait(9)
		await _shot("fly_%d" % i)
		await _wait(20)
	for element: StringName in Element.ALL if MapCam.now.dotted else []:
		for with: String in ["bow", "light"]:
			for i: int in [0, 3] as Array[int]:
				a.player_attack(p, StringName("%s_t1_%s" % ["bow" if with == "bow" else "holy_light", element]), Combat.aim_code(Vector2.from_angle(TAU * i / 8.0)))
				await _wait(9)
				await _shot("%s_%s_%d" % [element, with, i])
				await _wait(40)
	await _wait(30)
	await _shot("ground")
	await _wait(260)
	for one: String in ["bolt", "knocked"]:
		p.vitals.hp = Config.PLAYER_HP_MAX
		var h: HereticSim = a.spawn_heretic(at + Vector2(-FAR, -10.0), HereticSim.CROSSBOW)
		for i: int in 400:
			await physics_frame
			if not a.bolts.is_empty():
				break
		await _wait(8)
		if one == "knocked" and not a.bolts.is_empty():
			var b: BossFight.Bolt = a.bolts[0]
			b.stopped_by = "struck"
			b.knocked = Vector2(0.4, 0.9).normalized()
			a.bolts.clear()
			await _wait(8)
		await _shot(one)
		a.heretics.erase(h)
		p.teleport(at + Vector2(0.0, 60.0))
		await _wait(60)
		await _shot(one + "_ground")
		p.teleport(at)
		await _wait(200)
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
