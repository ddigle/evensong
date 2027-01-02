class_name DeepFloor
extends RefCounted
## What lies on a wide dungeon's floor (Deep3D): the sheet the paving is drawn on (ground.gdshader), the footing of worked stones under the walls, and small
## things: bones and chips by rule, the second's fallen heaps (DeepSpots), and the first dungeon's litter where the game lays it (DeepPlan.lies).

## By DecorView.CAVE_DECOR's pictures.
const LITTER: Array[StringName] = [&"pebbles_a", &"pebbles_b", &"stone_a", &"rubble_a", &"ashes", &"bone", &"scraps", &"bones", &"ribs", &"pots", &"skull", &"horned"]
## They look at the viewer or aside, never away.
const LOOKERS: Array[StringName] = [&"skull", &"horned", &"ribs"]
const SWEPT: Array[StringName] = [&"bones", &"skull", &"scraps", &"bone", &"ribs", &"pots", &"horned", &"ashes"]
const FALLEN: Array[StringName] = [&"pebbles_a", &"stone_a", &"stone_b", &"chips"]
const SPLINTERS: int = 7  ## PROVISIONAL (by eye): about a fallen heap
const DOT: float = DeepCut.DOT
## IMPL (the shapes the art was made for), in units: the stones of the footing are so long, their worn edge; what is lower than LOW stands wholly out of the
## floor, a higher thing sinks in by FIGURE times the rest (people walk through it).
const STONE: float = 0.82
const WORN: float = 0.045
const LOW: float = 0.12
const FIGURE: float = 51.0 / 32.0
## What the pictures of the buried room (BuriedRoom.RELICS) are here, by their number: pieces, where from the middle of the tile, turned by so many
## quarters. They stand out of the floor and are larger than the litter, so that the room has something to tell when it falls open. In the row by the wall
## they lie on the strip under it, where nobody walks. PROVISIONAL (by eye).
const RELICS: Dictionary[int, Array] = {
	10: [[&"skull", Vector2.ZERO, 0]], POT: [], 6: [[&"scraps", Vector2.ZERO, 0]],
	4: [[&"ashes", Vector2.ZERO, 0], [&"stone_a", Vector2(-0.38, 0.1), 1], [&"stone_b", Vector2(0.38, -0.12), 2], [&"stone_b", Vector2(0.12, 0.28), 3]],
	3: [[&"rubble_b", Vector2.ZERO, 0], [&"stone_a", Vector2(0.1, 0.62), 2]], 0: [[&"pebbles_a", Vector2.ZERO, 0]]}
const POT: int = 9  ## it stands against the wall (DeepThings)
const RELIC_SIZE: float = 2.0
const TO_THE_WALL: float = -0.62
const FOOTING: Array[Color] = [Color("#6E5E50"), Color("#5F5B66")]

var bag: DeepBag = DeepBag.new()
var _plan: DeepPlan
var _ground: DeepGround
var _own: String  # what this dungeon's own stones are called


func _init(plan: DeepPlan, ground: DeepGround) -> void:
	_plan = plan
	_ground = ground
	_own = "2" if plan.second else "1"


## The floor of these tiles, one long piece a row; `into` without colours.
static func sheet(plan: DeepPlan, area: Rect2i) -> DeepBag:
	var out: DeepBag = DeepBag.new()
	for y: int in range(area.position.y, area.end.y):
		var x: int = area.position.x
		while x < area.end.x:
			if plan.rock(x, y):
				x += 1
				continue
			var from: int = x
			while x < area.end.x and not plan.rock(x, y):
				x += 1
			out.pane(Vector3(from, 0, y), Vector3(x, 0, y), Vector3(x, 0, y + 1), Vector3(from, 0, y + 1), Color.WHITE, Vector2.ZERO)
	return out


func lay(area: Rect2i) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var k: DeepPlan.Kind = _plan.kind(x, y)
			if k == DeepPlan.Kind.FOOT:
				_footing(x, y)
			if k == DeepPlan.Kind.FOOT or k == DeepPlan.Kind.OPEN:
				_lies_about(x, y, k)
	if _plan.second:
		return
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var it: int = _plan.lies(x, y)
			if _plan.is_relic(Vector2i(x, y)):
				_relic(it, x, y)
			elif it >= 0:
				_put(LITTER[it], Vector2(x + 0.5, y + 0.5), x + 31, y)


func _relic(number: int, x: int, y: int) -> void:
	var by_wall: float = TO_THE_WALL if _plan.kind(x, y - 1) == DeepPlan.Kind.FOOT else 0.0
	for row: Array in RELICS[number]:
		var what: StringName = row[0]
		var off: Vector2 = row[1]
		var turn: int = row[2]
		_lay(what, Vector3(x + 0.5 + off.x, 0.004, y + 0.5 + by_wall + off.y), turn, RELIC_SIZE)


