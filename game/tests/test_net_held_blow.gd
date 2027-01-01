extends "res://tests/test_net_combat.gd"
## A guest with the attack held down goes after a crossbowman, who backs off: his blows meet it on the host too (HeldBlow.late). test_held_blow has the game alone.

const TICKS: int = 900


func run() -> Array[String]:
	for delay: int in [0, 3, 5] as Array[int]:
		await _check_meets(delay)
	return failures


func _check_meets(delay: int) -> void:
	var r: Rig = _rig("cleric")
	r.delay = delay
	await await_frames(1)
	r.s.local.player.teleport(r.surface.data.altar_center_px())
	var at: Vector2 = spot(r)
	var c: Client = _join(r, 101, "paladin", at)
	_tick(r, 12 + 2 * delay)
	var h: HereticSim = (r.host.arenas[Config.MAP_SURFACE] as Arena).spawn_heretic(at + Vector2(70, 0), HereticSim.CROSSBOW)
	var most: int = h.hp
	_tick(r, 12 + 2 * delay)
	var me: Player = c.s.local.player
	var there: Player = hm(r, c).player
	var nc: NetCombat = c.s.client.combat
	me.arena_provider = func() -> Arena: return nc.arena  # as Main.arena_here has it
	var landed: int = 0
	var met: int = 0
	var late: int = 0
	for t: int in TICKS:
		there.vitals.hp = Config.PLAYER_HP_MAX
		h.hp = most
		var foe: Vector2 = nc.arena.heretics[0].pos if not nc.arena.heretics.is_empty() else h.pos
		var way: Vector2 = foe - me.sim_position
		var a: NetBot.Action = swing_at(Combat.body_centre(foe))
		a.dir = Vector2i(signi(roundi(way.x / 8.0)), signi(roundi(way.y / 8.0)))
		c.action = a
		late = maxi(late, c.s.client._behind())
		_tick(r)
		if there.action_anim >= 0 and there.action_tick == there.landing_tick():
			landed += 1
			met += int(h.hp < most)
		nc.sample(float(r.s.tick - delay), SessionClient.interp_delay_ticks())
	check(landed >= 6 and met * 10 >= landed * 8, "%d ticks each way: %d of %d met it" % [delay, met, landed])
	check(absi(late - HeldBlow.LATE_COVERED - 2 * delay) <= 1, "%d ticks each way: how late he is (%d)" % [delay, late])
	check_eq([me.held_blow.late, there.held_blow.late, r.s.local.player.held_blow.late], [0, 0, 0], "%d ticks each way: and only as he makes his frame" % delay)
	_free_rig(r)
