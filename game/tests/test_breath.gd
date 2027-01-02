extends "res://tests/base_test.gd"
## The breath of the second dungeon's saint (Breath; docs/design/foes.md, 다음 발굴): where its pools come up and where never, what one costs, what stills it, and what a
## guest, the ears and the solo game's player are told of it.

const B := preload("res://tests/test_boss.gd")
const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const AT: Vector2i = Vector2i(55, 40)  # far from the saint's room

var _nodes: Array[Node] = []
var _under: int = 0


func run() -> Array[String]:
	for wide: bool in [false, true]:
		for s: int in [1, 2, 3]:
			_check_dungeon(s, wide)
	_check_harm()
	_check_first()
	_check_quiet()
	_check_fights()
	_check_saint()
	_check_guest()
	_check_great_days()
	_check_great()
	_check_great_beside()
	_check_great_way()
	_check_great_walking()
	_check_great_strolling()
	_check_great_digging()
	_check_great_many()
	_check_great_guest()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "paladin", at)
	_nodes.append(p)
	return p


## Open floor of the second dungeon, tainted in `taint`, with the breath alone in it.
static func _field(taint: Rect2i) -> Arena:
	var d: WorldData = WorldData.new(Vector2i(80, 60))
	d.map_id = Config.MAP_DUNGEON2
	d.world_seed = 1
	d.progress = WorldProgress.new()
	_taint(d, taint, 1)
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.threat_on = true
	a.spawning = true
	a.boss = BossFight.new()
	a.boss.setup_saint_with(a, B.test_room(), 1)
	a.breath = Breath.new()
	return a


static func _taint(d: WorldData, cells: Rect2i, value: int) -> void:
	for y: int in range(cells.position.y, cells.end.y):
		for x: int in range(cells.position.x, cells.end.x):
			d.set_value(WorldData.Layer.CORRUPTION, Vector2i(x, y), value)


static func _round(c: Vector2i, r: int) -> Rect2i:
	return Rect2i(c - Vector2i(r, r), Vector2i(2 * r + 1, 2 * r + 1))


## Steps `a` with nobody sent, until it breathed once more (at most `most` ticks). Returns the ticks.
static func _till_breath(a: Arena, players: Array[Player], most: int = 2 * Config.BREATH_EVERY_TICKS) -> int:
	var was: int = a.breath.drawn
	for t: int in most:
		if a.breath.drawn > was:
			return t
		_tick(a, players)
	return most


static func _tick(a: Arena, players: Array[Player]) -> void:
	a.now += 1  # the host's own part
	a.spawn_timer = 0
	a.step(players)


static func _breaths(a: Arena) -> Array[Arena.Fire]:
	return a.pools.filter(func(pool: Arena.Fire) -> bool: return pool.rise > 0)


