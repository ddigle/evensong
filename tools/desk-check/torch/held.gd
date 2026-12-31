extends SceneTree
## What a torch in his hand lights (Player.torch_glow), on one spot far from every fire, in a dungeon and above ground by night; by day only the red mark of a
## tile that takes no thrown torch (TargetMarker.REFUSED), on the grass.
##   script|held.gd|--start-map=dungeon --class=paladin --test-no-spawns --test-no-creatures
## Pictures: OUT/held_<dungeon | dungeon2 | night>_<sword | half | torch | ground | fire>.png: a sword in his hand, a torch 6 ticks after it is taken out, a torch,
## the sword with a torch on the ground beside him, and the sword in a fire armour (below ground only: above it lights nothing); OUT/torch_red_day.png.
const CLEAR: int = 4  ## so many tiles round him are free to walk on, or fewer where there is no such spot

var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.hud.set_process_input(false)  # the desktop's own mouse is not his
	_main.hud.hover_point = Hud.NOWHERE
	await _wait(60)
	while View3D.live != null and View3D.live.delve != null and View3D.live.delve.lamps == null:  # it is furnished bit by bit
		await physics_frame
	var p: Player = _main.player
	var below: bool = p.data.map_id != Config.MAP_SURFACE
	var by_day: bool = not below and _main.day_clock.darkness() < 0.3
	var at: Vector2i = TorchThrow.NOWHERE
	for clear: int in range(CLEAR, 0, -1):
		if at == TorchThrow.NOWHERE:
			at = _far(p.data, clear)
	print("FILM %s at %s, dark %.2f, wide dungeon's picture=%s" % [Config.MAP_NAMES[p.data.map_id], at, _main.day_clock.darkness(), View3D.live != null and View3D.live.delve != null])
	if at == TorchThrow.NOWHERE:
		quit()
		return
	p.teleport(_feet(at))
	p.test_aim = Vector2(20.0, 0.0)
	_main.camera.follow()
	await _wait(100)  # the picture is dark at first where he is put
	if by_day:
		await _red(at)
		quit()
		return
	var named: String = Config.MAP_NAMES[p.data.map_id] if below else "night"
	_hold(&"sword")
	await _wait(30)
	await _shot("held_%s_sword" % named)
	_hold(TorchThrow.TORCH)
	await _wait(Config.HELD_TORCH_LIGHT_TICKS / 2)
	await _shot("held_%s_half" % named)
	await _wait(30)
	print("FILM glow=%.2f reach=%.0f" % [p.torch_glow, p.body_light.texture.get_width() * p.body_light.texture_scale / 2.0])
	await _shot("held_%s_torch" % named)
	_hold(&"sword")
	var beside: Vector2i = at + Vector2i(1, 0)
	_main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, beside, WorldData.PLACEABLE_TORCH))
	await _wait(60)
	await _shot("held_%s_ground" % named)
	_main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, beside, WorldData.PLACEABLE_NONE))
	if below:
		p.inventory.wear(ItemStack.new(&"armor_t1_fire", 1, 0))
		await _wait(60)
		print("FILM fire armour: reach=%.0f" % (p.body_light.texture.get_width() * p.body_light.texture_scale / 2.0))
		await _shot("held_%s_fire" % named)
	quit()


## Bare grass with a rock between: he may not throw there.
func _red(at: Vector2i) -> void:
	var p: Player = _main.player
	var to: Vector2i = at + Vector2i(4, 0)
	_main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, at + Vector2i(2, 0), Walls.pack(Walls.KIND_ROCK, 0)))
	_hold(TorchThrow.TORCH)
	p.test_aim = TorchThrow.middle(to) - p.sim_position
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.physical_keycode = KEY_SHIFT
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(10)
	print("FILM mark: look %d at %s" % [_main.marker.look, Vector2i(_main.marker.position) / Config.TILE])
	await _shot("torch_red_day")


func _hold(id: StringName) -> void:
	var p: Player = _main.player
	for slot: int in p.inventory.hotbar_size:
		var s: ItemStack = p.inventory.stack_at(slot)
		if s != null and s.id == id:
			p.inventory.select(slot)
			return
	p.inventory.slots[p.inventory.selected] = ItemStack.new(id, 1, ItemDB.normalize_grade(id))
	p.inventory.changed.emit()


static func _feet(c: Vector2i) -> Vector2:
	return Vector2(c.x * Config.TILE + 8, c.y * Config.TILE + 14)


## The open spot farthest from every fire, from the altar's own light and, below, from the wide dungeon's painted lamps (DeepLamps); outside the boss's room, which
## has its own.
func _far(d: WorldData, clear: int) -> Vector2i:
	var fires: Array[Vector2i] = [Vector2i(d.altar_center_px()) / Config.TILE]
	for y: int in d.size.y:
		for x: int in d.size.x:
			if d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) in [WorldData.PLACEABLE_WALL_TORCH, WorldData.PLACEABLE_SHRINE, WorldData.PLACEABLE_TORCH]:
				fires.append(Vector2i(x, y))
	var room: Rect2i = Rect2i()
	if d.map_id == Config.MAP_DUNGEON2:
		room = BossRoom.for_saint(d.world_seed, d.size).room.grow(8)
	elif d.map_id == Config.MAP_DUNGEON:
		room = BossRoom.for_seed(d.world_seed, d.size).room.grow(8)
	if View3D.live != null and View3D.live.delve != null:
		for l: DeepLamps.Lamp in View3D.live.delve.lamps.lamps:
			fires.append(Vector2i(floori(l.at.x), floori(l.at.z * Ground3D.A)))
	var best: float = 0.0
	var out: Vector2i = TorchThrow.NOWHERE
	for y: int in range(20, d.size.y - 20):
		for x: int in range(20, d.size.x - 20):
			var c: Vector2i = Vector2i(x, y)
			if room.has_point(c):
				continue
			var dark: float = INF
			for f: Vector2i in fires:
				dark = minf(dark, Vector2(f - c).length())
			if dark > best and _open(d, c, clear):
				best = dark
				out = c
	return out


func _open(d: WorldData, c: Vector2i, clear: int) -> bool:
	for y: int in range(-clear, clear + 1):
		for x: int in range(-clear, clear + 1):
			if not Movement.can_stand(d, _feet(c + Vector2i(x, y))):
				return false
	return true


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(named: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, named])
