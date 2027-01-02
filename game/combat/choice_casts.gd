class_name ChoiceCasts
extends RefCounted
## The choice skills (key 3, Config.CHOICE_ROWS) at work on one arena: a cast comes down on its spots one after another and meets each foe,
## root and pillar once. Rules only: the 3D view reads `list` (view3d/casts3d.gd). A session's host tells its clients of each once (`event`); on
## a client's mirror (NetCombat) they strike nobody: `shown` makes one of what was told and `show_at` moves it on.


class Cast:
	extends RefCounted
	var id: int = 0
	var skill: StringName = &""
	var owner_id: int = 0
	## Where the caster stood, the way it goes (a unit vector; zero for one on a point) and where it comes down, in order (feet).
	var from: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.ZERO
	var spots: PackedVector2Array = PackedVector2Array()
	var radius: float = 0.0
	## How far along `dir` it meets anyone (px from `from`; one on a point: everywhere).
	var reach: float = INF
	var damage: int = 0
	## shadow_chain: what each spot's foe takes of it, in their order (empty: `damage`, all of them).
	var blows: PackedInt32Array = PackedInt32Array()
	## Ticks since it was cast, before the first spot and between two; how many have come down.
	var age: int = 0
	var delay: int = 0
	var every: int = 0
	var done: int = 0
	## How many foes it met (HereticSim, CreatureSim, the boss), and which already, the pillars too (by instance id).
	var hits: int = 0
	var met: Dictionary[int, bool] = {}
	## star_rain, shadow_chain: whom each spot is for (instance ids; empty: whoever stands there).
	var marks: PackedInt64Array = PackedInt64Array()
	## upheaval: how long what has risen stops shots after its last blow (ticks).
	var cover: int = 0
	## bulwark, upheaval: where it broke what flew in (for the picture).
	var broken: PackedVector2Array = PackedVector2Array()
	## The `marks` as a session names them (NetProtocol.CastFoe, id); whether its clients were told of it.
	var foes: Array[Vector2i] = []
	var announced: bool = false
	## A mirror's: how many came down too long before it was first seen here to be shown or heard (LATE_TICKS).
	var missed: int = 0
	## rose_window, a mirror's: whom its light was about to get up when last asked (raising; an instance id).
	var friend: int = 0
	## A guest's own, seen as his hand comes down: whether the host has yet to tell of it, and how fast it goes until the host's has caught up with it
	## (NetCombat.OWN_PACE).
	var guess: bool = false
	var pace: float = 1.0

	## The tick spot `i` comes down on.
	func lands_at(i: int) -> int:
		return delay + i * every

	## How many ticks its rocks still stop shots (0: none, or no more).
	func cover_left() -> int:
		return maxi(lands_at(spots.size() - 1) + cover - age, 0) if cover > 0 else 0

	## The tick it is gone from the list.
	func over_at() -> int:
		return lands_at(spots.size() - 1) + (maxi(Config.CHOICE_SHOW_TICKS, cover + Config.CHOICE_SINK_TICKS) if cover > 0 else Config.CHOICE_SHOW_TICKS)

	## Whether feet at `pos` are past its end.
	func past(pos: Vector2) -> bool:
		return (pos - from).dot(dir) > reach

	## This guest's own, `c` as the host tells of it: it is there that it comes down from now on. `again`: it was out of sight by then, and is not heard twice.
	func is_told(c: Cast, again: bool) -> Cast:
		from = c.from
		dir = c.dir
		spots = c.spots
		foes = c.foes
		done = mini(done, spots.size())
		missed = done if again else missed
		guess = false
		return self

	func meets(what: Object) -> bool:
		var it: int = what.get_instance_id()
		if met.has(it):
			return false
		met[it] = true
		return true


## PROVISIONAL (IMPL): from this many on, the stale ones among an archer's marks are thrown out at his next hit.
const HITS_KEPT: int = 32
## PROVISIONAL (IMPL): a blow this long past when a session's client first sees its cast is not shown again (who came in later; ticks).
const LATE_TICKS: int = 30

