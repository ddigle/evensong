extends "res://tests/test_net_combat.gd"
## A guest with the attack held down goes after a crossbowman, who backs off: his blows meet it on the host too (HeldBlow.late). test_held_blow has the game alone.

const TICKS: int = 900


func run() -> Array[String]:
	for delay: int in [0, 3, 5] as Array[int]:
		await _check_meets(delay)
	await _check_close(4)
	for delay: int in [4, 9] as Array[int]:
		await _check_first_blow(delay)
		await _check_revives_in_fight(delay)
	return failures


## A guest's blow with the mouse on the head of one right beside him goes to that one's feet as he sees them (CloseAim), and the host has it go that way.
func _check_close(delay: int) -> void:
	var r: Rig = _rig("cleric")
	r.delay = delay
	await await_frames(1)
	r.s.local.player.teleport(r.surface.data.altar_center_px())
	var at: Vector2 = spot(r)
	var c: Client = _join(r, 101, "paladin", at)
	_tick(r, 12 + 2 * delay)
	var stands: Vector2 = at + Combat.lifted(1.0).orthogonal() * 18.0
	var h: HereticSim = (r.host.arenas[Config.MAP_SURFACE] as Arena).spawn_heretic(stands)
	h.cooldown = 1000000
	var me: Player = c.s.local.player
	var there: Player = hm(r, c).player
	var nc: NetCombat = c.s.client.combat
	me.arena_provider = func() -> Arena: return nc.arena
	var most: int = h.hp
	var began: Array[int] = []
	for t: int in 70 + 4 * delay:
		h.pos = stands
		there.vitals.hp = Config.PLAYER_HP_MAX
		var a: NetBot.Action = swing_at(stands + Combat.lifted(25.0))
		a.use_held = false
		a.use_pressed = t == 20 + 2 * delay
		c.action = a
		_tick(r)
		nc.sample(float(r.s.tick - delay), SessionClient.interp_delay_ticks())
		for p: Player in [me, there] as Array[Player]:
			if p.action_anim >= 0 and p.action_tick == 1:
				began.append(p.action_aim)
	var to: int = Combat.aim_code(stands - there.sim_position)
	check(began.size() == 2 and began.all(func(way: int) -> bool: return absi(wrapi(way - to, -128, 128)) <= 2), "his swing and the host's go to the foe's feet (%s, %d)" % [began, to])
	check(h.hp < most, "and it meets him")
	_free_rig(r)


## "싸우면서 일으키기": a guest with the attack held down gets up the one who is down beside him: the cleric with a tap of F in the middle of a blow, another with F held,
## and a blow he takes meanwhile has him begin again and strike no more for it (he hears late how far the one who is down has come).
func _check_revives_in_fight(delay: int) -> void:
	for cls: String in ["cleric", "paladin"]:
		var r: Rig = _rig("archer")
		await await_frames(1)
		r.s.local.player.teleport(r.surface.data.altar_center_px())
		var at: Vector2 = spot(r)
		var c: Client = _join(r, 101, cls, at)
		var w: Client = _join(r, 102, "miner", at + Vector2(14, 0))
		var m: NetMember = hm(r, c)
		m.player.inventory.slots[0] = ItemStack.new(&"holy_light" if cls == "cleric" else &"sword", 1, 0)
		m.inventory_dirty = true
		_tick(r, 20)
		r.delay = delay
		_tick(r, 40)
		var me: Player = c.s.local.player
		me.inventory.select(0)
		var fallen: Player = hm(r, w).player
		fallen.take_hit(Config.PLAYER_HP_MAX)
		_tick(r, 10 + 2 * delay)
		_sees(r, c)
		check_eq(fallen.vitals.life, Vitals.Life.DOWN, "setup: down")
		var up: int = -1
		var blows: int = 0
		for t: int in 620:
			if t == 150:
				m.player.take_hit(1)
			var a: NetBot.Action = swing_at(me.sim_position + Vector2(-20, 0))
			a.use_pressed = t == 0
			a.interact = t >= 8 and (cls == "paladin" or t < 14)
			c.action = a
			_tick(r)
			_sees(r, c)
			blows += int(t > 60 and me.action_anim >= 0 and me.action_tick == 0)
			if fallen.vitals.life != Vitals.Life.DOWN:
				up = t
				break
		var at_most: int = 60 + delay + (150 + Config.REVIVE_TICKS if cls == "paladin" else 0)
		check(up >= 0 and up <= at_most and blows == 0, "%d ticks each way, %s: up after %d, and %d blows meanwhile" % [delay, cls, up, blows])
		_free_rig(r)


