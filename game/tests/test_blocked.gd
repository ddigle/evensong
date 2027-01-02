extends "res://tests/base_test.gd"
## Perf [7] and [12] (2026-12-11): the blocked byte per cell (WorldData.blocked_grid) that Movement and line of sight read, and the
## herd's hoisted temporaries, give the same answers as before, bit for bit.
##
## Side by side: `Old` below is the code as it was (Movement.is_blocked, blocked_cells, side_bands, obstacles, can_stand, step;
## Combat.blocks_line, line_clear, cells_on_line, ground_clear, box_outside_light), copied unchanged. Every query is asked of both over
## the surface (with and without the start village, its shrines, the second entrance and the merchant), the first and the second dungeon
## (their boss rooms' pillars as blockers), several seeds, then again after rounds of edits through every path a cell changes by (a
## session's EditLog.apply_to_data on host and client, WorldData.set_value, put_placeable, the building pieces, mining's hits and breaks,
## doors opening and closing, stations and lanterns put down and lifted, the boss's pillars), after a snapshot round trip (saves, loads
## and a late joiner's map) and after a direct layer write announced with layers_changed().
## Catch-all: the kept bytes are checked against a fresh build (WorldData.blocked_grid_fresh) after the direct write and every few
## seconds of the recorded runs, so a write that goes around set_value on a path not listed here fails too.
## Recorded: the old code's digests of whole runs (the herd, a night fight on the surface, the first dungeon with its boss room, the
## second dungeon; players walking, heretics chasing, aiming and casting, walls built, mined and doors opened during the run): every
## position, state and HP each tick must hash the same.

const NewWorlds := preload("res://tests/test_new_worlds.gd")
const TICK: float = 1.0 / 60.0
const SEEDS: PackedInt32Array = [Config.DEFAULT_SEED, 2, 7]
## WALL bytes an edit writes: none, rock (fresh and cracked), bedrock, a built stone wall, a door closed and open, the retired 6.
const WALL_VALUES: PackedInt32Array = [0, 0x01, 0x11, 0x31, 0x02, 0x03, 0x04, 0x05, 0x06, 0x0F]
## The old code's digests (recorded on f76ff0b before the switch).
## loop 12-24: the lamp fox and the ash owl start with 55 HP (with their old 46 and 44 the old hashes, checked): the herd was
## ccb43550b4b3034bd01ab5fa4d08927b, the surface fight 296a24fc368f3ce555d8ad696a1d3fd2.
## loop 12-24: fleeing prey does not hop to and fro along an edge (CreatureSim.fled); was 18bc9a78fe34e4ce54db38f6db793685
## (the same without that one change, checked).
## loop 12-25: nor along a wall or round its corner (CreatureSim.moved); was 1fd7a63ff116a867175b26d1bb85bb71 (the same without it, checked).
## Then the silver stag and the ash owl come from the altar's tier 1 on, foxes in their places before (Creatures.who_comes): this world is at tier 0; was
## baa753a23a0ba448fcd426cf03a91491 (the same with both kinds' "tier" at 0, checked).
const GOLDEN_HERD: String = "0e43cb204f9fa3a669039cd1212446bc/13"
## R85: a heretic looks for its target every Config.HERETIC_RETARGET_TICKS (the three fights; at 1 the old hashes, checked):
## surface was 5385eba66a9383d7ac88f17ba497bd18, dungeon 1 26519ff4608701aaa4ff4d016ae8235a, dungeon 2 99dbe07891f45a0846f54271af819499
## loop 12-24: a walker hung on a corner by less than the dead zone clears it (Movement.off_corner); was 86c0645499f06858682b5c5727deb5cb
## (the same without that one change, checked).
## Then, loop 12-26: a heretic that loses its target near home stays there (Config.HERETIC_HOME_NEAR_PX), and gives its way home up by the nearest
## it has come (HereticSim.home_yet); was 38b2e4bb42a8acdc3a75ba4521b7f4f8 (the same without those two changes, checked).
## Then foxes in the stag's and the owl's places at tier 0, as in the herd above; was 3955f730f70b6c73839a58d7c70c1dad (the same with both kinds'
## "tier" at 0, checked).
const GOLDEN_SURFACE_FIGHT: String = "59685b3621c6c80226577611ee086973/9/9"
## loop 12-24: a walker hung on a corner by less than the dead zone clears it (Movement.off_corner); was e1c49e0270e70455e7b3bb1f31f0522c
## (the same without that one change, checked).
## Then, loop 12-24: a swing hits a foe within 1 px of its feet whichever way it goes (Combat.ON_ORIGIN_PX); was
## 79bc5fb25f751149332aeda2b1cce0a0 (the same without that one change, checked).
## Then, loop 12-26: a heretic that loses its target near home stays there (Config.HERETIC_HOME_NEAR_PX), and gives its way home up by the nearest
## it has come (HereticSim.home_yet); was 009c083ba23f959f39d66e5b424a5483 (the same without those two changes, checked).
## Then a flagellant's run hurts its own (Config.CHARGE_HURTS_FOES); was 500fd683b414325cd01941c864f89d7f (the same with that off, checked).
## Then a flagellant whose charge rests stands beside its target, not on his place (Arena._rest_beside); was 3543aa110c0eb03b7383ae010f0e40c9 (the same
## with that off, checked).
## Then a flagellant brings down the rock it strikes (Config.FOES_BREAK_ROCK); was a96f322637e2792ae2226d42a77b04ff (the same with that off, checked).
const GOLDEN_DUNGEON1_FIGHT: String = "37f398ed5fdfceb60f104d0b69746478/5/6"
## R84: a pool's hit leaves no invulnerability (players in the bloated ones' pools take more hits); was 1a758cadea323f08f14f4fe9efec26b0
## (the old code's, matched with that one change turned back).
## loop 12-24: a hound within a step of its place beside the player stands (it stepped to and fro); was f529884326f921cdb51493194adf082f (the
## same with that one change turned back, checked).
## loop 12-24: a hound whose side is in a wall comes straight in; was a76b416db796722c37fda0bb7b264ccd (the same with that one change turned
## back, checked).
## loop 12-24: a walker hung on a corner by less than the dead zone clears it (Movement.off_corner); was 5e16ea0525830240c0431cca0685ad2b
## (the same without that one change, checked).
## Then, loop 12-24: a walker hung on a jamb or a corner by less than half its width goes round it (Movement.past_corner); was
## c423015519c7b5228b83db051a4751e1 (the same without that one change, checked).
## Then, loop 12-26: a heretic that loses its target near home stays there (Config.HERETIC_HOME_NEAR_PX), and gives its way home up by the nearest
## it has come (HereticSim.home_yet); was 69d881a2376d5a5e557eb51eb8eb85d9 (the same without those two changes, checked).
## Taken again when a bloated one's burst began to hurt its own pack (Config.BURST_HURTS_FOES): with that off the old one (2b0afb9c) comes back.
## Then ● spine.md 2: a hound bites for 10, not 8; was 7a0a9e109a6803a7e5039c6ae9b51fb5 (the same with that one number back, checked).
## Then a hound leaps only where its body gets through (Arena._leap_fits); was 05d70a053613a3d2d96e997624612d23 (the same with that off, checked).
## Then a hound stands where its leap ended (its row's "rest"); was ce5d05130eeafe673f8736842660e862 (the same with that at 0, checked).
## Then a flagellant's run hurts its own (Config.CHARGE_HURTS_FOES); was 1b5f1a627c5a38de15bed0d943424cdc (the same with that off, checked).
## Then a hound whose side is in a wall, and a flagellant, rest beside their target, not on his place (Arena._rest_beside); was
## a82e02532ff69e0922a9419aeea4dbb6 (the same with that off, checked).
## Then a bloated one or a flagellant brings down the rock it strikes (Config.FOES_BREAK_ROCK); was 58c8b179148f7d7110c40755b3a88ed6 (the same with that off, checked).
const GOLDEN_DUNGEON2_FIGHT: String = "8c5cbd3a4d3542cfc59b6e0e69dde80e/8/9"

