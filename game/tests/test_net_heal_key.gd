extends "res://tests/test_net_potions.gd"
## ● R124: the drink key in a session (tests/test_heal_key.gd has the key alone): a guest's and the host's own, out of the bag past the hotbar; what the
## others see in his hand; the potion gone from its slot when the request comes; and what a client that asks for another slot gets.

const HEAL: StringName = &"potion_healing"
const AT: int = 12


func run() -> Array[String]:
	_check_wire()
	await _check_guest_drinks()
	await _check_cuts_swing()
	await _check_moved()
	await _check_wrong_slots()
	await _check_host_drinks()
	await _check_seen()
	return failures


static func _drink_key() -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.drink = true
	return a


## Member `m` has his class's weapon at hand (slot 0) and `n` potions in slot AT.
static func _load_up(m: NetMember, n: int) -> void:
	m.player.inventory.clear()
	m.player.inventory.slots[0] = ItemStack.new(&"sword", 1, ItemDB.Grade.NONE)
	m.player.inventory.slots[AT] = ItemStack.new(HEAL, n, ItemDB.Grade.COMMON)
	m.player.inventory.select(0)
	m.inventory_dirty = true


static func _refused(m: NetMember) -> int:
	var n: int = 0
	for why: String in m.ops_refused:
		n += m.ops_refused[why]
	return n


func _check_wire() -> void:
	for row: Array in [[0, true], [Config.HOTBAR_SLOTS, true], [Config.INVENTORY_SLOTS - 1, true], [Config.INVENTORY_SLOTS, false], [255, false]]:
		var slot: int = row[0]
		var f: NetProtocol.InputFrame = _op(NetProtocol.Op.USE, Config.MAP_SURFACE, Vector2i(3, 4), slot)
		f.seq = 1
		var back: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([f] as Array[NetProtocol.InputFrame]))
		check_eq(back.ok, row[1], "a USE of slot %d" % slot)
		if back.ok:
			check_eq(back.frames[0].slot, slot, "and its slot")
	check_eq(NetProtocol.OP_SIZES[NetProtocol.Op.USE], 7, "no byte more")


func _check_guest_drinks() -> void:
	for delay: int in [0, 6]:
		var r: Rig = _rig(HERB, false, {"paladin": 40})
		await await_frames(1)
		var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(south_of_altar(r, 3)), false)
		var w: Client = _join(r, 102, "archer", Arena.spawn_feet(south_of_altar(r, 5)), false)
		var m: NetMember = hm(r, c)
		_load_up(m, 2)
		_tick(r, 20)
		r.delay = delay
		_tick(r, 40)
		var mine: Player = c.s.local.player
		mine.heal_key_on = true  # Main's (_on_local_player_ready)
		check_eq([mine.inventory.count_of(HEAL), mine.held_id()], [2, &"sword"], "setup: his bag, the sword in hand")
		press(r, null, c, _drink_key())
		check(c.s.client.prediction.sim.action == Config.DRINK_ANIM and mine.action_item == HEAL, "delay %d: he drinks at once here (%s)" % [delay, mine.action_item])
		var seen: Dictionary[StringName, bool] = {}
		var there: Interpolation = w.s.members[m.slot].interp
		for i: int in PlayerSim.action_ticks(Config.DRINK_ANIM) + 2 * delay + 30:
			_tick(r)
			if there.latest().action == Config.DRINK_ANIM:
				seen[there.latest().held] = true
		check_eq(seen.keys(), [HEAL], "delay %d: another sees the bottle in his hand while he drinks" % delay)
		check_eq(there.latest().held, &"sword", "and his sword again after it")
		check_eq([m.player.vitals.hp, c.s.client.prediction.sim.vit.hp], [40 + Config.POTION_HEAL_HP[ItemDB.Grade.COMMON], 40 + Config.POTION_HEAL_HP[ItemDB.Grade.COMMON]], "healed, there and here")
		check_eq([m.player.inventory.count_of(HEAL), mine.inventory.count_of(HEAL), m.player.bottles_used, mine.bottles_used], [1, 1, 1, 1], "one gone, there and here, and counted")
		check_eq([m.player.inventory.selected, mine.inventory.selected, _refused(m)], [0, 0, 0], "the sword still in his slot, nothing refused")
		mine.ui_locked = true  # a window is open on his machine (Main._window_input)
		mine.ask_drink()
		_tick(r, PlayerSim.action_ticks(Config.DRINK_ANIM) + 2 * delay + 30)
		check_eq([m.player.inventory.count_of(HEAL), mine.inventory.count_of(HEAL), _refused(m)], [0, 0, 0], "and out of an open window the other")
		_free_rig(r)