## A generated dungeon: every circle lies whole on open tainted floor, in his sight, apart from the others.
func _check_dungeon(s: int, wide: bool) -> void:
	_under = 0
	var at_all: DungeonSet = DungeonSet.WIDE if wide else DungeonSet.OLD
	var d: WorldData = DungeonGen.build(s, at_all.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.breath = Breath.new()
	var what: String = "seed %d%s" % [s, " wide" if wide else ""]
	var p: Player = _player(d, Vector2.ZERO)
	var ps: Array[Player] = [p]
	var seen: int = 0
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if (x + y * 3) % 11 != 0 or not Movement.can_stand(d, Breath.middle(c)):
				continue
			p.teleport(Breath.middle(c))
			var own: Array[Vector2] = a.breath.places(a, ps)
			seen += int(not own.is_empty())
			var ok: bool = own.size() <= Config.BREATH_SPOTS
			for i: int in own.size():
				var spot: Vector2i = Aim.feet_cell(own[i])
				ok = ok and Purify.is_corrupted(d, spot) and own[i].distance_to(p.sim_position) <= Config.BREATH_REACH_PX and not a.kept_quiet(own[i])
				for step: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
					ok = ok and not Movement.is_blocked(d, spot + step)
				for j: int in i:
					ok = ok and own[i].distance_to(own[j]) >= Config.BREATH_APART_PX
			if not check(ok, "%s: from %s it comes up at %s" % [what, c, own]) or not _check_great_at(a, p, "%s: %s" % [what, c]):
				return
	check(seen > 5, "%s: tainted floor comes into view (%d places)" % [what, seen])
	check(_under > 5, "%s: a great circle comes up round him, too (%d places)" % [what, _under])


## Standing in one to its end, with nothing on, costs him no more than one potion gives back; while it comes up, nothing.
func _check_harm() -> void:
	var a: Arena = _field(_round(AT, 8))
	var p: Player = _player(a.data, Breath.middle(AT))
	var ps: Array[Player] = [p]
	a.breath._saw[p.get_instance_id()] = true
	_till_breath(a, ps)
	check(_breaths(a).any(func(pool: Arena.Fire) -> bool: return pool.pos == Breath.middle(AT)), "one comes up under who stands on tainted floor")
	check(_breaths(a).size() > 1 and _breaths(a).size() <= Config.BREATH_SPOTS, "and some round him: %d" % _breaths(a).size())
	for t: int in Config.BREATH_RISE_TICKS - 2:
		_tick(a, ps)
	check(_breaths(a).all(func(pool: Arena.Fire) -> bool: return pool.rising() and pool.risen() == 1.0) and p.vitals.hp == Config.PLAYER_HP_MAX, "it comes up for a second and hurts nobody")
	for t: int in Config.BREATH_LIES_TICKS + 1:
		_tick(a, ps)
	var lost: int = Config.PLAYER_HP_MAX - p.vitals.hp
	check(a.pools.is_empty() and a.stat("pool_hits") > 0, "it lies, and is gone")
	check(lost > 0 and lost <= Config.POTION_HEAL_HP[1], "to its end it cost him %d, a potion gives %d" % [lost, Config.POTION_HEAL_HP[1]])
	check_eq(Config.BREATH_RISE_TICKS + Config.BREATH_LIES_TICKS - 1 + _till_breath(a, ps), Config.BREATH_EVERY_TICKS, "the next comes when it is due")


## The first he sees is beside him, never where he stands, and waits for him to be off the tainted floor.
func _check_first() -> void:
	var a: Arena = _field(_round(AT, 5))
	var p: Player = _player(a.data, Breath.middle(AT))
	var ps: Array[Player] = [p]
	check_eq(_till_breath(a, ps, Config.BREATH_EVERY_TICKS), Config.BREATH_EVERY_TICKS, "none while he has never seen one and stands on tainted floor")
	p.teleport(Breath.middle(AT + Vector2i(-7, 0)))
	check(_till_breath(a, ps) <= Breath.LOOK_TICKS + 1 and not _breaths(a).is_empty(), "off it he sees one at once")
	check(_breaths(a).all(func(pool: Arena.Fire) -> bool: return pool.pos.distance_to(p.sim_position) > pool.radius + Config.TILE), "not at his feet")
	p.teleport(Breath.middle(AT))
	_till_breath(a, ps)
	check(_breaths(a).any(func(pool: Arena.Fire) -> bool: return pool.pos == Breath.middle(AT)), "the next may come up under him")
	var friend: Player = _player(a.data, Breath.middle(AT + Vector2i(2, 0)))
	ps.append(friend)
	_till_breath(a, ps)
	check(not _breaths(a).is_empty() and _breaths(a).all(func(pool: Arena.Fire) -> bool: return pool.age > 3 or pool.pos.distance_to(friend.sim_position) > pool.radius + Config.TILE),
		"nor at the feet of a friend who has seen none")


## Cleansed floor lies still, and with nobody or no tainted floor in view it waits. Its places are its own: the arena's stream goes on as without it.
func _check_quiet() -> void:
	var a: Arena = _field(_round(AT, 8))
	var p: Player = _player(a.data, Breath.middle(AT))
	var ps: Array[Player] = [p]
	a.breath._saw[p.get_instance_id()] = true
	var stream: int = a.rng.state
	_taint(a.data, _round(AT, 3), 0)
	_till_breath(a, ps)
	check(not _breaths(a).is_empty() and _breaths(a).all(func(pool: Arena.Fire) -> bool: return not _round(AT, 3).has_point(Aim.feet_cell(pool.pos))), "none on the floor he cleansed")
	check_eq(a.rng.state, stream, "it draws nothing from the arena's stream")
	_taint(a.data, _round(AT, 8), 0)
	check_eq(_till_breath(a, ps), 2 * Config.BREATH_EVERY_TICKS, "all of it cleansed: it is still")
	_taint(a.data, _round(AT, 8), 1)
	a.spawning = false
	check_eq(_till_breath(a, ps), 2 * Config.BREATH_EVERY_TICKS, "nor where nothing comes by itself (--test-no-spawns)")
	a.spawning = true
	check(_till_breath(a, ps) <= Breath.LOOK_TICKS + 1, "and it goes on")
	var n: int = a.stat("pools_cleansed")
	var on: Array[Vector2i] = [Aim.feet_cell(_breaths(a)[0].pos)]
	check_eq(a.cleanse_pools(_breaths(a)[0].pos, 200.0), 0, "a circle still filling up is a warning: a holy burst leaves it")
	check(a.after_purify(on, 0).x > 0 and a.stat("pools_cleansed") > n, "it goes with the ground it is on")
	for t: int in Config.BREATH_RISE_TICKS:
		_tick(a, ps)
	check(a.cleanse_pools(_breaths(a)[0].pos, 200.0) > 0 and Purify.is_corrupted(a.data, AT), "once it lies there it goes like any other pool, its ground tainted as before")
	_check_light()


## Safe light keeps it off: one that never came up was not seen.
func _check_light() -> void:
	var a: Arena = _field(_round(AT, 5))
	var p: Player = _player(a.data, Breath.middle(AT + Vector2i(-7, 0)))
	var ps: Array[Player] = [p]
	var dark: Array[Vector2] = a.breath.places(a, ps)
	a.safe = SafeZone.new(Breath.middle(AT), 9.0 * Config.TILE)
	check(not dark.is_empty() and a.breath.places(a, ps).is_empty() and dark.all(func(spot: Vector2) -> bool: return a.in_light(spot)), "none in safe light")
	check(_till_breath(a, ps, 60) == 60 and a.breath._saw.is_empty(), "and he has seen none")


func _check_fights() -> void:
	var a: Arena = _field(_round(AT, 12))
	var p: Player = _player(a.data, Breath.middle(AT))
	var friend: Player = _player(a.data, Breath.middle(AT + Vector2i(9, 0)))
	var ps: Array[Player] = [p, friend]
	for one: Player in ps:
		a.breath._saw[one.get_instance_id()] = true
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(-Config.BREATH_FIGHT_PX + 8.0, 0.0), HereticSim.KNIFE, false)
	h.state = HereticSim.State.IDLE
	check(not Breath.in_fight(a, p) and not a.breath.places(a, ps).is_empty(), "one who has seen nobody is no fight")
	h.state = HereticSim.State.CHASE
	check(Breath.in_fight(a, p) and not Breath.in_fight(a, friend), "one after him is")
	var at: Array[Vector2] = a.breath.places(a, ps)
	check(not at.is_empty() and at.all(func(spot: Vector2) -> bool: return spot.distance_to(p.sim_position) > Config.BREATH_REACH_PX), "none near who fights, his friend sees one")
	h.pos = friend.sim_position
	check(a.breath.places(a, ps).is_empty(), "both in a fight: none")
	h.hp = 0
	h.state = HereticSim.State.DEAD
	p.vitals.life = Vitals.Life.DOWN
	at = a.breath.places(a, ps)
	check(not at.is_empty() and at.all(func(spot: Vector2) -> bool: return spot.distance_to(p.sim_position) > Config.BREATH_REACH_PX), "none round who is down")
	p.vitals.life = Vitals.Life.ALIVE
	a.ambush = Ambush.new()
	a.ambush.waiting.append(HereticSim.HOUND)
	var was: int = a.breath.wait
	a.breath.step(a, ps)
	check_eq(a.breath.wait, was, "it holds while an ambush is under way")


