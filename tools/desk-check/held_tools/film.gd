extends SceneTree
## The hoe, the can and the axe held down all the way (RightTool.idle): along a row of a field, and to a tree at its end. OUT/<tool>_<tick>.png, one in EVERY
## ticks. "FILM ..." says how many of his swings had nothing to do and which tiles he did.
const WAY: Vector2i = Vector2i(1, 0)
const ROW: int = 5
const EVERY: int = 30
var _main: Main
var _blind: bool = false
var _swings: int = 0
var _idle: int = 0
var _done: Array[Vector2i] = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	p.action_started.connect(func(_i: StringName, _a: int, c: Vector2i) -> void:
		_swings += 1
		if RightTool.idle(_main.world.data, p.sim_position, p.inventory.selected_stack(), c):
			_idle += 1
		elif not _done.has(c):
			_done.append(c))
	_main.world_progress().altar_tier = Config.ALTAR_TIER_MAX  # a wide light: a field is made in it
	var from: Vector2i = Aim.feet_cell(p.sim_position)
	var at: Vector2i = _field(from, WAY)
	if at.x < 0:
		print("FILM bad: no room for a row")
	for tool: StringName in ([&"hoe", &"watering_can", &"axe"] if at.x >= 0 else []) as Array[StringName]:
		if tool == &"axe":
			_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, at + WAY * ROW, 0))
			_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at + WAY * ROW, WorldData.PLACEABLE_TREE))
		await _along(tool, at)
	print("FILM done")
	quit()


## The nearest tile by the altar from which a row that way may be tilled.
func _field(from: Vector2i, way: Vector2i) -> Vector2i:
	var d: WorldData = _main.world.data
	for out: int in range(1, 20):
		for y: int in range(-out, out + 1):
			for x: int in range(-out, out + 1):
				var c: Vector2i = from + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == out and range(ROW + 1).all(func(i: int) -> bool:
						return Farming.till_refusal(d, Arena.spawn_feet(c + way * i + Vector2i.LEFT), c + way * i) in ["", Farming.WHY_GROWING]):
					for i: int in ROW + 1:
						if d.get_value(WorldData.Layer.VEGETATION, c + way * i) != 0:
							_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c + way * i, 0))
					return c
	return Vector2i(-1, -1)


func _along(tool: StringName, at: Vector2i) -> void:
	var p: Player = _main.player
	var dir: Vector2i = WAY
	p.teleport(Arena.spawn_feet(at))
	p.inventory.slots[0] = ItemStack.new(tool, 1, ItemDB.Grade.NONE)
	p.inventory.select(0)
	_swings = 0
	_idle = 0
	_done.clear()
	for t: int in 60:
		_tick(dir, false, false)
		await physics_frame
	var t: int = 0
	while t < 400 and Vector2(Aim.feet_cell(p.sim_position) - at).length() < ROW and not (tool == &"axe" and _swings > 1 and not Forest.is_tree(_main.world.data, at + dir * ROW)):
		_tick(dir, t == 0, true)
		if t % EVERY == 0 and not _blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%03d.png" % [OS.get_environment("OUT"), tool, t])
		await physics_frame
		t += 1
	print("FILM %s: %.1f s, %d swings, %d with nothing to do, %d tiles: %s" % [tool, t / 60.0, _swings, _idle, _done.size(), _done.map(func(c: Vector2i) -> Vector2i: return c - at)])


## The mouse goes before him; he walks while the button is down.
func _tick(dir: Vector2i, press: bool, held: bool) -> void:
	_main.player.tick_controls(dir if held else Vector2i.ZERO, _main.player.sim_position + Vector2(dir) * 20.0, true, press, held, 1.0 / 60.0)
