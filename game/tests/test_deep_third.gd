extends "res://tests/base_test.gd"
## The third dungeon's own look (DeepThird, DeepLook.Which.THIRD): only there and only with its art; that the lava one sees lies where the lava is that holds one up;
## its light and its sparks; that its columns close every wall, stand where their picture has them and hide nothing that hangs on it. Headless, and without the art:
## how it looks is for a window.

const THIRD: int = Config.MAP_DUNGEON3
const SEEDS: Array[int] = [1, 3, 17, 40]
const NEAR: float = 0.35  ## tiles: so near its tiles' edge the shore may lie to either side


func run() -> Array[String]:
	var was: Vector2i = Vector2i(DeepLook._there, DeepLook._third)
	DeepLook._there = 1
	_check_which()
	DeepLook._third = 1
	for s: int in SEEDS:
		_check_lava(s)
	_check_pool_lights()
	_check_columns()
	_check_heads()
	_check_ore()
	_check_drawn_once()
	_check_hall()
	DeepLook._there = was.x
	DeepLook._third = was.y
	return failures


static func _world(s: int, map: int = THIRD) -> WorldData:
	return DungeonGen.build(s, DungeonSet.WIDE.sizes[map], map)[0]


static func _plan(s: int, map: int = THIRD) -> DeepPlan:
	return DeepPlan.new(_world(s, map), null, DeepPlan.Buried.new())


func _check_which() -> void:
	DeepLook._third = 0
	check_eq(DeepLook.which_of(THIRD), DeepLook.Which.SECOND, "without its art it has the second's look")
	var p: DeepPlan = _plan(3)
	check(p.second and not p.third, "and is built as that one is")
	DeepLook._third = 1
	p = _plan(3)
	check(p.second and p.third and p.look() == DeepLook.Which.THIRD, "with it, it has its own")
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2] as Array[int]:
		p = _plan(3, map)
		check(not p.third and p.lava.is_empty() and int(p.look()) == map - Config.MAP_DUNGEON, "dungeon %d keeps its own" % map)


## Every point of the floor's small picture against the tiles the rules go by.
func _check_lava(s: int) -> void:
	var p: DeepPlan = _plan(s)
	var ways: DeepWays = DeepWays.new(p)
	p.spots = DeepSpots.new(p, ways)
	var g: DeepGround = DeepGround.new(p, ways)
	g.lay(Rect2i(Vector2i.ZERO, p.size))
	var on: Dictionary[Vector2i, bool] = {}
	for y: int in p.size.y:
		for x: int in p.size.x:
			if WorldData.is_lava(p.data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y))):
				on[Vector2i(x, y)] = true
	check(on.size() > 50, "seed %d has lava (%d tiles)" % [s, on.size()])
	var dry: int = 0  # lava that looks like floor, well within
	var wet: int = 0  # floor that looks like lava, well away
	var middles: int = 0
	var per: int = DeepGround.PER
	for c: Vector2i in on:
		for o: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i.ZERO, Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)] as Array[Vector2i]:
			if not p.inside(c.x + o.x, c.y + o.y) or p.rock(c.x + o.x, c.y + o.y):
				continue
			for k: int in per * per:
				var at: Vector2 = Vector2(c + o) + Vector2(k % per + 0.5, k / per + 0.5) / per
				var melts: bool = g.ask[(int(at.y * per) * p.size.x * per + int(at.x * per)) * 4 + 3] > 127
				var to_dry: float = INF
				var to_lava: float = INF
				for j: int in range(-2, 3):
					for i: int in range(-2, 3):
						var t: Vector2i = Vector2i(at.floor()) + Vector2i(i, j)
						var far: float = at.distance_to(at.clamp(Vector2(t), Vector2(t + Vector2i.ONE)))
						if on.has(t):
							to_lava = minf(to_lava, far)
						else:
							to_dry = minf(to_dry, far)
				dry += int(to_dry > NEAR and not melts)
				wet += int(to_lava > NEAR and melts)
				middles += int(to_dry > NEAR and melts)
	check(dry == 0 and wet == 0 and middles > 100, "seed %d: what looks like lava is (%d points do not and are, %d look so and are not, %d are and do)" % [s, dry, wet, middles])


