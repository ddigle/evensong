class_name Wild3D
extends Node3D
## View only: the small wild animals of the surface (12-26, an agent's idea: ○). Sparrows that fly up, rabbits that hop off, deer that graze far from the
## village and run. Every machine has its own: nothing hits them, they hit nobody, no rule sees them. Where they are at home follows from the
## world's seed; whoever walks near (players, heretics, beasts) scares them off, and they are back when nobody has been there for a while.
## Sparrows come down on ripe fields too (docs/design/life.md "발굴", ○): one sees from afar what is ready. They take nothing; whoever comes near, or
## picks the last of it, sends them up. So do they on what came up in the fields at midday (NoonFlock), more of them, and by turns some wheel high over it.

enum Kind { DEER, RABBIT, BIRD }
enum Doing { REST, STROLL, FLEE, LAND, WHEEL }

## PROVISIONAL, all of these (by eye). The surface is cut into squares of so many tiles; so many of 100 have a herd.
const SQUARE: int = 13
const HERDS: int = 42
## A herd: least and most of them, how near one may come (px), its pace strolling and fleeing (px/s), how far from the altar's light its home is (tiles).
const FLOCK: Array[Vector2i] = [Vector2i(1, 3), Vector2i(1, 2), Vector2i(4, 7)]
const SHY: Array[float] = [104.0, 58.0, 50.0]
const PACE: Array[Vector2] = [Vector2(14.0, 128.0), Vector2(22.0, 112.0), Vector2(12.0, 120.0)]
const FROM_LIGHT: Array[float] = [7.0, 2.0, -40.0]
## How far the picture shows, in halves of its diagonal; they are there from so much beyond that (px), and forgotten a bit farther out.
const SHOWS: float = 1.46
const BEYOND: float = 90.0
const FORGET: float = 170.0
## A square with no herd to come is asked again after so long (s): its ground may be cleansed, or built on.
const AGAIN: float = 30.0
## Scared off, a herd stays away this long (s); one that flees is gone after so long at most.
const AWAY: float = 100.0
const FLEE_SEC: float = 3.6
## The sparrows of the fields: a field (plots side by side) has a flock from so many ripe plots on; how often the fields are looked at (s), how near anybody may be for them to
## come (px), how long they stay away (s), how long they take to come down, and from how far off and how high (px).
const PLOTS: int = 3
## So many flocks on the fields at once, however many fields there are: the nearest ones have them, and one that is out of the picture gives way.
const FLOCKS: int = 2
const LOOK: float = 1.0
const CLEAR_OF: float = 88.0
const FIELD_AWAY: float = 40.0
const LAND_SEC: float = 2.2
const LANDS_FROM: Vector2 = Vector2(130.0, 78.0)
## On a field that is seen they come in from beyond the picture, so many times as fast till they begin to come down.
const COMES_IN: float = 2.5
## So far beyond what the picture shows nobody sees them come or go (px).
const UNSEEN: float = 40.0
## PROVISIONAL (by eye): the flock of midday: how many; of a hundred that are done sitting, how many go up to wheel, and how many do so at the first look; how
## long one wheels (s), how wide (px) and how fast round (1/s), how high (px: the picture shows little ground to the south, where the high ones are seen first, and
## to the north the low ones), and how fast it climbs (px/s).
const NOON_FLOCK: Vector2i = Vector2i(8, 11)
const WHEELS: Vector2i = Vector2i(35, 60)
const WHEEL_SEC: Vector2 = Vector2(5.0, 9.0)
const WHEEL_PX: Vector2 = Vector2(22.0, 46.0)
const WHEEL_PACE: float = 1.7
const WHEEL_UP: Vector2 = Vector2(34.0, 78.0)
const CLIMB: float = 42.0
## IMPL: what is out of the picture is farther than all that is in it, by this (px; more than a map is long).
const OUT: float = 100000.0
## One whose own plot is picked flutters over to another in this part of LAND_SEC.
const FLIT: float = 0.2
## IMPL: a field's flock has the number of a plot (the first, as it came) and this in `_near`; so has every plot of a field it left in `_away`.
const FIELD_KEY: Vector2i = Vector2i(4096, 4096)
const CELL: Vector2 = Vector2(28.0, 26.0)
const FADE: float = 2.5  # 1/s


