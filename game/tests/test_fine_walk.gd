extends "res://tests/base_test.gd"
## R93: walking along what does not fill its cells (WorldData.BLOCK_FINE, Movement._slide): a wall at any angle, walked at from all sides in the 8
## directions: never inside it, on along it where the way leads along it, still (not trembling) where it does not; a client that predicts
## goes where the host does; a line or a shot meets what stands in the cell; and what asks for the cell (building, reach) still finds it blocked.

const TICK: float = 1.0 / 60.0
const SIZE: Vector2i = Vector2i(40, 30)
const MID: Vector2 = Vector2(320.0, 240.0)
## Off square by no more than this (degrees) he stands before the wall.
const SQUARE: float = 16.0
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1),
	Vector2i(1, -1)]


func run() -> Array[String]:
	_check_along()
	_check_cells_and_dash()
	_check_lines()
	_check_charge_at_fence()
	_check_shots_at_fence()
	for kind: int in [Village.Kind.OAK, Village.Kind.NEAR]:
		_check_village(kind)
		_check_foes(kind)
		_check_notches(kind)
		_check_out_of_light(kind)
		_check_seals(kind)
	_check_village(Village.Kind.RIVER, 15, 5)  # R112: a few carts, tubs and the dock's end
	return failures


## A map with one block `box` px large round MID, turned by `deg`: village cells with their fine sub-cells.
static func turned(box: Vector2, deg: float, mid: Vector2 = MID) -> WorldData:
	var d: WorldData = WorldData.new(SIZE)
	d.layers[WorldData.Layer.FLOOR].fill(Terrain.GRASS)
	var masks: Dictionary[int, int] = {}
	var f: int = Movement.FINE_PX
	for y: int in SIZE.y * WorldData.FINE:
		for x: int in SIZE.x * WorldData.FINE:
			var at: Vector2 = (Vector2(x + 0.5, y + 0.5) * f - mid).rotated(-deg_to_rad(deg))
			if absf(at.x) < box.x / 2.0 and absf(at.y) < box.y / 2.0:
				var i: int = (y / WorldData.FINE) * SIZE.x + x / WorldData.FINE
				masks[i] = masks.get(i, 0) | (1 << ((y % WorldData.FINE) * WorldData.FINE + x % WorldData.FINE))
	for i: int in masks:
		d.set_value(WorldData.Layer.PLACEABLE, Vector2i(i % SIZE.x, i / SIZE.x), WorldData.PLACEABLE_VILLAGE)
	d.blocked_grid()
	d.fine = masks
	for i: int in masks:
		if masks[i] != 0xffff:
			d._blocked[i] |= WorldData.BLOCK_FINE
	return d


func _check_along() -> void:
	var slow: PackedStringArray = []
	for deg: float in [0.0, 14.0, 20.0, 30.0, -34.0, 45.0, 58.0, 70.0]:
		var d: WorldData = turned(Vector2(150.0, 60.0), deg)
		for dir: Vector2i in DIRS:
			var n: Vector2 = Vector2(dir).normalized()
			for off: float in [-55.0, -30.0, -7.0, 0.0, 11.0, 36.0, 62.0]:
				var p: Vector2 = MID - n * 130.0 + n.orthogonal() * off
				var bad: String = "%d deg, way %s, from %.0f" % [deg, dir, off]
				var trail: PackedVector2Array = [p]
				for k: int in 420:
					p = Movement.step(d, p, dir, TICK)
					trail.append(p)
					if not Movement.can_stand(d, p):
						fail(bad + ": inside at %s" % p)
						return
				# The way goes on past the block (it slid off the wall), or it stands before it.
				var last: Vector2 = trail[420] - trail[360]
				if last.length() < 20.0:
					var path: float = 0.0
					for k: int in range(361, 421):
						path += trail[k].distance_to(trail[k - 1])
					if path > last.length() + 0.5:
						fail(bad + ": it trembles (%.1f px walked, %.1f px got)" % [path, last.length()])
						return
					# standing still is right only square before a wall
					var wall: float = INF
					for side: float in [0.0, 90.0, 180.0, 270.0]:
						wall = minf(wall, absf(angle_difference(n.angle(), deg_to_rad(deg + side))))
					if rad_to_deg(wall) > SQUARE and Rect2(MID, Vector2.ZERO).grow(140.0).has_point(p):
						slow.append(bad + " (%.0f off square) at %s" % [rad_to_deg(wall), p])
	check(slow.is_empty(), "%d stand though the wall leads on:\n%s" % [slow.size(), "\n".join(slow.slice(0, 30))])