var _nodes: Array[Node] = []
var _first_bad: Dictionary[String, String] = {}


## The code as it was before the blocked byte (perf [7]) and the unrolled light check (perf [12]).
class Old:
	static func is_blocked(data: WorldData, cell: Vector2i) -> bool:
		if WorldData.placeable_blocks(data.get_value(WorldData.Layer.PLACEABLE, cell)):
			return true
		if not data.blockers.is_empty() and data.blockers.has(cell):
			return true
		return Walls.blocks(data, cell)

	static func blocked_cells(data: WorldData, box: Rect2) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		var t: float = float(Config.TILE)
		var x0: int = floori(box.position.x / t)
		var x1: int = ceili(box.end.x / t) - 1
		var y0: int = floori(box.position.y / t)
		var y1: int = ceili(box.end.y / t) - 1
		for cy: int in range(y0, y1 + 1):
			for cx: int in range(x0, x1 + 1):
				if is_blocked(data, Vector2i(cx, cy)):
					out.append(Vector2i(cx, cy))
		return out

	static func side_bands(data: WorldData) -> Array[Rect2]:
		var out: Array[Rect2] = []
		if not data.altar_rect.has_area():
			return out
		var fp: Rect2 = Rect2(Vector2(data.altar_rect.position * Config.TILE), Vector2(data.altar_rect.size * Config.TILE))
		var h: float = fp.size.y - Config.FEET_HEIGHT
		var west: float = float(Config.ALTAR_SIDE_CLEARANCE.x)
		var east: float = float(Config.ALTAR_SIDE_CLEARANCE.y)
		if west > 0.0:
			out.append(Rect2(fp.position.x - west, fp.position.y, west, h))
		if east > 0.0:
			out.append(Rect2(fp.end.x, fp.position.y, east, h))
		return out

	static func obstacles(data: WorldData, box: Rect2) -> Array[Rect2]:
		var out: Array[Rect2] = []
		var t: float = float(Config.TILE)
		for cell: Vector2i in blocked_cells(data, box):
			out.append(Rect2(Vector2(cell) * t, Vector2(t, t)))
		for band: Rect2 in side_bands(data):
			if band.intersects(box):
				out.append(band)
		return out

	static func can_stand(data: WorldData, pos: Vector2) -> bool:
		var box: Rect2 = Movement.feet_box(pos)
		return Movement.move_bounds(data).encloses(box) and obstacles(data, box).is_empty()

	static func step(data: WorldData, pos: Vector2, input: Vector2i, delta: float, speed: float = Config.WALK_SPEED) -> Vector2:
		var d: Vector2 = Movement.velocity(input, speed) * delta
		var p: Vector2 = pos
		if d.x != 0.0:
			p.x = _move_axis(data, p, d.x, 0)
		if d.y != 0.0:
			p.y = _move_axis(data, p, d.y, 1)
		return p

	static func _move_axis(data: WorldData, pos: Vector2, amount: float, axis: int) -> float:
		var before: Array[Rect2] = obstacles(data, Movement.feet_box(pos))
		var target: Vector2 = pos
		target[axis] += amount
		var bounds: Rect2 = Movement.move_bounds(data)
		var lo: float = bounds.position[axis] + (Config.FEET_HALF_WIDTH if axis == 0 else Config.FEET_HEIGHT)
		var hi: float = bounds.end[axis] - (Config.FEET_HALF_WIDTH if axis == 0 else 0.0)
		target[axis] = clampf(target[axis], minf(lo, pos[axis]), maxf(hi, pos[axis]))
		for r: Rect2 in obstacles(data, Movement.feet_box(target)):
			if before.has(r):
				continue
			if amount > 0.0:
				var reach: float = Config.FEET_HALF_WIDTH if axis == 0 else 0.0
				target[axis] = minf(target[axis], r.position[axis] - reach)
			else:
				var reach: float = Config.FEET_HALF_WIDTH if axis == 0 else Config.FEET_HEIGHT
				target[axis] = maxf(target[axis], r.end[axis] + reach)
		return target[axis]

	static func blocks_line(data: WorldData, c: Vector2i) -> bool:
		if not data.in_bounds(c):
			return true
		return data.get_value(WorldData.Layer.PLACEABLE, c) not in [WorldData.PLACEABLE_VILLAGE_WATER, WorldData.PLACEABLE_LAVA] and is_blocked(data, c)

	static func line_clear(data: WorldData, a: Vector2, b: Vector2, ignore: Rect2i = Rect2i()) -> bool:
		for c: Vector2i in cells_on_line(a, b):
			if ignore.has_area() and ignore.has_point(c):
				continue
			if blocks_line(data, c):
				return false
		return true

	static func ground_clear(data: WorldData, a: Vector2, b: Vector2) -> bool:
		return line_clear(data, Combat.body_point(a), Combat.body_point(b))

	static func cells_on_line(a: Vector2, b: Vector2) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		var t: float = float(Config.TILE)
		var c: Vector2i = Aim.cell_of(a)
		var end: Vector2i = Aim.cell_of(b)
		out.append(c)
		var d: Vector2 = b - a
		var step: Vector2i = Vector2i(signi(roundi(signf(d.x))), signi(roundi(signf(d.y))))
		var t_max: Vector2 = Vector2(INF, INF)
		var t_delta: Vector2 = Vector2(INF, INF)
		if d.x != 0.0:
			var next_x: float = (c.x + (1 if step.x > 0 else 0)) * t
			t_max.x = (next_x - a.x) / d.x
			t_delta.x = t / absf(d.x)
		if d.y != 0.0:
			var next_y: float = (c.y + (1 if step.y > 0 else 0)) * t
			t_max.y = (next_y - a.y) / d.y
			t_delta.y = t / absf(d.y)
		var guard: int = absi(end.x - c.x) + absi(end.y - c.y) + 2
		while c != end and guard > 0 and minf(t_max.x, t_max.y) < 1.0:
			guard -= 1
			if t_max.x < t_max.y:
				c.x += step.x
				t_max.x += t_delta.x
			else:
				c.y += step.y
				t_max.y += t_delta.y
			out.append(c)
		if c != end:
			out.append(end)
		return out

	static func box_outside_light(data: WorldData, safe: SafeZone, feet: Vector2) -> bool:
		var box: Rect2 = Movement.feet_box(feet)
		for p: Vector2 in [feet, box.position, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y), box.end]:
			if Combat.in_safe_light(data, safe, p):
				return false
		return true


