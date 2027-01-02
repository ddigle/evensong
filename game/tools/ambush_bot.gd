extends "res://tools/fight_bot.gd"
## The ambush rooms (Ambush, Config.AMBUSH). Two things to count again after a change:
##   godot --headless --path game --script res://tools/ambush_bot.gd -- [--dungeon=1|2|3] [--order=0|1|2] [--wait=middle|corner] (and fight_bot.gd's flags)
## one player alone who springs it and for the first half minute waits in the middle or in the corner for whom he does not see, then goes looking.
## --order: that wave of the days' (Ambush.order_on), whatever the day. felled= says who felled him.
## Won: the wave is beaten (a seed where none came is left out); and
##   ... -- --sweep [--dungeon=1|2|3] [--seeds=1,2,3,4,5,6,7,8]
## somebody who only stands there while a wave of each comes (the middle, the room's corners, 0 to 5 tiles outside it, far off): who was within 24 px of him
## and had not struck two seconds later, who saw and lost him PACED times and more with no blow between, and who still walks,
## or has nobody and stands outside the room, a minute after he is gone; and
##   ... -- --peek=20,55 [--dungeon=1|2|3] [--seeds=1,2,3,4,5,6,7,8]
## somebody on the ways out of the room who for half a minute is seen so many ticks (0: till one of them sees him) and gone so many: who has nobody
## and stands outside the room a minute later, how many of those gave up (Config.AMBUSH_LOSSES), and how far who is left stands
## from the place it was given; and
##   ... -- --snipe=60,25 [--dungeon=1|2|3] [--seeds=1,2,3,4,5,6,7,8]
## an archer with the first bow, 2 and 4 tiles outside a room whose wave has come to rest, who for a minute shoots so many ticks and is gone so many:
## the waves he hurt, what they lost, how often they struck at him, and the waves he hurt that never touched him.

const DUNGEONS: Dictionary[String, int] = {"1": Config.MAP_DUNGEON, "2": Config.MAP_DUNGEON2, "3": Config.MAP_DUNGEON3}
const BY_PX: float = 24.0
const BY_TICKS: int = 120
const STAND_TICKS: int = 60 * 60
const PACED: int = 5
const LAST_TICKS: int = 15 * 60

const LOOKS_FROM: int = 30 * Config.NET_TICK_RATE
const WAY_FAR: int = 20000  # as hour_bot.gd's: who gave him up can stand past PlayerBot.WAY_TILES (world 29's last), and he never went for him

var dungeon: int = Config.MAP_DUNGEON
var sweep: bool = false
var corner: bool = false
var order: int = -1
var peek: PackedInt32Array = []
var snipe: PackedInt32Array = []
var shut: bool = false


func own_flag(flag: String, value: String) -> bool:
	match flag:
		"--dungeon":
			dungeon = DUNGEONS.get(value, 0)
			return dungeon != 0
		"--wait":
			corner = value == "corner"
			return value in ["middle", "corner"]
		"--order":
			order = value.to_int()
			return value.is_valid_int() and order >= 0 and order < DUNGEONS.values().map(Ambush.orders).max()
		"--sweep":
			sweep = true
			return true
		"--peek":
			peek = _two(value)
			return peek.size() == 2 and peek[0] >= 0 and peek[1] >= 1
		"--snipe":
			snipe = _two(value)
			return snipe.size() == 2 and snipe[0] >= 1 and snipe[1] >= 1
	return false


static func _two(value: String) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for one: String in value.split(",", false):
		if one.is_valid_int():
			out.append(one.to_int())
	return out


func title() -> String:
	return "ambush%d%s@%s" % [dungeon, "" if order < 0 else "." + str(order), "corner" if corner else "middle"]


func map() -> int:
	return dungeon


func set_up(a: Arena, p: Player, _world_seed: int) -> String:
	var why: String = _lacks(a)
	if not why.is_empty():
		return why
	a.spawning = true
	a.ambush.always = order
	p.teleport(Arena.spawn_feet(a.ambush.places[0].floor.get_center()))
	return ""


func _lacks(a: Arena) -> String:
	if a.ambush == null or a.ambush.places.is_empty():
		return "this dungeon has no ambush room"
	return "" if order < Ambush.orders(dungeon) else "its ambushes come in no such order"


func each_tick(a: Arena, bot: PlayerBot) -> void:
	a.spawn_timer = 1  # nobody but the wave
	bot.stay = Arena.spawn_feet(a.ambush.places[0].floor.position if corner else a.ambush.places[0].floor.get_center())
	bot.seeks_from = LOOKS_FROM
	bot.way_tiles = WAY_FAR
	left_out = "no wave came" if a.ambush.sprung == 0 else ""
	bot.fight.note = "blows=%d order=%d felled=%s" % [bot.player().blows_taken, a.ambush.order, bot.player().felled_by]