func _check_cells_and_dash() -> void:
	var d: WorldData = turned(Vector2(120.0, 40.0), 24.0)
	var walked: int = 0
	for i: int in d.fine:
		var c: Vector2i = Vector2i(i % SIZE.x, i / SIZE.x)
		check(Movement.is_blocked(d, c) and Combat.blocks_line(d, c), "cell %s blocks a line and building as before" % c)
		if d.fine[i] != 0xffff:
			walked += 1
	check(walked > 10, "%d cells of it are not whole" % walked)
	# a dash (Config.DASH_SPEED) never jumps a sub-cell
	for dir: Vector2i in DIRS:
		for off: float in range(-60, 61, 5):
			var n: Vector2 = Vector2(dir).normalized()
			var p: Vector2 = MID - n * 110.0 + n.orthogonal() * off
			for k: int in 60:
				p = Movement.step(d, p, dir, TICK, Config.DASH_SPEED)
				if not Movement.can_stand(d, p):
					fail("dash %s from %.0f: inside at %s" % [dir, off, p])
					return


## A line and a shot meet what stands in a half-filled cell, not the cell: the same as the px of the line say.
func _check_lines() -> void:
	var d: WorldData = turned(Vector2(120.0, 40.0), 24.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var wrong: PackedStringArray = []
	var part: int = 0
	for k: int in 1500:
		var a: Vector2 = MID + Vector2(rng.randf_range(-90.0, 90.0), rng.randf_range(-60.0, 60.0))
		var b: Vector2 = a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 60.0)
		var hits: int = 0  # px of it in a solid sub-cell
		var cells: bool = false
		for q: int in 241:
			var at: Vector2i = Vector2i((a.lerp(b, q / 240.0) / Movement.FINE_PX).floor())
			var i: int = (at.y / WorldData.FINE) * SIZE.x + at.x / WorldData.FINE
			cells = cells or d.fine.has(i)
			if d.fine.has(i) and (d.fine[i] & (1 << ((at.y % WorldData.FINE) * WorldData.FINE + at.x % WorldData.FINE))) != 0:
				hits += 1
		if cells and hits == 0:
			part += 1
		if hits != 0 and Combat.line_clear(d, a, b) or hits == 0 and not Combat.line_clear(d, a, b) and Combat.line_clear(d, a + Vector2(0.3, 0.3), b + Vector2(0.3, 0.3)):
			wrong.append("%s -> %s (%d)" % [a, b, hits])
	check(part > 40 and wrong.is_empty(), "lines past the turned wall's corners: %d through half-filled cells, wrong %s" % [part, wrong])


