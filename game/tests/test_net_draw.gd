extends "res://tests/test_net_potions.gd"
## A guest's arrow goes with his mouse while it is on the string (DrawAim, NetProtocol.Op.AIM): what goes over the wire, that both machines let the same arrow
## go, that the others see him turn, and what the host does not take. test_draw_aim has the game alone.

const LATE: int = 12  # ticks one way: 200 ms


func run() -> Array[String]:
	_check_codec()
	await _check_draws()
	await _check_skills()
	await _check_busy()
	await _check_untaken()
	await _check_host()
	return failures


func _check_codec() -> void:
	var op: int = NetProtocol.Op.AIM
	check_eq([op, NetProtocol.OP_NAMES[op], NetProtocol.OP_SIZES[op], NetProtocol.op_has_map(op)], [30, "aim", 1, false], "AIM is request 30: the aim alone")
	for aim: int in [0, 97, 255]:
		var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(7, Vector2i.ZERO)
		f.op = op
		f.aim = aim
		var bytes: PackedByteArray = NetProtocol.encode_inputs([f])
		var back: NetProtocol.InputPacket = NetProtocol.decode_inputs(bytes)
		check(back.ok and back.frames[0].same_request(f) and back.frames[0].aim == aim, "there and back (%d)" % aim)
		check(not NetProtocol.decode_inputs(bytes.slice(0, bytes.size() - 1)).ok, "cut short: refused")
	var a: NetProtocol.InputFrame = NetProtocol.InputFrame.new(7, Vector2i.ZERO)
	a.op = op
	a.aim = 3
	var b: NetProtocol.InputFrame = NetProtocol.InputFrame.new(7, Vector2i.ZERO)
	b.op = op
	b.aim = 4
	check(not a.same_request(b), "another aim is another request")


static func _mouse(at: Vector2, degrees: float, held: bool) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.mouse = at + Vector2.from_angle(deg_to_rad(degrees)) * 60.0
	a.aiming = true
	a.use_held = held
	return a


func _archer(m: NetMember, item: StringName = &"bow") -> void:
	m.player.inventory.clear()
	m.player.inventory.slots[0] = ItemStack.new(item, 1, ItemDB.Grade.NONE)
	m.player.inventory.select(0)
	m.inventory_dirty = true


