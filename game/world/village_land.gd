class_name VillageLand
extends RefCounted
## How high the river village's ground lies (layout.json "land", made by tools/village/river.py from the plan): a low meadow, the hill's terrace behind
## it that falls to the meadow again under the wood at the map's north edge, ramps and stairs up to it, the beds of its two streams and the pond. For the view only: the rules know nothing of heights, the cells
## at the terrace's edge block.
##
## Worked out in tiles from the altar's middle (x to the right, z to the viewer): one is a unit of the 3D view too. `height_at` is the ground, `feet_at`
## where someone's feet are: on the planks of a bridge or the dock, and at the water's rim, not on its bed.

const TILE: float = Config.TILE
## How far from the water's line the bank begins to go down, over how far, and how deep the bed is (tiles).
const BANK: float = 0.12
const BANK_RUN: float = 0.35
const BED: float = 0.45
## How round the corner is where the stream runs into the pond (tiles), and how much nearer than BANK the water may be for it.
const MOUTH: float = 0.9
const REACH: float = BANK + MOUTH / 4.0
## How near the water the feet stay on its rim (tiles), and how far over it (units).
const RIM: float = 0.3
const RIM_UP: float = 0.03
## The heights are worked out so far apart for the view (px).
const STEP: int = 4

## The altar's middle: the middle of this village cell.
var middle: Vector2 = Vector2.ZERO
## The terrace's height.
var up: float = 0.0
## The terrace's front edge, x from, x to, z, from west to east without a gap; on a ramp its upper end.
var edges: Array[Vector3] = []
## x from, x to, z of the upper end, z of the lower.
var ramps: Array[Vector4] = []
## How wide the grass slopes at the terrace's west and east end are.
var flank: float = 1.0
## The terrace falls behind: from its whole height at z `back.y` to nothing at `back.x`.
var back: Vector2 = Vector2.ZERO
## North of this z the upper water lies, south of it the lower.
var split: float = 0.0
## The streams' middles with half their width (x, z, half), and the still waters (x, z, half width, half depth): the spring, the fall's pool, the pond.
var upper: Array[Vector3] = []
var lower: Array[Vector3] = []
var pools: Array[Vector4] = []
## The water's height, in the lower stream and the pond and in the upper stream.
var water: Vector2 = Vector2.ZERO
## The planks over the water: their middle and half their length and breadth (x, z), their height there and how much lower they are at their ends.
var decks: Array[Rect2] = []
var deck_tops: Array[Vector2] = []
var _upper_box: Rect2 = Rect2()
var _lower_box: Rect2 = Rect2()
var _feet: PackedFloat32Array = []


static func of(d: Dictionary) -> VillageLand:
	var l: VillageLand = VillageLand.new()
	var m: Array = d["middle"]
	l.middle = Vector2(Village.real(m[0]), Village.real(m[1]))
	l.up = Village.real(d["up"])
	l.flank = Village.real(d["flank"])
	var b: Array = d["back"]
	l.back = Vector2(Village.real(b[0]), Village.real(b[1]))
	l.split = Village.real(d["split"])
	for a: Array in d["edges"]:
		l.edges.append(_three(a))
	for a: Array in d["ramps"]:
		l.ramps.append(_four(a))
	for a: Array in d["upper"]:
		l.upper.append(_three(a))
	for a: Array in d["lower"]:
		l.lower.append(_three(a))
	for a: Array in d["pools"]:
		l.pools.append(_four(a))
	var w: Array = d["water"]
	l.water = Vector2(Village.real(w[0]), Village.real(w[1]))
	for a: Array in d["decks"]:
		var half: Vector2 = Vector2(Village.real(a[2]), Village.real(a[3]))
		l.decks.append(Rect2(Vector2(Village.real(a[0]), Village.real(a[1])) - half, half * 2.0))
		l.deck_tops.append(Vector2(Village.real(a[4]), Village.real(a[5])))
	l._upper_box = _box(l.upper, [l.pools[0]])
	l._lower_box = _box(l.lower, [l.pools[1], l.pools[2]])
	return l


## Gives the 3D view's ground the heights of the feet in the village `r` (world px).
func heights_into(g: Ground3D, r: Rect2) -> void:
	var w: int = int(r.size.x) / STEP + 1
	var h: int = int(r.size.y) / STEP + 1
	if _feet.is_empty():
		work_out(r.size)
	g.set_heights(_feet, w, h, STEP, r.size, r.position)


## The heights of the feet in a village of `size` px, which has one size: once. It may be on another thread (Town3D.ask).
func work_out(size: Vector2) -> void:
	var w: int = int(size.x) / STEP + 1
	var h: int = int(size.y) / STEP + 1
	var all: PackedFloat32Array = []
	all.resize(w * h)
	for y: int in h:
		for x: int in w:
			all[y * w + x] = feet_at(Vector2(x, y) * STEP) / Ground3D.PX
	_feet = all