func _check_pool_lights() -> void:
	var p: DeepPlan = _plan(3)
	var pools: Array[Vector3] = DungeonGen.lava_pools(p.data)
	check_eq(p.pools.size(), pools.size(), "every pool has its middle")
	var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
	for y: int in p.size.y:
		for x: int in p.size.x:
			DeepThird.over_lava(lot, p, x, y)
	check_eq(lot.lamps.size(), pools.size(), "and one light")
	for q: Vector3 in pools:
		check(lot.lamps.any(func(l: DeepLamps.Lamp) -> bool: return Vector2(l.at.x, l.at.z).distance_to(Vector2(q.x, q.y) / Config.TILE) < 0.8 and l.reach > q.z / Config.TILE), "over it, and past its shore")
	check(lot.motes.size() > 0 and lot.motes.all(func(m: DeepLot.Mote) -> bool: return p.lava.has(Vector2i(floori(m.at.x), floori(m.at.z)))), "sparks rise from lava alone")


func _check_columns() -> void:
	var widest: int = 0
	for m: int in DeepThird.MEETS:
		widest = maxi(widest, maxi(m, DeepMason.TILE - m))
	check(DeepThird.MEETS.size() * DeepMason.TILE == int(DeepCut.SIZE.x), "their picture goes once round")
	check(widest * DeepThird.STANDS_OUT * DeepCut.DOT <= DeepThird.FRONT + 0.001 and widest < 24, "no column stands out past what hangs on the wall")
	for r: Rect2 in [DeepThird.CAPS, DeepThird.IN_FACE, DeepThird.STANDING] as Array[Rect2]:
		var n: int = DeepThird.CAP_LOOKS if r == DeepThird.CAPS else DeepThird.CRYSTALS
		check(Rect2(Vector2.ZERO, DeepCut.SIZE).encloses(Rect2(r.position + Vector2((n - 1) * DeepThird.APART, 0.0), r.size)), "its pictures lie in the atlas")
	var p: DeepPlan = _plan(3)
	var shape: DeepShape = _shape(p)
	var walls: int = 0
	var open: int = 0
	var behind: int = 0
	var strays: int = 0
	var tallest: float = 0.0
	for y: int in range(2, p.size.y - 2):
		for x: int in range(2, p.size.x - 2):
			for side: DeepCut.Facing in [DeepCut.Facing.SOUTH, DeepCut.Facing.EAST, DeepCut.Facing.WEST] as Array[DeepCut.Facing]:
				var next: Vector2i = Vector2i(x, y) + DeepShape.STEPS[side]
				if not p.rock(x, y) or p.rock(next.x, next.y) or walls >= 300:
					continue
				walls += 1
				var cut: DeepCut = DeepCut.new(p, shape)
				var s0: int = x if DeepCut.across(side) else y
				DeepThird.columns(DeepMason.new(cut), x, y, side, DeepCut.plane_of(x, y, side), s0, Vector2.ZERO)
				var wide: Dictionary[int, float] = {}  # by sixteenths of the tile: how much of the way from the floor to the rock's edge has a front
				var most: float = 0.0
				var l: Vector2 = cut.edge(x, y, side)
				for i: int in range(0, cut.solid.at.size(), 4):
					var low: float = INF
					var high: float = -INF
					var from: float = INF
					var to: float = -INF
					for k: int in 4:
						var v: Vector3 = cut.solid.at[i + k]
						low = minf(low, v.y)
						high = maxf(high, v.y)
						from = minf(from, (v.x if DeepCut.across(side) else v.z) - s0)
						to = maxf(to, (v.x if DeepCut.across(side) else v.z) - s0)
						var row: float = cut.solid.uv[i + k].y * DeepCut.SIZE.y
						strays += int(cut.solid.uv2[i].y == -1.0 and (row < DeepCut.RAW_ROW - 0.01 or row > DeepCut.RAW_ROW + 96.01))
					if cut.solid.uv2[i].y == -1.0:
						most = maxf(most, high)
						for q: int in 16:
							if from <= (q + 0.5) / 16.0 and to >= (q + 0.5) / 16.0:
								wide[q] = wide.get(q, 0.0) + high - low
				open += int(wide.size() < 16 or wide.values().any(func(far: float) -> bool: return far < minf(l.x, l.y) - 2.0 * DeepCut.DOT))
				tallest = maxf(tallest, most)
				var hangs: DeepCut = DeepCut.new(p, shape)
				hangs.stamp(side, DeepCut.plane_of(x, y, side), DeepThird.IN_FACE, s0 + 0.5, 0.8, DeepVeins.LUMP_OUT, 1, Color.WHITE)
				var out: float = absf((hangs.cards.at[0].z if DeepCut.across(side) else hangs.cards.at[0].x) - DeepCut.plane_of(x, y, side))
				behind += int(out < DeepThird.FRONT)
	check(walls == 300 and open == 0, "columns close every wall from the floor to the rock's edge (%d of %d do not)" % [open, walls])
	check_eq(behind, 0, "and what hangs on one hangs before them")
	check(tallest > 96.0 * DeepCut.DOT and strays == 0, "the highest (%.1f units) are higher than their picture, and still show nothing else (%d corners do)" % [tallest, strays])
	_check_hung(p)


