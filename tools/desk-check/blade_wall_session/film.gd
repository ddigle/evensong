extends SceneTree
## Two before one wall: the guest strikes it, the host watches; then the host strikes, the guest watches; last the guest at a foe that stands before it, and nothing
## comes off the wall. For list.txt, two lines that start together. On the striker's screen the bits, the small light and the whole sound, on the other's the bits
## and half the sound (BladeWall).
## Pictures, OUT/<host | client>_<guest | host | foe>_<before | 2 | 5 | 9>.png, the last three so many ticks after it was shown there. The words: how many each has
## shown of his own and of the other's.
const AGES: PackedInt32Array = [2, 5, 9]
const ROOM: Rect2i = Rect2i(-4, -4, 9, 9)
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	await _wait(120)
	var him: Player = null
	for slot: int in _main.net.slots():
		if _main.net.members[slot] != _main.net.local:
			him = _main.net.members[slot].player
	var guest: Player = him if _who == "host" else _main.player
	var host: Player = _main.player if _who == "host" else him
	if _who == "host":
		var c: Vector2i = _meadow(guest.data)
		for y: int in range(-1, 3):
			_main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c + Vector2i(1, y), Walls.pack(Walls.KIND_STONE, 0)), Config.MAP_SURFACE, true)
		guest.teleport(Arena.spawn_feet(c))
		host.teleport(Arena.spawn_feet(c + Vector2i(0, 2)))
	_main.net.bots.bot.parse("select:%d;wait:99999" % (Config.START_WEAPON_SLOT + 1))
	await _wait(150)
	await _strike("guest", guest)
	await _strike("host", host)
	var foe: HereticSim = null
	if _who == "host":
		foe = _main.arena_here().spawn_heretic(guest.sim_position + Vector2(8, 10))
		foe.stun_ticks = 6000
	await _wait(60)
	await _strike("foe", guest)
	print("FILM %s done bad=%d" % [_who, _main.net.bad_messages])
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(120 if _who == "host" else 30)
	quit()


func _strike(name: String, who: Player) -> void:
	var b: BladeWall = (_main._combat_view_of(_main.current_map) if _who == "host" else _main.net.client.combat_view).blade
	var before: Array[int] = [b.shown, b.others]
	await _shot(name, "before")
	if who == _main.player:
		_main.net.bots.bot.parse("aim:40,-8;use:2;aim:off;wait:99999")
	for i: int in 90:
		if b.shown + b.others > before[0] + before[1]:
			break
		await physics_frame
	var seen: bool = b.shown + b.others > before[0] + before[1]
	print("FILM %s sees %s strike: own %d, another's %d, at %s" % [_who, name, b.shown - before[0], b.others - before[1], b.at if seen else Vector2.INF])
	var gone: int = 0
	for age: int in AGES if seen else PackedInt32Array([1]):
		await _wait(age - gone)
		gone = age
		await _shot(name, str(age))
	await _wait(120)


func _shot(name: String, what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept["%s_%s_%s" % [_who, name, what]] = root.get_texture().get_image()


## A tile with open ground round it, out of the light (swat_session/film.gd).
static func _meadow(d: WorldData) -> Vector2i:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				if _open(d, Rect2i(mid + Vector2i(x, y) + ROOM.position, ROOM.size)):
					return mid + Vector2i(x, y)
	return mid


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
