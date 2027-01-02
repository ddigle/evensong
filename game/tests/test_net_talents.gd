extends "res://tests/test_net_kinds.gd"
## docs/design/gear-late.md "가" in a session: what is cut into a player's gear works on the host for whoever wears it, and a client sees it as it is. On a Wire:
## the bolt and the spit that a hat slows, at no lag and at six ticks of it, are drawn where the host has them, before, in and after his reach, and end where they
## end; a pool that dries sooner goes on the client as well, fading first; the elites a hat tells of. In the rig: a guest's sword and the host's.

const Talented := preload("res://tests/test_talents.gd")
const TestNet := preload("res://tests/test_net.gd")
## The most a drawn bolt may be off the host's (px): what one tick more or less at the slow speed makes, and the wire's units.
const DRAG_OFF_PX: float = 1.5


func run() -> Array[String]:
	for lag_ms: int in [0, 200] as Array[int]:
		_check_slowed(HereticSim.CROSSBOW, lag_ms, 34.0)
		_check_slowed(HereticSim.ROOT, lag_ms, 34.0)
		_check_slowed(HereticSim.CROSSBOW, lag_ms, 0.0)
	_check_late_word()
	_check_turned_at_the_end()
	_check_newcomer_slowed()
	_check_pool_dries(0)
	_check_pool_dries(200)
	_check_told_of()
	await _check_blows()
	await _check_counted()
	for delay: int in [0, 4] as Array[int]:
		await _check_guests_light(delay)
	return failures


## How a bolt was drawn on a Wire's client against where the host had it at that tick.
class Flight:
	extends RefCounted
	var bolt: BossFight.Bolt
	var held: int = 0  ## words sent again
	## The most it was off (px) with every word there, and while one was on its way again; the ticks it was drawn slow when it was not, or the other way.
	var off: float = 0.0
	var off_late: float = 0.0
	var wrong: int = 0
	var slow: int = 0
	var seen: int = 0
	var past: int = 0  ## drawn when the host had it no more, with every word there
	var last: Vector2 = Vector2.INF


## A bolt let go by a `kind`, that flies by `aside` px from him who wears the hat (0: at him).
func _fly(w: Wire, kind: StringName, aside: float) -> Flight:
	var f: Flight = Flight.new()
	var h: HereticSim = w.host.spawn_heretic(CombatTest.feet(Vector2i(6, 10)), kind)
	var p: Player = _player(w.host.data, h.pos + Vector2(100, aside))
	p.gear_on = true
	p.talents = Talents.new()
	p.inventory.wear(Talented.piece(&"hat_t2", Talents.SPITS))
	w.players = [p]
	w.host.stun_heretic(h, 100000)
	w.step()
	var b: BossFight.Bolt = w.host._bolt_of(h, Vector2.RIGHT)
	b.born = w.tick + 1  # let go in the next step, as an attack does
	f.bolt = b
	var sub: int = NetProtocol.FoeShot.BOLT if kind == HereticSim.CROSSBOW else NetProtocol.FoeShot.SPIT
	(w.host.bolts if sub == NetProtocol.FoeShot.BOLT else w.host.spits).append(b)
	w.host.shot_events.append(NetProtocol.foe_bolt_of(b, sub))
	var was: Dictionary[int, Array] = {}
	for i: int in 400:
		w.step()
		if not b.done:
			was[w.tick] = [b.pos, b.dragged]
		var drawn: Array[BossFight.Bolt] = w.nc.arena.bolts if sub == NetProtocol.FoeShot.BOLT else w.nc.arena.spits
		var then: int = w.tick - w.behind
		var late: bool = not w.link._reliable.is_empty()
		if drawn.is_empty():
			if b.done and not late:
				break
			continue
		f.seen += 1
		f.last = drawn[0].pos
		if not was.has(then):
			f.past += int(not late)
			continue
		var at: Vector2 = was[then][0]
		var slowly: bool = was[then][1]
		f.slow += int(slowly)
		if late and w.link.loss_percent > 0.0:
			f.off_late = maxf(f.off_late, drawn[0].pos.distance_to(at))
		else:
			f.off = maxf(f.off, drawn[0].pos.distance_to(at))
			f.wrong += int(drawn[0].dragged != slowly)
	f.held = w.link.resent
	return f


