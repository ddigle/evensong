class_name FoeTrail
extends RefCounted
## Where a foe or an animal was TICKS ago, on a session's host: a guest's screen has them that much behind the host (Config.NET_INTERP_DELAY_MS) however near
## he is, so one that walked off was still under his blade there. His blow by hand meets it at either of the two (Arena._blow_meets, Player.sees_late).
## Alone, and for the host's own player, there is none. Neither saved nor sent.

## The length of that delay in ticks.
@warning_ignore("integer_division")
const TICKS: int = Config.NET_INTERP_DELAY_MS * Config.NET_TICK_RATE / 1000
## IMPL: farther than this in a tick (px) is no walk (the quickest, a fleeing owl: 2.1), but a push, a charge (2.8 and up) or a leap to another place:
## what was before it counts no more. A charge is drawn without the delay as it is (NetCombat.FoeTrack.body_time).
const WALK_PX: float = 2.5

var _at: PackedVector2Array = []
var _looked: PackedInt32Array = []


## One tick: it is at `pos` at its end, and looks to `facing`.
func note(pos: Vector2, facing: int = -1) -> void:
	_looked.append(facing)
	if _looked.size() > TICKS + 1:
		_looked.remove_at(0)
	if not _at.is_empty() and _at[-1].distance_to(pos) > WALK_PX:
		_at.clear()
	_at.append(pos)
	if _at.size() > TICKS + 1:
		_at.remove_at(0)


## Where it was TICKS ago, for one that is at `now`. Vector2.INF: not known, for it is new here or did not just walk.
func was(now: Vector2) -> Vector2:
	return _at[0] if _at.size() > TICKS and _at[-1].distance_to(now) <= WALK_PX else Vector2.INF


## The side it looked to TICKS ago (RigData.Dir); -1: not known.
func looked() -> int:
	return _looked[0] if _looked.size() > TICKS else -1