func run() -> Array[String]:
	var t0: int = Time.get_ticks_msec()
	_check_side_by_side()
	_check_catch_all()
	note("side by side: %d ms" % (Time.get_ticks_msec() - t0))
	t0 = Time.get_ticks_msec()
	_check_recorded()
	note("recorded runs: %d ms" % (Time.get_ticks_msec() - t0))
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


# --- side by side --------------------------------------------------------------------------------------------------------------

func _check_side_by_side() -> void:
	for s: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash([s, 0xB10C])
		var plain: WorldData = SurfaceGen.generate(s)
		var village: WorldData = NewWorlds.new_world(s, Village.Kind.FRONT)
		var d1: WorldData = DungeonGen.generate(s)
		var d2: WorldData = DungeonGen.generate2(s)
		for pair: Array in [["surface", plain], ["village", village], ["dungeon1", d1], ["dungeon2", d2]]:
			var label: String = "seed %d %s" % [s, pair[0]]
			var d: WorldData = pair[1]
			var fresh_hash: String = d.content_hash()
			var fresh_raw: PackedByteArray = WorldSnapshot.raw_bytes(d)
			_compare(d, rng, label + " fresh")
			check_eq(d.content_hash(), fresh_hash, label + ": the cache is not in the content hash")
			check(WorldSnapshot.raw_bytes(d) == fresh_raw, label + ": nor in the snapshot")
			if d.map_id != Config.MAP_SURFACE:
				_boss_pillars(d, rng, label)
			for round: int in 2:
				_edit_round(d, rng, label, round)
				_compare(d, rng, "%s after edits %d" % [label, round])
			_blockers_round(d, rng, label)
			var copy: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d))
			check(copy != null, label + ": the snapshot decodes")
			if copy != null:
				_compare(copy, rng, label + " decoded")
				_edit_round(copy, rng, label + " decoded", 2)
				_compare(copy, rng, label + " decoded, edited")
			_direct_write(d, rng, label)
	for key: String in _first_bad:
		note("first mismatch %s: %s" % [key, _first_bad[key]])


