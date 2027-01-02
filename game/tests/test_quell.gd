extends "res://tests/base_test.gd"
## A third dungeon's weapon puts out fire (docs/design/gear-third.md 1, Arena._quell): a plain blow that meets somebody, one fire, the nearest to his own feet
## within three tiles, a heretic's whole and the demon's by half and once; by hand and from afar, alone and through a host.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const SessionHostScript := preload("res://net/session_host.gd")
const DEMON_TICKS: int = 480


func run() -> Array[String]:
	_check_which()
	_check_blows()
	_check_demon()
	_check_shots()
	_check_host()
	await _check_game()
	return failures


func _check_which() -> void:
	_check_ids()
	ItemDB.set_trial(true)  # the thief's blades with them
	check(Gear.quells(ItemStack.new(&"dagger_t3", 1, 0)), "the thief's too")
	_check_ids()
	ItemDB.set_trial(false)


func _check_ids() -> void:
	for id: StringName in ItemDB.ids():
		var s: ItemStack = ItemStack.new(id, 1, 0)
		check_eq(Gear.quells(s), Config.GEAR_T3_BASE.has(Element.plain(id)) or Element.plain(id) == &"dagger_t3", "%s: whether it puts out fire" % id)
		if Gear.quells(s):
			check(NamesKo.item_does(id).contains("불 하나를 끕니다"), "%s: its card says so" % id)
			s.durability = 0
			check(not Gear.quells(s), "%s: not broken" % id)
	check(not Gear.quells(null), "nothing in hand")


func _player(d: WorldData, c: Vector2i, class_id: String = "paladin") -> Player:
	var p: Player = add_node(Player.new()) as Player
	p.setup(d, class_id, C.feet(c))
	return p


func _blow(a: Arena, p: Player, quells: bool = true) -> void:
	for h: HereticSim in a.heretics:
		h.pos = p.sim_position + Vector2(18, 0)  # the last one knocked it back
	a.player_attack(p, &"sword", Combat.aim_code(Vector2.RIGHT), [p] as Array[Player], 255, 1, &"", Talents.NONE, quells)


static func _at(a: Arena) -> Array[float]:
	var out: Array[float] = []
	for f: Arena.Fire in a.fires:
		out.append(f.pos.x - 200.0)
	return out


func _check_blows() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 24))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, Vector2i(12, 10))
	p.sim_position = Vector2(200, 168)
	for dx: float in [-66.0, -30.0, 67.0, 69.0]:  # 20 px wide each: the last ends 49 px from him
		a._lay_fire(p.sim_position + Vector2(dx, 0), 1)
	_blow(a, p)
	check_eq(a.fires.size(), 4, "a blow in the air puts out nothing")
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(18, 0), HereticSim.KNIFE)
	h.stun_ticks = 6000
	h.hp = 10000
	_blow(a, p, false)
	check_eq(a.fires.size(), 4, "nor silver")
	_blow(a, p)
	check_eq(_at(a), [-66.0, 67.0, 69.0] as Array[float], "the nearest to his feet goes out")
	check(a.bursts.any(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.FIRE_OUT and b.owner_id == p.get_instance_id()), "seen and heard going out")
	_blow(a, p)
	_blow(a, p)
	_blow(a, p)
	check_eq(_at(a), [69.0] as Array[float], "one each blow, and none farther than three tiles")
	check_eq(K.stat(a, "fires_quelled"), 3, "counted")
	# two at once: still one
	a.fires.clear()
	a.spawn_heretic(p.sim_position + Vector2(18, 4), HereticSim.KNIFE).hp = 10000
	a._lay_fire(p.sim_position + Vector2(-30, 0), 1)
	a._lay_fire(p.sim_position + Vector2(-34, 0), 1)
	_blow(a, p)
	check_eq(a.fires.size(), 1, "one blow that meets two: one fire")
	# behind a wall
	a.fires.clear()
	a._lay_fire(Vector2(168, 168), 1)
	C.block_row(d, 10, 11, 12)
	check(not Combat.ground_clear(d, p.sim_position, Vector2(168, 168)), "setup: something between")
	_blow(a, p)
	check_eq(a.fires.size(), 1, "one behind a wall burns on")


