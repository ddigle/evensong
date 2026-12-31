extends SceneTree
## The miner's line as he comes down for the anvil's iron: on which side the nearest lies. For list.txt:
##   script|film.gd|--map=new --look=ma --no-save --class=miner --seed=2
## Printed: IRON lines (what the line says above, at the stairs, and once the first iron is mined). Pictures: OUT/iron_stairs.png, OUT/iron_next.png.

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
	await _shoot("iron_stairs", blind)
	var d: WorldData = _main.player.data
	d.set_value(WorldData.Layer.ORE, Mining.nearest(d, Walls.ORE_IRON), Walls.ORE_NONE)
	await _stand()
	_say("the first mined")
	await _shoot("iron_next", blind)
	quit()


func _stand() -> void:
	var till: int = Time.get_ticks_msec() + roundi(STAND * 1000.0)
	while Time.get_ticks_msec() < till:
		await process_frame
		_main.player.vitals.hp = Config.PLAYER_HP_MAX


func _say(when: String) -> void:
	print("IRON %s: %s" % [when, "" if _main.hud.next_step.size() < 2 else _main.hud.next_step[1]])


func _shoot(what: String, blind: bool) -> void:
	if blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])
