extends "res://tests/test_net_skills.gd"
## A swing that knocks a crossbow's bolt out of the air (Swat) in a session, on the rig of tests/test_net_combat.gd: the host judges a guest's by its own ticks, as his
## dash; every screen is told whose it was, and the arrow falls there the way it fell on the host's.

const FAR_PX: float = 110.0
const COMES: Vector2 = Vector2.UP  # from the south, out of the dark
var _sfx: Sfx


func run() -> Array[String]:
	_sfx = add_node(Sfx.new()) as Sfx
	_sfx.open = true
	_sfx.clock_ms = 1000
	_check_wire()
	var near: PackedInt32Array = await _window(0)
	var far: PackedInt32Array = await _window(4)
	note("a guest's sword takes a bolt let go %d px off when pressed so many ticks after he saw it: %s; 4 ticks away each way: %s" % [FAR_PX, near, far])
	check(near.size() in range(10, 17) and near[-1] - near[0] == near.size() - 1, "as many ticks as played alone (%s)" % near)
	check_eq(far, PackedInt32Array(Array(near).map(func(t: int) -> int: return t - 8)), "a guest farther off has to press as much sooner as his key takes there and the bolt takes here")
	await _check_two()
	return failures


func _check_wire() -> void:
	for slot: int in Config.MAX_PLAYERS:
		var b: BossFight.Bolt = BossFight.Bolt.new()
		b.stopped_by = "struck"
		b.knocked_by = slot
		var back: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_SURFACE, [NetProtocol.foe_bolt_end_of(b, 5)] as Array[NetProtocol.ShotEvent]))
		check(back.ok and back.events[0].owner == slot and NetProtocol.FOE_BOLT_STOPS[back.events[0].why] == "struck", "whose swing it was: slot %d" % slot)
	var bad: BossFight.Bolt = BossFight.Bolt.new()
	bad.stopped_by = "wall"
	var bytes: PackedByteArray = NetProtocol.encode_shots(Config.MAP_SURFACE, [NetProtocol.foe_bolt_end_of(bad, 5)] as Array[NetProtocol.ShotEvent])
	check(NetProtocol.decode_shots(bytes).ok, "a wall")
	bytes[-1] |= 2 << NetProtocol.STRUCK_SLOT_SHIFT
	check(not NetProtocol.decode_shots(bytes).ok, "no wall has a slot")
	bytes[-1] = NetProtocol.FOE_BOLT_STOPS.find("struck") | Config.MAX_PLAYERS << NetProtocol.STRUCK_SLOT_SHIFT
	check(not NetProtocol.decode_shots(bytes).ok, "nor is there a slot past the last")


## A bolt let go at `at` on the host's map.
func _let_go(r: Rig, at: Vector2) -> BossFight.Bolt:
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var h: HereticSim = HereticSim.new()
	h.kind = HereticSim.CROSSBOW
	h.pos = at - COMES * FAR_PX
	var b: BossFight.Bolt = a._bolt_of(h, COMES)
	b.born = a.now
	b.origin = b.pos
	a.bolts.append(b)
	a.shot_events.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.BOLT))
	return b


static func _swing(p: Player) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.mouse = Combat.aim_origin(p.sim_position) - COMES * 40.0
	a.aiming = true
	a.use_pressed = true
	return a


## How many ticks after a guest `delay` ticks away saw the bolt he may press.
func _window(delay: int) -> PackedInt32Array:
	var out: PackedInt32Array = []
	var r: Rig = _rig("cleric")
	r.delay = delay
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", spot(r))
	r.s.local.player.teleport(r.surface.data.altar_center_px())
	_tick(r, delay * 2 + 6)
	var m: NetMember = hm(r, c)
	var nc: NetCombat = c.s.client.combat
	var full: int = m.player.vitals.hp
	for press: int in 40:
		m.player.vitals.hp = full
		m.player.vitals.invuln_ticks = 0
		var b: BossFight.Bolt = _let_go(r, m.player.sim_position)
		var seen: int = -1
		var mine: BossFight.Bolt = null
		_sfx.played.clear()
		for t: int in 90:
			c.action = _swing(c.s.local.player) if seen >= 0 and r.s.tick == seen + press else null
			_sfx.clock_ms += 1000
			_tick(r)
			_sfx.clock_ms += 1000  # the host's, then his
			c.s.client._draw_combat(float(r.s.tick - delay))
			if not nc.arena.bolts.is_empty():
				mine = nc.arena.bolts[0]
				seen = r.s.tick if seen < 0 else seen
		var what: String = "%d ticks away, pressed %d after he saw it" % [delay, press]
		if not check(b.done and mine != null and mine.stopped_by == b.stopped_by, "%s: it ends on his screen as on the host's (%s)" % [what, b.stopped_by]):
			break
		if b.stopped_by == "struck":
			out.append(press)
			check(m.player.vitals.hp == full, what + ": he is not hurt")
			check(mine.knocked.distance_to(b.knocked) < 0.1 and mine.pos.distance_to(b.pos) < 1.0, "%s: it falls the same way (%s, %s)" % [what, mine.knocked, b.knocked])
			check_eq(_sfx.played.get(&"swat", 0), 2, what + ": heard here and there, once each")
		else:
			check(not _sfx.played.has(&"swat"), what + ": nothing is heard of it")
	_free_rig(r)
	return out