## The oak village itself with everything up: whoever walks at random never gets into anything and never sticks; a client, who has the world from the
## host's snapshot, walks the very same steps ahead of it.
func _check_village(kind: int, cells: int = 100, stood: int = 10) -> void:
	var host: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, kind)
	for e: EditLog.WorldEdit in Village.raise_edits(host, 2):
		host.set_value(e.layer, e.cell, e.value)
	var client: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(host))
	host.blocked_grid()
	client.blocked_grid()
	check(host.fine.size() > cells and host.fine == client.fine, "the village's %d half-filled cells, the same at the client" % host.fine.size())
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var o: Vector2i = Village.origin_of(host)
	var near: Dictionary[int, bool] = {}
	for run: int in 60:
		var p: Vector2 = Vector2.INF
		while p == Vector2.INF or not Movement.can_stand(host, p):
			p = Arena.spawn_feet(o + Vector2i(rng.randi_range(1, 50), rng.randi_range(1, 34)))
		var q: Vector2 = p
		for leg: int in 25:
			var dir: Vector2i = DIRS[rng.randi() % DIRS.size()]
			for k: int in 30:
				p = Movement.step(host, p, dir, TICK)
				q = Movement.step(client, q, dir, TICK)
				if not Movement.can_stand(host, p) or p != q:
					fail("in the village: at %s (client %s), way %s" % [p, q, dir])
					return
			var i: int = host.index_of(Aim.feet_cell(p))
			if host.fine.has(i):
				near[i] = true
			var out: bool = false
			for way: Vector2i in DIRS:
				out = out or Movement.step(host, p, way, TICK) != p
			if not out:
				fail("in the village: stuck at %s" % p)
				return
	check(near.size() > stood, "they stood in %d of the half-filled cells" % near.size())


## What the review of 12-24 found: a foe in the free part of a half-filled cell shows the line its bolt flies and the way it charges; a throw at clear
## ground there lands there; the pond stops one at its bank, and no shot; held by a slanted wall, a foe does not step to and fro.
func _check_foes(kind: int) -> void:
	var d: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, kind)
	for e: EditLog.WorldEdit in Village.raise_edits(d, 2):
		d.set_value(e.layer, e.cell, e.value)
	d.blocked_grid()
	var a: Arena = Arena.new()
	a.data = d
	a.safe = SafeZone.for_world(d)
	var shots: int = 0
	var ways: int = 0
	var bank: int = 0
	var bad: PackedStringArray = []
	for i: int in d.fine:
		var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		var p: Vector2 = Vector2.INF
		for k: int in 256:
			var at: Vector2 = Vector2(c * Config.TILE + Vector2i(k % Config.TILE, k / Config.TILE))
			if Aim.feet_cell(at) == c and Movement.can_stand(d, at):
				p = at
				break
		if p == Vector2.INF:
			continue
		if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_VILLAGE_WATER:
			bank += 1
			if not Combat.line_clear(d, Vector2(c * Config.TILE) + Vector2(0.5, 8.0), Vector2(c * Config.TILE) + Vector2(15.5, 8.0)):
				bad.append("the pond stops a shot at %s" % c)
			continue
		var from: Vector2 = Combat.body_point(p)
		for n: int in 8:
			var dir: Vector2 = Vector2.from_angle(TAU * n / 8.0 + 0.1)
			if Config.HERETIC_ENTERS_LIGHT or not a.in_light(from) and not a.in_light(from + dir * 48.0):
				if Combat.line_clear(d, from, from + dir * 48.0):
					shots += 1
					if HereticKindsView.reach(a, from, dir, 48.0, false) < 40.0:
						bad.append("no aim line from %s way %d" % [from, n])
			if Movement.can_stand(d, p + dir * HereticKindsView.REACH_STEP_PX) and (Config.HERETIC_ENTERS_LIGHT \
					or Combat.box_outside_light(d, a.safe, p + dir * HereticKindsView.REACH_STEP_PX)):
				ways += 1
				if HereticKindsView.reach(a, p, dir, 24.0, true) <= 0.0:
					bad.append("no charge from %s way %d" % [p, n])
		if Combat.under_face(d, from, p, 200.0) != p:
			bad.append("a throw at %s lands elsewhere" % p)
	# one of some 1300 lines begins on the very corner of a cell and is asked two ways (2727 of these were wrong before)
	check(shots > 100 and ways > 100 and bank > 3 and bad.size() <= 1, "half-filled cells: %d lines, %d charges, %d at the bank, wrong %d: %s" % [
		shots, ways, bank, bad.size(), bad.slice(0, 6)])
	# a chase the review saw tremble within a px for good
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var held: int = 0
	var shake: int = 0
	var o: Vector2 = Vector2(Village.origin_of(d) * Config.TILE)
	while held < 40:
		var h: HereticSim = HereticSim.new()
		h.pos = (o + Vector2(rng.randf_range(0.0, 832.0), rng.randf_range(10.0, 576.0))).round()
		var to: Vector2 = h.pos + Vector2.from_angle(rng.randf() * TAU) * 120.0
		if not Movement.can_stand(d, h.pos) or not Combat.box_outside_light(d, a.safe, h.pos):
			continue
		for k: int in 300:
			a._move_toward(h, to)
		if h.pos.distance_to(to) < 24.0:
			continue
		held += 1
		var at: Vector2 = h.pos
		var path: float = 0.0
		var most: float = 0.0
		for k: int in 60:
			var was: Vector2 = h.pos
			a._move_toward(h, to)
			path += was.distance_to(h.pos)
			most = maxf(most, at.distance_to(h.pos))
		shake += 1 if path > 10.0 and most < 2.0 else 0
	# the few left pace one stair (4 px) up and down, which now and then ends within the 2 px (24 of the 40 trembled before)
	check(shake <= 3, "%d of %d held foes tremble on the spot" % [shake, held])
	# On the way home past such a wall: it gets there, or makes its home where it gets no nearer (4 of 120 hopped 4 px on and back for good).
	var walks: int = 0
	var never: int = 0
	while walks < 200:
		var h: HereticSim = HereticSim.new()
		h.home = (o + Vector2(rng.randf_range(0.0, 832.0), rng.randf_range(10.0, 576.0))).round()
		h.pos = (h.home + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 250.0)).round()
		if not Movement.can_stand(d, h.pos) or not Movement.can_stand(d, h.home) or not Combat.box_outside_light(d, a.safe, h.pos) \
				or not Combat.box_outside_light(d, a.safe, h.home):
			continue
		walks += 1
		a._set_state(h, HereticSim.State.RETURN)
		for k: int in 900:
			if h.state == HereticSim.State.RETURN:
				a._go_home(h)
		never += 1 if h.state == HereticSim.State.RETURN else 0
	check_eq(never, 0, "of %d on their way home, this many still walk after 15 s" % walks)