func _check_slowed(kind: StringName, lag_ms: int, aside: float) -> void:
	var what: String = "%s %d ms %s" % [kind, lag_ms, "by him" if aside > 0.0 else "at him"]
	var w: Wire = wire([], lag_ms)
	if not check_eq(w.behind, lag_ms * 6 / 200, "%s: setup, so many ticks behind" % what):
		return
	var f: Flight = _fly(w, kind, aside)
	note("%s: at most %.2f px off, slow for %d of %d ticks, ended %s" % [what, f.off, f.slow, f.seen, f.bolt.stopped_by])
	check(f.off <= DRAG_OFF_PX and f.wrong == 0 and f.past == 0, "%s: drawn where it is (%.2f px off), slow when it is (%d ticks not), %d too long" % [what, f.off, f.wrong, f.past])
	check(f.slow > 5 and f.slow < f.seen, "%s: slow a part of its way (%d of %d)" % [what, f.slow, f.seen])
	check_eq(f.bolt.stopped_by, "player" if aside == 0.0 else "spent", "%s: how it ended" % what)
	check(f.last.distance_to(f.bolt.pos) <= 4.0, "%s: and gone where it ended (%s, seen last at %s)" % [what, f.bolt.pos, f.last])


## Over a link that loses three words in ten the word that it goes slowly comes when the client has flown it on, against the wall behind him even: from then on it is
## where it is again.
func _check_late_word() -> void:
	for wall: bool in [false, true]:
		var most: float = 0.0
		var held: int = 0
		for p_seed: int in 40:
			var kind: StringName = HereticSim.CROSSBOW if p_seed % 2 == 0 else HereticSim.ROOT
			var walls: Array[Vector2i] = []
			if wall:
				walls = [Vector2i(12, 9), Vector2i(12, 10)]
			var f: Flight = _fly(wire(walls, 100, 30.0, p_seed + 1), kind, 34.0)
			var what: String = "%s, seed %d%s" % [kind, p_seed, ", a wall" if wall else ""]
			held += int(f.held > 0)
			most = maxf(most, f.off_late)
			check_eq(f.bolt.stopped_by, "wall" if wall else "spent", "%s: setup, how it ended" % what)
			check(f.off <= DRAG_OFF_PX and f.wrong == 0 and f.past == 0, "%s: %.2f px off with every word there, %d ticks not as slow, %d too long" % [what, f.off, f.wrong, f.past])
		check(held > 20 and most > 5.0, "setup: words came late (%d of 40), and it was seen elsewhere till then (%.1f px)" % [held, most])
		note("late words%s: %d of 40, at most %.1f px off till they came" % [", a wall" if wall else "", held, most])


## The word comes in the very tick in which the client has flown it into the wall and not yet let it go: it goes on, and as far as its range is from where it was let go.
func _check_turned_at_the_end() -> void:
	var w: Wire = wire([Vector2i(12, 9), Vector2i(12, 10)] as Array[Vector2i])
	var h: HereticSim = w.host.spawn_heretic(CombatTest.feet(Vector2i(6, 10)), HereticSim.CROSSBOW)
	var b: BossFight.Bolt = w.host._bolt_of(h, Vector2.RIGHT)
	b.born = 1
	var tr: NetCombat.FoeShotTrack = NetCombat.FoeShotTrack.new()
	tr.setup(NetProtocol.decode_shots(NetProtocol.encode_shots(w.host.map_id, [NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.BOLT)])).events[0])
	var full: int = tr.sim.left
	var t: int = 0
	while not tr.sim.done and t < 200:
		t += 1
		tr.fly(t, w.nc.arena)
	check(tr.sim.done and tr.sim.stopped_by == "wall" and t > 6, "setup: flown into the wall (tick %d, %s)" % [t, tr.sim.stopped_by])
	b.turned = t - 3
	b.turned_at = tr.path[t - 5]
	b.dragged = true
	tr.turn(NetProtocol.decode_shots(NetProtocol.encode_shots(w.host.map_id, [NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.BOLT)])).events[0])
	check(tr.sim.left < full - 5, "what it has flown is off its range (%d of %d ticks left)" % [tr.sim.left, full])
	check(tr.fly(t, w.nc.arena) and tr.bolt.dragged and tr.bolt.pos.x < tr.path[tr.path.size() - 1].x, "in the air again, slow")