var list: Array[Cast] = []
## Ticks stepped: Arena.now stands still offline (only a session's host sets it).
var clock: int = 0
## Whom the archers with star_rain in slot 3 hit, and when (clock): player -> foe -> tick, by instance ids.
var _hit: Dictionary[int, Dictionary] = {}
## A session client's (NetCombat): it only shows, what stops on them and whom they hit is the host's word.
var mirror: bool = false
var _arena: WeakRef


func _init(arena: Arena) -> void:
	_arena = weakref(arena)


func clear() -> void:
	list.clear()
	_hit.clear()


## Player `by` (node instance id) left this map: whom he hit here no star of his falls on any more, as his own machine has it (NetCombat.reset).
func forget(by: int) -> void:
	_hit.erase(by)


## The player with node instance id `by` hit `what`: kept only for an archer who can call a star on it.
func note(by: int, what: Object) -> void:
	var p: Player = Creatures.player_of(by)
	if p == null or p.skills.choice != Skills.STAR_RAIN:
		return
	if not _hit.has(by):
		_hit[by] = {}
	var hit: Dictionary = _hit[by]
	if hit.size() >= HITS_KEPT:
		for foe: int in hit.keys():
			var at: int = hit[foe]
			if clock - at > Skills.num_i(Skills.STAR_RAIN, "marks_ticks"):
				hit.erase(foe)
	hit[what.get_instance_id()] = clock
	var a: Arena = _arena.get_ref()
	if a.logging:
		a.shot_events.append(_mark_event(a.slot_of(by), name_of(what), a.now))


## Player `p` casts choice skill `id`, `damage` strong: on the point its action started with, in a line toward it, on the foes he marked, or
## where he stands. Null: there is nobody for it.
func begin(id: StringName, p: Player, damage: int) -> Cast:
	var a: Arena = _arena.get_ref()
	var c: Cast = plan(id, p, p.action_target)
	for foe: int in c.marks:
		c.foes.append(name_of(instance_from_id(foe)))
	c.id = a.next_id
	a.next_id += 1  # taken though nobody is found: what the arena makes next is by its number
	if (id == Skills.STAR_RAIN or id == Thief.CHAIN) and c.marks.is_empty():
		return null
	c.damage = damage
	if id == Skills.STAR_RAIN:
		_hit.erase(c.owner_id)  # spent; with nobody near enough they stay, for a step closer
	list.append(c)
	a.count("casts")
	return c


## Where it would come down with `target` for its point (Skills.point_for): nothing is spent or begun (the picture of its aim, Casts3D).
func plan(id: StringName, p: Player, target: Vector2) -> Cast:
	var c: Cast = Cast.new()
	c.skill = id
	c.owner_id = p.get_instance_id()
	c.from = p.sim_position
	_measure(c)
	if Skills.at_point(id):
		c.spots.append(target)
	elif id == Skills.STAR_RAIN:
		_mark(c)
	elif id == Thief.CHAIN:
		var a: Arena = _arena.get_ref()
		for foe: Object in Thief.chain(a, p, target):
			c.marks.append(foe.get_instance_id())
			c.spots.append(_stands(foe.get_instance_id()))
	elif not runs(id):
		for i: int in maxi(Skills.num_i(id, "tolls"), 1):
			c.spots.append(c.from)
	else:
		# over the ground, not from the hand: from between the feet and the body, for the mouse is on the ground or on a foe's body
		var way: Vector2 = target - (c.from + Combat.body_point(c.from)) / 2.0
		c.dir = way.normalized() if way.length() > 1.0 else Combat.aim_vector(p.action_aim)
		c.spots = line(p.data, c.from, c.dir, Skills.num_f(id, "reach_px"), Skills.num_f(id, "step_px"))
	return c