## The saint awake: what lies is gone, the floor is the fight's; dead, it breathes no more.
func _check_saint() -> void:
	var a: Arena = _field(_round(AT, 8))
	var p: Player = _player(a.data, Breath.middle(AT))
	var ps: Array[Player] = [p]
	a.breath._saw[p.get_instance_id()] = true
	_till_breath(a, ps)
	a.add_pool(p.sim_position, 22.0, 600, 30, 1)
	a.logging = true
	a.shot_events.clear()
	var lay: int = _breaths(a).size()
	a.boss.wake(ps)
	a.breath.step(a, ps)
	check(lay > 0 and _breaths(a).is_empty() and a.pools.size() == 1, "it wakes: its breath's pools are gone, a bloated one's lies on")
	check_eq(a.shot_events.filter(func(e: NetProtocol.ShotEvent) -> bool: return e.kind == NetProtocol.ShotEvent.Kind.GROUND_END).size(), lay, "and the guests are told")
	for t: int in Config.BREATH_EVERY_TICKS * 2:
		a.breath.step(a, ps)
	check(_breaths(a).is_empty(), "it does not breathe awake")
	var b: Arena = _field(_round(AT, 8))
	b.data.progress.boss2_defeated = true
	b.breath._saw[p.get_instance_id()] = true
	check_eq(_till_breath(b, ps), 2 * Config.BREATH_EVERY_TICKS, "dead, it never breathes again")


