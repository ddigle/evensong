extends "res://tests/test_net_skills.gd"
## docs/design/combat.md, the choice skills (key 3) in a session, on the rig of tests/test_net_combat.gd (one process, the host's messages captured): how the
## classes' pages open them (_check_doors), and with the host's --test-choice, which opens them all, what each does. A page that has opened none:
## tests/test_net_skills.gd (_check_choose_refused).


func run() -> Array[String]:
	await _check_doors()
	await _check_door_late()
	rig_choice = true
	_check_ways()
	await _check_chosen()
	await _check_choose()
	await _check_first_choice()
	await _check_sword()
	await _check_late()
	await _check_raise()
	await _check_marks()
	await _check_left()
	for cls: String in Config.CHOICE_SKILLS:
		await _check_class(cls)
	await _check_dungeon()
	return failures


static func choice_of(p: Player) -> StringName:
	return p.skills.choice


## Client `c`'s mirror casts now.
static func mirrored(c: Client) -> Array[ChoiceCasts.Cast]:
	return c.s.client.combat.arena.casts.list


## Whether client `c` has the host's word of a cast: until then it shows its own (NetCombat._stays).
static func told_of(c: Client) -> bool:
	return c.s.client.combat.casts_on.values().any(func(ct: NetCombat.CastTrack) -> bool: return ct.told)


## Ticks the rig `n` times, every client drawing after each.
func watch(r: Rig, n: int) -> void:
	for i: int in n:
		_tick(r)
		draw_all(r)


## A cast goes the same way on the client whichever way that is.
func _check_ways() -> void:
	for i: int in 16:
		var c: ChoiceCasts.Cast = ChoiceCasts.Cast.new()
		c.skill = Skills.SPIRIT_HERD
		c.dir = Vector2.from_angle(TAU * i / 16.0 + 0.1)
		c.spots = [Vector2(100, 100)]
		var sent: PackedByteArray = NetProtocol.encode_shots(Config.MAP_SURFACE, [ChoiceCasts.event(c, 0, 50)] as Array[NetProtocol.ShotEvent])
		var back: ChoiceCasts.Cast = ChoiceCasts.shown(NetProtocol.decode_shots(sent).events[0])
		check(back.dir.distance_to(c.dir) < 0.001, "way %d of 16: %s, there %s" % [i, c.dir, back.dir])


## What NetSession.choices_opened said on `on`, each as [from, to].
static func told_on(on: NetSession) -> Array:
	var told: Array = []
	on.choices_opened.connect(func(from: int, to: int) -> void: told.append([from, to]))
	return told


## ● R113, R124: as a class's page fills in the host's world, its members' key 3 opens on the host, on its copy of them and on their own machines at once, by the
## rule of a lone game: at three rows the first skill, kept as chosen and told of, at five the second to choose. Another class's rows open nothing.
func _check_doors() -> void:
	var r: Rig = _rig(MINER)
	r.delay = 2
	await await_frames(1)
	var lit: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var c: Client = _join(r, 101, PALADIN, lit)
	var twin: Client = _join(r, 102, PALADIN, lit + Vector2(20, 0))
	_tick(r, Config.COLLECTION_LOOK_TICKS + 8)
	var col: Collection = r.host.collection()
	var cell: int = Config.CLASSES.find(PALADIN)
	var told: Array = told_on(c.s)
	var twin_told: Array = told_on(twin.s)
	var host_told: Array = told_on(r.s)
	var rows: PackedInt32Array = Collection.page_rows(PALADIN)
	check(not r.s.choice_on and not c.s.choice_on, "setup: no --test-choice")
	for n: int in range(1, 6):
		col.register(Collection.id_at(rows[n - 1]))
		_tick(r, 2 * r.delay + 4)
		var want: Array = [int(n >= 3) + int(n >= 5), Skills.BULWARK if n >= 3 else &"", "" if n >= 3 else Skills.WHY_SHUT]
		for p: Player in [hm(r, c).player, c.s.local.player, hm(r, twin).player, twin.s.local.player] as Array[Player]:
			check_eq([p.skills.door, p.skills.choice, Skills.refusal(p, Skills.Slot.CHOICE)], want, "%d rows: how many are open, what key 3 is, why not" % n)
		check_eq([col.chosen_at(cell), c.s.client.collection.chosen_at(cell)], [int(n >= 3), int(n >= 3)], "%d rows: kept as chosen here and there" % n)
		check(told == ([] if n < 3 else [[0, 1]] if n < 5 else [[0, 1], [1, 2]]) and twin_told == told, "%d rows: told once of each (%s, %s)" % [n, told, twin_told])
	check(r.s.local.player.skills.door == 0 and r.s.local.player.skills.choice.is_empty() and host_told.is_empty(), "the miner's stays shut")
	# Used, and changed, as one pleases.
	watch(r, 4)
	press(r, null, c, key_at(Skills.Slot.CHOICE, lit + Vector2(0, 40)))
	check(tick_until(r, func() -> bool:
		draw_all(r)
		return not mirrored(twin).is_empty(), 90) < 90 and mirrored(twin)[0].skill == Skills.BULWARK, "key 3 plays it, and the other sees it")
	twin.s.queue_op(Main.choose_request(2))
	_tick(r, 2 * r.delay + 6)
	check_eq([choice_of(hm(r, twin).player), choice_of(twin.s.local.player), choice_of(c.s.local.player), col.chosen_at(cell)], [Skills.JUDGEMENT, Skills.JUDGEMENT, Skills.JUDGEMENT, 2],
		"the second chosen: the class's in this world, so his fellow's too")
	# The host's own.
	col.put_test_page(MINER, 5)
	_tick(r, 2)
	check_eq([r.s.local.player.skills.door, r.s.local.player.skills.choice, col.chosen_at(Config.CLASSES.find(MINER)), host_told], [2, Skills.UPHEAVAL, 1, [[0, 2]]],
		"the host's own page, all at once: both open, the first on his key 3, told of both")
	check(told.size() == 2 and twin_told.size() == 2, "which is no news to the paladins")
	_free_rig(r)