func _check_demon() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 24))
	var a: Arena = K.kind_arena(d)
	a.logging = true
	var p: Player = _player(d, Vector2i(12, 10))
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(18, 0), HereticSim.KNIFE)
	h.stun_ticks = 6000
	h.hp = 10000
	a._lay_fire(p.sim_position + Vector2(-30, 0), 1, DEMON_TICKS, 22.0, 30, true)
	a._lay_fire(p.sim_position + Vector2(-50, 0), 1, DEMON_TICKS, 22.0, 30, true)
	a.shot_events.clear()
	_blow(a, p)
	var near: Arena.Fire = a.fires[0]
	check(a.fires.size() == 2 and near.quelled and near.ticks == DEMON_TICKS - Config.QUELL_TICKS and not a.fires[1].quelled, "the demon's burns on, four seconds less")
	check(a.shot_events.size() == 1 and a.shot_events[0].kind == NetProtocol.ShotEvent.Kind.GROUND and a.shot_events[0].id == near.id and a.shot_events[0].ticks == near.ticks,
		"the clients are told how long it has now")
	_blow(a, p)
	check(near.ticks == DEMON_TICKS - Config.QUELL_TICKS and a.fires[1].quelled, "the next blow is the next one's: once a fire")
	_blow(a, p)
	check(a.fires.size() == 2 and K.stat(a, "fires_quelled") == 2, "and then there is none for it")
	# as many as the demon leaves: one for each blow still
	a.fires.clear()
	for i: int in 8:
		a._lay_fire(p.sim_position + Vector2(30, 0).rotated(TAU * i / 8), 1, DEMON_TICKS, 22.0, 30, true)
	for n: int in [1, 2, 3] as Array[int]:
		_blow(a, p)
		check_eq(a.fires.reduce(func(k: int, f: Arena.Fire) -> int: return k + int(f.quelled), 0), n, "eight round him, blow %d: one more" % n)
	# one half burnt down already
	a.fires.clear()
	a._lay_fire(p.sim_position + Vector2(-30, 0), 1, DEMON_TICKS, 22.0, 30, true)
	a.fires[0].age = DEMON_TICKS - Config.QUELL_TICKS
	a.shot_events.clear()
	_blow(a, p)
	check(a.fires.is_empty() and a.shot_events.size() == 1 and a.shot_events[0].kind == NetProtocol.ShotEvent.Kind.GROUND_END, "with four seconds left it goes out")


## Lets one shot of `item` go at a heretic 60 px away and steps it home; `p` walks off meanwhile.
func _check_shots() -> void:
	for row: Array in [["archer", &"bow"], ["cleric", &"holy_light"]]:
		var class_id: String = row[0]
		var item: StringName = row[1]
		for quells: bool in [true, false] as Array[bool]:
			var d: WorldData = C.open_world(Vector2i(60, 24))
			var a: Arena = K.kind_arena(d)
			var p: Player = _player(d, Vector2i(12, 10), class_id)
			var party: Array[Player] = [p]
			var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(60, 0), HereticSim.KNIFE)
			h.stun_ticks = 6000
			h.hp = 10000
			a.player_attack(p, item, Combat.aim_code(Vector2.RIGHT), party, 255, 1, &"", Talents.NONE, quells)
			a._lay_fire(h.pos, 0, 6000)  # under whom he strikes: not his own feet
			p.sim_position += Vector2(-60, 0)
			a._lay_fire(p.sim_position + Vector2(0, 30), 0, 235)
			a._lay_fire(p.sim_position + Vector2(0, 40), 0, 235)
			a._lay_fire(p.sim_position + Vector2(0, 69), 0, 235)  # its edge 49 px off
			var had: int = h.hp
			for i: int in 90:
				a.step(party)
			check(h.hp < had, "setup: %s landed" % item)
			check_eq([a.fires.size(), K.stat(a, "fires_quelled")], [3, 1] if quells else [4, 0], "%s (%s): as it lands, one by his own feet, where he is now" % [item, quells])
			for more: int in 2:
				h.pos = p.sim_position + Vector2(60, 0)
				a.player_attack(p, item, Combat.aim_code(Vector2.RIGHT), party, 255, 1, &"", Talents.NONE, quells)
				for i: int in 60:
					a.step(party)
			check_eq(a.fires.size(), 2 if quells else 4, "%s (%s): three tiles for him too, and no farther" % [item, quells])


func _check_host() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	var s: NetSession = NetSession.new()
	add_node(s)
	s.world = world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	var m: NetMember = s.add_member(2, 7, "paladin", Arena.spawn_feet(Vector2i(60, 52)), RigData.Dir.NORTH)
	m.gate = InputGate.new()
	host._equip(m)
	var a: Arena = K.kind_arena(world.data)
	host.arenas[m.map_id] = a
	_through(a, m.player, func(item: StringName) -> void: host._attack(m, item), "a guest's")


func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures", "--class=paladin"]))
	add_node(main)
	await await_frames(4)
	main.set_physics_process(false)
	main.ensure_combat(main.current_map)
	_through(main.arenas[main.current_map], main.player, func(item: StringName) -> void: main._attack(main.player, item), "alone")


func _through(a: Arena, p: Player, strike: Callable, whose: String) -> void:
	check(p.gear_on, "setup: %s, the gear's rules are on" % whose)
	for id: StringName in [&"sword_t2", &"sword_t3", &"sword_t3_ice"] as Array[StringName]:
		p.inventory.clear()
		p.inventory.slots[p.inventory.selected] = ItemStack.new(id, 1, 0)
		p.action_slot = p.inventory.selected
		p.action_item = id
		a.heretics.clear()
		a.fires.clear()
		var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(16, 0), HereticSim.KNIFE)
		h.hp = 10000
		h.stun_ticks = 600
		a._lay_fire(p.sim_position, 1)
		p.action_aim = Combat.aim_code(Vector2.RIGHT)
		strike.call(id)
		check(h.hp < 10000, "setup: %s %s struck" % [whose, id])
		check_eq(a.fires.is_empty(), Gear.is_third(id), "%s %s: whether the fire under him is out" % [whose, id])