## Turned by quarters.
func _put(what: StringName, p: Vector2, hx: int, hy: int, up: float = 0.0) -> void:
	var piece: DeepPieces.Piece = _piece(what)
	var turn: int = int(DeepPlan.hash01(hx + 7, hy + 91) * 4.0)
	if LOOKERS.has(what):
		turn = [0, 0, 3, 1][turn]
	var sink: float = maxf(piece.high - LOW, 0.0) * FIGURE if _plan.kind(int(p.x), int(p.y)) == DeepPlan.Kind.OPEN else 0.0
	_lay(what, Vector3(p.x, 0.004 - ceilf(sink / DOT) * DOT + up, p.y), turn)


func _piece(what: StringName) -> DeepPieces.Piece:
	var key: StringName = StringName("floor/" + what)
	return DeepPieces.of(key if DeepPieces.has(key) else StringName(key + _own))


func _lay(what: StringName, at: Vector3, turn: int, times: float = 1.0) -> void:
	var piece: DeepPieces.Piece = _piece(what)
	var b: Basis = Basis(Vector3.UP, turn * PI / 2.0)
	bag.at.append_array(Transform3D(b.scaled(Vector3.ONE * times), Vector3(snappedf(at.x, DOT), at.y, snappedf(at.z, DOT))) * piece.at)
	bag.normal.append_array(Transform3D(b, Vector3.ZERO) * piece.normal)
	if _plan.third and not what.begins_with("pods"):  # splinters of its own dark rock
		for c: Color in piece.tint:
			bag.tint.append(Color(DeepThird.LITTER * minf(c.get_luminance(), 1.0), c.a))
	else:
		bag.tint.append_array(piece.tint)
	bag.uv.append_array(piece.uv)
	bag.uv2.append_array(piece.uv2)


## By rule: chips where the paving breaks, bones swept to the foot of the walls, pods on sick ground. Dug floor stays bare: there it would look like something
## to pick up.
func _lies_about(x: int, y: int, k: DeepPlan.Kind) -> void:
	if _plan.held(x, y) or _plan.dug(x, y) or _plan.third and _plan.by_lava(x, y):
		return
	var spot: DeepSpots.Spot = _plan.spots.by_tile.get(Vector2i(x, y))
	if spot != null and spot.what == DeepSpots.What.FALL:
		_heap(spot, x, y)
		return
	var a: float = DeepPlan.hash01(x + 1201, y + 77)
	var b: float = DeepPlan.hash01(x + 55, y + 1409)
	var c: float = DeepPlan.hash01(x + 903, y + 311)
	var p: Vector2 = Vector2(x + 0.3 + 0.4 * b, y + 0.3 + 0.4 * c)
	var pods: StringName = &"pods_a" if b < 0.6 else &"pods_b"
	if _plan.sick(x, y):
		if a < 0.17 and _ground.sick_at(p) > 0.6:
			_put(pods, p, x, y)
		return
	var side: Vector2 = p
	var west: bool = _plan.rock(x - 1, y)
	var east: bool = _plan.rock(x + 1, y)
	var south: bool = _plan.rock(x, y + 1)
	if west and (not east or b < 0.5):
		side.x = x + 0.24
	elif east:
		side.x = x + 0.76
	elif south:
		side.y = y + 0.62
	if k == DeepPlan.Kind.FOOT:
		side.y = y + 0.24 + 0.2 * c
		_on_footing(x, y, side, a, b, c, pods)
		return
	var broken: float = _ground.earth_at(p)
	if (west or east or south) and a < 0.20:
		var what: StringName = &"pebbles_a" if c < 0.6 else &"stone_b"
		if not _plan.second and b < 0.55:
			what = &"scraps" if b < 0.35 else &"bone"
		_put(what, side, x, y)
	elif broken > 0.42 and broken < 0.8 and a > 0.72:
		_put(&"chips" if b < 0.6 else &"pebbles_b", p, x, y)


## What fell from the vault, and its splinters about it.
func _heap(s: DeepSpots.Spot, x: int, y: int) -> void:
	_put(&"rubble_a", s.at + Vector2(-0.35, -0.1), x, y)
	_put(&"rubble_b", s.at + Vector2(0.45, 0.15), x + 3, y)
	_put(&"stone_a", s.at + Vector2(-0.05, 0.5), x + 5, y)
	for i: int in SPLINTERS:
		var way: Vector2 = Vector2.from_angle(TAU * (i + 0.7 * DeepPlan.hash01(x + i * 17, y + 5)) / SPLINTERS) * Vector2(1.0, 0.75)
		var p: Vector2 = s.at + way * s.reach * (0.95 + 0.5 * DeepPlan.hash01(x + 9, y + i * 23))
		if _plan.made_open(floori(p.x), floori(p.y)) and not _plan.lava.has(Vector2i(p.floor())):
			var pick: float = DeepPlan.hash01(x + i * 31, y + 77)
			_put(&"stone_a" if pick < 0.25 else &"stone_b" if pick < 0.5 else &"chips" if pick < 0.75 else &"pebbles_a", p, x + i, y)


