class_name DeepPlan
extends RefCounted
## R112 (view only): what a wide dungeon's picture is built from (Deep3D): where its rock, its floor, its ore and its sick ground are NOW, and what the
## generator made of it (what was dug since is bare earth, not paving; the ways and the soot of its lamps are as old as it is). Tile (x, y) lies from
## x to x + 1 and from y to y + 1 units on the ground. All past the map's edge is rock.
##
## It keeps its own copy of the tiles, for the picture is built on another thread (DeepWork): changed() and take() bring what is new over between two jobs.
##
## How high the rock stands is told here too (high()): it climbs one course of stone a tile behind a floor, along the camera's look, so that no rock
## ever hides the floor to the north of it by more than its first stones (with the ground turned: to the west and the north-west of it too).

enum Kind {OPEN, FOOT, ROCK, BED}  ## a floor to walk on, the strip under a face (nobody stands there), rock, bedrock

## IMPL (the shapes the art was made for): the lowest rock behind a floor, the edge right at it, a course of stone (units); so many courses over
## the first, and so many a long deep wall stands higher still.
const FIRST: float = 10.0 / 32.0
const LOW: float = 3.0 / 32.0
const COURSE: float = 20.0 / 32.0
const MOST: int = 4
const MORE: int = 1
## PROVISIONAL (by eye): tiles of rock that meet at a corner and are so far apart (units) keep their own heights there (tops).
const CLIFF: float = 1.6
## What take() found new on a tile: nothing; its lamp, its sickness or the shrine's fire; the rock itself.
enum News {NONE, LITTLE, ROCK}
const WATCHED: Array[int] = [WorldData.Layer.WALL, WorldData.Layer.ORE, WorldData.Layer.PLACEABLE, WorldData.Layer.CORRUPTION, WorldData.Layer.FLOOR_PIECE]

var data: WorldData
## Its map is looked at with the ground turned. Asked once, of the map: this is read on other threads, where MapCam.now may be another map's.
var turned: bool = false
var second: bool = false  # laid out as the second dungeon is: the third too
var third: bool = false  # and with the third's own look
var size: Vector2i
var rooms: Array[Rect2i] = []
var arrival_room: int = -1
var shrine_room: int = -1
var boss_room: int = -1
var fires: Dictionary[Vector2i, DeepCut.Facing] = {}  ## along its walls, in the third (DeepHall)
## The stairs' tiles, the shrine's.
var stairs: Rect2i = Rect2i()
var shrine: Rect2i = Rect2i()
var pillars: Array[Vector2i] = []
var lava: Dictionary[Vector2i, bool] = {}  # where pools of it lie (Lava3D; the third's own look: DeepGround)
var pools: Dictionary[Vector2i, float] = {}  # by the tile in its middle: how far each reaches (tiles)
## The shrine stands, and burns.
var shrine_burns: bool = false
## The rock tiles whose lamps the generator hung up.
var first_lamps: Array[Vector2i] = []
## Of the second: what there is to see on its rooms' floors (DeepWork).
var spots: DeepSpots
## Of the first dungeon: what lies on its floor (a picture's number, DecorView.pick_cave), its grave slabs (which look), what is in its faces.
var litter: Dictionary[Vector2i, int] = {}
## The room nobody sees, and whether all of it lies open.
var buried: Buried
var buried_open: bool = false
var graves: Dictionary[Vector2i, int] = {}
var in_face: Dictionary[Vector2i, int] = {}
## The rock tiles that carry a lamp now.
var lamps: Dictionary[Vector2i, bool] = {}
var _rock: PackedByteArray  # Walls.KIND_*: none, rock, bedrock
var _made: PackedByteArray  # 1: floor when it was made, 2: and sick
var _ore: PackedByteArray
var _sick: PackedByteArray
var _bare: Dictionary[Vector2i, bool] = {}  # of the buried room's relics those nothing is built over
var _seen: Array[PackedByteArray] = []  # the world's layers (WATCHED) as they were at the last changed()


## The first dungeon's room nobody sees (BuriedRoom): its tiles (no area: none), and what lies on its floor, by DecorView's pictures.
class Buried:
	extends RefCounted
	var at: Rect2i = Rect2i()
	var relics: Dictionary[Vector2i, int] = {}

	## On the main thread alone: what BuriedRoom knows is shared.
	static func of(d: WorldData) -> Buried:
		var b: Buried = Buried.new()
		b.at = BuriedRoom.site(d)
		b.relics = BuriedRoom.relics(d)
		return b