## Pressed when his swing has landed, a guest's drink begins in the place of the rest of it on the host as on his screen, and the swing after it comes as much later.
func _check_cuts_swing() -> void:
	for delay: int in [0, 5]:
		var r: Rig = _rig(HERB, false, {"paladin": 40})
		await await_frames(1)
		var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(south_of_altar(r, 3)), false)
		var m: NetMember = hm(r, c)
		_load_up(m, 2)
		_tick(r, 20)
		r.delay = delay
		_tick(r, 40)
		var mine: Player = c.s.local.player
		mine.heal_key_on = true
		var lands: int = Player.impact_tick_of(&"sword", RigData.Anim.SWORD)
		var swing: int = PlayerSim.action_ticks(RigData.Anim.SWORD)
		var began: Array[Array] = [[], []]  # on his screen, on the host: [what, at which tick]
		for t: int in 2 * swing + PlayerSim.action_ticks(Config.DRINK_ANIM) + 20:
			var a: NetBot.Action = _drink_key() if began[0].size() == 1 and mine.action_anim == RigData.Anim.SWORD and mine.action_tick == lands + 3 else NetBot.Action.new()
			a.mouse = mine.sim_position + Vector2(0, 30)
			a.aiming = true
			a.use_held = true
			press(r, null, c, a)
			for i: int in 2:
				var p: Player = [mine, m.player][i]
				if p.action_anim >= 0 and p.action_tick == 0 and (began[i].is_empty() or began[i].back()[1] != r.s.tick - 1 or p.action_item != began[i].back()[0]):
					began[i].append([p.action_item, r.s.tick])
		var what: String = "%d ticks away: %s, %s" % [delay, began[0], began[1]]
		if not check(began[0].size() >= 3 and began[1].size() >= 3, "setup, " + what):
			continue
		for i: int in 2:
			var at: Array = began[i]
			var drinks_at: int = at[1][1] - at[0][1]
			var strikes_at: int = at[2][1] - at[0][1]
			var does: Array[StringName] = [at[1][0], at[2][0]]
			check(does[0] == HEAL and absi(drinks_at - lands - 4) <= 1, "he drinks when the blow has landed, " + what)
			check(does[1] == &"sword" and absi(strikes_at - swing - PlayerSim.action_ticks(Config.DRINK_ANIM)) <= 1, "and strikes again no sooner, " + what)
		check_eq([m.player.vitals.hp > 40, _refused(m), c.s.client.prediction.action_corrections], [true, 0, 0], "healed, nothing refused, all foreseen, " + what)
		_free_rig(r)


## The host's bag has changed since the guest's was sent.
func _check_moved() -> void:
	for how: String in ["another thing there", "nothing there", "moved while he drinks"]:
		var r: Rig = _rig(HERB, false, {"paladin": 40})
		await await_frames(1)
		var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(south_of_altar(r, 3)), false)
		var m: NetMember = hm(r, c)
		_load_up(m, 2)
		_tick(r, 20)
		r.delay = 8
		_tick(r, 40)
		var mine: Player = c.s.local.player
		mine.heal_key_on = true
		var told: Array[int] = []
		c.s.told.connect(func(note: int, tile: Vector2i, _number: int, _map: int) -> void:
			if note == NetProtocol.Note.CAME_TO_NOTHING:
				told.append(tile.x))
		if how == "moved while he drinks":
			press(r, null, c, _drink_key())
			tick_until(r, func() -> bool: return m.player.action_anim == Config.DRINK_ANIM, 40)
		m.player.inventory.slots[AT] = ItemStack.new(&"torch", 5, ItemDB.Grade.NONE) if how != "nothing there" else null
		if how != "nothing there":
			m.player.inventory.slots[AT + 1] = ItemStack.new(HEAL, 2, ItemDB.Grade.COMMON)
		if how != "moved while he drinks":
			press(r, null, c, _drink_key())
			check_eq(c.s.client.prediction.sim.action, Config.DRINK_ANIM, "%s: setup: he begins" % how)
		_tick(r, 100)
		if how == "moved while he drinks":
			check_eq([m.player.vitals.hp > 40, m.player.inventory.count_of(HEAL), m.player.inventory.count_of(&"torch")], [true, 1, 5], "%s: it is taken from where it is now" % how)
			check(told.is_empty(), "%s: nothing to say" % how)
		else:
			check_eq([m.player.vitals.hp, m.player.inventory.count_of(HEAL), m.player.inventory.count_of(&"torch"), m.player.bottles_used],
				[40, 0 if how == "nothing there" else 2, 0 if how == "nothing there" else 5, 0], "%s: nothing used, nothing put down" % how)
			check_eq(told, [SessionHost.LATE_WHYS.find(Potions.WHY_GONE)] as Array[int], "%s: he is told why" % how)
			check(m.player.action_anim < 0 and c.s.client.prediction.sim.action < 0, "%s: and nobody drinks" % how)
		_free_rig(r)


