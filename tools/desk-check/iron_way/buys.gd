extends SceneTree
## The miner's anvil line by day in the village, with the money for the merchant's iron and without: the row under it. For list.txt:
##   script|buys.gd|--map=new --look=ma --no-save --class=miner --seed=2 --time=9000 --weather=clear
## Printed: BUYS lines (the line and its row). Pictures: OUT/miner_buys.png (20 silver), OUT/miner_short.png (19).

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
	var bag: Inventory = _main.player.inventory
	bag.add(ItemDB.MONEY, 20)
	await _shoot("miner_buys", blind)
	Shop.take_money(bag, 1)
	await _shoot("miner_short", blind)
	quit()


func _shoot(what: String, blind: bool) -> void:
	var till: int = Time.get_ticks_msec() + roundi(STAND * 1000.0)
	while Time.get_ticks_msec() < till:
		await process_frame
	print("BUYS %s: %s || %s" % [what, "".join(_main.hud.next_step), _main.hud.next_hint])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])
