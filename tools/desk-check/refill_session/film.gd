extends SceneTree
## Films two at one chest who take out what they take along (docs/design/gear.md, "늘 챙기던 만큼"), on the host's screen and on a client's at the same time:
## the client goes down into the dungeon with his potions and torches and up again, then both press the key for the same five potions, of which each wants
## three. For list.txt, two lines that start together:
##   script|film.gd|--host=24677 --net-start=1 --class=miner --test-no-spawns --test-no-creatures --weather=clear
##   script|film2.gd|--join=127.0.0.1:24677 --class=paladin --weather=clear
## Pictures: OUT/<host | client>_refill_<before | after>.png
const HEAL: StringName = &"potion_healing"
const TORCH: StringName = &"torch"
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	var data: WorldData = _main.world.data
	var chest: Rect2i = Rect2i()
	if _who == "host":  # before the other comes in: he gets it with the world
		var altar: Vector2i = Aim.feet_cell(_main.world.spawn_point(0))
		for dy: int in range(2, 12):
			for dx: int in range(-8, 9):
				var rect: Rect2i = Rect2i(altar + Vector2i(dx, dy), Config.CHEST_FOOTPRINT)
				if chest.has_area() or not Movement.can_stand(data, _below(rect, 0)) or not Movement.can_stand(data, _below(rect, 1)):
					continue
				if data.get_value(WorldData.Layer.PLACEABLE, rect.position) == 0 \
						and data.get_value(WorldData.Layer.PLACEABLE, rect.end - Vector2i.ONE) == 0:
					data.put_placeable(rect, WorldData.PLACEABLE_CHEST)
					chest = rect
		data.chest_at(chest.position).slots[0] = ItemStack.new(HEAL, 5, ItemDB.Grade.COMMON)
		data.chest_at(chest.position).slots[1] = ItemStack.new(TORCH, 20, 0)
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(240)
	if _who == "host":
		await _host(chest)
	else:
		await _client()
	quit()


static func _below(rect: Rect2i, i: int) -> Vector2:
	return Arena.spawn_feet(Vector2i(rect.position.x + i, rect.end.y))


func _host(chest: Rect2i) -> void:
	var m: NetMember = _main.net.members[1]
	var me: Player = _main.player
	_bag(m.player, 4, 3)
	m.inventory_dirty = true
	m.player.teleport(DungeonGen.arrival_below(SurfaceGen.entrance_rect(_main.world.data)))
	while m.map_id == Config.MAP_SURFACE:
		await physics_frame
	while m.map_id != Config.MAP_SURFACE:
		await physics_frame
	_bag(me, 4, 3)
	me.teleport(DungeonGen.arrival_below(SurfaceGen.entrance_rect(_main.world.data)))
	await _down_and_up()
	_bag(me, 1, 0)
	_bag(m.player, 1, 0)
	m.inventory_dirty = true
	me.teleport(_below(chest, 0))
	m.player.teleport(_below(chest, 1))
	await _wait(90)
	await _press(chest)
	await _wait(60)
	print("REFILL host: he %s | client %s | chest %s" % [me.inventory.describe(), m.player.inventory.describe(), _main.world.data.chest_at(chest.position).slots.slice(0, 2).map(
		func(s: ItemStack) -> int: return s.count if s != null else 0)])


func _client() -> void:
	var me: Player = _main.player
	while me.inventory.count_of(HEAL) != 4:
		await physics_frame
	await _down_and_up()
	while me.inventory.count_of(HEAL) != 1:
		await physics_frame
	await _wait(80)
	var data: WorldData = _main.world.data
	for key: Vector2i in data.chests:
		if data.chests[key].slots[1] != null and data.chests[key].slots[1].id == TORCH:
			await _press(data.footprint_at(key))
	await _wait(400)
	print("REFILL client: %d trips" % _main.hud.chest.loadout.trips.size())


## F at the entrance and at the stairs, as he presses it (no --bot in list.txt: one would hold the aim).
func _down_and_up() -> void:
	_main.player.test_aim = Vector2(0, -16)
	for way: int in [Config.MAP_DUNGEON, Config.MAP_SURFACE]:
		await _wait(60)
		_main.pick_up()
		while _main.current_map != way:
			await physics_frame
		print("REFILL %s on map %d, %d trips, takes along %s" % [_who, way, _main.hud.chest.loadout.trips.size(), _main.hud.chest.loadout.wanted()])


## Opens the chest, a picture, the key, a picture.
func _press(chest: Rect2i) -> void:
	_main.open_chest(chest)
	await _shot("before", 40, "open=%s fills=%s" % [_main.chest_open(), _main._fills_now()])
	await _wait(30)
	_main.hud._note_texts.clear()
	_main.chest_stow()
	var said: String = ""
	for i: int in 60:
		await physics_frame
		if said.is_empty() and not _main.hud._note_texts.is_empty():
			said = str(_main.hud._note_texts)
			break
	await _shot("after", 24, said)


static func _bag(p: Player, potions: int, torches: int) -> void:
	p.inventory.clear()
	p.inventory.slots[2] = ItemStack.new(HEAL, potions, ItemDB.Grade.COMMON)
	p.inventory.slots[3] = ItemStack.new(TORCH, torches, 0) if torches > 0 else null
	p.inventory.changed.emit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int, said: String) -> void:
	await _wait(after)
	print("REFILL %s %s: %s" % [_who, what, said])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_refill_%s.png" % [_out, _who, what])
