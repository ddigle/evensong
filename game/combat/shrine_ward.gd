class_name ShrineWard
extends RefCounted
## What shows that a small shrine of the surface is kept (ShrineWatch): its own body glows in the violet of a priest's shield (fx_shield_f01), which players know
## as the heretics', and on the ground round its foot lies a ring for each keeper still up. Nothing hangs before it: whoever stands there hides the glow, or it
## would look like his own shield (four asked, #725). The ties from the keepers to its top are the 3D picture's. PROVISIONAL (by eye), no art.

const EDGE: Color = Color8(0x3b, 0x1f, 0x4d)
const PALE: Color = Color8(0xb4, 0x93, 0xcf)
## The body's tint: over 1 it shines (solid.gdshader), and how much of that comes and goes, in how many ticks; a blow that only half goes through.
const TINT: Color = Color(1.5, 0.75, 2.3)
const PULSE: float = 0.15
const PULSE_TICKS: int = 90
const STRUCK: Color = Color(2.2, 1.8, 3.2)
## The rings (px about the middle of its solid, 29 wide and 18 deep, whose front is its tile's edge): the first, how much farther out each more lies, how wide.
const FOOT: Vector2 = Vector2(8, 7)
const RING_PX: float = 17.0
const RING_STEP: float = 5.0
const RING_WIDE: float = 2.0
const RINGS_MAX: int = 4


## Those of `a` up who keep the shrine on tile `c`.
static func keepers(a: Arena, c: Vector2i) -> int:
	var n: int = 0
	for h: HereticSim in a.heretics:
		if h.keeper:
			var s: CorruptionSpread.Source = ShrineWatch.kept_by(a.spread, h)
			n += 1 if s != null and s.rect.position == c else 0
	return n


## The colour of a shrine's body at tick `clock`, struck just now (`flash`) or not, kept or not.
static func tint(kept: bool, flash: bool, clock: int) -> Color:
	if not kept:
		return Player.HIT_FLASH if flash else Color.WHITE
	return STRUCK if flash else Color.WHITE.lerp(TINT, 1.0 - PULSE * (0.5 + 0.5 * sin(TAU * clock / PULSE_TICKS)))


## The rings on the ground, of every shrine of `a` that is kept.
static func draw_rings(ci: CanvasItem, a: Arena) -> void:
	for i: int in a.spread.standing_shrines():
		var c: Vector2i = a.spread.sources[i].rect.position
		var at: Vector2 = Vector2(c * Config.TILE) + FOOT
		for k: int in mini(keepers(a, c), RINGS_MAX):
			var r: float = RING_PX + RING_STEP * k
			ci.draw_arc(at, r, 0.0, TAU, 48, EDGE, RING_WIDE + 2.0)
			ci.draw_arc(at, r, 0.0, TAU, 48, PALE, RING_WIDE)


## Whether anybody of `a` keeps one.
static func any(a: Arena) -> bool:
	return a.spread != null and a.heretics.any(func(h: HereticSim) -> bool: return h.keeper and h.alive())