## Chains and soot hang before the columns too, and no stone lies in the lava.
func _check_hung(p: DeepPlan) -> void:
	var lent: Array[StringName] = []  # the pieces are the art's
	for key: StringName in [&"things/chain0", &"things/torch0", &"things/torch1", &"things/brazier"] as Array[StringName]:
		if not DeepPieces._all.has(key):
			DeepPieces._all[key] = DeepPieces.Piece.new()
			DeepPieces._all[key].at = PackedVector3Array([Vector3.ZERO])
			DeepPieces._all[key].normal = PackedVector3Array([Vector3.UP])
			lent.append(key)
	var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
	DeepThings.new(p, lot)._torch(5, 7)
	check(lot.soot.size() == 1 and lot.soot[0].z > 7.0 + DeepThird.FRONT, "its lamps' soot is on the columns, not behind them")
	var hung: float = _hung_at(p)
	p.third = false
	check_eq(snappedf(hung - _hung_at(p), 0.001), DeepThird.FRONT, "a chain hangs as far before them as before hewn stones")
	p.third = true
	for key: StringName in lent:
		DeepPieces._all.erase(key)
	var shape: DeepShape = _shape(p)
	var cut: DeepCut = DeepCut.new(p, shape)
	var walls: DeepWalls = DeepWalls.new(cut)
	for c: Vector2i in p.lava:
		walls.tile(c.x, c.y)
	check(p.lava.size() > 50 and cut.cards.at.is_empty(), "no stone fell into the lava (%d corners)" % cut.cards.at.size())


static func _hung_at(p: DeepPlan) -> float:
	var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
	DeepThings.new(p, lot)._hang(&"chain0", 5, 7)
	var far: float = -INF
	for at: Vector3 in lot.things.at:
		far = maxf(far, at.z)
	return far


static func _shape(p: DeepPlan) -> DeepShape:
	var flat: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	flat.fill(Color(0.5, 0.5, 0.5))
	var shape: DeepShape = DeepShape.new(p, flat)
	shape.measure()
	shape.swell(Rect2i(0, 0, p.size.x + 1, p.size.y + 1))
	shape.lay(Rect2i(-1, -1, p.size.x + 2, p.size.y + 2))
	return shape