func won(a: Arena) -> bool:
	return a.ambush.beaten > 0


func _go() -> void:
	if not (sweep or peek or snipe):
		await super()
		return
	for s: String in seeds:
		if shut:
			return
		if not peek.is_empty():
			await _peek(s.to_int())
		elif not snipe.is_empty():
			await _snipe(s.to_int())
		else:
			await _stand(s.to_int())
	if not shut:
		quit(0)


## The world's game, or none: what is to be counted there is not in it.
func _open(c: String, world_seed: int) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--world=AmbushBot", "--no-save", "--seed=%d" % world_seed, "--class=%s" % c,
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_ambush_bot_%d" % OS.get_process_id())] + (["--third-dungeon"] if dungeon == Config.MAP_DUNGEON3 else [])))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	main.travel(dungeon)
	main.player.local_input = false
	var why: String = _lacks(main.arenas[dungeon])
	if not why.is_empty():
		shut = true
		_wrong(why)
		_close(main)
		return null
	return main


func _close(main: Main) -> void:
	root.remove_child(main)
	main.free()


func _stand(world_seed: int) -> void:
	var main: Main = await _open("paladin", world_seed)
	if main == null:
		return
	var a: Arena = main.arenas[dungeon]
	var p: Player = main.player
	var stands: int = 0
	var came: int = 0
	var passed: PackedStringArray = []
	var walking: PackedStringArray = []
	var idle: PackedStringArray = []
	var fro: PackedStringArray = []
	var paced: PackedStringArray = []
	var outside: PackedStringArray = []
	for place: Ambush.Place in a.ambush.places:
		for at: Vector2 in _places(a, place.floor):
			stands += 1
			a.heretics.clear()
			a.elite_rest = 0
			for o: Ambush.Place in a.ambush.places:
				o.rest = 0 if o == place else 99999
			a.ambush.emptied()
			p.vitals.hp = Config.PLAYER_HP_MAX
			p.teleport(Arena.spawn_feet(place.floor.get_center()))
			main.step_combat(PlayerBot.TICK)
			p.teleport(at)
			var spot: String = "%s@%s" % [world_seed, (at / Config.TILE).snapped(Vector2(0.1, 0.1))]
			var all: Array[HereticSim] = []
			var by: Dictionary[int, int] = {}  # the tick it was first beside him, and has not struck since
			var late: Dictionary[int, bool] = {}
			var steps: Dictionary[int, int] = {}  # walked in the last LAST_TICKS, without a blow in them
			var struck: Dictionary[int, bool] = {}
			var had: Dictionary[int, bool] = {}
			var lost: Dictionary[int, int] = {}
			for t: int in STAND_TICKS:
				a.spawn_timer = 1
				p.vitals.hp = Config.PLAYER_HP_MAX
				p.sim_position = at
				main.step_combat(PlayerBot.TICK)
				for h: HereticSim in a.heretics:
					if not all.has(h):
						all.append(h)
					if h.state == HereticSim.State.ATTACK:
						lost[h.id] = 0
					elif had.get(h.id, false) and not h.has_target:
						lost[h.id] = lost.get(h.id, 0) + 1
						if lost[h.id] == PACED:
							paced.append("%s %s" % [spot, h.kind])
					had[h.id] = h.has_target
					if t >= STAND_TICKS - LAST_TICKS:
						steps[h.id] = -STAND_TICKS if h.state == HereticSim.State.ATTACK else steps.get(h.id, 0) + int(h.walking)
					if h.state == HereticSim.State.ATTACK:
						struck[h.id] = true
					elif not by.has(h.id) and h.pos.distance_to(at) <= BY_PX:
						by[h.id] = t
					if by.has(h.id) and not struck.has(h.id) and t - by[h.id] > BY_TICKS:
						late[h.id] = true
			came += all.size()
			for h: HereticSim in all:
				if steps.get(h.id, 0) > LAST_TICKS / 2:
					fro.append("%s %s" % [spot, h.kind])
				if late.has(h.id):
					passed.append("%s %s" % [spot, h.kind])
				elif not struck.has(h.id) and h.alive():
					idle.append("%s %s" % [spot, h.kind])
			# he goes far off, but stays on the map: whoever is left comes to rest
			p.teleport(DungeonGen.arrival_point(a.data))
			var walked: Dictionary[int, int] = {}
			for t: int in 70 * 60:
				a.spawn_timer = 1
				p.vitals.hp = Config.PLAYER_HP_MAX
				main.step_combat(PlayerBot.TICK)
				for h: HereticSim in a.heretics:
					if t >= 60 * 60 and h.walking:
						walked[h.id] = walked.get(h.id, 0) + 1
			for h: HereticSim in a.heretics:
				if h.alive() and not h.has_target and not place.floor.has_point(Aim.feet_cell(h.pos)):
					outside.append("%s %s" % [spot, h.kind])
				if h.alive() and not h.has_target and walked.has(h.id):
					walking.append("%s %s" % [spot, h.kind])
	print("EVENSONG_AMBUSH sweep %s map=%d seed=%d: %d places, %d came; went by without a blow %d %s; never struck %d %s; paced %d %s; to and fro at the end %d %s; still walking %d %s; outside %d %s" % [PlayerBot.seen_as(), dungeon, world_seed, stands,
		came, passed.size(), passed.slice(0, 6), idle.size(), idle.slice(0, 6), paced.size(), paced.slice(0, 6), fro.size(), fro.slice(0, 6), walking.size(), walking.slice(0, 6), outside.size(), outside.slice(0, 6)])
	_close(main)


