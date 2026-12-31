extends "res://tests/test_net_combat.gd"
## M13b: saving in sessions, in one process: the real SessionHost and SessionClient flows on the rig of tests/test_net_combat.gd (the host's
## messages captured and delivered in order), with ● R54 on (rig_duplicates false: one player per class). tests/test_net_keep.gd runs the
## real processes (the files, leaving and rejoining, the host restarting, four players).
##   - a joiner's character (the sheet before its hello, as SessionClient.on_opened sends it): the host's member holds exactly it (no start
##     kit), the client gets it back in its inventory message (the seen items too); without a sheet a joiner is a new character (the kit)
##   - the class rule: the host's own class is taken, a second archer is refused with the classes taken (the client's line names the free
##     ones), a leaver frees its class and its slot
##   - hostile characters refused as "character" with the reason (oversize, an unknown item, a count past the stack, a class the hello does
##     not say, another version) and nothing of them in the world; a sheet from a peer already in, a second sheet, a sheet whose peer left
##   - a version 14 hello after a sheet is refused as "version" (not "character"): what an older client hears
##   - the host's own saved character (NetSession.character) and a saved world opened by the host (NetSession.loaded): its sims as the file
##     had them, and the world the host writes again equals what it opened, section by section

const SaveWorldTest := preload("res://tests/test_save_world.gd")
const TestNet := preload("res://tests/test_net.gd")
const PALADIN: String = "paladin"
const ARCHER: String = "archer"
const CLERIC: String = "cleric"


func run() -> Array[String]:
	rig_duplicates = false
	await _check_join_with_character()
	await _check_new_character()
	await _check_class_rule()
	await _check_hostile_characters()
	await _check_old_hello()
	await _check_host_character()
	await _check_host_opens_world()
	return failures


## A client of `class_id` bringing `character` (null: a new one) joins as SessionClient.on_opened does it: its sheet (if any) and then its
## hello reach the host in that order; returns once welcomed (or refused: then c.s.over).
func _join_as_client(r: Rig, peer: int, class_id: String, character: CharacterSave.Sheet) -> Client:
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
	c.s.role = NetSession.Role.CLIENT
	c.s.character = character
	c.s.client = SessionClient.new(c.s)
	r.clients.append(c)
	c.s.client.on_opened()
	var order: PackedStringArray = []
	for msg: Array in c.s.take_for(1):
		var kind: String = msg[1]
		var payload: PackedByteArray = msg[2]
		order.append(kind)
		if kind == "sheet":
			r.host.on_sheet(peer, payload)
		elif kind == "style":
			r.host.on_style(peer, payload)  # 2-4a
		elif kind == "sign":
			r.host.on_sign(peer, payload)  # v21
		elif kind == "hello":
			r.host.on_hello(peer, payload)
	check_eq(order, PackedStringArray(["sheet", "style", "sign", "hello"] if character != null else ["style", "sign", "hello"]),
		"peer %d: the character, (2-4a) the colours and (v21) the name go before the hello (%s)" % [peer, ", ".join(order)])
	for msg2: Array in r.s.take_for(peer):
		if str(msg2[1]) == "refused":
			var refusal: PackedByteArray = msg2[2]
			c.s.client.on_refused(refusal)
			return c
		r.down.append([r.s.tick, peer, msg2[1], msg2[2]])
	for i: int in 6:
		_tick(r)
		if c.s.active:
			break
	_tick(r, 2)
	return c


## Every slot, the selection, the armour and its durability of `inv` are `c`'s.
func _holds(inv: Inventory, c: CharacterSave.Sheet) -> bool:
	if inv.selected != c.selected:
		return false
	for i: int in Config.INVENTORY_SLOTS:
		var a: ItemStack = inv.stack_at(i)
		var b: ItemStack = c.stacks[i]
		if not Storage.same_stack(a, b):  # format-29 (review): every field of a piece, its inscription and tempered uses too
			return false
	for i: int in c.worn.size():
		if not Storage.same_stack(inv.worn[i], c.worn[i]):  # format-29: the five other parts
			return false
	return Storage.same_stack(inv.armor, c.armor) and inv.hide_hat == c.hide_hat