## Who comes while it goes slowly is told where it is and that it does.
func _check_newcomer_slowed() -> void:
	var w: Wire = wire()
	var h: HereticSim = w.host.spawn_heretic(CombatTest.feet(Vector2i(6, 10)), HereticSim.CROSSBOW)
	var p: Player = _player(w.host.data, h.pos + Vector2(100, 34))
	p.gear_on = true
	p.talents = Talents.new()
	p.inventory.wear(Talented.piece(&"hat_t2", Talents.SPITS))
	w.players = [p]
	w.host.stun_heretic(h, 100000)
	w.step()
	var b: BossFight.Bolt = w.host._bolt_of(h, Vector2.RIGHT)
	w.host.bolts.append(b)
	for i: int in 200:
		w.step()
		if b.dragged and w.host.now > b.turned + 4:
			break
	var late: NetCombat = NetCombat.new()
	late.reset(w.host.map_id, w.host.data)
	late.on_shots(NetProtocol.decode_shots(NetProtocol.encode_shots(w.host.map_id, w.host.foe_snapshot_events(w.tick))))
	late.sample(w.fresh(), SessionClient.interp_delay_ticks())
	check(b.dragged and late.arena.bolts.size() == 1 and late.arena.bolts[0].dragged and late.arena.bolts[0].pos.distance_to(b.pos) <= WIRE_PX,
		"a newcomer has it where it is, slow (%s, %s)" % [b.pos, late.arena.bolts.map(func(o: BossFight.Bolt) -> Vector2: return o.pos)])


func _check_pool_dries(lag_ms: int) -> void:
	var w: Wire = wire([], lag_ms)
	var at: Vector2 = CombatTest.feet(Vector2i(10, 10))
	var p: Player = _player(w.host.data, at)
	p.gear_on = true
	p.talents = Talents.new()
	p.inventory.wear(Talented.piece(&"armor_t2", Talents.WIDE))
	w.players = [p]
	w.step()
	w.host.add_pool(at, 22.0, 200, 30, 1)
	var gone: int = -1
	var there: int = -1
	var faded: int = 0
	var from: int = w.tick
	for i: int in 260:
		w.step()
		if gone < 0 and w.host.pools.is_empty():
			gone = w.tick
		if there < 0 and w.tick > from + w.behind + 1 and w.nc.arena.pools.is_empty():
			there = w.tick
			check(w.nc.arena.data.pools.is_empty(), "%d ms: nor does its map say that one lies there" % lag_ms)
		elif there < 0 and not w.nc.arena.pools.is_empty():
			faded += int(w.nc.arena.pools[0].ticks - w.nc.arena.pools[0].age < HereticKindsView.POOL_FADE_TICKS)
	check(gone > 0 and gone - from < 150, "%d ms: setup, it dried in %d ticks of 200" % [lag_ms, gone - from])
	check_eq(there, gone + w.behind, "%d ms: gone on the client as it is on the host" % lag_ms)
	check(faded >= HereticKindsView.POOL_FADE_TICKS / 3, "%d ms: and it was seen to fade (%d ticks)" % [lag_ms, faded])


