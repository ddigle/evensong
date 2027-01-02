class_name Fall
extends RefCounted
## View only: a foe struck down slides a little from the blow that did it (the rules move only one that lives: Arena.knock_heretic). Its body in the
## rules, what it drops and what it warns of stay where it fell; only its picture goes, over the ground it could have stood on. Told apart by
## HereticSim's hurt_by and hurt_from; a guest's machine is not told them, so a body may lie some px elsewhere there.

## PROVISIONAL (by eye): it slides as far as the blow weighs (Config.BLOW_WEIGHTS: less than the tile what it drops lies on; times `much`, for the pictures
## to choose by), after Config.HITSTOP_TICKS (first the blow is felt) and for so many ticks (it lies still before its death's frames are over).
static var much: float = 1.0
const TICKS: int = 12
## PROVISIONAL (by eye): one that lives rocks back instead, so much of that way, at once and for as long as the blow is felt, and stands where it stood when so
## many ticks are over.
const ROCKS: float = 0.3
const ROCK_TICKS: int = 12
## PROVISIONAL (by eye): a blow that is seen to go level from the striker's left to his right (Strokes) sends it so far round that way (clockwise over the ground).
const ACROSS: float = PI / 4.0
## And one that is seen to come down aslant from over his right shoulder to his left (SwingArc.SLANT) half as far round the other way.
const ASLANT: float = PI / 8.0
## PROVISIONAL (by eye): one that fell by a wall goes so far (px) from there at most till all of it lies on the ground (a body seen over a wall's foot hung on the wall).
const ROOM: float = 14.0
const ROOM_STEP: float = 2.0
const ROOM_WAYS: int = 16
## What does not fall: grown into the ground (nor does that rock), or about to burst where it stands.
const STAYS: Array[StringName] = [HereticSim.ROOT, HereticSim.BLOATED]


## Which way (length 1) one at `at` that looks `facing` (RigData.Dir) falls: from where the blow came (`from`: HereticSim.hurt_from), else from the player
## who struck (`by`), else backwards. ZERO: nobody struck it (0).
static func way(at: Vector2, by: int, from: Vector2, facing: int) -> Vector2:
	if by == 0:
		return Vector2.ZERO
	var off: Vector2 = at - from if from.is_finite() else Vector2.ZERO
	var p: Player = Creatures.player_of(by) if by > 0 else null
	if off.length() < 1.0 and p != null:
		off = at - p.sim_position
	return off.normalized() if off.length() >= 1.0 else -Vector2(PlayerSim.facing_vector(facing)).normalized()


## The way a blow struck `how` is seen to send one: `way`, and aside with a blade that `by` swings so.
static func struck(at: Vector2, by: int, from: Vector2, facing: int, how: HereticSim.Struck) -> Vector2:
	var out: Vector2 = way(at, by, from, facing)
	var p: Player = Creatures.player_of(by) if by > 0 and how == HereticSim.Struck.BY_HAND else null
	if p == null or p.character.tall == null:
		return out
	return out.rotated(-ASLANT) if p.strokes.shows == SwingArc.CUT else out.rotated(ACROSS) if p.strokes.seen_on(p.character) == SwingArc.SIDE else out


## Where one that lives is of `whole`, as far as it would have slid, `left` ticks before it is over (ROCK_TICKS as it is struck).
static func rocked(whole: Vector2, left: int) -> Vector2:
	return whole * ROCKS * smoothstep(0.0, 1.0, float(left) / (ROCK_TICKS - Config.HITSTOP_TICKS))


## How far from `at` it goes that way in all: to where its feet could not stand (Movement.can_stand), as far as one struck `how` does at most.
static func reach(data: WorldData, at: Vector2, dir: Vector2, how: HereticSim.Struck) -> Vector2:
	var gone: float = 0.0
	var px: float = Config.BLOW_WEIGHTS[how][4] * much
	while data != null and dir != Vector2.ZERO and gone < px and Movement.can_stand(data, at + dir * minf(gone + 1.0, px)):
		gone = minf(gone + 1.0, px)
	return dir * gone


## How far in all one that fell at `at` slides, whose blow alone takes it `slid`, till its body (TallView.lain) lies on nothing that stands there, or on as little as
## can be: no farther from there than it must, to where its feet could stand, and never a tile.
static func room(data: WorldData, at: Vector2, slid: Vector2, lies: PackedVector2Array) -> Vector2:
	var least: int = _on_what_stands(data, at + slid, lies) if data != null else 0
	var best: Vector2 = slid
	var far: float = ROOM_STEP
	while least > 0 and far <= ROOM:
		for k: int in ROOM_WAYS:
			var to: Vector2 = slid + Vector2.from_angle(TAU * k / ROOM_WAYS) * far
			if to.length() >= Config.TILE or not Movement.can_stand(data, at + to):
				continue
			var n: int = _on_what_stands(data, at + to, lies)
			if n < least:
				least = n
				best = to
		far += ROOM_STEP
	return best


static func _on_what_stands(data: WorldData, at: Vector2, lies: PackedVector2Array) -> int:
	var n: int = 0
	for p: Vector2 in lies:
		n += int(Movement.blocks_at(data, at + p))
	return n


## How much of `whole` it has gone `ticks` after it died: fast, then slower.
static func gone(whole: Vector2, ticks: int) -> Vector2:
	var left: float = 1.0 - clampf(float(ticks - Config.HITSTOP_TICKS) / TICKS, 0.0, 1.0)
	return whole * (1.0 - left * left)


## Bits fly from one that falls at `at` that way: a heretic's (`cloth`) or a creature's.
static func shed(host: CanvasItem, at: Vector2, dir: Vector2, cloth: bool) -> void:
	if dir != Vector2.ZERO and View3D.live != null and View3D.live.debris != null and Feel.shown(host):
		View3D.live.debris.shed(at, dir, cloth)
