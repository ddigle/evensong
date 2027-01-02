extends "res://tests/test_net_potions.gd"
## A session's player walks (Config.STROLL_SPEED) by a code of his frames (NetProtocol.STROLL_CODE): on his machine and the host's alike, with no byte more.


func run() -> Array[String]:
	await _check_guest()
	await _check_seen()
	_check_told()
	return failures


## The walk's key down and up with his ways, a dash and F among them, however long the way and however unevenly his frames come (`bunch`: that many ticks' at once).
func _check_guest() -> void:
	for row: Array in [[0, 1], [4, 1], [8, 1], [5, 6]]:
		var bunch: int = row[1]
		var r: Rig = _rig(HERB)
		r.delay = row[0]
		await await_frames(1)
		var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(south_of_altar(r, 6)))
		var m: NetMember = hm(r, c)
		var p: Prediction = c.s.client.prediction
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 11
		_tick(r, 60 + 2 * r.delay)
		var home: Vector2 = m.player.sim_position
		for strolls: bool in [true, false] as Array[bool]:
			m.player.teleport(home)
			c.action = null
			_tick(r, 60 + 2 * r.delay + bunch)
			var from: Vector2 = m.player.sim_position
			for t: int in 30:
				_goes(r, c, Vector2i.RIGHT, strolls, bunch)
			check_eq(m.player.strolls, strolls, "%s: the host sees him %s" % [row, "walk" if strolls else "run"])
			c.action = null
			_tick(r, 20 + 2 * r.delay + bunch)
			check_between(m.player.sim_position.x - from.x, (Config.STROLL_SPEED if strolls else Config.WALK_SPEED) / 2.0 - 0.05,
				(Config.STROLL_SPEED if strolls else Config.WALK_SPEED) / 2.0 + 0.05, "%s: half a second at the host, he %s" % [row, "walks" if strolls else "runs"])
		m.player.teleport(home)
		_tick(r, 60 + 2 * r.delay + bunch)
		var was: int = p.corrections + p.facing_corrections + p.vitals_corrections
		var walked: int = 0
		var untold: int = 0
		var way: Vector2i = Vector2i.RIGHT
		for t: int in 600:
			if t % 9 == 0:
				way = Aim.SECTOR_OFFSETS[rng.randi() % 8] if rng.randf() < 0.85 else Vector2i.ZERO
			_goes(r, c, way, (t / 7) % 2 == 0, bunch, t % 100 == 50, t % 60 > 52)
			walked += int(p.pending.size() > 0 and p.pending[-1].frame.strolls)
			if p.pending.size() > 0:
				untold += int(c.s.local.player.strolls != p.pending[-1].frame.strolls)
		c.action = null
		_tick(r, 20 + 2 * r.delay + bunch)
		check(walked > 150, "%s: he did walk (%d ticks)" % [row, walked])
		check_eq(untold, 0, "%s: his own picture walks when he does (TallGait.strolls)" % [row])
		check_eq(p.corrections + p.facing_corrections + p.vitals_corrections - was, 0, "%s: nothing to set right" % [row])
		check(c.s.local.player.sim_position.distance_to(m.player.sim_position) < 0.01, "%s: he ends where the host has him" % [row])


func _goes(r: Rig, c: Client, way: Vector2i, strolls: bool, bunch: int, dash: bool = false, holds: bool = false) -> void:
	c.action = NetBot.Action.new()
	c.action.dir = way
	c.action.strolls = strolls
	c.action.dash = dash
	c.action.interact = holds
	_tick(r)
	for u: Array in r.up:
		var due: int = u[0]
		u[0] = ceili(due / float(bunch)) * bunch


## And his picture (TallGait) walks with him, on his own screen, the host's and another guest's, however unevenly his frames come: by his speed alone it ran now and
## then, and for 0.2 s whenever he set out. `late`: how many ticks some of them are held up.
func _check_seen() -> void:
	for late: int in [0, 4, 10] as Array[int]:
		var r: Rig = _rig(HERB)
		r.delay = 3
		await await_frames(1)
		var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(south_of_altar(r, 6)))
		var w: Client = _join(r, 102, "archer", Arena.spawn_feet(south_of_altar(r, 9)))
		var m: NetMember = hm(r, c)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 5
		_tick(r, 80)
		var seen: Array[Player] = [c.s.local.player, m.player, w.s.members[m.slot].player]
		var gaits: Array[TallGait] = [TallGait.new(), TallGait.new(), TallGait.new()]
		var was: Array[Vector2] = [seen[0].sim_position, seen[1].sim_position, seen[2].sim_position]
		var ran: PackedInt32Array = [0, 0, 0]
		var walked: PackedInt32Array = [0, 0, 0]
		var last: int = 0
		for t: int in 600:  # he runs, stands, and walks for the rest
			c.action = NetBot.Action.new()
			c.action.dir = Vector2i.ZERO if t >= 50 and t < 80 else Vector2i.RIGHT if t / 100 % 2 == 0 else Vector2i.LEFT
			c.action.strolls = t >= 50
			_tick(r)
			for u: Array in r.up:
				if u.size() == 4:
					var due: int = u[0]
					last = maxi(last, due + (rng.randi_range(0, late) if rng.randf() < 0.3 else 0))
					u[0] = last
					u.append(true)
			draw_at_rig_time(r, w)
			for i: int in 3:
				gaits[i].strolls = seen[i].strolls
				gaits[i].went(seen[i].sim_position - was[i], 1.0 / 60.0, Vector2.RIGHT)
				was[i] = seen[i].sim_position
				if t >= 80:
					ran[i] += int(gaits[i].move == TallSheet.RUN)
					walked[i] += int(gaits[i].move == TallSheet.WALK)
		c.action = null
		for i: int in 3:
			check(ran[i] == 0 and walked[i] > 400, "frames up to %d ticks late: %s sees him run for %d ticks and walk for %d of 520" % [late, ["he himself", "the host", "another guest"][i], ran[i], walked[i]])


## What the host cannot be told, his own machine does not do.
func _check_told() -> void:
	for row: Array in [[Vector2i.RIGHT, false, false, true], [Vector2i.RIGHT, true, false, false], [Vector2i.RIGHT, false, true, false], [Vector2i.ZERO, false, false, false]] as Array[Array]:
		var way: Vector2i = row[0]
		var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(5, way)
		f.dash = row[1]
		f.interact = row[2]
		f.strolls = true
		check_eq(NetProtocol.told_strolls(f), row[3], "%s: told" % [row])
		var back: NetProtocol.InputFrame = NetProtocol.frame_from_code(NetProtocol.frame_code(f.dir, f.look, f.dash, f.interact, f.strolls), 5)
		check_eq(back.strolls, row[3], "%s: and heard" % [row])