## A client's hat tells him of the elites of the mirror; one under the ground is so there as well.
func _check_told_of() -> void:
	var w: Wire = wire()
	var p: Player = _player(w.host.data, CombatTest.feet(Vector2i(10, 10)))
	p.gear_on = true
	p.talents = Talents.new()
	p.inventory.wear(Talented.piece(&"hat_t2", Talents.HIDDEN))
	w.players = [p]
	var root: HereticSim = w.host.spawn_heretic(CombatTest.feet(Vector2i(24, 10)), HereticSim.ROOT, true)
	w.host.spawn_heretic(CombatTest.feet(Vector2i(22, 12)), HereticSim.HOUND)
	for i: int in 12:
		w.step()
	var told: Array[HereticSim] = Talents.marks(w.nc.arena, p)
	check(told.size() == 1 and told[0].id == root.id and Talents.sunk(told).is_empty(), "the elite, not the other (%d)" % told.size())
	root.trick = true
	root.attack_at = root.pos
	root.sink_in = roundi(root.trick_num("sink"))
	for i: int in 12:
		w.step()
	check_eq(Talents.sunk(Talents.marks(w.nc.arena, p)), [Aim.feet_cell(root.pos)] as Array[Vector2i], "under the ground: where")


## What a joiner brings is its own machine's word: a mark that is none of this build's, or on the wrong piece, does nothing here and stays on it (another build
## may know it, and the character goes home with what the host says it has).
func _check_brought(r: Rig) -> void:
	var c: CharacterSave.Sheet = TestNet.rich_sheet(CLERIC)
	var marked: Array[ItemStack] = [Talented.piece(&"sword_t2", Talents.LEADER), Talented.piece(&"sword_t2", Talents.WIDE), Talented.piece(&"sword_t1", Talents.LEADER),
		Talented.piece(&"sword_t2", Talents.LAST + 1)]
	for i: int in marked.size():
		c.stacks[i] = marked[i]
	r.host.on_sheet(103, NetProtocol.encode_sheet(c))
	r.host.on_hello(103, NetProtocol.encode_hello(NetProtocol.class_index(CLERIC)))
	var m: NetMember = member_of_peer(r, 103)
	if not check(m != null, "setup: she is in"):
		return
	var has: Array[ItemStack] = m.player.inventory.slots.slice(0, marked.size())
	check_eq(has.map(func(s: ItemStack) -> int: return s.rune), marked.map(func(s: ItemStack) -> int: return s.rune), "every mark stays")
	check_eq(has.map(func(s: ItemStack) -> int: return Talents.working(s)), [Talents.LEADER, 0, 0, 0], "the sword's own works")


## A blow of a guest's marked sword, and of the host's own, does on the host what it does alone.
func _check_blows() -> void:
	var r: Rig = _rig(PALADIN)
	await await_frames(1)
	var f: Vector2 = spot(r)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var guest: Client = _join(r, 101, ARCHER, f + Vector2(-200, 0))
	var pal: Client = _join(r, 102, PALADIN, f)
	r.s.local.player.teleport(f + Vector2(0, 60))
	check(r.s.members.values().all(func(m: NetMember) -> bool: return m.player.talents != null), "everybody's gear works")
	for marked: bool in [false, true]:
		var m: NetMember = hm(r, pal)
		m.player.inventory.slots[WEAPON_SLOT] = Talented.piece(&"sword_t2", Talents.LEADER if marked else Talents.NONE)
		m.inventory_dirty = true
		pal.action = _select(WEAPON_SLOT)
		_tick(r, 40)
		pal.action = idle_for(pal.s.local.player)
		a.heretics.clear()
		var struck: HereticSim = a.spawn_heretic(m.player.sim_position + Vector2(16, 0), HereticSim.KNIFE)
		var by: HereticSim = a.spawn_heretic(m.player.sim_position + Vector2(30, 14), HereticSim.KNIFE)
		struck.hp = 1
		by.hp = by.max_hp()
		pal.action = swing_at(struck.pos)
		var t: int = tick_until(r, func() -> bool: return not struck.alive(), 90)
		check(t < 90, "setup: his sword fells one")
		check(by.cowed == marked and (by.stunned() or not marked), "%s: the other cowers: %s" % ["marked" if marked else "plain", by.cowed])
		pal.action = idle_for(pal.s.local.player)
		_tick(r, 30)
	check(guest.s.active, "the other guest is there still")
	_check_brought(r)
	_free_rig(r)