class Beast:
	var kind: int = Kind.RABBIT
	var herd: Vector2i = Vector2i.ZERO
	var at: Vector2 = Vector2.ZERO
	var home: Vector2 = Vector2.ZERO
	var way: Vector2 = Vector2.ZERO
	var left: bool = false
	var up: float = 0.0  # px over the ground
	var doing: int = Doing.REST
	var wait: float = 0.0  # till it does something else (s)
	var t: float = 0.0  # its own clock
	var there: float = 0.0
	var mesh: MeshInstance3D
	var on_field: bool = false
	var wheels: bool = false  # one of the flock of midday
	var turn: float = 0.0  # where on its round it is (rad)
	var wide: float = 0.0  # how wide that is (px)
	var high: float = 0.0  # and how high (px)

	## The place on the ground that is its own: under it, but for one that wheels or comes down.
	func foot() -> Vector2:
		return home if doing == Doing.LAND or doing == Doing.WHEEL else at


var beasts: Array[Beast] = []
var fled: int = 0  # tests
var sight: PackedVector2Array = []  # the ground nobody may see them come or go on, as last looked (_sight)
var _ground: Ground3D
var _data: WorldData
var _mat: ShaderMaterial
var _near: Dictionary[Vector2i, int] = {}  # the squares whose herd is out, and how many of it
var _away: Dictionary[Vector2i, float] = {}  # square -> when its herd comes back
var _now: float = 0.0
var _held: Dictionary[Vector2i, Array] = {}  # a field's flock -> the ripe plots it has, as last looked
var _looked: float = -LOOK
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	name = &"Wild3D"


func setup(data: WorldData, ground: Ground3D) -> void:
	_data = data
	_ground = ground
	_mat = ShaderMaterial.new()
	_mat.shader = View3D.shader("res://view3d/card.gdshader")
	_mat.set_shader_parameter(&"sheet", load("res://art/env/wild.png") as Texture2D)


## The herd at home in square `q` of world `data`: [kind, how many, tile], empty: none.
static func herd(data: WorldData, zone: SafeZone, q: Vector2i) -> Array[Variant]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(q.x, q.y, data.world_seed))
	if rng.randi() % 100 >= HERDS:
		return []
	var roll: int = rng.randi() % 10
	var kind: int = Kind.BIRD if roll < 5 else (Kind.RABBIT if roll < 8 else Kind.DEER)
	var many: int = rng.randi_range(FLOCK[kind].x, FLOCK[kind].y)
	for i: int in 10:
		var c: Vector2i = q * SQUARE + Vector2i(rng.randi() % SQUARE, rng.randi() % SQUARE)
		if not data.in_bounds(c) or not (DecorView.free_grass(data, c) or kind == Kind.BIRD and by_houses(data, c)) or Purify.is_corrupted(data, c):
			continue
		if Vector2(c * Config.TILE).distance_to(zone.center) >= zone.radius + FROM_LIGHT[kind] * Config.TILE:
			return [kind, many, c]
	return []


## Whether sparrows are at home on tile `c` among the houses: a village that has no grass of its own (R110's, all of it paving to the rules) had none
## in it. Off the villagers' ways, and off the plots a house is to stand on.
static func by_houses(data: WorldData, c: Vector2i) -> bool:
	var kind: int = Village.kind_of(data)
	return Village.grows(kind) and not Village.has_open_ground(kind) and data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_VILLAGE_FLOOR \
		and not Village.keeps_clear(data, c)


## The fields of `data` with something ripe on them, each its ripe plots that are not withered; plots that touch, by a corner too, are one field.
static func ripe_fields(data: WorldData) -> Array[Array]:
	var ripe: Dictionary[Vector2i, bool] = {}
	var grid: PackedByteArray = data.layers[WorldData.Layer.VEGETATION]
	for kind: int in range(Farming.KIND_NONE + 1, Farming.KIND_COUNT):
		for flags: int in 4:
			var v: int = Farming.Field.new(kind, Farming.RIPE_STAGE, flags & 1 != 0, flags & 2 != 0).value()
			var i: int = grid.find(v)
			while i >= 0:
				ripe[Vector2i(i % data.size.x, i / data.size.x)] = true
				i = grid.find(v, i + 1)
	var out: Array[Array] = []
	for c: Vector2i in ripe.keys():
		if not ripe.erase(c):
			continue
		var plots: Array[Vector2i] = [c]
		var at: int = 0
		while at < plots.size():
			for n: int in 9:
				var by: Vector2i = plots[at] + Vector2i(n % 3 - 1, n / 3 - 1)
				if ripe.erase(by):
					plots.append(by)
			at += 1
		out.append(plots)
	return out


