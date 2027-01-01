class_name Wild3D
extends Node3D
## View only: the small wild animals of the surface (12-26, an agent's idea: ○). Sparrows that fly up, rabbits that hop off, deer that graze far from the
## village and run. Every machine has its own: nothing hits them, they hit nobody, no rule sees them. Where they are at home follows from the
## world's seed; whoever walks near (players, heretics, beasts) scares them off, and they are back when nobody has been there for a while.
## Sparrows come down on ripe fields too (docs/design/life.md "발굴", ○): one sees from afar what is ready. They take nothing; whoever comes near, or
## picks the last of it, sends them up. So do they on what came up in the fields at midday (NoonFlock), more of them, and by turns some wheel high over it.
## And some sit in a tree (TreeBirds, ○) whatever goes by under it, till an axe lands on it: then they go over to the nearest thing to pick.

enum Kind { DEER, RABBIT, BIRD }
enum Doing { REST, STROLL, FLEE, LAND, WHEEL, CROSS }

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
## PROVISIONAL (by eye): the sparrows in a tree: how many; how far apart about its middle (px); how fast they go over to what they lead to (px/s), how much
## later the last of them starts (s), how high over the straight way (px), how far about it they come down (px), and how long they wait there for somebody (s).
const TREE_FLOCK: Vector2i = Vector2i(3, 5)
const SEATS_PX: float = 7.0
const CROSS_PACE: float = 104.0
const CROSS_LATE: float = 0.35
const CROSS_UP: float = 34.0
const CROSS_WIDE: float = 15.0
const CROSS_STAYS: float = 60.0
## IMPL: what is out of the picture is farther than all that is in it, by this (px; more than a map is long).
const OUT: float = 100000.0
## One whose own plot is picked flutters over to another in this part of LAND_SEC.
const FLIT: float = 0.2
## IMPL: a field's flock has the number of a plot (the first, as it came) and this in `_near`; so has every plot of a field it left in `_away`.
const FIELD_KEY: Vector2i = Vector2i(4096, 4096)
## IMPL: a tree's flock has its tile and this.
const TREE_KEY: Vector2i = Vector2i(8192, 8192)
## IMPL: so much of its feet is in the leaves (px).
const SUNK_PX: float = 1.0
const CELL: Vector2 = Vector2(28.0, 26.0)
const FADE: float = 2.5  # 1/s
## The sparrows where the picture is of whole dots (MapCam.dotted; assets/concept/04-env/fable-surface/src/sparrow.py): a cell (dots), its foot on the lower edge; columns:
## Pose; rows: a cock, a hen. They look to the right.
const SPARROWS: String = "res://art/fable/sparrow_fine_f01.png"
const SPARROW: Vector2 = Vector2(40.0, 32.0)
enum Pose { STAND, LOOK, PECK, PICK, HOP, UP, LEVEL, DOWN }
const BEAT: Array[int] = [Pose.UP, Pose.LEVEL, Pose.DOWN, Pose.LEVEL]
## PROVISIONAL (by eye), all: the pictures of a beat of its wings (1/s); how long it stands, pecks or looks about, all in one (s); how wide its feet are (units), and how high
## over the ground nothing of the dark under it is left (px).
const BEAT_PACE: float = 28.0
const PECKS: float = 1.7
const LOOKS: float = 3.4
const FEET: float = 0.1
const CLEAR_UP: float = 20.0


class Beast:
	var kind: int = Kind.RABBIT
	var herd: Vector2i = Vector2i.ZERO
	var at: Vector2 = Vector2.ZERO
	var home: Vector2 = Vector2.ZERO
	var way: Vector2 = Vector2.ZERO
	var left: bool = false
	var hen: bool = false  # by turns, in a flock
	var slope: Basis = Basis.IDENTITY  # the ground's, where it was looked at
	var slope_at: Vector2 = Vector2.INF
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
	var seat: float = 0.0  # how high in a tree it sits (px over the ground; 0: on the ground)
	var from: Vector2 = Vector2.ZERO  # where it set out from, going over to `home`, and how long that takes (s)
	var takes: float = 0.0

	## The place on the ground that is its own: under it, but for one that wheels or comes down.
	func foot() -> Vector2:
		return home if doing == Doing.LAND or doing == Doing.WHEEL else at