## An elite counts for each who fought it, on his own machine: the host's player at once, a guest as the word comes, and nobody else.
func _check_counted() -> void:
	var r: Rig = _rig(PALADIN)
	r.delay = 3
	await await_frames(1)
	var f: Vector2 = spot(r)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var c: CharacterSave.Sheet = TestNet.rich_sheet(CLERIC)
	c.talents.felled = {HereticSim.HOUND: 2}
	r.host.on_sheet(103, NetProtocol.encode_sheet(c))
	var archer: Client = _join(r, 101, ARCHER, f + Vector2(-60, 0))
	var brought: Client = _join(r, 103, CLERIC, f)
	var gone: Client = _join(r, 104, ARCHER, f + Vector2(0, 40))
	var heard: Dictionary[int, Array] = {101: [], 103: [], 104: []}
	for g: Client in [archer, brought, gone] as Array[Client]:
		g.s.elite_counted.connect(func(kind: StringName) -> void: heard[g.peer].append(kind))
	var her: Player = hm(r, brought).player
	var own: Player = r.s.local.player
	check(her.talents.felled == ({HereticSim.HOUND: 2} as Dictionary[StringName, int]) and not her.talents.open(Talents.LEADER), "the host knows what her character brought (%s)" % her.talents.felled)
	var fell: Callable = func(kind: StringName, elite: bool, by: Array[Player]) -> void:
		var h: HereticSim = a.spawn_heretic(f + Vector2(80, 0), kind, elite)
		for p: Player in by:
			a.hit_heretic(h, 1, p.get_instance_id())
		a.hit_heretic(h, 9999, by[0].get_instance_id())
		check(not h.alive(), "setup: it fell")
		_tick(r)
	fell.call(HereticSim.HOUND, true, [her, own] as Array[Player])
	check(own.talents.felled == ({HereticSim.HOUND: 1} as Dictionary[StringName, int]) and her.talents.open(Talents.LEADER), "the host's own, and hers is open now")
	check_eq(own.talents.news, [HereticSim.HOUND] as Array[StringName], "his is left for his own game to say (Main._watch_talents)")
	check_eq(heard[103], [], "not yet there")
	_tick(r, r.delay)
	check_eq([heard[103], heard[101]], [[HereticSim.HOUND], []], "she hears of it once, he who did not fight it never")
	fell.call(HereticSim.HOUND, false, [her] as Array[Player])
	fell.call(HereticSim.CROSSBOW, true, [her] as Array[Player])
	fell.call(HereticSim.ROOT, true, [hm(r, archer).player] as Array[Player])
	_tick(r, r.delay + 2)
	check_eq([heard[103], heard[101]], [[HereticSim.HOUND], [HereticSim.ROOT]], "an ordinary one, and a kind without talents: no word")
	# who left before it fell
	var late: HereticSim = a.spawn_heretic(f + Vector2(80, 0), HereticSim.BLOATED, true)
	a.hit_heretic(late, 1, hm(r, gone).player.get_instance_id())
	r.host.on_peer_disconnected(104)
	r.clients.erase(gone)
	a.hit_heretic(late, 9999, her.get_instance_id())
	_tick(r, r.delay + 2)
	check_eq([heard[103], heard[104]], [[HereticSim.HOUND, HereticSim.BLOATED], []], "one of two has left: the other's counts")
	var bad: int = archer.s.bad_messages
	for bytes: PackedByteArray in [PackedByteArray(), PackedByteArray([Talents.KINDS.size()]), PackedByteArray([0, 0])] as Array[PackedByteArray]:
		archer.s.client.on_your_elite(bytes)
	check(archer.s.bad_messages == bad + 3 and heard[101].size() == 1, "another size or kind: dropped")
	_free_rig(r)


