class_name DanceAlong
extends RefCounted
## The local player joins the village's dance (Feast; docs/design/life.md "발굴", ○): who walks along the ring the way it goes round hops to its beat like the
## dancers, and whoever went most of a turn with them has it seen as they rest (Feast3D: `rounds`) and hears a word from one of them, once a day (Main).
## No key and no hold on him: read from where he stands and the clock, on this machine only. A picture: where he is and what may hit him stay the rules'
## (`hop` moves the figure in its card alone).

## PROVISIONAL, all of these (by eye): how far off the ring's line one is still in it (px); how much of a turn makes it one (radians); how far he has gone
## along before he hops (more than any straight way through the band does: 2 acos((RADIUS - BAND) / (RADIUS + BAND))); how high (px;
## walking, and at the rest); how long he is let be after a blow or a fight's work of his own (ticks).
const BAND: float = 14.0
const WHOLE: float = 0.7 * TAU
const IN_STEP: float = 2.0
const HOP: Vector2 = Vector2(2.0, 3.0)
const LET_BE: int = 5 * 60
## IMPL: a step longer than this (px a tick) is no walking: a dash, a teleport. How fast the hop comes and goes (a tick). How long he may be off the
## band and still go on where he was (ticks).
const STEP_PX: float = 3.0
const EASE: float = 1.0 / 12.0
const OFF_TICKS: int = 20

## How high he hops (--test-dance=<px> has another).
var high: Vector2 = HOP
## How high he is off the ground now (px), and the turns he danced since the evening began.
var hop: float = 0.0
var rounds: int = 0
var _gone: float = 0.0  # along the ring this turn, the way it goes (radians)
var _much: float = 0.0
var _turn: int = -1
var _feet: Vector2 = Vector2.INF
var _still: int = 0  # ticks he has not gone along
var _told: bool = false  # this turn is counted (a session's clock may leave out a tick or go one back)
var _off: int = 0  # ticks he has been off the band
var _let_be: int = 0


## No dance, or he is not there.
func rest() -> void:
	hop = 0.0
	rounds = 0
	_much = 0.0
	_drop()


func _drop() -> void:
	_gone = 0.0
	_told = false
	_turn = -1
	_feet = Vector2.INF


## One tick of the dance round `middle`, the day at `ticks`, he at `feet`. `free`: nothing else has him (Main); `fights`: he was hit or is at it. True as
## the ring comes to its rest and he went round with it.
func step(ticks: int, feet: Vector2, middle: Vector2, free: bool, fights: bool = false) -> bool:
	_let_be = LET_BE if fights else maxi(_let_be - 1, 0)
	var turn: int = floori((ticks - Feast.TURNS_FROM) / float(Feast.TURN_TICKS))
	var on: bool = free and _let_be == 0 and turn >= 0 and turn < Feast.turns()
	if not on:
		_drop()
		_much = 0.0
	elif turn != _turn:
		_drop()
		_turn = turn
	var in_turn: int = ticks - Feast.TURNS_FROM - turn * Feast.TURN_TICKS
	var goes: bool = in_turn < Feast.round_ticks()
	var there: bool = on and absf(feet.distance_to(middle) - Feast.RADIUS) <= BAND
	_off = 0 if there else _off + 1
	if _off > OFF_TICKS:
		_gone = 0.0
	if on and goes and _feet.is_finite() and feet.distance_to(_feet) <= STEP_PX:
		var by: float = angle_difference((_feet - middle).angle(), (feet - middle).angle()) * (1.0 if turn % 2 == 0 else -1.0)
		_gone = maxf(_gone + (by if there else minf(by, 0.0)), 0.0)  # off the band it only goes back: round a bit of the ring and back outside it is none
		_still = 0 if there and by > 0.0 else _still + 1
	else:
		_still += 1
	_feet = feet if on else Vector2.INF
	var along: bool = there and _gone >= IN_STEP and (not goes or _still < 6)
	_much = move_toward(_much, 1.0 if along else 0.0, EASE)
	hop = absf(sin(PI * (ticks - Feast.TURNS_FROM) / Feast.BEAT_TICKS)) * (high.x if goes else high.y) * _much
	if on and not goes and not _told and _gone >= WHOLE:
		_told = true
		rounds += 1
		return true
	return false


## Which way (Movement's -1/0/1 per axis) one at `feet` walks to go round with the ring at `ticks` (--test-dance; ZERO: it rests).
static func steer(ticks: int, feet: Vector2, middle: Vector2) -> Vector2i:
	var since: int = ticks - Feast.TURNS_FROM
	if since < 0 or posmod(since, Feast.TURN_TICKS) >= Feast.round_ticks():
		return Vector2i.ZERO
	var to: Vector2 = Feast.point(middle, (feet - middle).angle() + (0.3 if since / Feast.TURN_TICKS % 2 == 0 else -0.3)) - feet
	var toward: Vector2 = Vector2.from_angle(roundf(to.angle() / (PI / 4.0)) * (PI / 4.0))
	return Vector2i(roundi(toward.x), roundi(toward.y))