## Height of whoever stands at village px `px`.
func feet_at(px: Vector2) -> float:
	var g: float = height_at(px)
	var p: Vector2 = px / TILE - Vector2(0.5, 0.5) - middle
	if g < _hill(p) * up and _water(p) < RIM:
		g = (water.y if p.y < split else water.x) + RIM_UP
	for i: int in decks.size():
		if decks[i].has_point(p):
			var along: float = (p.x - decks[i].get_center().x) / decks[i].size.x * 2.0
			g = maxf(g, deck_tops[i].x - deck_tops[i].y * along * along)
	return g


## Whether village px `px` is water.
func is_wet(px: Vector2) -> bool:
	return _water(px / TILE - Vector2(0.5, 0.5) - middle) < 0.0


## How far (tiles) village px `px` lies from the running water of a stream (0: in it). The spring, the fall's pool and the pond stand still.
func to_stream(px: Vector2) -> float:
	var p: Vector2 = px / TILE - Vector2(0.5, 0.5) - middle
	return maxf(minf(_stream(p, upper), _stream(p, lower)), 0.0)


## How far (tiles) village px `px` lies from the fall, where the upper stream drops into the lower one.
func to_fall(px: Vector2) -> float:
	return (px / TILE - Vector2(0.5, 0.5) - middle).distance_to(Vector2(upper[-1].x, split))


## Height (units of the 3D view) of the ground at village px `px` (from the village's cell (0, 0)'s corner); beyond the village as the plan runs on.
func height_at(px: Vector2) -> float:
	var p: Vector2 = px / TILE - Vector2(0.5, 0.5) - middle
	var g: float = _hill(p) * up
	var box: Rect2 = _upper_box if p.y < split else _lower_box
	if box.has_point(p):
		var w: float = _water(p)
		if w < BANK:
			g -= BED * clampf((BANK - w) / BANK_RUN, 0.0, 1.0)
	return g


## How much of the terrace's height the ground at `p` has (0 .. 1).
func _hill(p: Vector2) -> float:
	var t: float = 1.0 if p.y < _edge(p.x) else 0.0
	for r: Vector4 in ramps:
		if p.x >= r.x and p.x < r.y:
			t = clampf((r.w - p.y) / (r.w - r.z), 0.0, 1.0)
	return t * smoothstep(0.0, 1.0, minf(p.x - edges[0].x + flank, edges[edges.size() - 1].y + flank - p.x) / flank) * smoothstep(back.x, back.y, p.y)


func _edge(x: float) -> float:
	for e: Vector3 in edges:
		if x < e.y:
			return e.z
	return edges[edges.size() - 1].z


## How far `p` lies from the water's line (less than 0: in the water).
func _water(p: Vector2) -> float:
	if p.y < split:
		return minf(_stream(p, upper), _pool(p, pools[0]))
	var run: float = _stream(p, lower)
	var pond: float = _pool(p, pools[2])
	var h: float = clampf(0.5 + 0.5 * (pond - run) / MOUTH, 0.0, 1.0)
	return minf(lerpf(pond, run, h) - MOUTH * h * (1.0 - h), _pool(p, pools[1]))


static func _stream(p: Vector2, line: Array[Vector3]) -> float:
	var best: float = INF
	for i: int in line.size() - 1:
		var a: Vector2 = Vector2(line[i].x, line[i].y)
		var d: Vector2 = Vector2(line[i + 1].x, line[i + 1].y) - a
		var t: float = clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + d * t) - lerpf(line[i].z, line[i + 1].z, t))
	return best


static func _pool(p: Vector2, q: Vector4) -> float:
	return (((p - Vector2(q.x, q.y)) / Vector2(q.z, q.w)).length() - 1.0) * minf(q.z, q.w)


## Where the ground may lie lower for the water of `line` and `still`.
static func _box(line: Array[Vector3], still: Array[Vector4]) -> Rect2:
	var r: Rect2 = Rect2(line[0].x, line[0].y, 0.0, 0.0)
	for v: Vector3 in line:
		r = r.merge(Rect2(v.x, v.y, 0.0, 0.0).grow(v.z + REACH))
	for q: Vector4 in still:
		var far: float = maxf(q.z, q.w) / minf(q.z, q.w) * REACH  # _pool counts by the short half
		r = r.merge(Rect2(q.x - q.z, q.y - q.w, 2.0 * q.z, 2.0 * q.w).grow(far))
	return r


static func _three(a: Array) -> Vector3:
	return Vector3(Village.real(a[0]), Village.real(a[1]), Village.real(a[2]))


static func _four(a: Array) -> Vector4:
	return Vector4(Village.real(a[0]), Village.real(a[1]), Village.real(a[2]), Village.real(a[3]))
