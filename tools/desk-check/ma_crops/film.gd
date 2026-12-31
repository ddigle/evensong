extends SceneTree
## A field with every stage of the three herbs (dry, and watered on every other row), the herbs, mushrooms and stones of the open, things dropped, and the walls and
## benches somebody builds, south of the river village. OUT/<ma | was>[_night]_<what>.png
const FIELD: Vector2i = Vector2i(58, 70)
const OPEN: Vector2i = Vector2i(60, 77)
var _main: Main
var _look: String


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	_look = "ma" if MapCam.now.dotted else "was"
	if "--time=night" in OS.get_cmdline_user_args() or "--time=night" in OS.get_cmdline_args():
		_look += "_night"
	var w: GameWorld = _main.world
	var d: WorldData = w.data
	for y: int in range(-2, 12):
		for x: int in range(-3, 10):
			var c: Vector2i = FIELD + Vector2i(x, y)
			if d.get_value(WorldData.Layer.VEGETATION, c) != 0:
				_put(WorldData.Layer.VEGETATION, c, 0)
	for y: int in 4:
		for x: int in 6:
			var c: Vector2i = FIELD + Vector2i(x, y)
			_put(WorldData.Layer.FLOOR, c, Terrain.SOIL)
	for y: int in 4:
		for x: int in 6:
			var kind: int = [1, 2, 3, 1][y]
			var f: Farming.Field = Farming.Field.new(kind, mini(x, 4) if y < 3 else 4, y % 2 == 1, false, x == 5)
			_put(WorldData.Layer.VEGETATION, FIELD + Vector2i(x, y), f.value())
	for i: int in WorldItems.GATHERABLES.size():
		_put(WorldData.Layer.VEGETATION, OPEN + Vector2i(i % 5 * 2 - 4, i / 5 * 2 - 1), i + 1)
	for i: int in 3:
		_put(WorldData.Layer.VEGETATION, OPEN + Vector2i(-6, i), i + 1)
	await _look_at(FIELD + Vector2i(6, 5), "field")
	await _look_at(FIELD + Vector2i(1, 5), "field2")
	await _look_at(OPEN + Vector2i(0, 4), "open")
	for i: int in WorldItems.GATHERABLES.size():
		_put(WorldData.Layer.VEGETATION, OPEN + Vector2i(i % 5 * 2 - 4, i / 5 * 2 - 1), 0)
	var things: Array[StringName] = [&"log", &"stone_block", &"hide_fine", &"meat", &"ore_iron", &"ingot_silver", &"torch", &"potion_healing", &"seed_healing", &"money",
		&"sword_t1", &"bow", &"pickaxe", &"planks", &"hat_t1", &"wild_healing", &"herb_clump", &"mushroom_a", &"boss_relic", &"crystal_fire"]
	for i: int in things.size():
		var drop: WorldData.Drop = WorldData.Drop.new()
		drop.id = 9000 + i
		drop.item = things[i]
		drop.count = 1
		drop.pos = Vector2i((OPEN + Vector2i(i % 5 * 2 - 4, i / 5 * 2 - 2)) * Config.TILE) + Vector2i(8, 8)
		d.drops[drop.id] = drop
		w.items.update_drop(drop.id)
	await _look_at(OPEN + Vector2i(0, 4), "drops")
	await _takes()
	print("EVENSONG_FILM done")
	quit()


func _put(layer: int, c: Vector2i, value: int) -> void:
	_main.world.apply_edit(EditLog.WorldEdit.new(layer, c, value))


func _look_at(c: Vector2i, what: String) -> void:
	var at: Vector2 = Arena.spawn_feet(c)
	print("EVENSONG_FILM %s stands %s" % [what, Arena.terrain_can_stand(_main.world.data, at)])
	_main.player.teleport(at)
	for i: int in 200:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, what])


## Three things fly to him, one after the other.
func _takes() -> void:
	var p: Player = _main.player
	var t: Takes3D = View3D.live.takes
	for side: Vector2 in [Vector2(1, -1), Vector2(1, 1)] as Array[Vector2]:
		p.test_aim = side.normalized() * 60.0
		await _ticks(20)
		for id: StringName in [&"wild_healing", &"seed_healing", &"log"] as Array[StringName]:
			t._throw(id, p.position + side.normalized() * 30.0)
		for i: int in 4:
			await _ticks(7)
			await _still("takes_%d_%d" % [int(side.y), i])


func _ticks(n: int) -> void:
	for i: int in n:
		await physics_frame


func _still(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, what])