## A guest has the same circle and the same pool at every tick, also one who came late.
func _check_guest() -> void:
	var a: Arena = _field(_round(AT, 8))
	var p: Player = _player(a.data, Breath.middle(AT))
	var ps: Array[Player] = [p]
	a.breath._saw[p.get_instance_id()] = true
	a.logging = true
	_till_breath(a, ps)
	var told: Array[NetProtocol.ShotEvent] = []
	for e: NetProtocol.ShotEvent in a.shot_events:
		if e.kind == NetProtocol.ShotEvent.Kind.GROUND:
			told.append(e)
	var read: Dictionary = {}
	check_eq(told.size(), _breaths(a).size(), "each is told")
	for e: NetProtocol.ShotEvent in told:
		var sent: Array[NetProtocol.ShotEvent] = [e]
		var got: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON2, sent))
		if not check(got.ok and got.events.size() == 1 and got.events[0].sub == NetProtocol.Ground.BREATH, "as a breath's"):
			return
		var g: NetCombat.GroundTrack = NetCombat.GroundTrack.new()
		g.id = got.events[0].id
		g.sub = got.events[0].sub
		g.tick = got.events[0].tick
		g.pos = got.events[0].pos
		g.radius = got.events[0].radius
		g.ticks = got.events[0].ticks
		read[g.id] = g
	for t: int in Config.BREATH_RISE_TICKS + Config.BREATH_LIES_TICKS - 2:
		for pool: Arena.Fire in _breaths(a):
			var g: NetCombat.GroundTrack = read[pool.id]
			var there: Arena.Fire = g.at(a.now)
			if not check(there.age == pool.age and there.rise == pool.rise and there.ticks == pool.ticks and there.rising() == pool.rising() and there.risen() == pool.risen(),
					"tick %d: a guest has it at %d of %d, the host at %d of %d" % [t, there.age, there.ticks, pool.age, pool.ticks]):
				return
		_tick(a, ps)
	check(not _breaths(a).is_empty(), "to its last ticks")
	check(a.foe_snapshot_events(a.now).any(func(e: NetProtocol.ShotEvent) -> bool: return e.kind == NetProtocol.ShotEvent.Kind.GROUND and e.sub == NetProtocol.Ground.BREATH),
		"one who comes later is told too")


# --- one great circle (Breath.great_on) ------------------------------------------------------------------------------------------------------

const LATE: int = 24  # so many ticks after it began to fill he goes: slower than most see and press


## The world's days of it: two and two, so that they meet both of the roaming pack's.
func _check_great_days() -> void:
	var first: Dictionary[int, bool] = {}
	for world: int in range(1, 41):
		var on: Array[bool] = []
		var with_pack: Dictionary[String, bool] = {}
		for day: int in range(4, 12):
			var p: WorldProgress = WorldProgress.new()
			p.day = day
			on.append(Breath.great_on(world, p))
			if day < 8:
				with_pack["%s%s" % [on[-1], Roamers.drives_on(world, p)]] = true
		if not check(on.slice(0, 4).count(true) == 2 and on.slice(0, 4) == on.slice(4) and with_pack.size() == 4, "world %d: its days %s" % [world, on]):
			return
		first[on.find(true) + 4 * int(on[3] and on[0])] = true
	check(first.size() > 2, "another two in another world")
	check(not Breath.great_on(1, null), "none where no day is told")


## The field on a day of it, and who has seen one before (`seen`).
func _great_field(taint: Rect2i, at: Vector2, seen: bool = true) -> Array:
	var a: Arena = _field(taint)
	a.mixed_on = true
	while not Breath.great_on(a.data.world_seed, a.data.progress):
		a.data.progress.day += 1
	var p: Player = _player(a.data, at)
	if seen:
		a.breath._saw[p.get_instance_id()] = true
	return [a, p, [p] as Array[Player]]


