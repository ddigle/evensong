class_name DeepSign
extends RefCounted
## One warning on a wide dungeon's floor (DeepWarn), in the flat game's px and by where somebody's feet are: what the fight's own rules hit (covers()), and
## what warn.gdshader draws. Both go by the same numbers, which come from the fight.

## As warn.gdshader has them.
enum Shape {LINE, LANE, ARC, CIRCLE, OVAL, RING, FLASH, LINK}

var shape: Shape
var at: Vector2  # the middle; of a line and a lane where it begins
var dir: Vector2 = Vector2.RIGHT
var length: float = 0.0
var wide: float = 0.0  # a radius, half a lane's width
var arc_deg: float = 0.0
var fill: float = 0.0  # 0 just begun .. 1 lands now
var round_ends: bool = false  # a body runs along the lane, it reaches as far before and behind it as aside
var great: bool = false  # a boss's
var up: float = 0.0  # a flash's height


static func line(p_at: Vector2, p_dir: Vector2, p_length: float, p_fill: float) -> DeepSign:
	return _of(Shape.LINE, p_at, p_dir, p_length, 0.0, p_fill)


static func lane(p_at: Vector2, p_dir: Vector2, p_length: float, half: float, p_fill: float) -> DeepSign:
	return _of(Shape.LANE, p_at, p_dir, p_length, half, p_fill)


static func run(p_at: Vector2, p_dir: Vector2, p_length: float, radius: float, p_fill: float) -> DeepSign:
	var s: DeepSign = _of(Shape.LANE, p_at, p_dir, p_length, radius, p_fill)
	s.round_ends = true
	return s


static func arc(p_at: Vector2, p_dir: Vector2, reach: float, deg: float, p_fill: float) -> DeepSign:
	var s: DeepSign = _of(Shape.ARC, p_at, p_dir, 0.0, reach, p_fill)
	s.arc_deg = deg
	return s


static func circle(p_at: Vector2, radius: float, p_fill: float) -> DeepSign:
	return _of(Shape.CIRCLE, p_at, Vector2.RIGHT, 0.0, radius, p_fill)


## A thin dotted line from who sends it to the edge of what lands somewhere; null: he stands on it.
static func link(from: Vector2, to: DeepSign) -> DeepSign:
	var l: float = from.distance_to(to.at) - to.wide
	return _of(Shape.LINK, from, from.direction_to(to.at), l, 0.0, to.fill) if l > Config.TILE / 2.0 else null


## Nothing that hurts: the player's own, or (`prayer`) the gold one of heretics at prayer.
static func ring(p_at: Vector2, radius: float, prayer: bool = false) -> DeepSign:
	return _of(Shape.RING, p_at, Vector2.RIGHT, 0.0, radius, 1.0 if prayer else 0.0)


static func flash(p_at: Vector2, p_up: float, size: float) -> DeepSign:
	var s: DeepSign = _of(Shape.FLASH, p_at, Vector2.RIGHT, 0.0, size, 0.0)
	s.up = p_up
	return s


static func _of(p_shape: Shape, p_at: Vector2, p_dir: Vector2, p_length: float, p_wide: float, p_fill: float) -> DeepSign:
	var s: DeepSign = DeepSign.new()
	s.shape = p_shape
	s.at = p_at
	s.dir = p_dir
	s.length = p_length
	s.wide = p_wide
	s.fill = clampf(p_fill, 0.0, 1.0)
	return s


## Whether the filled shape lies on `feet` (a line has none: it shows a bolt's way).
func covers(feet: Vector2) -> bool:
	var v: Vector2 = feet - at
	match shape:
		Shape.LANE:
			var along: float = v.dot(dir)
			var aside: float = absf(v.cross(dir))
			if round_ends:
				return Vector2(along - clampf(along, 0.0, length), aside).length() <= wide
			return along >= 0.0 and along <= length and aside <= wide
		Shape.ARC:
			return v.length() <= wide and absf(dir.angle_to(v)) <= deg_to_rad(arc_deg) / 2.0
		Shape.CIRCLE:
			return v.length() <= wide
	return false
