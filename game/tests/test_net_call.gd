extends "res://tests/test_net_boss.gd"
## A boss called back in a session (docs/design/foes.md §3; WorldProgress.pay_call, BossFight._give_call_reward), in one process (the rig of
## tests/test_net_boss.gd): the first who pays at the relic bench has it stand up on every machine, the other classes pay for their own until it wakes,
## each once; whoever paid gets a reward at its fall, there or not, nobody else does; a call and its payments go through the host's file.

const HERBALIST: String = "herbalist"
const LEADER: StringName = Config.CALL_LEADER
const NetSavesTest := preload("res://tests/test_net_saves.gd")
const LEADER_BIT: int = 1 << WorldProgress.BOSS_LEADER

## What each machine was told, by peer (0: the host's): [note, tile, number, map].
var _heard: Dictionary[int, Array] = {}


func run() -> Array[String]:
	_check_paid_by_each()
	_check_same_tick()
	_check_refused()
	_check_gone()
	_check_away()
	_check_relic_away()
	_check_twice()
	_check_at_the_door()
	_check_deeper(Config.CALL_SAINT)
	_check_deeper(Config.CALL_DEMON)
	_check_no_tomb()
	_check_reopened()
	for been_below: bool in [false, true]:
		await _check_host_lost(been_below)
	return failures


## The vow on the tomb is each machine's own, which asks no host, and the day's are for one alone: asked for one all the same, a host refuses.
func _check_no_tomb() -> void:
	var r: Rig = _bench_rig([PALADIN], Config.CALL_SAINT)
	var pal: NetMember = hm(r, r.clients[0])
	for id: StringName in [&"unburied", &"pack_dry"] as Array[StringName]:
		check(Crafting.refusal(Crafting.recipe(id), PALADIN, pal.player.inventory, r.host.world_progress()).is_empty(), "%s: setup: only the session is in the way" % id)
		var before: int = pal.refused(Crafting.WHY_BAD_RECIPE)
		_pays(r, [r.clients[0]], Crafting.index_of(id))
		check(pal.refused(Crafting.WHY_BAD_RECIPE) > before, "%s: refused" % id)
	_free_rig(r)


## A first kill's relics (Config.BOSS_RELIC, or the saint's), which nobody can have again: the leaver's and the dead line's lie where the boss stood, and
## it is said; one who had his and left takes it with him.
func _check_relic_away() -> void:
	for id: StringName in [LEADER, Config.CALL_SAINT] as Array[StringName]:
		_heard.clear()
		rig_dungeon2 = id != LEADER
		var map: int = Config.MAP_DUNGEON if id == LEADER else Config.MAP_DUNGEON2
		var r: Rig = _rig(MINER)
		rig_dungeon2 = false
		_listen(0, r.s)
		for class_id: String in [PALADIN, ARCHER, CLERIC] as Array[String]:
			_join(r, 101 + r.clients.size(), class_id)
		var f: BossFight = r.host.boss_fight(map)
		f.frozen = true
		for slot: int in r.s.slots():
			r.host.move_to_map(r.s.members[slot], map)
			r.s.members[slot].player.teleport(DungeonGen.arrival_point(f.data))
		_tick(r, 10 + 2 * r.delay)
		r.clients[1].ticking = false  # the dead line
		r.host._leave(hm(r, r.clients[2]))
		_heard[0].clear()
		f.wake(r.host.players_on(map))
		f.hit(f.sim.hp, r.s.local.player.get_instance_id())
		_tick(r, 2)
		var held: Array = r.s.slots().map(func(slot: int) -> int: return r.s.members[slot].player.inventory.count_of(f.relic()))
		check_eq([held, _lying(f, f.relic())], [[1, 1, 1, 0], 1], "%s: a relic each, the leaver's where it stood" % id)
		check_eq(_heard[0], [[NetProtocol.Note.CALL_SHARE_LEFT, Walls.NO_CELL, Config.CLASSES.find(CLERIC), map]], "%s: said, and whose" % id)
		check_eq(host_lines(r, "relic slot=").size(), 4, "%s: a line for each" % id)
		check_eq(hm(r, r.clients[0]).combat.get("call_rewards", 0), 0, "%s: no reward of a call" % id)
		_tick(r, 300)
		r.host.on_peer_disconnected(r.clients[2].peer)
		check_eq(_lying(f, f.relic()), 1, "%s: the leaver gone: no second one" % id)
		_heard[0].clear()
		r.host.on_peer_disconnected(r.clients[1].peer)
		check_eq(_lying(f, f.relic()), 2, "%s: the dead line's lies there too" % id)
		check_eq(_heard[0], [[NetProtocol.Note.CALL_SHARE_LEFT, Walls.NO_CELL, Config.CLASSES.find(ARCHER), map]], "%s: and it is said" % id)
		check_eq(r.clients[0].s.local.player.inventory.count_of(f.relic()), 1, "%s: the one who stayed has his on his own machine" % id)
		r.host._leave(hm(r, r.clients[0]))
		r.host.on_peer_disconnected(r.clients[0].peer)
		check_eq(_lying(f, f.relic()), 2, "%s: he takes it with him" % id)
		_free_rig(r)


