extends "res://tests/base_test.gd"
## The third dungeon's lava that runs over while its boss sleeps (LavaSpill, docs/design/foes.md 8): when and where a circle rises round a pool, what burns in it and
## for how long, whom it hurts, what an elite it kills leaves, what stills it, what a guest is told, and how the burnt ground is drawn round the lava.

const K := preload("res://tests/test_kinds.gd")
const MAP: int = Config.MAP_DUNGEON3
const RISE: int = Config.BREATH_RISE_TICKS

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_where()
	_check_runs_over()
	_check_bare()
	_check_first()
	_check_one_at_a_time()
	_check_frozen()
	_check_foes()
	_check_loot()
	_check_boss()
	_check_guest()
	_check_drawn()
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


## World `s`'s third dungeon as it is played, its boss asleep in it; nobody comes up.
static func _arena(s: int = 3) -> Arena:
	var d: WorldData = DungeonGen.build(s, DungeonSet.WIDE.sizes[MAP], MAP)[0]
	d.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(d, s)
	WorldRules.setup_arena(a, K.pinned("day"), null, CliOptions.new())
	a.boss = BossFight.new()
	a.boss.setup_for(a, MAP, s)
	a.ambush = null
	return a


static func _step(a: Arena, ps: Array[Player], n: int = 1) -> void:
	for i: int in n:
		a.spawn_timer = 0
		a.step(ps)


## Where one can stand by pool `p`, `off` px from its middle at least and as near as may be (INF: nowhere): with the whole way to its middle open.
static func _by(a: Arena, p: Vector3, off: float) -> Vector2:
	for r: int in range(ceili(off), ceili(off) + 24, 4):
		for k: int in 24:
			var at: Vector2 = Vector2(p.x, p.y) + Vector2.from_angle(TAU * k / 24.0) * r
			if Movement.can_stand(a.data, at) and Combat.ground_clear(a.data, Vector2(p.x, p.y), at):
				return at
	return Vector2.INF


## Only pool `i` is left to run over, in a moment.
static func _only(a: Arena, i: int) -> Vector3:
	var p: Vector3 = a.spill.pools[i]
	a.spill.pools = [p]
	a.spill.due = [1]
	return p


static func _till_it_rises(a: Arena, ps: Array[Player], most: int = 4 * LavaSpill.LOOK_TICKS) -> bool:
	for i: int in most:
		if not a.pools.is_empty():
			return true
		_step(a, ps)
	return not a.pools.is_empty()


func _knows(a: Arena, p: Player) -> void:
	a.spill._saw[p.get_instance_id()] = true


func _check_where() -> void:
	var a: Arena = _arena()
	check_eq(a.spill.pools, DungeonGen.lava_pools(a.data), "every pool of the third dungeon's")
	check(a.spill.due.all(func(t: int) -> bool: return t >= 0 and t < Config.LAVA_SPILL_EVERY_TICKS), "each in its own time")
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var d: WorldData = DungeonGen.build(3, DungeonSet.WIDE.sizes[map], map)[0]
		var o: Arena = Arena.new()
		o.setup(d, 3)
		WorldRules.setup_arena(o, K.pinned("day"), null, CliOptions.new())
		check(o.spill == null, "map %d: none" % map)
	for p: Vector3 in a.spill.pools:
		check(LavaSpill.reach(p) >= p.z + Config.LAVA_SPILL_PX and LavaSpill.reach(p) >= Config.BREATH_GREAT_PX, "past its shore, and drawn as a great circle (%s)" % p)