var beasts: Array[Beast] = []
var fled: int = 0  # tests
var sight: PackedVector2Array = []  # the ground nobody may see them come or go on, as last looked (_sight)
var _ground: Ground3D
var _data: WorldData
var _mat: ShaderMaterial
var _sparrows: ShaderMaterial  # null: they are on the sheet of the others
var _shade: FootShade3D  # under the sparrows: so low their shadow in the sun began a hand's breadth away from them
var _near: Dictionary[Vector2i, int] = {}  # the squares whose herd is out, and how many of it
var _away: Dictionary[Vector2i, float] = {}  # square -> when its herd comes back
var _now: float = 0.0
var _held: Dictionary[Vector2i, Array] = {}  # a field's flock -> the ripe plots it has, as last looked
var _trees: Dictionary[Vector2i, Vector2i] = {}  # a tree's flock -> the tile it was sent to (TreeBirds.NOWHERE: it sits there yet)
var _sent: Dictionary[Vector2i, float] = {}  # the trees whose flock went this day, and when
var _sent_on: int = -1
var _crowns: Dictionary[StringName, Crown] = {}  # this map's (Solids3D.crowned)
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
	if MapCam.now.dotted:
		_sparrows = _mat.duplicate()
		_sparrows.set_shader_parameter(&"sheet", load(SPARROWS) as Texture2D)
		_shade = FootShade3D.new(false)
		add_child(_shade)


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
	if _now - _looked >= LOOK:
		_looked = _now
		sight = _sight(middle, shown)
		_to_fields(middle, seen, who, asleep)
		_to_trees(middle, seen, asleep)
	if _shade != null:
		_shade.begin()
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
	if _shade != null:
		_shade.end()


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
## nothing is left. A flock out of the picture leaves for a field in it, or a nearer one, unseen; a tree's before a field's.
func _to_fields(middle: Vector2, seen: float, who: Array[Vector2], asleep: bool) -> void:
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
	for key: Vector2i in _trees:
		if _unseen(key):
			off[key] = INF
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
		var key: Vector2i = plots[0] + FIELD_KEY
		if _near.has(key) or plots.any(func(c: Vector2i) -> bool: return _now < _away.get(c + FIELD_KEY, 0.0)):
			continue
		var there: Array[Vector2i] = plots.filter(func(c: Vector2i) -> bool: return _perch(c).distance_to(middle) <= seen + BEYOND)
		if there.is_empty() or plots.any(func(c: Vector2i) -> bool: return who.any(func(w: Vector2) -> bool: return w.distance_to(_perch(c)) < CLEAR_OF)):
			continue
		if _held.size() + _trees.size() >= FLOCKS and (give_way.is_empty() or off[give_way[0]] <= far[plots[0]]):
			for tree: Vector2i in _trees:  # in sight: it is off, and the field has its place at one of the next looks
				_scatter(tree)
				return
			return
		var in_sight: bool = there.any(func(c: Vector2i) -> bool: return Geometry2D.is_point_in_polygon(_perch(c), sight))
		if _held.size() + _trees.size() >= FLOCKS:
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


## Whether nobody sees any of flock `key`.
func _unseen(key: Vector2i) -> bool:
	return beasts.all(func(b: Beast) -> bool: return b.herd != key or not Geometry2D.is_point_in_polygon(_behind(b), sight))


