extends "res://tests/test_net_combat.gd"
## v21, the session halves of the playtest's words that need the wire, in one process (the rig of tests/test_net_combat.gd: the real
## SessionHost and SessionClient flows, their messages handed over in order):
##   - the room's names: every client signs its character's name before its hello; the host keeps everyone's and sends them (the roster: to a
##     joiner after its welcome, to the others before its joined), so every machine says who came in and who left (NetSession.room_changed)
##     with its name, and the pause menu lists the room (together-7)
##   - where a client's death bag fell goes to it as it dies (the stash: night-6's dead screen line and respawn note)
##   - every member starts with its class weapon in hand (start-1), on the host and on its owner's machine
##   - a friend's HP and its going down reach a client in the state batches (together-1, together-2: already so; pinned here)
##   - the name of deeds each goes by (Vow.shown) rides with those names: one gained in the session is news to the others, once and for all who gained in
##     one message; one brought along, or chosen among those he has, only changes the list
## The codecs' edges are here too (their garbage: tests/test_net.gd).


func run() -> Array[String]:
	_check_codecs()
	await _check_names()
	_check_deeds()
	await _check_bag()
	await _check_friend_vitals()
	return failures


func _check_codecs() -> void:
	check_eq(NetProtocol.decode_sign(NetProtocol.encode_sign("fern_2")), "fern_2", "sign: a name round trip")
	check_eq(NetProtocol.decode_sign(NetProtocol.encode_sign("")), "", "sign: none")
	var long: String = "a".repeat(Config.SAVE_NAME_MAX)
	check_eq(NetProtocol.decode_sign(NetProtocol.encode_sign(long)), long, "sign: the longest name")
	check_eq(NetProtocol.encode_sign("Fern"), PackedByteArray([0, 0]), "sign: a name the store would not write goes as none")
	for bad: PackedByteArray in [PackedByteArray(), PackedByteArray([3, 0x41, 0x42, 0x43, 0]), PackedByteArray([2, 0x61, 0]), PackedByteArray([1, 0x61]),
			PackedByteArray([1, 0x61, 0, 0]), PackedByteArray([1, 0x20, 0]),
			PackedByteArray([Config.SAVE_NAME_MAX + 1] + Array(long.to_ascii_buffer()) + [0x61, 0])]:
		check(NetProtocol.decode_sign(bad).is_empty() and NetProtocol.sign_deed(bad) == -1, "sign: %s does not read: no name" % [bad])
	_check_deed_bytes()
	var names: Dictionary[int, String] = {0: "hostc", 2: "", 8: "bob"}
	var r: NetProtocol.RosterMsg = NetProtocol.decode_roster(NetProtocol.encode_roster(names))
	check(r.ok and r.names == names, "roster: round trip (%s)" % [r.names])
	var good: PackedByteArray = NetProtocol.encode_roster(names)
	var cut: PackedByteArray = good.slice(0, good.size() - 1)
	var extra: PackedByteArray = good.duplicate()
	extra.append(0)
	for bad: PackedByteArray in [PackedByteArray(), cut, extra, PackedByteArray([1, Config.MAX_PLAYERS, 0, 0]), PackedByteArray([2, 1, 0, 0, 1, 0, 0]), PackedByteArray([1, 1, 0]),
			PackedByteArray([Config.MAX_PLAYERS + 1])]:
		check(not NetProtocol.decode_roster(bad).ok, "roster: %s refused" % [bad])
	var st: NetProtocol.StashMsg = NetProtocol.decode_stash(NetProtocol.encode_stash(Config.MAP_DUNGEON2, Vector2i(71, 53)))
	check(st.ok and st.map == Config.MAP_DUNGEON2 and st.cell == Vector2i(71, 53), "stash: round trip")
	var far: PackedByteArray = NetProtocol.encode_stash(Config.MAP_DUNGEON, Config.WIDE_DUNGEON_SIZE - Vector2i.ONE)
	check(NetProtocol.decode_stash(far, DungeonSet.WIDE).ok and not NetProtocol.decode_stash(far).ok, "stash: R112, a tile only a wide dungeon has")
	st = NetProtocol.decode_stash(NetProtocol.encode_stash(-1, Vector2i(5, 5)))
	check(st.ok and st.map == -1, "stash: no bag fell")
	for bad: PackedByteArray in [NetProtocol.encode_stash(Config.MAP_DUNGEON, Config.DUNGEON_SIZE), PackedByteArray([0, 0, 0, 0]),
			PackedByteArray([Config.MAP_COUNT, 0, 0, 0, 0]), PackedByteArray([NetProtocol.STASH_NONE, 1, 0, 0, 0])]:
		check(not NetProtocol.decode_stash(bad).ok, "stash: %s refused" % [bad])