## `lair`: where the boss is (null: nowhere). Neither that nor the buried room is asked for here: this may be on another thread (Deep3D.made).
func _init(p_data: WorldData, lair: BossRoom.Layout, p_buried: Buried) -> void:
	data = p_data
	turned = MapCam.of(data).turns != 0
	buried = p_buried
	size = data.size
	second = Config.look_of(data.map_id) == Config.MAP_DUNGEON2
	third = DeepLook.which_of(data.map_id) == DeepLook.Which.THIRD
	var built: Array = DungeonGen.build(data.world_seed, size, data.map_id)
	var made: WorldData = built[0]
	var plan: DungeonGen.Layout = built[1]
	rooms = plan.rooms
	arrival_room = plan.arrival_room
	shrine_room = plan.shrine_room
	stairs = plan.exit_rect
	shrine = plan.shrine_rect
	if lair != null:
		pillars = lair.pillars
		boss_room = rooms.find(lair.room)  # a session's guest has the room without its number (BossFight.Site)
	elif third:
		boss_room = plan.boss_room  # kept for him: nobody is there yet
	var n: int = size.x * size.y
	_rock.resize(n)
	_made.resize(n)
	_ore.resize(n)
	_sick.resize(n)
	for y: int in size.y:
		for x: int in size.x:
			var c: Vector2i = Vector2i(x, y)
			_made[y * size.x + x] = 0 if Walls.is_natural(made, c) else 2 if made.get_value(WorldData.Layer.CORRUPTION, c) != 0 else 1
			if made.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_WALL_TORCH:
				first_lamps.append(c)
			elif WorldData.is_lava(made.get_value(WorldData.Layer.PLACEABLE, c)):
				lava[c] = true
			if not second:
				_decor_of(made, c)
			take(c)
	for p: Vector3 in DungeonGen.lava_pools(made):
		pools[Vector2i((Vector2(p.x, p.y) / Config.TILE).floor())] = p.z / Config.TILE
	if third and boss_room >= 0:
		fires = DeepHall.fires(self, made, rooms[boss_room])
	changed()
	opened()


func look() -> DeepLook.Which:
	return DeepLook.Which.THIRD if third else DeepLook.Which.SECOND if second else DeepLook.Which.FIRST


func _decor_of(made: WorldData, c: Vector2i) -> void:
	var k: int = DecorView.pick_cave(made, c)
	if k >= DecorView.CAVE_GRAVE:
		graves[c] = k - DecorView.CAVE_GRAVE
	elif k >= 0:
		litter[c] = k
	var f: int = CaveView.face_decor(made, c)
	if f >= 0:
		in_face[c] = f


## The tiles the world has edited since this was last asked (a hit on a wall is an edit too): whoever did it, and however the world came by it.
func changed() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in WATCHED.size():
		var now: PackedByteArray = data.layers[WATCHED[i]]
		if i < _seen.size() and _seen[i] == now:
			continue
		if i >= _seen.size():
			_seen.append(now.duplicate())
			continue
		for y: int in size.y:
			if now.slice(y * size.x, (y + 1) * size.x) == _seen[i].slice(y * size.x, (y + 1) * size.x):
				continue
			for x: int in size.x:
				if now[y * size.x + x] != _seen[i][y * size.x + x] and not out.has(Vector2i(x, y)):
					out.append(Vector2i(x, y))
		_seen[i] = now.duplicate()
	return out


## Brings tile `c` over as the world has it now, and says what about it is new.
func take(c: Vector2i) -> News:
	var i: int = c.y * size.x + c.x
	var rock_now: int = Walls.kind_at(data, c) if Walls.is_natural(data, c) else Walls.KIND_NONE
	var ore_now: int = Walls.ore_at(data, c)
	var sick_now: int = int(data.get_value(WorldData.Layer.CORRUPTION, c) != 0)
	var stands: int = data.get_value(WorldData.Layer.PLACEABLE, c)
	var lamp_now: bool = stands == WorldData.PLACEABLE_WALL_TORCH
	var burns: bool = stands == WorldData.PLACEABLE_SHRINE if c == shrine.position and shrine.has_area() else shrine_burns
	var news: News = News.NONE
	var bare: bool = buried.relics.has(c) and DecorView.holds_nothing(data, c)  # rock behind it is `kind`'s: it may go later than this tile's own
	if _sick[i] != sick_now or lamps.has(c) != lamp_now or burns != shrine_burns or _bare.has(c) != bare:
		news = News.LITTLE
	if _rock[i] != rock_now or _ore[i] != ore_now:
		news = News.ROCK
	_rock[i] = rock_now
	_ore[i] = ore_now
	_sick[i] = sick_now
	shrine_burns = burns
	if lamp_now:
		lamps[c] = true
	else:
		lamps.erase(c)
	if bare:
		_bare[c] = true
	else:
		_bare.erase(c)
	return news