## One frame: `middle` of the picture (world px) and its size `view`, whoever walks there (Cards3D.walkers), the hour (0 day .. 1 night) and the sky;
## `shown`: the ground it shows round `middle` (MapCam.corners of the picture's own px, which `view` is not on every map).
func follow(middle: Vector2, view: Vector2, walkers: Dictionary[int, Vector2], hour: float, sky: Weather, delta: float, shown: PackedVector2Array) -> void:
	_now += delta
	var seen: float = view.length() * 0.5 * SHOWS
	var r: Vector2 = Vector2.ONE * (seen + BEYOND)
	var asleep: bool = hour > 0.6 or sky.rain > 0.2  # the birds: by night, or under the leaves
	var who: Array[Vector2] = walkers.values()
	var from: Vector2i = Vector2i(((middle - r) / (SQUARE * Config.TILE)).floor())
	var to: Vector2i = Vector2i(((middle + r) / (SQUARE * Config.TILE)).floor())
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var q: Vector2i = Vector2i(x, y)
			if not _near.has(q) and _now >= _away.get(q, 0.0):
				_come(q, middle, seen, asleep, who)
	_to_fields(middle, seen, shown, who, asleep)
	for i: int in range(beasts.size() - 1, -1, -1):
		var b: Beast = beasts[i]
		if asleep and b.kind == Kind.BIRD and b.doing != Doing.FLEE:
			_scare(b, b.at - Vector2.from_angle(_rng.randf() * TAU) * 10.0, true)
		_live(b, who, delta)
		if b.there <= 0.0 and b.doing == Doing.FLEE or (b.home if b.doing == Doing.LAND else b.at).distance_to(middle) > seen + FORGET:
			b.mesh.queue_free()
			beasts.remove_at(i)
			_near[b.herd] -= 1
			if _near[b.herd] <= 0:
				_near.erase(b.herd)
			continue
		_show(b)


## The herd of square `q` comes out, if this is its hour and its home lies just beyond the picture, which shows `seen` px from its `middle`: nobody sees
## it come. At the first look it stands there. Sparrows among houses come down in the picture too, as on a field: it shows the whole village at once.
func _come(q: Vector2i, middle: Vector2, seen: float, asleep: bool, who: Array[Vector2]) -> void:
	var h: Array[Variant] = herd(_data, SafeZone.for_world(_data), q)
	if h.is_empty():
		_away[q] = _now + AGAIN
		return
	var kind: int = h[0]
	var many: int = h[1]
	var c: Vector2i = h[2]
	if kind == Kind.BIRD and asleep:
		_away[q] = _now + 10.0
		return
	var home: Vector2 = Vector2(c * Config.TILE) + Vector2(8.0, 8.0)
	var far: float = home.distance_to(middle)
	var lands: bool = kind == Kind.BIRD and far < seen + UNSEEN and _now > 3.0 and by_houses(_data, c)
	if far > seen + BEYOND or far < seen + UNSEEN and _now > 3.0 and not lands:
		_away[q] = _now + 0.12
		return
	if lands and (sight.is_empty() or who.any(func(w: Vector2) -> bool: return w.distance_to(home) < CLEAR_OF)):
		_away[q] = _now + LOOK
		return
	_near[q] = many
	var from: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * LANDS_FROM.x if lands else Vector2.ZERO
	for i: int in many:
		var b: Beast = _new_beast(kind, q, home)
		b.at = home + (Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(6.0, 34.0 if kind == Kind.DEER else 22.0) if i > 0 else Vector2.ZERO)
		if not _free(b.at):
			b.at = home
		if lands:
			b.home = b.at
			_come_down(b, from)


