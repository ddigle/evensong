extends SceneTree
## Films one at an anvil with another beside him, in a session, on both screens at the same time (docs/design/gear.md, BenchWork): the guest makes an iron
## sword, strikes it while it glows and makes his first silver, and the host stands by; then the host does and the guest stands by. On the screen of who
## stands by there are embers on the anvil for each, more of them for the blow and most for the silver, and on the worker's what he always had and no more.
## The guest then brews a poison at the table beside it and stirs it. At night: what is hot lights the ground round it on both screens (Glints3D.heated).
## For list.txt, two lines that start together:
##   script|film.gd|--host=24698 --net-start=1 --time=night --class=paladin --test-no-spawns --test-no-creatures --weather=clear
##   script|film2.gd|--join=127.0.0.1:24698 --class=herbalist --weather=clear
## Pictures, one in EVERY ticks: OUT/<host | client>_<guest | host>works_<made | struck | silver | pot | stirred>_NN.png
const EVERY: int = 4
const PICTURES: int = 14
const WORK: Array[StringName] = [&"sword_t1", &"", &"hat_t2"]  # &"": the blow
const WHAT: Array[String] = ["made", "struck", "silver"]
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _who: String = "host"
var _had: int = 0  # pairs of another's embers till now


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	var anvil: Rect2i = _put_anvil() if _who == "host" else Rect2i()  # before the other comes in: he gets it with the world
	while _main.net.slots().size() < 2:
		await physics_frame
	if _who == "client":
		await _wait(60)
		_main._select_slot(0)  # his window is up: the host waits for this
	if _who == "host":
		var guest: NetMember = _main.net.members[1]
		while guest.player.inventory.selected != 0:
			await physics_frame
		await _wait(120)
		_main.player.teleport(_below(anvil, 1))
		guest.player.teleport(_below(anvil, 0))
		await _wait(60)
		_fill(guest.player)
		guest.inventory_dirty = true
		await _watch("guest")
		await _wait(120)
		_fill(_main.player)
		await _wait(60)
		await _work("host")
	else:
		while _main.player.inventory.count_of(&"ingot_silver") == 0:
			await physics_frame
		await _wait(60)
		await _work("guest")
		await _watch("host")
	await _wait(60)
	quit()


## An anvil by the altar, with room under both its tiles.
func _put_anvil() -> Rect2i:
	var data: WorldData = _main.world.data
	var altar: Vector2i = Aim.feet_cell(_main.world.spawn_point(0))
	for dy: int in range(3, 14):
		for dx: int in range(-9, 6):
			var at: Rect2i = Rect2i(altar + Vector2i(dx, dy), Config.ANVIL_FOOTPRINT)
			if Movement.can_stand(data, _below(at, 0)) and Movement.can_stand(data, _below(at, 1)) and data.get_value(WorldData.Layer.PLACEABLE, at.position) == 0 \
					and data.get_value(WorldData.Layer.PLACEABLE, at.end - Vector2i.ONE) == 0 and _bare(data, _table(at)):
				for x: int in at.size.x:  # as an edit: put into the data alone it is there and not drawn
					_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at.position + Vector2i(x, 0), WorldData.PLACEABLE_ANVIL))
				for x: int in Config.ALCHEMY_FOOTPRINT.x:
					_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, _table(at).position + Vector2i(x, 0), WorldData.PLACEABLE_ALCHEMY))
				return at
	return Rect2i()


## The alchemy table, left of the anvil in its row, a tile between them: both are in reach of who stands below that.
static func _table(anvil: Rect2i) -> Rect2i:
	return Rect2i(anvil.position + Vector2i(-1 - Config.ALCHEMY_FOOTPRINT.x, 0), Config.ALCHEMY_FOOTPRINT)


static func _bare(data: WorldData, rect: Rect2i) -> bool:
	return range(rect.size.x).all(func(x: int) -> bool: return data.get_value(WorldData.Layer.PLACEABLE, rect.position + Vector2i(x, 0)) == 0 \
		and Movement.can_stand(data, Arena.spawn_feet(rect.position + Vector2i(x, 0))))