## Somebody near: a circle rises for a second and hurts nobody, then the ground burns, as wide, for its time; and not again before the pool's own.
func _check_runs_over() -> void:
	var a: Arena = _arena()
	var p: Vector3 = _only(a, 0)
	var at: Vector2 = _by(a, p, p.z + 8.0)
	if not check(at.is_finite(), "setup: a place by it"):
		return
	var him: Player = _player(a.data, Vector2(p.x, p.y) + (at - Vector2(p.x, p.y)).normalized() * (Config.LAVA_SPILL_NEAR_PX + 20.0))
	var ps: Array[Player] = [him]
	_knows(a, him)
	check(not _till_it_rises(a, ps), "nobody near it: still")
	him.teleport(at)
	if not check(_till_it_rises(a, ps) and a.pools.size() == 1, "somebody near: it rises"):
		return
	var pool: Arena.Fire = a.pools[0]
	check(pool.rising() and pool.great() and pool.pos == Vector2(p.x, p.y) and pool.radius == LavaSpill.reach(p), "round its middle, so far")
	var rose: int = 0
	while not a.pools.is_empty() and rose < 2 * RISE:
		check(a.pools[0].rising(), "it only rises")
		_step(a, ps)
		rose += 1
	check(absi(rose - RISE) <= 1 and him.vitals.hp == Config.PLAYER_HP_MAX and a.fires.size() == 1, "in a second, and hurts nobody meanwhile (%d)" % rose)
	var fire: Arena.Fire = a.fires[0]
	check(fire.lava and fire.pos == pool.pos and fire.radius == pool.radius, "then the ground burns, as wide")
	var burnt: int = 0
	while not a.fires.is_empty() and burnt < 2 * Config.LAVA_SPILL_BURN_TICKS:
		him.vitals.hp = Config.PLAYER_HP_MAX
		_step(a, ps)
		burnt += 1
	check(absi(burnt - Config.LAVA_SPILL_BURN_TICKS) <= 1, "for its time (%d)" % burnt)
	check_eq(K.stat(a, "fire_hits"), Config.LAVA_SPILL_BURN_TICKS / Config.LAVA_SPILL_INTERVAL_TICKS, "a pulse every half second")
	var still: int = 0
	while a.pools.is_empty() and still < 2 * Config.LAVA_SPILL_EVERY_TICKS:
		_step(a, ps)
		still += 1
	check(absi(still + burnt + rose - Config.LAVA_SPILL_EVERY_TICKS) <= 2 * LavaSpill.LOOK_TICKS, "and again when its time has come (%d)" % (still + burnt + rose))


## Burnt by it he is open to whatever else comes (as in the demon's fire), and a pulse is LAVA_SPILL_DAMAGE.
func _check_bare() -> void:
	var a: Arena = _arena()
	var p: Vector3 = _only(a, 0)
	var him: Player = _player(a.data, _by(a, p, p.z + 8.0))
	var ps: Array[Player] = [him]
	_knows(a, him)
	_till_it_rises(a, ps)
	while a.fires.is_empty():
		_step(a, ps)
	_step(a, ps)
	check_eq(him.vitals.hp, Config.PLAYER_HP_MAX - Config.LAVA_SPILL_DAMAGE, "a pulse as it lands")
	check_eq(him.vitals.invuln_ticks, 0, "and no shelter from a blow")


## The first one somebody meets does not come up under him, nor at his feet.
func _check_first() -> void:
	var a: Arena = _arena()
	var p: Vector3 = _only(a, 0)
	var him: Player = _player(a.data, _by(a, p, p.z + 8.0))
	var ps: Array[Player] = [him]
	check(not _till_it_rises(a, ps, 120), "he has seen none yet and stands in its reach: still")
	him.teleport(_by(a, p, LavaSpill.reach(p) + Config.TILE + 4.0))
	check(_till_it_rises(a, ps), "a step out of it: it runs over before his eyes")
	a.pools.clear()
	a.spill.due = [0]
	a.spill.busy.clear()
	him.teleport(_by(a, p, p.z + 8.0))
	check(_till_it_rises(a, ps), "the next one heeds that no more")


## However many pools are near somebody, one runs over at a time, and there is a while between two.
func _check_one_at_a_time() -> void:
	var most: int = 0
	for s: int in [3, 5, 9]:
		var a: Arena = _arena(s)
		var near: Array[int] = []
		var at: Vector2 = Vector2.INF
		for p: Vector3 in a.spill.pools:
			var n: Array[int] = []
			for i: int in a.spill.pools.size():
				if Vector2(a.spill.pools[i].x, a.spill.pools[i].y).distance_to(Vector2(p.x, p.y)) <= Config.LAVA_SPILL_NEAR_PX - 60.0:
					n.append(i)
			if n.size() > near.size():
				near = n
				at = _by(a, p, LavaSpill.reach(p) + 4.0)
		most = maxi(most, near.size())
		var him: Player = _player(a.data, at)
		var ps: Array[Player] = [him]
		_knows(a, him)
		for i: int in a.spill.due.size():
			a.spill.due[i] = 1
		var quiet: int = Config.LAVA_SPILL_GAP_TICKS
		for t: int in 60 * 60:
			him.vitals.hp = Config.PLAYER_HP_MAX
			_step(a, ps)
			var now: int = a.pools.size() + a.fires.size()
			if now > 1:
				check(false, "world %d, tick %d: %d at once" % [s, t, now])
				return
			if now == 1 and quiet > 0 and quiet < Config.LAVA_SPILL_GAP_TICKS - LavaSpill.LOOK_TICKS:
				check(false, "world %d, tick %d: %d ticks after the last" % [s, t, quiet])
				return
			quiet = 0 if now == 1 else quiet + 1
		check(K.stat(a, "lava_spills") >= 2, "world %d: %d in a minute, of %d near" % [s, K.stat(a, "lava_spills"), near.size()])
	check(most >= 2, "setup: somewhere more than one is near (%d)" % most)


