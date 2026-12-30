class_name Swat
extends RefCounted
## A plain swing knocks a crossbow's bolt or a root's spit out of the air: what is in its arc as it lands, or comes into it in the `ticks` after, falls there
## and hurts nobody. Not the leader's bolts, no flask, and nothing for whoever shoots (● R61: a boss's blows are its own). The arena holds one (Arena.swat).


class Swing:
	extends RefCounted
	var p: Player = null
	var dir: Vector2 = Vector2.RIGHT
	var reach: float = 0.0
	var arc_deg: float = 0.0
	var left: int = 0


## How long after it lands a swing still takes what comes (-1: no swing takes anything).
var ticks: int = -1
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


## Whose swing takes what flies at `at` (a shot's place on the ground); null: nobody's.
func takes(data: WorldData, at: Vector2) -> Player:
	for s: Swing in _swings:
		if is_instance_valid(s.p) and s.p.vitals.alive():
			var from: Vector2 = Combat.body_point(s.p.sim_position)
			if Combat.in_arc(from, s.dir, at, s.reach, s.arc_deg) and Combat.line_clear(data, from, at):
				return s.p
	return null
