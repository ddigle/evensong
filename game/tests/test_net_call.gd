extends "res://tests/test_net_boss.gd"
## A boss called back in a session (docs/design/foes.md §3; WorldProgress.pay_call, BossFight._give_call_reward), in one process (the rig of
## tests/test_net_boss.gd): the first who pays at the relic bench has it stand up on every machine, the other classes pay for their own until it wakes,
## each once; whoever paid gets a reward at its fall, there or not, nobody else does; a call and its payments go through the host's file.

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
	_check_reopened()
	return failures


## The host (a miner) and a client of each of `classes` by a relic bench up on the surface with money for a call each, the leader dead below.
func _bench_rig(classes: Array[String]) -> Rig:
	_heard.clear()
	var r: Rig = _rig(MINER)
	var bench: Vector2i = r.surface.data.altar_rect.position + Vector2i(-1, 6)
	put_bench(r, bench)
	_listen(0, r.s)
	for i: int in classes.size():
		var c: Client = _join(r, 101 + i, classes[i], Arena.spawn_feet(bench + Vector2i(i, 1)))
		_listen(c.peer, c.s)
	r.s.local.player.teleport(Arena.spawn_feet(bench + Vector2i(-1, 1)))
	r.host.world_progress().defeat_boss()
	var f: BossFight = r.host.boss_fight()
	f.frozen = true
	f.sim.state = BossSim.State.DEAD
	f.sim.state_ticks = NetProtocol.boss_death_ticks()
	for slot: int in r.s.slots():
		var m: NetMember = r.s.members[slot]
		m.player.inventory.add(ItemDB.MONEY, 100)
		m.inventory_dirty = true
	_tick(r, 2 * r.delay + 6)
	return r


func _listen(peer: int, s: NetSession) -> void:
	_heard[peer] = []
	s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _heard[peer].append([note, cell, n, map]))


func _asks(c: Client) -> void:
	c.action = NetBot.Action.new()
	c.action.op = Main.craft_request(Crafting.index_of(LEADER))


func _pays(r: Rig, who: Array[Client]) -> void:
	for c: Client in who:
		_asks(c)
	_tick(r, 2 * r.delay + 4)
	for c: Client in who:
		c.action = null
	_tick(r, 2 * r.delay + 2)


static func _money(p: Player) -> int:
	return p.inventory.count_of(ItemDB.MONEY)


static func _bit(class_id: String) -> int:
	return 1 << Config.CLASSES.find(class_id)


## [ore, crystals] in `p`'s bag.
static func _reward(p: Player) -> Array[int]:
	var crystals: int = 0
	for c: StringName in Element.CRYSTALS:
		crystals += p.inventory.count_of(c)
	return [p.inventory.count_of(&"ore_iron"), crystals]


static func _note(note: int, n: int, cell: Vector2i = Walls.NO_CELL) -> Array:
	return [note, cell, n, Config.MAP_DUNGEON]


## All of them down before the boss, awake and killed by the host's blow.
func _kill(r: Rig, down: Array[NetMember]) -> void:
	var f: BossFight = r.host.boss_fight()
	for m: NetMember in down:
		r.host.move_to_map(m, Config.MAP_DUNGEON)
		m.player.teleport(DungeonGen.arrival_point(f.data))
	_tick(r, 10 + 2 * r.delay)
	f.wake(r.host.players_on(Config.MAP_DUNGEON))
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
	check(mine.paid_by(WorldProgress.BOSS_LEADER) == _bit(PALADIN) and mine.heard_calls == LEADER_BIT and Crafting.refusal(row, PALADIN, bag, mine) == Crafting.WHY_CALLED
		and arch.s.client.progress.call_refusal(LEADER, ARCHER) == "", "his bench says so, the archer's lets him pay")
	_pays(r, [pal])
	check(_money(hm(r, pal).player) == 60 and hm(r, pal).refused(Crafting.WHY_CALLED) == 1, "not twice")
	_pays(r, [arch])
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