## The host's own and a second guest's are seen on the first guest's screen, each by whose it was.
func _check_two() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var at: Vector2 = spot(r)
	var c: Client = _join(r, 101, "miner", at + Vector2(-40, 0))
	var other: Client = _join(r, 102, "herbalist", at + Vector2(40, 0))
	r.s.local.player.teleport(at)
	r.action = _select(WEAPON_SLOT)
	_tick(r, 8)
	for slot: int in [r.s.local.slot, other.s.local.slot] as Array[int]:
		var who: Player = r.s.members[slot].player
		var b: BossFight.Bolt = _let_go(r, who.sim_position)
		var told: Array[int] = []
		for t: int in 60:
			var a: NetBot.Action = _swing(who) if t == 12 else null
			if slot == r.s.local.slot:
				r.action = a
			else:
				other.action = a
			_tick(r)
			c.s.client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
			for s: NetCombat.SwattedBolt in c.s.client.combat.swatted:
				told.append(s.slot)
			c.s.client.combat.swatted.clear()
		var want: Array[int] = [slot]
		check(b.stopped_by == "struck" and told == want, "slot %d's: %s, told of %s" % [slot, b.stopped_by, told])
	# The same of a piercing arrow (Swat.meets), the host's own and a guest's: whose it was and where, and the broken bolt is not seen to fly on.
	for slot: int in [r.s.local.slot, c.s.local.slot] as Array[int]:
		var shooter: Player = r.s.members[slot].player
		var bolt: BossFight.Bolt = _let_go(r, shooter.sim_position)
		(r.host.arenas[Config.MAP_SURFACE] as Arena).skill_shot(shooter, Skills.PIERCING_ARROW, Combat.aim_code(Combat.body_point(shooter.sim_position).direction_to(bolt.pos)), 13,
			Skills.num_f(Skills.PIERCING_ARROW, "reach_px"), Skills.num_f(Skills.PIERCING_ARROW, "speed"), true, slot)
		var nc: NetCombat = c.s.client.combat
		var of_whom: Array[int] = []
		var where: Vector2 = Vector2.ZERO
		var nearest: float = INF
		var flew: int = 0
		for t: int in 60:
			_tick(r)
			nc.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
			for seen: BossFight.Bolt in nc.arena.bolts:
				flew += 1
				nearest = minf(nearest, seen.pos.distance_to(shooter.sim_position))
				check(of_whom.is_empty(), "slot %d's arrow: no bolt in the air once it is broken" % slot)
			for s: NetCombat.SwattedBolt in nc.swatted:
				of_whom.append(s.slot)
				where = s.at
			nc.swatted.clear()
		var whose: Array[int] = [slot]
		check(bolt.stopped_by == "struck" and of_whom == whose and where.distance_to(bolt.pos) < 1.0, "slot %d's arrow: %s, told of %s at %s (%s)" % [slot, bolt.stopped_by, of_whom, where, bolt.pos])
		check(flew > 0 and nearest > bolt.pos.distance_to(shooter.sim_position) - 4.0, "slot %d's arrow: the guest saw the bolt come, never nearer than where it broke (%.0f, %.0f)" % [slot, nearest, bolt.pos.distance_to(shooter.sim_position)])
		_tick(r, 20)
		nc.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
		nc.swatted.clear()
	_free_rig(r)
