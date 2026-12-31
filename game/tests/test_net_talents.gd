extends "res://tests/test_net_kinds.gd"
## docs/design/gear-late.md "가" in a session: what is cut into a player's gear works on the host for whoever wears it, and a client sees it as it is. On a Wire:
## the bolt and the spit that a hat slows, at no lag and at six ticks of it, are drawn where the host has them, before, in and after his reach, and end where they
## end; a pool that dries sooner goes on the client as well, fading first; the elites a hat tells of. In the rig: a guest's sword and the host's.

const Talented := preload("res://tests/test_talents.gd")
## The most a drawn bolt may be off the host's (px): what one tick more or less at the slow speed makes, and the wire's units.
const DRAG_OFF_PX: float = 1.5


func run() -> Array[String]:
	for lag_ms: int in [0, 200] as Array[int]:
		_check_slowed(HereticSim.CROSSBOW, lag_ms, 34.0)
		_check_slowed(HereticSim.ROOT, lag_ms, 34.0)
		_check_slowed(HereticSim.CROSSBOW, lag_ms, 0.0)
	_check_newcomer_slowed()
	_check_pool_dries(0)
	_check_pool_dries(200)
	_check_told_of()
	_check_clean()
	await _check_blows()
	return failures


## A bolt flies by `aside` px from him who wears the hat (0: at him), over a link of `lag_ms`: where the client draws it is where the host had it at that tick.
func _check_slowed(kind: StringName, lag_ms: int, aside: float) -> void:
	var what: String = "%s %d ms %s" % [kind, lag_ms, "by him" if aside > 0.0 else "at him"]
	var w: Wire = wire([], lag_ms)
	if not check_eq(w.behind, lag_ms * 6 / 200, "%s: setup, so many ticks behind" % what):
		return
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
	var sub: int = NetProtocol.FoeShot.BOLT if kind == HereticSim.CROSSBOW else NetProtocol.FoeShot.SPIT
	(w.host.bolts if sub == NetProtocol.FoeShot.BOLT else w.host.spits).append(b)
	w.host.shot_events.append(NetProtocol.foe_bolt_of(b, sub))
	var was: Dictionary[int, Array] = {}
	var off: float = 0.0
	var wrong: int = 0
	var slow: int = 0
	var seen: int = 0
	var last: Vector2 = Vector2.INF
	for i: int in 300:
		w.step()
		if not b.done:
			was[w.tick] = [b.pos, b.dragged]
		var drawn: Array[BossFight.Bolt] = w.nc.arena.bolts if sub == NetProtocol.FoeShot.BOLT else w.nc.arena.spits
		var then: int = w.tick - w.behind
		if drawn.is_empty():
			if b.done and seen > 0:
				break
			continue
		seen += 1
		last = drawn[0].pos
		if check(was.has(then), "%s: drawn at tick %d, when the host has it" % [what, then]):
			var at: Vector2 = was[then][0]
			var slowly: bool = was[then][1]
			off = maxf(off, drawn[0].pos.distance_to(at))
			wrong += int(drawn[0].dragged != slowly)
			slow += int(slowly)
	note("%s: at most %.2f px off, slow for %d of %d ticks, ended %s" % [what, off, slow, seen, b.stopped_by])
	check(off <= DRAG_OFF_PX and wrong == 0, "%s: drawn where it is (%.2f px off), slow when it is (%d ticks not)" % [what, off, wrong])
	check(slow > 5 and slow < seen, "%s: slow a part of its way (%d of %d)" % [what, slow, seen])
	check_eq(b.stopped_by, "player" if aside == 0.0 else "spent", "%s: how it ended" % what)
	check(last.distance_to(b.pos) <= 4.0, "%s: and gone where it ended (%s, seen last at %s)" % [what, b.pos, last])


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
	root.sink_in = 100
	for i: int in 12:
		w.step()
	check_eq(Talents.sunk(Talents.marks(w.nc.arena, p)), [Aim.feet_cell(root.pos)] as Array[Vector2i], "under the ground: where")


## What a joiner brings is its own machine's word: a mark that is none of this build's, or on the wrong piece, goes.
func _check_clean() -> void:
	var inv: Inventory = Inventory.new()
	inv.slots[0] = Talented.piece(&"sword_t2", Talents.LEADER)
	inv.slots[1] = Talented.piece(&"sword_t2", Talents.WIDE)
	inv.slots[2] = Talented.piece(&"sword_t1", Talents.LEADER)
	inv.slots[3] = Talented.piece(&"sword_t2", Talents.LAST + 1)
	inv.wear(Talented.piece(&"armor_t2", Talents.WIDE))
	inv.wear(Talented.piece(&"hat_t2", Talents.FANGS))
	check_eq(Talents.clean(inv), 4, "four go")
	check_eq([inv.slots[0].rune, inv.slots[1].rune, inv.slots[2].rune, inv.slots[3].rune], [Talents.LEADER, 0, 0, 0], "the sword's own stays")
	check_eq(Gear.wearing(inv).map(func(s: ItemStack) -> int: return s.rune), [Talents.WIDE, 0], "and the armour's")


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
	_free_rig(r)