## The light before a guest's hand (TalentLight) is his own machine's count of what the host holds: with `delay` ticks each way no tick of it is left that would
## not bite when his frame gets there, and it goes with the blow that met somebody, or with the arrow, once.
func _check_guests_light(delay: int) -> void:
	var label: String = "%d ticks away" % delay
	var r: Rig = _rig(PALADIN)
	r.delay = delay
	await await_frames(1)
	var f: Vector2 = spot(r)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	r.s.local.player.teleport(f + Vector2(0, 90))
	var pal: Client = _join(r, 101, PALADIN, f)
	var archer: Client = _join(r, 102, ARCHER, f + Vector2(-60, 0))
	for c: Client in [pal, archer] as Array[Client]:
		var m: NetMember = hm(r, c)
		m.player.inventory.slots[WEAPON_SLOT] = Talented.piece(&"sword_t2" if c == pal else &"bow_t2", Talents.FANGS)
		m.inventory_dirty = true
		c.s.local.player.talents = Talents.new()
		c.s.local.player.gear_on = true
	_seen_for(r, 20)
	var me: Player = pal.s.local.player
	var light: TalentLight = me.talent_light
	check_eq(Talents.working(me.inventory.selected_stack()), Talents.FANGS, "setup: it is in his hand")
	for walking: bool in [false, true]:
		_slips(r, pal)
		check_eq(archer.s.local.player.talents.slipped, 0, label + ": it is not the other guest's")
		var held: Dictionary[int, int] = {}
		var shown: Dictionary[int, int] = {}
		for i: int in Config.TALENT_SLIP_TICKS + 2 * delay + 10:
			pal.action = idle_for(me)
			pal.action.dir = Vector2i(0, 1 if i / 20 % 2 == 0 else -1) if walking else Vector2i.ZERO
			_seen_for(r, 1)
			held[r.s.tick] = hm(r, pal).player.talents.slipped
			shown[r.s.tick] = light.hand
		var most: int = 0
		var off: int = 0
		for t: int in shown:
			if not held.has(t + delay - 1) or shown[t] == 0:
				continue
			most = maxi(most, shown[t])
			off = maxi(off, held[t + delay - 1] - shown[t])
			if held[t + delay - 1] < shown[t]:
				check(false, "%s, tick %d: %d ticks shown, %d there when it comes" % [label, t, shown[t], held[t + delay - 1]])
				break
		check(most > Config.TALENT_SLIP_TICKS - 2 * delay - 16 and off <= 5, "%s, walking %s: seen (%d at most), and at most %d ticks short of it" % [label, walking, most, off])
		check(light.hand == 0 and me.talents.bitten == 0 and not light.visible, label + ": it goes out by itself")
	# A swing in the air leaves it, the one that meets somebody takes it.
	_slips(r, pal)
	_swings_at(r, pal, me.sim_position + Vector2(20, 0))
	check(light.hand > 0 and me.talents.bitten == 0, label + ": a swing in the air leaves it")
	_slips(r, pal)
	var h: HereticSim = _foe_by(r, a, pal)
	_swings_at(r, pal, h.pos)
	check(h.by_talent and hm(r, pal).player.talents.slipped == 0, "setup: the host's blow bit")
	for c: Client in [pal, archer] as Array[Client]:
		_seen_for(r, 1)
		var seen: HereticSim = _as_seen(c, h)
		check(seen != null and seen.stunned() and seen.by_talent, "%s: a guest sees what holds it, so he hears it too (%s)" % [label, c.s.local.class_id])
	_seen_for(r, h.stun_ticks + 2 * delay + 20)
	a.stun_heretic(h, 60)
	_seen_for(r, 2 * delay + 12)
	var plain: HereticSim = _as_seen(pal, h)
	check(h.stunned() and plain != null and plain.stunned() and not plain.by_talent, label + ": stunned by a skill, it is not a talent's")
	_seen_for(r, h.stun_ticks + 1)
	check(me.talents.bitten == 1 and light.hand == 0, "%s: and it went with the blow (%d, %d left)" % [label, me.talents.bitten, light.hand])
	_swings_at(r, pal, h.pos)
	check_eq(me.talents.bitten, 1, label + ": the next one has none")
	# The last moment: the blow comes down in time and is seen to have met him after the light is out; and one that comes down after it.
	for late: bool in [false, true]:
		_slips(r, pal)
		h = _foe_by(r, a, pal)
		var bit: int = me.talents.bitten
		var impact: int = Player.impact_tick_of(&"sword_t2", RigData.Anim.SWORD)
		tick_until_shown(r, light, impact + (-6 if late else 4))  # it comes down two ticks after the action's own count of it
		_swings_at(r, pal, h.pos)
		check(h.alive() and h.hp < h.max_hp(), "setup: his blow met it")
		check(h.by_talent == not late and me.talents.bitten - bit == int(not late), "%s, late %s: the host bit %s, his light flew off %d times" % [label, late, h.by_talent, me.talents.bitten - bit])
	# A dash while a foe winds up at him, out of its way: nothing passed through him, and his light is there all the same.
	tick_until_shown(r, light, 0)
	var near_misses: int = a.stat("near_misses")
	_dodges(r, a, pal)
	check(a.stat("near_misses") == near_misses and a.stat("talent_slipped") == 1, "%s: setup: no blow reached him (%d)" % [label, a.stat("talent_slipped")])
	check(light.hand > 0 and me.talents.slipped > 0, "%s: his own machine knows (%d)" % [label, light.hand])
	check_eq(archer.s.local.player.talents.slipped, 0, label + ": and only his")
	h = _foe_by(r, a, pal)
	_swings_at(r, pal, h.pos)
	check(h.by_talent and hm(r, pal).player.talents.slipped == 0 and light.hand == 0, label + ": his next blow bites")
	# A line that is not even: the most of the last few counts, and the oldest is forgotten. And where he is on no map, there is none.
	var cl: SessionClient = pal.s.client
	cl._leads.clear()
	for i: int in SessionClient.LEADS + 1:
		cl._made = {1000 + i: 500}
		cl._tell_lead(500 + (9 if i == 0 else 4 if i == 1 else 2), 1000 + i)
		check_eq(cl._lead, 9 if i < SessionClient.LEADS else 4, label + ": by the slowest of the last few")
	_slips(r, pal)
	var here: NetCombat = cl.combat
	check(me.talents.slipped > 0, "setup: he has it")
	cl.combat = null
	cl._count_slip(me, null)
	cl.combat = here
	check_eq(me.talents.slipped, 0, label + ": between two maps he has none")
	cl._count_slip(me, null)
	var known: Array[int] = cl._leads.duplicate()
	cl._leads.clear()
	check(me.talents.slipped > 0, "setup: back on it he has")
	cl._count_slip(me, null)
	check_eq(me.talents.slipped, 0, label + ": nor before the host has told of anything he did")
	cl._leads = known
	here.slipped_at = -1
	# A heavier blow of his on the same foe does not hide the one that bit.
	here.bit_slip = -1
	here._own_blows.clear()
	for heavy: bool in [false, true]:
		var o: NetCombat.OwnBlow = NetCombat.OwnBlow.new(700.0, me.sim_position, 20.0, HereticSim.Struck.CAST if heavy else HereticSim.Struck.BY_HAND)
		o.slip = -1 if heavy else 650
		here._own_blows.append(o)
	check(here._own_blow(me.sim_position, 699, 701) != null and here.bit_slip == 650, label + ": it is seen beside a heavier one")
	here._own_blows.clear()
	here.bit_slip = -1
	# The archer's goes as the arrow is let go, whoever it meets.
	var her: Player = archer.s.local.player
	_slips(r, archer)
	check(her.talent_light.hand > 0 and light.hand == 0, label + ": the archer's is hers")
	_swings_at(r, archer, her.sim_position + Vector2(0, -60))
	check(her.talents.bitten == 1 and her.talent_light.hand == 0 and hm(r, archer).player.talents.slipped == 0, "%s: an arrow takes it along (%d, %d left, %d on the host)" % [label, her.talents.bitten, her.talent_light.hand, hm(r, archer).player.talents.slipped])
	_free_rig(r)