## What the row of its skill says of cast `c`.
static func _measure(c: Cast) -> void:
	c.radius = Skills.num_f(c.skill, "radius_px")
	c.delay = Skills.num_i(c.skill, "delay_ticks")
	c.every = Skills.num_i(c.skill, "step_ticks")
	c.cover = Skills.num_i(c.skill, "cover_ticks")
	if runs(c.skill):
		c.reach = Skills.num_f(c.skill, "reach_px") + Config.CHOICE_PAST_PX


## Whether choice skill `id` goes along a line.
static func runs(id: StringName) -> bool:
	return Skills.num_f(id, "reach_px") > 0.0


# --- a session ----------------------------------------------------------------------------------------------------------------------------

## How a session names foe `what` of this map.
static func name_of(what: Object) -> Vector2i:
	if what is HereticSim:
		var h: HereticSim = what
		return Vector2i(NetProtocol.CastFoe.HERETIC, h.id)
	if what is CreatureSim:
		var q: CreatureSim = what
		return Vector2i(NetProtocol.CastFoe.CREATURE, q.id)
	return Vector2i(NetProtocol.CastFoe.BOSS, 0)


## The event of cast `c` at host tick `now` (as Arena.strike_event: a client's age of it is the host's).
static func event(c: Cast, slot: int, now: int) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.CAST
	e.id = c.id
	e.item = c.skill
	e.owner = slot
	e.tick = now - c.age
	e.pos = c.from
	e.angle = c.dir.angle()
	e.spots = c.spots.duplicate()
	e.foes = c.foes.duplicate()
	return e


static func _mark_event(slot: int, foe: Vector2i, now: int) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.CAST_MARK
	e.owner = slot
	e.sub = foe.x
	e.id = foe.y
	e.tick = now
	return e


## The cast event `e` tells of, for a mirror to show.
static func shown(e: NetProtocol.ShotEvent) -> Cast:
	var c: Cast = Cast.new()
	c.id = e.id
	c.skill = e.item
	c.from = e.pos
	_measure(c)
	if runs(c.skill):
		c.dir = Vector2.from_angle(e.angle)
	c.spots = e.spots.duplicate()
	c.foes = e.foes.duplicate()
	return c


## A mirror first sees cast `c`, `age` ticks old. False: nothing of it is left to see.
static func begun(c: Cast, age: int) -> bool:
	while c.missed < c.spots.size() and age - c.lands_at(c.missed) > LATE_TICKS:
		c.missed += 1
	return c.missed < c.spots.size() or c.cover > 0


## A mirror's cast `c` is `age` ticks old now: what has come down by then has, and its stars hang over their foes as they are drawn.
func show_at(c: Cast, age: int) -> void:
	c.age = maxi(age, c.age)
	for i: int in range(c.done, c.foes.size()):
		var foe: Object = _named(c.foes[i])
		var now_at: Vector2 = _stands(foe.get_instance_id()) if foe != null else Vector2.INF
		if now_at != Vector2.INF:
			c.spots[i] = now_at
	while c.done < c.spots.size() and c.age >= c.lands_at(c.done):
		c.done += 1
		_met_here(c, c.spots[c.done - 1])


## Whom a mirror's cast `c` meets at `at`, as they stand here: for the picture (the roots round them, the light out of them).
func _met_here(c: Cast, at: Vector2) -> void:
	var a: Arena = _arena.get_ref()
	for h: HereticSim in a.heretics:
		if a.in_circle(at, c.radius, h) and not c.past(h.pos):
			c.meets(h)
	for q: CreatureSim in a.hunted():
		if a.creature_in_circle(at, c.radius, q) and not c.past(q.pos):
			c.meets(q)
	if a.boss != null and a.boss.in_circle(at, c.radius) and not c.past(a.boss.sim.pos):
		c.meets(a.boss.sim)