func _check_join_with_character() -> void:
	var r: Rig = _rig(PALADIN)
	var bob: CharacterSave.Sheet = TestNet.rich_sheet(ARCHER)
	# format-29: a hat it hides, and something on every part (five armours called a hat, gloves, a bottom, shoes and a cloak while this joins:
	# this build has items of the first alone).
	TestNet.as_parts(true)
	for i: int in TestNet.PART_PIECES.size():
		bob.worn[i] = ItemStack.new(TestNet.PART_PIECES[i], 1, ItemDB.Grade.NONE, 20 + i)
	bob.worn[1].tempered = 2
	bob.hide_hat = true
	var c: Client = _join_as_client(r, 101, ARCHER, bob)
	TestNet.as_parts(false)
	check(member_of_peer(r, 101) != null and member_of_peer(r, 101).player.inventory.worn[0] != null and c.s.local != null
		and c.s.local.player.inventory.worn[4] != null and c.s.local.player.inventory.worn[4].durability == 24 and c.s.local.player.inventory.hide_hat,
		"format-29: what it wears on every part and its hidden hat reached the host and came back (the checks below compare each)")
	var m: NetMember = member_of_peer(r, 101)
	if not check(c.s.active and m != null, "a client with its character is welcomed (%s)" % c.s.end_reason):
		_free_rig(r)
		return
	check(_holds(m.player.inventory, bob), "the host's member holds exactly the character it brought (no start kit): %s" %
		m.player.inventory.describe())
	check(m.player.inventory.has_seen(&"stone_a") and m.player.inventory.has_seen(&"bow_t1"), "and what it has seen")
	check(_holds(c.s.local.player.inventory, bob), "the client got it back from the host: %s" % c.s.local.player.inventory.describe())
	check(c.s.local.player.inventory.has_seen(&"stone_a"), "with the seen items (the character it writes is the host's)")
	check(_log_has_line(r, "joined peer=101", "character=bob-2"), "the host's log names the character")
	check_eq(r.host.characters_in, 1, "one character came in")
	var back: CharacterSave.Sheet = CharacterSave.from_inventory("bob-2", ARCHER, c.s.local.player.inventory)
	check(_holds(c.s.local.player.inventory, back) and back.money() == 250, "what the client would write is what it brought (%s)" %
		back.describe())
	_free_rig(r)
	# M13 review (● game-concept §4 "월드마다 독립"): a veteran joiner (a whole hide carried in, the rare material in its seen list) registers
	# nothing in the host's world; a whole hide that comes into its inventory there does.
	var r2: Rig = _rig(PALADIN, false, {} as Dictionary[String, int], true)
	var vet: CharacterSave.Sheet = TestNet.rich_sheet(ARCHER)
	vet.stacks[2] = ItemStack.new(&"hide_fine", 1, ItemDB.Grade.NONE)
	vet.seen.append_array([&"hide_fine", Config.RARE_MATERIAL])
	var c2: Client = _join_as_client(r2, 103, ARCHER, vet)
	var col: Collection = r2.host.collection()
	_tick(r2, 3)
	if check(c2.s.active and col != null, "a veteran joins"):
		check_eq(col.count(), 0, "the host's collection: nothing registered from what the veteran carried in or has seen elsewhere")
		member_of_peer(r2, 103).player.inventory.add(&"hide_fine", 1)
		_tick(r2, 1)
		check(col.has(&"first_hide_fine") and col.count() == 1, "a whole hide gained in this world registers its entry")
	_free_rig(r2)


func _check_new_character() -> void:
	var r: Rig = _rig(PALADIN)
	var c: Client = _join_as_client(r, 102, CLERIC, null)
	var m: NetMember = member_of_peer(r, 102)
	if check(c.s.active and m != null, "a client without a character is welcomed"):
		var weapon: StringName = Config.CLASS_WEAPONS[CLERIC]
		check(m.player.inventory.stack_at(Config.START_WEAPON_SLOT) != null
			and m.player.inventory.stack_at(Config.START_WEAPON_SLOT).id == weapon, "a new character: the start kit (M12's way)")
		check(_log_has_line(r, "joined peer=102", "character=new"), "the host's log says new")
	_free_rig(r)