## Every query, new against old.
func _compare(d: WorldData, rng: RandomNumberGenerator, label: String) -> void:
	_cells(d, label)
	_moves(d, rng, label)
	_lines(d, rng, label)
	_stands(d, rng, label)
	_lights(d, rng, label)


func _bad(key: String, what: String) -> void:
	if not _first_bad.has(key):
		_first_bad[key] = what


func _cells(d: WorldData, label: String) -> void:
	var bad_walk: int = 0
	var bad_line: int = 0
	for y: int in range(-2, d.size.y + 2):
		for x: int in range(-2, d.size.x + 2):
			var c: Vector2i = Vector2i(x, y)
			if Movement.is_blocked(d, c) != Old.is_blocked(d, c):
				bad_walk += 1
				_bad("is_blocked", "%s %s" % [label, c])
			if Combat.blocks_line(d, c) != Old.blocks_line(d, c):
				bad_line += 1
				_bad("blocks_line", "%s %s" % [label, c])
	check_eq(bad_walk, 0, label + ": is_blocked on every cell")
	check_eq(bad_line, 0, label + ": blocks_line on every cell")


## A feet position on cell `c` (sub-pixel offsets, some flush on the tile's edges).
static func _feet_in(rng: RandomNumberGenerator, c: Vector2i) -> Vector2:
	var t: float = float(Config.TILE)
	var p: Vector2 = Vector2(c) * t
	match rng.randi() % 4:
		0:
			return p + Vector2(rng.randf_range(0.0, t), rng.randf_range(0.0, t))
		1:
			return p + Vector2(Config.FEET_HALF_WIDTH, Config.FEET_HEIGHT)  # flush on the tile's west and north edges
		2:
			return p + Vector2(t - Config.FEET_HALF_WIDTH, t)  # flush on its east and south edges
	return p + Vector2(float(rng.randi_range(0, 16)), float(rng.randi_range(0, 16))) * 0.5


func _random_cell(d: WorldData, rng: RandomNumberGenerator, margin: int = 0) -> Vector2i:
	if d.altar_rect.has_area() and rng.randf() < 0.25:
		var r: Rect2i = d.altar_rect.grow(3)
		return Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))
	return Vector2i(rng.randi_range(-margin, d.size.x - 1 + margin), rng.randi_range(-margin, d.size.y - 1 + margin))


func _moves(d: WorldData, rng: RandomNumberGenerator, label: String) -> void:
	var speeds: PackedFloat32Array = [Config.WALK_SPEED, Config.DASH_SPEED, 40.0, 95.5, 160.0, 31.25]
	var bad: int = 0
	var n: int = 0
	# Walkers: slide along walls, faces, pillars and the altar's bands (flush positions come from the steps themselves).
	for w: int in 40:
		var pos: Vector2 = _feet_in(rng, _random_cell(d, rng))
		var dir: Vector2i = Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		var speed: float = speeds[rng.randi() % speeds.size()]
		for i: int in 90:
			if i % 12 == 0:
				dir = Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			var now: Vector2 = Movement.step(d, pos, dir, Config.NET_TICK, speed)
			var was: Vector2 = Old.step(d, pos, dir, Config.NET_TICK, speed)
			n += 1
			if now != was:
				bad += 1
				_bad("step", "%s from %s dir %s speed %s: %s, was %s" % [label, pos, dir, speed, now, was])
			pos = was
	# Anywhere (inside walls too: what the box already overlaps is not in the way), every way.
	for k: int in 120:
		var pos: Vector2 = _feet_in(rng, _random_cell(d, rng, 1))
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var speed: float = speeds[rng.randi() % speeds.size()]
				var now: Vector2 = Movement.step(d, pos, Vector2i(dx, dy), Config.NET_TICK, speed)
				var was: Vector2 = Old.step(d, pos, Vector2i(dx, dy), Config.NET_TICK, speed)
				n += 1
				if now != was:
					bad += 1
					_bad("step", "%s from %s dir %d,%d: %s, was %s" % [label, pos, dx, dy, now, was])
	check_eq(bad, 0, "%s: Movement.step (%d steps)" % [label, n])


