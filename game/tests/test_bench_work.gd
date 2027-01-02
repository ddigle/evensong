extends "res://tests/test_sfx.gd"
## Another's work at a station, on the screen of who stands by (BenchWork): its own sound once, embers off an anvil and not off a workbench, more of them for a
## blow in time and for the first silver; the element's light over the circle, and bits off a friend whose gear broke; of his own work he hears and sees nothing of this; the wire's bytes; and nothing of it is told alone.



func run() -> Array[String]:
	_check_who_is_told()
	_sfx = Sfx.new()
	add_node(_sfx)
	_sfx.open = true
	await _check_seen()
	_put_back()
	_sfx.get_parent().remove_child(_sfx)
	_sfx.free()
	return failures


func _work(a: Arena, p: Player, id: StringName, rect: Rect2i, did: BenchWork.Did = BenchWork.Did.MADE) -> Arena.Burst:
	var n: int = a.bursts.size()
	BenchWork.tell(a, p, Crafting.recipe(id), rect, did)
	return a.bursts.back() if a.bursts.size() > n else null


func _check_who_is_told() -> void:
	var a: Arena = K.kind_arena(C.open_world(Vector2i(40, 20)))
	var p: Player = add_node(Player.new()) as Player
	p.setup(a.data, "miner", C.feet(Vector2i(12, 10)))
	var at: Rect2i = Rect2i(10, 9, 2, 1)
	var foot: Vector2 = Vector2(11, 10) * Config.TILE
	var b: Arena.Burst = _work(a, p, &"sword_t1", at)
	check(b != null and b.pos == foot and b.owner_id == p.get_instance_id() and BenchWork.HEARD[b.aim] == &"craft_anvil" and roundi(b.radius) == BenchWork.Did.HEATED, "a sword at the anvil")
	b = _work(a, p, &"sword_t1", at)
	check(b != null and BenchWork.HEARD[b.aim].is_empty() and roundi(b.radius) == BenchWork.Did.HEATED, "the next one right after it: told for its light alone")
	check(_work(a, p, &"ingot_iron", at) == null, "a bar right after it: not told")
	var pot: Rect2i = Rect2i(30, 9, 3, 1)
	for row: Array in [[&"potion_healing_common", BenchWork.Did.SIMMERS, BenchWork.Did.STIRRED], [&"potion_buff_common", BenchWork.Did.SIMMERS_BUFF, BenchWork.Did.STIRRED_BUFF],
			[&"potion_poison_common", BenchWork.Did.SIMMERS_POISON, BenchWork.Did.STIRRED_POISON]] as Array[Array]:
		var id: StringName = row[0]
		var hot: BenchWork.Did = row[1]
		var stirred: BenchWork.Did = row[2]
		a.now += BenchWork.GAP_TICKS
		b = _work(a, p, id, pot)
		check(b != null and BenchWork.HEARD[b.aim] == &"craft_alchemy" and roundi(b.radius) == hot, "%s: it simmers, in its colour" % id)
		a.now += BenchWork.GAP_TICKS
		b = _work(a, p, id, pot, stirred)
		check(b != null and BenchWork.HEARD[b.aim] == &"stir" and roundi(b.radius) == stirred, "%s: stirred" % id)
		b = _work(a, p, id, pot)
		check(b != null and BenchWork.HEARD[b.aim].is_empty() and roundi(b.radius) == hot, "%s: the next one right after the stir glows too, and is not heard" % id)
	check(_work(a, p, &"planks", Rect2i(20, 9, 2, 1)) != null, "at another station: told")
	a.now += BenchWork.GAP_TICKS
	check(_work(a, p, &"sword_t1", at) != null and _work(a, p, &"sword_t1", at, BenchWork.Did.STRUCK) != null, "a while later: told again; and the blow in time at once")
	for id: StringName in [&"meat_roast", &"mushroom_soup"] as Array[StringName]:
		if Crafting.recipe(id) != null and Crafting.recipe(id).station == Crafting.WORKBENCH:
			a.now += BenchWork.GAP_TICKS
			b = _work(a, p, id, at)
			check(b != null and BenchWork.HEARD[b.aim] == &"craft_food", "%s: cooked, not sawn" % id)
	for r: Crafting.Recipe in Crafting.recipes():
		a.now += BenchWork.GAP_TICKS
		b = _work(a, p, r.id, Rect2i() if r.station == Crafting.HAND else at)
		check((b == null) == (r.is_upgrade() or not r.call.is_empty()), "%s: told, but what all see anyway" % r.id)
		if b != null and r.station == Crafting.HAND:
			check_eq(b.pos, p.sim_position, "%s: by hand, where he stands" % r.id)
	a.now += BenchWork.GAP_TICKS
	check(_work(a, p, &"torch", Rect2i()) != null, "torches by hand")
	p.teleport(p.sim_position + Vector2(16, 0))
	check(_work(a, p, &"torch", Rect2i()) == null, "and more of them a step on: not told")
	# What is made at the circle is told with its colour (MadeView.answer's).
	for r: Crafting.Recipe in Crafting.recipes():
		if r.station != Crafting.CIRCLE:
			continue
		a.now += BenchWork.GAP_TICKS
		b = _work(a, p, r.id, at)
		var of: StringName = MadeView.element_of(r.output)
		var did: int = [BenchWork.Did.LIT, BenchWork.Did.FIRE, BenchWork.Did.ICE, BenchWork.Did.EARTH][Element.ALL.find(of) + 1]
		check(b != null and roundi(b.radius) == did, "%s: in the colour of '%s'" % [r.id, of])
	# What breaks, however it broke, is counted once (Inventory.broke), and nothing that only wore.
	var inv: Inventory = p.inventory
	inv.clear()
	inv.slots[0] = ItemStack.new(&"sword_t1", 1, 0, 2)
	inv.armor = ItemStack.new(&"armor_t1", 1, 0, 1)
	Gear.wear_weapon(inv, 0, &"sword_t1")
	check_eq(inv.broke, 0, "worn")
	Gear.wear_weapon(inv, 0, &"sword_t1")
	Gear.wear_weapon(inv, 0, &"sword_t1")
	check_eq(inv.broke, 1, "broken: once")
	Gear.wear_armor(inv)
	check_eq(inv.broke, 2, "by a hit")
	inv.slots[1] = ItemStack.new(&"bow_t1", 1, 0, 1)
	Gear.wear_on_death(inv, [inv.slots[1], inv.slots[0]] as Array[ItemStack])
	check_eq(inv.broke, 3, "by a death")
	for e: StringName in BenchWork.HEARD + ([&"hammer_hit"] as Array[StringName]):
		check(SfxTable.EVENTS.has(e) or e.is_empty(), "%s is a sound" % e)
	for e: StringName in Sfx.CRAFT_EVENTS.values():
		check(BenchWork.HEARD.has(e), "%s: every station has its sound" % e)


