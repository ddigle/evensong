extends "res://tests/test_net_potions.gd"
## A session's player walks (Config.STROLL_SPEED) by a code of his frames (NetProtocol.STROLL_CODE): on his machine and the host's alike, with no byte more.


func run() -> Array[String]:
	await _check_guest()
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
			c.action = null
			_tick(r, 20 + 2 * r.delay + bunch)
			check_between(m.player.sim_position.x - from.x, (Config.STROLL_SPEED if strolls else Config.WALK_SPEED) / 2.0 - 0.05,
				(Config.STROLL_SPEED if strolls else Config.WALK_SPEED) / 2.0 + 0.05, "%s: half a second at the host, he %s" % [row, "walks" if strolls else "runs"])
		m.player.teleport(home)
		_tick(r, 60 + 2 * r.delay + bunch)
		var was: int = p.corrections + p.facing_corrections + p.vitals_corrections
		var walked: int = 0
		var way: Vector2i = Vector2i.RIGHT
		for t: int in 600:
			if t % 9 == 0:
				way = Aim.SECTOR_OFFSETS[rng.randi() % 8] if rng.randf() < 0.85 else Vector2i.ZERO
			_goes(r, c, way, (t / 7) % 2 == 0, bunch, t % 100 == 50, t % 60 > 52)
			walked += int(p.pending.size() > 0 and p.pending[-1].frame.strolls)
		c.action = null
		_tick(r, 20 + 2 * r.delay + bunch)
		check(walked > 150, "%s: he did walk (%d ticks)" % [row, walked])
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