## Ore that shows none of its faces, with the ground turned (test_deep3d.gd, _check_heaps): what is seen of each heap over the heads that stand before it, and by its own light.
func _check_ore() -> void:
	var eye: Vector3 = MapCam.MA.back() * 4.0
	var heaps: int = 0
	var dark: int = 0
	var buried: Array[Vector2i] = []
	for s: int in [8, 17] as Array[int]:
		var p: DeepPlan = _plan(s)
		p.turned = true
		var shape: DeepShape = DeepShape.new(p, Image.create_empty(256, 256, false, Image.FORMAT_RGBA8))
		shape.measure()
		shape.swell(Rect2i(Vector2i.ZERO, p.size))
		shape.lay(Rect2i(Vector2i.ZERO, p.size), false)
		for y: int in p.size.y:
			for x: int in p.size.x:
				if p.ore(x, y) == 0 or not p.rock(x + 1, y) or not p.rock(x, y + 1) or p.rock(x - 1, y) and p.rock(x, y - 1):
					continue
				heaps += 1
				var own: DeepCut = DeepCut.new(p, shape)
				DeepVeins.new(own).on_top(x, y, shape.tops(x, y))
				var rock: DeepCut = DeepCut.new(p, shape)
				var walls: DeepWalls = DeepWalls.new(rock)
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)] as Array[Vector2i]:
					if p.rock(x + c.x, y + c.y):
						walls.tile(x + c.x, y + c.y)
				var seen: int = 0
				for i: int in range(0, own.cards.at.size() - 3, 4):
					var q: PackedVector3Array = own.cards.at.slice(i, i + 4)
					if q[2].y - q[1].y < 0.1 or Vector2(q[2].x - q[1].x, q[2].z - q[1].z).length() > 0.001:
						continue    # the vein, which lies
					dark += int(own.cards.uv2[i].y <= (0.25 if p.ore(x, y) == Walls.ORE_THIRD else 0.0))
					seen += int(_open(rock.solid, q[0].lerp(q[2], 0.5).lerp((q[2] + q[3]) / 2.0, 0.5), eye))
				if seen < 1:
					buried.append(Vector2i(x, y))
	check(heaps > 20, "setup: %d heaps" % heaps)
	check_eq(dark, 0, "they shine by themselves there too, the red ore more")
	check_eq(buried, [] as Array[Vector2i], "and something of every heap is seen")


## Nothing of `of` lies between `from` and `from` + `way`.
static func _open(of: DeepBag, from: Vector3, way: Vector3) -> bool:
	for i: int in range(0, of.index.size(), 3):
		if typeof(Geometry3D.segment_intersects_triangle(from, from + way, of.at[of.index[i]], of.at[of.index[i + 1]], of.at[of.index[i + 2]])) != TYPE_NIL:
			return false
	return true