func _on_footing(x: int, y: int, at: Vector2, a: float, b: float, c: float, pods: StringName) -> void:
	if _plan.first_lamps.has(Vector2i(x, y - 1)) or _plan.lamps.has(Vector2i(x, y - 1)):
		return
	var what: StringName = &""
	if _plan.second:  # nobody was buried here: fallen stone, and pods where the floor before it is sick
		if _plan.sick(x, y + 1) and a < 0.25:
			what = pods
		elif a < 0.22:
			what = FALLEN[int(c * FALLEN.size())]
	elif a < 0.22:
		what = SWEPT[int(c * SWEPT.size())]
	elif a < 0.40:
		what = &"pebbles_a" if b < 0.5 else &"stone_b"
	if what != &"":
		_put(what, at, x, y, _footing_high(at.x, y))


# ---- the footing: laid by its place in the world; a stone belongs to the tile its middle is in, and ends where the strip under the wall ends

static func _joint(i: int, y: int) -> float:
	return i * STONE + 0.34 * DeepPlan.hash01(i + 4001, y + 17)


static func _footing_high(x: float, y: int) -> float:
	var i: int = floori(x / STONE)
	if _joint(i, y) > x:
		i -= 1
	return (0.13 + 0.05 * DeepPlan.hash01(i + 61, y + 5)) * (0.55 if DeepPlan.hash01(i + 9, y + 2003) < 0.16 else 1.0)


func _has_footing(x: int, y: int) -> bool:
	return _plan.kind(x, y) == DeepPlan.Kind.FOOT and not _plan.dug(x, y) and not _plan.held(x, y)


func _footing(x: int, y: int) -> void:
	if not _has_footing(x, y):
		return
	if _plan.third:
		DeepThird.stubs(self, x, y)
		return
	for i: int in range(floori(x / STONE) - 1, floori((x + 1) / STONE) + 2):
		var a: float = _joint(i, y)
		var b: float = _joint(i + 1, y)
		if not _has_footing(floori(a), y):
			a = maxf(a, floorf(a) + 1.0)
		if not _has_footing(floori(b), y):
			b = minf(b, floorf(b))
		var mid: float = (a + b) / 2.0
		if b - a < 0.12 or floori(mid) != x:
			continue
		var deep: float = 0.55 + 0.11 * DeepPlan.hash01(i + 777, y) - (0.14 if DeepPlan.hash01(i + 9, y + 2003) < 0.16 else 0.0)
		_stone(Vector2(a + 0.02, b - 0.02), Vector2(y - 0.02, y + deep), _footing_high(mid, y), FOOTING[int(_plan.second)] * (0.90 + 0.20 * DeepPlan.hash01(i + 313, y + 9)),
			DeepPlan.hash01(i, y + 41), (DeepPlan.hash01(i + 5, y + 71) - 0.5) * 0.07)


## A worked stone over `x` and `z` (from, to), `up` high; `skew`: its front is not quite straight.
func _stone(x: Vector2, z: Vector2, up: float, tint: Color, own: float, skew: float) -> void:
	var f0: float = z.y - skew
	var f1: float = z.y + skew
	var t: PackedVector3Array = [Vector3(x.x + WORN, up, z.x), Vector3(x.y - WORN, up, z.x), Vector3(x.y - WORN, up, f1 - WORN), Vector3(x.x + WORN, up, f0 - WORN)]
	var e: PackedVector3Array = [Vector3(x.x, up - WORN, z.x), Vector3(x.y, up - WORN, z.x), Vector3(x.y, up - WORN, f1), Vector3(x.x, up - WORN, f0)]
	var b: PackedVector3Array = [Vector3(x.x, 0, z.x), Vector3(x.y, 0, z.x), Vector3(x.y, 0, f1), Vector3(x.x, 0, f0)]
	_four(t[0], t[1], t[2], t[3], Vector3.UP, tint, own)
	_four(t[3], t[2], e[2], e[3], Vector3(0, 0.75, 0.66), tint * 1.06, own)
	_four(e[3], e[2], b[2], b[3], Vector3(0, 0.12, 0.99), tint * 0.80, own)
	_four(t[2], t[1], e[1], e[2], Vector3(0.66, 0.75, 0), tint * 1.04, own)
	_four(e[2], e[1], b[1], b[2], Vector3.RIGHT, tint * 0.75, own)
	_four(t[0], t[3], e[3], e[0], Vector3(-0.66, 0.75, 0), tint * 1.04, own)
	_four(e[0], e[3], b[3], b[0], Vector3.LEFT, tint * 0.75, own)


func _four(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, tint: Color, own: float) -> void:
	tint.a = 1.0
	for p: Vector3 in [a, b, c, a, c, d] as Array[Vector3]:
		bag.corner(p, n.normalized(), Vector2.ZERO, Vector2(1.0, own), tint)