func _check_deed_bytes() -> void:
	for id: StringName in NamesKo.VOWS:
		check_eq(NetProtocol.DEEDS.count(id), 1, "%s has one number" % id)
		for fresh: bool in [false, true]:
			var b: int = NetProtocol.deed_byte(id, fresh)
			check(b > 0 and b <= 255 and NetProtocol.deed_of(b) == id and NetProtocol.deed_is_new(b) == fresh, "%s, fresh %s: round trip" % [id, fresh])
	check_eq(NetProtocol.DEEDS.size(), NamesKo.VOWS.size(), "and nothing else has")
	var past: int = NetProtocol.DEEDS.size() + 1
	for b: int in [0, past, 127, NetProtocol.DEED_NEW, NetProtocol.DEED_NEW | past, 255]:
		check(NetProtocol.deed_of(b).is_empty() and not NetProtocol.deed_is_new(b), "%d: none, and nobody's news" % b)
		var r: NetProtocol.RosterMsg = NetProtocol.decode_roster(PackedByteArray([2, 0, 1, 0x61, b, 3, 1, 0x62, 1]))
		check(r.ok and r.names == ({0: "a", 3: "b"} as Dictionary[int, String]) and r.deeds == ({0: &"", 3: NetProtocol.DEEDS[0]} as Dictionary[int, StringName])
			and r.fresh.is_empty(), "a roster with a %d in it still has everybody's names" % b)
		check_eq(NetProtocol.decode_sign(PackedByteArray([1, 0x61, b])), "a", "and so does a sign")
	var deeds: Dictionary[int, StringName] = {2: &"few_wounds", 8: &"first_leader"}
	var full: NetProtocol.RosterMsg = NetProtocol.decode_roster(NetProtocol.encode_roster({0: "hostc", 2: "", 8: "bob"}, deeds, [8]))
	check(full.ok and full.deeds == ({0: &"", 2: &"few_wounds", 8: &"first_leader"} as Dictionary[int, StringName]) and full.fresh == ([8] as Array[int]), "roster: the names of deeds")


static func _with(names: Array[StringName]) -> CharacterSave.Sheet:
	var out: CharacterSave.Sheet = CharacterSave.Sheet.new()
	out.vow.names = names.duplicate()
	return out


## Records NetSession.deeds_told of session `s`: the players who just gained a name, one entry a telling.
static func _hear_deeds(s: NetSession) -> Array[Array]:
	var heard: Array[Array] = []
	s.deeds_told.connect(func(fresh: Array[int]) -> void: heard.append(fresh))
	return heard


## The signs a client's own machine sent go to the host.
static func _sign(r: Rig, c: Client) -> int:
	var n: int = 0
	for msg: Array in c.s.take_for(1):
		if msg[1] == "sign":
			var payload: PackedByteArray = msg[2]
			r.host.on_sign(c.peer, payload)
			n += 1
	return n