func _check_seen() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	await await_frames(1)
	var a: Arena = K.kind_arena(C.open_world(Vector2i(40, 20)))
	var me: Player = add_node(Player.new()) as Player
	me.setup(a.data, "paladin", C.feet(Vector2i(12, 10)))
	var friend: Player = add_node(Player.new()) as Player
	friend.setup(a.data, "miner", C.feet(Vector2i(13, 10)))
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = me
	await await_frames(1)
	check_eq(Feel.local_player(), me, "setup: on his screen")
	var none: Array[Player] = []
	var view: CombatView = view_on(a, none)
	var anvil: Rect2i = Rect2i(11, 9, 2, 1)
	var rows: Array[Array] = [[friend, &"sword_t1", BenchWork.Did.MADE, ["craft_anvil"], 1], [friend, &"sword_t1", BenchWork.Did.STRUCK, ["hammer_hit"], 2],
		[friend, &"armor_t2", BenchWork.Did.FIRST, ["craft_anvil", "hammer_hit"], Feel.FIRST_ORDER.size()], [friend, &"planks", BenchWork.Did.MADE, ["craft_wood"], 0],
		[me, &"sword_t1", BenchWork.Did.MADE, [], 0], [me, &"sword_t1", BenchWork.Did.STRUCK, [], 0], [me, &"armor_t2", BenchWork.Did.FIRST, [], 0],
		[friend, &"sword_t1_ice", BenchWork.Did.MADE, ["craft_relic"], 0], [me, &"sword_t1_ice", BenchWork.Did.MADE, [], 0],
		[friend, &"potion_poison_common", BenchWork.Did.STIRRED_POISON, ["stir"], 0], [me, &"potion_poison_common", BenchWork.Did.STIRRED_POISON, [], 0]]
	for row: Array in rows:
		forget()
		feel.played.clear()
		_sfx.clock_ms += 3000
		a.now += BenchWork.GAP_TICKS
		a.bursts.clear()
		var who: Player = row[0]
		var id: StringName = row[1]
		var did: BenchWork.Did = row[2]
		var what: String = "%s %s by %s" % [id, BenchWork.Did.find_key(did), "him" if who == me else "a friend"]
		check(_work(a, who, id, anvil, did) != null, what + ": told")
		for i: int in 3:
			view.sync(none)
			_sfx.clock_ms += 300
		var sounds: Array = heard().map(func(e: StringName) -> String: return String(e))
		sounds.sort()
		check_eq(str(sounds), str(row[3]), what + ": heard once, as it is")
		check_eq(feel.played.get(&"forged", 0), row[4], what + ": its embers")
		check_eq(feel.played.get(&"enchanted", 0), int(who == friend and (Crafting.recipe(id).station == Crafting.CIRCLE or did >= BenchWork.Did.STIRRED)), what + ": its light over the circle, or the pot")
	# One more right after: nothing is heard, and no embers.
	forget()
	feel.played.clear()
	a.bursts.clear()
	_work(a, friend, &"sword_t1", anvil)
	a.bursts.clear()
	_work(a, friend, &"sword_t1", anvil)
	for i: int in 3:
		view.sync(none)
		_sfx.clock_ms += 300
	check(a.bursts.size() == 1 and heard().is_empty() and not feel.played.has(&"forged"), "within the gap: its light alone (%s, %s)" % [heard(), feel.played])
	# His gear gave out: where he stands.
	for who: Player in [friend, me] as Array[Player]:
		forget()
		feel.played.clear()
		_sfx.clock_ms += 3000
		a.bursts.clear()
		who.inventory.broke = 2
		check(BenchWork.broke(a, who) and not BenchWork.broke(a, who) and a.bursts.size() == 1 and a.bursts[0].pos == who.sim_position, "broken: told once, there")
		for i: int in 3:
			view.sync(none)
			_sfx.clock_ms += 300
		check_eq(str(heard()), str([&"gear_break"] if who == friend else []), "a friend's is heard, his own is not here")
		check_eq(feel.played.get(&"other_broke", 0), int(who == friend), "and seen")
	# What came broken off the wire is nothing.
	forget()
	a.bursts.clear()
	a.add_burst(Arena.BurstKind.WORKED, C.feet(Vector2i(12, 9)), 200.0, 0, friend.get_instance_id()).aim = 250
	a.add_burst(Arena.BurstKind.WORKED, C.feet(Vector2i(12, 9)), 9.0, 0, friend.get_instance_id()).aim = 2
	view.sync(none)
	check(view.bursts.is_empty(), "no ring is drawn for it")
	cam.target = null