## Whether the last of the buried room's rock has gone since this was last asked: then what lies in it shows everywhere, not only by the tile that went.
func opened() -> bool:
	var was: bool = buried_open
	buried_open = buried.at.has_area()
	for y: int in range(buried.at.position.y, buried.at.end.y):
		for x: int in range(buried.at.position.x, buried.at.end.x):
			buried_open = buried_open and not rock(x, y)
	return buried_open != was


func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < size.x and y < size.y


func rock(x: int, y: int) -> bool:
	return x < 0 or y < 0 or x >= size.x or y >= size.y or _rock[y * size.x + x] != 0


func kind(x: int, y: int) -> Kind:
	if not inside(x, y) or _rock[y * size.x + x] == Walls.KIND_BEDROCK:
		return Kind.BED
	if _rock[y * size.x + x] != 0:
		return Kind.ROCK
	return Kind.FOOT if rock(x, y - 1) else Kind.OPEN


## What lies on tile (x, y) of the first dungeon's floor: a picture's number, else -1.
func lies(x: int, y: int) -> int:
	if kind(x, y) != Kind.OPEN:
		return -1
	var c: Vector2i = Vector2i(x, y)
	if is_relic(c):
		return buried.relics[c]
	return litter.get(c, -1)


## What lies there is the buried room's.
func is_relic(c: Vector2i) -> bool:
	return buried_open and _bare.has(c)


## Floor when the dungeon was made.
func made(x: int, y: int) -> bool:
	return inside(x, y) and _made[y * size.x + x] != 0


## Floor when it was made and no strip under a face; sick when it was made.
func made_open(x: int, y: int) -> bool:
	return made(x, y) and made(x, y - 1)


func made_sick(x: int, y: int) -> bool:
	return inside(x, y) and _made[y * size.x + x] == 2


## Floor now, but rock when it was made: rough earth.
func dug(x: int, y: int) -> bool:
	return not rock(x, y) and _made[y * size.x + x] == 0


func ore(x: int, y: int) -> int:
	return _ore[y * size.x + x] if inside(x, y) and rock(x, y) else Walls.ORE_NONE


func sick(x: int, y: int) -> bool:
	return not rock(x, y) and _sick[y * size.x + x] != 0


## The stairs, the shrine or a pillar stand on it.
func held(x: int, y: int) -> bool:
	var c: Vector2i = Vector2i(x, y)
	return stairs.has_point(c) or shrine.has_point(c) or pillars.has(c) or lava.has(c)


## Lava lies on it or on a tile beside it.
func by_lava(x: int, y: int) -> bool:
	for j: int in range(-1, 2):
		for i: int in range(-1, 2):
			if lava.has(Vector2i(x + i, y + j)):
				return true
	return false


## The lamp on rock (x, y) hangs over a floor.
func lamp_over(x: int, y: int) -> bool:
	return lamps.has(Vector2i(x, y)) and rock(x, y) and not rock(x, y + 1)


## The rock round the arch of the stairs has its full height whatever lies north of it.
func by_the_arch(x: int, y: int) -> bool:
	return stairs.has_area() and x >= stairs.position.x - 1 and x <= stairs.end.x and y >= stairs.position.y - 2 and y <= stairs.position.y - 1


## How high rock (x, y) is at its north edge and at its south edge (units); ZERO where there is none.
func high(x: int, y: int) -> Vector2:
	if not rock(x, y):
		return Vector2.ZERO
	var n: int = 0  # tiles of rock between it and the nearest floor to the north
	if by_the_arch(x, y):
		n = MOST
	while n < MOST and rock(x, y - 1 - n):
		n += 1
	var out: Vector2 = Vector2(FIRST + n * COURSE if n > 0 else LOW, FIRST + (mini(n + 1, MOST) + _more(x, y)) * COURSE)
	if not turned or by_the_arch(x, y):
		return out
	# seen from the south-east, a room's east wall stands between it and who looks too, and so does what lies past its corner
	var w: int = steps_to_floor(x, y, Vector2i(-1, 0), MOST)
	var past: int = steps_to_floor(x, y, Vector2i(-1, -1), MOST)
	if past < n:
		w = mini(w, past)
	return out if w == MOST else out.min(Vector2.ONE * (FIRST + w * COURSE if w > 0 else LOW))


