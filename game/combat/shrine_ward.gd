class_name ShrineWard
extends RefCounted
## What shows that a small shrine of the surface is kept (ShrineWatch): a ring round it for each keeper still up, and from each a row of drops that run along
## the ground to it. In the colours of a priest's shield (fx_shield_f01), which players know as the heretics' own. PROVISIONAL (by eye), drawn in code (no art).

const EDGE: Color = Color8(0x3b, 0x1f, 0x4d)
const DEEP: Color = Color8(0x8a, 0x5f, 0xb0)
const PALE: Color = Color8(0xb4, 0x93, 0xcf)
const BRIGHT: Color = Color8(0xef, 0xe8, 0xd6)
## The first ring round the shrine's picture (its middle from the middle of its tile's lower edge; half its size), and how much larger each more is.
const MIDDLE: Vector2 = Vector2(0, -16)
const HALF: Vector2 = Vector2(13, 17)
const RING_STEP: float = 3.0
const RINGS_MAX: int = 4
## The drops: px between them, how far one runs a tick, and where they begin and end (px from the feet and from the shrine's middle).
const DROP_PX: float = 9.0
const DROP_SPEED: float = 0.5
const FROM_FEET_PX: float = 8.0
const TO_SHRINE_PX: float = 12.0


## Those of `a` up who keep the shrine on tile `c`.
static func keepers(a: Arena, c: Vector2i) -> int:
	var n: int = 0
	for h: HereticSim in a.heretics:
		if h.keeper:
			var s: CorruptionSpread.Source = ShrineWatch.kept_by(a.spread, h)
			n += 1 if s != null and s.rect.position == c else 0
	return n


## `up` rings on `ci`, whose origin is the middle of the lower edge of the shrine's tile.
static func draw_rings(ci: CanvasItem, up: int) -> void:
	for k: int in mini(up, RINGS_MAX):
		var half: Vector2 = HALF + Vector2.ONE * RING_STEP * k
		var n: int = ceili(TAU * half.y)
		var at: Array[Vector2] = []
		for i: int in n:
			at.append((MIDDLE + Vector2.from_angle(TAU * i / n) * half).round())
		for p: Vector2 in at:
			ci.draw_rect(Rect2(p, Vector2(2, 2)), EDGE)
		for p: Vector2 in at:
			ci.draw_rect(Rect2(p, Vector2.ONE), BRIGHT if p.y < MIDDLE.y - half.y * 0.6 else PALE)


## The drops on the ground, tick `clock`.
static func draw_ties(ci: CanvasItem, a: Arena, clock: int) -> void:
	for h: HereticSim in a.heretics:
		var s: CorruptionSpread.Source = ShrineWatch.kept_by(a.spread, h) if h.keeper else null
		if s == null:
			continue
		var way: Vector2 = s.centre_px() - h.pos
		var far: float = way.length() - TO_SHRINE_PX
		var d: float = FROM_FEET_PX + fmod(clock * DROP_SPEED, DROP_PX)
		while d < far:
			var p: Vector2 = (h.pos + way.normalized() * d).round() - Vector2.ONE
			ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(4, 4)), EDGE)
			ci.draw_rect(Rect2(p, Vector2(2, 2)), PALE)
			d += DROP_PX


## Whether anybody of `a` keeps one (the ground is drawn anew each time then).
static func any(a: Arena) -> bool:
	return a.spread != null and a.heretics.any(func(h: HereticSim) -> bool: return h.keeper and h.alive())