func _peek(world_seed: int) -> void:
	var main: Main = await _open("paladin", world_seed)
	if main == null:
		return
	var a: Arena = main.arenas[dungeon]
	var p: Player = main.player
	var ps: Array[Player] = [p]
	var rounds: int = 0
	var left: int = 0
	var gave_up: int = 0
	var outside: PackedStringArray = []
	var off: PackedFloat32Array = []
	var kept: float = 0.0
	for place: Ambush.Place in a.ambush.places:
		for spot: int in 4:
			rounds += 1
			a.heretics.clear()
			a.elite_rest = 0
			for o: Ambush.Place in a.ambush.places:
				o.rest = 0 if o == place else 99999
			a.ambush.emptied()
			p.vitals.hp = Config.PLAYER_HP_MAX
			p.sim_position = Arena.spawn_feet(place.floor.get_center())
			a.step(ps)
			var ways: Array[Vector2i] = Ambush._ways_in(a, [] as Array[Player], place.floor, place.floor.get_center(), 60)
			var tired: Dictionary[int, bool] = {}
			var given: Dictionary[int, Vector2i] = {}  # who gives up forgets its place
			var gone: int = 0
			var seen: int = 0
			for t: int in 90 * 60:
				a.spawn_timer = 1
				p.vitals.hp = Config.PLAYER_HP_MAX
				if gone > 0:
					gone -= 1
				elif seen >= peek[0] and (peek[0] > 0 or a.heretics.any(func(h: HereticSim) -> bool: return h.has_target)):
					gone = peek[1]
					seen = 0
				else:
					seen += 1
				p.sim_position = Vector2(-500, -500) if gone > 0 or t >= 30 * 60 else Arena.spawn_feet(ways[(spot * 13 + t / 400) % ways.size()])
				a.step(ps)
				for h: HereticSim in a.ambush.came:
					if h.post.x >= 0 and not given.has(h.id):
						given[h.id] = h.post
					if h.losses >= 2 * Config.AMBUSH_LOSSES:
						tired[h.id] = true
			for h: HereticSim in a.ambush.came:
				if not h.alive():
					continue
				left += 1
				off.append(h.pos.distance_to(WayMap.middle_of(given[h.id])))
				if not tired.has(h.id):
					kept = maxf(kept, off[-1])
				if not h.has_target and not place.floor.has_point(Aim.feet_cell(h.pos)):
					outside.append("%s@%s %s" % [world_seed, Aim.feet_cell(h.pos), h.kind])
					gave_up += int(tired.has(h.id))
	off.sort()
	print("EVENSONG_AMBUSH peek=%d,%d %s map=%d seed=%d: %d rounds, %d left; outside %d (gave up %d) %s; from the places they were given %d px, who did not give up at most %d" % [peek[0], peek[1], PlayerBot.seen_as(), dungeon, world_seed, rounds, left, outside.size(), gave_up,
		outside.slice(0, 6), roundi(off[off.size() / 2]) if not off.is_empty() else 0, roundi(kept)])
	_close(main)


