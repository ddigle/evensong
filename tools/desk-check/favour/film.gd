extends SceneTree
## Films a villager's request handed over in a session, on the host's screen and on a guest's at the same time. For list.txt, two lines that start together:
##   script|film.gd|--host=24657 --net-start=1 --class=paladin --village=oak --seed=8 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24657 --class=archer --weather=clear --bot=wait:99999
## First the guest brings the farmer his things (who waters the garden), then the host the smith's, whose request the guest had heard too.
## Pictures: OUT/<host | guest>_<villager>_<ticks since it was served here>.png, written once the turn is over.
const AT: PackedInt32Array = [2, 10, 18, 26, 34, 44, 60, 90]
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2 or _main.folk == null or _main.visit == null:
		await physics_frame
	await _wait(120)
	if _who == "host":
		_main.raise_village(true)
		await _wait(30)
		_place(&"farmer", _guest(), _main.net.local)
	await _turn(&"farmer", "guest")
	await _wait(120)
	if _who == "host":
		_place(&"smith", _main.net.local, _guest())
	await _turn(&"smith", "host")
	print("FILM %s done day=%d served=%s silver=%d" % [_who, _main.world_progress().day, _main.world_progress().served, Shop.money_in(_main.player.inventory)])
	await _wait(60)
	quit()


func _guest() -> NetMember:
	for slot: int in _main.net.slots():
		if _main.net.members[slot] != _main.net.local:
			return _main.net.members[slot]
	return null


## `giver` beside villager `id` with what it wants in his bag, `other` two tiles further off; the garden sown and dry for the farmer.
func _place(id: StringName, giver: NetMember, other: NetMember) -> void:
	var d: WorldData = _main.world.data
	var r: VillagerTalk.Request = _main.visit.open_request(id, _main.world_progress())
	giver.player.inventory.add(r.item, r.count)
	giver.inventory_dirty = true
	var at: Vector2 = Vector2.INF
	for v: VillagerView in _main.folk.views:
		if v.id == id:
			at = v.position
	var spots: Array[Vector2] = []
	for off: Vector2 in [Vector2(20, 0), Vector2(-20, 0), Vector2(0, 20), Vector2(-20, 24), Vector2(20, 24), Vector2(0, 40)] as Array[Vector2]:
		var c: Vector2i = Aim.feet_cell(at + off)
		if d.in_bounds(c) and d.blocked_grid()[c.y * d.size.x + c.x] == 0:
			spots.append(at + off)
	giver.player.teleport(spots[0])
	other.player.teleport(spots[-1])
	if id == &"farmer":
		for soil: Vector2i in VillageFavour._garden(d):
			_main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, soil, Farming.Field.new(1, 1).value()), Config.MAP_SURFACE, true)


## The turn of villager `id`, whom `who` brings his things; here filmed from when it is served.
func _turn(id: StringName, who: String) -> void:
	await _wait(60)
	var p: WorldProgress = _main.world_progress()
	if _who == who or id == &"smith":
		_main.talk_to(id)  # it tells what it wants
	await _wait(150)
	var money: int = Shop.money_in(_main.player.inventory)
	if _who == who:
		_main.talk_to(id)
	for i: int in 400:
		if p.served.has(id):
			break
		await physics_frame
	if not p.served.has(id):
		print("FILM %s: %s was not served" % [_who, id])
		return
	var kept: Dictionary[String, Image] = {}
	var age: int = 0
	for at: int in AT:
		while age < at:
			await physics_frame
			age += 1
		if not _blind:
			await RenderingServer.frame_post_draw
			kept["%s_%s_%02d" % [_who, id, at]] = root.get_texture().get_image()
	var wet: int = VillageFavour._garden(_main.world.data).filter(func(c: Vector2i) -> bool: return Farming.field_at(_main.world.data, c) != null and Farming.field_at(_main.world.data, c).wet).size()
	print("FILM %s: %s served, silver %+d, wet plots %d, notes %s" % [_who, id, Shop.money_in(_main.player.inventory) - money, wet, _main.hud._note_texts])
	for name: String in kept:
		kept[name].save_png("%s/%s.png" % [_out, name])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