func _lines(d: WorldData, rng: RandomNumberGenerator, label: String) -> void:
	var t: float = float(Config.TILE)
	var bad: int = 0
	var bad_ground: int = 0
	for k: int in 900:
		var a: Vector2 = _feet_in(rng, _random_cell(d, rng, 1))
		var b: Vector2
		match k % 5:
			0:
				b = a + Vector2(rng.randf_range(-240.0, 240.0), rng.randf_range(-240.0, 240.0))
			1:
				b = a + Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(-60.0, 60.0))
			2:
				a = Vector2(rng.randi_range(-1, d.size.x + 1), rng.randi_range(-1, d.size.y + 1)) * t  # tile corners: ties
				b = a + Vector2(rng.randi_range(-8, 8), rng.randi_range(-8, 8)) * t
			3:
				a = a.snapped(Vector2(t / 2.0, t / 2.0))  # straight along an axis, on tile edges and middles
				b = a + (Vector2(rng.randi_range(-12, 12), 0.0) if rng.randf() < 0.5 else Vector2(0.0, rng.randi_range(-12, 12))) * t / 2.0
			_:
				b = a + Vector2.from_angle(float(rng.randi_range(0, 7)) * TAU / 8.0) * rng.randf_range(0.0, 200.0)  # the eight ways
		var ignore: Rect2i = Rect2i()
		if rng.randf() < 0.3:
			ignore = Rect2i(Aim.cell_of(b) - Vector2i(rng.randi_range(0, 2), rng.randi_range(0, 2)), Vector2i(rng.randi_range(1, 3), rng.randi_range(1, 3)))
		if Combat.line_clear(d, a, b, ignore) != Old.line_clear(d, a, b, ignore):
			bad += 1
			_bad("line_clear", "%s %s -> %s ignore %s" % [label, a, b, ignore])
		if Combat.ground_clear(d, a, b) != Old.ground_clear(d, a, b):
			bad_ground += 1
			_bad("ground_clear", "%s %s -> %s" % [label, a, b])
	check_eq(bad, 0, label + ": line_clear")
	check_eq(bad_ground, 0, label + ": ground_clear")


func _stands(d: WorldData, rng: RandomNumberGenerator, label: String) -> void:
	var bad: int = 0
	for k: int in 600:
		var p: Vector2 = _feet_in(rng, _random_cell(d, rng, 1))
		if Movement.can_stand(d, p) != Old.can_stand(d, p):
			bad += 1
			_bad("can_stand", "%s %s" % [label, p])
	check_eq(bad, 0, label + ": can_stand")


func _lights(d: WorldData, rng: RandomNumberGenerator, label: String) -> void:
	var safe: SafeZone = SafeZone.for_world(d)
	var bad: int = 0
	for k: int in 400:
		var p: Vector2 = _feet_in(rng, _random_cell(d, rng, 1))
		if safe != null and rng.randf() < 0.5:
			p = safe.center + Vector2.from_angle(rng.randf() * TAU) * (safe.radius + rng.randf_range(-12.0, 12.0))  # on the light's edge
		if Combat.box_outside_light(d, safe, p) != Old.box_outside_light(d, safe, p):
			bad += 1
			_bad("box_outside_light", "%s %s" % [label, p])
	check_eq(bad, 0, label + ": box_outside_light")


## The boss rooms' pillars (BossFight puts them in data.blockers) on a dungeon.
func _boss_pillars(d: WorldData, rng: RandomNumberGenerator, label: String) -> void:
	var a: Arena = Arena.new()
	a.setup(d, d.world_seed)
	a.spawning = false
	a.boss = BossFight.new()
	if d.map_id == Config.MAP_DUNGEON:
		a.boss.setup(a, d.world_seed)
	else:
		a.boss.setup_saint(a, d.world_seed)
	check(not d.blockers.is_empty() or d.map_id != Config.MAP_DUNGEON, label + ": the boss room's pillars block")
	_compare(d, rng, label + " with the boss room")