## He holds the button and his mouse goes round him all the while, a shot after another. Each arrow leaves the host's bow for where he had it as it came to rest.
func _check_draws() -> void:
	for row: Array in [[DrawAim.Follow.HELD, &"bow"], [DrawAim.Follow.OFF, &"bow"], [DrawAim.Follow.HELD, &"sword"]]:
		var follow: DrawAim.Follow = row[0]
		var item: StringName = row[1]
		var what: String = "%s, %s: " % [DrawAim.Follow.find_key(follow), item]
		var r: Rig = _rig("paladin")
		r.delay = LATE
		await await_frames(1)
		var c: Client = _join(r, 101, "archer" if item == &"bow" else "herbalist", Arena.spawn_feet(south_of_altar(r, 6)), false)
		var w: Client = _join(r, 102, "miner", Arena.spawn_feet(south_of_altar(r, 9)), false)
		var m: NetMember = hm(r, c)
		_archer(m, item)
		_tick(r, 60)
		var mine: Player = c.s.local.player
		mine.drawing.follow = follow
		var his: Player = w.s.members[m.slot].player
		var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
		var lands: int = Player.impact_tick_of(item, RigData.Anim.BOW if item == &"bow" else RigData.Anim.SWORD)
		var before: Array[int] = [c.s.client.prediction.facing_corrections, c.s.client.prediction.action_corrections]
		var goes: bool = follow == DrawAim.Follow.HELD and item == &"bow"
		var pressed: Array[int] = []
		var rests: Array[int] = []  # by his machine: the aim of his mouse as the arrow came to rest, and the arrow's as it left
		var left: Array[int] = []
		var flew: Array[int] = []  # by the host: the aim of the arrow
		var known: Dictionary[int, bool] = {}
		var told: Dictionary[int, bool] = {}
		var turns: Array[Array] = [[], []]  # draw by draw, the ways he is shown while it is drawn, one after the other: on his own machine, as another sees him
		var ticks: Array[int] = [1000, 1000]
		var alone := WayShown.new()  # as he would be shown with the mouse told in every tick
		var late: int = 0
		for t: int in 420:
			press(r, null, c, _mouse(mine.sim_position, t * 2.7, t < 320))
			var aim: int = Combat.aim_code(_mouse(mine.sim_position, t * 2.7, false).mouse - Combat.aim_origin(mine.sim_position))
			if mine.action_anim >= 0:
				if mine.action_tick == 0:
					pressed.append(aim)
				if mine.action_tick == lands - DrawAim.HELD_TICKS:
					rests.append(aim)
				if mine.action_tick == lands:
					left.append(mine.action_aim)
			for p: Prediction.Pending in c.s.client.prediction.pending:
				if p.frame.op == NetProtocol.Op.AIM:
					told[p.frame.seq] = true
			for shot: Arena.Shot in arena.shots:
				if not known.has(shot.id):
					known[shot.id] = true
					flew.append(Combat.aim_code(shot.dir))
			w.s.client.clock.known = true  # the host's time as it comes over so long a wire (RemoteClock)
			w.s.client.clock.offset = float(r.s.tick - LATE) - Interpolation.RemoteClock.now_ticks()
			w.s.client.draw_others()
			if mine.action_anim >= 0 and mine.action_tick <= lands - DrawAim.HELD_TICKS:
				var to: Vector2 = Combat.aim_vector(aim if goes else mine.action_aim)
				if mine.action_tick == 0:
					alone.sector = mine.shown.sector
				alone.aims(to, Aim.facing(to, mine.facing))
				late += int(mine.shown.sector != alone.sector or mine.facing != Aim.facing(to, mine.facing))
			for k: int in 2:
				var who: Player = [mine, his][k]
				var tick: int = who.action_tick if who.action_anim >= 0 else 1000
				if tick < ticks[k]:
					turns[k].append([])
				ticks[k] = tick
				if tick < lands:
					var ways: Array = turns[k].back()
					var way: Vector2i = Vector2i(who.shown.sector, who.facing)
					if ways.is_empty() or ways.back() != way:
						ways.append(way)
		check(pressed.size() >= 4 and rests.size() == pressed.size(), what + "setup: he strikes again and again (%d)" % pressed.size())
		check_eq(left, rests if goes else pressed, what + "what leaves goes for where the mouse %s" % ("came to rest" if goes else "was as he pressed"))
		if item == &"bow":
			check_eq(flew, left, what + "and the host lets the same arrows go")
		check_eq([c.s.client.prediction.facing_corrections, c.s.client.prediction.action_corrections], before, what + "his machine foresaw it all")
		check(m.ops_refused.is_empty(), what + "the host refuses none of it: %s" % m.ops_refused)
		check(told.is_empty() if not goes else told.size() >= pressed.size() and told.size() <= pressed.size() * 6, what + "told %d times" % told.size())
		check_eq(late, 0, what + "he is shown as if the mouse were told in every tick")
		var ways: int = turns[0].reduce(func(n: int, of: Array) -> int: return n + of.size(), 0)
		check(ways >= turns[0].size() * 2 if goes else ways == turns[0].size(), what + "he turns %d times in %d draws" % [ways - turns[0].size(), turns[0].size()])
		check_eq(turns[1].size(), turns[0].size(), what + "another sees as many draws")
		for i: int in mini(turns[0].size(), turns[1].size()):
			var own: Array = turns[0][i]
			var seen: Array = turns[1][i]  # so near the edge of two ways that it goes by what he did before, the host may begin with the other one; and of two turns within a state's time (Config.NET_STATE_HZ) there is but one to see
			var ends: Array[Vector2i] = [own.back(), seen.back()]
			check(ends[0] == ends[1] or seen.size() == 1 and ends[0].y == ends[1].y, what + "where he looks as it leaves (draw %d: %s)" % [i, ends])
			check(seen.slice(1).all(func(way: Vector2i) -> bool: return own.has(way)) and seen.size() >= own.size() - 1,
				what + "and each of his turns (draw %d: %s, %s)" % [i, own, seen])
		_free_rig(r)


## The two skills that are an arrow on the string go with it too.
func _check_skills() -> void:
	for slot: int in [Skills.Slot.IDENTITY, Skills.Slot.WEAPON]:
		var r: Rig = _rig("paladin")
		r.delay = LATE
		await await_frames(1)
		var c: Client = _join(r, 101, "archer", Arena.spawn_feet(south_of_altar(r, 6)), false)
		_archer(hm(r, c))
		_tick(r, 60)
		var mine: Player = c.s.local.player
		mine.drawing.follow = DrawAim.Follow.HELD
		var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
		var before: Array[int] = [c.s.client.prediction.facing_corrections, c.s.client.prediction.action_corrections]
		var plays: StringName = &""
		var rests: int = -1
		for t: int in 90:
			var a: NetBot.Action = _mouse(mine.sim_position, t * 1.5, false)
			a.skill = t == 0 and slot == Skills.Slot.IDENTITY
			a.skill_slot = slot if t == 0 and slot != Skills.Slot.IDENTITY else -1
			press(r, null, c, a)
			if mine.action_anim >= 0:
				plays = mine.action_item
				if mine.action_tick == _lands(mine) - DrawAim.HELD_TICKS:
					rests = Combat.aim_code(a.mouse - Combat.aim_origin(mine.sim_position))
			if not arena.shots.is_empty():
				break
		check(plays in DrawAim.SKILLS_TOO and rests > 8, "setup: he plays %s, and his mouse goes on" % plays)
		var middle: Vector2 = Vector2.ZERO
		for shot: Arena.Shot in arena.shots:
			middle += shot.dir
		check_eq([mine.action_aim, Combat.aim_code(middle)], [rests, rests], "%s goes for where his mouse came to rest" % plays)
		check_eq([c.s.client.prediction.facing_corrections, c.s.client.prediction.action_corrections], before, "%s: foreseen" % plays)
		_free_rig(r)