## How many of `item` lie on the boss's tile or right by it.
static func _lying(f: BossFight, item: StringName) -> int:
	var n: int = 0
	for d: WorldData.Drop in f.data.drops.values():
		if d.item == item and Vector2(d.pos).distance_to(f.sim.home) <= 3 * Config.TILE:
			n += d.count
	return n


## The host (a miner) and a client of each of `classes` by a relic bench up on the surface with money for a call each, the boss of call `id` dead below.
func _bench_rig(classes: Array[String], id: StringName = LEADER) -> Rig:
	_heard.clear()
	rig_dungeon2 = id == Config.CALL_SAINT
	rig_dungeon3 = id == Config.CALL_DEMON
	var r: Rig = _rig(MINER)
	rig_dungeon2 = false
	rig_dungeon3 = false
	var bench: Vector2i = r.surface.data.altar_rect.position + Vector2i(-1, 6)
	put_bench(r, bench)
	_listen(0, r.s)
	for i: int in classes.size():
		var c: Client = _join(r, 101 + i, classes[i], Arena.spawn_feet(bench + Vector2i(i, 1)))
		_listen(c.peer, c.s)
	r.s.local.player.teleport(Arena.spawn_feet(bench + Vector2i(-1, 1)))
	r.host.world_progress().defeat_boss()
	if id != LEADER:
		r.host.world_progress().defeat_boss2()
	if id == Config.CALL_DEMON:
		r.host.world_progress().defeat(BossSim.DEMON)
	var f: BossFight = r.host.boss_fight(WorldProgress.map_of_call(id))
	f.frozen = true
	f.sim.state = BossSim.State.DEAD
	f.sim.state_ticks = NetProtocol.boss_death_ticks()
	for slot: int in r.s.slots():
		var m: NetMember = r.s.members[slot]
		m.player.inventory.add(ItemDB.MONEY, 200 if id == Config.CALL_DEMON else 100)
		m.inventory_dirty = true
	_tick(r, 2 * r.delay + 6)
	return r


func _listen(peer: int, s: NetSession) -> void:
	_heard[peer] = []
	s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _heard[peer].append([note, cell, n, map]))


func _asks(c: Client, row: int = Crafting.index_of(LEADER)) -> void:
	c.action = NetBot.Action.new()
	c.action.op = Main.craft_request(row)


func _pays(r: Rig, who: Array[Client], row: int = Crafting.index_of(LEADER)) -> void:
	for c: Client in who:
		_asks(c, row)
	_tick(r, 2 * r.delay + 4)
	for c: Client in who:
		c.action = null
	_tick(r, 2 * r.delay + 2)


static func _money(p: Player) -> int:
	return p.inventory.count_of(ItemDB.MONEY)


static func _bit(class_id: String) -> int:
	return 1 << Config.CLASSES.find(class_id)


## [ore, crystals] in `p`'s bag.
static func _reward(p: Player, ore: StringName = &"ore_iron") -> Array[int]:
	var crystals: int = 0
	for c: StringName in Element.CRYSTALS:
		crystals += p.inventory.count_of(c)
	return [p.inventory.count_of(ore), crystals]


static func _note(note: int, n: int, cell: Vector2i = Walls.NO_CELL) -> Array:
	return [note, cell, n, Config.MAP_DUNGEON]


## All of them down before the boss, awake and killed by the host's blow.
func _kill(r: Rig, down: Array[NetMember], map: int = Config.MAP_DUNGEON) -> void:
	var f: BossFight = r.host.boss_fight(map)
	for m: NetMember in down:
		r.host.move_to_map(m, map)
		m.player.teleport(DungeonGen.arrival_point(f.data))
	_tick(r, 10 + 2 * r.delay)
	f.wake(r.host.players_on(map))
	f.hit(f.sim.hp, down[0].player.get_instance_id())
	_tick(r, 2 * r.delay + 6)


