extends "res://tests/test_net_potions.gd"
## Which of the eight ways another is shown looking (WayShown; test_turned has one's own): a blow's way comes with his state, a step to the side of the rules'
## four; where he walks is seen; and a machine's own player looks as alone. What is drawn of it needs a picture with the ground turned.


func run() -> Array[String]:
	var was: MapCam = MapCam.now
	MapCam.now = MapCam.new(30.0, 28.0, 1.0, 1.0, 0.6, MapCam.SHARE).turned_by(1)
	await _check_ways()
	await _check_turned_dashes()
	MapCam.now = was
	return failures


## A guest whose keys come and go round his Space: his dash turns the same on his machine and on the host's, however long the way and however unevenly his frames come
## (`bunch`: that many ticks' at once), and nothing of it is set right.
func _check_turned_dashes() -> void:
	for row: Array in [[0, 1], [3, 1], [8, 1], [3, 4], [5, 10]]:
		var bunch: int = row[1]
		var r: Rig = _rig(HERB)
		r.delay = row[0]
		await await_frames(1)
		var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(south_of_altar(r, 6)))
		var m: NetMember = hm(r, c)
		var home: Vector2 = m.player.sim_position
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 7
		var turned: int = 0
		var most: int = 0
		var p: Prediction = c.s.client.prediction
		var wrong: int = 0
		for dash: int in 30:
			m.player.teleport(home)
			m.player.vitals.stamina = Config.STAMINA_MAX
			c.action = null
			_tick(r, 50 + 2 * r.delay + bunch)
			var was: int = p.corrections + p.facing_corrections + p.vitals_corrections  # of putting him back there
			var began: Vector2i = Vector2i.ZERO
			for t: int in Config.DASH_TICKS + 4:
				var way: Vector2i = Aim.SECTOR_OFFSETS[rng.randi() % 8]
				c.action = _aim(way, c.s.local.player.sim_position, false)
				c.action.dir = way if rng.randf() < 0.8 else Vector2i.ZERO
				c.action.dash = t == 0
				_tick(r)
				for u: Array in r.up:
					var due: int = u[0]
					u[0] = ceili(due / float(bunch)) * bunch
				var v: Vitals = c.s.local.player.vitals
				began = v.dash_dir if t == 0 else began
				most = maxi(most, v.dash_turns)
				turned += int(t == Config.DASH_TURN_TICKS and v.dash_dir != began)
			c.action = null
			_tick(r, 20 + 2 * r.delay + bunch)
			wrong += p.corrections + p.facing_corrections + p.vitals_corrections - was
			check(c.s.local.player.sim_position.distance_to(m.player.sim_position) < 0.01, "%s, dash %d: he ends where the host has him" % [row, dash])
		check(turned > 15 and most == Vitals.DASH_TURNS, "%s: they did turn (%d of 30, at most %d times)" % [row, turned, most])
		check_eq(wrong, 0, "%s: nothing to set right" % [row])


## The mouse on the way `to` from `at`, and a press there or not.
static func _aim(to: Vector2i, at: Vector2, strikes: bool) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.mouse = at + Vector2(to).normalized() * 60.0
	a.aiming = true  # else the rig puts the mouse on his feet (_tick)
	a.use_pressed = strikes
	return a


static func _walk(to: Vector2i) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.dir = to
	return a


