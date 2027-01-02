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
## What holds a fire: how much that lights it, and how far down (units); BY_FIRE and more in UV2: it is known by that. PROVISIONAL (by eye): iron so dark that the
## fire over it seemed cut off in the air, more so a bowl, which stands out in the room.
## One picture each that stands on the floor, and as round as what it is of: with the ground turned it faces who looks. Along the map's row, as what is built
## or hangs on a wall goes on standing, a bowl and a pot were seen to tip over.
const ROUND: Array[StringName] = [&"brazier", &"torch0", &"torch1", &"candles0", &"candles1", &"candles2", &"pots0", &"pots1", &"pots2", &"keg", &"drum_a", &"drum_b",
	&"pods0", &"pods1", &"pods2"]
const NEARER: float = 0.25  ## so far toward the camera: the side that goes back was behind the cloth on the wall. Where it is seen stays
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
	var on_floor: Transform3D = t
	if turned and ROUND.has(key) and not piece.at.is_empty():
		var middle: Vector3 = Vector3(0.0, 0.0, piece.at[0].z * big)
		var facing: Basis = Basis(Vector3.UP, MapCam.MA.yaw)
		b = facing * b
		on_floor = Transform3D(b, at + middle - facing * middle)
		t = on_floor.translated(MapCam.MA.back() * NEARER)
	if body:
		things.at.append_array(t * piece.at)
		things.normal.append_array(Transform3D(b, Vector3.ZERO) * piece.normal)
		things.uv.append_array(piece.uv)
		things.uv2.append_array(piece.uv2 if key not in THIN else Transform2D(0.0, WHOLE) * piece.uv2)
		if BURNS.has(key) and not piece.fires.is_empty():
			_heat(piece, BURNS[key])
		things.tint.append_array(piece.tint)
	for f: DeepPieces.Fire in piece.fires:
		var fire: Fire = Fire.new()
		fire.at = t * f.at
		fire.size = f.size * big
		fire.sort = f.sort
		fires.append(fire)
	for s: DeepPieces.Shade in piece.shades:
		var shade: Shade = Shade.new()
		shade.at = on_floor * s.at
		shade.half = s.half * big
		shade.strength = s.strength
		shades.append(shade)
	if piece.warm.w > 0.0:
		_glow(on_floor * Vector3(piece.warm.x, piece.warm.y, piece.warm.z), piece.warm.w, DeepAir.CANDLE_LIGHT, DeepAir.CANDLE_FORCE, false)
	if piece.sick.w > 0.0:
		_glow(on_floor * Vector3(piece.sick.x, piece.sick.y, piece.sick.z), piece.sick.w * DeepAir.SICK_REACH, DeepAir.SICK_LIGHT, DeepAir.SICK_FORCE, true)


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
