extends "res://tests/base_test.gd"
## R83 (사람이 정함 12-15): the decisions' rules that no other test file holds. Every stone counts, the cleric's start faith, the night's
## wander and the day's leaving, half a stack into and out of a chest, Hangul save names and their files, the dungeon's body light. (Fine
## herbs for the plain potion: test_crafting; the boss's clock: test_boss; the client's drop: test_world_items; the Hangul name on the wire:
## test_net; the menu's Hangul character: test_menu.)


func run() -> Array[String]:
	_check_stones()
	_check_start_faith()
	_check_night_wander()
	_check_day_leaving()
	_check_half_stacks()
	_check_hangul_names()
	_check_body_light()
	return failures


func _player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = add_node(Player.new()) as Player
	p.setup(d, class_id, at)
	return p


static func _open(size: Vector2i = Vector2i(60, 40)) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_SURFACE
	return d


static func _arena(d: WorldData, hour: String) -> Arena:
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.kinds_on = true
	a.spawning = false
	var clock: DayClock = DayClock.new()
	clock.pin(hour)
	a.day = clock
	return a


func _check_stones() -> void:
	var axe: Crafting.Recipe = null
	for r: Crafting.Recipe in Crafting.recipes():
		if r.output == &"axe":
			axe = r
	var inv: Inventory = Inventory.new()
	inv.add(&"stone_mossy", 1)
	inv.add(&"stone_mould", 1)
	check(axe != null and Crafting.refusal(axe, "paladin", inv).is_empty(), "the mossy and the mouldy stone make an axe")
	var mixed: Inventory = Inventory.new()
	mixed.add(&"stone_mossy", 2)
	mixed.add(&"stone_a", 1)
	check(Crafting.craft(axe, "paladin", mixed).ok() and mixed.count_of(&"stone_a") == 0 and mixed.count_of(&"stone_mossy") == 1,
		"the plain stone goes first (the others sell)")


func _check_start_faith() -> void:
	var d: WorldData = _open()
	check_eq(_player(d, "cleric", Vector2(100, 100)).skills.resource, Config.CLERIC_START_FAITH, "a cleric starts with one prayer's faith")
	check_eq(_player(d, "paladin", Vector2(140, 100)).skills.resource, 0, "nobody else starts with a meter")
	check(Config.CLERIC_START_FAITH >= Config.PRAYER_FAITH_COST, "enough for the first prayer")


func _check_night_wander() -> void:
	var d: WorldData = _open()
	var far: Array[Player] = [_player(d, "paladin", Vector2(900, 600))]
	var night: Arena = _arena(d, "night")
	var h: HereticSim = night.spawn_heretic(Vector2(200, 200))
	var moved: float = 0.0
	var farthest: float = 0.0
	for t: int in Config.HERETIC_NIGHT_WANDER_LEG_TICKS * 3:
		var was: Vector2 = h.pos
		night.step(far)
		moved += was.distance_to(h.pos)
		farthest = maxf(farthest, h.pos.distance_to(h.home))
	check(moved > 16.0, "at night a heretic with nobody near wanders (%.0f px walked)" % moved)
	check(farthest <= Config.HERETIC_NIGHT_WANDER_PX[1] + 2.0, "round its home (%.0f px at most)" % farthest)
	var day_d: WorldData = _open()
	var day: Arena = _arena(day_d, "day")
	var k: HereticSim = day.spawn_heretic(Vector2(200, 200))
	var far_by_day: Array[Player] = [_player(day_d, "paladin", Vector2(900, 600))]
	for t: int in 120:
		day.step(far_by_day)
	check_eq(k.pos, Vector2(200, 200), "by day it stands")