## One round of cell edits through every path a cell changes by. `round` picks the hot spots.
func _edit_round(d: WorldData, rng: RandomNumberGenerator, label: String, round: int) -> void:
	var spots: Array[Vector2i] = []
	for k: int in 6:
		spots.append(_random_cell(d, rng))
	spots.append(Vector2i(rng.randi_range(0, d.size.x - 1), 0))  # the top row: a face below, none above
	spots.append(Vector2i(rng.randi_range(0, d.size.x - 1), d.size.y - 1))  # the bottom row: no tile below
	var pieces: Array[StringName] = []
	pieces.assign(Building.PIECES.keys())
	for k: int in 260:
		var spot: Vector2i = spots[rng.randi() % spots.size()]
		var c: Vector2i = (spot + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))).clamp(Vector2i.ZERO, d.size - Vector2i.ONE)
		var e: EditLog.WorldEdit = null
		match rng.randi() % 9:
			0, 1:
				e = EditLog.WorldEdit.new(WorldData.Layer.WALL, c, WALL_VALUES[rng.randi() % WALL_VALUES.size()])
			2:
				e = EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, rng.randi_range(0, WorldData.PLACEABLE_NAMES.size() - 1))
			3:
				e = Building.edit_for(pieces[rng.randi() % pieces.size()], c)
			4:
				e = EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE)  # lifted
			5:
				# Mining: a hit cracks a rock, the last one breaks it (its ore goes with it).
				var hits: int = Walls.hits_at(d, c)
				if Walls.kind_at(d, c) == Walls.KIND_ROCK and hits < 3:
					e = EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, hits + 1))
				else:
					d.set_value(WorldData.Layer.ORE, c, Walls.ORE_NONE)
					e = EditLog.WorldEdit.new(WorldData.Layer.WALL, c, 0)
			6:
				# A door opens or closes.
				var kind: int = Walls.kind_at(d, c)
				e = EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_DOOR_OPEN if kind == Walls.KIND_DOOR else Walls.KIND_DOOR, 0))
			7:
				d.set_value(WorldData.Layer.WALL if rng.randf() < 0.5 else WorldData.Layer.PLACEABLE, c, rng.randi_range(0, 23))  # raw
			_:
				var p: int = [WorldData.PLACEABLE_ALCHEMY, WorldData.PLACEABLE_CHEST, WorldData.PLACEABLE_WORKBENCH, WorldData.PLACEABLE_NONE][rng.randi() % 4]
				d.put_placeable(Rect2i(c, Vector2i(rng.randi_range(1, 2), rng.randi_range(1, 2))).intersection(Rect2i(Vector2i.ZERO, d.size)), p)
		if e != null:
			EditLog.apply_to_data(d, e)
	# Other layers change nothing the byte reads (and must not disturb it).
	for k: int in 40:
		var c: Vector2i = spots[rng.randi() % spots.size()]
		d.set_value(WorldData.Layer.CORRUPTION, c, rng.randi_range(0, 3))
		d.set_value(WorldData.Layer.FLOOR_PIECE, c, rng.randi_range(0, 1))
		d.set_value(WorldData.Layer.ORE, c, rng.randi_range(0, 3))
	d.refresh_altar_rect()
	check(true, "%s: edit round %d" % [label, round])


## Pillars come and go (the boss room's, as BossFight sets them, also where no room is).
func _blockers_round(d: WorldData, rng: RandomNumberGenerator, label: String) -> void:
	var added: Array[Vector2i] = []
	for k: int in 30:
		var c: Vector2i = _random_cell(d, rng, 1)
		d.blockers[c] = true
		added.append(c)
	_compare(d, rng, label + " with pillars")
	for c: Vector2i in added:
		d.blockers.erase(c)
	_compare(d, rng, label + " pillars gone")


## A direct write to a layer (not set_value), announced with layers_changed().
func _direct_write(d: WorldData, rng: RandomNumberGenerator, label: String) -> void:
	_cells(d, label + " before the direct write")
	var walls: PackedByteArray = d.layers[WorldData.Layer.WALL].duplicate()
	for k: int in 200:
		walls[rng.randi() % walls.size()] = WALL_VALUES[rng.randi() % WALL_VALUES.size()]
	d.layers[WorldData.Layer.WALL] = walls
	d.layers_changed()
	_compare(d, rng, label + " after a direct write")
	check(d.blocked_grid_fresh(), label + ": the kept bytes match a fresh build after a direct write")


## The catch-all itself (review of #177): a write through a local copy of a layer reaches the layer (Godot 4.7.2 shares it), so left
## unannounced it leaves the kept bytes stale, and blocked_grid_fresh() says so; so does a write into blocked_grid().
func _check_catch_all() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var c: Vector2i = Vector2i(-1, -1)
	for y: int in range(2, d.size.y - 2):
		for x: int in range(2, d.size.x - 2):
			var at: Vector2i = Vector2i(x, y)
			if c.x < 0 and not Movement.is_blocked(d, at) and not Movement.is_blocked(d, at + Vector2i(0, 1)):
				c = at
	if not check(c.x >= 0, "the catch-all: an open cell"):
		return
	check(d.blocked_grid_fresh(), "the catch-all: fresh before any write")
	var rock: int = Walls.pack(Walls.KIND_ROCK, 0)
	var g: PackedByteArray = d.layers[WorldData.Layer.WALL]
	g[d.index_of(c)] = rock
	check_eq(d.get_value(WorldData.Layer.WALL, c), rock, "the catch-all: a local copy of a layer shares it, writing through it is a direct write")
	check(not Movement.is_blocked(d, c), "the catch-all: unannounced, the kept byte is stale")
	check(not d.blocked_grid_fresh(), "the catch-all: blocked_grid_fresh() finds the stale byte")
	check(Movement.is_blocked(d, c) and Movement.is_blocked(d, c + Vector2i(0, 1)), "the catch-all: and works the bytes out again")
	var kept: PackedByteArray = d.blocked_grid()
	kept[d.index_of(c)] = 0
	check(not d.blocked_grid_fresh(), "the catch-all: a write into blocked_grid() is found too")


# --- recorded runs ---------------------------------------------------------------------------------------------------------------