func _check_paid_by_each() -> void:
	var r: Rig = _bench_rig([PALADIN, ARCHER, CLERIC])
	var pal: Client = r.clients[0]
	var arch: Client = r.clients[1]
	var cler: Client = r.clients[2]
	var f: BossFight = r.host.boss_fight()
	var row: Crafting.Recipe = Crafting.recipe(LEADER)
	var bag: Inventory = pal.s.local.player.inventory
	var mine: WorldProgress = pal.s.client.progress
	if not check(f.defeated() and Crafting.shown_recipes(Crafting.RELIC, bag, mine).has(row) and Crafting.refusal(row, PALADIN, bag, mine).is_empty(),
			"killed once: a client's bench has the row"):
		_free_rig(r)
		return
	_pays(r, [pal])
	check(f.called and f.sim.state == BossSim.State.SLEEP and _money(hm(r, pal).player) == 60 and _money(pal.s.local.player) == 60, "a client pays: it stands in its room, 40 gone (%d)" % _money(pal.s.local.player))
	var stands: Array = _note(NetProtocol.Note.CALL_STANDS, hm(r, pal).slot)
	check(_heard[0] == [stands] and _heard[101] == [stands] and _heard[102] == [stands] and _heard[103] == [stands], "everybody hears who called it (%s)" % [_heard])
	check(mine.paid_by(WorldProgress.BOSS_LEADER) == _bit(PALADIN) and mine.heard_calls == LEADER_BIT and Crafting.refusal(row, PALADIN, bag, mine) == Crafting.WHY_CALL_PAID
		and arch.s.client.progress.call_refusal(LEADER, ARCHER) == "", "his bench says so, the archer's lets him pay")
	_pays(r, [pal])
	check(_money(hm(r, pal).player) == 60 and hm(r, pal).refused(Crafting.WHY_CALL_PAID) == 1, "not twice")
	var drawn: int = mine.revision
	_pays(r, [arch])
	check(mine.revision > drawn, "another's payment draws his open bench again")
	var last: Array = _heard[103].back()
	check(last == _note(NetProtocol.Note.CALL_PAID, hm(r, arch).slot) and _money(hm(r, arch).player) == 60
		and r.host.world_progress().paid_by(WorldProgress.BOSS_LEADER) == _bit(PALADIN) | _bit(ARCHER), "the archer pays for his own")
	for c: Client in r.clients:
		_heard[c.peer].clear()
	hm(r, arch).player.vitals.life = Vitals.Life.DOWN
	_kill(r, [r.s.local, hm(r, pal), hm(r, arch), hm(r, cler)])
	check(f.defeated() and not f.called and f.shares_left.is_empty(), "killed")
	check(_reward(hm(r, pal).player) == [4, 1] and _reward(hm(r, arch).player) == [4, 1], "who paid has his reward, lying down or not")
	check(_reward(pal.s.local.player) == [4, 1] and _reward(arch.s.local.player) == [4, 1], "in their own machines' bags too")
	check(_reward(hm(r, cler).player) == [0, 0] and _reward(r.s.local.player) == [0, 0] and f.data.drops.is_empty(), "who did not pay has none")
	check(r.s.members.values().all(func(m: NetMember) -> bool: return m.player.inventory.count_of(Config.BOSS_RELIC) == 0), "and no relic for anybody")
	check(_heard[103] == [_note(NetProtocol.Note.CALL_WON, 0)], "its fall is said once (%s)" % [_heard[103]])
	check(r.host.world_progress().paid_by(WorldProgress.BOSS_LEADER) == 0 and mine.paid_by(WorldProgress.BOSS_LEADER) == 0 and mine.call_refusal(LEADER, PALADIN).is_empty(),
		"the payments are gone: it may be called again")
	_free_rig(r)


## Two frames of one tick: one calls it, the other joins; and in the tick it wakes.
func _check_same_tick() -> void:
	var r: Rig = _bench_rig([PALADIN, ARCHER])
	var f: BossFight = r.host.boss_fight()
	_pays(r, r.clients.duplicate())
	var notes: Array = _heard[0].map(func(row: Array) -> int: return row[0])
	check(notes == [NetProtocol.Note.CALL_STANDS, NetProtocol.Note.CALL_PAID] and r.host.world_progress().paid_by(WorldProgress.BOSS_LEADER) == _bit(PALADIN) | _bit(ARCHER)
		and _money(hm(r, r.clients[0]).player) == 60 and _money(hm(r, r.clients[1]).player) == 60, "both in one tick: both paid, called once (%s)" % [notes])
	# The host's own player steps into its room as another pays: the frames run before the fight's step.
	r.host.move_to_map(r.s.local, Config.MAP_DUNGEON)
	_tick(r, 4)
	f.frozen = false
	var third: Client = _join(r, 109, CLERIC, hm(r, r.clients[0]).player.sim_position)
	var m: NetMember = hm(r, third)
	m.player.inventory.add(ItemDB.MONEY, 100)
	r.s.local.player.teleport(room_feet(f, Vector2i(0, 2)))
	r.host.run_frame(m, craft_frame(Config.MAP_SURFACE, Crafting.index_of(LEADER)))
	check(f.sim.state == BossSim.State.SLEEP and _money(m.player) == 60, "paid before it woke")
	_tick(r)
	check(f.sim.awake() and r.host.world_progress().paid_by(WorldProgress.BOSS_LEADER) & _bit(CLERIC) != 0, "it wakes in the same tick: his payment counts")
	_free_rig(r)