## The village `kind` at the altar's tier `tier`, its houses up.
static func _raised(kind: int, tier: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	for e: EditLog.WorldEdit in Village.raise_edits(d, tier):
		d.set_value(e.layer, e.cell, e.value)
	d.blocked_grid()
	return d


## How often of `trail`'s last 40 steps one goes back on the last.
static func _turns(trail: PackedVector2Array) -> int:
	var n: int = 0
	for i: int in range(maxi(trail.size() - 40, 2), trail.size()):
		n += 1 if (trail[i] - trail[i - 1]).dot(trail[i - 1] - trail[i - 2]) < 0.0 else 0
	return n


## In a notch of a slanted wall a foe slid out sideways and back in with every tick (and one that shoots only from where it stands never did);
## a hare that fled against a house hopped left and right.
func _check_notches(kind: int) -> void:
	var d: WorldData = _raised(kind, 0)
	var a: Arena = Arena.new()
	a.data = d
	a.safe = SafeZone.for_world(d)
	var herd: Creatures = Creatures.new()
	herd.setup(d, 1, false)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	var o: Vector2 = Vector2(Village.origin_of(d) * Config.TILE)
	var foes: int = 0
	var hares: int = 0
	const RUNS: int = 300
	for run: int in RUNS:
		var at: Vector2 = Vector2.INF
		while at == Vector2.INF or not Movement.can_stand(d, at) or not Combat.box_outside_light(d, a.safe, at):
			at = (o + Vector2(rng.randf_range(0.0, 832.0), rng.randf_range(10.0, 576.0))).round()
		var way: Vector2 = Vector2.from_angle(rng.randf() * TAU)
		var h: HereticSim = HereticSim.new()
		h.pos = at
		var trail: PackedVector2Array = []
		for k: int in 200:
			a._move_toward(h, at + way * 90.0)
			if k >= 140:
				trail.append(h.pos)
		foes += 1 if _turns(trail) >= 13 else 0
		var c: CreatureSim = CreatureSim.new()
		c.kind = &"hare"
		c.pos = at
		herd.bolt(c, at - way * 24.0)
		trail.clear()
		for k: int in 80:
			herd._step_flee(c)
			if k >= 20:
				trail.append(c.pos)
		hares += 1 if _turns(trail) >= 10 else 0
	note("village %d: %d of %d foes and %d hares step to and fro" % [kind, foes, RUNS, hares])
	check(foes <= 4, "%d of %d foes tremble at a wall" % [foes, RUNS])
	check(hares == 0, "%d of %d hares hop at a wall" % [hares, RUNS])
	# and a foe still goes round a corner that costs it some steps aside
	var place: Vector2 = Vector2(889, 865) if kind == Village.Kind.OAK else Vector2(710, 873)
	var goal: Vector2 = Vector2(836, 721) if kind == Village.Kind.OAK else Vector2(705, 769)
	var walker: HereticSim = HereticSim.new()
	walker.pos = place
	a.data = _raised(kind, 2)
	for k: int in 400:
		a._move_toward(walker, goal)
	check(walker.pos.distance_to(goal) < 4.0, "from %s to %s it comes round the corner (%s)" % [place, goal, walker.pos])


## Beside a slanted wall a workbench was refused ("someone would be shut in") though the one who puts it down walks away from it: whatever the seal
## rule still refuses here, a body of 10 x 4 px does not get out of either.
func _check_seals(kind: int) -> void:
	var d: WorldData = _raised(kind, 0)
	var o: Vector2i = Village.origin_of(d)
	var asked: int = 0
	var wrong: PackedStringArray = []
	var shut: PackedStringArray = []
	var allowed: int = 0
	for y: int in range(1, 35):
		for x: int in range(1, 51):
			var feet: Vector2 = Arena.spawn_feet(o + Vector2i(x, y))
			if not Movement.can_stand(d, feet):
				continue
			for to: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT] as Array[Vector2i]:
				var c: Vector2i = o + Vector2i(x, y) + to
				if WorldItems.place_refusal(d, feet, WorldData.PLACEABLE_WORKBENCH, c) != Building.WHY_SEALS:
					# let through beside a half-filled tile: he does get away
					var at: Rect2i = WorldItems.place_rect_from(WorldData.PLACEABLE_WORKBENCH, c, feet)
					if (x + y) % 3 == 0 and _by_fine(d, at) and WorldItems.place_refusal(d, feet, WorldData.PLACEABLE_WORKBENCH, c).is_empty() and _gets_away(d, feet, 192.0):
						allowed += 1
						for t: int in at.size.x:
							d.set_value(WorldData.Layer.PLACEABLE, at.position + Vector2i(t, 0), WorldData.PLACEABLE_WORKBENCH)
						if not _gets_away(d, feet, 192.0):
							shut.append("%s aiming %s" % [o + Vector2i(x, y), to])
						for t: int in at.size.x:
							d.set_value(WorldData.Layer.PLACEABLE, at.position + Vector2i(t, 0), WorldData.PLACEABLE_NONE)
					continue
				asked += 1
				var with_it: WorldData = _raised(kind, 0)
				var r: Rect2i = WorldItems.place_rect_from(WorldData.PLACEABLE_WORKBENCH, c, feet)
				for t: int in r.size.x * r.size.y:
					with_it.set_value(WorldData.Layer.PLACEABLE, r.position + Vector2i(t % r.size.x, t / r.size.x), WorldData.PLACEABLE_WORKBENCH)
				with_it.blocked_grid()
				var all: Array[Vector2] = WorldItems.reserved_feet(d)  # whom the rule looks after: the one who places it, and where players appear
				all.append(feet)
				if all.all(func(f: Vector2) -> bool: return _gets_away(with_it, f, Config.BUILD_SEAL_REACH_TILES * Config.TILE)):
					wrong.append("%s aiming %s" % [o + Vector2i(x, y), to])
	check(allowed > 50 and shut.is_empty(), "village %d: %d workbenches beside half-filled tiles, %d shut him in: %s" % [kind, allowed, shut.size(), shut.slice(0, 5)])
	note("village %d: %d refused as shutting in, %d wrongly: %s" % [kind, asked, wrong.size(), wrong.slice(0, 5)])
	# What is left are nooks one leaves aslant, past the middle of no tile: the rule walks from middle to middle (_walk_out).
	check(wrong.size() <= (4 if kind == Village.Kind.OAK else 18), "village %d: %d of %d refusals shut nobody in: %s" % [kind, wrong.size(), asked, wrong.slice(0, 5)])
	if kind == Village.Kind.OAK:
		check(WorldItems.place_refusal(d, Arena.spawn_feet(Vector2i(58, 52)), WorldData.PLACEABLE_WORKBENCH, Vector2i(58, 53)).is_empty(), "beside the garden a workbench goes down")


