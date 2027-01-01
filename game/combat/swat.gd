class_name Swat
extends RefCounted
## A plain swing knocks a crossbow's bolt out of the air: what is in its arc as it lands, or comes into it in the `ticks` after, falls there and hurts nobody.
## Not a root's spit (nobody has measured it), nor the leader's bolts (● R61: a boss's blows are its own), nor a flask. Of the skills the archer's piercing arrow
## does it, wherever it meets one on its way (meets), and flies on. The arena holds one (Arena.swat).

## PROVISIONAL (○ docs/design/combat.md; bots, 12-31): how long after a swing has landed it still takes what comes into its arc: a sword's then has about
## 13 ticks for a bolt that flies at who swings it.
const TICKS: int = 6
## PROVISIONAL (○ docs/design/combat.md): how near to a bolt a piercing arrow passes that breaks it (px): a body's half width. In a tick the two come 7 px nearer.
const MEETS_PX: float = 8.0
## Off to the side it goes, from the way back (radians), one this way and the next the other.
const ASIDE: float = 0.9


class Swing:
	extends RefCounted
	var p: Player = null
	var dir: Vector2 = Vector2.RIGHT
	var reach: float = 0.0
	var arc_deg: float = 0.0
	var left: int = 0


## Whether a swing of `p`'s with `item` can knock one away: a blow at arm's length.
static func can(p: Player, item: StringName) -> bool:
	var a: Combat.Attack = Combat.attack_of(p, Gear.base(item))
	return a != null and a.kind == Combat.Kind.MELEE


## How long after it lands a swing still takes what comes (-1: no swing takes anything).
var ticks: int = -1  # Main.ensure_combat, SessionHost; a guest's own arena has none (the host says)
var _swings: Array[Swing] = []


## Player `p`'s swing `a` landed along `dir`, before the arena's step of that tick.
func swung(p: Player, dir: Vector2, a: Combat.Attack) -> void:
	if ticks < 0:
		return
	var s: Swing = Swing.new()
	s.p = p
	s.dir = dir
	s.reach = a.reach
	s.arc_deg = a.arc_deg
	s.left = ticks
	_swings.append(s)


## The bolts have flown this tick's way.
func step() -> void:
	for i: int in range(_swings.size() - 1, -1, -1):
		_swings[i].left -= 1
		if _swings[i].left < 0:
			_swings.remove_at(i)


## Which way bolt `id` goes, knocked away at `at` by one whose body is at `from`.
static func knocked(id: int, from: Vector2, at: Vector2) -> Vector2:
	return from.direction_to(at).rotated(ASIDE if id % 2 == 0 else -ASIDE)


## Which piercing arrow of `shots` meets `b`, where the two are now; null: none.
func meets(shots: Array[Arena.Shot], b: BossFight.Bolt) -> Arena.Shot:
	if ticks < 0:
		return null
	for s: Arena.Shot in shots:
		if s.pierce and not s.done and s.pos.distance_to(b.pos) <= MEETS_PX:
			b.knocked = knocked(b.id, s.pos - s.dir, s.pos)
			return s
	return null


## Whose swing takes `b`, where it is now; null: nobody's.
func takes(data: WorldData, b: BossFight.Bolt) -> Player:
	var at: Vector2 = b.pos
	for s: Swing in _swings:
		if is_instance_valid(s.p) and s.p.vitals.alive():
			var from: Vector2 = Combat.body_point(s.p.sim_position)
			if Combat.in_arc(from, s.dir, at, s.reach, s.arc_deg) and Combat.line_clear(data, from, at):
				b.knocked = knocked(b.id, from, at)
				return s.p
	return null