## What the host alone can see: somebody in the boss's room, it awake. The payer hears why, nobody else, and keeps his money.
func _check_refused() -> void:
	var r: Rig = _bench_rig([PALADIN, ARCHER])
	var pal: Client = r.clients[0]
	var f: BossFight = r.host.boss_fight()
	r.host.move_to_map(r.s.local, Config.MAP_DUNGEON)
	r.s.local.player.teleport(room_feet(f, Vector2i(0, 2)))
	_tick(r, 4)
	_pays(r, [pal])
	var why: int = Crafting.CALL_WHYS.find(Crafting.WHY_ROOM_TAKEN)
	check(not f.called and _money(hm(r, pal).player) == 100 and _heard[101] == [_note(NetProtocol.Note.CALL_REFUSED, hm(r, pal).slot, Vector2i(why, 0))],
		"somebody in its room: refused, and why (%s)" % [_heard[101]])
	check(_heard[0].is_empty() and _heard[102].is_empty(), "to nobody else")
	_tick(r, Config.NET_REFUSAL_SAY_TICKS)
	_heard[101].clear()
	for i: int in Config.NET_REFUSAL_SAY_TICKS - 10:
		_asks(pal)
		_tick(r)
	pal.action = null
	_tick(r, 2 * r.delay + 4)
	check(hm(r, pal).refused(Crafting.WHY_ROOM_TAKEN) > 5 and _heard[101].size() == 1 and host_lines(r, "told").is_empty(), "again and again: told once (%d times refused, %s)" % [
		hm(r, pal).refused(Crafting.WHY_ROOM_TAKEN), _heard[101]])
	r.s.local.player.teleport(DungeonGen.arrival_point(f.data))
	_tick(r, 2)
	_pays(r, [pal])
	check(f.called, "out again: called")
	f.wake(r.host.players_on(Config.MAP_DUNGEON))
	_heard[102].clear()
	_pays(r, [r.clients[1]])
	why = Crafting.CALL_WHYS.find(Crafting.WHY_CALL_AWAKE)
	check(_money(hm(r, r.clients[1]).player) == 100 and _heard[102] == [_note(NetProtocol.Note.CALL_REFUSED, hm(r, r.clients[1]).slot, Vector2i(why, 0))],
		"awake: too late, and why (%s)" % [_heard[102]])
	f.reset("test")
	_pays(r, [r.clients[1]])
	check(_money(hm(r, r.clients[1]).player) == 60 and f.sim.state == BossSim.State.SLEEP, "asleep again after a lost fight: he may")
	_free_rig(r)


## Paid and away at its fall: one up on the surface, one who left the session. Their shares lie where it stood, and everybody hears whose.
func _check_gone() -> void:
	var r: Rig = _bench_rig([PALADIN, ARCHER, CLERIC])
	var f: BossFight = r.host.boss_fight()
	_pays(r, r.clients.duplicate())
	var arch: Client = r.clients[1]
	var cler: Client = r.clients[2]
	arch.ticking = false
	r.host.on_peer_disconnected(arch.peer)
	_tick(r, 4)
	check(r.host.world_progress().paid_by(WorldProgress.BOSS_LEADER) == _bit(PALADIN) | _bit(ARCHER) | _bit(CLERIC), "who left has paid all the same")
	_heard[103].clear()
	_kill(r, [r.s.local, hm(r, r.clients[0])])
	check(_reward(hm(r, r.clients[0]).player) == [4, 1] and _reward(r.s.local.player) == [0, 0], "who was there has his own share only")
	var ore: int = 0
	for d: WorldData.Drop in f.data.drops.values():
		ore += d.count if d.item == &"ore_iron" and Vector2(d.pos).distance_to(f.sim.home) <= 2.0 * Config.TILE else 0
	check(ore == 8 and f.data.drops.size() == 4, "two shares lie where it stood (%d ore, %d drops)" % [ore, f.data.drops.size()])
	_tick(r, 2 * r.delay + 4)
	check(r.clients[0].dungeon.data.drops.size() == 4 and r.clients[0].dungeon.data.content_hash() == f.data.content_hash(), "and on the machine of a guest down there")
	check(_heard[103] == [_note(NetProtocol.Note.CALL_WON, 0), _note(NetProtocol.Note.CALL_SHARE_LEFT, Config.CLASSES.find(ARCHER)),
		_note(NetProtocol.Note.CALL_SHARE_LEFT, Config.CLASSES.find(CLERIC))], "said up on the surface too, whose they are (%s)" % [_heard[103]])
	check(cler.s.client.progress.paid_by(WorldProgress.BOSS_LEADER) == 0, "nothing is owed any more")
	_free_rig(r)