## How high rock (x, y) is at its corners: north-west, north-east, south-west, south-east. With the ground turned a tile goes by the floors to its west as well as by
## those to its north, and where the edge of a room turns, a tile stood up to a tile over the one beside it, cut off upright right before whoever walked there.
## So the tiles of rock that meet at a corner have the lowest of their heights there. Each has its own where a floor it was made with lies at the corner, for the
## stones of a hewn wall go by it, and where they are more than CLIFF apart: that is the end of a high wall, and a slope of it would be one broad bare slab.
## `high_of`: who tells high(), for he may have it at hand.
func tops(x: int, y: int, high_of: Callable = high) -> Vector4:
	var own: Vector2 = high_of.call(x, y)
	if not turned:
		return Vector4(own.x, own.x, own.y, own.y)
	var n: Vector2 = high_of.call(x, y - 1)
	var e: Vector2 = high_of.call(x + 1, y)
	var s: Vector2 = high_of.call(x, y + 1)
	var w: Vector2 = high_of.call(x - 1, y)
	var nw: Vector2 = high_of.call(x - 1, y - 1)
	var ne: Vector2 = high_of.call(x + 1, y - 1)
	var sw: Vector2 = high_of.call(x - 1, y + 1)
	var se: Vector2 = high_of.call(x + 1, y + 1)
	return Vector4(_met(x, y, own.x, nw.y, n.y, w.x), _met(x + 1, y, own.x, n.y, ne.y, e.x), _met(x, y + 1, own.y, w.y, sw.x, s.x), _met(x + 1, y + 1, own.y, e.y, s.x, se.x))


## The height of a tile at corner (x, y), `own` if it goes by itself, where the other three have `a`, `b` and `c` (0: a floor). Past the map's edge nobody lays
## the face of a cliff (DeepWalls): there is none there.
func _met(x: int, y: int, own: float, a: float, b: float, c: float) -> float:
	var most: float = maxf(own, maxf(a, maxf(b, c)))
	var least: float = own
	for h: float in [a, b, c] as Array[float]:
		least = minf(least, h if h > 0.0 else least)
	if least == own or _stone_by(x, y):
		return own
	return own if most - least > CLIFF and x > 0 and y > 0 and x < size.x and y < size.y else least


## Whether the stones of a hewn wall or of the arch (by_the_arch: full height) come to corner (x, y).
func _stone_by(x: int, y: int) -> bool:
	if stairs.has_area() and x >= stairs.position.x - 1 and x <= stairs.end.x + 1 and y >= stairs.position.y - 2 and y <= stairs.position.y:
		return true
	for v: int in [y - 1, y] as Array[int]:
		for u: int in [x - 1, x] as Array[int]:
			if not rock(u, v) and not dug(u, v):
				return true
	return false


## How high the rock stands over a place on the ground (units; 0: floor).
func high_at(p: Vector2) -> float:
	var c: Vector2i = Vector2i(p.floor())
	if not rock(c.x, c.y):
		return 0.0
	return between(tops(c.x, c.y), p - Vector2(c))


## The height of a tile with such corners (`tops`) at `p` from its north-west one (tiles).
static func between(h: Vector4, p: Vector2) -> float:
	return lerpf(lerpf(h.x, h.y, p.x), lerpf(h.z, h.w, p.x), p.y)


## So many tiles of rock lie between rock (x, y) and the nearest floor that `way`, `most` at most.
func steps_to_floor(x: int, y: int, way: Vector2i, most: int) -> int:
	var n: int = 0
	while n < most and rock(x + way.x * (n + 1), y + way.y * (n + 1)):
		n += 1
	return n


## A hewn wall with a floor before it and deep rock behind it stands a course higher, in one long level piece that begins two or three tiles from each
## end of the wall.
func _more(x: int, y: int) -> int:
	if not _deep_wall(x, y):
		return 0
	var a: int = 2 + int(hash01(y, 517) * 1.99)
	var b: int = 2 + int(hash01(y, 940) * 1.99)
	var l: int = 0  # how far it runs on to either side
	var r: int = 0
	while l < a + 3 and _deep_wall(x - l - 1, y):
		l += 1
	while r < b + 3 and _deep_wall(x + r + 1, y):
		r += 1
	return MORE if l >= a and r >= b and l + r >= a + b + 3 else 0


func _deep_wall(x: int, y: int) -> bool:
	if not rock(x, y) or rock(x, y + 1) or dug(x, y + 1) or ore(x, y) > 0:
		return false
	for n: int in MOST + MORE + 1:
		if not rock(x, y - 1 - n):
			return false
	return true


## The game's own chance (WangTable): the same for a tile on every machine.
static func hash01(x: int, y: int) -> float:
	return WangTable.hash01(x, y)
