class_name DeepLot
extends RefCounted
## A square of a wide dungeon's picture while it is built (Deep3D, DeepWork): its meshes' triangles, and what burns, glows and darkens in it, which
## DeepAir lays into one mesh each for the whole dungeon.

const SIDE: int = 16  ## IMPL: tiles
## What of it is built.
const ROCK: int = 1
const FLOOR: int = 2
const THINGS: int = 4
const ALL: int = 7
## On a post so thin nobody is hidden by it: where the picture is of whole dots no hole is cut in it (things.gdshader), which left a string of crumbs.
const THIN: Array[StringName] = [&"torch0", &"torch1"]
const WHOLE: Vector2 = Vector2(100, 0)  ## so much more in UV2, that it is known by
## One picture each that stands on the floor, and as round as what it is of: with the ground turned it faces who looks. Along the map's row, as what is built
## or hangs on a wall goes on standing, a bowl and a pot were seen to tip over.
const ROUND: Array[StringName] = [&"brazier", &"torch0", &"torch1", &"candles0", &"candles1", &"candles2", &"pots0", &"pots1", &"pots2", &"keg", &"drum_a", &"drum_b",
	&"pods0", &"pods1", &"pods2"]
## Of many such pictures among what is built: each of them by itself. Not the idol that fell: it is rolled over (its normal), and lies along the steps.
const SHRINES: Array[StringName] = [&"shrine", &"shrine_broken"]
## The pictures of the shrine: how far each turns, how much nearer it is drawn than it would be, and where it goes to the south. The cloth hangs down the altar's
## front. The idol goes half the way, as its robe lies on that altar: all the way the robe hung over the end of it. The skulls and the candles beside it are before that
## robe as they were. The bowls stood on the front edge of their posts, which from here was to the left of them.
const ON_ALTAR: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.5, 0.0, 0.0), Vector3(1.0, 0.3, 0.0), Vector3(1.0, 0.3, 0.0), Vector3(1.0, 0.3, 0.0), Vector3(1.0, 0.3, 0.0),
	Vector3(1.0, 0.3, -0.21), Vector3(1.0, 0.3, -0.21)]
const CARD: int = 6  ## a picture's corners
const ON_IT: float = 0.05  ## so near a picture a fire is one of its
## What holds a fire: how much that lights it, and how far down (units); BY_FIRE and more in UV2: it is known by that. PROVISIONAL (by eye): iron so dark that the
## fire over it seemed cut off in the air, more so a bowl, which stands out in the room.
const BURNS: Dictionary[StringName, float] = {&"brazier": 1.65, &"torch0": 1.0, &"torch1": 1.0}
const HEATS: float = 1.5
const BY_FIRE: float = 2.0

var turned: bool = false  ## DeepPlan.turned
var square: Vector2i
var parts: int
var cut: DeepCut
var sheet: DeepBag
var floor_bag: DeepBag
var things: DeepBag = DeepBag.new()
var fires: Array[Fire] = []
var shades: Array[Shade] = []
var soot: Array[Vector4] = []  ## on a wall: over which place, and up to which height
var warm: Array[Glow] = []
var motes: Array[Mote] = []
var lamps: Array[DeepLamps.Lamp] = []


class Fire:
	var at: Vector3
	var size: float
	var sort: int  ## DeepAir.Fire


class Shade:
	var at: Vector3
	var half: Vector2
	var strength: float


## Light that is painted on floor and wall, without a lamp.
class Glow:
	var at: Vector3
	var reach: float
	var tint: Color
	var strength: float
	var in_air: bool


class Mote:
	var at: Vector3
	var tint: Color
	var seed_of: float


func _init(p_square: Vector2i, p_parts: int = ALL) -> void:
	square = p_square
	parts = p_parts


## The square a tile is in.
static func of(c: Vector2i) -> Vector2i:
	return Vector2i(floori(c.x / float(SIDE)), floori(c.y / float(SIDE)))


## Builds its parts; on any thread, while nobody changes what it reads.
func build(plan: DeepPlan, shape: DeepShape, ground: DeepGround) -> void:
	var all: Rect2i = area()
	var own: Rect2i = all.intersection(Rect2i(Vector2i.ZERO, plan.size))
	if parts & ROCK:
		cut = DeepCut.new(plan, shape)
		var walls: DeepWalls = DeepWalls.new(cut)
		var drawn: Rect2i = all.intersection(Rect2i(Vector2i.ZERO, plan.size).grow(DeepShape.PAST))
		for y: int in range(drawn.position.y, drawn.end.y):
			for x: int in range(drawn.position.x, drawn.end.x):
				walls.tile(x, y)
		if plan.stairs.has_area() and of(plan.stairs.position) == square:
			DeepStairs.lay(cut)
	if parts & FLOOR:
		sheet = DeepFloor.sheet(plan, own)
		var lies: DeepFloor = DeepFloor.new(plan, ground)
		lies.lay(own)
		floor_bag = lies.bag
	if parts & THINGS:
		var stands: DeepThings = DeepThings.new(plan, self)
		for y: int in range(own.position.y, own.end.y):
			for x: int in range(own.position.x, own.end.x):
				stands.tile(x, y)


## Its parts in place of this one's.
func take(other: DeepLot) -> void:
	if other.parts & ROCK:
		cut = other.cut
	if other.parts & FLOOR:
		sheet = other.sheet
		floor_bag = other.floor_bag
	if other.parts & THINGS:
		things = other.things
		fires = other.fires
		shades = other.shades
		soot = other.soot
		warm = other.warm
		motes = other.motes
		lamps = other.lamps