func _snipe(world_seed: int) -> void:
	var main: Main = await _open("archer", world_seed)
	if main == null:
		return
	var a: Arena = main.arenas[dungeon]
	var p: Player = main.player
	for i: int in p.inventory.hotbar_size:
		if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == Combat.class_weapon("archer"):
			p.inventory.select(i)
	var gone: Vector2 = Vector2(-500, -500)
	var waves: int = 0
	var foes: int = 0
	var hurt: int = 0
	var lost: int = 0
	var cost: int = 0
	var attacks: int = 0
	var fell: int = 0
	var free: int = 0
	for place: Ambush.Place in a.ambush.places:
		for off: int in [2, 4]:
			a.heretics.clear()
			a.elite_rest = 0
			for o: Ambush.Place in a.ambush.places:
				o.rest = 0 if o == place else 99999
			a.ambush.emptied()
			for t: int in 45 * 60:  # it comes, finds nobody and settles
				a.spawn_timer = 1
				p.vitals.hp = Config.PLAYER_HP_MAX
				p.sim_position = Arena.spawn_feet(place.floor.get_center()) if t < 2 else gone
				main.step_combat(PlayerBot.TICK)
			var stand: Vector2 = _sees_most(a, place.floor, off)
			waves += 1
			foes += a.ambush.came.size()
			var hp: Dictionary[int, int] = {}
			var was: Dictionary[int, bool] = {}
			for h: HereticSim in a.ambush.came:
				hp[h.id] = h.hp
				was[h.id] = false
			var took: int = 0
			var touched: int = 0
			for t: int in 60 * 60:
				a.spawn_timer = 1
				p.vitals.hp = Config.PLAYER_HP_MAX
				var here: bool = t % (snipe[0] + snipe[1]) < snipe[0]
				p.sim_position = stand if here else gone
				var near: HereticSim = null
				for h: HereticSim in a.ambush.came:
					if here and h.alive() and (near == null or h.pos.distance_to(stand) < near.pos.distance_to(stand)) and Combat.line_clear(a.data, Combat.body_point(stand), Combat.body_point(h.pos)):
						near = h
				p.tick_controls(Vector2i.ZERO, Combat.body_point(near.pos) if near != null else stand + Vector2.RIGHT, true, near != null and t % 6 == 0, near != null, PlayerBot.TICK)
				main.step_combat(PlayerBot.TICK)
				touched += Config.PLAYER_HP_MAX - p.vitals.hp
				for h: HereticSim in a.ambush.came:
					if not hp.has(h.id):
						hp[h.id] = h.hp
						was[h.id] = false
					attacks += int(h.state == HereticSim.State.ATTACK and not was[h.id])
					was[h.id] = h.state == HereticSim.State.ATTACK
					took += maxi(hp[h.id] - h.hp, 0)
					hp[h.id] = h.hp
			fell += a.ambush.came.filter(func(h: HereticSim) -> bool: return not h.alive()).size()
			hurt += int(took > 0)
			lost += took
			cost += touched
			free += int(took > 0 and touched == 0)
	print("EVENSONG_AMBUSH snipe=%d,%d %s map=%d seed=%d: %d waves, %d foes; hurt %d waves, %d hp, %d fell; %d attacks, he lost %d hp; %d waves never touched him" % [snipe[0], snipe[1], PlayerBot.seen_as(), dungeon, world_seed, waves, foes, hurt, lost, fell, attacks, cost, free])
	_close(main)


## Of the tiles `off` steps outside the room the one from which most of who came are seen (then the nearest to them).
static func _sees_most(a: Arena, room: Rect2i, off: int) -> Vector2:
	var steps: Dictionary[Vector2i, int] = {room.get_center(): 0}
	var queue: Array[Vector2i] = [room.get_center()]
	var best: Vector2 = Arena.spawn_feet(room.get_center())
	var most: float = -INF
	var i: int = 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		if steps[c] == off:
			var at: Vector2 = Arena.spawn_feet(c)
			var good: float = 0.0
			for h: HereticSim in a.ambush.came:
				if Combat.line_clear(a.data, Combat.body_point(at), Combat.body_point(h.pos)):
					good += 1.0 - at.distance_to(h.pos) / 10000.0
			if Movement.can_stand(a.data, at) and good > most:
				most = good
				best = at
			continue
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if not steps.has(n) and a.data.in_bounds(n) and not Movement.is_blocked(a.data, n):
				steps[n] = 0 if room.has_point(n) else steps[c] + 1
				queue.append(n)
	return best


## Where he stands: the middle, the corners, on the ways out of the room 0 to 5 tiles off, and gone where he came in.
static func _places(a: Arena, room: Rect2i) -> Array[Vector2]:
	var out: Array[Vector2] = [Arena.spawn_feet(room.get_center())]
	for c: Vector2i in [room.position, Vector2i(room.end.x - 1, room.position.y), Vector2i(room.position.x, room.end.y - 1), room.end - Vector2i.ONE] as Array[Vector2i]:
		if Movement.can_stand(a.data, Arena.spawn_feet(c)):
			out.append(Arena.spawn_feet(c))
	var off: Dictionary[Vector2i, int] = {room.get_center(): -1}
	var queue: Array[Vector2i] = [room.get_center()]
	var had: Dictionary[int, bool] = {}
	var i: int = 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		if off[c] >= 0 and not had.has(off[c]) and Movement.can_stand(a.data, Arena.spawn_feet(c)):
			had[off[c]] = true
			out.append(Arena.spawn_feet(c))
		if off[c] >= 5:
			continue
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if not off.has(n) and a.data.in_bounds(n) and not Movement.is_blocked(a.data, n):
				off[n] = -1 if room.has_point(n) else off[c] + 1
				queue.append(n)
	out.append(DungeonGen.arrival_point(a.data))
	return out