## Whether a half-filled tile lies round `r`.
static func _by_fine(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y - 1, r.end.y + 1):
		for x: int in range(r.position.x - 1, r.end.x + 1):
			if d.fine.has(d.index_of(Vector2i(x, y))):
				return true
	return false


## Whether feet at `from` walk `far` px away (Chebyshev), by single pixels.
static func _gets_away(d: WorldData, from: Vector2, far: float) -> bool:
	var seen: Dictionary[Vector2, bool] = {from: true}
	var stack: Array[Vector2] = [from]
	while not stack.is_empty():
		var p: Vector2 = stack.pop_back()
		if maxf(absf(p.x - from.x), absf(p.y - from.y)) >= far:
			return true
		for to: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var n: Vector2 = p + to * 2.0
			if not seen.has(n) and Movement.can_stand(d, n) and Movement.can_stand(d, p + to):
				seen[n] = true
				stack.append(n)
	return false


## The altar goes up a tier: whoever stood lawfully outside its light and is in it now gets out, round the houses where they stand in the way.
func _check_out_of_light(kind: int) -> void:
	for tier: int in [1, 2]:
		var was: SafeZone = SafeZone.for_world(_raised(kind, tier - 1))
		var d: WorldData = _raised(kind, tier)
		var a: Arena = Arena.new()
		a.setup(d, 1)
		a.spawning = false
		var herd: Creatures = Creatures.new()
		herd.setup(d, 1, false)
		var o: Vector2i = Village.origin_of(d)
		var stay: PackedStringArray = []
		var n: int = 0
		for y: int in range(0, 36, 2):
			for x: int in range(0, 52, 2):
				var at: Vector2 = Arena.spawn_feet(o + Vector2i(x, y))
				if not Movement.can_stand(d, at) or not Combat.box_outside_light(d, was, at) or Combat.box_outside_light(d, a.safe, at) \
						or Movement.way_to(d, at, func(feet: Vector2) -> bool: return Combat.box_outside_light(d, a.safe, feet), 5000).is_empty():
					continue
				n += 1
				var h: HereticSim = HereticSim.new()
				h.pos = at
				h.lit_out = true
				var c: CreatureSim = CreatureSim.new()
				c.kind = &"hare"
				c.pos = at
				for k: int in 1500:
					if h.lit_out:
						a._walk_out_of_light(h)
					if not herd.can_walk(c.pos, c):
						herd._walk_clear(c)
				if not Combat.box_outside_light(d, a.safe, h.pos):
					stay.append("a heretic from %s at %s" % [at, h.pos])
				if not herd.can_walk(c.pos, c):
					stay.append("a hare from %s at %s" % [at, c.pos])
		# the few left stand in a corner off the middle of every tile about them, where no way of tile middles begins: they stand still there
		check(n > 3 and stay.size() * 15 <= n, "village %d, tier %d: of %d places %d stay in the light: %s" % [kind, tier, n, stay.size(), stay.slice(0, 5)])