## Who comes to a world whose page is full: his key 3 is open as he arrives. Where nobody of his class has had it he is told; where one has, it is what he chose.
func _check_door_late() -> void:
	var r: Rig = _rig(MINER)
	r.delay = 2
	await await_frames(1)
	var col: Collection = r.host.collection()
	col.put_test_page(ARCHER)
	col.put_test_page(PALADIN)
	col.choose(Config.CLASSES.find(PALADIN), 2)
	_tick(r, 4)
	check_eq(col.chosen_at(Config.CLASSES.find(ARCHER)), 0, "no archer has come: nothing chosen for one")
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	for row: Array in [[ARCHER, Skills.SPIRIT_HERD, 1, [[0, 2]]], [PALADIN, Skills.JUDGEMENT, 2, []]]:
		var cls: String = row[0]
		var c: Client = _join(r, 101 + r.clients.size(), cls, base + Vector2(-30 * r.clients.size(), 0))
		var told: Array = told_on(c.s)
		_tick(r, 2 * r.delay + 4)
		check_eq([c.s.local.player.skills.door, choice_of(c.s.local.player), choice_of(hm(r, c).player)], [2, row[1], row[1]], "%s: open as he comes" % cls)
		_tick(r, Config.COLLECTION_LOOK_TICKS + 2 * r.delay + 2)
		check_eq([choice_of(c.s.local.player), col.chosen_at(Config.CLASSES.find(cls)), told], [row[1], row[2], row[3]], "%s: kept, and told of if it was nobody's" % cls)
	_free_rig(r)


## The welcome says every choice skill is open, and everyone's key 3 is what his class chose in the host's world, or else the class's first.
func _check_chosen() -> void:
	var r: Rig = _rig(MINER)
	await await_frames(1)
	check(r.s.choice_on and choice_of(r.s.local.player) == Skills.UPHEAVAL, "the host's own key 3: the miner's first (%s)" % choice_of(r.s.local.player))
	var col: Collection = r.host.collection()
	check(col.choose(Config.CLASSES.find(PALADIN), 2), "setup: the world's paladin chose the judgement")
	var cells: PackedByteArray = col.chosen()
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	for row: Array in [[PALADIN, Skills.JUDGEMENT, base], [ARCHER, Skills.SPIRIT_HERD, base + Vector2(-40, 0)]]:
		var cls: String = row[0]
		var want: StringName = row[1]
		var at: Vector2 = row[2]
		var c: Client = _join(r, 101 + r.clients.size(), cls, at)
		_tick(r, 4)
		var mine: Player = c.s.local.player
		check_eq([c.s.choice_on, choice_of(mine), choice_of(hm(r, c).player), Skills.slot_skill(mine, Skills.Slot.CHOICE), Skills.slot_skill(hm(r, c).player, Skills.Slot.CHOICE)],
			[true, want, want, want, want], "%s: the same on key 3 on both sides" % cls)
	check(col.chosen() == cells, "and nobody's coming chose anything")
	_free_rig(r)