func _check_class_rule() -> void:
	var r: Rig = _rig(PALADIN)
	var p: Client = _join_as_client(r, 110, PALADIN, TestNet.rich_sheet(PALADIN))
	check(p.s.over and p.s.client.refused_reason == "class_taken" and member_of_peer(r, 110) == null,
		"● R54: a paladin cannot join a paladin host (%s)" % p.s.end_reason)
	check_eq(p.s.client.refused_taken, PackedStringArray([PALADIN]), "the refusal says the host's class is taken")
	check(p.s.end_reason.contains("free: miner, archer, cleric, herbalist"), "the client's line names the free classes (%s)" %
		p.s.end_reason)
	var a1: Client = _join_as_client(r, 111, ARCHER, null)
	check(a1.s.active, "an archer joins")
	var a2: Client = _join_as_client(r, 112, ARCHER, TestNet.rich_sheet(ARCHER))
	check(a2.s.over and a2.s.client.refused_reason == "class_taken", "a second archer is refused")
	check_eq(a2.s.client.refused_taken, PackedStringArray([PALADIN, ARCHER]), "the classes taken: paladin, archer")
	check(_log_has_line(r, "refused peer=112", "class=archer taken=paladin,archer"), "the host's log says so")
	var slot: int = member_of_peer(r, 111).slot
	r.host.on_peer_disconnected(111)
	check(member_of_peer(r, 111) == null and not r.host.roster.taken_classes().has(ARCHER), "the archer leaves: its class is free")
	var a3: Client = _join_as_client(r, 113, ARCHER, TestNet.rich_sheet(ARCHER))
	var m3: NetMember = member_of_peer(r, 113)
	check(a3.s.active and m3 != null and m3.slot == slot, "another archer takes the class and the slot (%s)" % a3.s.end_reason)
	check_eq(r.host.refusals.get("class_taken", 0), 2, "two refusals as class_taken")
	_free_rig(r)


