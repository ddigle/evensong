extends SceneTree
## Films a guest's third blow and his dash through a knife (docs/design/combat.md "세션에 붙이는 차례", 조각 3), on both screens. For list.txt, two
## lines that start together:
##   script|film.gd|--host=24657 --net-start=1 --class=cleric --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24657 --class=paladin --weather=clear --bot=wait:99999
## Pictures, OUT/<host | client>_<third | slip | won>_<ticks since it showed there>.png: the sword's third (its light a small one, the foe thrown back),
## the pale spark and the word over the guest, the numbers of a won fight. Written at the end (together/film.gd).
const AGES: PackedInt32Array = [2, 6, 12, 20, 32]
## Ticks before the blow lands that the guest dashes, as he sees it (earlier, and he is out of its reach).
const BEFORE: int = 4
const ROOM: Rect2i = Rect2i(-4, -4, 12, 9)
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
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	await _wait(120)
	var him: Player = _main.player
	for slot: int in _main.net.slots():
		if _main.net.members[slot].player.class_id() == "paladin":
			him = _main.net.members[slot].player
	if _who == "host":
		him.teleport(_meadow(him.data))
		_main.player.teleport(him.sim_position + Vector2(0, 40))
	await _wait(60)
	await _third(him)
	await _wait(200)
	await _slip(him)
	await _wait(60)
	await _win(him)
	print("FILM %s done" % _who)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(60)
	quit()


## The guest strikes a foe that stands still, and is whole again each time, till the third blow shows.
func _third(him: Player) -> void:
	var h: HereticSim = null
	if _who == "host":
		h = _main.arena_here().spawn_heretic(him.sim_position + Vector2(18, 0))
		h.stun_ticks = 600
	else:
		await _wait(30)
		var weapon: int = 0
		for i: int in him.inventory.hotbar_size:
			var s: ItemStack = him.inventory.stack_at(i)
			if s != null and Gear.base(s.id) == Combat.class_weapon("paladin"):
				weapon = i + 1
		_main.net.bots.bot.parse("select:%d;fight:240;wait:99999" % weapon)
	var seen: bool = false
	var hp: int = h.hp if h != null else 0
	for i: int in 400:
		if h != null:
			h.hp = hp
		seen = seen or _main.arena_here().bursts.any(func(b: Arena.Burst) -> bool: return b.blow)
		if not seen:
			await physics_frame
	await _shots("third" if seen else "third_missing")
	if _who == "host":
		_main.arena_here().heretics.clear()
	else:
		_main.net.bots.bot.parse("wait:99999")


## A knife comes at him and he dashes through it.
func _slip(him: Player) -> void:
	var a: Arena = _main.arena_here()
	var missed: int = _slips()
	if _who == "host":
		a.spawn_heretic(him.sim_position + Vector2(-14, 0))
	var pressed: bool = false
	for i: int in 900:
		if _slips() > missed:
			break
		for h: HereticSim in _main.arena_here().heretics:
			if _who == "client" and not pressed and h.state == HereticSim.State.ATTACK and h.state_ticks >= Config.HERETIC_TELEGRAPH_TICKS - BEFORE:
				pressed = true
				_main.net.bots.bot.parse("dash:1,0;wait:99999")
		await physics_frame
	await _shots("slip" if _slips() > missed else "slip_missing")


## Both go down to the leader, who falls after a few of the guest's blows: each window says its own numbers (Hud.record_now).
func _win(him: Player) -> void:
	if _who == "host":
		var host: SessionHost = _main.net.host
		for slot: int in _main.net.slots():
			host.move_to_map(_main.net.members[slot], Config.MAP_DUNGEON)
		await _wait(60)
		var f: BossFight = host.boss_fight()
		for slot: int in _main.net.slots():
			var p: Player = _main.net.members[slot].player
			p.teleport(Arena.spawn_feet(f.room.home_tile + Vector2i(-2 if p == him else 2, 2)))
		f.wake(host.players_on(Config.MAP_DUNGEON))
		for blow: int in 6:
			for slot: int in _main.net.slots():
				_main.net.members[slot].player.vitals.hp = Config.PLAYER_HP_MAX
			f.hit(20 if blow < 5 else f.sim.hp, him.get_instance_id())
			await _wait(30)
	for i: int in 1200:
		if _main.hud.record_now().is_empty():
			await physics_frame
	print("FILM %s says %s" % [_who, _main.hud.record_now()])
	await _shots("won")


## How many were dashed through as this machine knows it.
func _slips() -> int:
	return _main.arena_here().stat("near_misses") if _who == "host" else _main.net.client.combat.skill_events.get("near_miss", 0)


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


func _shots(what: String) -> void:
	var from: int = Engine.get_physics_frames()
	print("FILM %s %s" % [_who, what])
	for age: int in AGES:
		while Engine.get_physics_frames() < from + age:
			await physics_frame
		if not _blind:
			await RenderingServer.frame_post_draw
			_kept["%s_%s_%02d" % [_who, what, age]] = root.get_texture().get_image()