## Frozen over a pool is still; frozen while it rises it sinks again.
func _check_frozen() -> void:
	var a: Arena = _arena()
	var p: Vector3 = _only(a, 0)
	var him: Player = _player(a.data, _by(a, p, LavaSpill.reach(p) + 4.0))
	var ps: Array[Player] = [him]
	_knows(a, him)
	var c: Vector2i = Vector2i((Vector2(p.x, p.y) / Config.TILE).floor())
	a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LAVA_COLD)
	check(LavaSpill.frozen(a.data, p) and not _till_it_rises(a, ps, 120), "frozen: still")
	a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LAVA)
	check(_till_it_rises(a, ps), "thawed: it runs over")
	_step(a, ps, 20)
	a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LAVA_COLD)
	_step(a, ps, RISE + 10)
	check(a.pools.is_empty() and a.fires.is_empty() and K.stat(a, "fires") == 0, "frozen as it rises: nothing burns")


## Foes in it burn too, whatever they hold before them, and go on with what they do.
func _check_foes() -> void:
	var a: Arena = _arena()
	var p: Vector3 = _only(a, 0)
	var him: Player = _player(a.data, _by(a, p, LavaSpill.reach(p) + 30.0))
	var ps: Array[Player] = [him]
	_knows(a, him)
	_till_it_rises(a, ps)
	while a.fires.is_empty():
		_step(a, ps)
	var h: HereticSim = a.spawn_heretic(_by(a, p, p.z + 8.0), HereticSim.HORNED)
	var out: HereticSim = a.spawn_heretic(_by(a, p, LavaSpill.reach(p) + 8.0), HereticSim.HORNED)
	h.state = HereticSim.State.ATTACK
	a._scald(a.fires[0])
	check_eq([h.hp, out.hp], [h.max_hp() - Config.LAVA_SPILL_FOES, out.max_hp()], "who stands in it, all of it; who does not, nothing")
	check(h.state == HereticSim.State.ATTACK and h.alert_ticks == 0 and h.hurt_by == 0, "nobody struck it")


## What an elite leaves that the lava kills: to who struck it not long ago; to nobody, if nobody did.
func _check_loot() -> void:
	for since: int in [-1, Config.LAVA_LOOT_TICKS - 5, Config.LAVA_LOOT_TICKS + 5]:
		var a: Arena = _arena()
		var p: Vector3 = _only(a, 0)
		var him: Player = _player(a.data, _by(a, p, LavaSpill.reach(p) + 30.0))
		_step(a, [him] as Array[Player], 30)
		var h: HereticSim = a.spawn_heretic(_by(a, p, p.z + 8.0), HereticSim.SCORCHER, true)
		if since >= 0:
			a.hit_heretic(h, 1, him.get_instance_id())
		a.now += maxi(since, 0)
		h.hp = 1
		var fire: Arena.Fire = Arena.Fire.new()
		fire.pos = Vector2(p.x, p.y)
		fire.radius = LavaSpill.reach(p)
		a._scald(fire)
		check(not h.alive(), "setup: it fell")
		check_eq(a.drops_due.size(), 3 if since >= 0 and since <= Config.LAVA_LOOT_TICKS else 0, "struck %d ticks before: what it leaves" % since)