## Near a floor, and where the rock falls away, its top is the heads of columns: they hide no more than the rock did, lie over no floor and leave no hole; and where it steps down to
## other rock columns close the step.
func _check_heads() -> void:
	var asked: bool = MapCam.asked
	MapCam.asked = true
	var p: DeepPlan = _plan(3)
	MapCam.asked = asked
	var shape: DeepShape = _shape(p)
	var white: PackedColorArray = []
	white.resize((DeepShape.NET + 1) * (DeepShape.NET + 1))
	white.fill(Color.WHITE)
	var broken: int = 0
	var heads: int = 0
	var tall: int = 0
	var out: int = 0
	var thin: int = 0
	var over: float = 0.0
	var steps: int = 0
	var open: int = 0
	var cracks: int = 0
	var afloat: int = 0
	for y: int in range(2, p.size.y - 2):
		for x: int in range(2, p.size.x - 2):
			if not p.rock(x, y):
				continue
			var t: Vector4 = shape.tops(x, y)
			if DeepThird.breaks(t, Vector4(shape.far(x, y), shape.far(x + 1, y), shape.far(x, y + 1), shape.far(x + 1, y + 1))):
				broken += 1
				var cut: DeepCut = DeepCut.new(p, shape)
				DeepThird.heads(cut, x, y, t, white)
				var tops: Dictionary[int, bool] = {}  # by dots
				for i: int in range(0, cut.solid.at.size(), 4):
					if cut.solid.normal[i].y > 0.5:
						tops[roundi(cut.solid.at[i].y / DeepCut.DOT)] = true
				DeepVeins.new(cut).crack(x, y, 2)
				for i: int in range(0, cut.cards.at.size(), 4):
					if cut.cards.normal[i].y > 0.5:
						cracks += 1
						afloat += int(not tops.has(roundi((cut.cards.at[i].y - 0.02) / DeepCut.DOT)))
				var wide: float = 0.0
				var top: float = -INF
				for k: int in white.size():
					top = maxf(top, shape.top(t, x, y, k % (DeepShape.NET + 1), k / (DeepShape.NET + 1)).y)
				for i: int in range(0, cut.solid.at.size(), 4):
					var v: PackedVector3Array = cut.solid.at.slice(i, i + 4)
					for c: Vector3 in v:
						out += int(c.x < x - 0.001 and not p.rock(x - 1, y) or c.x > x + 1.001 and not p.rock(x + 1, y) or c.z < y - 0.001 and not p.rock(x, y - 1) or c.z > y + 1.001 and not p.rock(x, y + 1))
					if cut.solid.normal[i].y < 0.5:
						continue
					heads += 1
					tall += int(v[0].y > top + 0.3)
					var m: Vector2i = (Vector2((v[0].x + v[1].x + v[2].x + v[3].x) * 0.25 - x, (v[0].z + v[1].z + v[2].z + v[3].z) * 0.25 - y) * DeepShape.NET).round().clampf(0.0, DeepShape.NET)
					over += v[0].y - shape.top(t, x, y, m.x, m.y).y
					wide += absf((v[2].x - v[0].x) * (v[3].z - v[1].z) - (v[3].x - v[1].x) * (v[2].z - v[0].z)) * 0.5
				thin += int(wide < 0.75)
			for side: DeepCut.Facing in [DeepCut.Facing.SOUTH, DeepCut.Facing.EAST] as Array[DeepCut.Facing]:
				var next: Vector2i = Vector2i(x, y) + DeepShape.STEPS[side]
				if not p.rock(next.x, next.y):
					continue
				var cut: DeepCut = DeepCut.new(p, shape)
				var mine: Vector2 = cut.edge(x, y, side)
				var its: Vector2 = cut.edge(next.x, next.y, ((side + 2) % 4) as DeepCut.Facing)
				if minf(mine.x - its.x, mine.y - its.y) < 0.4:
					continue
				steps += 1
				DeepWalls.new(cut).tile(x, y)
				var plane: float = DeepCut.plane_of(x, y, side)
				var s0: int = x if DeepCut.across(side) else y
				var closed: Dictionary[int, float] = {}
				for i: int in range(0, cut.solid.at.size(), 4):
					var v: PackedVector3Array = cut.solid.at.slice(i, i + 4)
					if cut.solid.uv2[i].y != -1.0 or absf(cut.solid.normal[i].y) > 0.5:
						continue
					var a: float = (v[0].x if DeepCut.across(side) else v[0].z) - s0
					var b: float = (v[1].x if DeepCut.across(side) else v[1].z) - s0
					var far: float = absf((v[0].z if DeepCut.across(side) else v[0].x) - plane)
					var at: float = (a + b) * 0.5
					if far > DeepThird.FRONT + 0.001:
						continue
					var gone: float = maxf(v[2].y - maxf(v[0].y, lerpf(its.x, its.y, at)), 0.0) / (lerpf(mine.x, mine.y, at) - lerpf(its.x, its.y, at) - 2.0 * DeepCut.DOT - absf(mine.y - mine.x) * 0.3)
					for q: int in 16:
						if minf(a, b) <= (q + 0.5) / 16.0 and maxf(a, b) >= (q + 0.5) / 16.0:
							closed[q] = closed.get(q, 0.0) + gone
				open += int(closed.size() < 16 or closed.values().any(func(part: float) -> bool: return part < 1.0))
	check(broken > 500 and heads >= broken * 8, "near a floor and where it falls away columns end (%d tiles, %d halves of heads)" % [broken, heads])
	check_eq(tall, 0, "none stands far over the rock that was there")
	check_eq(out, 0, "none lies over a floor")
	check_eq(thin, 0, "and they cover their tiles")
	check(cracks >= broken * 4 and afloat == 0, "a crack over them lies on them (%d of %d do not)" % [afloat, cracks])
	check_between(over / heads, -0.06, 0.06, "on the whole they are as high as that rock")
	check(steps > 20 and open == 0, "columns close the steps of the rock (%d of %d do not)" % [open, steps])