## The fields, looked at every LOOK: sparrows come down on ripe ones nobody is by, go over to another plot when theirs is picked, and are off when
## nothing is left. A flock out of the picture leaves for a field in it, or a nearer one, unseen.
## `shown`: follow.
func _to_fields(middle: Vector2, seen: float, shown: PackedVector2Array, who: Array[Vector2], asleep: bool) -> void:
	if _now - _looked < LOOK:
		return
	_looked = _now
	sight = _sight(middle, shown)
	var fields: Array[Array] = ripe_fields(_data)
	var noon: Array[Vector2i] = NoonFlock.there(_data, _data.progress.day) if _data.progress != null else ([] as Array[Vector2i])
	if not noon.is_empty():
		fields.append(noon)
	var held: Dictionary[int, bool] = {}  # by number: those that have their flock (two that grew together may have two)
	for key: Vector2i in _held.keys():
		if not _near.has(key):
			_held.erase(key)
			continue
		var had: Array = _held[key]
		var has: Array[Vector2i] = []
		for i: int in fields.size():
			if fields[i].any(func(c: Vector2i) -> bool: return had.has(c)):
				has.append_array(fields[i])
				held[i] = true
		var mine: Array[Beast] = beasts.filter(func(b: Beast) -> bool: return b.herd == key and b.doing != Doing.FLEE)
		if mine.is_empty():
			continue
		if has.is_empty():
			_scare(mine[0], mine[0].at - Vector2.from_angle(_rng.randf() * TAU) * 10.0)
			continue
		_held[key] = has
		for b: Beast in mine:
			if not has.has(Vector2i((b.foot() / Config.TILE).floor())):
				_flit(b, has)
	if asleep:
		return
	var off: Dictionary[Vector2i, float] = {}  # how far each flock out of the picture is, its field and its birds
	for key: Vector2i in _held:
		var field: Array[Vector2i] = _held[key]
		var least: float = _far(field, middle, sight)
		for b: Beast in beasts:
			if b.herd == key:
				least = minf(least, b.at.distance_to(middle) + (0.0 if Geometry2D.is_point_in_polygon(_behind(b), sight) else OUT))
		if least >= OUT:
			off[key] = least
	var give_way: Array[Vector2i] = off.keys()
	give_way.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return off[a] > off[b])
	var free: Array[Array] = []
	var far: Dictionary[Vector2i, float] = {}  # by its first plot: how far each lies from the middle
	for i: int in fields.size():
		if not held.has(i) and fields[i].size() >= PLOTS:
			var field: Array[Vector2i] = fields[i]
			far[field[0]] = _far(field, middle, sight)
			free.append(fields[i])
	free.sort_custom(func(a: Array, b: Array) -> bool: return far[a[0]] < far[b[0]])
	for plots: Array[Vector2i] in free:
		if _held.size() >= FLOCKS and (give_way.is_empty() or off[give_way[0]] <= far[plots[0]]):
			return
		var key: Vector2i = plots[0] + FIELD_KEY
		if _near.has(key) or plots.any(func(c: Vector2i) -> bool: return _now < _away.get(c + FIELD_KEY, 0.0)):
			continue
		var there: Array[Vector2i] = plots.filter(func(c: Vector2i) -> bool: return _perch(c).distance_to(middle) <= seen + BEYOND)
		if there.is_empty() or plots.any(func(c: Vector2i) -> bool: return who.any(func(w: Vector2) -> bool: return w.distance_to(_perch(c)) < CLEAR_OF)):
			continue
		var in_sight: bool = there.any(func(c: Vector2i) -> bool: return Geometry2D.is_point_in_polygon(_perch(c), sight))
		if _held.size() >= FLOCKS:
			var goes: Vector2i = give_way.pop_front()
			_drop(goes)
		var size: Vector2i = NOON_FLOCK if plots == noon else FLOCK[Kind.BIRD]
		var many: int = _rng.randi_range(size.x, size.y)
		_near[key] = many
		_held[key] = plots
		var from: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * LANDS_FROM.x
		for i: int in many:
			var c: Vector2i = there[_rng.randi() % there.size()]
			var b: Beast = _new_beast(Kind.BIRD, key, _perch(c) + Vector2(_rng.randf_range(-5.0, 5.0), 0.0))
			b.on_field = true
			b.wheels = plots == noon
			if _now > 3.0 and in_sight:  # beyond the picture, and at the first look, they sit there
				_come_down(b, from)
			elif b.wheels and _rng.randi() % 100 < WHEELS.y:
				_go_up(b)
				b.up = b.high
				_wheel(b, 0.0)