## The trees, looked at after the fields: sparrows sit in those of the day (TreeBirds) while there is somewhere to send them, the nearest first, as many flocks
## as the fields leave. One that sits out of sight gives way to a nearer tree.
func _to_trees(middle: Vector2, seen: float, asleep: bool) -> void:
	var day: int = _data.progress.day if _data.progress != null else 0
	if day != _sent_on:
		_sent_on = day
		_sent.clear()
	var there: Dictionary[Vector2i, Vector2i] = TreeBirds.there(_data, day)
	for key: Vector2i in _trees.keys():
		if not _near.has(key):
			_trees.erase(key)
		elif _trees[key] == TreeBirds.NOWHERE:
			if not Forest.is_tree(_data, key - TREE_KEY):
				_send(key)
			elif not there.has(key - TREE_KEY):
				_scatter(key)
		elif not TreeBirds.is_thing(_data, _trees[key]) or _now - _sent.get(key - TREE_KEY, 0.0) > CROSS_STAYS:
			_scatter(key)
	if asleep:
		return
	var free: Array[Vector2i] = there.keys()
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _tree_foot(a).distance_squared_to(middle) < _tree_foot(b).distance_squared_to(middle))
	for c: Vector2i in free:
		var key: Vector2i = c + TREE_KEY
		var foot: Vector2 = _tree_foot(c)
		if foot.distance_to(middle) > seen + BEYOND:
			return
		if _near.has(key) or _sent.has(c) or _now < _away.get(key, 0.0):
			continue
		if _held.size() + _trees.size() >= FLOCKS:
			var goes: Array[Vector2i] = _trees.keys().filter(func(k: Vector2i) -> bool:
				return _trees[k] == TreeBirds.NOWHERE and _unseen(k) and _tree_foot(k - TREE_KEY).distance_to(middle) > foot.distance_to(middle))
			if goes.is_empty():
				return
			_drop(goes[0])
		var many: int = _rng.randi_range(TREE_FLOCK.x, TREE_FLOCK.y)
		_near[key] = many
		_trees[key] = TreeBirds.NOWHERE
		var from: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * LANDS_FROM.x
		for i: int in many:
			var aside: float = (i - (many - 1) / 2.0) * SEATS_PX + _rng.randf_range(-2.0, 2.0)
			var seat: Vector3 = _seat(c, aside)
			var b: Beast = _new_beast(Kind.BIRD, key, foot + Ground3D.px_of(seat))
			b.seat = (seat.y + _ground.height(foot) - _ground.height(b.at)) / Ground3D.PX * MapCam.now.rise
			b.up = b.seat
			if _now > 3.0 and Geometry2D.is_point_in_polygon(_behind(b), sight):
				_come_down(b, from)


## Whoever of `players` lands an axe by a tree with sparrows sends them off. By what is seen of him, so it is the same for another's as for his own blow: a guest is
## told of no blow that fells nothing, nor on what tile it fell. One on the tree beside it will do: that is as near.
func struck(players: Array[Player]) -> void:
	if not _trees.values().has(TreeBirds.NOWHERE):
		return
	for p: Player in players:
		if p.action_anim != RigData.Anim.AXE or p.action_tick < Forest.impact_tick():
			continue
		for key: Vector2i in _trees.keys():
			if _trees[key] == TreeBirds.NOWHERE and WorldItems.in_reach(p.sim_position, key - TREE_KEY):
				_send(key)


## The flock of tree `key` goes over to what its tree leads to; into the sky if somebody has just picked the last.
func _send(key: Vector2i) -> void:
	var c: Vector2i = key - TREE_KEY
	_sent[c] = _now
	var to: Vector2i = TreeBirds.lead(TreeBirds.things(_data), c)
	if to == TreeBirds.NOWHERE:
		_scatter(key)
		return
	_trees[key] = to
	Sfx.play(&"birds_up", _tree_foot(c))
	for b: Beast in beasts:
		if b.herd != key or b.doing == Doing.FLEE:
			continue
		var home: Vector2 = _perch(to) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.3, 1.0) * CROSS_WIDE
		b.home = home if _free(home) else _perch(to)
		b.from = b.at
		b.seat = b.up
		b.takes = b.from.distance_to(b.home) / CROSS_PACE
		b.wait = b.takes + _rng.randf_range(0.0, CROSS_LATE)
		b.doing = Doing.CROSS
		b.left = MapCam.now.in_picture(b.home - b.from).x < 0.0


func _scatter(key: Vector2i) -> void:
	for b: Beast in beasts:
		if b.herd == key and b.doing != Doing.FLEE:
			_scare(b, b.at - Vector2.from_angle(_rng.randf() * TAU) * 10.0)
			return