## One circle, as wide as the saint's slam and with the same sign, as far from him as the saint stands. It strikes once as it is full and leaves nothing.
func _check_great() -> void:
	var made: Array = _great_field(_round(AT, 9), Breath.middle(AT))
	var a: Arena = made[0]
	var p: Player = made[1]
	var ps: Array[Player] = made[2]
	check_eq(Config.BREATH_GREAT_PX, BossSim.attack_num(BossSim.Attack.SLAM, "radius_px"), "as wide as the slam")
	_till_breath(a, ps, 2 * Config.BREATH_GREAT_EVERY_TICKS)
	if not check(a.pools.size() == 1 and a.pools[0].great() and a.pools[0].rising(), "one great circle"):
		return
	var far: float = a.pools[0].pos.distance_to(p.sim_position)
	check(far >= Config.BREATH_GREAT_NEAR_PX and far <= Config.BREATH_GREAT_FAR_PX, "beside him, he in it (%.1f px)" % far)
	var signs: Array[DeepSign] = DeepWarn.signs(a)
	check(signs.size() == 1 and signs[0].great, "with a boss's sign")
	var n: int = 1
	while a.pools.size() == 1 and n < 200:
		check(p.vitals.hp == Config.PLAYER_HP_MAX, "nothing while it fills up")
		_tick(a, ps)
		n += 1
	check_eq(n, Config.BREATH_RISE_TICKS, "it is full when a small one is")
	check(a.pools.is_empty() and a.data.pools.is_empty(), "no pool lies there")
	check_eq(Config.PLAYER_HP_MAX - p.vitals.hp, Config.BREATH_GREAT_DAMAGE, "it strikes who stands in it")
	check(a.bursts.any(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.BREATH and b.radius == Config.BREATH_GREAT_PX), "and is seen to land")
	check_eq(p.felled_by if p.vitals.hp <= 0 else &"", &"", "he stands")
	check_eq(n - 1 + _till_breath(a, ps, 2 * Config.BREATH_GREAT_EVERY_TICKS), Config.BREATH_GREAT_EVERY_TICKS, "once, and the next comes later than a small one does")
	a.data.progress.day += 2
	a.pools.clear()
	_till_breath(a, ps, 2 * Config.BREATH_GREAT_EVERY_TICKS)
	check(a.pools.size() > 1 and a.pools.all(func(pool: Arena.Fire) -> bool: return not pool.great()), "two days on: the small ones")
	a.data.progress.day += 2
	a.mixed_on = false
	a.pools.clear()
	_till_breath(a, ps, 2 * Config.BREATH_GREAT_EVERY_TICKS)
	check(a.pools.size() > 1 and a.pools.all(func(pool: Arena.Fire) -> bool: return not pool.great()), "and where the days have no kinds of their own")


## Who has seen none since he came down has the first beside him.
func _check_great_beside() -> void:
	var made: Array = _great_field(_round(AT, 9), Breath.middle(AT), false)
	var a: Arena = made[0]
	var p: Player = made[1]
	var ps: Array[Player] = made[2]
	_till_breath(a, ps, 2 * Config.BREATH_GREAT_EVERY_TICKS)
	check(a.pools.size() == 1 and a.pools[0].great() and a.pools[0].pos.distance_to(p.sim_position) > Config.BREATH_GREAT_PX + Config.TILE, "the first lies beside him")
	check(a.breath._saw.has(p.get_instance_id()), "and he has seen it")
	a.pools.clear()
	_till_breath(a, ps, 2 * Config.BREATH_GREAT_EVERY_TICKS)
	check(a.pools.size() == 1 and a.pools[0].pos.distance_to(p.sim_position) <= Config.BREATH_GREAT_FAR_PX, "the next comes up round him")


