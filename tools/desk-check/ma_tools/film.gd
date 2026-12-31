extends SceneTree
## --look=ma: what a tall figure is seen to do with the tools of the day (TallActs.SHOWN): it fells a tree, breaks ore, tills, cuts a ripe herb and pours holy
## water, to the right and toward the eye. OUT/<class>_<what>_<way>_<tick>.png; the third is the tick on which it works.
## The lines "FILM ..." say what movement shows it; "bad": it only stands, or nothing came of it.
const TALL: String = "res://tests/test_tall.gd"  # an exported game has no tests
const WAYS: Dictionary[String, Vector2i] = {"right": Vector2i(1, -1), "down": Vector2i(1, 1)}  # in the picture -> tiles
var _main: Main
var _from: Vector2
var _at: Vector2
var _blind: bool = false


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
	if TallSheet.of(p.class_id()) == null and ResourceLoader.exists(TALL):
		var moves: Dictionary[String, Array] = {"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0], "throw": [8, 0.0, 0.0]}
		var plain: Dictionary = (load(TALL) as GDScript).call("said", moves)
		plain["anims"]["throw"]["lands"] = 3.0
		var pic: Texture2D = (load(TALL) as GDScript).call("picture", plain)
		TallSheet._known[p.class_id()] = TallSheet.made(pic, plain, "film")
		print("FILM no figure of its own: a plain one")
	_from = p.sim_position
	await _wait(240)
	p.character.be_tall(TallSheet.of(p.class_id()) != null)  # headless there is no View3D to say so
	print("FILM %s tall %s" % [p.class_id(), p.character.tall != null])
	var ripe: int = Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value()
	for way: String in WAYS:
		_at = _field(WAYS[way])
		await _does(way, "axe", &"axe", WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TREE)
		await _does(way, "pickaxe", &"pickaxe", WorldData.Layer.ORE, Walls.ORE_COPPER)
		await _does(way, "hoe", &"hoe", WorldData.Layer.FLOOR, Terrain.GRASS)
		await _does(way, "sickle", &"sickle", WorldData.Layer.VEGETATION, ripe)
		await _does(way, "water", &"holy_water", WorldData.Layer.CORRUPTION, 1)
	print("FILM done")
	quit()


## The nearest to where he begins, by the altar, where the tile he looks to may be tilled: a field is made in its light.
func _field(way: Vector2i) -> Vector2:
	var d: WorldData = _main.world.data
	var from: Vector2i = Aim.feet_cell(_from)
	for out: int in range(1, 16):
		for y: int in range(-out, out + 1):
			for x: int in range(-out, out + 1):
				var c: Vector2i = from + Vector2i(x, y)
				var at: Vector2 = Arena.spawn_feet(c)
				if maxi(absi(x), absi(y)) == out and Arena.terrain_can_stand(d, at) and Farming.till_refusal(d, at, c + way).is_empty():
					return at
	print("FILM bad: nowhere to till")
	return _from


## Puts that on the tile he looks to and uses `item` on it until it is not what it was.
func _does(way: String, what: String, item: StringName, layer: int, value: int) -> void:
	var p: Player = _main.player
	p.teleport(_at)
	var c: Vector2i = Aim.feet_cell(_at) + WAYS[way]
	var was: int = _main.world.data.get_value(layer, c)
	if layer == WorldData.Layer.ORE:
		_put(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, 0))
	elif layer == WorldData.Layer.VEGETATION:
		_put(WorldData.Layer.FLOOR, c, Terrain.SOIL)
	_put(layer, c, value)
	p.inventory.slots[0] = ItemStack.new(item, 5 if item == &"holy_water" else 1, ItemDB.Grade.NONE)
	p.inventory.select(0)
	var to: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
	for t: int in 40:
		p.tick_controls(Vector2i.ZERO, to, true, false, false, 1.0 / 60.0)
		await physics_frame
	var shown: Dictionary[StringName, bool] = {}
	var swings: int = 0
	while swings < 12 and _main.world.data.get_value(layer, c) == value:
		p.tick_controls(Vector2i.ZERO, to, true, true, false, 1.0 / 60.0)
		await physics_frame
		var lands: int = p.impact_tick_of(item, p.action_anim) if p.action_anim >= 0 else -1
		while p.action_anim >= 0:
			if p.character.tall != null:
				shown[p.character.tall.seen_move()] = true
			if swings == 0 and p.action_tick in [lands / 3, lands - 3, lands, lands + 4, lands + 9]:
				await _shot("%s_%s_%02d" % [what, way, p.action_tick])
			p.tick_controls(Vector2i.ZERO, to, true, false, false, 1.0 / 60.0)
			await physics_frame
		swings += 1
		await _wait(6)
	var done: bool = _main.world.data.get_value(layer, c) != value
	print("FILM %s %s: %d swings, seen as %s%s" % [what, way, swings, shown.keys(), "" if done and not shown.is_empty() and not shown.has(TallSheet.IDLE) else " bad"])
	_put(WorldData.Layer.WALL, c, Walls.KIND_NONE)
	_put(WorldData.Layer.FLOOR, c, Terrain.GRASS)
	_put(layer, c, was)
	await _wait(30)


func _put(layer: int, c: Vector2i, value: int) -> void:
	if _main.world.data.get_value(layer, c) != value:
		_main.world.apply_edit(EditLog.WorldEdit.new(layer, c, value))


func _shot(what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _main.player.class_id(), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