func area() -> Rect2i:
	return Rect2i(square * SIDE, Vector2i(SIDE, SIDE))


## Lays piece `key` with its fires and its shades at `at`. `body` false: its mesh stands for itself (Cards3D).
func put(key: StringName, at: Vector3, mirrored: bool = false, big: float = 1.0, body: bool = true) -> void:
	var piece: DeepPieces.Piece = DeepPieces.of(StringName("things/" + key))
	var b: Basis = Basis.from_scale(Vector3(-big if mirrored else big, big, big))
	var t: Transform3D = Transform3D(b, at)
	var points: PackedVector3Array = t * piece.at
	var normals: PackedVector3Array = Transform3D(b, Vector3.ZERO) * piece.normal
	var burning: PackedVector3Array = PackedVector3Array()
	for f: DeepPieces.Fire in piece.fires:
		burning.append(t * f.at)
	if turned and (ROUND.has(key) or SHRINES.has(key)):
		var ways: Array[Vector3] = []
		if key == SHRINES[0]:
			ways = ON_ALTAR
		_face(piece, points, normals, burning, ways)
	if body:
		things.at.append_array(points)
		things.normal.append_array(normals)
		things.uv.append_array(piece.uv)
		things.uv2.append_array(piece.uv2 if key not in THIN else Transform2D(0.0, WHOLE) * piece.uv2)
		if BURNS.has(key) and not piece.fires.is_empty():
			_heat(piece, BURNS[key])
		things.tint.append_array(piece.tint)
	for i: int in burning.size():
		var fire: Fire = Fire.new()
		fire.at = burning[i]
		fire.size = piece.fires[i].size * big
		fire.sort = piece.fires[i].sort
		fires.append(fire)
	for s: DeepPieces.Shade in piece.shades:
		var shade: Shade = Shade.new()
		shade.at = t * s.at
		shade.half = s.half * big
		shade.strength = s.strength
		shades.append(shade)
	if piece.warm.w > 0.0:
		_glow(t * Vector3(piece.warm.x, piece.warm.y, piece.warm.z), piece.warm.w, DeepAir.CANDLE_LIGHT, DeepAir.CANDLE_FORCE, false)
	if piece.sick.w > 0.0:
		_glow(t * Vector3(piece.sick.x, piece.sick.y, piece.sick.z), piece.sick.w * DeepAir.SICK_REACH, DeepAir.SICK_LIGHT, DeepAir.SICK_FORCE, true)


## Each picture in `piece` turns to face who looks, and the fires on it with it: the first ones as `ways` has it, the others all the way.
func _face(piece: DeepPieces.Piece, points: PackedVector3Array, normals: PackedVector3Array, burning: PackedVector3Array, ways: Array[Vector3]) -> void:
	var boxes: Dictionary[int, AABB] = {}  # by its first corner
	for from: int in range(0, points.size() - CARD + 1, CARD):
		if piece.tint[from].a < 0.5 and piece.normal[from].is_equal_approx(Vector3.RIGHT):
			var box: AABB = AABB(points[from], Vector3.ZERO)
			for i: int in range(from + 1, from + CARD):
				box = box.expand(points[i])
			boxes[from] = box
	var way: Dictionary[int, Vector3] = {}
	for from: int in boxes:
		way[from] = ways[way.size()] if way.size() < ways.size() else Vector3(1.0, 0.0, 0.0)
	for i: int in burning.size():
		var its: int = -1  # the last it is on: candles stand before a skull
		for from: int in boxes:
			its = from if boxes[from].grow(ON_IT).has_point(burning[i]) else its
		if its >= 0:
			burning[i] = _faced(burning[i], boxes[its], way[its])
	for from: int in boxes:
		for i: int in range(from, from + CARD):
			points[i] = _faced(points[i], boxes[from], way[from])
			normals[i] = normals[i].rotated(Vector3.UP, MapCam.MA.yaw * way[from].x)


## Turned about the middle of the picture it is on. The right side, which goes back then, is drawn from as near as where it stood (it went into the step and
## the wall behind): nearer along the way one looks it is seen in the same place.
func _faced(p: Vector3, box: AABB, way: Vector3) -> Vector3:
	var middle: Vector3 = box.get_center()
	var back: Vector3 = MapCam.MA.back()
	var yaw: float = MapCam.MA.yaw * way.x
	return middle + Vector3(0.0, 0.0, way.z) + (p - middle).rotated(Vector3.UP, yaw) + back * ((p.x - box.position.x) / 2.0 * sin(yaw) / back.z + way.y)


## `piece`, laid last, is lit by its own fire, the more the nearer that is: things.gdshader's HOT.
func _heat(piece: DeepPieces.Piece, much: float) -> void:
	var from: int = things.uv2.size() - piece.at.size()
	for i: int in piece.at.size():
		things.uv2[from + i].y = BY_FIRE + much * clampf(1.0 - (piece.fires[0].at.y - piece.at[i].y) / HEATS, 0.0, 1.0)


func _glow(at: Vector3, reach: float, tint: Color, strength: float, in_air: bool) -> void:
	var g: Glow = Glow.new()
	g.at = at
	g.reach = reach
	g.tint = tint
	g.strength = strength
	g.in_air = in_air
	warm.append(g)


func mote(at: Vector3, tint: Color, seed_of: float) -> void:
	var m: Mote = Mote.new()
	m.at = at
	m.tint = tint
	m.seed_of = seed_of
	motes.append(m)