func _check_recorded() -> void:
	var herd: String = _herd_digest(Config.DEFAULT_SEED)
	check_eq(_herd_digest(Config.DEFAULT_SEED), herd, "the herd run repeats")
	_golden("herd", herd, GOLDEN_HERD)
	_golden("surface fight", _fight_digest(Config.MAP_SURFACE, 3), GOLDEN_SURFACE_FIGHT)
	_golden("dungeon 1 fight", _fight_digest(Config.MAP_DUNGEON, Config.DEFAULT_SEED), GOLDEN_DUNGEON1_FIGHT)
	_golden("dungeon 2 fight", _fight_digest(Config.MAP_DUNGEON2, 5), GOLDEN_DUNGEON2_FIGHT)


func _golden(what: String, got: String, want: String) -> void:
	note("%s digest %s" % [what, got])
	check_eq(got, want, what + ": the run hashes as the old code's")


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	_nodes.append(p)
	return p


## A feet position near `near` that a player may stand on (outside the light when `dark`).
static func _spot(d: WorldData, near: Vector2, dark: bool) -> Vector2:
	var safe: SafeZone = SafeZone.for_world(d)
	var c0: Vector2i = Aim.cell_of(near)
	for r: int in 40:
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var feet: Vector2 = (Vector2(c0 + Vector2i(dx, dy)) + Vector2(0.5, 0.75)) * Config.TILE
				if Old.can_stand(d, feet) and (not dark or Old.box_outside_light(d, safe, feet)):
					return feet
	return near


static func _put_vec(ctx: HashingContext, v: Vector2) -> void:
	ctx.update(PackedFloat32Array([v.x, v.y]).to_byte_array())


static func _put_ints(ctx: HashingContext, ints: Array[int]) -> void:
	ctx.update(PackedInt64Array(ints).to_byte_array())


## The herd on the start village's surface: players walk through it (it bolts), walls go up in its way, one is poisoned, one stunned.
func _herd_digest(s: int) -> String:
	var d: WorldData = NewWorlds.new_world(s, Village.Kind.FRONT)
	var herd: Creatures = Creatures.new()
	herd.setup(d, s)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([s, 0x4E2D])
	var players: Array[Player] = []
	var classes: PackedStringArray = ["archer", "miner"]
	for i: int in 2:
		var at: Vector2 = herd.list[i % herd.list.size()].pos if not herd.list.is_empty() else d.altar_center_px()
		players.append(player(d, classes[i], _spot(d, at + Vector2(80.0, 0.0), false)))
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var dirs: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]
	var cleared: int = 0
	for tick: int in 1800:
		for i: int in players.size():
			var p: Player = players[i]
			if tick % 40 == i * 7:
				dirs[i] = Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			if tick % 300 == 150 and not herd.list.is_empty():
				var goal: Vector2 = herd.list[rng.randi() % herd.list.size()].pos
				p.sim_position = _spot(d, goal + Vector2(rng.randf_range(-90.0, 90.0), rng.randf_range(-90.0, 90.0)), false)
			p.begin_tick()
			p.step_frame(NetProtocol.InputFrame.new(tick, dirs[i]), TICK)
		if tick % 250 == 100 and not herd.list.is_empty():
			var c: CreatureSim = herd.list[rng.randi() % herd.list.size()]
			var cell: Vector2i = Aim.cell_of(c.pos) + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
			for x: int in 3:
				EditLog.apply_to_data(d, Building.edit_for(Building.STONE_WALL, cell + Vector2i(x, 0)))
		if tick == 600 and not herd.list.is_empty():
			herd.poison(herd.list[0], 1, 240, 0)
		if tick == 900 and herd.list.size() > 1:
			herd.stun(herd.list[1], 60)
		if tick == 1200 and not herd.list.is_empty():
			# Corrupted ground under one: it walks the shortest way clear (_walk_clear, _way_clear).
			var under: Vector2i = Aim.feet_cell(herd.list[herd.list.size() - 1].pos)
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, under + Vector2i(dx, dy), 1))
		if tick == 1400:
			# The altar goes up a tier: a wider light, some stand in it now.
			d.progress = WorldProgress.new()
			d.progress.altar_tier = 2
		for e: EditLog.WorldEdit in herd.step(players):
			EditLog.apply_to_data(d, e)
		if tick % 300 == 299:
			check(d.blocked_grid_fresh(), "herd run tick %d: the kept bytes match a fresh build" % tick)
		for c: CreatureSim in herd.list:
			if c.alive() and not herd.can_walk(c.pos):
				cleared += 1
			_put_ints(ctx, [c.id, c.state, c.hp, c.facing, int(c.walking), c.state_ticks])
			_put_vec(ctx, c.pos)
			_put_vec(ctx, c.home)
	_put_ints(ctx, [herd.list.size(), herd.kills.size(), herd.clock])
	var keys: Array = herd.stats.keys()
	keys.sort()
	note("herd run: %s, %d creature ticks on ground it may not stand on" % [str(keys.map(func(k: Variant) -> String: return "%s=%s" % [k, herd.stats[k]])), cleared])
	return "%s/%d" % [ctx.finish().hex_encode(), herd.list.size()]