## The others as client `c`'s own screen has them by now: where they stand and who is down (test_net_draw: the host's time as it comes over so long a wire).
func _sees(r: Rig, c: Client) -> void:
	c.s.client.clock.known = true
	c.s.client.clock.offset = float(r.s.tick - r.delay) - Interpolation.RemoteClock.now_ticks()
	c.s.client.draw_others()


## "바꾼 뒤의 첫 타": a guest clicks once with the sword he took up in the middle of the axe's work: he swings when that is over, once, here and on the host.
func _check_first_blow(delay: int) -> void:
	for at: int in [3, 20] as Array[int]:
		var r: Rig = _rig("cleric")
		await await_frames(1)
		r.s.local.player.teleport(r.surface.data.altar_center_px())
		var c: Client = _join(r, 101, "paladin", spot(r))
		var there: Player = hm(r, c).player
		there.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
		there.inventory.slots[1] = ItemStack.new(&"axe", 1, 0)
		hm(r, c).inventory_dirty = true
		_tick(r, 20)
		r.delay = delay
		_tick(r, 40)
		var me: Player = c.s.local.player
		me.inventory.select(1)
		_tick(r, 4 + 2 * delay)
		var swings: Array[int] = [0, 0]
		var landed: Array[int] = [0]
		there.action_impact.connect(func(item: StringName, _anim: int, _cell: Vector2i) -> void: landed[0] += int(item == &"sword"))
		var was: Array[bool] = [false, false]
		var began: int = -1
		for t: int in 140 + 2 * delay:
			if t == at:
				check_eq([me.action_item, me.mid_action()], [&"axe", true], "%d ticks each way: setup: at work with the axe" % delay)
				me.inventory.select(0)
			var a: NetBot.Action = swing_at(me.sim_position + Vector2(20, 0))
			a.use_held = false
			a.use_pressed = t == 0 or t == at + 1
			c.action = a
			_tick(r)
			c.action = null
			for i: int in 2:
				var p: Player = [me, there][i]
				var now: bool = p.mid_action() and p.action_item == &"sword"
				swings[i] += int(now and not was[i])
				if now and i == 0 and began < 0:
					began = t
				was[i] = now
		check_eq(swings, [1, 1] as Array[int], "%d ticks each way, %d into it: one swing, his and the host's" % [delay, at])
		check_eq(landed[0], 1, "%d ticks each way, %d into it: and it lands there" % [delay, at])
		check_eq(began, PlayerSim.action_ticks(RigData.Anim.AXE), "%d ticks each way, %d into it: when the axe is done" % [delay, at])
		_free_rig(r)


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
		late = c.s.client._behind()
		_tick(r)
		if there.action_anim >= 0 and there.action_tick == there.landing_tick():
			landed += 1
			met += int(h.hp < most)
		nc.sample(float(r.s.tick - delay), SessionClient.interp_delay_ticks())
	check(landed >= 6 and met * 10 >= landed * 8, "%d ticks each way: %d of %d met it" % [delay, met, landed])
	check(absi(late - HeldBlow.LATE_COVERED - 2 * delay) <= 1, "%d ticks each way: how late he is (%d)" % [delay, late])
	check_eq([me.held_blow.late, there.held_blow.late, r.s.local.player.held_blow.late], [0, 0, 0], "%d ticks each way: and only as he makes his frame" % delay)
	_free_rig(r)
