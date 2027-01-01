class_name ThirdHit
extends RefCounted
## docs/design/combat.md "기본 공격의 셋째 타": every third blow of a basic attack that meets a foe, none of the three more than THIRD_GAP_TICKS after
## the one before, does what its weapon does (Config.THIRD_HITS), on that foe as long as it lives and felt the blow. Its damage is the same. A leader is met and counted
## but feels nothing of it (● R61: neither pushed nor stunned), nor does a rare creature. `on`: Main.ensure_combat, a session's
## host (SessionHost._setup_combat; its clients are told of what it shows, Arena.burst_event). Each arena counts its own; not saved.

## PROVISIONAL (due): so long till what is now begun has met somebody: a bow's draw, and an arrow's way over half its reach.
const DUE_AHEAD: int = 40

var on: bool = false
## The arena's steps (its own `now` is a session's).
var clock: int = 0
var _arena: WeakRef
## Player node instance id -> (the blows that met somebody, the tick of the last).
var _runs: Dictionary[int, Vector2i] = {}


func _init(arena: Arena) -> void:
	_arena = weakref(arena)


## A basic attack of player `by` met somebody. Whether it was the third.
func landed(by: int) -> bool:
	if not on:
		return false
	var a: Arena = _arena.get_ref()
	var run: Vector2i = _runs.get(by, Vector2i.ZERO)
	var n: int = run.x + 1 if clock - run.y <= Config.THIRD_GAP_TICKS else 1
	_runs[by] = Vector2i(n % 3, clock)
	if n == 3:
		a.count("third_hits")
	return n == 3


## Whether the last blow of player `by` that met somebody was the second in a row.
func second(by: int) -> bool:
	return on and _runs.get(by, Vector2i.ZERO).x == 2


## Whether what player `by` shoots next is the third, if it meets somebody: two of his did, not long ago, and nothing of his is still on its way that may be it.
func due(by: int) -> bool:
	var run: Vector2i = _runs.get(by, Vector2i.ZERO)
	if not on or run.x != 2 or clock + DUE_AHEAD - run.y > Config.THIRD_GAP_TICKS:
		return false
	var a: Arena = _arena.get_ref()
	return not a.shots.any(func(s: Arena.Shot) -> bool: return s.owner_id == by and s.through == 0 and not s.done and not Skills.ALL.has(s.item))


## Everybody left the map: its clock stands still from here on, so no run goes on when they are back. `by`: just that player did.
func forget(by: int = 0) -> void:
	if by == 0:
		_runs.clear()
	else:
		_runs.erase(by)


## Whether the third blow of `item` does anything.
static func does(item: StringName) -> bool:
	return Config.THIRD_HITS.has(Gear.base(item))


static func num(item: StringName, key: String) -> float:
	var row: Dictionary = Config.THIRD_HITS.get(Gear.base(item), {})
	return row.get(key, 0.0)


## The third blow of a swing of `item` by player `p` along `dir`, on those it struck.
func swing(p: Player, item: StringName, dir: Vector2, struck: Array[HereticSim], beasts: Array[CreatureSim]) -> void:
	var a: Arena = _arena.get_ref()
	var push: float = num(item, "push_px") - Config.HIT_PUSH_PX  # the blow's own is done
	var stun: int = roundi(num(item, "stun_ticks"))
	var slow: int = roundi(num(item, "slow_pct"))
	var slow_ticks: int = roundi(num(item, "slow_ticks"))
	var felt: bool = false
	for h: HereticSim in struck:
		if not h.alive():
			continue
		var away: Vector2 = _away(p.sim_position, h.pos, dir)
		felt = push > 0.0 and a._push(h, away, push) > 0.0 or felt
		if a.stun_heretic(h, stun):
			felt = true
			_show_on(p, item, h.pos)
		if slow > 0:
			a.slow_heretic(h, slow, slow_ticks)
			felt = true
	for c: CreatureSim in beasts:
		if not c.alive() or c.rare():
			continue
		if push > 0.0:
			a.herd.push(c, _away(p.sim_position, c.pos, dir), push)
			felt = true
		if stun > 0:
			a.herd.stun(c, stun)
			felt = true
			_show_on(p, item, c.pos)
		if slow > 0:
			a.herd.slow(c, slow, slow_ticks)
			felt = true
	if felt and num(item, "show_on") <= 0.0:
		var b: Arena.Burst = _show(p.get_instance_id(), item, p.sim_position + dir * num(item, "show_at_px"))
		b.aim = Combat.aim_code(dir)
		if CombatView.is_arc(b.kind):
			b.arc_deg = Combat.attack_for(item).arc_deg


## Its picture over the head of one it struck, for a weapon whose picture goes there (show_on).
func _show_on(p: Player, item: StringName, at: Vector2) -> void:
	if num(item, "show_on") > 0.0:
		_show(p.get_instance_id(), item, at)


func _show(by: int, item: StringName, at: Vector2) -> Arena.Burst:
	var a: Arena = _arena.get_ref()
	var row: Dictionary = Config.THIRD_HITS[Gear.base(item)]
	var kind: int = row["burst"]
	var b: Arena.Burst = a.add_burst(kind, at, num(item, "show_px"), 0, by)
	b.blow = true
	return b


## Shot `s`, its third, struck the foe with instance id `foe` at `at`: a bolt spreads to the nearest round it, by a part of what it does before the
## weapon's element (that is for the one it struck). Whether the shot flies on (an arrow, once).
func shot(s: Arena.Shot, foe: int, at: Vector2) -> bool:
	var a: Arena = _arena.get_ref()
	if not does(s.item):
		return false
	var wide: float = num(s.item, "spread_px")
	var part: int = roundi(s.damage * num(s.item, "spread_pct") / 100.0)
	if wide > 0.0:
		var near: Array[Array] = []  # [how far, in which order, who]
		for h: HereticSim in a.heretics:
			if h.get_instance_id() != foe and a.in_circle(at, wide, h):
				near.append([h.pos.distance_squared_to(at), near.size(), h])
		for c: CreatureSim in a.hunted():
			if c.get_instance_id() != foe and not c.rare() and a.creature_in_circle(at, wide, c):
				near.append([c.pos.distance_squared_to(at), near.size(), c])
		near.sort()
		for to: Array in near.slice(0, Config.THIRD_SPREAD_MOST):
			if to[2] is HereticSim:
				var h: HereticSim = to[2]
				a.hit_heretic(h, part, s.owner_id)
			else:
				var c: CreatureSim = to[2]
				a.hit_creature(c, part, s.owner_id)
	_show(s.owner_id, s.item, at)
	return num(s.item, "through") > 0.0


static func _away(from: Vector2, at: Vector2, dir: Vector2) -> Vector2:
	return (at - from).normalized() if at.distance_squared_to(from) > 0.0001 else dir