## Paid and on the map, but on his way out, or his line dead without anybody knowing yet: their shares lie where it stood too, the second's once he is
## let go. Who only stands still (silent as well) has his own, what his full bag does not take at his feet; so has who leaves or drops off later.
func _check_away() -> void:
	var r: Rig = _bench_rig([PALADIN, ARCHER, CLERIC, HERBALIST])
	var f: BossFight = r.host.boss_fight()
	_pays(r, r.clients.duplicate())
	var full: NetMember = hm(r, r.clients[0])
	for slot: int in r.s.slots():
		r.host.move_to_map(r.s.members[slot], Config.MAP_DUNGEON)
		r.s.members[slot].player.teleport(DungeonGen.arrival_point(f.data))
	_tick(r, 10 + 2 * r.delay)
	while full.player.inventory.add(&"stone_b", 1) == 0:
		pass
	r.clients[1].ticking = false  # the dead line
	r.host._leave(hm(r, r.clients[2]))
	_tick(r, 100)  # the others stand still
	f.wake(r.host.players_on(Config.MAP_DUNGEON))
	f.hit(f.sim.hp, r.s.local.player.get_instance_id())
	check_eq(f.shares_left, [Config.CLASSES.find(CLERIC)] as Array[int], "the leaver's share is left at once")
	_tick(r, 2)
	check(_reward(hm(r, r.clients[3]).player) == [4, 1] and _reward(hm(r, r.clients[2]).player) == [0, 0] and _reward(full.player) == [0, 0], "in the bag of who stands there")
	check_eq(_ore_at(f, f.sim.home), 4, "the leaver's lies where it stood")
	check_eq(_ore_at(f, full.player.sim_position), 4, "the full bag's before him")
	_tick(r, 300)
	_heard[0].clear()
	r.host.on_peer_disconnected(r.clients[1].peer)
	check(_ore_at(f, f.sim.home) == 8 and f.data.drops.size() == 6 and _heard[0] == [_note(NetProtocol.Note.CALL_SHARE_LEFT, Config.CLASSES.find(ARCHER))],
		"let go five seconds later: the dead line's lies there too, and it is said (%d, %s)" % [_ore_at(f, f.sim.home), _heard[0]])
	r.s.tick = hm(r, r.clients[3]).share_tick + Config.NET_SHARE_BACK_TICKS + 1
	r.host.on_peer_disconnected(r.clients[3].peer)
	check(f.data.drops.size() == 6, "gone long after: he had it")
	_free_rig(r)
	r = _bench_rig([PALADIN, ARCHER])
	_pays(r, r.clients.duplicate())
	_kill(r, [r.s.local, hm(r, r.clients[0]), hm(r, r.clients[1])])
	r.host._leave(hm(r, r.clients[0]))
	r.host.on_peer_disconnected(r.clients[0].peer)
	check(r.host.boss_fight().data.drops.is_empty(), "left right after: he took it with him")
	_tick(r, Config.NET_SHARE_SURE_TICKS)
	r.clients[1].action = NetBot.Action.new()
	r.clients[1].action.dir = Vector2i(1, 0)
	_tick(r, 20)
	r.host.on_peer_disconnected(r.clients[1].peer)
	check(r.host.boss_fight().data.drops.is_empty(), "a step taken since, then his line broke: it had reached him")
	_free_rig(r)


static func _ore_at(f: BossFight, feet: Vector2) -> int:
	var n: int = 0
	for d: WorldData.Drop in f.data.drops.values():
		n += d.count if d.item == &"ore_iron" and Vector2(d.pos).distance_to(feet) <= 2.0 * Config.TILE else 0
	return n


