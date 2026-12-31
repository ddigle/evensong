extends "res://tests/test_net_potions.gd"
## A guest's arrow goes with his mouse while it is on the string (DrawAim, NetProtocol.Op.AIM): what goes over the wire, that both machines let the same arrow
## go, that the others see him turn, and what the host does not take. test_draw_aim has the game alone.

const LATE: int = 12  # ticks one way: 200 ms


func run() -> Array[String]:
	_check_codec()
	await _check_draws()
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
		var pressed: Array[int] = []
		var rests: Array[int] = []  # by his machine: the aim of his mouse as the arrow came to rest, and the arrow's as it left
		var left: Array[int] = []
		var flew: Array[int] = []  # by the host: the aim of the arrow
		var known: Dictionary[int, bool] = {}
		var told: Dictionary[int, bool] = {}
		var turns: Array[int] = [0, 0, 0]  # while it is drawn, from one way of the eight to another: his mouse, he, and he as another sees him
		var was: Array[int] = [-1, -1, -1]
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
			draw_at_rig_time(r, w)
			for k: int in 3:
				var who: Player = his if k == 2 else mine
				var way: int = -1
				if who.action_anim >= 0 and who.action_tick <= lands - DrawAim.HELD_TICKS:
					way = Aim.sector(Combat.aim_vector(aim if k == 0 else mine.action_aim)) if k < 2 else his.shown.sector
				turns[k] += int(way != was[k] and way >= 0 and was[k] >= 0)
				was[k] = way
		check(pressed.size() >= 4 and rests.size() == pressed.size(), what + "setup: he strikes again and again (%d)" % pressed.size())
		var goes: bool = follow == DrawAim.Follow.HELD and item == &"bow"
		check_eq(left, rests if goes else pressed, what + "what leaves goes for where the mouse %s" % ("came to rest" if goes else "was as he pressed"))
		if item == &"bow":
			check_eq(flew, left, what + "and the host lets the same arrows go")
		check_eq([c.s.client.prediction.facing_corrections, c.s.client.prediction.action_corrections], before, what + "his machine foresaw it all")
		check(m.ops_refused.is_empty(), what + "the host refuses none of it: %s" % m.ops_refused)
		check(told.is_empty() if not goes else told.size() >= pressed.size() and told.size() <= pressed.size() * 6, what + "told %d times" % told.size())
		check(turns[0] >= 6 and (turns[1] >= turns[0] - 1 and turns[2] >= turns[1] - 1 if goes else turns[1] + turns[2] == 0),
			what + "his mouse turns, he with it, and another sees it: %s" % [turns])
		_free_rig(r)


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