## The straight way off is open for him: never into a wall behind him, nor to one who sleeps there.
func _check_great_way() -> void:
	for what: String in ["walls", "sleeper"]:
		var made: Array = _great_field(_round(AT, 9), Breath.middle(AT))
		var a: Arena = made[0]
		var p: Player = made[1]
		var ps: Array[Player] = made[2]
		if what == "walls":  # he stands in a passage that goes from west to east
			for x: int in range(-12, 13):
				for y: int in [-3, 2] as Array[int]:  # the floor south of a wall is its face
					C.wall(a.data, AT + Vector2i(x, y))
		else:
			var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(110.0, 0.0), HereticSim.KNIFE, false)
			h.state = HereticSim.State.IDLE
		var ways: Dictionary[Vector2i, bool] = {}
		for i: int in 60:
			a.breath.drawn = i
			for spot: Vector2 in a.breath.greats(a, ps):
				if spot.distance_to(p.sim_position) <= Config.BREATH_GREAT_PX:
					ways[Vector2i((spot.direction_to(p.sim_position) * 1.4).round())] = true
					if not check(_gets_out(a, spot, p.sim_position), "%s: from a circle round %s he walks out" % [what, spot]):
						return
		if what == "walls":
			check(not ways.is_empty() and ways.keys().all(func(w: Vector2i) -> bool: return w.x != 0), "along the passage, never at its wall: %s" % [ways.keys()])
		else:
			check(ways.size() > 2 and not ways.has(Vector2i(1, 0)), "every way but the sleeper's: %s" % [ways.keys()])


## Whether he who walks off the middle from LATE ticks on, in the one of the eight ways that takes him farthest, is out of the circle before it is full.
static func _gets_out(a: Arena, spot: Vector2, feet: Vector2) -> bool:
	var ways: Array[Vector2i] = Aim.SECTOR_OFFSETS.duplicate()
	ways.sort_custom(func(m: Vector2i, n: Vector2i) -> bool: return Vector2(m).normalized().dot(spot.direction_to(feet)) > Vector2(n).normalized().dot(spot.direction_to(feet)))
	for t: int in Config.BREATH_RISE_TICKS - LATE:
		feet = Movement.step(a.data, feet, ways[0], 1.0 / Config.NET_TICK_RATE)
		if feet.distance_to(spot) > Config.BREATH_GREAT_PX:
			return true
	return false


## Who walks is out of it in time by going on, whichever way he goes, and never walks into the one beside him.
func _check_great_walking() -> void:
	var made: Array = _great_field(_round(AT, 12), Breath.middle(AT))
	var a: Arena = made[0]
	var p: Player = made[1]
	var ps: Array[Player] = made[2]
	for way: Vector2i in Aim.SECTOR_OFFSETS:
		p.teleport(Breath.middle(AT) - Vector2(way).normalized() * 12.0)
		a.pools.clear()
		a.breath.wait = Breath.MARK_TICKS + 2
		for t: int in Breath.MARK_TICKS + 2:
			p.teleport(Movement.step(a.data, p.sim_position, way, 1.0 / Config.NET_TICK_RATE))
			_tick(a, ps)
		if not check(a.pools.size() == 1 and a.pools[0].great() and a.pools[0].pos.distance_to(p.sim_position) <= Config.BREATH_GREAT_FAR_PX + 2.0, "going %s: one comes up round him" % way):
			return
		p.vitals.hp = Config.PLAYER_HP_MAX
		while not a.pools.is_empty():
			p.teleport(Movement.step(a.data, p.sim_position, way, 1.0 / Config.NET_TICK_RATE))
			_tick(a, ps)
		check_eq(p.vitals.hp, Config.PLAYER_HP_MAX, "going %s: and he is out of it" % way)
		var beside: int = 0
		p.teleport(Breath.middle(AT))
		a.breath._was_at[p.get_instance_id()] = p.sim_position - Vector2(way).normalized() * 9.6
		a.breath._saw.clear()
		for i: int in 30:
			a.breath.drawn = i
			for spot: Vector2 in a.breath.greats(a, ps):
				beside += 1
				var there: Vector2 = p.sim_position + Vector2(way).normalized() * Config.WALK_SPEED
				if not check(there.distance_to(spot) > Config.BREATH_GREAT_PX, "going %s: nor does he walk into the one round %s" % [way, spot]):
					return
		check(beside > 20, "going %s: it lies elsewhere (%d)" % [way, beside])
		a.breath._was_at.clear()
		a.breath._saw[p.get_instance_id()] = true