func _check_ways() -> void:
	const PICTURES: Dictionary[Vector2i, int] = {Vector2i.RIGHT: RigData.Dir.EAST, Vector2i.LEFT: RigData.Dir.WEST, Vector2i.UP: RigData.Dir.NORTH,
		Vector2i.DOWN: RigData.Dir.SOUTH}
	var r: Rig = _rig(HERB, false, {"paladin": 100})
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(south_of_altar(r, 5)), false)
	var w: Client = _join(r, 102, "archer", Arena.spawn_feet(south_of_altar(r, 8)), false)
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	m.player.inventory.slots[0] = ItemStack.new(&"sword", 1, ItemDB.Grade.NONE)
	m.player.inventory.select(0)
	m.inventory_dirty = true
	_tick(r, 40)
	var mine: Player = c.s.local.player
	var his: Player = w.s.members[m.slot].player
	var home: Vector2 = m.player.sim_position
	var swing: int = PlayerSim.action_ticks(RigData.Anim.SWORD)
	for before: int in 2:  # whichever way he came
		for i: int in 8:
			var seen: Vector2i = Aim.SECTOR_OFFSETS[i * 3 % 8 if before == 0 else 7 - i]
			var way: Vector2i = MapCam.now.key(seen)
			var sector: int = Aim.sector(Vector2(way))
			var what: String = "%s of the picture" % seen
			m.player.teleport(home)  # open ground: along a wall another sees him go the way he slides
			_tick(r, 30)
			press(r, null, c, _aim(way, mine.sim_position, true))
			check_eq(mine.shown.sector, sector, what + ": he strikes there on his own machine")
			var right: int = 0
			var drawn: int = 0
			for t: int in swing + 20:
				_tick(r)
				draw_at_rig_time(r, w)
				if his.action_anim == RigData.Anim.SWORD:
					drawn += 1
					right += int(his.shown.sector == sector and (not PICTURES.has(seen) or his.character.direction == PICTURES[seen]))
			check(drawn > swing - 8 and right == drawn, "%s: another sees it go there, from its first frame to its last (%d of %d)" % [what, right, drawn])
			check(m.player.shown.sector == sector and m.player.looks() == way, what + ": and the host")
			var on: int = (sector + 3) % 8  # and off another way
			var from: Vector2 = mine.sim_position
			for t: int in 24:
				press(r, null, c, _walk(Aim.SECTOR_OFFSETS[on]))
				draw_at_rig_time(r, w)
			check(from.distance_to(mine.sim_position) > 6.0, "setup: there is room")
			check_eq([mine.shown.sector, his.shown.sector, m.player.shown.sector], [on, on, on], "from %s: he is seen to walk off, by himself, another and the host" % seen)
			for t: int in 20:  # the mouse there, no blow: only he knows how it lies between two of the four
				press(r, null, c, _aim(Aim.SECTOR_OFFSETS[on], mine.sim_position, false))
				draw_at_rig_time(r, w)
			check_eq([mine.shown.sector, his.shown.sector, m.player.shown.sector], [on, on, on], "from %s: and stands so while he aims" % seen)
	await _check_dashes(r, c, w, m, home)
	_check_blade(r, c, w, m, home)


## He dashes away from where he aims: on every machine he is drawn the way he dashes, and the host's rules have him face the mouse.
func _check_dashes(r: Rig, c: Client, w: Client, m: NetMember, home: Vector2) -> void:
	var mine: Player = c.s.local.player
	var his: Player = w.s.members[m.slot].player
	for way: int in 8:
		m.player.teleport(home)
		m.player.vitals.stamina = Config.STAMINA_MAX
		_tick(r, 40)
		var back: Vector2i = -Aim.SECTOR_OFFSETS[way]
		var seen: PackedInt32Array = [0, 0, 0]
		var right: PackedInt32Array = [0, 0, 0]
		var turned: int = 0
		for t: int in 40:
			var a: NetBot.Action = _aim(back, mine.sim_position, false)
			if t == 10:
				a.dash = true
				a.dir = Aim.SECTOR_OFFSETS[way]
			press(r, null, c, a)
			draw_at_rig_time(r, w)
			var all: Array[Player] = [mine, m.player, his]
			for i: int in all.size():
				if all[i].vitals.dashing():
					seen[i] += 1
					right[i] += int(all[i].shown.sector == way)
			if m.player.vitals.dashing():
				turned += int(Vector2(PlayerSim.facing_vector(m.player.facing)).dot(Vector2(back)) < 0.0)
		check(seen[0] > 5 and seen[1] > 5 and seen[2] > 5 and right == seen and turned == 0,
			"a dash to %d, the mouse behind him: drawn so by himself, the host and another (%s of %s ticks; the rules turned him %d)" % [way, right, seen, turned])


## His blade at a wall: another sees it touch there, once, though neither his aim nor his tile is told (BladeWall).
func _check_blade(r: Rig, c: Client, w: Client, m: NetMember, home: Vector2) -> void:
	var his: Player = w.s.members[m.slot].player
	var wall: Vector2i = Aim.feet_cell(home) + Vector2i.RIGHT
	for d: WorldData in [m.player.data, c.s.local.player.data, his.data] as Array[WorldData]:
		d.set_value(WorldData.Layer.WALL, wall, Walls.pack(Walls.KIND_STONE, 0))
	m.player.teleport(home)
	_tick(r, 30)
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT] as Array[Vector2i]:
		var b: BladeWall = BladeWall.new()
		press(r, null, c, _aim(way, c.s.local.player.sim_position, true))
		for t: int in PlayerSim.action_ticks(RigData.Anim.SWORD) + 20:
			_tick(r)
			draw_at_rig_time(r, w)
			b.look(w.s.client.combat.arena, w.s.local.player, [w.s.local.player, his])
		check_eq([b.shown, b.others], [0, int(way == Vector2i.RIGHT)], "a blow to %s, a wall to the right: what another sees" % way)
		if way == Vector2i.RIGHT:
			check_eq(Aim.cell_of(b.at), wall, "there")