## Where one is that goes over: up from its seat, and down to the ground there.
func _cross(b: Beast) -> void:
	var k: float = clampf(1.0 - b.wait / b.takes, 0.0, 1.0)
	b.at = b.from.lerp(b.home, k * k * (3.0 - 2.0 * k))
	b.up = lerpf(b.seat, 0.0, k * k) + CROSS_UP * sin(PI * k)
	if b.wait <= 0.0:
		b.seat = 0.0
		b.up = 0.0
		b.doing = Doing.REST
		b.wait = _rng.randf_range(0.4, 2.5)


static func _tree_foot(c: Vector2i) -> Vector2:
	return Vector2(c * Config.TILE) + Vector2(8.0, 16.0)


## Where in the tree on tile `c` one sits, so far (px) to the right of its trunk in the picture: from its foot, in the view's units. It is the top of the crown's
## outline there: whatever stands lower, or behind, a part of the crown may hide.
func _seat(c: Vector2i, aside: float) -> Vector3:
	var key: StringName = SolidArt.tree_key(c, _data.size)
	if not _crowns.has(key):
		_crowns[key] = Crown.new(key)
	var cam: MapCam = MapCam.now
	var right: Vector3 = cam.turned(Vector3(aside * Ground3D.PX, 0.0, 0.0))
	var up: Vector3 = cam.turned(Vector3(0.0, cos(cam.angle), -sin(cam.angle))) * Ground3D.PX
	var way: Vector3 = cam.turned(Vector3(0.0, -sin(cam.angle), -cos(cam.angle)))
	for high: int in range(_crowns[key].most, 0, -1):
		var on: Vector3 = _crowns[key].met(right + up * high - way * Crown.AWAY, way)
		if on.is_finite():
			return on - up * SUNK_PX
	return right + Vector3(0.0, SolidArt.spec(key).top * 0.8 * Ground3D.PX, 0.0)


## A tree's leaves as they are drawn: its model with the holes of its picture (solid.gdshader's ALPHA_SCISSOR_THRESHOLD).
class Crown:
	extends RefCounted
	const AWAY: float = 50.0
	const LEAVES: int = 16  # that a look goes through at most
	const DRAWN: float = 0.5

	var most: int = 0  # px over its foot in the picture none of it is higher than
	var _tris: TriangleMesh
	var _at: PackedVector3Array = []
	var _uv: PackedVector2Array = []
	var _order: PackedInt32Array = []
	var _leaves: Image

	func _init(key: StringName) -> void:
		var mesh: ArrayMesh = Solids3D.mesh(key)
		if mesh == null:
			return
		_tris = mesh.generate_triangle_mesh()
		var all: Array = mesh.surface_get_arrays(0)
		_at = all[Mesh.ARRAY_VERTEX]
		_uv = all[Mesh.ARRAY_TEX_UV]
		_order = all[Mesh.ARRAY_INDEX]
		_leaves = Solids3D.picture_of(key)
		var box: AABB = mesh.get_aabb()
		most = ceili((box.end.y + maxf(box.size.x, box.size.z)) / Ground3D.PX)

	## Where one that looks from `from` along `way` first sees it (INF: it looks past, or through its holes).
	func met(from: Vector3, way: Vector3) -> Vector3:
		for i: int in LEAVES if _tris != null else 0:
			var hit: Dictionary = _tris.intersect_ray(from, way)
			if hit.is_empty():
				return Vector3.INF
			var on: Vector3 = hit["position"]
			var faces: Vector3 = hit["normal"]
			var tri: int = hit["face_index"]
			if faces.dot(way) < 0.0 and _is_drawn(tri * 3, on):
				return on
			from = on + way * 0.002
		return Vector3.INF

	func _is_drawn(tri: int, on: Vector3) -> bool:
		var a: int = _order[tri]
		var b: int = _order[tri + 1]
		var c: int = _order[tri + 2]
		var part: Vector3 = Geometry3D.get_triangle_barycentric_coords(on, _at[a], _at[b], _at[c])
		var uv: Vector2 = _uv[a] * part.x + _uv[b] * part.y + _uv[c] * part.z
		var px: Vector2i = Vector2i(uv * Vector2(_leaves.get_size())).clamp(Vector2i.ZERO, _leaves.get_size() - Vector2i.ONE)
		return _leaves.get_pixelv(px).a >= DRAWN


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
	var from: Vector2 = b.home - Vector2(0.0, (LANDS_FROM.y + b.seat) * MapCam.now.along / MapCam.now.rise)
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
	_trees.erase(key)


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
	b.up = b.seat + LANDS_FROM.y * k * k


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
	b.hen = beasts.size() % 2 == 1
	b.wait = _rng.randf_range(0.2, 3.0)
	b.t = _rng.randf() * 10.0
	b.mesh = MeshInstance3D.new()
	b.mesh.mesh = Cards3D.unit()
	b.mesh.material_override = _mat
	if kind == Kind.BIRD and _sparrows != null:
		b.mesh.material_override = _sparrows
		b.mesh.set_instance_shader_parameter(&"as_far", -1.0)  # brought to the picture's dots (foot.gdshaderinc)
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
	if b.doing == Doing.CROSS:
		_cross(b)
		return
	if b.seat > 0.0 and b.doing == Doing.REST:  # in its tree it keeps its place
		if b.wait <= 0.0:
			b.left = not b.left
			b.wait = _rng.randf_range(1.5, 6.0)
		return
	for w: Vector2 in walkers:
		if b.seat == 0.0 and w.distance_to(b.foot()) < SHY[b.kind]:  # who goes by under its tree does not frighten it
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