## `b` comes in to its home from beyond the picture, from about the side `from` lies on.
func _come_down(b: Beast, from: Vector2) -> void:
	b.doing = Doing.LAND
	b.way = from + Vector2.from_angle(_rng.randf() * TAU) * 24.0
	b.wait = LAND_SEC * (1.0 + maxf(_ways_off(b, sight) - 1.0, 0.0) / COMES_IN) + _rng.randf_range(0.0, 0.5)
	b.left = MapCam.now.in_picture(b.way).x > 0.0
	_glide(b)


## How far a field is that is seen, its nearest plot; one that is not lies OUT farther than any.
static func _far(plots: Array[Vector2i], middle: Vector2, sight: PackedVector2Array) -> float:
	var least: float = INF
	for c: Vector2i in plots:
		least = minf(least, _perch(c).distance_to(middle) + (0.0 if Geometry2D.is_point_in_polygon(_perch(c), sight) else OUT))
	return least


## The place on the ground that `b` hides in the picture: high up, one farther north. As if it flew in the middle of the picture: lower down in it, where
## one from the south comes in, the camera looks down more steeply and the way is shorter, so this errs on the safe side (_ways_off too).
static func _behind(b: Beast) -> Vector2:
	return b.at - Vector2(0.0, b.up * MapCam.now.along / MapCam.now.rise)


## The ground nobody may see them come or go on: what `shown` says round `middle`, and UNSEEN more (it bulges everywhere, so grown it is one piece).
static func _sight(middle: Vector2, shown: PackedVector2Array) -> PackedVector2Array:
	return Transform2D(0.0, middle) * Geometry2D.offset_polygon(shown, UNSEEN, Geometry2D.JOIN_MITER)[0]


## How many times its way `b` starts from its place, to come in from beyond `sight`, as high as it flies then.
static func _ways_off(b: Beast, sight: PackedVector2Array) -> float:
	var from: Vector2 = b.home - Vector2(0.0, LANDS_FROM.y * MapCam.now.along / MapCam.now.rise)
	var out: float = 0.0
	for i: int in sight.size():
		var at: Variant = Geometry2D.segment_intersects_segment(from, from + b.way.normalized() * OUT, sight[i], sight[(i + 1) % sight.size()])
		if at is Vector2:
			var edge: Vector2 = at
			out = maxf(out, from.distance_to(edge) / b.way.length())
	return out


## Flock `key` is no more: nobody saw it.
func _drop(key: Vector2i) -> void:
	for i: int in range(beasts.size() - 1, -1, -1):
		if beasts[i].herd == key:
			beasts[i].mesh.queue_free()
			beasts.remove_at(i)
	_near.erase(key)
	_held.erase(key)


## `b`, of the flock of midday, goes up from its place to wheel over it.
func _go_up(b: Beast) -> void:
	b.doing = Doing.WHEEL
	b.home = b.at
	b.wait = _rng.randf_range(WHEEL_SEC.x, WHEEL_SEC.y)
	b.turn = _rng.randf() * TAU
	b.wide = _rng.randf_range(WHEEL_PX.x, WHEEL_PX.y)
	b.high = _rng.randf_range(WHEEL_UP.x, WHEEL_UP.y)


## So long on its round over its place, the wider the higher it is.
func _wheel(b: Beast, delta: float) -> void:
	b.turn += WHEEL_PACE * delta
	b.up = minf(b.up + CLIMB * delta, b.high)
	b.at = b.home + Vector2(cos(b.turn), sin(b.turn) * 0.6) * b.wide * (b.up / b.high)
	b.left = MapCam.now.in_picture(Vector2(-sin(b.turn), 0.6 * cos(b.turn))).x < 0.0