## A fight: players walk about (dashing to and fro across the heretics), every heretic kind of the map chases, aims, throws and casts;
## walls go up, are mined and doors open and close while it goes on. The surface has the herd in its arena (shots may hit it), the
## dungeons their boss room (its pillars block).
func _fight_digest(map: int, s: int) -> String:
	var d: WorldData
	match map:
		Config.MAP_SURFACE:
			d = NewWorlds.new_world(s, Village.Kind.FRONT)
		Config.MAP_DUNGEON:
			d = DungeonGen.generate(s)
		_:
			d = DungeonGen.generate2(s)
	var a: Arena = Arena.new()
	a.setup(d, s)
	a.spawning = false
	if map == Config.MAP_SURFACE:
		a.herd = Creatures.new()
		a.herd.setup(d, s)
	else:
		a.boss = BossFight.new()
		if map == Config.MAP_DUNGEON:
			a.boss.setup(a, s)
		else:
			a.boss.setup_saint(a, s)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([s, map, 0xF16])
	var dark: bool = map == Config.MAP_SURFACE
	var start: Vector2 = d.altar_center_px() + Vector2(Config.safe_radius_px() + 40.0, 0.0) if dark else DungeonGen.arrival_point(d)
	var players: Array[Player] = []
	for cls: String in ["paladin", "archer", "miner"]:
		players.append(player(d, cls, _spot(d, start + Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-40.0, 40.0)), dark)))
	var kinds: Array[StringName] = [HereticSim.KNIFE, HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.FLAGELLANT, HereticSim.PRIEST,
		HereticSim.KNIFE]
	if map != Config.MAP_DUNGEON:
		kinds.append_array([HereticSim.HOUND, HereticSim.BLOATED, HereticSim.ROOT])
	for i: int in kinds.size():
		var at: Vector2 = _spot(d, start + Vector2.from_angle(TAU * i / kinds.size()) * 110.0, dark)
		a.spawn_heretic(at, kinds[i], i % 4 == 0)
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var dirs: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO]
	for tick: int in 1500:
		for i: int in players.size():
			var p: Player = players[i]
			if tick % 30 == i * 9:
				dirs[i] = Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
				if not a.heretics.is_empty() and rng.randf() < 0.5:
					var to: Vector2 = a.heretics[rng.randi() % a.heretics.size()].pos - p.sim_position
					dirs[i] = Vector2i(signi(roundi(to.x)), signi(roundi(to.y)))
			p.begin_tick()
			p.step_frame(NetProtocol.InputFrame.new(tick, dirs[i]), TICK)
		if tick % 200 == 50:
			# A wall line and a door go up beside a player, a wall near another is mined through, a door opens or closes.
			var c: Vector2i = Aim.feet_cell(players[tick / 200 % 3].sim_position) + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
			for x: int in 3:
				EditLog.apply_to_data(d, Building.edit_for(Building.STONE_WALL if x != 1 else Building.DOOR, c + Vector2i(x, 0)))
			var m: Vector2i = Aim.feet_cell(players[(tick / 200 + 1) % 3].sim_position) + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
			for y: int in range(-1, 2):
				if Walls.is_wall(d, m + Vector2i(0, y)):
					EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.WALL, m + Vector2i(0, y), 0))
		if tick % 200 == 150:
			for cell: Vector2i in Walls.wall_cells(d):
				if Walls.is_door(d, cell):
					var open: bool = Walls.is_open_door(d, cell)
					EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.WALL, cell, Walls.pack(Walls.KIND_DOOR if open else Walls.KIND_DOOR_OPEN, 0)))
		for e: EditLog.WorldEdit in a.step(players):
			EditLog.apply_to_data(d, e)
		if a.herd != null:
			for e: EditLog.WorldEdit in a.herd.step(players):
				EditLog.apply_to_data(d, e)
		if tick % 250 == 249:
			check(d.blocked_grid_fresh(), "map %d run tick %d: the kept bytes match a fresh build" % [map, tick])
		for p: Player in players:
			_put_ints(ctx, [p.vitals.hp, p.vitals.life])
			_put_vec(ctx, p.sim_position)
			if p.vitals.life != Vitals.Life.ALIVE:
				p.respawn_vitals()
				p.vitals.hp = Config.PLAYER_HP_MAX
		for h: HereticSim in a.heretics:
			_put_ints(ctx, [h.id, h.state, h.hp, h.state_ticks, int(h.has_target), h.cooldown, h.shield])
			_put_vec(ctx, h.pos)
		_put_ints(ctx, [a.shots.size(), a.heretics.size()])
		if a.herd != null:
			for c: CreatureSim in a.herd.list:
				_put_ints(ctx, [c.id, c.state, c.hp])
				_put_vec(ctx, c.pos)
	var keys: Array = a.stats.keys()
	keys.sort()
	var stats: String = str(keys.map(func(k: Variant) -> String: return "%s=%s" % [k, a.stats[k]]))
	ctx.update(stats.to_utf8_buffer())
	note("map %d run: %s" % [map, stats])
	return "%s/%d/%d" % [ctx.finish().hex_encode(), a.heretics.size(), a.stat("spawned")]