## CHOOSE: judged by the host as offline, kept in the world, and the collection message puts it on key 3.
func _check_choose() -> void:
	var r: Rig = _rig(MINER)
	r.delay = 3
	await await_frames(1)
	var lit: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var c: Client = _join(r, 101, PALADIN, lit)
	var m: NetMember = hm(r, c)
	var col: Collection = r.host.collection()
	var filled: Array[StringName] = []
	c.s.choice_filled.connect(func(id: StringName) -> void: filled.append(id))
	_tick(r, 10)
	c.s.queue_op(Main.choose_request(2))
	_tick(r, r.delay + 1)
	check_eq([choice_of(m.player), choice_of(c.s.local.player)], [Skills.JUDGEMENT, Skills.BULWARK], "the host took it; the client waits for its word")
	_tick(r, r.delay + 2)
	check_eq(m.ops_done.get("choose", 0), 1, "counted as what it is")
	check(choice_of(c.s.local.player) == Skills.JUDGEMENT and filled == [Skills.JUDGEMENT], "there it is, said once (%s)" % [filled])
	check_eq([col.chosen_at(Config.CLASSES.find(PALADIN)), c.s.client.collection.chosen_at(Config.CLASSES.find(PALADIN)), col.chosen_at(Config.CLASSES.find(MINER))],
		[2, 2, 0], "kept in the world for his class alone")
	r.s.queue_op(Main.choose_request(2))
	_tick(r, 2)
	check(choice_of(r.s.local.player) == Skills.BRIGHT_VEIN, "the host's own request goes the same way")
	var was: PackedByteArray = col.chosen()
	var dark: Vector2 = spot(r)
	m.refill_ops()
	for row: Array in [["none", 0, Config.MAP_SURFACE, lit, 0, Skills.WHY_NO_SKILL], ["a third", 3, Config.MAP_SURFACE, lit, 0, Skills.WHY_NO_SKILL],
			["another map's", 1, Config.MAP_DUNGEON, lit, 0, WorldItems.WHY_WRONG_MAP], ["out of the light", 1, Config.MAP_SURFACE, dark, 0, Skills.WHY_NO_LIGHT],
			["the slot rests", 1, Config.MAP_SURFACE, lit, 60, Skills.WHY_COOLDOWN], ["down", 1, Config.MAP_SURFACE, lit, 0, SessionHost.WHY_DOWN]]:
		var n: int = row[1]
		var map: int = row[2]
		var at: Vector2 = row[3]
		var rests: int = row[4]
		var why: String = row[5]
		m.player.teleport(at)
		m.player.skills.start_cooldown(Skills.Slot.CHOICE, rests)
		if why == SessionHost.WHY_DOWN:
			m.player.take_hit(Config.PLAYER_HP_MAX)
		var before: int = m.refused(why)
		r.host.run_frame(m, _op(NetProtocol.Op.CHOOSE, map, Vector2i.ZERO, n))
		check(m.refused(why) == before + 1 and col.chosen() == was and choice_of(m.player) == Skills.JUDGEMENT, "%s: %s (%s)" % [row[0], why, m.ops_refused])
	_free_rig(r)


## His class's first choice in this world, of the skill that was there unchosen, is said as well, on a client and on the host; nothing twice. Past the
## request budget a CHOOSE is refused as any other.
func _check_first_choice() -> void:
	var r: Rig = _rig(MINER)
	r.delay = 1
	await await_frames(1)
	var c: Client = _join(r, 101, PALADIN, Arena.spawn_feet(south_of_altar(r, 2)))
	var m: NetMember = hm(r, c)
	r.s.local.player.teleport(m.player.sim_position + Vector2(20, 0))
	_tick(r, 6)
	for row: Array in [[c.s, m], [r.s, r.s.local]]:
		var on: NetSession = row[0]
		var who: NetMember = row[1]
		var cls: int = Config.CLASSES.find(who.class_id)
		var filled: Array[StringName] = []
		on.choice_filled.connect(func(id: StringName) -> void: filled.append(id))
		var first: StringName = Skills.choice_numbered(who.class_id, 1)
		check(choice_of(on.local.player) == first and r.host.collection().chosen_at(cls) == 0, "setup: %s's first is there, nobody chose it" % who.class_id)
		for i: int in 2:
			on.queue_op(Main.choose_request(1))
			_tick(r, 8)
		check(r.host.collection().chosen_at(cls) == 1 and filled == [first], "%s chose it: said, once (%s)" % [who.class_id, filled])
	m.refill_ops()
	var over: int = m.refused("rate")
	for i: int in Config.NET_OP_BURST + 3:
		r.host.run_frame(m, _op(NetProtocol.Op.CHOOSE, Config.MAP_SURFACE, Vector2i.ZERO, 1 + i % 2))
	check_eq(m.refused("rate") - over, 3, "past the budget: refused")
	_free_rig(r)


static func _marked(c: Client) -> bool:
	return c.s.client.combat.arena.casts.marked(c.s.local.player)