## Its boss's room: fires along the walls and never in a way out, and pillars that stand where the rules have them, closed to who looks, in each of their looks.
func _check_hall() -> void:
	var least: int = 8
	var wrong: int = 0
	var hides: int = 0
	for s: int in range(1, 31):
		var d: WorldData = _world(s)
		var p: DeepPlan = DeepPlan.new(d, null, DeepPlan.Buried.new())
		var room: Rect2i = p.rooms[p.boss_room]
		least = mini(least, p.fires.size())
		check(room == DungeonGen.kept_room(s, p.size, THIRD), "seed %d: it knows its boss's room" % s)
		for c: Vector2i in p.fires:
			var out: Vector2i = DeepShape.STEPS[p.fires[c]]
			var along: Vector2i = Vector2i(out.y, out.x)
			var at: Vector3 = DeepHall.at(c, p.fires[c])
			hides += int(Walls.ore_at(d, c + out) != Walls.ORE_NONE)
			wrong += int(not room.has_point(c) or p.rock(c.x, c.y) or Vector2i(floori(at.x), floori(at.z + DeepHall.ITS_MIDDLE)) != c)
			for k: int in [-1, 0, 1] as Array[int]:
				wrong += int(not p.rock(c.x + out.x + along.x * k, c.y + out.y + along.y * k))
	check(least >= 6 and wrong == 0, "fires stand by its walls (%d at least), none in a way out (%d do)" % [least, wrong])
	check_eq(hides, 0, "nor before ore")
	_check_fires_stay()
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2] as Array[int]:
		check(_plan(3, map).fires.is_empty(), "and only in this one's (%d)" % map)
	var tall: Array[float] = []
	for look: int in DeepHall.LOOKS:
		var bags: Array[DeepBag] = DeepHall.pillar(look)
		var high: float = 0.0
		var far: float = 0.0
		var full: float = 0.0  # the room inside it, as its sides enclose it: one that faced inward would take its part away again
		var strays: int = 0
		for bag: DeepBag in bags:
			for i: int in range(0, bag.index.size(), 3):
				var a: Vector3 = bag.at[bag.index[i]]
				full -= a.dot(bag.at[bag.index[i + 1]].cross(bag.at[bag.index[i + 2]])) / 6.0 if bag == bags[0] else 0.0
			for i: int in bag.at.size():
				high = maxf(high, bag.at[i].y)
				far = maxf(far, maxf(absf(bag.at[i].x), absf(bag.at[i].z)))
				strays += int(bag.at[i].y < -0.05 or bag.uv2[i].y == -1.0 and (bag.uv[i].y * DeepCut.SIZE.y < DeepCut.RAW_ROW or bag.uv[i].y * DeepCut.SIZE.y > DeepCut.RAW_ROW + 96.0))
		tall.append(high)
		check_between(full, _stone_of(look) - 0.03, _stone_of(look) + 0.03, "look %d: every side faces outward" % look)
		check_eq(strays, 0, "look %d: and shows its own picture" % look)
		check(far < (0.7 if look < 2 else 1.2), "look %d: what lies about it stays by it (%.2f)" % [look, far])
		check(bags[1].is_empty() == (look == 3), "look %d: cracked while it stands" % look)
	check(tall[0] > 2.4 and tall[0] < 2.7 and tall[1] == tall[0] and tall[3] < 0.8, "as high as the other dungeons' (%s)" % [tall])
	check(DeepHall.pillar(2)[0].at.size() > DeepHall.pillar(0)[0].at.size(), "and pieces of it lie round one that is nearly through")
	for file: String in ["rock", "cut"] as Array[String]:
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(DeepLook.SHADERS + file + ".gdshader")
		var had: int = m.shader.get_shader_uniform_list().size()
		m = DeepLook.new(DeepLook.Which.THIRD).standing(m)
		check(had > 5 and m.shader.get_shader_uniform_list().size() == had and m.shader.code.contains("#define STANDS"), "its %s has a shader that can be read (%d)" % [file, had])


