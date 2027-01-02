extends SceneTree
## Films a friend's gear in a session, on both screens at the same time (docs/design/gear.md, BenchWork): the guest puts ice and fire on at the circle with
## the host beside him, then a hit breaks what he wears; then the host does and the guest stands by. On the screen of who stands by, the colour flies up over the
## circle and lights the ground, and bits fly off him whose armour broke; on his own screen there is what he always had and no more.
## For list.txt, two lines that start together. Pictures, one in EVERY ticks: OUT/<host | client>_<guest | host>s_<ice | fire | broke>_NN.png
const EVERY: int = 3
const PICTURES: int = 10
const WHAT: Array[String] = ["ice", "fire"]
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _who: String = "host"
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	var circle: Rect2i = _put_circle() if _who == "host" else Rect2i()  # before the other comes in: he gets it with the world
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
		_main.player.teleport(_below(circle, 1))
		guest.player.teleport(_below(circle, 0))
		await _wait(60)
		_fill(guest.player)
		guest.inventory_dirty = true
		await _watch("guest")
		await _break("guest", guest.player)
		_fill(_main.player)
		await _wait(60)
		await _work("host")
		await _break("host", _main.player)
	else:
		while _main.player.inventory.count_of(&"crystal_ice") == 0:
			await physics_frame
		await _wait(60)
		await _work("guest")
		await _break("guest", null)
		await _watch("host")
		await _break("host", null)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(60)
	quit()


func _put_circle() -> Rect2i:
	var data: WorldData = _main.world.data
	var altar: Vector2i = Aim.feet_cell(_main.world.spawn_point(0))
	for dy: int in range(3, 14):
		for dx: int in range(-9, 10):
			var at: Rect2i = Rect2i(altar + Vector2i(dx, dy), Config.MAGIC_CIRCLE_FOOTPRINT)
			if Movement.can_stand(data, _below(at, 0)) and Movement.can_stand(data, _below(at, 1)) and data.get_value(WorldData.Layer.PLACEABLE, at.position) == 0 \
					and data.get_value(WorldData.Layer.PLACEABLE, at.end - Vector2i.ONE) == 0:
				data.put_placeable(at, WorldData.PLACEABLE_CIRCLE)
				return at
	return Rect2i()


static func _below(rect: Rect2i, i: int) -> Vector2:
	return Arena.spawn_feet(Vector2i(rect.position.x - 1 + 3 * i, rect.end.y))  # one on each side of it


static func _weapon(p: Player, on: String = "") -> StringName:
	return StringName(String(Combat.class_weapon(p.class_id())) + "_t1" + on)


static func _fill(p: Player) -> void:
	p.inventory.clear()
	p.inventory.add(&"crystal_ice", 20)
	p.inventory.add(&"crystal_fire", 20)
	p.inventory.add(_weapon(p), 1)
	p.inventory.armor = ItemStack.new(&"armor_t1", 1, 0)
	p.inventory.seen[&"armor_t1"] = true
	p.inventory.changed.emit()


## His own work at the circle, and pictures of each.
func _work(name: String) -> void:
	_main.player.test_aim = Vector2(0, -16)
	_main.open_crafting(Crafting.station_near(_main.world.data, _main.player.sim_position))
	await _wait(10)
	for i: int in WHAT.size():
		_main.hud.crafting.selected = _main.hud.crafting.recipes.find(Crafting.recipe(_weapon(_main.player, "_ice") if i == 0 else &"armor_t1_fire"))
		_main.craft_row(_main.hud.crafting.selected)
		await _film("%ss_%s" % [name, WHAT[i]])
		await _wait(BenchWork.GAP_TICKS)
	_main.close_crafting()


## The other's, as it shows here.
func _watch(name: String) -> void:
	for i: int in WHAT.size():
		await _told(BenchWork.Did.ICE if i == 0 else BenchWork.Did.FIRE)
		await _film("%ss_%s" % [name, WHAT[i]])


## A hit breaks the armour of `who` (the host's machine gives it; null: seen on the other).
func _break(name: String, who: Player) -> void:
	if who != null:
		await _wait(150)
		who.inventory.armor.durability = 1
		who.take_hit(3, true)
	await _told(BenchWork.Did.BROKE)
	await _film("%ss_broke" % name)


func _told(did: int) -> void:
	while not _arena().bursts.any(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.WORKED and roundi(b.radius) == did):
		await physics_frame


func _arena() -> Arena:
	return _main.net.host.arenas[Config.MAP_SURFACE] if _who == "host" else _main.net.client.combat.arena


func _film(what: String) -> void:
	for i: int in PICTURES:
		if not _blind:
			await RenderingServer.frame_post_draw
			_kept["%s_%s_%02d" % [_who, what, i]] = root.get_texture().get_image()
		await _wait(EVERY)
	var played: Dictionary = Feel._live.played if Feel._live != null else {}
	print("GEAR %s %s: another's light %d, another's break %d, bag %s" % [_who, what, played.get(&"enchanted", 0), played.get(&"other_broke", 0),
		_main.player.inventory.describe().left(90)])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