func _check_deeds() -> void:
	var wait: int = SessionHost.DEEDS_WAIT_TICKS + 2
	var r: Rig = _rig("paladin")
	var host_heard: Array[Array] = _hear_deeds(r.s)
	var host_vow: Vow = Vow.new()
	var bob: Client = _join_named(r, 101, "archer", "bob", _with([&"few_wounds", &"first_ambush"]))
	var cara: Client = _join_named(r, 102, "cleric", "cara")
	var bob_heard: Array[Array] = _hear_deeds(bob.s)
	var cara_heard: Array[Array] = _hear_deeds(cara.s)
	_tick(r, wait)
	var at: int = r.s.local.slot
	var bobs: int = hm(r, bob).slot
	var caras: int = hm(r, cara).slot
	check(r.s.deeds[bobs] == &"first_ambush" and cara.s.deeds[bobs] == &"first_ambush" and bob.s.deeds[bobs] == &"first_ambush" and cara.s.deeds[at].is_empty(),
		"the name he came with is in everyone's list (%s)" % cara.s.deeds)
	check(host_heard.is_empty() and bob_heard.is_empty() and cara_heard.is_empty(), "and is no news to anybody")
	check_eq(PauseMenu.room_rows(cara.s)[bobs], NamesKo.room_line("bob", "archer", false, &"first_ambush"), "the pause menu has it")
	var bob_vow: Vow = bob.s.character.vow.copy()
	bob.s.tell_deeds(bob_vow)
	check_eq(_sign(r, bob), 0, "nothing new: nothing sent")
	# Three win together, a few ticks apart.
	bob_vow.done_first(&"first_leader")
	bob.s.tell_deeds(bob_vow)
	check_eq(_sign(r, bob), 1, "bob tells of his")
	_tick(r, 7)
	host_vow.done_first(&"first_leader")
	r.s.tell_deeds(host_vow)
	_tick(r, 20)
	var cara_vow: Vow = Vow.new()
	cara_vow.done_first(&"first_leader")
	cara.s.tell_deeds(cara_vow)
	check_eq(_sign(r, cara), 1, "and cara of hers")
	check(bob_heard.is_empty(), "not each by itself")
	_tick(r, wait)
	check_eq(host_heard, [[bobs, caras]] as Array[Array], "the host heard of both at once, not of his own")
	check_eq(bob_heard, [[at, caras]] as Array[Array], "bob of the two others")
	check_eq(cara_heard, [[at, bobs]] as Array[Array], "cara too")
	check(cara.s.deeds.values().all(func(id: StringName) -> bool: return id == &"first_leader"), "all three lists have it (%s)" % cara.s.deeds)
	_tick(r, wait)
	check(host_heard.size() == 1 and bob_heard.size() == 1, "said once")
	# Chosen among those he has: the list only. Told again as if new: no news either.
	bob_vow.turn(&"bow_t2", "archer")
	bob.s.tell_deeds(bob_vow)
	check_eq(_sign(r, bob), 1, "bob goes by another of his")
	_tick(r, wait)
	check(cara.s.deeds[bobs] == &"few_wounds" and cara_heard.size() == 2 and cara_heard[1].is_empty(), "cara's list has it, and it is no news (%s)" % [cara_heard])
	for i: int in 3:
		r.host.on_sign(bob.peer, NetProtocol.encode_sign("mallory", NetProtocol.deed_byte(&"first_leader", true)))
		_tick(r, wait)
	check(cara_heard.all(func(fresh: Array) -> bool: return not fresh.has(bobs) or fresh == cara_heard[0]) and cara.s.names[bobs] == "bob",
		"said to be new over and over: no news twice, and no other character's name")
	var bad: int = r.s.bad_messages
	r.host.on_sign(bob.peer, PackedByteArray([1, 0x61]))
	check(r.s.bad_messages == bad + 1 and r.s.deeds[bobs] == &"first_leader", "one that does not read is counted, and changes nothing")
	# Who comes later has the lists as they are, and another in his place none of it.
	var dave: Client = _join_named(r, 103, "miner", "dave", _with([&"few_wounds", &"first_ambush"]))
	var dave_heard: Array[Array] = _hear_deeds(dave.s)
	check(dave.s.deeds[bobs] == &"first_leader" and dave.s.deeds[caras] == &"first_leader", "dave has the others' (%s)" % dave.s.deeds)
	var dave_vow: Vow = dave.s.character.vow.copy()
	dave_vow.turn(&"pickaxe_t2", "miner")
	dave.s.tell_deeds(dave_vow)
	check_eq(_sign(r, dave), 1, "dave chooses another of his as soon as he is in")
	_tick(r, wait)
	var daves: int = hm(r, dave).slot
	check(cara.s.deeds[daves] == &"few_wounds" and cara_heard.all(func(fresh: Array) -> bool: return not fresh.has(daves)), "what he brought along is no news then either (%s)" % [cara_heard])
	bob.ticking = false
	r.host.on_peer_disconnected(bob.peer)
	_tick(r, 2)
	check(not r.s.deeds.has(bobs) and not cara.s.deeds.has(bobs), "bob is gone, his name of deeds too")
	var erin: Client = _join_named(r, 104, "herbalist", "erin")
	_tick(r, wait)
	check(hm(r, erin).slot == bobs and cara.s.deeds[bobs].is_empty() and dave_heard.all(func(fresh: Array) -> bool: return fresh.is_empty()), "erin in his place has none, and dave heard no news")
	check_eq(cara.s.bad_messages + dave.s.bad_messages + erin.s.bad_messages, 0, "no malformed message")
	_free_rig(r)