static func _below(rect: Rect2i, i: int) -> Vector2:
	return Arena.spawn_feet(Vector2i(rect.position.x - 1 + 3 * i, rect.end.y))  # one on each side of it


static func _fill(p: Player) -> void:
	p.inventory.clear()
	for id: StringName in [&"ingot_iron", &"planks", &"ingot_silver"] as Array[StringName]:
		p.inventory.add(id, 20)
	p.inventory.add(Crafting.HERB_OF[&"potion_poison"], 4, ItemDB.Grade.COMMON)
	p.inventory.changed.emit()


## His own work: the three, and pictures of each.
func _work(name: String) -> void:
	_main.player.test_aim = Vector2(0, -16)
	_main.open_crafting(Crafting.station_of_kind_near(_main.world.data, _main.player.sim_position, Crafting.ANVIL))
	await _wait(10)
	for i: int in WORK.size():
		if WORK[i].is_empty():
			await _wait(4)
		else:
			_main.hud.crafting.selected = _main.hud.crafting.recipes.find(Crafting.recipe(WORK[i]))
		_main.craft_row(_main.hud.crafting.selected)
		# The blow comes while it glows, so the first has only as many pictures as fit before it.
		await _film("%sworks_%s" % [name, WHAT[i]], (Config.HAMMER_FROM_TICKS + 6) / EVERY if i == 0 else PICTURES)
		if i > 0:
			await _wait(BenchWork.GAP_TICKS)
	_main.close_crafting()
	if name != "guest":
		return
	_main.open_crafting(Crafting.station_of_kind_near(_main.world.data, _main.player.sim_position, Crafting.ALCHEMY))
	await _wait(10)
	_main.hud.crafting.selected = _main.hud.crafting.recipes.find(Crafting.recipe(&"potion_poison_common"))
	_main.craft_row(_main.hud.crafting.selected)
	await _film("guestworks_pot", (Config.HAMMER_FROM_TICKS + 6) / EVERY)
	_main.craft_row(_main.hud.crafting.selected)
	await _film("guestworks_stirred", PICTURES)
	_main.close_crafting()


## The other's, as it shows here.
func _watch(name: String) -> void:
	for i: int in WORK.size():
		var did: int = [BenchWork.Did.HEATED, BenchWork.Did.STRUCK, BenchWork.Did.FIRST][i]
		while not _arena().bursts.any(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.WORKED and roundi(b.radius) == did):
			await physics_frame
		await _film("%sworks_%s" % [name, WHAT[i]], 6 if i == 0 else PICTURES)
	for did: int in [BenchWork.Did.SIMMERS_POISON, BenchWork.Did.STIRRED_POISON] if name == "guest" else []:
		while not _arena().bursts.any(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.WORKED and roundi(b.radius) == did):
			await physics_frame
		await _film("%sworks_%s" % [name, "pot" if did == BenchWork.Did.SIMMERS_POISON else "stirred"], 6 if did == BenchWork.Did.SIMMERS_POISON else PICTURES)


func _arena() -> Arena:
	return _main.net.host.arenas[Config.MAP_SURFACE] if _who == "host" else _main.net.client.combat.arena


func _film(what: String, n: int) -> void:
	var lit: float = 0.0
	for i: int in n:
		if not _blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s_%02d.png" % [_out, _who, what, i])
		if View3D.live != null and not View3D.live.glints.others.is_empty():
			lit = maxf(lit, View3D.live.glints.others[-1].lamp.light_energy)
		await _wait(EVERY)
	var pairs: int = Feel._live.played.get(&"forged", 0) if Feel._live != null else -1
	print("WORK %s %s: %d pairs of another's embers, his light %.2f, bag %s" % [_who, what, pairs - _had, lit, _main.player.inventory.describe().left(90)])
	_had = pairs


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