func _check_hostile_characters() -> void:
	var r: Rig = _rig(PALADIN)
	var good: PackedByteArray = NetProtocol.encode_sheet(TestNet.rich_sheet(ARCHER))
	var huge: PackedByteArray = PackedByteArray()
	huge.resize(Config.NET_SHEET_MAX_BYTES * 4)
	var unknown: PackedByteArray = good.duplicate()
	unknown[5] = ItemDB.count() + 7
	var too_many: PackedByteArray = good.duplicate()
	too_many[5 + NetProtocol.GEAR_SLOT_BYTES + 1] = 255  # the money slot's count (after the bow's slot): past its stack (a negative count written as a byte)
	var older: PackedByteArray = NetProtocol.encode_sheet(TestNet.rich_sheet(ARCHER), NetProtocol.VERSION - 1)
	# format-29: a piece on a part that is not its own (every armour of this build is a top: none can be a hat), a worn flag this build has not.
	var hat_top: CharacterSave.Sheet = TestNet.rich_sheet(ARCHER)
	hat_top.worn[0] = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 9)
	var flagged: PackedByteArray = good.duplicate()
	var flags_at: int = good.size() - 1 - 1 - TestNet.rich_sheet(ARCHER).name.length() - 1 - NetProtocol.seen_bytes() - Talents.KINDS.size() - 1
	check_eq(good[flags_at], 0, "setup: the worn flags are where the test expects them, 0")
	flagged[flags_at] = 2
	var cases: Array = [
		[huge, ARCHER, "bytes, at most"], [unknown, ARCHER, "unknown item"], [too_many, ARCHER, "count 255"],
		[good, CLERIC, "the character's class is archer, the hello says cleric"], [older, ARCHER, "version %d" % (NetProtocol.VERSION - 1)],
		[NetProtocol.encode_sheet(hat_top), ARCHER, "hat holds armor_t1, which is worn as armor"], [flagged, ARCHER, "worn flags 2"],
	]
	var peer: int = 120
	var drops: int = r.surface.data.drops.size()
	var hash: String = r.surface.data.content_hash()
	for case: Array in cases:
		peer += 1
		var bytes: PackedByteArray = case[0]
		var class_id: String = case[1]
		var want: String = case[2]
		r.host.on_sheet(peer, bytes)
		r.host.on_hello(peer, NetProtocol.encode_hello(NetProtocol.class_index(class_id)))
		var msgs: Array[Array] = r.s.take_for(peer)
		var got: PackedByteArray = msgs[0][2] if msgs.size() == 1 else PackedByteArray()
		var refusal: NetProtocol.RefusalMsg = NetProtocol.decode_refusal_msg(got)
		check(msgs.size() == 1 and refusal.name == "character" and refusal.why.contains(want) and member_of_peer(r, peer) == null,
			"a hostile character is refused as character: %s (%s)" % [want, refusal.why])
	check(r.surface.data.drops.size() == drops and r.surface.data.content_hash() == hash and r.s.members.size() == 1,
		"nothing of them is in the world")
	var a: Client = _join_as_client(r, 130, ARCHER, TestNet.rich_sheet(ARCHER))
	var bad_before: int = r.s.bad_messages
	r.host.on_sheet(130, good)
	check(a.s.active and r.s.bad_messages == bad_before + 1, "a sheet from a player already in: malformed, ignored")
	r.host.on_sheet(131, good)
	r.host.on_sheet(131, good)
	check_eq(r.s.bad_messages, bad_before + 2, "a second sheet before the hello: malformed")
	r.host.on_peer_disconnected(131)
	check(not r.host.pending_sheets.has(131), "a peer that leaves before its hello takes its sheet with it")
	_free_rig(r)


## What a version 14 client hears from this host: its hello is 3 bytes as ever, so it is refused as "version" before anything else is read
## (even a sheet in front of it: a v14 client sends none, a hostile one gains nothing).
func _check_old_hello() -> void:
	var r: Rig = _rig(PALADIN)
	r.host.on_sheet(140, NetProtocol.encode_sheet(TestNet.rich_sheet(ARCHER)))
	r.host.on_hello(140, NetProtocol.encode_hello(NetProtocol.class_index(ARCHER), NetProtocol.VERSION - 1))
	var msgs: Array[Array] = r.s.take_for(140)
	var payload: PackedByteArray = msgs[0][2] if msgs.size() == 1 else PackedByteArray()
	check(msgs.size() == 1 and payload.size() == 1 and NetProtocol.decode_refusal(payload) == "version" and member_of_peer(r, 140) == null,
		"a version %d hello: refused as version in one byte (what it reads)" % (NetProtocol.VERSION - 1))
	# v29: the build before this one and the one after, each as it joins: its own version's sheet first, then its hello. The answer is the one
	# byte, nobody is in the room, and the sheet is never read (read, it would be refused as "character" with a reason behind it).
	var peer: int = 141
	for version: int in [NetProtocol.VERSION - 1, NetProtocol.VERSION + 1]:
		r.host.on_sheet(peer, NetProtocol.encode_sheet(TestNet.rich_sheet(ARCHER), version))
		r.host.on_hello(peer, NetProtocol.encode_hello(NetProtocol.class_index(ARCHER), version))
		var heard: Array[Array] = r.s.take_for(peer)
		var answer: PackedByteArray = heard[0][2] if heard.size() == 1 else PackedByteArray()
		check(heard.size() == 1 and answer.size() == 1 and NetProtocol.decode_refusal(answer) == "version" and member_of_peer(r, peer) == null
			and not r.host.pending_sheets.has(peer) and r.s.members.size() == 1,
			"a version %d sheet, then its hello: refused as version in one byte, nobody joined, the sheet not read" % version)
		peer += 1
	check(NetProtocol.encode_hello(0).size() == NetProtocol.HELLO_SIZE and NetProtocol.HELLO_SIZE == 3,
		"the hello stays 3 bytes (an older or newer host reads its version)")
	_free_rig(r)