## Called again: the row of a vow counts as the plain call (a vow holds alone only); at the next fall nobody hears of the last one's shares. And a call
## from before payments were kept: nobody pays for it again.
func _check_twice() -> void:
	var r: Rig = _bench_rig([PALADIN])
	var f: BossFight = r.host.boss_fight()
	var pal: NetMember = hm(r, r.clients[0])
	var vow: int = Crafting.recipes().find_custom(func(row: Crafting.Recipe) -> bool: return row.call == LEADER and not row.vow.is_empty())
	_pays(r, [r.clients[0]], vow)
	check(vow > 0 and f.called and _money(pal.player) == 60 and _heard[0] == [_note(NetProtocol.Note.CALL_STANDS, pal.slot)], "a vow's row: called, 40 gone (%s)" % [_heard[0]])
	_kill(r, [r.s.local])
	check(_heard[101].has(_note(NetProtocol.Note.CALL_SHARE_LEFT, Config.CLASSES.find(PALADIN))), "setup: his share is left")
	r.host.move_to_map(r.s.local, Config.MAP_SURFACE)
	_tick(r, 4)
	_pays(r, [r.clients[0]])
	_heard[101].clear()
	_kill(r, [r.s.local, pal])
	check(_reward(pal.player) == [4, 1] and _heard[101] == [_note(NetProtocol.Note.CALL_WON, 0)], "there this time: his, and nothing said to be left (%s)" % [_heard[101]])
	pal.player.inventory.add(ItemDB.MONEY, 100)
	for m: NetMember in [r.s.local, pal] as Array[NetMember]:
		r.host.move_to_map(m, Config.MAP_SURFACE)
	pal.player.teleport(Arena.spawn_feet(r.surface.data.altar_rect.position + Vector2i(-1, 7)))
	_tick(r, 10 + 2 * r.delay)
	var mine: WorldProgress = r.clients[0].s.client.progress
	var drawn: int = mine.revision
	f.call_back()
	r.host.world_progress().note_call()
	_tick(r, 2 * r.delay + 4)
	check(mine.heard_calls == LEADER_BIT and mine.revision > drawn, "setup: a call nobody is known to have paid for, and an open bench is drawn again")
	var money: int = _money(pal.player)
	_pays(r, [r.clients[0]])
	check(_money(pal.player) == money and pal.refused(Crafting.WHY_CALLED) == 1, "an old call: it stands there already (%s)" % [pal.ops_refused])
	_free_rig(r)