## A flagellant's charge on one side of a village's 4 px fence, somebody flush on the other: it runs into the fence, the one behind it unhurt.
func _check_charge_at_fence() -> void:
	var mid: Vector2 = MID + Vector2(0, 2)  # one row of sub-cells
	for up: bool in [false, true]:
		var d: WorldData = turned(Vector2(150.0, 4.0), 0.0, mid)
		var a: Arena = Arena.new()
		a.setup(d, 1)
		a.kinds_on = true
		var side: float = -1.0 if up else 1.0
		var near: Vector2 = mid + Vector2(0, -2.0 if side > 0.0 else 2.0 + Config.FEET_HEIGHT)
		var far: Vector2 = mid + Vector2(0, 2.0 + Config.FEET_HEIGHT if side > 0.0 else -2.0)
		var h: HereticSim = a.spawn_heretic(near - Vector2(0, 20.0 * side), HereticSim.FLAGELLANT)
		var p: Player = Player.new()
		p.setup(d, "paladin", far)
		check(near.distance_to(far) <= h.num("hit_radius_px") and Movement.can_stand(d, near) and Movement.can_stand(d, far), "setup: in its reach through the fence")
		h.state = HereticSim.State.ATTACK
		h.attack_dir = Vector2(0, side)
		for k: int in 30:
			if h.state == HereticSim.State.ATTACK:
				a._charge(h, [p] as Array[Player])
		check(p.vitals.hp == Config.PLAYER_HP_MAX and h.stunned(), "a charge at the fence is stunned by it and hurts nobody behind it (up: %s, %s)" % [up, a.stats])
		p.free()