## A client of `class_id` named `name` joining as peer `peer` the way a real one does (on_opened: its style, its sign, its hello), welcomed.
func _join_named(r: Rig, peer: int, class_id: String, name: String, brings: CharacterSave.Sheet = null) -> Client:
	var c: Client = Client.new()
	c.peer = peer
	c.surface = _world(Config.MAP_SURFACE, false)
	c.dungeon = _world(Config.MAP_DUNGEON, false)
	c.dungeon.visible = false
	c.s = CaptureSession.new()
	c.s.name = StringName("ClientNet%d" % peer)
	add_node(c.s)
	c.s.set_physics_process(false)
	c.s.set_process(false)
	c.s.world = c.surface
	c.s.worlds = {Config.MAP_SURFACE: c.surface, Config.MAP_DUNGEON: c.dungeon}
	c.s.options = CliOptions.new()
	c.s.options.class_id = class_id
	c.s.options.character_name = name
	c.s.role = NetSession.Role.CLIENT
	c.s.client = SessionClient.new(c.s)
	r.clients.append(c)
	if brings != null:
		c.s.character = brings
	c.s.client.on_opened()
	for msg: Array in c.s.take_for(1):
		var kind: String = msg[1]
		var payload: PackedByteArray = msg[2]
		match kind:
			"style":
				r.host.on_style(peer, payload)
			"sign":
				r.host.on_sign(peer, payload)
			"hello":
				r.host.on_hello(peer, payload)
	for i: int in 6:
		_tick(r)
		if c.s.active:
			break
	return c


## Records NetSession.room_changed of session `s` as "+name/class" and "-name/class".
static func _listen(s: NetSession) -> PackedStringArray:
	var heard: PackedStringArray = []
	s.room_changed.connect(func(joined: bool, name: String, class_id: String) -> void:
		heard.append("%s%s/%s" % ["+" if joined else "-", name, class_id]))
	return heard


## together-7: the names go round, everyone hears who came and went (the players already there are not news to a joiner).
func _check_names() -> void:
	var r: Rig = _rig("paladin")
	r.s.names[r.s.local.slot] = "hostc"
	var host_heard: PackedStringArray = _listen(r.s)
	var bob: Client = _join_named(r, 101, "archer", "bob")
	var bob_heard: PackedStringArray = _listen(bob.s)
	_tick(r, 2)
	check(bob.s.active, "bob is in")
	# start-1: every member starts with its class weapon in hand, the host's own too; the owner has the selection (its inventory message).
	for row: Array in [["the host's own", r.s.local.player], ["the host's bob", hm(r, bob).player], ["bob's own", bob.s.local.player]]:
		var who: Player = row[1]
		var held: ItemStack = who.inventory.stack_at(who.inventory.selected)
		check(who.inventory.selected == Config.START_WEAPON_SLOT and held != null and held.id == Combat.class_weapon(who.class_id()),
			"start-1: %s holds its class weapon (slot %d: %s)" % [row[0], who.inventory.selected, held.id if held != null else &"-"])
	check_eq(bob.s.names, {0: "hostc", 1: "bob"} as Dictionary[int, String], "bob has everyone's names, his own too")
	var cara: Client = _join_named(r, 102, "cleric", "")
	var cara_heard: PackedStringArray = _listen(cara.s)
	_tick(r, 2)
	check_eq(host_heard, PackedStringArray(["+bob/archer", "+/cleric"]), "the host heard both come in")
	check_eq(bob_heard, PackedStringArray(["+/cleric"]), "bob heard cara come in (no name: her class says it)")
	check(cara_heard.is_empty() and cara.s.names.size() == 3, "cara: the players already there are not news; she has their names")
	var dave: Client = _join_named(r, 103, "miner", "dave")
	_tick(r, 2)
	check(bob_heard.has("+dave/miner") and cara_heard.has("+dave/miner"), "dave's name came with his joined (%s, %s)" % [bob_heard, cara_heard])
	var bob_slot: int = hm(r, bob).slot
	bob.ticking = false
	r.host.on_peer_disconnected(bob.peer)
	_tick(r, 2)
	check(host_heard.has("-bob/archer") and cara_heard.has("-bob/archer") and dave.s.names.has(bob_slot) == false,
		"bob left: everyone heard his name, and it is gone from the room (%s)" % [cara_heard])
	check_eq(bob.s.bad_messages + cara.s.bad_messages + dave.s.bad_messages, 0, "no malformed message")
	# The pause menu lists the room: the names, the classes.
	var rows: PackedStringArray = PauseMenu.room_rows(cara.s)
	check_eq(rows, PackedStringArray([NamesKo.room_line("hostc", "paladin", false), NamesKo.room_line("", "cleric", true),
		NamesKo.room_line("dave", "miner", false)]), "the pause menu's room (%s)" % [rows])
	_free_rig(r)


