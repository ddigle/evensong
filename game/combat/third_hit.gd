class_name ThirdHit
extends RefCounted
## docs/design/combat.md "기본 공격의 셋째 타": the third of three plain blows in a row (Strokes counts them: ● 2027-01-01, whether the two before it met anybody or not)
## does what its weapon does (Config.THIRD_HITS) to the foe it meets, as long as that lives and felt the blow. Its damage is the same. A leader
## feels nothing of it (● R61: neither pushed nor stunned), nor does a rare creature. `on`: Main.ensure_combat, a session's
## host (SessionHost._setup_combat; its clients are told of what it shows, Arena.burst_event). What is shot takes with it which of them it is (Arena.Shot.of_three).

var on: bool = false
var _arena: WeakRef
## Player node instance id -> which of the three his last one that met somebody was (Strokes.of_three).
var _met: Dictionary[int, int] = {}


func _init(arena: Arena) -> void:
	_arena = weakref(arena)


## A basic attack of player `by`, that one of his three, met somebody. Whether it was the third.
func met(by: int, of_three: int) -> bool:
	if not on:
		return false
	_met[by] = of_three
	if of_three == 2:
		var a: Arena = _arena.get_ref()
		a.count("third_hits")
	return of_three == 2


## Whether the last blow of player `by` that met somebody was the second of three.
func second(by: int) -> bool:
	return on and _met.get(by, 0) == 1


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