## `b` goes over to the nearest of `plots`, from where it is: in the air or on the ground. One that wheels comes down to it as from its round.
func _flit(b: Beast, plots: Array[Vector2i]) -> void:
	var high: float = LAND_SEC * sqrt(b.up / LANDS_FROM.y) if b.doing == Doing.WHEEL else 0.0
	var to: Vector2i = plots[0]
	for c: Vector2i in plots:
		if _perch(c).distance_squared_to(b.at) < _perch(to).distance_squared_to(b.at):
			to = c
	b.home = _perch(to) + Vector2(_rng.randf_range(-5.0, 5.0), 0.0)
	b.wait = maxf(b.wait if b.doing == Doing.LAND else high, LAND_SEC * FLIT)
	b.doing = Doing.LAND
	b.way = (b.at - b.home) / _still(b)
	b.left = MapCam.now.in_picture(b.way).x > 0.0
	_glide(b)


## Where a bird sits on plot `c`: at the foot of what grows there.
static func _perch(c: Vector2i) -> Vector2:
	return Vector2(c * Config.TILE) + Vector2(8.0, 13.0)


## Where one that comes down is: the way it still has to go, `way` px long, lies behind it, the steeper the nearer the ground; before that it comes
## in at that height.
func _glide(b: Beast) -> void:
	var k: float = clampf(b.wait / LAND_SEC, 0.0, 1.0)
	b.at = b.home + b.way * _still(b)
	b.up = LANDS_FROM.y * k * k


## How many times its `way` one that comes in still has to go.
static func _still(b: Beast) -> float:
	var k: float = maxf(b.wait / LAND_SEC, 0.0)
	return minf(k, 1.0) + maxf(k - 1.0, 0.0) * COMES_IN


func _new_beast(kind: int, key: Vector2i, home: Vector2) -> Beast:
	var b: Beast = Beast.new()
	b.kind = kind
	b.herd = key
	b.home = home
	b.at = home
	b.left = _rng.randf() < 0.5
	b.wait = _rng.randf_range(0.2, 3.0)
	b.t = _rng.randf() * 10.0
	b.mesh = MeshInstance3D.new()
	b.mesh.mesh = Cards3D.unit()
	b.mesh.material_override = _mat
	b.mesh.set_instance_shader_parameter(&"turns", Vector2(0.0, 1.0))  # its shadow, as everybody's (Cards3D._shade)
	add_child(b.mesh)
	beasts.append(b)
	return b


func _live(b: Beast, walkers: Array[Vector2], delta: float) -> void:
	b.t += delta
	b.wait -= delta
	if b.doing == Doing.FLEE:
		_run(b, delta)
		return
	b.there = minf(b.there + delta * FADE, 1.0)
	for w: Vector2 in walkers:
		if w.distance_to(b.foot()) < SHY[b.kind]:
			_scare(b, w)
			return
	if b.doing == Doing.LAND:
		_glide(b)
		if b.wait <= 0.0:
			b.doing = Doing.REST
			b.wait = _rng.randf_range(0.4, 2.5)
	elif b.doing == Doing.WHEEL:
		_wheel(b, delta)
		if b.wait <= 0.0:
			var plots: Array[Vector2i] = _held.get(b.herd, [Vector2i((b.home / Config.TILE).floor())] as Array[Vector2i])
			_flit(b, plots)
	elif b.doing == Doing.STROLL:
		var next: Vector2 = b.at + b.way * PACE[b.kind].x * delta
		if b.wait <= 0.0 or not _free(next) or Purify.is_corrupted(_data, Vector2i((next / Config.TILE).floor())) \
				or b.on_field and not _on_ripe(b, next):
			b.doing = Doing.REST
			b.wait = _rng.randf_range(1.5, 6.0)
		else:
			b.at = next
	elif b.wait <= 0.0 and b.wheels and _rng.randi() % 100 < WHEELS.x:
		_go_up(b)
	elif b.wait <= 0.0:
		b.doing = Doing.STROLL
		b.wait = _rng.randf_range(0.4, 1.4)
		var back: Vector2 = b.home - b.at
		b.way = back.normalized() if back.length() > 40.0 else Vector2.from_angle(_rng.randf() * TAU)
		b.left = MapCam.now.in_picture(b.way).x < 0.0


## Whether `at` lies on a ripe plot of the field `b` sits in.
func _on_ripe(b: Beast, at: Vector2) -> bool:
	var plots: Array = _held.get(b.herd, [])
	return plots.has(Vector2i((at / Config.TILE).floor()))