## Whom a star would fall on, as the archer's own machine knows it: not whom another archer hit, no longer than the host, gone with the map.
func _check_marks() -> void:
	var r: Rig = _rig(MINER)
	await await_frames(1)
	r.host.collection().choose(Config.CLASSES.find(ARCHER), Skills.num_i(Skills.STAR_RAIN, "number"))
	var f: Vector2 = spot(r)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var c: Client = _join(r, 101, ARCHER, f + Vector2(40, 0))
	var other: Client = _join(r, 102, ARCHER, f + Vector2(-40, 0))
	var h: HereticSim = arena.spawn_heretic(f, HereticSim.KNIFE, true)
	h.stun_ticks = 900
	watch(r, 8)
	arena.hit_heretic(h, 1, hm(r, other).player.get_instance_id())
	watch(r, 4)
	check(_marked(other) and not _marked(c), "whom another archer hit is his alone")
	arena.hit_heretic(h, 1, hm(r, c).player.get_instance_id())
	var hit_at: int = r.s.tick
	var lasts: int = Skills.num_i(Skills.STAR_RAIN, "marks_ticks")
	watch(r, lasts - 10)
	check(_marked(c) and arena.casts.marked(hm(r, c).player), "marked nearly as long as it lasts")
	tick_until(r, func() -> bool:
		draw_all(r)
		return not _marked(c), 40)
	check(absi(r.s.tick - hit_at - lasts) <= 3 and not arena.casts.marked(hm(r, c).player) and c.s.client.combat.marks.is_empty(), "then no longer, on the host neither (%d)" % (r.s.tick - hit_at))
	arena.hit_heretic(h, 1, hm(r, c).player.get_instance_id())
	watch(r, 4)
	press(r, null, c, key_at(Skills.Slot.CHOICE, h.pos))
	tick_until(r, func() -> bool:
		draw_all(r)
		return told_of(c), 60)
	check(not mirrored(c).is_empty() and c.s.client.combat.marks.is_empty(), "the stars called: his marks are spent")
	arena.hit_heretic(h, 1, hm(r, c).player.get_instance_id())
	watch(r, 2)
	check(not c.s.client.combat.marks.is_empty() and not c.s.client.combat.casts_on.is_empty(), "setup: a new mark and the stars still falling")
	arena.casts.list.clear()
	check(arena.casts.marked(hm(r, c).player, h), "setup: the host has the mark too")
	r.host.move_to_map(hm(r, c), Config.MAP_DUNGEON)
	_tick(r, 1)
	check(c.s.local.map_id == Config.MAP_DUNGEON and c.s.client.combat.marks.is_empty() and c.s.client.combat.casts_on.is_empty(), "below: neither")
	r.host.move_to_map(hm(r, c), Config.MAP_SURFACE)
	hm(r, c).player.teleport(f + Vector2(40, 0))
	_tick(r, 2)
	check(h.alive() and not arena.casts.marked(hm(r, c).player), "up again at once: gone on the host too")
	_free_rig(r)


## What somebody cast who is gone comes down all the same, and on the others' screens it is not his who came into the slot.
func _check_left() -> void:
	var r: Rig = _rig(MINER)
	await await_frames(1)
	r.host.collection().choose(Config.CLASSES.find(PALADIN), Skills.num_i(Skills.JUDGEMENT, "number"))
	var lit: Vector2 = Arena.spawn_feet(south_of_altar(r, 5))
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var goes: Client = _join(r, 101, PALADIN, lit)
	var stays: Client = _join(r, 102, ARCHER, lit + Vector2(30, 0))
	watch(r, 8)
	press(r, null, goes, key_at(Skills.Slot.CHOICE, lit + Vector2(0, 40)))
	check(tick_until(r, func() -> bool:
		draw_all(r)
		return not mirrored(stays).is_empty(), 90) < 90, "left: the one who stays sees it")
	var m: NetMember = hm(r, goes)
	var slot: int = m.slot
	check(mirrored(stays)[0].owner_id == stays.s.members[slot].player.get_instance_id(), "left: setup: as his who cast it")
	goes.ticking = false
	r.host.on_peer_disconnected(goes.peer)
	_tick(r, 2)
	var comes: Client = _join(r, 103, CLERIC, lit + Vector2(-30, 0))
	_tick(r, 2)
	draw_all(r)
	check(hm(r, comes).slot == slot and stays.s.members.has(slot) and not arena.casts.list.is_empty(), "left: setup: another has his slot, and it still stands")
	check(not mirrored(stays).is_empty() and mirrored(stays)[0].owner_id == 0, "left: it is nobody's now, not the newcomer's")
	_free_rig(r)