## night-6: a client that dies learns where its bag fell (or that none did), the host's own player too.
func _check_bag() -> void:
	var r: Rig = _rig("paladin")
	var c: Client = _join(r, 101, "archer")
	var bags: Array[Array] = []
	c.s.death_bag.connect(func(map: int, cell: Vector2i) -> void: bags.append([map, cell]))
	var host_bags: Array[Array] = []
	r.s.death_bag.connect(func(map: int, cell: Vector2i) -> void: host_bags.append([map, cell]))
	var m: NetMember = hm(r, c)
	m.player.inventory.add(&"stone_a", 6)
	m.player.take_hit(Config.PLAYER_HP_MAX * 2)
	check(r.host.die_on_leave(m), "c1 goes down and dies (the host's death: SessionHost._died)")
	_tick(r, 3)
	if check_eq(bags.size(), 1, "c1 was told where its bag fell"):
		var at: Vector2i = bags[0][1]
		var map: int = bags[0][0]
		check(map == Config.MAP_SURFACE and r.surface.data.get_value(WorldData.Layer.PLACEABLE, at) == WorldData.PLACEABLE_BAG,
			"on the surface, where the bag lies (%s)" % [bags[0]])
	r.s.local.player.inventory.clear()
	r.s.local.player.take_hit(Config.PLAYER_HP_MAX * 2)
	check(r.host.die_on_leave(r.s.local), "the host's own player dies")
	check_eq(host_bags, [[-1, Vector2i.ZERO]] as Array[Array], "with nothing to drop: no bag, and it is told so")
	check_eq(c.s.bad_messages, 0, "no malformed message")
	_free_rig(r)


## together-1, together-2: a client has a friend's HP from the state batches (the bar over its head, CombatView.friend_bar_shown) and its
## going down (Main._note_friends_down reads the same vitals). Already so since M4b; pinned here.
func _check_friend_vitals() -> void:
	var r: Rig = _rig("paladin")
	var c: Client = _join(r, 101, "archer")
	_tick(r, 2)
	r.s.local.player.take_hit(30)
	_tick(r, 12)
	c.s.client.draw_others()
	var host_there: Player = c.s.members[r.s.local.slot].player
	check(host_there.vitals.hp < Config.PLAYER_HP_MAX and CombatView.friend_bar_shown(host_there),
		"the client has the host's HP below full: its bar shows (%d)" % host_there.vitals.hp)
	_tick(r, 60)  # past the hit's invulnerable ticks
	r.s.local.player.take_hit(Config.PLAYER_HP_MAX * 2)
	check_eq(r.s.local.player.vitals.life, Vitals.Life.DOWN, "the host goes down")
	_tick(r, 12)
	c.s.client.draw_others()
	check_eq(host_there.vitals.life, Vitals.Life.DOWN, "and the client has it down")
	_free_rig(r)
