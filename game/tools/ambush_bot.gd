extends SceneTree
## The ambush rooms (Ambush, Config.AMBUSH), the real game offline, nothing written. Two things to count again after a change:
##   godot --headless --path game --script res://tools/ambush_bot.gd -- [--dungeon=1|2] [--classes=paladin,archer] [--gears=basic,iron,silver] [--seeds=1,2,3,4]
##         [--wait=middle|corner]
## one player alone who springs it, goes at the nearest and swings, and never dodges, drinks or uses a skill (a person does better),
## with nobody in sight back in the middle or in the corner it chose: lived or not; and
##   ... -- --sweep [--dungeon=1|2] [--seeds=1,2,3,4,5,6,7,8]
## somebody who only stands there while a wave of each comes (the middle, the room's corners, 0 to 5 tiles outside it, far off): who was within 24 px of him
## and had not struck two seconds later, who saw and lost him PACED times and more with no blow between, and who still walks,
## or has nobody and stands outside the room, a minute after he is gone; and
##   ... -- --peek=20,55 [--dungeon=1|2] [--seeds=1,2,3,4,5,6,7,8]
## somebody on the ways out of the room who for half a minute is seen so many ticks (0: till one of them sees him) and gone so many: who has nobody
## and stands outside the room a minute later, how many of those gave up (Config.AMBUSH_LOSSES), and how far who is left stands
## from the place it was given; and
##   ... -- --snipe=60,25 [--dungeon=1|2] [--seeds=1,2,3,4,5,6,7,8]
## an archer with the first bow, 2 and 4 tiles outside a room whose wave has come to rest, who for a minute shoots so many ticks and is gone so many:
## the waves he hurt, what they lost, how often they struck at him, and the waves he hurt that never touched him.

const TICK: float = 1.0 / 60.0
const BY_PX: float = 24.0
const BY_TICKS: int = 120
const STAND_TICKS: int = 60 * 60
const PACED: int = 5
const LAST_TICKS: int = 15 * 60

var map: int = Config.MAP_DUNGEON
var classes: PackedStringArray = Config.CLASSES.duplicate()
var gears: PackedStringArray = ["basic", "iron"]
var seeds: PackedStringArray = ["1", "2", "3", "4"]
var sweep: bool = false
var corner: bool = false
var peek: PackedInt32Array = []
var snipe: PackedInt32Array = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: PackedStringArray = arg.get_slice("=", 1).split(",", false)
		match arg.get_slice("=", 0):
			"--dungeon":
				if not value in [PackedStringArray(["1"]), PackedStringArray(["2"])]:
					_wrong("%s: 1 or 2" % arg)
					return
				map = Config.MAP_DUNGEON2 if value == PackedStringArray(["2"]) else Config.MAP_DUNGEON
			"--classes":
				classes = value
			"--gears":
				gears = value
			"--seeds":
				seeds = value
			"--wait":
				if not value in [PackedStringArray(["middle"]), PackedStringArray(["corner"])]:
					_wrong("%s: middle or corner" % arg)
					return
				corner = value == PackedStringArray(["corner"])
			"--sweep":
				sweep = true
			"--peek":
				if value.size() != 2 or not value[0].is_valid_int() or not value[1].is_valid_int() or value[0].to_int() < 0 or value[1].to_int() < 1:
					_wrong("%s: ticks seen and ticks gone" % arg)
					return
				peek = [value[0].to_int(), value[1].to_int()]
			"--snipe":
				if value.size() != 2 or not value[0].is_valid_int() or not value[1].is_valid_int() or value[0].to_int() < 1 or value[1].to_int() < 1:
					_wrong("%s: ticks shooting and ticks gone" % arg)
					return
				snipe = [value[0].to_int(), value[1].to_int()]
			_:
				_wrong("there is no %s" % arg)
				return
	if classes.is_empty() or gears.is_empty() or seeds.is_empty():
		_wrong("--classes, --gears and --seeds need one or more")
		return
	for c: String in classes:
		if not c in Config.CLASSES:
			_wrong("--classes=%s is not one of %s" % [c, ", ".join(Config.CLASSES)])
			return
	for gear: String in gears:
		if gear != "basic" and not Config.READY_GEAR.has(gear):
			_wrong("--gears=%s is not one of basic, %s" % [gear, ", ".join(Config.READY_GEAR.keys())])
			return
	for text: String in seeds:
		if not text.is_valid_int():
			_wrong("--seeds=%s: whole numbers" % text)
			return
	_go.call_deferred()


func _wrong(why: String) -> void:
	push_error("ambush_bot: " + why)
	quit(2)


func _go() -> void:
	if not peek.is_empty():
		for s: String in seeds:
			await _peek(s.to_int())
	elif not snipe.is_empty():
		for s: String in seeds:
			await _snipe(s.to_int())
	elif sweep:
		for s: String in seeds:
			await _stand(s.to_int())
	else:
		for gear: String in gears:
			for c: String in classes:
				var out: PackedStringArray = []
				for s: String in seeds:
					out.append(await _fight(c, gear, s.to_int()))
				print("EVENSONG_AMBUSH map=%d %s %s %s: %s" % [map, "corner" if corner else "middle", gear, c, " | ".join(out)])
	quit(0)


func _open(c: String, world_seed: int) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--world=AmbushBot", "--no-save", "--seed=%d" % world_seed, "--class=%s" % c,
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_ambush_bot_%d" % OS.get_process_id())]))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	main.travel(map)
	main.player.local_input = false
	return main