## The leader's fight: a star falls on him by the archer's machine too, his bolts break on a bulwark on every screen (also of who comes down while it
## stands), and those above hear nothing of it.
func _check_dungeon() -> void:
	var r: Rig = _rig(MINER)
	r.delay = 2
	await await_frames(1)
	r.host.move_to_map(r.s.local, Config.MAP_DUNGEON)
	var boss: BossFight = r.host.boss_fight()
	var arena: Arena = r.host.arenas[Config.MAP_DUNGEON]
	r.host.collection().choose(Config.CLASSES.find(ARCHER), Skills.num_i(Skills.STAR_RAIN, "number"))
	var pal: Client = _join(r, 101, PALADIN)
	var arc: Client = _join(r, 102, ARCHER)
	var up: Client = _join(r, 103, CLERIC)
	var home: Vector2 = Arena.spawn_feet(boss.room.home_tile + Vector2i(0, 4))
	for c: Client in [pal, arc]:
		r.host.move_to_map(hm(r, c), Config.MAP_DUNGEON)
		hm(r, c).player.teleport(home)
	watch(r, 12)
	boss.wake(r.host.players_on(Config.MAP_DUNGEON))
	tick_until(r, func() -> bool: return boss.sim.open_to_hits(), 200)
	var archer: Player = hm(r, arc).player
	archer.vitals.hp = Config.PLAYER_HP_MAX
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		if Combat.ground_clear(boss.data, boss.sim.pos + way * 40.0, boss.sim.pos):
			archer.teleport(boss.sim.pos + way * 40.0)
			break
	watch(r, 4)
	boss.hit(5, archer.get_instance_id())
	watch(r, 4)
	var hp: int = boss.sim.hp
	check(_marked(arc), "the archer's machine knows he hit the leader")
	press(r, null, arc, key_at(Skills.Slot.CHOICE, boss.sim.pos))
	check(tick_until(r, func() -> bool: return not arena.casts.list.is_empty(), 60) < 60, "the stars are called on him (%s)" % hm(r, arc).ops_refused)
	watch(r, 60)
	check(boss.sim.hp < hp, "one struck him")
	check(skill_events_of(up, NetProtocol.ShotEvent.Kind.CAST).is_empty(), "the cleric above was told nothing")
	tick_until(r, func() -> bool: return arena.casts.list.is_empty(), 200)
	var paladin: Player = hm(r, pal).player
	paladin.vitals.hp = Config.PLAYER_HP_MAX
	var middle: Vector2 = Arena.spawn_feet(boss.room.home_tile)
	paladin.teleport(middle)
	watch(r, 6)
	press(r, null, pal, key_at(Skills.Slot.CHOICE, middle))
	if check(tick_until(r, func() -> bool: return not arena.casts.list.is_empty(), 60) < 60, "the bulwark stands (%s)" % hm(r, pal).ops_refused):
		var cast: ChoiceCasts.Cast = arena.casts.list[0]
		r.host.move_to_map(hm(r, up), Config.MAP_DUNGEON)
		watch(r, 3)
		var b: BossFight.Bolt = BossFight.Bolt.new()
		for i: int in 16:
			b.dir = Vector2.from_angle(TAU * i / 16.0)
			var from: Vector2 = cast.spots[0] - b.dir * (cast.radius + 20.0)
			b.origin = Combat.body_point(from)
			if Combat.ground_clear(boss.data, from, cast.spots[0]):
				break
		b.id = 60001
		b.pos = b.origin
		b.angle = b.dir.angle()
		b.speed = 200.0
		b.left = 200
		b.damage = 1
		boss.bolts.append(b)
		watch(r, 14)
		check(b.stopped_by == "bulwark" and cast.broken.size() == 1, "a bolt of his breaks on it")
		for c: Client in [pal, arc, up]:
			check(mirrored(c).size() == 1 and mirrored(c)[0].broken.size() == 1, "on the %s's screen too, once" % c.s.local.class_id)
	_free_rig(r)


## A client paladin's judgement: cast, felt and paid for on the host; his machine and the archer's show the same sword, which strikes nobody there.
func _check_sword() -> void:
	var r: Rig = _rig(MINER)
	r.delay = 3
	await await_frames(1)
	check(r.host.collection().choose(Config.CLASSES.find(PALADIN), 2), "setup: the judgement")
	var f: Vector2 = spot(r)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var pal: Client = _join(r, 101, PALADIN, f + Vector2(-60, 0))
	var arc: Client = _join(r, 102, ARCHER, f + Vector2(-90, 20))
	var m: NetMember = hm(r, pal)
	watch(r, 10)
	var h: HereticSim = arena.spawn_heretic(f, HereticSim.KNIFE, true)
	var hp: int = h.hp
	press(r, null, pal, key_at(Skills.Slot.CHOICE, h.pos))
	check(pal.s.local.player.action_anim >= 0, "his own hand goes up at once")
	_change_meanwhile(r, m)
	var t: int = tick_until(r, func() -> bool: return not arena.casts.list.is_empty(), 60)
	check(t < 60 and arena.casts.list[0].skill == Skills.JUDGEMENT, "the host cast it")
	if arena.casts.list.is_empty():
		_free_rig(r)
		return
	var cast: ChoiceCasts.Cast = arena.casts.list[0]
	check(not r.host.combat_quiet(), "a session at rest has no cast under way")
	watch(r, r.delay + 1)
	for c: Client in [pal, arc]:
		check(skill_events_of(c, NetProtocol.ShotEvent.Kind.CAST).size() == 1, "%s: told once" % c.s.local.class_id)
	check(mirrored(pal).size() == 1 and mirrored(pal)[0].id < 0 and mirrored(pal)[0].spots == cast.spots and mirrored(pal)[0].age > 0
		and mirrored(pal)[0].owner_id == pal.s.local.player.get_instance_id(), "his machine: the same sword over the same place, the one he saw as his hand came down")
	check(told_of(pal) and not mirrored(pal)[0].guess, "and the host's by now")
	var seen: ChoiceCasts.Cast = mirrored(pal)[0]
	var fell: Dictionary[int, int] = {}
	var struck: int = -1
	for i: int in 60:
		watch(r, 1)
		if struck < 0 and h.hp < hp:
			struck = r.s.tick
		for c: Client in [pal, arc]:
			if not fell.has(c.peer) and not mirrored(c).is_empty() and mirrored(c)[0].done == 1:
				fell[c.peer] = r.s.tick
	var on_his: int = fell.get(pal.peer, -1)
	var on_the_archers: int = fell.get(arc.peer, -1)
	check(struck > 0 and on_his == struck, "it comes down on his screen the tick it strikes on the host (%s, %d)" % [fell, struck])
	check(on_the_archers == struck + ceili(SessionClient.interp_delay_ticks()), "on the archer's with everything else of the paladin's, a buffer later")
	check_eq(hp - h.hp, cast.damage, "one blow of it, no second from a mirror")
	check(h.taunt_by == m.player.get_instance_id(), "the foe turns to the paladin")
	check(mirrored(pal).size() == 1 and seen == mirrored(pal)[0], "one cast shown all along, not a new one a frame")
	check(m.player.skills.cooldown(Skills.Slot.CHOICE) > 0 and absi(pal.s.local.player.skills.cooldown(Skills.Slot.CHOICE) - m.player.skills.cooldown(Skills.Slot.CHOICE)) <= r.delay + 1,
		"the slot rests, on his machine too (%d, %d)" % [m.player.skills.cooldown(Skills.Slot.CHOICE), pal.s.local.player.skills.cooldown(Skills.Slot.CHOICE)])
	watch(r, cast.over_at())
	check(mirrored(pal).is_empty() and mirrored(arc).is_empty() and pal.s.client.combat.casts_on.is_empty() and arena.casts.list.is_empty(), "then it is gone everywhere")
	_free_rig(r)


