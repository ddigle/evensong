extends SceneTree
## A third dungeon's weapon puts out the fire nearest to who strikes (docs/design/gear-third.md 1, Arena._quell), on both screens: the guest with his sword and then the
## host with his bow. Each has two fires by his feet, a heretic's nearer and one of the demon's: the first blow puts the heretic's out, the second leaves the
## demon's low. For list.txt, two lines that start together.
## Pictures: OUT/<host | client>_<sword | bow>_<before | first | second>_<ticks since it was seen struck there>.png; `_missing`: nothing was.
const AGES: PackedInt32Array = [1, 5, 10, 18, 30]
const ROOM: Rect2i = Rect2i(-5, -5, 13, 11)
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _kept: Dictionary[String, Image] = {}
var _foe: HereticSim = null
var _seen: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	if _who == "client":
		await _wait(60)
		_main.net.bots.bot.parse("select:1;wait:99999")  # his window is up: the host waits for this
	var him: Player = null
	for slot: int in _main.net.slots():
		if _main.net.members[slot] != _main.net.local:
			him = _main.net.members[slot].player
	var guest: Player = him if _who == "host" else _main.player
	var host: Player = _main.player if _who == "host" else him
	if _who == "host":
		while guest.inventory.selected != 0:
			await physics_frame
		await _wait(60)
		guest.teleport(_meadow(guest.data))
		host.teleport(guest.sim_position + Vector2(0, 64))
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.inventory.slots[Config.START_WEAPON_SLOT] = ItemStack.new(StringName(String(Combat.class_weapon(m.player.class_id())) + "_t3"), 1, 0)
			m.player.inventory.changed.emit()
			m.inventory_dirty = true
	while not String(_main.player.inventory.slots[Config.START_WEAPON_SLOT].id).ends_with("_t3"):
		await physics_frame
	_main.net.bots.bot.parse("select:%d;wait:99999" % (Config.START_WEAPON_SLOT + 1))
	while guest.inventory.selected != Config.START_WEAPON_SLOT or host.inventory.selected != Config.START_WEAPON_SLOT:
		if _who == "client" and guest.inventory.selected == Config.START_WEAPON_SLOT:
			break  # he is not told what the other holds
		await physics_frame
	await _wait(90)
	await _round("sword", guest, 20.0)
	await _round("bow", host, 64.0)
	print("FILM %s done" % _who)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(60)
	quit()


## Two fires by `who`, whose foe stands `off` px to the right, and two blows of his.
func _round(name: String, who: Player, off: float) -> void:
	if _who == "host":
		var a: Arena = _main.arena_here()
		_foe = a.spawn_heretic(who.sim_position + Vector2(off, 0), HereticSim.KNIFE)
		_foe.hp = 10000
		_foe.stun_ticks = 2000
		await _wait(60)
		a._lay_fire(who.sim_position + Vector2(-30, 8), 0)
		a._lay_fire(who.sim_position + Vector2(-4, -46), 0, 480, 22.0, 30, true)
	while _main.arena_here().fires.size() < 2:
		await physics_frame
	await _wait(12)
	await _shot("%s_before" % name)
	for blow: String in ["first", "second"] as Array[String]:
		var before: int = _struck()
		if _who == "host":
			_foe.pos = who.sim_position + Vector2(off, 0)
		await _wait(4)
		if who == _main.player:
			_main.net.bots.bot.parse("aim:%d,-6;use:2;wait:40;aim:off;wait:99999" % roundi(off))
		for i: int in 90 if who == _main.player else 600:  # the other window may be slower
			if _struck() > before:
				break
			await physics_frame
		var what: String = "%s_%s%s" % [name, blow, "" if _struck() > before else "_missing"]
		var age: int = 0
		for at: int in AGES:
			await _wait(at - age)
			age = at
			await _shot("%s_%02d" % [what, at])
		print("FILM %s %s: %d fires, %d low" % [_who, what, _main.arena_here().fires.size(),
			_main.arena_here().fires.filter(func(f: Arena.Fire) -> bool: return f.quelled).size()])
	if _who == "host":
		_main.arena_here().heretics.erase(_foe)
		_main.arena_here().clear_boss_fires()
	while not _main.arena_here().fires.is_empty():
		await physics_frame
	await _wait(60)


## The last fire seen struck here (its burst's id).
func _struck() -> int:
	var last: int = 0
	for b: Arena.Burst in _main.arena_here().bursts:
		if b.kind == Arena.BurstKind.FIRE_OUT:
			last = maxi(last, b.id)
	_seen = maxi(_seen, last)
	return _seen


## Open ground out of the light (third/film.gd).
static func _meadow(d: WorldData) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				var c: Vector2i = mid + Vector2i(x, y)
				if _open(d, Rect2i(c + ROOM.position, ROOM.size)):
					return Arena.spawn_feet(c)
	return Arena.spawn_feet(mid)


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(name: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept["%s_%s" % [_who, name]] = root.get_texture().get_image()
