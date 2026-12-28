class_name ChoiceCasts
extends RefCounted
## The choice skills (key 3, Config.CHOICE_ROWS) at work on one arena: a cast comes down on its spots one after another and meets each foe,
## root and pillar once. Offline only (nothing of it is on the wire), rules only: the 3D view reads `list` (view3d/casts3d.gd).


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
	## Ticks since it was cast, before the first spot and between two; how many have come down.
	var age: int = 0
	var delay: int = 0
	var every: int = 0
	var done: int = 0
	## How many foes it met (HereticSim, CreatureSim, the boss), and which already, the pillars too (by instance id).
	var hits: int = 0
	var met: Dictionary[int, bool] = {}

	## The tick spot `i` comes down on.
	func lands_at(i: int) -> int:
		return delay + i * every

	## Whether feet at `pos` are past its end.
	func past(pos: Vector2) -> bool:
		return (pos - from).dot(dir) > reach

	func meets(what: Object) -> bool:
		var it: int = what.get_instance_id()
		if met.has(it):
			return false
		met[it] = true
		return true


var list: Array[Cast] = []
var _arena: WeakRef


func _init(arena: Arena) -> void:
	_arena = weakref(arena)


func clear() -> void:
	list.clear()


## Player `p` casts choice skill `id`, `damage` strong: on the point its action started with, or in a line toward it.
func begin(id: StringName, p: Player, damage: int) -> Cast:
	var a: Arena = _arena.get_ref()
	var c: Cast = Cast.new()
	c.id = a.next_id
	a.next_id += 1
	c.skill = id
	c.owner_id = p.get_instance_id()
	c.from = p.sim_position
	c.radius = Skills.num_f(id, "radius_px")
	c.damage = damage
	c.delay = Skills.num_i(id, "delay_ticks")
	c.every = Skills.num_i(id, "step_ticks")
	if Skills.at_point(id):
		c.spots.append(p.action_target)
	else:
		# over the ground, not from the hand: from between the feet and the body, for the mouse is on the ground or on a foe's body
		var way: Vector2 = p.action_target - (c.from + Combat.body_point(c.from)) / 2.0
		c.dir = way.normalized() if way.length() > 1.0 else Combat.aim_vector(p.action_aim)
		c.reach = Skills.num_f(id, "reach_px") + Config.CHOICE_PAST_PX
		c.spots = line(a.data, c.from, c.dir, Skills.num_f(id, "reach_px"), Skills.num_f(id, "step_px"))
	list.append(c)
	a.count("casts")
	return c


## The points `step` px apart from `from` along `dir` out to `reach`, as far as nothing stops a shot; the last one flush with what does.
static func line(data: WorldData, from: Vector2, dir: Vector2, reach: float, step: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var last: float = 0.0
	for k: int in range(1, floori(reach) + 1):
		var stopped: bool = not Combat.ground_clear(data, from, from + dir * float(k))
		if stopped and k - 1 > last or not stopped and k - last >= step:
			last = k - 1 if stopped else k
			out.append((from + dir * last).round())
		if stopped:
			break
	if out.is_empty():
		out.append(from.round())  # right at a wall: under his own feet
	return out


func step() -> void:
	if list.is_empty():
		return
	var going: Array[Cast] = []
	for c: Cast in list:
		c.age += 1
		while c.done < c.spots.size() and c.age >= c.lands_at(c.done):
			c.done += 1
			_land(c, c.spots[c.done - 1])
		if c.age < c.lands_at(c.spots.size() - 1) + Config.CHOICE_SHOW_TICKS:
			going.append(c)
	list = going


## It comes down though its caster is down by now, as an arrow in the air does (whoever is hit does not turn to one that is down).
func _land(c: Cast, at: Vector2) -> void:
	var a: Arena = _arena.get_ref()
	var push: float = Skills.num_f(c.skill, "push_px") + Skills.num_f(c.skill, "apart_px")
	var stun: int = Skills.num_i(c.skill, "stun_ticks")
	var pull: int = Skills.num_i(c.skill, "taunt_ticks")
	var slow: int = Skills.num_i(c.skill, "slow_pct")
	var slow_for: int = Skills.num_i(c.skill, "slow_ticks")
	var was: int = c.hits
	for h: HereticSim in a.heretics:
		if not a.in_circle(at, c.radius, h) or c.past(h.pos) or not c.meets(h):
			continue
		var digs: bool = c.skill == Skills.UPHEAVAL and h.rooted()
		if digs:
			a.add_burst(Arena.BurstKind.ROOT_DUG, h.pos, float(Config.TILE), 0, c.owner_id)
			a.count("roots_dug")
		var leaves: bool = h.state == HereticSim.State.RETURN  # the taunt's rule: one that walks home does not turn
		a.hit_heretic(h, maxi(h.num_i("dig_damage"), c.damage) if digs else c.damage, c.owner_id)
		c.hits += 1
		if h.alive():
			a._push(h, _away(c, at, h.pos), push)
			a.stun_heretic(h, stun)
			a.slow_heretic(h, slow, slow_for)
			if pull > 0 and not leaves:
				a.pull(h, c.owner_id, pull)
				a.count("taunted")
	for q: CreatureSim in a.hunted():
		if not a.creature_in_circle(at, c.radius, q) or c.past(q.pos) or not c.meets(q) or not a.creature_open(q, c.owner_id):
			continue
		a.hit_creature(q, c.damage, c.owner_id)
		c.hits += 1
		if q.alive():
			a.herd.push(q, _away(c, at, q.pos), push)
			a.herd.stun(q, stun)
			a.herd.slow(q, slow, slow_for)
	if a.boss != null:
		if a.boss.in_circle(at, c.radius) and not c.past(a.boss.sim.pos) and c.meets(a.boss.sim):
			a.boss.hit(c.damage, c.owner_id)  # no push (● R61), and no stun: that is the crushing blow's, once an immunity
			c.hits += 1
			a.boss.slow(slow, slow_for)
			if pull > 0 and a.boss.sim.alive():
				a.boss.pull(c.owner_id, pull)
		if c.skill == Skills.UPHEAVAL:
			for i: int in a.boss.pillars_in_circle(at, c.radius):
				if c.meets(a.boss.pillars[i]):
					a.boss.blow(i, c.owner_id, BossFight.miner_blow(Creatures._player_of(c.owner_id), &""))
	a.count("cast_hits", c.hits - was)


## Which way it throws a foe at `pos`: on along a line (a herd: to the side of the line it stood on), out from a point (straight down when it
## stands right on it).
static func _away(c: Cast, at: Vector2, pos: Vector2) -> Vector2:
	if Skills.num_f(c.skill, "apart_px") > 0.0:
		return c.dir.orthogonal() * (1.0 if (pos - at).dot(c.dir.orthogonal()) >= 0.0 else -1.0)
	if c.dir != Vector2.ZERO:
		return c.dir
	return (pos - at).normalized() if pos.distance_squared_to(at) > 0.01 else Vector2.DOWN