static func _lands(p: Player) -> int:
	return Player.impact_tick_of(p.action_item, p.action_anim)


## A frame carries one request: with another in the very tick it comes to rest, his arrow goes for where the mouse was the tick before.
func _check_busy() -> void:
	var r: Rig = _rig("paladin")
	r.delay = LATE
	await await_frames(1)
	var c: Client = _join(r, 101, "archer", Arena.spawn_feet(south_of_altar(r, 6)), false)
	_archer(hm(r, c))
	_tick(r, 60)
	var mine: Player = c.s.local.player
	mine.drawing.follow = DrawAim.Follow.HELD
	var rests: int = Player.impact_tick_of(&"bow", RigData.Anim.BOW) - DrawAim.HELD_TICKS
	var before: int = -1
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	for t: int in 90:
		var a: NetBot.Action = _mouse(mine.sim_position, t * 1.0, t == 0)
		if mine.action_anim >= 0 and mine.action_tick == rests - 1:
			before = Combat.aim_code(_mouse(mine.sim_position, t - 1.0, false).mouse - Combat.aim_origin(mine.sim_position))
			c.s.queue_op(_op(NetProtocol.Op.SELECT, Config.MAP_SURFACE, Vector2i.ZERO, 0))
		press(r, null, c, a)
		if not arena.shots.is_empty():
			break
	check(before >= 0 and not arena.shots.is_empty(), "setup: he let one go")
	check_eq([mine.action_aim, Combat.aim_code(arena.shots[0].dir)], [before, before], "with another request in the tick it comes to rest")
	_free_rig(r)


## What comes where nothing is on the string, or in its last ticks, or after it left, is nothing; and the next arrow is its own.
func _check_untaken() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var c: Client = _join_quiet_archer(r)
	var m: NetMember = hm(r, c)
	var p: Player = m.player
	var lands: int = Player.impact_tick_of(&"bow", RigData.Anim.BOW)
	var south: NetProtocol.InputFrame = NetProtocol.InputFrame.new(0, Vector2i.ZERO)
	south.op = NetProtocol.Op.AIM
	south.aim = 64
	r.host.run_frame(m, south)
	check(p.action_anim < 0 and p.action_aim != 64, "nothing on the string: nothing")
	for at: int in [5, lands - DrawAim.HELD_TICKS, lands - DrawAim.HELD_TICKS + 1, lands, lands + 1]:
		var use: NetProtocol.InputFrame = _use(Config.MAP_SURFACE, Aim.feet_cell(p.sim_position) + Vector2i.RIGHT, 0, 0)
		r.host.run_frame(m, use)
		check_eq([p.action_anim, p.action_aim], [RigData.Anim.BOW, 0], "setup: it is drawn to the east")
		for t: int in PlayerSim.action_ticks(RigData.Anim.BOW) + 2:
			if p.action_tick == at - 1 and p.action_anim >= 0:
				r.host.run_frame(m, south)
				check_eq([p.action_tick, p.action_aim, p.facing], [at, 64, RigData.Dir.SOUTH] if at <= lands - DrawAim.HELD_TICKS else [at, 0, RigData.Dir.EAST],
					"told at tick %d of %d" % [at, lands])
			else:
				r.host.run_frame(m, NetProtocol.InputFrame.new())
		check(p.action_anim < 0, "setup: it is over")
	_free_rig(r)


func _join_quiet_archer(r: Rig) -> Client:
	var c: Client = _join(r, 101, "archer", Arena.spawn_feet(south_of_altar(r, 6)), false)
	_archer(hm(r, c))
	_tick(r, 20)
	c.ticking = false
	return c


## The host's own arrow needs no telling.
func _check_host() -> void:
	var r: Rig = _rig("archer")
	await await_frames(1)
	var p: Player = r.s.local.player
	_archer(r.s.local)
	p.drawing.follow = DrawAim.Follow.HELD
	_tick(r, 5)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	for t: int in 60:
		press(r, _mouse(p.sim_position, 0.0 if t < 5 else 90.0, t == 0))
		if not arena.shots.is_empty():
			break
	check(not arena.shots.is_empty() and arena.shots[0].dir.dot(Vector2.DOWN) > 0.95, "the host's goes with his mouse")
	_free_rig(r)