## What no key asks for: every other kind of thing past the hotbar, an empty slot, no slot at all. Nothing is used, put down, planted or thrown.
func _check_wrong_slots() -> void:
	var r: Rig = _rig(HERB, false, {"paladin": 40})
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(south_of_altar(r, 6)), false)
	var m: NetMember = hm(r, c)
	m.player.farming_on = true
	m.player.purify_on = true
	m.player.gear_on = true
	var at: Vector2i = Aim.feet_cell(m.player.sim_position) + Vector2i(0, 1)
	for id: StringName in [&"", &"torch", &"stone_wall", &"seed_healing", &"holy_water", &"potion_poison", &"potion_buff", &"meat", Meal.SOUP, &"sword", &"armor_t1", &"stone_a"] as Array[StringName]:
		m.player.inventory.clear()
		if not id.is_empty():
			m.player.inventory.slots[AT] = ItemStack.new(id, 1, ItemDB.normalize_grade(id))
		m.player.vitals.hp = 40  # (the altar gives some back meanwhile)
		var refused: int = _refused(m)
		var placed: PackedByteArray = r.surface.data.layers[WorldData.Layer.PLACEABLE].duplicate()
		for i: int in 40:
			host_frame(r, m, _op(NetProtocol.Op.USE if i == 0 else NetProtocol.Op.NONE, Config.MAP_SURFACE, at, AT))
		check(_refused(m) == refused + 1 and m.player.action_anim < 0 and m.player.vitals.hp <= 41, "'%s' past the hotbar: refused" % id)
		check(m.player.inventory.count_of(id) == int(not id.is_empty()) and r.surface.data.layers[WorldData.Layer.PLACEABLE] == placed, "'%s': still in the bag, nothing on the ground" % id)
	for slot: int in [Config.INVENTORY_SLOTS, 200, 255]:
		var was: int = _refused(m)
		host_frame(r, m, _op(NetProtocol.Op.USE, Config.MAP_SURFACE, at, slot))
		check_eq(_refused(m), was + 1, "slot %d: refused" % slot)
	_free_rig(r)


func _check_host_drinks() -> void:
	var r: Rig = _rig("paladin", false, {"paladin": 40})
	await await_frames(1)
	var c: Client = _join(r, 101, HERB, Arena.spawn_feet(south_of_altar(r, 3)), false)
	var m: NetMember = r.s.local
	_load_up(m, 1)
	m.player.heal_key_on = true
	_tick(r, 8)
	press(r, _drink_key())
	check_eq([m.player.action_anim, m.player.action_slot], [Config.DRINK_ANIM, AT], "the host's own key: he drinks")
	_tick(r, 6)
	check_eq(c.s.members[m.slot].interp.latest().held, HEAL, "his guest sees the bottle")
	_tick(r, 60)
	check_eq([m.player.vitals.hp, m.player.inventory.count_of(HEAL)], [40 + Config.POTION_HEAL_HP[ItemDB.Grade.COMMON], 0], "healed, one gone")
	_free_rig(r)


## A cleric drinks and casts with the same movement, and each is what the others see: with the key or a click on the bottle in his hand he drinks, and with that bottle in his
## hand all along his prayer is one (PlayerState.drinks). By what was in his hand alone, his click was a prayer.
func _check_seen() -> void:
	var rod: StringName = Combat.class_weapon("cleric")
	var r: Rig = _rig(HERB, false, {"cleric": 40})
	await await_frames(1)
	var c: Client = _join(r, 101, "cleric", Arena.spawn_feet(south_of_altar(r, 3)), false)
	var w: Client = _join(r, 102, "archer", Arena.spawn_feet(south_of_altar(r, 5)), false)
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	m.player.inventory.slots[0] = ItemStack.new(rod, 1, ItemDB.Grade.NONE)
	m.player.inventory.slots[1] = ItemStack.new(HEAL, 9, ItemDB.Grade.COMMON)
	m.inventory_dirty = true
	r.delay = 3
	_tick(r, 60)
	var mine: Player = c.s.local.player
	mine.heal_key_on = true
	var his: Player = w.s.members[m.slot].player
	for how: String in ["the key", "a click", "a prayer"]:
		press(r, null, c, _select(0 if how == "the key" else 1))
		m.player.vitals.hp = 40
		_tick(r, 80)
		check_eq(w.s.members[m.slot].interp.latest().held, rod if how == "the key" else HEAL, how + ": setup: what he holds")
		var act: NetBot.Action = _drink_key() if how == "the key" else click_at(mine.sim_position + Vector2(0, 30)) if how == "a click" else throw_at(mine.sim_position)
		press(r, null, c, act)
		check_eq(mine.action_anim, Config.DRINK_ANIM, how + ": setup: the same movement")
		c.action = null
		var drank: int = 0
		var prayed: int = 0
		var bottle: int = 0
		for t: int in 70:
			_tick(r)
			draw_at_rig_time(r, w)
			if his.action_anim == Config.DRINK_ANIM and his.action_tick > Player.SHOWN_LATE_TICKS:
				drank += int(his.sips())
				prayed += int(not his.sips())
				bottle += int(his.heard_item() == HEAL)
		check(bottle > 25 and (drank if how != "a prayer" else prayed) == bottle, "%s: another sees him drink for %d ticks and pray for %d" % [how, drank, prayed])
		check_eq(m.player.bottles_used, 1 if how == "the key" else 2, how + ": and that is what he did")
	_free_rig(r)
