class_name ShrineWard
extends RefCounted
## What shows that a shrine is kept (ShrineWatch): its own body glows in the violet of a priest's shield (fx_shield_f01), which players know
## as the heretics', and on the ground round its foot lies a ring for each keeper still up. Nothing hangs before it: whoever stands there hides the glow, or it
## would look like his own shield (four asked, #725). The ties from the keepers to its top are the 3D picture's, and so are the rings where that is of whole dots
## (OurRings3D: here they are four px wide, sixteen dots). PROVISIONAL (by eye), no art.

const EDGE: Color = Color8(0x3b, 0x1f, 0x4d)
const PALE: Color = Color8(0xb4, 0x93, 0xcf)
## The body's tint: over 1 it shines (solid.gdshader), and how much of that comes and goes, in how many ticks; a blow that only half goes through.
const TINT: Color = Color(1.5, 0.75, 2.3)
const PULSE: float = 0.15
const PULSE_TICKS: int = 90
const STRUCK: Color = Color(2.2, 1.8, 3.2)
## The rings: the first (px about the middle of a small shrine's solid, 29 wide and 18 deep, whose front is its tile's edge; about the middle of the altar's
## place, 48 by 32), how much farther out each more lies, how wide.
const FOOT: Vector2 = Vector2(8, 7)
const RING_PX: float = 17.0
const ALTAR_RING_PX: float = 30.0
const RING_STEP: float = 5.0
const RING_WIDE: float = 2.0
const RINGS_MAX: int = 4


## Those of `a` up who keep the shrine whose rect begins on tile `c`.
static func keepers(a: Arena, c: Vector2i) -> int:
	var n: int = 0
	for h: HereticSim in a.heretics:
		if h.keeper:
			var at: Rect2i = ShrineWatch.kept_by(a, h)
			n += 1 if at.has_area() and at.position == c else 0
	return n


## The colour of a shrine's body at tick `clock`, struck just now (`flash`) or not, kept or not.
static func tint(kept: bool, flash: bool, clock: int) -> Color:
	if not kept:
		return Player.HIT_FLASH if flash else Color.WHITE
	return STRUCK if flash else Color.WHITE.lerp(TINT, 1.0 - PULSE * (0.5 + 0.5 * sin(TAU * clock / PULSE_TICKS)))


## The rings on the ground, of every shrine of `a` that is kept: where each has its middle (world px), and how far out it lies.
static func rings(a: Arena) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not any(a):
		return out
	for on: Rect2i in ShrineWatch.stones(a):
		var small: bool = on.size == Vector2i.ONE
		var at: Vector2 = Vector2(on.position * Config.TILE) + FOOT if small else ShrineWatch.middle(on)
		for k: int in mini(keepers(a, on.position), RINGS_MAX):
			out.append(Vector3(at.x, at.y, (RING_PX if small else ALTAR_RING_PX) + RING_STEP * k))
	return out


static func draw_rings(ci: CanvasItem, a: Arena) -> void:
	for ring: Vector3 in rings(a):
		ci.draw_arc(Vector2(ring.x, ring.y), ring.z, 0.0, TAU, 48, EDGE, RING_WIDE + 2.0)
		ci.draw_arc(Vector2(ring.x, ring.y), ring.z, 0.0, TAU, 48, PALE, RING_WIDE)


## Whether anybody of `a` keeps one.
static func any(a: Arena) -> bool:
	return a.heretics.any(func(h: HereticSim) -> bool: return h.keeper and h.alive())