## Paid for by the boss's own door, where no bench is (a broken vow taken again, Main._press_again): the presser's money, the first has it stand up for
## everybody, the next pays for his own as at the bench. Not from elsewhere, not for the other boss, not from within.
func _check_at_the_door() -> void:
	for id: StringName in [LEADER, Config.CALL_SAINT] as Array[StringName]:
		var map: int = Config.MAP_DUNGEON if id == LEADER else Config.MAP_DUNGEON2
		var r: Rig = _bench_rig([PALADIN, ARCHER], id)
		var pal: NetMember = hm(r, r.clients[0])
		var arch: NetMember = hm(r, r.clients[1])
		var f: BossFight = r.host.boss_fight(map)
		var row: int = Crafting.index_of(id)
		var price: int = Main.call_price(&"few_wounds" if id == LEADER else &"short_night")
		for m: NetMember in [r.s.local, pal, arch] as Array[NetMember]:
			r.host.move_to_map(m, map)
			m.player.teleport(DungeonGen.arrival_point(f.data))
		_tick(r, 10 + 2 * r.delay)
		var door: Vector2 = Arena.spawn_feet(Main.outside_door(f.room, f.data))
		check(not Vow.by_door(f, pal.player), "%s: setup: the stairs are no door of his" % id)
		var theirs: BossFight = r.clients[0].s.client.combat.boss.fight
		check(not f.room.doors.is_empty() and theirs.room.doors == f.room.doors, "%s: a guest's machine knows the same doors (%s, %s)" % [id, theirs.room.doors, f.room.doors])
		_pays(r, [r.clients[0]], row)
		check(not f.called and pal.refused(Crafting.WHY_NO_STATION) == 1, "%s: by the stairs: no (%s)" % [id, pal.ops_refused])
		pal.player.teleport(door)
		arch.player.teleport(door)
		_tick(r, 10 + 2 * r.delay)
		_pays(r, [r.clients[0]], Crafting.index_of(Config.CALL_SAINT if id == LEADER else LEADER))
		_pays(r, [r.clients[0]], Crafting.index_of(&"sword_t1"))
		check(pal.refused(Crafting.WHY_NO_STATION) == 3 and _money(pal.player) == 100, "%s: nor the other's there, nor a thing that is made (%s)" % [id, pal.ops_refused])
		r.s.local.player.teleport(room_feet(f, Vector2i(0, 2)))
		_tick(r, 2)
		_heard[101].clear()
		_pays(r, [r.clients[0]], row)
		check(not f.called and _money(pal.player) == 100 and _heard[101] == [[NetProtocol.Note.CALL_REFUSED, Vector2i(Crafting.CALL_WHYS.find(Crafting.WHY_ROOM_TAKEN), 0), pal.slot, map]],
			"%s: a friend in his room: no, and why (%s)" % [id, _heard[101]])
		r.s.local.player.teleport(door)
		_tick(r, 2)
		for peer: int in _heard:
			_heard[peer].clear()
		_pays(r, [r.clients[0]], row)
		var stands: Array = [NetProtocol.Note.CALL_STANDS, Walls.NO_CELL, pal.slot, map]
		check(f.called and f.sim.state == BossSim.State.SLEEP and _money(pal.player) == 100 - price and _money(arch.player) == 100 and _money(r.s.local.player) == 100,
			"%s: by the door: it stands there, and he alone has paid (%s, %s)" % [id, BossSim.State.keys()[f.sim.state], [pal, arch, r.s.local].map(func(m: NetMember) -> int: return _money(m.player))])
		check(_heard[0] == [stands] and _heard[101] == [stands] and _heard[102] == [stands], "%s: everybody hears who called it (%s)" % [id, _heard])
		check(Vow.by_door(theirs, r.clients[0].s.local.player) and theirs.called and not theirs.sim.awake() and r.clients[1].s.client.progress.call_refusal(id, ARCHER).is_empty()
			and r.clients[0].s.client.progress.call_refusal(id, PALADIN) == Crafting.WHY_CALL_PAID, "%s: and their machines that it stands there, whose part is paid and whose is not" % id)
		_pays(r, [r.clients[0], r.clients[1]], row)
		check(_money(pal.player) == 100 - price and pal.refused(Crafting.WHY_CALL_PAID) == 1 and _money(arch.player) == 100 - price
			and r.host.world_progress().paid_by(WorldProgress.boss_of_call(id)) == _bit(PALADIN) | _bit(ARCHER), "%s: once each (%s, %s, %s)" % [id, _money(pal.player), _money(arch.player), pal.ops_refused])
		_free_rig(r)


## The saint: two pay for her, each has a share of silver, the third none.
func _check_deeper(id: StringName) -> void:
	var r: Rig = _bench_rig([PALADIN, ARCHER, CLERIC], id)
	var saint: bool = id == Config.CALL_SAINT
	var map: int = Config.MAP_DUNGEON2 if saint else Config.MAP_DUNGEON3
	var f: BossFight = r.host.boss_fight(map)
	var poor: NetMember = hm(r, r.clients[1])  # he has crystals in the money's stead, just so many
	for slot: int in poor.player.inventory.size():
		poor.player.inventory.remove(slot, 999)
	poor.player.inventory.add(&"crystal_ice", 1)
	poor.player.inventory.add(&"crystal_earth", Config.CALL_CRYSTALS[id] - 1)
	poor.inventory_dirty = true
	_tick(r, 2 * r.delay + 6)
	_pays(r, [r.clients[0], r.clients[1]], Crafting.index_of(id))
	var both: int = _bit(PALADIN) | _bit(ARCHER)
	check(f.called and not r.host.boss_fight().called and r.host.world_progress().paid == PackedInt32Array([0, both if saint else 0, 0 if saint else both])
		and _money(hm(r, r.clients[0]).player) == (20 if saint else 40) and _reward(poor.player) == [0, 0] and _reward(r.clients[1].s.local.player) == [0, 0], "%s: two paid, one in crystals (%s)" % [id, r.host.world_progress().paid])
	check(not _heard[103].is_empty() and _heard[103].all(func(n: Array) -> bool: return n[3] == map), "%s: and it is said of that dungeon (%s)" % [id, _heard[103]])
	var theirs: WorldProgress = r.clients[0].s.client.progress
	check(theirs.heard_calls == 1 << WorldProgress.boss_of_call(id) and theirs.call_refusal(id, PALADIN) == Crafting.WHY_CALL_PAID, "%s: a guest's bench knows" % id)
	_kill(r, [r.s.local, hm(r, r.clients[0]), hm(r, r.clients[1]), hm(r, r.clients[2])], map)
	var ore: StringName = &"ore_silver" if saint else &"ore_third"
	var got: Array = r.clients.map(func(c: Client) -> Array[int]: return _reward(hm(r, c).player, ore))
	check(f.defeated() and got == [[4, 1], [4, 1], [0, 0]] and f.data.drops.is_empty(), "%s: each who paid has a share (%s)" % [id, got])
	_free_rig(r)


