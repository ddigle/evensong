extends SceneTree
## Films the first hour's words: the anvil's line with the merchant's price, what sells when his silver is first short, where a lamp is made, the
## better weapon before the leader, what would have helped once up again from a fall at his (_potions: with some, the leader's line), and in the first dungeon an ore wall met without a
## pickaxe (a blow, F). For list.txt:
##   script|film.gd|--bot=wait:1 --map=new --seed=8 --time=9000 --test-no-spawns --test-no-creatures
## Pictures: OUT/words_<village>_<iron | short | lamp | weapon | fell | blow | f>.png
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).bot == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(90)
	var inv: Inventory = _main.player.inventory
	inv.seen[Crafting.WORKBENCH] = true
	var ground: WorldData = _main.world.data
	var shop: Vector2i = Merchant.tile_of(ground)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, shop + Vector2i(3, 2), WorldData.PLACEABLE_WORKBENCH))
	_main.player.teleport(Arena.spawn_feet(shop + Vector2i(0, 1)))
	_main.camera.follow()
	await _wait(Main.STATIONS_LOOK_TICKS + 30)
	await _shot("iron")
	_main.open_shop(shop)
	await _wait(20)
	for i: int in Shop.offers().size():
		if Shop.offers()[i].item == &"ore_iron":
			_main.shop_buy(i)
	await _wait(20)
	await _shot("short")
	_main.close_shop()
	_main.hud._note_until.fill(1)
	_main._note_lantern_how()
	await _wait(30)
	await _shot("lamp")
	inv.seen[Crafting.ANVIL] = true
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, shop + Vector2i(5, 2), WorldData.PLACEABLE_ANVIL))
	_main.hud._note_until.fill(1)
	await _wait(Main.STATIONS_LOOK_TICKS + 30)
	await _shot("weapon")
	_main._leader_lack = Main.lacks(inv)
	_main._leader_fell = true
	await _wait(30)
	await _shot("fell")
	inv.add(&"sword_t1", 1)
	inv.add(&"potion_healing", 1)
	_main.hud._note_until.fill(1)
	_main._leader_lack = &"armor_t1"
	_main._leader_fell = true
	await _wait(30)
	await _shot("potions")
	_main.travel(Config.MAP_DUNGEON)
	await _wait(60)
	var d: WorldData = _main.player.data
	var ores: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			if Walls.ore_at(d, Vector2i(x, y)) == Walls.ORE_COPPER:
				ores.append(Vector2i(x, y))
	var plan: Array[Vector2i] = _copper(d, ores)
	if plan.is_empty():
		print("FILM no copper to be walked to")
		quit(1)
		return
	var stand: Vector2i = plan[0]
	var wall: Vector2i = plan[1]
	_main.player.teleport((Vector2(stand) + Vector2(0.5, 0.5)) * Config.TILE)
	_main.camera.follow()
	await _wait(60)
	_main.bot.parse("select:%d;aimat:%d,%d;use:40" % [Config.START_WEAPON_SLOT + 1, wall.x, wall.y])  # blows at the wall
	for i: int in 200:
		if _main.hud.refused_now().is_empty():
			await physics_frame
	await _wait(6)
	await _shot("blow")
	_main.hud._refused_until = 0
	await _wait(30)
	_main.bot.parse("aimat:%d,%d;pick" % [wall.x, wall.y])
	await _wait(20)
	await _shot("f")
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var name: String = "words_%s_%s" % [str(Village.Kind.keys()[Village.kind_of(_main.world.data)]).to_lower(), what]
	print("FILM %s: goal=%s | refused=%s | notes=%s" % [name, " ".join(_main.hud.next_step), _main.hud.refused_now(), " | ".join(_main.hud._note_texts)])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])


## [where to stand, the wall] of the nearest copper that can be walked to (tools/soak.gd is not in an exported build).
func _copper(d: WorldData, ores: Array[Vector2i]) -> Array[Vector2i]:
	var queue: Array[Vector2i] = [Aim.feet_cell(_main.player.sim_position)]
	var seen: Dictionary[Vector2i, bool] = {queue[0]: true}
	var i: int = 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for step: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + step
			if ores.has(n):
				return [c, n]
			if seen.has(n) or not d.in_bounds(n) or not Movement.can_stand(d, (Vector2(n) + Vector2(0.5, 0.5)) * Config.TILE):
				continue
			seen[n] = true
			queue.append(n)
	return []