## `n` ticks of the session, each guest's picture and his light with them.
func _seen_for(r: Rig, n: int) -> void:
	for i: int in n:
		_tick(r)
		for c: Client in r.clients:
			c.s.client.combat.sample(float(r.s.tick - r.delay), SessionClient.interp_delay_ticks())
			if c.s.local.player.talents != null:
				c.s.local.player.talent_light.step(c.s.local.player)


## Heretic `h` as guest `c` has it drawn (null: not at all).
static func _as_seen(c: Client, h: HereticSim) -> HereticSim:
	for s: HereticSim in c.s.client.combat.arena.heretics:
		if s.id == h.id:
			return s
	return null


## Guest `c` dashes, and a blow passes through him on the host; until he has heard of it.
func _slips(r: Rig, c: Client) -> void:
	var p: Player = hm(r, c).player
	c.action = NetBot.Action.new()
	c.action.dir = Vector2i(1, 0)
	c.action.dash = true
	for i: int in 2 * r.delay + 12:
		_seen_for(r, 1)
		if p.vitals.dashing():
			break
	check(p.take_hit(1, true) == 0 and r.host.arenas[Config.MAP_SURFACE].near_miss(p) and p.talents.slipped > 0, "setup: it passed through him")
	c.action = idle_for(c.s.local.player)
	_seen_for(r, r.delay + 2)
	while c.s.local.player.vitals.dashing():
		_seen_for(r, 1)