## So is who goes at half that speed (#1462): the one under him comes up behind him.
func _check_great_strolling() -> void:
	var made: Array = _great_field(_round(AT, 12), Breath.middle(AT))
	var a: Arena = made[0]
	var p: Player = made[1]
	var ps: Array[Player] = made[2]
	var n: int = 0
	for way: Vector2i in Aim.SECTOR_OFFSETS:
		for from: float in [-24.0, -12.0, 0.0, 12.0]:
			p.teleport(Breath.middle(AT) + Vector2(way).normalized() * from)
			a.pools.clear()
			a.breath._saw[p.get_instance_id()] = true
			a.breath.wait = Breath.MARK_TICKS + 2
			for t: int in Breath.MARK_TICKS + 2:
				p.teleport(Movement.step(a.data, p.sim_position, way, 0.5 / Config.NET_TICK_RATE))
				_tick(a, ps)
			var goes: Vector2 = a.breath.goes_to(p)
			p.vitals.hp = Config.PLAYER_HP_MAX
			n += a.pools.size()
			for t: int in Config.BREATH_RISE_TICKS:
				p.teleport(Movement.step(a.data, p.sim_position, way, 0.5 / Config.NET_TICK_RATE))
				_tick(a, ps)
			check(goes.distance_to(p.sim_position) <= 3.0, "strolling %s: he is where it thinks he will be (%.1f px off)" % [way, goes.distance_to(p.sim_position)])
			check_eq(p.vitals.hp, Config.PLAYER_HP_MAX, "strolling %s from %.0f: out of it" % [way, from])
	check(n > 8, "setup: circles came up (%d)" % n)


## Who digs is held by his swing, and is out of it all the same: wherever in the swing it begins, a dash (it cuts a swing) takes him out with half its time left.
func _check_great_digging() -> void:
	var a: Arena = _field(_round(AT, 9))
	var spot: Vector2 = Breath.middle(AT)
	for far: float in [Config.BREATH_GREAT_NEAR_PX, Config.BREATH_GREAT_FAR_PX]:
		for begun: int in PlayerSim.action_ticks(RigData.Anim.PICKAXE):
			var n: int = digs_out(a.data, spot, spot + Vector2(0.0, far), begun, true)
			if not check(n <= Config.BREATH_RISE_TICKS * 2 / 3, "%.0f px off, %d ticks into his swing: out after %d" % [far, begun, n]):
				return


## After how many ticks of a great circle round `spot` he is out of it who digs at `feet`, `begun` ticks into a swing as it begins, and goes on till he has seen it
## (LATE): by a dash, or on foot when the swing has ended. 999: not in time.
static func digs_out(d: WorldData, spot: Vector2, feet: Vector2, begun: int, dashes: bool) -> int:
	var s: PlayerSim = PlayerSim.new()
	s.pos = feet
	var delta: float = 1.0 / Config.NET_TICK_RATE
	var rock: Vector2i = Aim.feet_cell(feet) + Vector2i.DOWN
	for t: int in begun + 1:
		s.step(d, Vector2i.ZERO, -1, RigData.Anim.PICKAXE, rock, delta)
	var way: Vector2i = Vector2i.DOWN
	for t: int in range(1, Config.BREATH_RISE_TICKS + 1):
		if t <= LATE:
			s.step(d, Vector2i.ZERO, -1, RigData.Anim.PICKAXE, rock, delta)
		else:
			s.step(d, way, -1, -1, rock, delta, dashes and t == LATE + 1)
		if s.pos.distance_to(spot) > Config.BREATH_GREAT_PX:
			return t
	return 999


## A generated dungeon: wherever a great circle comes up round him, he walks out of it.
func _check_great_at(a: Arena, p: Player, what: String) -> bool:
	var ps: Array[Player] = [p]
	var was: Dictionary[int, bool] = a.breath._saw.duplicate()
	a.breath._saw[p.get_instance_id()] = true
	var at: Array[Vector2] = a.breath.greats(a, ps)
	a.breath._saw = was
	if at.is_empty():
		return true
	if at.size() != 1 or not Purify.is_corrupted(a.data, Aim.feet_cell(at[0])) or a.kept_quiet(at[0]):
		return check(false, "%s: great circles at %s" % [what, at])
	if at[0].distance_to(p.sim_position) > Config.BREATH_GREAT_PX + Config.TILE:
		return true
	_under += 1
	return check(_gets_out(a, at[0], p.sim_position), "%s: he walks out of the one round %s" % [what, at[0]])