## Which of its pictures sparrow `b` shows (Pose).
static func pose_of(b: Beast) -> int:
	if b.doing == Doing.FLEE or b.doing == Doing.LAND or b.doing == Doing.WHEEL or b.doing == Doing.CROSS:
		return BEAT[int(b.t * BEAT_PACE) % BEAT.size()]
	if b.doing == Doing.STROLL:
		return Pose.HOP if absf(sin(b.t * 14.0)) > 0.3 else Pose.STAND
	if b.seat > 0.0:
		return Pose.LOOK if fmod(b.t, LOOKS) < 0.8 else Pose.STAND
	var at: float = fmod(b.t, PECKS)
	if int(b.t / PECKS) % 3 == 2:
		return Pose.LOOK if at < 0.8 else Pose.STAND
	return Pose.STAND if at > 0.5 else (Pose.PECK if at > 0.1 and at < 0.24 or at > 0.3 and at < 0.44 else Pose.PICK)


## A sparrow dot for dot: seen from above it is not foreshortened (Cards3D).
func _show_sparrow(b: Beast) -> void:
	var px: float = Ground3D.PX / MapCam.DOTS_PX
	var hop: float = b.up + (roundf(8.0 * absf(sin(b.t * 14.0))) / MapCam.DOTS_PX if b.doing == Doing.STROLL else 0.0)
	var on: Vector3 = _ground.at(b.at, 0.0)
	b.mesh.position = on + Vector3(0.0, hop * Ground3D.PX / MapCam.now.rise, 0.0)
	b.mesh.rotation.y = MapCam.now.yaw
	b.mesh.scale = Vector3(SPARROW.x * px * (-1.0 if b.left else 1.0), SPARROW.y * px / cos(MapCam.now.angle), 1.0)
	b.mesh.set_instance_shader_parameter(&"cell", Vector4(pose_of(b) * SPARROW.x, SPARROW.y if b.hen else 0.0, SPARROW.x, SPARROW.y))
	b.mesh.set_instance_shader_parameter(&"there", b.there)
	b.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if (b.seat == 0.0 or b.doing == Doing.CROSS) and hop < CLEAR_UP:
		if b.at.distance_squared_to(b.slope_at) > FootShade3D.SLOPE_PX * FootShade3D.SLOPE_PX:
			b.slope_at = b.at
			b.slope = _ground.lies(b.at, FootShade3D.SLOPE_PX) * Basis(Vector3.UP, MapCam.now.yaw)
		_shade.put(on, b.slope, FEET, b.there * (1.0 - hop / CLEAR_UP))


## Its picture: which of the sheet's row, and how high it hops.
func _show(b: Beast) -> void:
	if b.kind == Kind.BIRD and _sparrows != null:
		_show_sparrow(b)
		return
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
			if b.doing == Doing.FLEE or b.doing == Doing.LAND or b.doing == Doing.WHEEL or b.doing == Doing.CROSS:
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