func _check_host_character() -> void:
	var c: CharacterSave.Sheet = TestNet.rich_sheet(CLERIC)
	var r: Rig = _rig_with(CLERIC, null, c)
	check(_holds(r.s.local.player.inventory, c), "the host plays its own saved character: %s" % r.s.local.player.inventory.describe())
	check_eq(r.host.characters_in, 1, "counted")
	_free_rig(r)


## A world saved by the offline game (tests/test_save_world.gd's rich world, as the offline save writes it) opened by a host: the host's
## sims take it, and the world the host writes from its session equals the file it opened in every section but META's time and the surface
## map (the merchant may step aside for the host's own player: M8a's rule, as offline). A second open of the host's file writes the same
## file again (nothing drifts across a host restart).
func _check_host_opens_world() -> void:
	var helper: SaveWorldTest = SaveWorldTest.new()
	var rich: SaveWorldTest.Rig = helper._rich()
	failures.append_array(helper.failures)
	rich.quiesce()
	SaveWorldTest.fill_foes_cells(rich)  # format-29: the foes' cells, each with a value of its own (nothing in a session sets them)
	var file: PackedByteArray = rich.capture()
	var saved: WorldSave.Saved = WorldSave.read(file)
	if not check(saved.ok() and saved.fitted.is_empty(), "the rich world reads: %s %s" % [saved.error, "; ".join(saved.fitted)]):
		return
	var r: Rig = _rig_with(PALADIN, saved, null)
	var first: PackedByteArray = WorldSave.capture(r.host.live_world("rig", saved.ticks))
	var a: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(file)
	var b: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(first)
	# format-29: what the host has no sim for it hands back as the file had it (the third boss's record; a procession nobody is there to meet), and what its
	# arenas and its progress took it writes from them (the elites' rest, the heretics' marks, who paid for a call).
	var none: Dictionary[String, PackedByteArray] = SaveWorldTest.foes_none()
	var marks: PackedByteArray = []
	for at: int in SaveWorldTest.arena_marks_at(a["ARN0"]):
		marks.append(a["ARN0"][at])
	var marked: int = mini(marks.size(), SaveWorldTest.FOES_MARKS.size())
	check(marked > 0 and marks.slice(0, marked) == SaveWorldTest.FOES_MARKS.slice(0, marked) and a["ARN0"].decode_u32(a["ARN0"].size() - 4) == 1234
		and a["BOS3"] != none["BOS3"] and a["CALL"] != none["CALL"] and a["PROC"] != none["PROC"] and a["PROC"][1] == 1,
		"setup: the file has every foes' cell with a value of its own (%d heretics marked)" % marked)
	for tag: String in ["ARN0", "ARN1", "BOS3", "CALL", "PROC", "DGEN"]:
		check_eq(b.get(tag, PackedByteArray()), a.get(tag, PackedByteArray()), "format-29: the host writes %s back as the file had it" % tag)
	var host_arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	check(host_arena.elite_rest == 1234 and r.host.arenas[Config.MAP_DUNGEON].elite_rest == Config.HERETIC_ELITE_REST_TICKS
		and r.host.world_progress().boss3_defeated and r.host.world_progress().paid == PackedInt32Array([0x09, 0x1F, 0x04]),
		"format-29: the host's arenas go on with the file's rest, its progress has the third boss and who paid")
	var differ: PackedStringArray = []
	for tag: String in WorldSave.TAGS:
		if tag != "META" and tag != "MAP0" and a.get(tag, PackedByteArray()) != b.get(tag, PackedByteArray()):
			differ.append(tag)
	check(differ.is_empty(), "a host that opens a world writes it back the same: every sim section (differ: %s)" % ", ".join(differ))
	# The surface map (MAP0): only the merchant may have stepped aside (M8a's rule: the host's own player stands on its spawn slot). Every
	# other cell of every layer, the drops and the chests are the file's.
	var pristine: WorldData = WorldSave.read(file).maps[Config.MAP_SURFACE]
	var live: WorldData = r.surface.data
	var moved: PackedStringArray = []
	var other: PackedStringArray = []
	for layer: int in WorldData.LAYER_COUNT:
		var x: PackedByteArray = pristine.layers[layer]
		var y: PackedByteArray = live.layers[layer]
		for i: int in mini(x.size(), y.size()):
			if x[i] == y[i]:
				continue
			var c: Vector2i = Vector2i(i % pristine.size.x, i / pristine.size.x)
			if layer == WorldData.Layer.PLACEABLE and (x[i] == WorldData.PLACEABLE_MERCHANT or y[i] == WorldData.PLACEABLE_MERCHANT):
				moved.append("%d,%d:%d>%d" % [c.x, c.y, x[i], y[i]])
			else:
				other.append("layer %d %d,%d:%d>%d" % [layer, c.x, c.y, x[i], y[i]])
	var chests_same: bool = pristine.chests.size() == live.chests.size()
	for key: Vector2i in pristine.chests:
		chests_same = chests_same and live.chests.has(key) and live.chests[key].describe() == pristine.chests[key].describe()
	check(other.is_empty() and moved.size() <= 2 and pristine.drops.size() == live.drops.size() and chests_same
		and pristine.drop_serial == live.drop_serial, "the surface as the file had it but the merchant's step (moved %s, other %s)" % [
		", ".join(moved), ", ".join(other)])
	note("a host opening the rich world: the merchant %s" % (", ".join(moved) if not moved.is_empty() else "stayed"))
	var host_herd: Creatures = r.host.herd_on(Config.MAP_SURFACE)
	check(host_herd.list.size() == saved.herd.creatures.size() and host_herd.next_id == saved.herd.next_id, "the herd as saved (%d)" %
		host_herd.list.size())
	check(r.host.arenas[Config.MAP_SURFACE].heretics.size() == saved.arenas[Config.MAP_SURFACE].heretics.size(), "the heretics as saved")
	check(r.host.deaths == saved.deaths and r.host.prayer.prayers == saved.prayers, "the deaths and prayers counted")
	check(r.surface.data.progress.altar_tier == saved.maps[Config.MAP_SURFACE].progress.altar_tier and r.surface.data.progress.altar_tier > 0,
		"the altar's tier")
	_free_rig(r)
	var again: WorldSave.Saved = WorldSave.read(first)
	var r2: Rig = _rig_with(PALADIN, again, null)
	var second: PackedByteArray = WorldSave.capture(r2.host.live_world("rig", again.ticks))
	var c: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(second)
	var drift: PackedStringArray = []
	for tag: String in WorldSave.TAGS:
		if tag != "META" and b.get(tag, PackedByteArray()) != c.get(tag, PackedByteArray()):
			drift.append(tag)
	check(drift.is_empty(), "the host's file opened by a host again writes the same file (drift: %s)" % ", ".join(drift))
	note("a host opening the rich world: %d B in, %d B out" % [file.size(), first.size()])
	# format-29 (review 6): the file's procession is its night's, for a host as alone: through the dusk, the night and the dawn the host
	# writes it as the file had it while nobody is on the surface to go on with it (a file has one from dusk on: the dusk itself calls its own,
	# test_net_march), and when its clock is past its end (WorldProgress.day_began: its clock goes
	# round all the same) it writes none. An edge of the clock, never the hour it is.
	var dusk: int = Config.DAY_TICKS - Config.DUSK_TICKS
	var cycle: int = DayClock.cycle()
	var host_file: Callable = func() -> Dictionary[String, PackedByteArray]:
		return SaveWorldTest.sections_of(WorldSave.capture(r2.host.live_world("rig", again.ticks)))
	for row: Array in [[dusk + 5, "on in the dusk"], [Config.DAY_TICKS - 1, "the night falls"],
			[cycle - Config.DAWN_TICKS - 1, "the dawn comes"], [cycle - 2, "the dawn's last tick"]]:
		var from: int = row[0]
		r2.host.day.set_ticks(from)
		r2.host._step_day()
		var then: Dictionary[String, PackedByteArray] = host_file.call()
		check_eq([r2.host.day.ticks, then["PROC"]], [from + 1, a["PROC"]], "format-29: %s (tick %d, %s): the host writes the file's procession still" % [
			row[1], r2.host.day.ticks, DayClock.PHASE_NAMES[r2.host.day.phase()]])
	r2.host.day.pinned = true
	r2.host._step_day()
	var still: Dictionary[String, PackedByteArray] = host_file.call()
	check_eq([r2.host.day.ticks, still["PROC"]], [cycle - 1, a["PROC"]], "format-29: a clock that stands still on its last tick: nothing ends")
	r2.host.day.pinned = false
	var day_was: int = r2.host.world_progress().day
	r2.host._step_day()
	var ended: Dictionary[String, PackedByteArray] = host_file.call()
	check(r2.host.day.ticks == 0 and r2.host.world_progress().day == day_was + 1, "the host's clock is past its end: the next day, as alone")
	check_eq(ended["PROC"], none["PROC"], "format-29: the procession was that night's: the host writes none from here")
	check_eq(ended["ARN0"], c["ARN0"], "format-29: the surface's heretics as before: its priest is there, the torch a heretic carries stays its own")
	_free_rig(r2)


