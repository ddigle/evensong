class_name TallGait
extends RefCounted
## View only (● R124): which step a tall figure shows as it goes: by the way it goes, not by the clock, so that the foot on the ground stays there whatever the
## speed is (a buff, along a wall); standing where it does not move, walking or running by how fast it does.

## PROVISIONAL (by eye): px a second from which on it runs (Config.WALK_SPEED, 4.5 tiles, is a run: a walk of a tile a cycle would be a scurry there), how much
## more or less it takes to change from the one to the other, and under which it stands.
const RUN_PX: float = 2.6 * Config.TILE
const EITHER_PX: float = 3.0
const STILL_PX: float = 5.0
## IMPL: faster than this (px a second) is no going: it was set down elsewhere. How fast the speed it goes by follows the real one (1/s), and how long (s) it
## stands still before it is seen to stand: who is drawn on whole px moves only in some of a fast screen's pictures.
const JUMP_PX: float = 600.0
const EASE: float = 14.0
const REST: float = 0.06

var move: StringName = TallSheet.IDLE
## How far it has gone in this movement (dots; back again where it goes backwards).
var way: float = 0.0
var speed: float = 0.0
## How fast it has gone of late (px a second): it sets out so again, for its first step tells nothing: that may be part of a tick's, or a whole px which several pictures
## waited for. At first a player's; whoever shows another one says how fast that one goes.
var used: float = Config.WALK_SPEED
## It is known to walk and not to run (Player.strolls, on every machine; who is no player goes by its speed). By his speed alone a player was seen to run for 0.2 s more, and
## on a friend's screen now and then again as his frames came unevenly.
var strolls: bool = false
var _rest: float = 0.0


## It went `by` (px) in `sec`, looking `ahead`; `leaps` (a dash): it holds the step it was in.
func went(by: Vector2, sec: float, ahead: Vector2, leaps: bool = false) -> void:
	_rest += maxf(sec, 0.0)
	var far: float = by.length()
	if _rest <= 0.0 or far < 0.01 and _rest < REST and not leaps:
		return
	var out: bool = move == TallSheet.IDLE and far >= 0.01
	var now: float = far / _rest
	var ease: float = 1.0 - exp(-_rest * EASE)
	_rest = 0.0
	if now > JUMP_PX:
		return
	speed = now if now < STILL_PX else used if out else lerpf(speed, now, ease)
	if speed >= STILL_PX and not leaps:
		used = lerpf(used, speed, ease)
	var next: StringName = TallSheet.IDLE
	if leaps:
		next = TallSheet.RUN
	elif speed >= STILL_PX:
		next = TallSheet.RUN if not strolls and speed >= RUN_PX - (EITHER_PX if move == TallSheet.RUN else -EITHER_PX) else TallSheet.WALK
	if next != move:
		move = next
		way = 0.0
	if not leaps:
		way += far / TallSheet.DOT * (-1.0 if by.dot(ahead) < -0.01 * far else 1.0)


## The frame of `m` there; `clock`: ticks, for one that goes by them; `from`: dots, for one of many who set out as one.
func frame(m: TallSheet.Move, clock: float, from: float = 0.0) -> int:
	return posmod(floori((way + from) / m.way * m.frames if m.way > 0.0 else clock / m.ticks), m.frames)