## So much stone is in a pillar of look `look`: its columns are six-sided, and closed.
static func _stone_of(look: int) -> float:
	var out: float = 0.0
	for k: int in DeepHall.BUNDLE.size():
		out += DeepHall.THICK * DeepHall.THICK * (DeepHall.BUNDLE[k].z if look < 2 else DeepHall.BROKEN[k] if look == 2 else DeepHall.HEAP[k])
	for s: Vector3 in DeepHall.STUBS:
		out += DeepHall.STUB_THICK * DeepHall.STUB_THICK * s.z
	for k: int in DeepHall.FELL_OFF[look]:
		var way: Vector2 = DeepHall.FELL[k][1]
		var thick: float = DeepHall.FELL[k][2]
		out += thick * thick * way.length()
	return out * 1.5 * sqrt(3.0)


## They are laid, each with its light; and a dungeon that is built anew after somebody dug there has them where they were, the one whose wall is gone too.
func _check_fires_stay() -> void:
	var lent: bool = not DeepPieces._all.has(&"things/brazier")
	if lent:
		DeepPieces._all[&"things/brazier"] = DeepPieces.Piece.new()
	var d: WorldData = _world(3)
	var was: DeepPlan = DeepPlan.new(d, null, DeepPlan.Buried.new())
	var dug: Array[Vector2i] = []
	for c: Vector2i in was.fires:
		dug.append(c + DeepShape.STEPS[was.fires[c]])
	check_eq(_lit(was), was.fires.size(), "each fire is laid, with a lamp")
	var copy: WorldData = WorldData.new(d.size)
	copy.map_id = d.map_id
	copy.world_seed = d.world_seed
	for l: int in d.layers.size():
		copy.layers[l] = d.layers[l].duplicate()
	for c: Vector2i in dug:
		copy.set_value(WorldData.Layer.WALL, c, 0)
	var now: DeepPlan = DeepPlan.new(copy, null, DeepPlan.Buried.new())
	check(now.dug(dug[0].x, dug[0].y) and now.fires == was.fires, "they stay where they are when the walls behind them are dug away")
	check_eq(_lit(now), was.fires.size(), "and burn on")
	if lent:
		DeepPieces._all.erase(&"things/brazier")


static func _lit(p: DeepPlan) -> int:
	p.spots = DeepSpots.new(p, DeepWays.new(p))
	var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
	var things: DeepThings = DeepThings.new(p, lot)
	for c: Vector2i in p.fires:
		things.tile(c.x, c.y)
	return lot.lamps.size()


## Where the floor shows the lava nobody lays another over it.
func _check_drawn_once() -> void:
	var d: WorldData = _world(3)
	check(DeepLook.melts(d) and not DeepLook.melts(_world(3, Config.MAP_DUNGEON2)), "the floor shows the lava, in the third dungeon")
	DeepLook._third = 0
	check(not DeepLook.melts(d), "and not without its art")
	DeepLook._third = 1
	var knows: Array[String] = []
	for u: Dictionary in DeepLook.melting().get_shader_uniform_list():
		knows.append(str(u["name"]))
	check(knows.has("melt") and knows.has("ask"), "its floor's shader compiles (%d)" % knows.size())
