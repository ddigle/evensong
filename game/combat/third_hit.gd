class_name ThirdHit
extends RefCounted
## docs/design/combat.md "기본 공격의 셋째 타": every third blow of a basic attack that meets a foe, none of the three more than THIRD_GAP_TICKS after
## the one before, does what its weapon does (Config.THIRD_HITS), on that foe as long as it lives. Its damage is the same. A leader is met and counted
## but feels nothing of it (● R61: neither pushed nor stunned), nor does a rare creature. Offline only so far (`on`: Main.ensure_combat); each arena
## counts its own; neither saved nor sent.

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


## Everybody left the map: its clock stands still from here on, so no run goes on when they are back.
func forget() -> void:
	_runs.clear()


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
		felt = a.stun_heretic(h, stun) or felt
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
		if slow > 0:
			a.herd.slow(c, slow, slow_ticks)
			felt = true
	if felt:
		var row: Dictionary = Config.THIRD_HITS[Gear.base(item)]
		var kind: int = row["burst"]
		var at: Vector2 = p.sim_position if CombatView.is_arc(kind) else p.sim_position + dir * num(item, "show_at_px")
		a.add_burst(kind, at, num(item, "show_px"), 0, p.get_instance_id()).aim = Combat.aim_code(dir)


## Shot `s`, its third, struck the foe with instance id `foe` at `at`: a bolt spreads to the nearest round it, by a part of what it does before the
## weapon's element (that is for the one it struck). Whether the shot flies on (an arrow, once).
func shot(s: Arena.Shot, foe: int, at: Vector2) -> bool:
	var a: Arena = _arena.get_ref()
	if not Config.THIRD_HITS.has(Gear.base(s.item)):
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
	var row: Dictionary = Config.THIRD_HITS[Gear.base(s.item)]
	var kind: int = row["burst"]
	a.add_burst(kind, at, num(s.item, "show_px"), 0, s.owner_id)
	return num(s.item, "through") > 0.0


static func _away(from: Vector2, at: Vector2, dir: Vector2) -> Vector2:
	return (at - from).normalized() if at.distance_squared_to(from) > 0.0001 else dir