## One that takes fright takes its herd with it.
func _scare(b: Beast, of: Vector2, quiet: bool = false) -> void:
	if b.kind == Kind.BIRD and not quiet:
		Sfx.play(&"birds_up", b.at)
	if b.on_field:
		for c: Vector2i in _held.get(b.herd, []):
			_away[c + FIELD_KEY] = _now + FIELD_AWAY
	else:
		_away[b.herd] = _now + AWAY
	for o: Beast in beasts:
		if o.herd != b.herd or o.doing == Doing.FLEE:
			continue
		fled += 1
		o.doing = Doing.FLEE
		o.wait = FLEE_SEC - (0.0 if o == b else _rng.randf_range(0.0, 0.25))
		o.t = _rng.randf()
		var off: Vector2 = (o.at - of).normalized() if o.at.distance_to(of) > 1.0 else Vector2.RIGHT
		o.way = off.rotated(_rng.randf_range(-0.45, 0.45))


func _run(b: Beast, delta: float) -> void:
	var step: Vector2 = b.way * PACE[b.kind].y * delta
	var gone: bool = b.wait <= 0.0
	if b.kind == Kind.BIRD:
		b.up += (26.0 + 60.0 * minf((FLEE_SEC - b.wait) * 1.4, 1.0)) * delta
		b.at += step
	else:
		var turn: float = 0.0
		while turn < 2.0 and not (_free(b.at + b.way.rotated(turn) * 14.0) and _free(b.at + b.way.rotated(turn) * step.length())):  # round what stands in the way
			turn = -turn if turn > 0.0 else 0.35 - turn
		if absf(turn) >= 2.0:
			gone = true
		else:
			b.way = b.way.rotated(turn)
			b.at += b.way * PACE[b.kind].y * delta
	b.left = MapCam.now.in_picture(b.way).x < 0.0
	if gone:
		b.there = maxf(b.there - delta * FADE, 0.0)


func _free(p: Vector2) -> bool:
	var c: Vector2i = Vector2i((p / Config.TILE).floor())
	return Rect2i(Vector2i.ZERO, _data.size).has_point(c) and _data.blocked_grid()[c.y * _data.size.x + c.x] == 0


## Its picture: which of the sheet's row, and how high it hops.
func _show(b: Beast) -> void:
	var frame: int = 0
	var hop: float = b.up
	match b.kind:
		Kind.DEER:
			if b.doing == Doing.FLEE:
				frame = 2 + int(b.t * 7.0) % 2
				hop = 3.0 if frame == 2 else 0.0
			elif b.doing == Doing.REST:
				frame = 1 if fmod(b.t, 7.0) < 4.5 else 0
			else:
				hop = float(int(b.t * 5.0) % 2)
		Kind.RABBIT:
			if b.doing == Doing.REST:
				frame = 1 if fmod(b.t, 5.0) < 2.6 else 0
			else:
				var beat: float = fmod(b.t * (4.5 if b.doing == Doing.FLEE else 2.6), 1.0)
				frame = 2 if beat < 0.6 else 1
				hop = roundf(5.0 * sin(PI * minf(beat / 0.6, 1.0)))
		Kind.BIRD:
			if b.doing == Doing.FLEE or b.doing == Doing.LAND or b.doing == Doing.WHEEL:
				frame = 2 + int(b.t * 14.0) % 2
			elif b.doing == Doing.REST:
				frame = 1 if fmod(b.t, 1.7) < 0.5 else 0
			else:
				hop = roundf(2.0 * absf(sin(b.t * 14.0)))
	var tall: float = CELL.y / MapCam.now.rise * Ground3D.PX
	b.mesh.position = _ground.at(b.at, 0.0) + Vector3(0.0, hop * Ground3D.PX / MapCam.now.rise, 0.0)
	b.mesh.rotation.y = MapCam.now.yaw
	b.mesh.scale = Vector3(CELL.x * Ground3D.PX * (-1.0 if b.left else 1.0), tall, 1.0)
	b.mesh.set_instance_shader_parameter(&"cell", Vector4(frame * CELL.x, b.kind * CELL.y, CELL.x, CELL.y))
	b.mesh.set_instance_shader_parameter(&"there", b.there)
	# in the air it has no shadow: under a low sun that falls far off, into the picture before the bird is in it
	b.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if b.kind == Kind.BIRD and b.up > 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