## A figure is drawn higher than a thin fence is deep: whoever stands against one is shot at from his own side only, as he sees and strikes.
func _check_shots_at_fence() -> void:
	var mid: Vector2 = MID + Vector2(0, 2)  # one row of sub-cells
	for south: bool in [false, true]:
		var feet: Vector2 = mid + Vector2(0, 2.0 + Config.FEET_HEIGHT if south else -2.0)
		for over: bool in [false, true]:
			var dir: Vector2 = Vector2.DOWN if south == over else Vector2.UP
			var says: PackedStringArray = []
			for what: String in ["arrow", "piercing", "arrow at a deer", "piercing at a deer", "bolt"]:
				var d: WorldData = turned(Vector2(150.0, 4.0), 0.0, mid)
				var a: Arena = Arena.new()
				a.setup(d, 1)
				a.herd = Creatures.new()
				a.herd.setup(d, 1, false)
				var p: Player = Player.new()
				p.setup(d, "archer", feet if what == "bolt" else feet - dir * 60.0)
				var hit: bool = false
				if what == "bolt":
					var b: BossFight.Bolt = BossFight.Bolt.new()
					b.origin = Combat.body_point(feet - dir * 60.0)
					b.pos = b.origin
					b.dir = dir
					b.speed = 180.0
					b.damage = 5
					b.left = 60
					for t: int in 60:
						if not b.done:
							a._step_bolt(b, [p] as Array[Player])
					hit = p.vitals.hp < Config.PLAYER_HP_MAX
				else:
					var h: HereticSim = a.spawn_heretic(feet) if not what.ends_with("deer") else null
					var deer: CreatureSim = a.herd.spawn(&"deer", feet) if h == null else null
					var s: Arena.Shot = a._let_go(p, Combat.Kind.ARROW, &"bow", Combat.aim_code(dir), 1, 300.0, 40, 0)
					s.pierce = what.begins_with("piercing")
					for t: int in 40:
						a._step_shot(s, [] as Array[Player])
					hit = h.hp < h.max_hp() if h != null else deer.hp < deer.hp_max()
				if hit == over:
					says.append(what)
				p.free()
			check(says.is_empty(), "one %s of a thin fence, shot at %s it: wrong %s" % ["south" if south else "north", "over" if over else "from his side of", says])