## The host is gone and the guest plays on alone: he pays only where a boss of his own machine stands up for it.
func _check_host_lost(been_below: bool) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	main.set_physics_process(false)
	await await_frames(2)
	var progress: WorldProgress = main.world_progress()
	progress.fights.clear()  # a guest has none
	progress.defeat_boss()
	progress.heard_calls = 0
	main.arenas.clear()
	main.combat_views.clear()
	main.combat_on = false
	if not been_below:
		var d: GameWorld = main.worlds[Config.MAP_DUNGEON]
		main.remove_child(d)
		d.free()
		main.worlds.erase(Config.MAP_DUNGEON)
		main.add_dungeon(false)
	var p: Player = main.player
	for pair: Array in [[p.died, main._on_died], [p.respawn_due, main._on_respawn_due], [p.hurt, main._on_hurt]]:
		var sig: Signal = pair[0]
		var to: Callable = pair[1]
		if sig.is_connected(to.bind(p)):
			sig.disconnect(to.bind(p))  # a guest's are not
	p.inventory.add(ItemDB.MONEY, 100)
	var row: Crafting.Recipe = Crafting.recipe(LEADER)
	check(Crafting.refusal(row, p.class_id(), p.inventory, progress).is_empty(), "setup: as a guest he may ask")
	check(not Crafting.craft(row, p.class_id(), p.inventory, progress).ok() and _money(p) == 100, "with no boss of its own a machine takes no money")
	main.net.role = NetSession.Role.CLIENT
	main._on_net_ended("lost the host", NetSession.EXIT_FAILED)
	var bench: Crafting.StationAt = Crafting.StationAt.new()
	bench.kind = Crafting.RELIC
	main.open_crafting(bench)
	var i: int = main.hud.crafting.recipes.find(row)
	check_eq(i >= 0, been_below, "alone again (been below: %s): the row is there with a boss only" % been_below)
	if i >= 0:
		main.craft_row(i)
		check(_money(p) == 60 and main.arenas[Config.MAP_DUNGEON].boss.called, "paid, and it stands")
	main.get_parent().remove_child(main)
	main.free()


## Paid, the world written to its file, closed and opened by a host again: it still waits, who paid is known, another class may pay.
func _check_reopened() -> void:
	var r: Rig = _bench_rig([PALADIN])
	_pays(r, [r.clients[0]])
	var file: PackedByteArray = WorldSave.capture(r.host.live_world("rig", 1))
	_free_rig(r)
	var saved: WorldSave.Saved = WorldSave.read(file)
	if not check(saved.ok(), "the file reads (%s)" % saved.error):
		return
	var opener: NetSavesTest = NetSavesTest.new()
	opener.tree = tree
	r = opener._rig_with(MINER, saved, null)
	var f: BossFight = r.host.boss_fight()
	f.frozen = true
	check(f.called and f.sim.state == BossSim.State.SLEEP and f.pillars.all(func(p: BossFight.Pillar) -> bool: return p.whole()) and r.host.world_progress().paid == PackedInt32Array([_bit(PALADIN), 0, 0]),
		"opened: it waits in its room, and who paid is known (%s, %s)" % [BossSim.STATE_NAMES[f.sim.state], r.host.world_progress().paid])
	var bench: Vector2i = r.surface.data.altar_rect.position + Vector2i(-1, 6)
	var who: Array[String] = [PALADIN, ARCHER]
	for i: int in who.size():
		var c: Client = _join(r, 101 + i, who[i], Arena.spawn_feet(bench + Vector2i(i, 1)))
		hm(r, c).player.inventory.add(ItemDB.MONEY, 100)
		hm(r, c).inventory_dirty = true
	_tick(r, 2 * r.delay + 6)
	_pays(r, r.clients.duplicate())
	check(_money(hm(r, r.clients[0]).player) == 100 and _money(hm(r, r.clients[1]).player) == 60, "the paladin has paid, the archer pays now (%d, %d)" % [
		_money(hm(r, r.clients[0]).player), _money(hm(r, r.clients[1]).player)])
	_kill(r, [r.s.local, hm(r, r.clients[0]), hm(r, r.clients[1])])
	check(_reward(hm(r, r.clients[0]).player) == [4, 1] and _reward(hm(r, r.clients[1]).player) == [4, 1], "both have their reward")
	_free_rig(r)