## Another skill is put on key 3 while the hand is up: the one it went up with is cast.
func _change_meanwhile(r: Rig, m: NetMember) -> void:
	tick_until(r, func() -> bool: return m.player.action_skill == Skills.JUDGEMENT, 20)
	var was: StringName = m.player.skills.choice
	m.player.skills.choice = Skills.BULWARK
	tick_until(r, func() -> bool: return m.player.action_skill != Skills.JUDGEMENT or not (r.host.arenas[Config.MAP_SURFACE] as Arena).casts.list.is_empty(), 40)
	m.player.skills.choice = was


## Who comes in while the sword hangs sees it fall; who comes in when it has fallen sees nothing of it.
func _check_late() -> void:
	var r: Rig = _rig(PALADIN)
	await await_frames(1)
	check(r.host.collection().choose(Config.CLASSES.find(PALADIN), 2), "setup: the judgement")
	r.host._fill_choice(r.s.local)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var lit: Vector2 = Arena.spawn_feet(south_of_altar(r, 5))
	r.s.local.player.teleport(lit)
	_tick(r, 4)
	press(r, key_at(Skills.Slot.CHOICE, lit + Vector2(0, 40)))
	check(tick_until(r, func() -> bool: return not arena.casts.list.is_empty(), 60) < 60, "the host's own paladin casts")
	if arena.casts.list.is_empty():
		_free_rig(r)
		return
	var cast: ChoiceCasts.Cast = arena.casts.list[0]
	var early: Client = _join(r, 101, CLERIC, lit + Vector2(-30, 0))
	draw_all(r)
	_tick(r, 2)
	draw_all(r)
	check(cast.done == 0, "setup: it still hangs")
	check(early.s.client.combat.casts_on.has(cast.id), "the newcomer was told of it")
	tick_until(r, func() -> bool:
		draw_all(r)
		return not mirrored(early).is_empty(), 20)
	check(not mirrored(early).is_empty() and mirrored(early)[0].done == 0 and mirrored(early)[0].missed == 0, "and sees it hang")
	var fell: int = -1
	tick_until(r, func() -> bool:
		draw_all(r)
		return mirrored(early)[0].done == 1, 60)
	fell = r.s.tick
	check_eq(fell - (cast.lands_at(0) + r.s.tick - cast.age), ceili(SessionClient.interp_delay_ticks()), "and fall when it does, a buffer later as all of the host's")
	tick_until(r, func() -> bool: return cast.age > cast.lands_at(0) + ChoiceCasts.LATE_TICKS + 12, 90)
	var late: Client = _join(r, 102, ARCHER, lit + Vector2(30, 0))
	watch(r, 1)
	check(arena.casts.list.has(cast) and skill_events_of(late, NetProtocol.ShotEvent.Kind.CAST).size() == 1, "setup: the sword still stands on the host when the third comes")
	check(mirrored(late).is_empty() and late.s.client.combat.casts_on.is_empty(), "he is shown none of it")
	_free_rig(r)


