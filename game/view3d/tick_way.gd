class_name TickWay
extends RefCounted
## View only: one thing that each tick puts somewhere, drawn on its way from where the tick before had it, as he who plays at this machine is (Player.drawn_between).
## Without it what flies stands for a frame and leaps the next on a screen of more frames than ticks, and who walks goes after his whole px by fits and starts on any.

## Tests: how far from the one to the other everything is now (-1: as the engine has it).
static var part: float = -1.0

var tick: int = -1  # the last that saw it
var _first: int = -1  # and that saw it first: in it, it goes nowhere yet
var _from: Vector3
var _to: Vector3


## Where it is drawn in this frame: the tick has it at `at`. There at once when it is first seen, if it went farther than `most` in a tick (it was put there), and if it is
## not `live`: a guest's things are where they are in every frame (NetCombat.sample).
func on(at: Vector3, live: bool = true, most: float = INF) -> Vector3:
	var now: int = Engine.get_physics_frames()
	var ticks: int = maxi(now - tick, 1)
	if tick < 0:
		_first = now
	if _first == now or not live or _to.distance_to(at) > most * ticks:
		_from = at
	elif now != tick:
		_from = _to.lerp(at, 1.0 - 1.0 / ticks)  # fewer frames than ticks: from the last of them
	_to = at
	tick = now
	return _from.lerp(at, part if part >= 0.0 else clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))


## on(), of a place on the ground.
func over(at: Vector2, live: bool = true, most: float = INF) -> Vector2:
	var to: Vector3 = on(Vector3(at.x, at.y, 0.0), live, most)
	return Vector2(to.x, to.y)