func _close(main: Main) -> void:
	root.remove_child(main)
	main.free()


func _fight(c: String, gear: String, world_seed: int) -> String:
	var main: Main = await _open(c, world_seed)
	var p: Player = main.player
	if gear != "basic":
		Main.ready_kit(p, gear)
	else:
		for i: int in p.inventory.hotbar_size:
			if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == Combat.class_weapon(c):
				p.inventory.select(i)
	var a: Arena = main.arenas[map]
	a.heretics.clear()
	a.elite_rest = 0
	var middle: Vector2 = Arena.spawn_feet(a.ambush.places[0].floor.get_center())
	p.teleport(middle)
	var stand: Vector2 = Arena.spawn_feet(a.ambush.places[0].floor.position) if corner else middle
	var t: int = 0
	var way: PackedVector2Array = []
	while p.vitals.alive() and t < 90 * 60 and a.ambush.beaten == 0:
		a.spawn_timer = 1  # nobody but the wave
		var near: HereticSim = null
		for h: HereticSim in a.heretics:
			if h.alive() and (near == null or h.pos.distance_to(p.sim_position) < near.pos.distance_to(p.sim_position)):
				near = h
		var go: Vector2i = Vector2i.ZERO
		var hit: bool = false
		var aim: Vector2 = middle
		if near != null:
			aim = Combat.body_point(near.pos)
			var v: Vector2 = near.pos - p.sim_position
			var sees: bool = Combat.line_clear(a.data, Combat.body_point(p.sim_position), aim)
			hit = sees and v.length() <= (150.0 if c == "archer" else 18.0)
			if sees and not hit:
				go = Vector2i(int(signf(v.x)) if absf(v.x) > 4 else 0, int(signf(v.y)) if absf(v.y) > 4 else 0)
			elif not sees and t > 30 * 60:  # it waits in the room at first, then looks for who does not come
				if t % 20 == 0 or way.is_empty():
					var to: Vector2i = Aim.feet_cell(near.pos)
					way = Movement.way_to(a.data, p.sim_position, func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == to, 900)
				go = Movement.along(way, p.sim_position)
			elif not sees and p.sim_position.distance_to(stand) > 6.0:
				go = Vector2i((stand - p.sim_position).sign())
		elif t > 2 and p.sim_position.distance_to(stand) > 6.0:
			go = Vector2i((stand - p.sim_position).sign())
		p.tick_controls(go, aim, true, hit and t % 6 == 0, hit, TICK)
		main.step_combat(TICK)
		t += 1
	var out: String = "%s %ds hp=%d" % ["down" if not p.vitals.alive() else ("lived" if a.ambush.beaten > 0 else "late"), t / 60, p.vitals.hp]
	_close(main)
	return out


func _stand(world_seed: int) -> void:
	var main: Main = await _open("paladin", world_seed)
	var a: Arena = main.arenas[map]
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
			main.step_combat(TICK)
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
				main.step_combat(TICK)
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
				main.step_combat(TICK)
				for h: HereticSim in a.heretics:
					if t >= 60 * 60 and h.walking:
						walked[h.id] = walked.get(h.id, 0) + 1
			for h: HereticSim in a.heretics:
				if h.alive() and not h.has_target and not place.floor.has_point(Aim.feet_cell(h.pos)):
					outside.append("%s %s" % [spot, h.kind])
				if h.alive() and not h.has_target and walked.has(h.id):
					walking.append("%s %s" % [spot, h.kind])
	print("EVENSONG_AMBUSH sweep map=%d seed=%d: %d places, %d came; went by without a blow %d %s; never struck %d %s; paced %d %s; to and fro at the end %d %s; still walking %d %s; outside %d %s" % [map, world_seed, stands,
		came, passed.size(), passed.slice(0, 6), idle.size(), idle.slice(0, 6), paced.size(), paced.slice(0, 6), fro.size(), fro.slice(0, 6), walking.size(), walking.slice(0, 6), outside.size(), outside.slice(0, 6)])
	_close(main)


func _peek(world_seed: int) -> void:
	var main: Main = await _open("paladin", world_seed)
	var a: Arena = main.arenas[map]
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
	print("EVENSONG_AMBUSH peek=%d,%d map=%d seed=%d: %d rounds, %d left; outside %d (gave up %d) %s; from the places they were given %d px, who did not give up at most %d" % [peek[0], peek[1], map, world_seed, rounds, left, outside.size(), gave_up,
		outside.slice(0, 6), roundi(off[off.size() / 2]) if not off.is_empty() else 0, roundi(kept)])
	_close(main)


func _snipe(world_seed: int) -> void:
	var main: Main = await _open("archer", world_seed)
	var a: Arena = main.arenas[map]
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
				main.step_combat(TICK)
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
				p.tick_controls(Vector2i.ZERO, Combat.body_point(near.pos) if near != null else stand + Vector2.RIGHT, true, near != null and t % 6 == 0, near != null, TICK)
				main.step_combat(TICK)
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
	print("EVENSONG_AMBUSH snipe=%d,%d map=%d seed=%d: %d waves, %d foes; hurt %d waves, %d hp, %d fell; %d attacks, he lost %d hp; %d waves never touched him" % [snipe[0], snipe[1], map, world_seed, waves, foes, hurt, lost, fell, attacks, cost, free])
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