## Both choice skills of `cls`, cast by a client of that class three ticks away: on his own machine the same places in the same order at the
## host's ticks, the foes met there the host's, what flew in broken where the host broke it, and what the skill leaves on the foes and on him.
func _check_class(cls: String) -> void:
	var r: Rig = _rig(PALADIN if cls != PALADIN else MINER)
	r.delay = 3
	await await_frames(1)
	var f: Vector2 = spot(r)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var c: Client = _join(r, 101, cls, f)
	var m: NetMember = hm(r, c)
	watch(r, 10)
	var nc: NetCombat = c.s.client.combat
	for n: int in [1, 2]:
		var id: StringName = Skills.choice_numbered(cls, n)
		r.host.collection().choose(Config.CLASSES.find(cls), n)
		r.host._fill_choice(m)
		watch(r, 10)
		check_eq([choice_of(m.player), choice_of(c.s.local.player)], [id, id], "%s: on key 3" % id)
		var foes: Array[HereticSim] = []
		var herd: bool = id == Skills.SPIRIT_HERD  # his cursor on his own feet: it runs straight down
		for off: Vector2 in ([Vector2(4, 30), Vector2(-4, 50)] if herd else [Vector2(26, 0), Vector2(30, 10)]) as Array[Vector2]:
			var h: HereticSim = arena.spawn_heretic(m.player.sim_position + off, HereticSim.KNIFE, true)
			h.stun_ticks = 900
			foes.append(h)
		m.player.vitals.hp = 40
		watch(r, 14)
		if id == Skills.STAR_RAIN:
			check(not nc.arena.casts.marked(c.s.local.player), "stars: nobody marked yet, his machine knows")
			for h: HereticSim in foes:
				arena.hit_heretic(h, 1, m.player.get_instance_id())
			watch(r, 14)
			check(foes.all(func(h: HereticSim) -> bool: return nc.arena.casts.marked(c.s.local.player, nc.arena.casts._named(ChoiceCasts.name_of(h)))),
				"stars: both he hit are marked on his machine")
		var hp: Array[int] = [foes[0].hp, foes[1].hp]
		press(r, null, c, key_at(Skills.Slot.CHOICE, m.player.sim_position + (Vector2.ZERO if herd else Vector2(28, 4))))
		var t: int = tick_until(r, func() -> bool:
			draw_all(r)
			return not arena.casts.list.is_empty(), 60)
		if not check(t < 60, "%s: the host cast it (%s)" % [id, m.ops_refused]):
			break
		var cast: ChoiceCasts.Cast = arena.casts.list[0]
		var mine: ChoiceCasts.Cast = null
		var landed: Array[int] = []
		var shown: Array[int] = []
		var bolts: int = 0
		var told: int = 0
		var met_at: int = -1
		var slowed: bool = false
		var poisoned: bool = false
		var heals: Dictionary[int, bool] = {}
		while not arena.casts.list.is_empty() and t < 900:
			t += 1
			if ChoiceCasts.breaks(cast) and cast.age in [30, 60]:
				var from: Vector2 = Combat.body_point(cast.spots[0]) + Vector2(0, 80)  # out of the dark, from the south
				var b: BossFight.Bolt = arena._bolt_of(foes[0], Vector2.UP)
				b.speed = 180.0
				b.left = 200
				b.damage = 5
				b.pos = from
				b.origin = from
				arena.bolts.append(b)
				arena.shot_events.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.BOLT))
				bolts += 1
			watch(r, 1)
			while landed.size() < cast.done:
				landed.append(r.s.tick)
			if mine == null and not mirrored(c).is_empty():
				mine = mirrored(c)[0]
			told = r.s.tick if told == 0 and told_of(c) else told
			while mine != null and shown.size() < mine.done:
				shown.append(r.s.tick)
				if met_at < 0 and not mine.met.is_empty():
					met_at = CastScenes.met_at(mine, nc.arena).size()
			for h: HereticSim in nc.arena.heretics:
				slowed = slowed or h.slowed()
				poisoned = poisoned or h.poisoned()
			for hb: int in nc.bursts:
				if nc.bursts[hb].kind == Arena.BurstKind.HEAL:
					heals[hb] = nc.bursts[hb].pulse
		if not check(mine != null and mine.spots.size() == cast.spots.size() and mine.skill == id, "%s: his machine shows it" % id):
			break
		check(range(cast.spots.size()).all(func(i: int) -> bool: return mine.spots[i].distance_to(cast.spots[i]) < 1.0), "%s: in the same places (%s, %s)" % [id, mine.spots, cast.spots])
		check(mine.dir.distance_to(cast.dir) < 0.001 and mine.radius == cast.radius and mine.reach == cast.reach and mine.cover == cast.cover, "%s: the same way and as wide" % id)
		check(landed.size() == cast.spots.size() and shown.size() == landed.size() and range(landed.size()).all(func(i: int) -> bool:
			return shown[i] == landed[i] or shown[i] <= told + 2 and landed[i] <= told), "%s: every blow on the host's tick, or as the word of it comes (%s, %s, %d)" % [id, shown, landed, told])
		check_eq([bolts, mine.broken.size()], [cast.broken.size(), cast.broken.size()], "%s: what broke on it, and nothing twice (%s)" % [id, arena.stats])
		if id not in [Skills.STAR_RAIN, Skills.EVENING_BELL]:  # these two show nothing of whom they met
			check_eq(mine.met.size(), cast.met.size(), "%s: it met the same foes" % id)
		check(cast.hits > 0 and (foes[0].hp < hp[0] or not foes[0].alive()), "setup: %s hit them" % id)
		match id:
			Skills.NIGHT_FOREST: check(slowed, "the forest: they drag its roots on his machine")
			Skills.MOON_CAPS: check(poisoned, "the caps: they are poisoned on his machine")
			Skills.BRIGHT_VEIN: check(met_at == 2 and mine.owner_id == c.s.local.player.get_instance_id(), "the vein: a light out of each, to him (%d)" % met_at)
			Skills.ROSE_WINDOW:
				check(heals.size() >= 5 and heals.values().all(func(pulse: bool) -> bool: return pulse),
					"the window: he sees it heal again and again, and none of it is heard as a heal of his own (%s)" % heals)
		for h: HereticSim in foes:
			arena.heretics.erase(h)
		m.player.skills.start_cooldown(Skills.Slot.CHOICE, 0)
		m.player.skills.resource = 0
		m.player.teleport(f)
		watch(r, 30)
	_free_rig(r)