## Whether cast `c` is one that shots break on (stops).
static func breaks(c: Cast) -> bool:
	return c.cover > 0 or c.skill == Skills.BULWARK


## A mirror: whom player `by` (node instance id) hit, as the host told: name_of -> the tick, at tick `now`.
func take_marks(by: int, told: Dictionary[Vector2i, int], now: int) -> void:
	clock = now
	var hit: Dictionary = {}
	for name: Vector2i in told:
		var foe: Object = _named(name)
		if foe != null:
			hit[foe.get_instance_id()] = told[name]
	_hit = {by: hit}


## The foe of this map a session names so (name_of; null: it is not here).
func _named(name: Vector2i) -> Object:
	var a: Arena = _arena.get_ref()
	if name.x == NetProtocol.CastFoe.BOSS:
		return a.boss.sim if a.boss != null else null
	if name.x == NetProtocol.CastFoe.HERETIC:
		for h: HereticSim in a.heretics:
			if h.id == name.y:
				return h
		return null
	for q: CreatureSim in a.hunted():
		if q.id == name.y:
			return q
	return null


# --- where it comes down ------------------------------------------------------------------------------------------------------------------

## The points `step` px apart from `from` along `dir` out to `reach`, as far as nothing stops a shot; the last one flush with what does.
static func line(data: WorldData, from: Vector2, dir: Vector2, reach: float, step: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var last: float = 0.0
	for k: int in range(1, floori(reach) + 1):
		var stopped: bool = not Combat.ground_clear(data, from, from + dir * float(k))
		if stopped and k - 1 > last or not stopped and k - last >= step:
			last = k - 1 if stopped else k
			var back: float = last  # a whole px may lie in the wall's own column, where it reaches nobody (his sight of it is no matter)
			while back > 0.0 and not Combat.ground_clear(data, (from + dir * back).round(), (from + dir * back).round()):
				back -= 1.0
			out.append((from + dir * back).round())
		if stopped:
			break
	if out.is_empty():
		out.append(from.round())  # right at a wall: under his own feet
	return out


## Whether a star of player `p` had anybody to fall on now (`foe`: on that one).
func marked(p: Player, foe: Object = null) -> bool:
	return _marks(p.get_instance_id(), p.sim_position).any(func(row: Array) -> bool: return foe == null or row[2] == foe.get_instance_id())


## The last foes player `by` hit, near enough to `from` and in sight, the latest first: rows of [-when, how far, instance id, where].
func _marks(by: int, from: Vector2) -> Array[Array]:
	var a: Arena = _arena.get_ref()
	var hit: Dictionary = _hit.get(by, {})
	var near: Array[Array] = []
	for foe: int in hit:
		var at: int = hit[foe]
		var pos: Vector2 = _stands(foe)
		if clock - at <= Skills.num_i(Skills.STAR_RAIN, "marks_ticks") and pos != Vector2.INF and pos.distance_to(from) <= Skills.num_f(Skills.STAR_RAIN, "range_px") \
				and Combat.ground_clear(a.data, from, pos):
			near.append([-at, pos.distance_squared_to(from), foe, pos])
	near.sort()
	return near


func _mark(c: Cast) -> void:
	for row: Array in _marks(c.owner_id, c.from).slice(0, Skills.num_i(c.skill, "most")):
		var foe: int = row[2]
		var pos: Vector2 = row[3]
		c.marks.append(foe)
		c.spots.append(pos)


## Where the live foe with instance id `foe` of this map stands (INF: it is dead or gone).
func _stands(foe: int) -> Vector2:
	var a: Arena = _arena.get_ref()
	var o: Object = instance_from_id(foe) if is_instance_id_valid(foe) else null
	if o is HereticSim:
		var h: HereticSim = o
		return h.pos if h.alive() and a.heretics.has(h) else Vector2.INF
	if o is CreatureSim:
		var q: CreatureSim = o
		return q.pos if q.alive() and a.hunted().has(q) else Vector2.INF
	if a.boss != null and o == a.boss.sim and a.boss.sim.open_to_hits():
		return a.boss.sim.pos
	return Vector2.INF


## Whether the shadow of player `by` (node instance id) still has somebody to cut.
func chaining(by: int) -> bool:
	return list.any(func(c: Cast) -> bool: return c.skill == Thief.CHAIN and c.owner_id == by and c.done < c.spots.size())


## A foe's bolt that flies from `from` to `to` (at body height) comes in over a bulwark that stands or into a rock that has risen: it breaks there.
## One let go inside flies out (of a rock: as far as the next one).
func stops(from: Vector2, to: Vector2) -> bool:
	if mirror:
		return false
	for c: Cast in list:
		for i: int in c.done if c.cover_left() > 0 else int(c.skill == Skills.BULWARK and c.done == 0):
			var mid: Vector2 = Combat.body_point(c.spots[i])
			if from.distance_to(mid) > c.radius and to.distance_to(mid) <= c.radius:
				c.broken.append(to)
				return true
	return false


func step(players: Array[Player] = []) -> void:
	clock += 1
	if list.is_empty():
		return
	var a: Arena = _arena.get_ref()
	var going: Array[Cast] = []
	for c: Cast in list:
		c.age += 1
		if c.done == 0:
			_heal(c, players)
		for i: int in range(c.done, c.marks.size()):
			var now_at: Vector2 = _stands(c.marks[i])
			if now_at != Vector2.INF:
				c.spots[i] = now_at  # the star follows
		while c.done < c.spots.size() and c.age >= c.lands_at(c.done):
			c.done += 1
			a.striking = struck(c, c.done - 1)
			a.cast_at = c.spots[c.done - 1]
			_land(c, c.spots[c.done - 1])
			a.striking = HereticSim.Struck.AFAR
			a.shake(c.spots[c.done - 1], c.radius, c.owner_id)
			_raise(c, players)
		if c.age < c.over_at():
			going.append(c)
	list = going


## rose_window: the light heals who stands in it. Not the cleric's own heal: no faith for it.
func _heal(c: Cast, players: Array[Player]) -> void:
	var much: int = Skills.num_i(c.skill, "heal_hp")
	if much <= 0 or c.age % Skills.num_i(c.skill, "heal_every") != 0:
		return
	var a: Arena = _arena.get_ref()
	for p: Player in players:
		if not p.vitals.alive() or p.sim_position.distance_to(c.spots[0]) > c.radius:
			continue
		var gained: int = p.heal_hp(much)
		if gained > 0:
			a.count("cast_healed", gained)
			a.heal_threat(c.owner_id, p, gained, players)
			a.add_burst(Arena.BurstKind.HEAL, p.sim_position, Config.SKILL_HEAL_SHOW_RADIUS_PX, p.get_instance_id(), c.owner_id)


## rose_window: as its light ends, who is down in it gets up.
func _raise(c: Cast, players: Array[Player]) -> void:
	if Skills.num_i(c.skill, "raises") <= 0:
		return
	var p: Player = raised(c.spots[0], c.radius, c.owner_id, players)
	if p == null:
		return
	p.revive_now()
	var a: Arena = _arena.get_ref()
	a.count("revived")
	a.count("cast_raised")


## The one of `players` a rose window's light at `at` gets up when it ends in `ticks`: of those down in it who have longer than that left, the
## nearest to its middle. Not its caster `by` (○: put down before a fall it would be a second life). Null: nobody.
static func raised(at: Vector2, radius: float, by: int, players: Array[Player], ticks: int = -1) -> Player:
	var best: Player = null
	for p: Player in players:
		if p.vitals.life != Vitals.Life.DOWN or p.get_instance_id() == by or Config.DOWN_TICKS - p.vitals.life_ticks <= ticks:
			continue
		var far: float = p.sim_position.distance_to(at)
		if far <= radius and (best == null or far < best.sim_position.distance_to(at)):
			best = p
	return best


## How far the light over `p` has come to getting it up (0..1; 0: none is about to), as things stand: for its bars. On a mirror too.
func raising(p: Player, players: Array[Player]) -> float:
	var share: float = 0.0
	for c: Cast in list:
		if Skills.num_i(c.skill, "raises") <= 0:
			continue
		if c.done == 0 and raised(c.spots[0], c.radius, c.owner_id, players, c.delay - c.age) == p:
			c.friend = p.get_instance_id()
			share = maxf(share, float(c.age) / c.delay)
		elif mirror and c.done > 0 and c.friend == p.get_instance_id():
			share = 1.0  # her own cast is drawn a few ticks ahead of her friends: he is about to be seen getting up
	return share


## It comes down though its caster is down by now, as an arrow in the air does (whoever is hit does not turn to one that is down).
func _land(c: Cast, at: Vector2) -> void:
	var a: Arena = _arena.get_ref()
	var only: int = c.marks[c.done - 1] if not c.marks.is_empty() else 0
	if Skills.num_i(c.skill, "tolls") > 0:
		c.met.clear()  # each toll is a blow of its own
	var was: int = c.hits
	if not c.blows.is_empty():
		c.damage = c.blows[c.done - 1]
	for h: HereticSim in a.heretics:
		if h.open() and (h.get_instance_id() == only if only != 0 else a.in_circle(at, c.radius, h) and not c.past(h.pos)) and c.meets(h):
			_on_heretic(c, at, h)
	var foes: int = c.hits - was
	for q: CreatureSim in a.hunted():
		if q.alive() and (q.get_instance_id() == only if only != 0 else a.creature_in_circle(at, c.radius, q) and not c.past(q.pos)) \
				and c.meets(q) and a.creature_open(q, c.owner_id):
			_on_creature(c, at, q)
	if a.boss != null:
		if a.boss.sim != null and (a.boss.sim.get_instance_id() == only and a.boss.sim.open_to_hits() if only != 0 else a.boss.in_circle(at, c.radius) and not c.past(a.boss.sim.pos)) \
				and c.meets(a.boss.sim):
			_on_leader(c)
			foes += 1
		if c.skill == Skills.UPHEAVAL:
			for i: int in a.boss.pillars_in_circle(at, c.radius):
				if c.meets(a.boss.pillars[i]):
					a.boss.blow(i, c.owner_id, BossFight.miner_blow(Creatures.player_of(c.owner_id), &""))
	if c.skill == Skills.EVENING_BELL:
		a.douse_fires(at, c.radius, c.owner_id)
		a.cleanse_pools(at, c.radius, c.owner_id)
	var by: Player = Creatures.player_of(c.owner_id)
	if by != null and by.vitals.alive():
		by.skills.gain(by.class_id(), mini(foes * Skills.num_i(c.skill, "endurance"), Skills.num_i(c.skill, "endurance_max")))
		if c.skill == Thief.CHAIN and foes > 0:
			Thief.grow(by, Config.THIEF_RUN_PER_BLADE)
	a.count("cast_hits", c.hits - was)


func _on_heretic(c: Cast, at: Vector2, h: HereticSim) -> void:
	var a: Arena = _arena.get_ref()
	c.hits += 1
	if Skills.num_i(c.skill, "poison_ticks") > 0:
		a.poison_heretic(h, c.damage, Skills.num_i(c.skill, "poison_ticks"), c.owner_id)
		if h.kind == HereticSim.PRIEST:
			a.stun_heretic(h, Skills.num_i(c.skill, "hush_ticks"))
		return
	var digs: bool = c.skill == Skills.UPHEAVAL and h.rooted()
	if digs:
		a.add_burst(Arena.BurstKind.ROOT_DUG, h.pos, float(Config.TILE), 0, c.owner_id)
		a.count("roots_dug")
		Collection.deed_by(c.owner_id, &"root", 1, h)
	var leaves: bool = h.state == HereticSim.State.RETURN  # the taunt's rule: one that walks home does not turn
	a.hit_heretic(h, maxi(h.num_i("dig_damage"), c.damage) if digs else c.damage, c.owner_id)
	h.hurt_from = h.pos - away(c, at, h.pos) * Config.TILE
	if not h.alive():
		return
	a.shove(h, away(c, at, h.pos), _throws(c), c.damage, c.owner_id)
	if not h.alive():
		return
	a.stun_heretic(h, Skills.num_i(c.skill, "stun_ticks"))
	a.slow_heretic(h, Skills.num_i(c.skill, "slow_pct"), Skills.num_i(c.skill, "slow_ticks"))
	if Skills.num_i(c.skill, "taunt_ticks") > 0 and not leaves:
		a.pull(h, c.owner_id, Skills.num_i(c.skill, "taunt_ticks"))
		a.count("taunted")


func _on_creature(c: Cast, at: Vector2, q: CreatureSim) -> void:
	var a: Arena = _arena.get_ref()
	c.hits += 1
	if Skills.num_i(c.skill, "poison_ticks") > 0:
		a.herd.poison(q, c.damage, Skills.num_i(c.skill, "poison_ticks"), c.owner_id)
		return
	# R91: the archer's own leave a rare one that a snare could take alive, as his arrows do
	a.hit_creature(q, Arena.arrow_on(q, c.damage) if c.skill in [Skills.STAR_RAIN, Skills.SPIRIT_HERD] else c.damage, c.owner_id)
	q.hurt_from = q.pos - away(c, at, q.pos) * Config.TILE
	if q.alive():
		a.shove_creature(q, away(c, at, q.pos), _throws(c), c.damage, c.owner_id)
		a.herd.stun(q, Skills.num_i(c.skill, "stun_ticks"))
		a.herd.slow(q, Skills.num_i(c.skill, "slow_pct"), Skills.num_i(c.skill, "slow_ticks"))


## A leader: no push (● R61), and no stun: that is the crushing blow's, once an immunity.
func _on_leader(c: Cast) -> void:
	var a: Arena = _arena.get_ref()
	var f: BossFight = a.boss
	c.hits += 1
	if Skills.num_i(c.skill, "poison_boss_ticks") > 0:
		f.poison(c.damage, Skills.num_i(c.skill, "poison_boss_ticks"), c.owner_id)
		return
	f.hit(c.damage, c.owner_id)
	f.slow(Skills.num_i(c.skill, "slow_pct"), Skills.num_i(c.skill, "slow_ticks"))
	if Skills.num_i(c.skill, "taunt_ticks") > 0 and f.sim.alive():
		f.pull(c.owner_id, Skills.num_i(c.skill, "taunt_ticks"))


## How spot `i` of cast `c` strikes as it comes down: the first rock of an upheaval is the pickaxe itself, which strikes the ground.
static func struck(c: Cast, i: int) -> HereticSim.Struck:
	return HereticSim.Struck.HAND_SKILL if c.skill == Skills.UPHEAVAL and i == 0 else HereticSim.Struck.CAST


static func _throws(c: Cast) -> float:
	return Skills.num_f(c.skill, "push_px") + Skills.num_f(c.skill, "apart_px")


## Which way it throws a foe at `pos`: on along a line (a herd: to the side of the line it stood on), out from a point (straight down when it
## stands right on it).
static func away(c: Cast, at: Vector2, pos: Vector2) -> Vector2:
	if Skills.num_f(c.skill, "apart_px") > 0.0:
		return c.dir.orthogonal() * (1.0 if (pos - at).dot(c.dir.orthogonal()) >= 0.0 else -1.0)
	if c.dir != Vector2.ZERO:
		return c.dir
	return (pos - at).normalized() if pos.distance_squared_to(at) > 0.01 else Vector2.DOWN
