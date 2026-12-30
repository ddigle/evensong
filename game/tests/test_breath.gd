extends "res://tests/base_test.gd"
## The breath of the second dungeon's saint (Breath; docs/design/foes.md, 다음 발굴): where its pools come up and where never, what one costs, what stills it, and what a
## guest, the ears and the solo game's player are told of it.

const B := preload("res://tests/test_boss.gd")
const K := preload("res://tests/test_kinds.gd")
const AT: Vector2i = Vector2i(55, 40)  # far from the saint's room

var _nodes: Array[Node] = []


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
			if not check(ok, "%s: from %s it comes up at %s" % [what, c, own]):
				return
	check(seen > 5, "%s: tainted floor comes into view (%d places)" % [what, seen])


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