## Guest `c` dashes while a foe far from him winds up at him; until he has heard of it.
func _dodges(r: Rig, a: Arena, c: Client) -> void:
	var p: Player = hm(r, c).player
	a.heretics.clear()
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(-70, 0), HereticSim.CROSSBOW)
	c.action = NetBot.Action.new()
	c.action.dir = Vector2i(1, 0)
	c.action.dash = true
	for i: int in 2 * r.delay + 12:
		h.has_target = true
		h.target_id = p.get_instance_id()
		h.state = HereticSim.State.ATTACK
		h.state_ticks = 0
		_seen_for(r, 1)
		if p.vitals.dashing():
			break
	a.heretics.clear()
	c.action = idle_for(c.s.local.player)
	_seen_for(r, r.delay + 2)
	while c.s.local.player.vitals.dashing():
		_seen_for(r, 1)


## One swing of guest `c` (or his arrow) at `at`, until what it did is seen on his machine.
func _swings_at(r: Rig, c: Client, at: Vector2) -> void:
	c.action = swing_at(at)
	_seen_for(r, 2)
	c.action = idle_for(c.s.local.player)
	_seen_for(r, 40 + 2 * r.delay)


## A foe that stands beside guest `c`.
func _foe_by(r: Rig, a: Arena, c: Client) -> HereticSim:
	a.heretics.clear()
	var h: HereticSim = a.spawn_heretic(hm(r, c).player.sim_position + Vector2(16, 0), HereticSim.BLOATED)
	h.hp = h.max_hp()
	h.cooldown = 100000  # and does nothing
	_seen_for(r, 1)
	return h


func tick_until_shown(r: Rig, light: TalentLight, left: int) -> void:
	for i: int in Config.TALENT_SLIP_TICKS:
		if light.hand <= left:
			return
		_seen_for(r, 1)