## ● R116: a cleric three ticks away gets the fallen host up with her window: her ring is his before the press, the bar over him fills on her
## machine as the light burns, and he is up on the tick the host's ends (and lies there on her screen until then).
func _check_raise() -> void:
	var r: Rig = _rig(PALADIN)
	r.delay = 3
	await await_frames(1)
	var c: Client = _join(r, 101, "cleric", spot(r))
	var m: NetMember = hm(r, c)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var fallen: Player = r.s.local.player
	r.host.collection().choose(Config.CLASSES.find("cleric"), Skills.num_i(Skills.ROSE_WINDOW, "number"))
	r.host._fill_choice(m)
	fallen.teleport(m.player.sim_position + Vector2(60, 0))
	watch(r, 10)
	fallen.take_hit(Config.PLAYER_HP_MAX * 2)
	watch(r, 14)
	var mine: Player = c.s.local.player
	var his: Player = c.s.members[r.s.local.slot].player
	var party: Array[Player] = [mine, his]
	check(Skills.raise_target(mine, party, his.sim_position) == his and Skills.raise_target(mine, party, mine.sim_position - Vector2(30, 0)) == null,
		"raise: she sees that her window would reach him")
	press(r, null, c, key_at(Skills.Slot.CHOICE, fallen.sim_position))
	check(tick_until(r, func() -> bool:
		draw_all(r)
		return not arena.casts.list.is_empty(), 60) < 60, "raise: the host cast it (%s)" % [m.ops_refused])
	var cast: ChoiceCasts.Cast = arena.casts.list[0]
	var bars: Array[float] = []
	var early: int = 0
	while cast.done == 0 and bars.size() < cast.delay + 5:
		watch(r, 1)
		var bar: Node2D = c.s.client.combat_view._bars.get(his.get_instance_id(), null)
		var share: float = bar.get_meta(&"revive", 0.0) if bar != null else 0.0
		bars.append(share)
		if cast.done == 0 and (fallen.vitals.alive() or his.vitals.alive()):
			early += 1
	check(fallen.vitals.alive() and fallen.vitals.hp == Config.REVIVE_HP and cast.age == cast.delay and early == 0, "raise: he is up as the light ends, no sooner (%d, %d)" % [cast.age, early])
	check(range(1, bars.size() - 1).all(func(i: int) -> bool: return bars[i] >= bars[i - 1]) and bars[60] > 0.2 and bars[60] < 0.4 and bars[-2] > 0.9, "raise: his bar fills on her screen (%s)" % [bars.slice(0, -1).map(func(b: float) -> int: return roundi(b * 100.0))])
	var lies: int = 0
	var empty: int = 0
	while not his.vitals.alive() and lies < 20:
		var over: Node2D = c.s.client.combat_view._bars.get(his.get_instance_id(), null)
		var full: float = over.get_meta(&"revive", 0.0) if over != null else 0.0
		empty += int(full < 0.9)
		lies += 1
		watch(r, 1)
	check(lies > 0 and lies < 14 and empty == 0, "raise: drawn a little behind her light he lies %d ticks more, under a full bar (%d)" % [lies, empty])
	watch(r, 4)
	check(his.vitals.alive() and his.vitals.hp == Config.REVIVE_HP and Skills.raise_target(mine, party, his.sim_position, true) == null, "raise: and there he stands, no ring round him")
	check_eq([arena.stat("revived"), arena.stat("cast_raised")], [1, 1], "raise: once, and counted")
	_free_rig(r)
