extends SceneTree
## Films the record of a won fight (docs/design/combat.md "싸움의 기록"): are its lines read, and do they leave the notes and the head free? For list.txt:
##   script|film.gd|--class=paladin --test-boss=0,3 --test-no-spawns
## Pictures: OUT/record_<class>_<window width>_<seconds since the end>.png. The FILM line: what it says.

const AGES: PackedFloat32Array = [1.0, 4.0]
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(960, 540)]
## How long the fight goes on, and what the player does in it each second.
const SECONDS: int = 12
const BLOW: int = 25


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and DisplayServer.get_name() != "headless":
		await process_frame
	var main: Main = current_scene
	for i: int in 200:
		await process_frame
	var p: Player = main.player
	var f: BossFight = main.arenas[main.current_map].boss
	if f.sim.state == BossSim.State.SLEEP:
		f.wake([p] as Array[Player])
	for second: int in SECONDS:
		p.vitals.hp = Config.PLAYER_HP_MAX
		f.hit(BLOW, p.get_instance_id())
		for i: int in 60:
			await physics_frame
	p.vitals.hp = Config.PLAYER_HP_MAX
	f.hit(f.sim.hp, p.get_instance_id())
	for size: Vector2i in SIZES:
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_size(size)
		for i: int in 60:
			await process_frame
		if size == SIZES[0]:
			print("FILM record %s %s" % [p.class_id(), main.hud.record_now()])
		for age: float in AGES:
			for i: int in roundi(age * 60.0) if age == AGES[0] else 120:
				await physics_frame
			if View3D.live != null:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/record_%s_%d_%d.png" % [OS.get_environment("OUT"), p.class_id(), size.x, roundi(age)])
	print("FILM record %s still shown=%s" % [p.class_id(), not main.hud.record_now().is_empty()])
	quit()