## A host rig like tests/test_net_combat.gd's _rig, with a saved world opened (its maps in the worlds, NetSession.loaded) and its own
## saved character (NetSession.character), set before on_opened as Main does. 2-4a: `flags` (func(CliOptions)) changes the host's flags first.
func _rig_with(host_class: String, saved: WorldSave.Saved, character: CharacterSave.Sheet, flags: Callable = Callable()) -> Rig:
	var r: Rig = Rig.new()
	r.surface = _world(Config.MAP_SURFACE, saved == null)
	r.dungeon = _world(Config.MAP_DUNGEON, saved == null)
	if saved != null:
		r.surface.load_data(saved.maps[Config.MAP_SURFACE])
		r.dungeon.load_data(saved.maps[Config.MAP_DUNGEON])
	r.dungeon.visible = false
	r.s = CaptureSession.new()
	r.s.name = &"HostNet"
	add_node(r.s)
	r.s.set_physics_process(false)
	r.s.set_process(false)
	r.s.world = r.surface
	r.s.worlds = {Config.MAP_SURFACE: r.surface, Config.MAP_DUNGEON: r.dungeon}
	if rig_dungeon2 or (saved != null and saved.maps.has(Config.MAP_DUNGEON2)):
		# 2-4b: as Main._add_dungeon2: the file's second dungeon, or the seed's (a file with one: always, as every host plays it now).
		r.dungeon2 = _world(Config.MAP_DUNGEON2, false)
		if saved != null and saved.maps.has(Config.MAP_DUNGEON2):
			r.dungeon2.load_data(saved.maps[Config.MAP_DUNGEON2])
		else:
			r.dungeon2.generate(r.surface.data.world_seed)
		r.dungeon2.visible = false
		r.s.worlds[Config.MAP_DUNGEON2] = r.dungeon2
	r.s.options = CliOptions.new()
	r.s.options.class_id = host_class
	r.s.options.test_no_spawns = true
	r.s.options.test_no_creatures = true
	r.s.options.test_no_spread = true  # 2-4a
	if flags.is_valid():
		flags.call(r.s.options)
	r.s.role = NetSession.Role.HOST
	r.s.give_allowed = true
	r.s.transport = OpenTransport.new()
	r.s.loaded = saved
	r.s.character = character
	r.host = SessionHost.new(r.s)
	r.s.host = r.host
	r.s.active = true
	r.host.on_opened()
	return r


func _log_has_line(r: Rig, start: String, part: String) -> bool:
	for line: String in r.s.logged:
		if line.begins_with(start.get_slice(" ", 0)) and line.contains(start.get_slice(" ", 1)) and line.contains(part):
			return true
	return false