## Together one circle is enough for those who see it, and each in it has his way; none where a friend lies.
func _check_great_many() -> void:
	var made: Array = _great_field(_round(AT, 12), Breath.middle(AT))
	var a: Arena = made[0]
	var p: Player = made[1]
	var friend: Player = _player(a.data, Breath.middle(AT + Vector2i(2, 1)))
	var ps: Array[Player] = [p, friend]
	a.breath._saw[friend.get_instance_id()] = true
	var both: int = 0
	for i: int in 60:
		a.breath.drawn = i
		var at: Array[Vector2] = a.breath.greats(a, ps)
		if not check(at.size() == 1, "one for both (%d)" % at.size()):
			return
		for one: Player in ps:
			if one.sim_position.distance_to(at[0]) <= Config.BREATH_GREAT_PX:
				both += 1
				if not check(_gets_out(a, at[0], one.sim_position), "each walks out"):
					return
	check(both > 60, "both are in some of them (%d)" % both)
	friend.vitals.life = Vitals.Life.DOWN
	for i: int in 60:
		a.breath.drawn = i
		for spot: Vector2 in a.breath.greats(a, ps):
			if not check(spot.distance_to(friend.sim_position) > Config.BREATH_GREAT_PX + Config.TILE, "none over who lies there"):
				return


## A guest has it as great and as full as the host at every tick, and hears where it lands.
func _check_great_guest() -> void:
	var made: Array = _great_field(_round(AT, 9), Breath.middle(AT))
	var a: Arena = made[0]
	var ps: Array[Player] = made[2]
	a.logging = true
	_till_breath(a, ps, 2 * Config.BREATH_GREAT_EVERY_TICKS)
	var g: NetCombat.GroundTrack = null
	for e: NetProtocol.ShotEvent in a.shot_events:
		if e.kind == NetProtocol.ShotEvent.Kind.GROUND:
			var sent: Array[NetProtocol.ShotEvent] = [e]
			var got: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON2, sent))
			if not check(got.ok and got.events.size() == 1, "it is sent"):
				return
			g = NetCombat.GroundTrack.new()
			g.id = got.events[0].id
			g.sub = got.events[0].sub
			g.tick = got.events[0].tick
			g.pos = got.events[0].pos
			g.radius = got.events[0].radius
			g.ticks = got.events[0].ticks
	if not check(g != null, "he is told of it"):
		return
	a.shot_events.clear()
	while not a.pools.is_empty():
		var there: Arena.Fire = g.at(a.now)
		if not check(there.great() and there.rising() and there.risen() == a.pools[0].risen() and not g.over(a.now), "a guest sees it at %d of %d" % [there.age, a.pools[0].age]):
			return
		_tick(a, ps)
	check(g.over(a.now), "and it is gone with the host's")
	var landed: Array[NetProtocol.ShotEvent] = []
	for b: Arena.Burst in a.bursts:
		landed.append(a.burst_event(b))
	var back: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON2, landed))
	check(back.ok and back.events.any(func(e: NetProtocol.ShotEvent) -> bool: return e.sub == Arena.BurstKind.BREATH and e.radius == Config.BREATH_GREAT_PX), "its landing is told")


## The solo game: only the second dungeon breathes, its first one in sight is said once.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.player.local_input = false
	main.travel(Config.MAP_DUNGEON2)
	main.ensure_combat(Config.MAP_DUNGEON2)
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	check(a.breath != null and (main.arenas[Config.MAP_SURFACE] as Arena).breath == null, "the second dungeon breathes, the surface does not")
	var p: Player = main.player
	var ps: Array[Player] = [p]
	a.spawning = true
	main._guide_tick()
	check(not main.hud._note_texts.has(NamesKo.GROUND_BREATHES), "nothing said yet")
	for c: Vector2i in _stands(a.data):
		p.teleport(Breath.middle(c))
		if not Purify.is_corrupted(a.data, c) and not a.breath.places(a, ps).is_empty():
			break
	a.breath.wait = 1
	var n: int = 0
	while a.breath.drawn == 0 and n < 2 * Breath.LOOK_TICKS:
		a.heretics.clear()
		main.step_combat(1.0 / 60.0)
		n += 1
	if not check(a.breath.drawn == 1, "it breathes in the solo game"):
		return
	main._guide_tick()
	check_eq(main.hud._note_texts.count(NamesKo.GROUND_BREATHES), 1, "the first one in sight is said")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main._guide_tick()
	check(not main.hud._note_texts.has(NamesKo.GROUND_BREATHES), "once")
	HereticKindsView._shown = null


static func _stands(d: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			if Movement.can_stand(d, Breath.middle(Vector2i(x, y))):
				out.append(Vector2i(x, y))
	return out