func _check_day_leaving() -> void:
	var d: WorldData = _open(Vector2i(160, 60))
	var a: Arena = _arena(d, "day")
	var p: Player = _player(d, "paladin", Vector2(100, 100))
	var near: HereticSim = a.spawn_heretic(Vector2(160, 100))
	# held at the map's edge, his picture ends 1280 px from it in the widest window
	var edge: HereticSim = a.spawn_heretic(Vector2(1270, 100), HereticSim.KNIFE, true)
	var elite: HereticSim = a.spawn_heretic(Vector2(1290, 100), HereticSim.KNIFE, true)
	for i: int in a.cap() + 2:
		a.spawn_heretic(Vector2(1400 + 8 * i, 800))
	var over: int = a.alive_heretics() - a.cap()
	var gone: int = a.leave_by_day([p] as Array[Player])
	check_eq(gone, over, "by day the night's extra ones leave down to the cap")
	check_eq(a.alive_heretics(), a.cap(), "the cap is left")
	var ids: Array[int] = []
	for h: HereticSim in a.heretics:
		ids.append(h.id)
	check(ids.has(near.id) and ids.has(edge.id), "not one a player's picture may show (it would vanish on screen)")
	check(not ids.has(elite.id), "an elite goes first")
	var night: Arena = _arena(_open(Vector2i(80, 60)), "night")
	for i: int in night.cap() + 2:
		night.spawn_heretic(Vector2(600 + 8 * i, 800))
	check_eq(night.leave_by_day([p] as Array[Player]), 0, "nobody leaves at night")


func _check_half_stacks() -> void:
	var chest: WorldData.Chest = WorldData.Chest.new()
	var inv: Inventory = Inventory.new()
	inv.add(&"log", 7)
	var slot: int = 0  # the first free slot
	var m: Storage.Moved = Storage.store(chest, inv, slot, true)
	check(m.ok() and m.count == 4 and inv.count_of(&"log") == 3, "Shift-click: half of 7 into the chest (rounded up)")
	var back: Storage.Moved = Storage.take(chest, inv, 0, true)
	check(back.ok() and back.count == 2 and inv.count_of(&"log") == 5, "and half of 4 back")
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	f.op = NetProtocol.Op.CHEST
	f.cell = Vector2i(3, 4)
	f.slot = 2
	f.chest_take = true
	f.chest_half = true
	var g: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	g.op = NetProtocol.Op.CHEST
	g.cell = Vector2i(3, 4)
	g.slot = 2
	g.chest_take = true
	check(not f.same_request(g), "a half move is another request")


func _check_hangul_names() -> void:
	check_eq(SaveStore.name_refusal("안나"), "", "a Hangul name")
	check_eq(SaveStore.name_refusal("안나_2"), "", "with a digit and _")
	check(not SaveStore.name_refusal("ㅋㅋ").is_empty(), "lone jamo are no syllables")
	check(not SaveStore.name_refusal("안 나").is_empty(), "no space")
	var stem: String = SaveStore.file_stem("안나")
	check(stem.begins_with(SaveStore.UNICODE_STEM) and stem.is_valid_filename(), "its file stem is plain ASCII: %s" % stem)
	check_eq(SaveStore.name_of_stem(stem), "안나", "and names it back")
	check_eq(SaveStore.file_stem("anna"), "anna", "an ASCII name is its own stem")
	check_eq(SaveStore.name_of_stem("~zz"), "", "a stem that is no hex names nothing")
	check_eq(SaveStore.name_from_utf8(PackedByteArray([0xE0, 0x80])), "", "a cut-off sequence reads as nothing")
	var root: String = "user://r83_names"
	var store: SaveStore = SaveStore.new(root)
	DirAccess.make_dir_recursive_absolute(store.characters_dir())
	var file: FileAccess = FileAccess.open(store.character_path("안나"), FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	check(store.character_names().has("안나"), "the folder lists it by its name: %s" % str(store.character_names()))
	DirAccess.remove_absolute(store.character_path("안나"))
	DirAccess.remove_absolute(store.characters_dir())
	DirAccess.remove_absolute(root)


func _check_body_light() -> void:
	var surface: WorldData = _open()
	var dungeon: WorldData = _open()
	dungeon.map_id = Config.MAP_DUNGEON
	var up: Player = _player(surface, "miner", Vector2(100, 100))
	var below: Player = _player(dungeon, "miner", Vector2(100, 100))
	check(not up.body_light.enabled, "no body light on the surface")
	check(below.body_light.enabled and below.body_light.range_item_cull_mask == Config.LIGHT_LAYER_ACTORS,
		"in the dungeon a faint light on the bodies only")