## The boss awake: what rises sinks, and nothing more comes; dead: still for good.
func _check_boss() -> void:
	var a: Arena = _arena()
	var p: Vector3 = _only(a, 0)
	var him: Player = _player(a.data, _by(a, p, LavaSpill.reach(p) + 4.0))
	var ps: Array[Player] = [him]
	_knows(a, him)
	_till_it_rises(a, ps)
	a.boss.wake(ps)
	check(a.boss.fighting(), "setup: he is awake")
	a.spill.step(a, ps)
	check(a.pools.is_empty(), "the boss awake: it sinks")
	a.spill.due = [0]
	for t: int in 60:
		a.spill.step(a, ps)
	check(a.pools.is_empty(), "and no other comes")
	var b: Arena = _arena()
	_only(b, 0)
	b.data.progress.defeat(BossSim.DEMON)
	him = _player(b.data, him.sim_position)
	_knows(b, him)
	check(not _till_it_rises(b, [him] as Array[Player], 120), "the boss dead: still")


## A guest hears of the circle as of a breath's and of the fire as of any.
func _check_guest() -> void:
	var a: Arena = _arena()
	var p: Vector3 = _only(a, 0)
	var him: Player = _player(a.data, _by(a, p, LavaSpill.reach(p) + 4.0))
	var ps: Array[Player] = [him]
	_knows(a, him)
	a.logging = true
	_till_it_rises(a, ps)
	_step(a, ps, RISE + 4)
	var subs: Array[int] = []
	for e: NetProtocol.ShotEvent in a.shot_events:
		if e.kind == NetProtocol.ShotEvent.Kind.GROUND:
			var got: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(MAP, [e] as Array[NetProtocol.ShotEvent]))
			if check(got.ok and got.events.size() == 1, "it comes through"):
				subs.append(got.events[0].sub)
				check(absf(got.events[0].radius - LavaSpill.reach(p)) < 0.01 and got.events[0].pos == Vector2(p.x, p.y), "as wide, and there")
	check_eq(subs, [NetProtocol.Ground.BREATH, NetProtocol.Ground.FIRE] as Array[int], "the circle, then the fire")


## The ground burns round the lava: no flame stands in it and no burnt earth lies on it.
func _check_drawn() -> void:
	var a: Arena = _arena()
	var burns: BurningGround3D = BurningGround3D.new()
	add_node(burns)
	burns.setup(a.data, Ground3D.new())
	for p: Vector3 in a.spill.pools:
		var fire: Arena.Fire = Arena.Fire.new()
		fire.id = 7
		fire.pos = Vector2(p.x, p.y)
		fire.radius = LavaSpill.reach(p)
		check_eq(burns.lava_in(fire), p.z, "it knows the pool")
		for s: Vector4 in BurningGround3D.spots(fire.id, fire.radius, p.z):
			var far: float = Vector2(s.x, s.y).length()
			if not check(far > p.z and far < fire.radius, "a flame at %.1f, between %.1f and %.1f" % [far, p.z, fire.radius]):
				return
	var other: Arena.Fire = Arena.Fire.new()
	other.pos = Vector2(a.spill.pools[0].x + 40.0, a.spill.pools[0].y)
	check_eq(burns.lava_in(other), 0.0, "another fire has none in it")
	for map: int in [Config.MAP_DUNGEON, Config.MAP_SURFACE]:
		var d: WorldData = WorldData.new(Vector2i(20, 20))
		d.map_id = map
		var else_where: BurningGround3D = BurningGround3D.new()
		add_node(else_where)
		else_where.setup(d, Ground3D.new())
		check(else_where.flames != null and else_where.lava_in(other) == 0.0, "map %d: it burns as ever" % map)


## Alone in the game: it is said once, as it comes up in sight.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--third-dungeon"]))
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.player.local_input = false
	main.travel(MAP)
	main.ensure_combat(MAP)
	var a: Arena = main.arenas[MAP]
	if not check(a.spill != null and not a.spill.pools.is_empty(), "the third dungeon's lava"):
		return
	a.spawning = true
	main._guide_tick()
	check(not main.hud._note_texts.has(NamesKo.LAVA_SPILLS), "nothing said yet")
	var p: Vector3 = _only(a, 0)
	main.player.teleport(_by(a, p, LavaSpill.reach(p) + Config.TILE + 4.0))
	for i: int in 4 * LavaSpill.LOOK_TICKS:
		if a.pools.is_empty():
			main.step_combat(1.0 / 60.0)
	check(not a.pools.is_empty(), "it runs over in the solo game")
	main._guide_tick()
	check_eq(main.hud._note_texts.count(NamesKo.LAVA_SPILLS), 1, "the first one in sight is said")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main._guide_tick()
	check(not main.hud._note_texts.has(NamesKo.LAVA_SPILLS), "once")
	HereticKindsView._shown = null
