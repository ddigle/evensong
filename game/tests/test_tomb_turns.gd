extends "res://tests/test_tomb.gd"
## The second dungeon's tomb brought back (Tomb.KEY, Config.TOMB_TURNS): each time others are in it, by turns; the first press says who; the world keeps how
## often it was, and its reward and its root are as they were.

const NOTE_W: int = 344  # what the narrowest screen shows of a note's line


func run() -> Array[String]:
	_check_turn()
	_check_words()
	_check_renewed()
	for turn: int in [1, 2]:
		_check_packs_of(turn)
		_check_left_of(turn)
	_check_party_of()
	_check_driven()
	_dir = OS.get_temp_dir().path_join("evensong_test_tomb_turns_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	await _check_kept()
	SaveWorldTest._remove_dir(_dir)
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## World `s`'s tomb, brought back `times` times.
func _again(s: int, times: int) -> Made:
	var made: Made = _made(s)
	made.a.data.progress = WorldProgress.new()
	if times > 0:
		made.a.data.progress.tales[Tomb.KEY] = times
	return made


static func _kinds(of: Array[HereticSim]) -> Array[StringName]:
	var out: Array[StringName] = []
	for h: HereticSim in of:
		out.append(h.kind)
	return out


## The kinds of a pack of `n`, as they come.
static func _due(turn: int, n: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var kinds: Array = Config.TOMB_TURNS[turn]
	for i: int in n:
		out.append(kinds[i % kinds.size()])
	return out


func _check_turn() -> void:
	check_eq(Tomb.turn_of(null), 0, "a world without progress: the first")
	var p: WorldProgress = WorldProgress.new()
	var had: Array[int] = [Tomb.turn_of(p)]
	for i: int in 4:
		p.tales[Tomb.KEY] = i + 1
		had.append(Tomb.turn_of(p))
	check_eq(had, [0, 1, 2, 0, 1], "by turns, the first again after the last")
	check(Config.TOMB_TURNS[0] == [HereticSim.HOUND] and Config.TOMB_TURNS.size() == NamesKo.TOMB_INSIDE.size() + 1, "as it is found: hounds; words for each of the others")


func _check_words() -> void:
	for slot: int in [0, 8, NetProtocol.NO_SLOT]:
		for turn: int in Config.TOMB_TURNS.size():
			var n: int = Tomb.warning(slot, turn)
			check(n < 256 and Tomb.warned_by(n) == mini(slot, 15) and Tomb.warned_of(n) == turn, "slot %d, turn %d: a byte, and back" % [slot, turn])
			var words: String = NamesKo.told(NetProtocol.Note.TOMB_WARNED, n, Config.MAP_DUNGEON2)
			check(words == (NamesKo.TOMB_WARNED if turn == 0 else NamesKo.TOMB_INSIDE[turn - 1]) and UiText.width(words) <= NOTE_W, "turn %d: its words, one line (%d px)" % [turn, UiText.width(words)])
	check_eq(NamesKo.TOMB_HELD.size(), Config.TOMB_TURNS.size(), "a friend is told who is in it, whichever they are")
	for turn: int in Config.TOMB_TURNS.size():
		var who: String = NamesKo.friend_name("가나다라마바사아자차카타파하가나다라마바사아자차카타파하", "archer")
		var words: String = NamesKo.told(NetProtocol.Note.TOMB_WARNED, Tomb.warning(3, turn), Config.MAP_DUNGEON2, who)
		check(words.begins_with(who) and words.ends_with(NamesKo.TOMB_HELD[turn]) and UiText.width(words) <= NOTE_W, "turn %d: a friend's press: who it was, who is in it, one line (%d px)" % [turn, UiText.width(words)])


## Crystals bring it back: once more counted, no further than the file can hold; nothing is counted for who brings nothing back.
func _check_renewed() -> void:
	var made: Made = _again(1, 0)
	var a: Arena = made.a
	var p: WorldProgress = a.data.progress
	var inv: Inventory = made.p.inventory
	inv.add(&"crystal_ice", Config.TOMB_CRYSTALS)
	check(a.tomb.renew(a, made.p).is_empty() and p.tales.is_empty(), "shut as it was found: nothing to bring back")
	for row: Array in [[0, 1], [1, 2], [WorldProgress.TALE_MAX - 1, WorldProgress.TALE_MAX], [WorldProgress.TALE_MAX, WorldProgress.TALE_MAX]]:
		var had: int = row[0]
		var then: int = row[1]
		p.tales[Tomb.KEY] = had
		_apply(a.data, Tomb.edits(a.tomb.rect, WorldData.PLACEABLE_TOMB_EMPTY))
		inv.clear()
		inv.add(&"crystal_ice", Config.TOMB_CRYSTALS - 1)
		check(a.tomb.renew(a, made.p).is_empty() and p.tale(Tomb.KEY) == had, "%d: too few crystals" % had)
		inv.add(&"crystal_ice", 1)
		_apply(a.data, a.tomb.renew(a, made.p))
		check(_value(a.data, a.tomb.rect) == WorldData.PLACEABLE_TOMB_SEALED and p.tale(Tomb.KEY) == then, "%d: brought back, %d now" % [had, p.tale(Tomb.KEY)])
	a.data.progress = null
	_apply(a.data, Tomb.edits(a.tomb.rect, WorldData.PLACEABLE_TOMB_EMPTY))
	inv.add(&"crystal_ice", Config.TOMB_CRYSTALS)
	check(not a.tomb.renew(a, made.p).is_empty(), "a world without progress: brought back all the same")


## All its packs, the root with the last; won by that one's death alone, for the same reward.
func _check_packs_of(turn: int) -> void:
	for s: int in [1, 3]:
		var where: String = "turn %d, seed %d" % [turn, s]
		var made: Made = _again(s, turn)
		var a: Arena = made.a
		var t: Tomb = a.tomb
		var numbers: Array[int] = []
		a.told.connect(func(note: int, _cell: Vector2i, n: int) -> void:
			if note == NetProtocol.Note.TOMB_WARNED:
				numbers.append(n))
		_open(a, made.ps)
		check_eq(numbers, [Tomb.warning(NetProtocol.NO_SLOT, turn)], "%s: the first press says who" % where)
		var packs: int = 0
		while packs < Config.TOMB_PACKS:
			_run(a, made.ps, Config.TOMB_RISE_TICKS + LATE)
			packs += 1
			check_eq(_kinds(t.pack), _due(turn, Config.TOMB_PACK), "%s: pack %d" % [where, packs])
			check(t.pack.all(func(h: HereticSim) -> bool: return h.alive() and not h.elite and floor_has(made, h) and h.alert_ticks > 0), "%s: ordinary ones, in the room, after him" % where)
			for h: HereticSim in t.pack:
				if h.rooted():
					check(Ambush._seen(a, made.ps, h.pos), "%s: a root comes up in his sight" % where)
			check((t.root != null) == (packs == Config.TOMB_PACKS), "%s: the root with the last" % where)
			check_eq(a.heretics.filter(func(h: HereticSim) -> bool: return h.alive()).size(), Config.TOMB_PACK + int(t.root != null), "%s: nobody else" % where)
			if packs < Config.TOMB_PACKS:
				_kill(a, t.pack)
		check(t.root.elite and not t.pack.has(t.root), "%s: it is none of them" % where)
		_kill(a, t.pack)
		_run(a, made.ps, 2 * Config.TOMB_PACK_TICKS)
		check(t.is_open(a) and t._packs == 0, "%s: all of them dead but it: not won" % where)
		var had: int = _on_ground(a.data, &"ore_silver")
		_kill(a, [t.root] as Array[HereticSim])
		_run(a, made.ps, 1)
		check(_value(a.data, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY and _on_ground(a.data, &"ore_silver") - had >= 4, "%s: won, the same reward" % where)


## Left and come back to: those still there are its first pack, a root among them is no tomb's root, and one more pack comes with that.
func _check_left_of(turn: int) -> void:
	var made: Made = _again(3, turn)
	var a: Arena = made.a
	var t: Tomb = a.tomb
	_open(a, made.ps)
	_run(a, made.ps, Config.TOMB_RISE_TICKS + LATE)
	_kill(a, t.pack.slice(1))
	var first: HereticSim = t.pack[0]
	var kind: StringName = Config.TOMB_TURNS[turn][0]
	a.idle_tick()
	_run(a, made.ps, 2 * Config.TOMB_RISE_TICKS)
	check(t.root == null and t.pack == ([first] as Array[HereticSim]) and first.kind == kind, "turn %d: back to the one that was left (%s)" % [turn, first.kind])
	_kill(a, t.pack)
	_run(a, made.ps, Config.TOMB_RISE_TICKS + LATE)
	check(t.root != null and _kinds(t.pack) == _due(turn, Config.TOMB_PACK), "turn %d: it dead: the root with the last pack, the same kinds" % turn)
	_run(a, made.ps, 2 * Config.TOMB_PACK_TICKS)
	check_eq(_tombs(a), 1, "turn %d: one root" % turn)


## Four players: four times as many, a root to every four hounds; and those left standing hold the next pack back, whoever they are.
func _check_party_of() -> void:
	for turn: int in [1, 2]:
		var made: Made = _party(4)
		var a: Arena = made.a
		a.data.progress = WorldProgress.new()
		a.data.progress.tales[Tomb.KEY] = turn
		_open(a, made.ps)
		_run(a, made.ps, Config.TOMB_RISE_TICKS + 4 * LATE + 2 * Config.TOMB_STAGGER_TICKS)
		check_eq(_kinds(a.tomb.pack), _due(turn, 4 * Config.TOMB_PACK), "turn %d: four players' pack" % turn)
		var up: int = a.tomb.pack.filter(func(h: HereticSim) -> bool: return h.alive()).size()
		check(up > 0 and a.tomb._crowd(a) == up, "turn %d: all of them that are up count (%d)" % [turn, up])
		if turn == 1:  # they burst by one another in a few seconds
			continue
		_kill(a, a.tomb.pack.slice(Config.TOMB_CROWD + 1))
		_run(a, made.ps, Config.TOMB_PACK_TICKS)
		check(a.tomb._packs == Config.TOMB_PACKS - 1, "turn %d: eleven left: the next waits" % turn)


## One that does not see him comes round the tomb to him; a root stays.
func _check_driven() -> void:
	var made: Made = _again(1, 1)
	var a: Arena = made.a
	var at: Rect2i = a.tomb.rect
	_apply(a.data, Tomb.edits(at, WorldData.PLACEABLE_TOMB_OPEN))
	a.tomb._looked = true
	a.tomb._packs = 0
	made.p.sim_position = _before(at)
	var body: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(at.position.x + 1, at.position.y - 1)), HereticSim.BLOATED)
	var root: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(at.position.x, at.position.y - 1)), HereticSim.ROOT)
	var from: float = body.pos.distance_to(made.p.sim_position)
	var stood: Vector2 = root.pos
	_run(a, made.ps, Tomb.DRIVE_TICKS + 1)
	check(not body.march.is_empty() or body.has_target, "a body behind the tomb sets out")
	_run(a, made.ps, 6 * 60)
	check(body.has_target or body.pos.distance_to(made.p.sim_position) < from, "and comes to him")
	check(root.pos == stood and root.march.is_empty(), "a root is sent nowhere")


