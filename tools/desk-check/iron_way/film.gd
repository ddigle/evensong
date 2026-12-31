extends SceneTree
## The miner's line as he comes down for the anvil's iron: on which side the nearest lies. For list.txt:
##   script|film.gd|--map=new --look=ma --no-save --class=miner --seed=2
## Printed: IRON lines (what the line says above and at the stairs, and where that iron is). Picture: OUT/iron_stairs.png.

const STAND: float = 3.0

var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or not blind and (View3D.live == null or View3D.live._curtain.visible):
		await process_frame
	_main = current_scene
	_main._next_met.append(Crafting.WORKBENCH)  # past the steps before it
	await _stand()
	_say("above")
	_main.travel(Config.MAP_DUNGEON)
	await _stand()
	_say("at the stairs")
	var d: WorldData = _main.player.data
	var at: Vector2i = Mining.nearest(d, Walls.ORE_IRON)
	var dist: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
	var steps: int = 1 << 20
	for off: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)] as Array[Vector2i]:
		var far: int = dist.get(at + off, 1 << 20)
		steps = mini(steps, far)
	print("IRON %s from the stairs, %d steps; foes come up from %d on" % [at - Aim.feet_cell(DungeonGen.arrival_point(d)), steps, DungeonSet.of(d.size).spawn_from])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/iron_stairs.png" % OS.get_environment("OUT"))
	quit()


func _stand() -> void:
	var till: int = Time.get_ticks_msec() + roundi(STAND * 1000.0)
	while Time.get_ticks_msec() < till:
		await process_frame
		_main.player.vitals.hp = Config.PLAYER_HP_MAX


func _say(when: String) -> void:
	print("IRON %s: %s" % [when, "" if _main.hud.next_step.size() < 2 else _main.hud.next_step[1]])
