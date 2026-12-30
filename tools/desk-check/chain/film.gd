extends SceneTree
## Films a sword made of the ore in the bag in one press (docs/design/gear.md 발굴 "광석을 들고 바로"), by its own clock. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/chain_card.png (what the ore goes for and what is left of it, said before the press), chain_two.png (the armour's, of two ores), chain_some.png (one bar there, the other of the ore), chain_bars.png (bars enough), chain_kept.png (the armour is kept on the screen and the
## sword would take its iron), chain_1.png (the bars' place in the row lit, their sparks), chain_2.png (then the sword sets out), chain_3.png (it lands),
## chain_kept_line.png (ore alone: the kept armour's line says it can be made).
const TIMES: Array[float] = [70.0, 420.0, 330.0]
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.hud.made.process_mode = Node.PROCESS_MODE_DISABLED  # by this script's clock alone
	_main.hud.set_process_input(false)  # the desktop's own mouse is not his
	_main.hud.crafting.set_process_input(false)
	await _wait(200)  # the picture comes up out of the dark at the start
	_carry(5)
	var stands: Vector2i = Aim.feet_cell(_main.player.sim_position) + Vector2i(1, -1)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, stands, WorldData.PLACEABLE_ANVIL))
	_open(&"sword_t1")
	await _wait(3)
	await _shot("card")
	_open(&"armor_t1")
	await _wait(3)
	await _shot("two")
	for bars: int in [1, 2]:
		_main.player.inventory.add(&"ingot_iron", 1)
		_open(&"sword_t1")
		await _wait(3)
		await _shot("some" if bars == 1 else "bars")
	_carry(3)
	_main.hud.pin_row(_main.hud.crafting.recipes.find(Crafting.recipe(&"armor_t1")))
	_open(&"sword_t1")
	await _wait(3)
	await _shot("kept")
	_main.close_crafting()
	await _wait(3)
	await _shot("kept_line")
	_carry(5)
	_open(&"sword_t1")
	await _wait(3)
	_main.hud.made.clear()
	_main.craft_row(_main.hud.crafting.selected)
	for i: int in 60:
		if _main.hud.made.flights.size() < 2:
			await process_frame
	for i: int in TIMES.size():
		_main.hud.made.step(TIMES[i])
		print("EVENSONG_FILM %d flights=%d specks=%d first=%.0f swords=%d ore=%d" % [i + 1, _main.hud.made.flights.size(), _main.hud.made.specks.size(), _main.hud.made.first_ms,
			_main._pieces(&"sword_t1"), _main.player.inventory.count_of(&"ore_iron")])
		await _shot(str(i + 1))
	quit()


## A bag of `ore` iron ore and what else a sword and an armour take, but no bar.
func _carry(ore: int) -> void:
	var inv: Inventory = _main.player.inventory
	inv.clear()
	inv.note_seen(&"ingot_iron")
	inv.note_seen(&"ingot_copper")
	for one: Array in [[&"ore_iron", ore], [&"ore_copper", 2], [&"planks", 3], [&"stone_a", 12]]:
		var id: StringName = one[0]
		var n: int = one[1]
		inv.add(id, n)


func _open(id: StringName) -> void:
	_main.open_crafting(Crafting.station_near(_main.world.data, _main.player.sim_position))
	_main.hud.hover_point = Hud.NOWHERE
	_main.hud.crafting.selected = _main.hud.crafting.recipes.find(Crafting.recipe(id))
	_main.hud.crafting.refresh()


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(what: String) -> void:
	await process_frame
	await process_frame
	var c: InfoCard.Content = _main.hud.crafting.card(_main.player) if _main.crafting_open() else null
	print("EVENSONG_FILM %s card=%s line=%s" % [what, c.blocks if c != null else "none", _main.hud.pin_line()])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join("chain_%s.png" % what))
	print("EVENSONG_FILM shot %s" % what)