## The world's file: an old one says nothing of it, which is the first turn; the number stays with the world, beside names this build does not know.
func _check_kept() -> void:
	var flags: Array = ["--world=t", "--character=t", "--class=paladin", "--seed=7"]
	var main: Main = await _main(flags)
	check(not main.world_progress().tales.has(Tomb.KEY), "a new world: no word of it")
	main.world_progress().tales[&"of_a_later_build"] = 9
	_quit(main)
	main = await _main(flags)
	check(Tomb.turn_of(main.world_progress()) == 0 and main.world_progress().tale(&"of_a_later_build") == 9, "a file without it: hounds, and what it does not know stays")
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	for e: EditLog.WorldEdit in Tomb.edits(a.tomb.rect, WorldData.PLACEABLE_TOMB_EMPTY):
		main.worlds[Config.MAP_DUNGEON2].apply_edit(e)
	var t: Tomb = _stand_at(main)
	main.player.inventory.clear()
	main.player.inventory.add(&"crystal_ice", Config.TOMB_CRYSTALS)
	_step(main, 1)
	main.pick_up()
	_step(main, Tomb.SURE_FROM_TICKS + 1)
	main.pick_up()
	check(_value(a.data, t.rect) == WorldData.PLACEABLE_TOMB_SEALED and main.world_progress().tale(Tomb.KEY) == 1, "brought back by his own hand: once")
	_quit(main)
	main = await _main(flags)
	a = main.arenas[Config.MAP_DUNGEON2]
	check(main.world_progress().tale(Tomb.KEY) == 1 and main.world_progress().tale(&"of_a_later_build") == 9, "opened again: both numbers")
	t = _stand_at(main)
	a.spawning = false
	main.pick_up()
	check(main.hud._note_texts.has(NamesKo.TOMB_INSIDE[0]), "the first press says who (%s)" % [main.hud._note_texts])
	_step(main, Tomb.SURE_FROM_TICKS + 1)
	main.pick_up()
	_step(main, Config.TOMB_RISE_TICKS + LATE)
	check_eq(_kinds(t.pack), _due(1, Config.TOMB_PACK), "and they come")
	main.net.role = NetSession.Role.CLIENT
	var friend: NetMember = NetMember.new()
	friend.class_id = "archer"
	main.net.members[3] = friend
	main._on_told(NetProtocol.Note.TOMB_WARNED, t.rect.position, Tomb.warning(3, 1), Config.MAP_DUNGEON2)
	check(main.hud._note_texts.has(NamesKo.TOMB_FRIEND.format({"who": NamesKo.friend_name("", "archer"), "held": NamesKo.TOMB_HELD[1]})), "a friend's press at such a one: who it was, and who is in it (%s)" % [main.hud._note_texts])
	main.net.members.erase(3)
	main.net.role = NetSession.Role.OFFLINE
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=tomb:2"])))
	check(CliOptions.parse(PackedStringArray(["--test-room=tomb:2"])).errors.is_empty() and Tomb.turn_of(main.world_progress()) == 2, "--test-room=tomb:2")
	_quit(main)
