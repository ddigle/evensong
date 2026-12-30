extends "res://tests/base_test.gd"
## docs/design/gear-late.md "나" in a session. The host is asked for the plain call and his word that it was
## paid takes the vow; a guest, whose boss is a shadow without a record, sees what is asked and hears with the win whether it was kept; he is to be there
## from the boss's waking on, and to give half of his part. As tests/test_session_notes.gd: main.tscn offline, made a client with nothing on the wire.

const FEW: StringName = &"few_wounds"
const ASIDE: StringName = &"stepped_aside"
const ME: int = 1
const DOWN_THERE: int = Config.MAP_DUNGEON
const NIGHT: StringName = &"short_night"
const DRY: StringName = &"dry_flask"
const IRON: StringName = &"remembers_iron"
const Did := FightRecord.Did

var _main: Main = null
var _p: Player = null
var _f: BossFight = null


func run() -> Array[String]:
	_check_share()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(_main)
	await await_frames(2)
	_main.set_physics_process(false)
	_p = _main.player
	_p.local_input = false
	_main.ensure_combat(DOWN_THERE)
	_main.ensure_combat(Config.MAP_DUNGEON2)
	var role: NetSession.Role = _main.net.role
	var fights: Dictionary = _main.world_progress().fights.duplicate()
	_main.net.role = NetSession.Role.CLIENT
	_main.net.client = SessionClient.new(_main.net)
	var me: NetMember = NetMember.new()
	me.slot = ME
	me.player = _p
	me.class_id = _p.class_id()
	_main.net.members = {ME: me}
	_main.net.local = me
	_main.world_progress().fights.clear()  # a guest has none of his own
	_main.world_progress().defeat_boss()
	_main.world_progress().defeat_boss2()
	_main.world_progress().heard_calls = 0
	_check_asked()
	_check_fought()
	_check_absent()
	_check_saint()
	_check_file()
	_check_stale()
	_main.net.client = null
	_check_host()
	_main.net.local = null
	_main.net.members = {}
	_main.world_progress().fights.assign(fights)
	_main.net.role = role
	return failures


## Half of a part of the boss as it is with as many players, whatever was given; nothing is asked of one alone.
func _check_share() -> void:
	for n: int in [2, 4, 9] as Array[int]:
		check_eq(Vow.share(FEW, n), BossSim.hp_for(n) / (2 * n), "half a part of %d" % n)
	check_eq(Vow.share(FEW, 1), 0, "alone")
	for did: FightRecord.Did in FightRecord.Did.values() as Array[FightRecord.Did]:
		var r: FightRecord = FightRecord.new()
		r.people = 2
		r.add(ME, did, 7)
		check_eq(r.given(ME), 7 if did in [Did.DAMAGE, Did.DEBRIS, Did.HEALED, Did.WARDED] else 0, "%s counts" % Did.keys()[did])
	for given: int in [Vow.share(FEW, 2) - 1, Vow.share(FEW, 2)] as Array[int]:
		var r: FightRecord = _record(given)
		check_eq(Vow.missed(FEW, r, ME, "cleric"), "share" if given < Vow.share(FEW, 2) else "", "given %d" % given)
	var few: FightRecord = _record(0)
	few.people = 1
	check_eq(Vow.missed(FEW, few, ME, "cleric"), "", "alone nothing is asked of it")
	for why: String in ["absent", "share"] as Array[String]:
		var says: String = NamesKo.vow_broken(FEW, why, _record(100) if why == "share" else null, ME, "cleric")
		check(not says.contains("{") and (why != "share" or says.contains("100/%d" % Vow.share(FEW, 2))), "said: %s" % says)


## The record of a win by two, `who` having healed so much, taken `blows` and dashed through five.
func _record(given: int, who: int = ME, blows: int = 0, ticks: int = 60 * 60) -> FightRecord:
	var r: FightRecord = FightRecord.new()
	r.called = true
	r.people = 2
	r.ticks = ticks
	r.add(who, Did.HEALED, given)
	r.add(who, Did.BLOWS, blows)
	r.add(who, Did.NEAR, 5)
	return r


func _said(text: String) -> bool:
	return Array(_main.hud._note_texts).any(func(t: String) -> bool: return t.contains(text))


## Asks for the bench's row `id`, and what the host was asked for.
func _asks(id: StringName) -> StringName:
	_main._ticks_run += Config.NET_SWAP_WAIT_TICKS + 1  # an unanswered one is given up by then
	_main.net.local_ops.clear()
	_main.open_crafting(_bench())
	var row: int = _main.hud.crafting.recipes.find(Crafting.recipe(id))
	if check(row >= 0, "setup: %s has a row" % id):
		_main.craft_row(row)
	_main.close_crafting()
	var f: NetProtocol.InputFrame = _main.net.local_ops.back() if not _main.net.local_ops.is_empty() else null
	return Crafting.recipe_at(f.recipe).id if check(f != null, "setup: %s is asked for" % id) else &""


func _bench() -> Crafting.StationAt:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.RELIC
	return at


func _told(note: int, n: int = 0, map: int = DOWN_THERE) -> void:
	_main._on_told(note, Walls.NO_CELL, n, map)


func _check_asked() -> void:
	check_eq(_main._vows_open(), [FEW, ASIDE, NIGHT, DRY, IRON] as Array[StringName], "the leader's two and the saint's three")
	check(UiText.width(NamesKo.VOW_SHARE) <= Hud.note_room(Vector2i(480, 270)), "on one line: %s" % NamesKo.VOW_SHARE)
	_check_cards()
	check_eq(_asks(FEW), Config.CALL_LEADER, "the host is asked for the plain call")
	check(_main.vow.taken.is_empty(), "and nothing is taken before his word")
	_told(NetProtocol.Note.CALL_STANDS, ME + 1)
	check(_main.vow.taken.is_empty(), "nor by another's payment")
	_told(NetProtocol.Note.CALL_REFUSED, ME)
	check_eq(_asks(Config.CALL_LEADER), Config.CALL_LEADER, "refused, he asks for the plain one")
	_told(NetProtocol.Note.CALL_STANDS, ME)
	check(_main.vow.taken.is_empty(), "which takes no vow")
	for note: int in [NetProtocol.Note.CALL_STANDS, NetProtocol.Note.CALL_PAID] as Array[int]:
		_main.hud._note_texts.clear()
		_takes(FEW, note)
		check(_main.vow.world != _main.world_name and _said(NamesKo.vow_asks(FEW, _p.class_id())) and _said(NamesKo.VOW_SHARE), "said: %s" % str(_main.hud._note_texts))
	_takes(ASIDE)
	_main.vow.drop()
	_told(NetProtocol.Note.CALL_STANDS, ME)
	check(_main.vow.taken.is_empty(), "one ask, one answer: the next word takes none")
	# A second call before the first is answered is not sent: it would be paid for too, and its answer be taken for the first's.
	_asks(FEW)
	var sent: int = _main.net.local_ops.size()
	_main.open_crafting(_bench())
	_main.craft_row(_main.hud.crafting.recipes.find(Crafting.recipe(NIGHT)))
	check_eq([_main.net.local_ops.size(), _main._call_asked.vow], [sent, FEW], "one call at a time")
	_told(NetProtocol.Note.CALL_REFUSED, ME)
	_main.craft_row(_main.hud.crafting.recipes.find(Crafting.recipe(NIGHT)))
	check_eq([_main.net.local_ops.size(), _main._call_asked.vow], [sent + 1, NIGHT], "answered: the next")
	_main._call_asked = null
	_main.close_crafting()


## Every vow's card to every class, with the money and without it, and with what breaks it now: no taller than the others, and never silent on the half
## a part but where that last line takes its room.
func _check_cards() -> void:
	_main.open_crafting(_bench())
	var panel: CraftingPanel = _main.hud.crafting
	var was: String = panel.class_id
	var full: int = 0
	var tier: int = _main.world_progress().altar_tier
	_main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	_p.inventory.slots[7] = ItemStack.new(&"sword_t2", 1, 0)
	check(_main._day_vow().is_empty() and not panel.vows.any(Vow.of_day), "the day's: alone only")
	_p.inventory.slots[7] = null
	_main.world_progress().altar_tier = tier
	for class_id: String in Config.CLASS_WEAPONS.keys() + [Thief.ID]:
		panel.class_id = class_id
		for id: StringName in Config.VOWS:
			if Vow.boss_of(id) == Config.TOMB_ROOT:
				check(not panel.recipes.has(Crafting.recipe(id)), "%s: alone only" % id)
				continue
			check(UiText.width(NamesKo.vow_held(id, class_id)) <= 480 - 12, "%s, %s: on one line" % [id, class_id])
			for i: int in 4:
				_p.inventory.slots[9] = ItemStack.new(&"armor_t2", 1, 0) if i & 1 else null
				_p.inventory.slots[8] = ItemStack.new(ItemDB.MONEY, 99, 0) if i & 2 else null
				panel.selected = panel.recipes.find(Crafting.recipe(id))
				var card: InfoCard.Content = panel.card(_p)
				var said: String = str(card.blocks)
				var what: String = "%s, %s, %d" % [id, class_id, i]
				var tall: int = InfoCard.height_of(card, InfoCard.rows_of(card).size())
				check(tall <= InfoCard.BESIDE_MAX_H, "%s: its card is no taller than the others (%d)" % [what, tall])
				var holds: bool = said.contains(NamesKo.VOW_HOLDS.format({"held": NamesKo.held([&"armor_t2", 0])}))
				check_eq(holds, id == IRON and i == 3, "%s: what he breaks it with now" % what)
				check(said.contains(NamesKo.vow_asks(id, class_id)) and (holds or said.contains(NamesKo.VOW_SHARE) or said.contains(NamesKo.VOW_SHARE_SHORT) or id == ASIDE),
					"%s: its card says what it asks: %s" % [what, said])
				check_eq(said.contains(NamesKo.VOW_SHARE_NEAR), id == ASIDE, "%s: harder with others, said of the dashes only: %s" % [what, said])
				full += int(said.contains(NamesKo.VOW_SHARE))
	check(full > 0, "the whole of it where there is room (%d)" % full)
	note("the whole sentence on %d cards" % full)
	panel.class_id = was
	_main.close_crafting()
	_p.inventory.slots[8] = null
	_p.inventory.slots[9] = null


func _takes(id: StringName, note: int = NetProtocol.Note.CALL_STANDS) -> void:
	_asks(id)
	_told(note, ME)
	check_eq([_main.vow.taken, _main.vow.begun], [id, false], "taken with the host's word")


## The guest stands on `map`, a boss's; he is `state`. `heard`: the host's first word of that map has come.
func _goes(state: BossSim.State, heard: bool = true, map: int = DOWN_THERE) -> void:
	var combat: NetCombat = NetCombat.new()
	combat.map = map
	combat.arena = Arena.mirror(_main.worlds[map].data)
	combat.arena.boss = BossFight.mirror(combat.arena, _main.arenas[map].boss.site(), false, _main.arenas[map].boss.id)
	combat.last_tick = 0 if heard else -1
	_main.net.client.combat = combat
	_main.net.local.map_id = map
	_main._show_map(map)
	_f = combat.arena.boss
	_looks(state)


func _looks(state: BossSim.State) -> void:
	_f.sim.state = state
	_main._watch_vow_in_session(_f)


func _check_fought() -> void:
	var share: int = Vow.share(FEW, 2)
	var id: int = _p.get_instance_id()
	for row: Vector3i in [Vector3i(share, 0, 1), Vector3i(share - 1, 0, 0), Vector3i(share, Vow.number(FEW, "blows", _p.class_id()) + 1, 0)] as Array[Vector3i]:
		_main.vow = Vow.new()
		_main._vow_unsaved = false
		_takes(FEW)
		_goes(BossSim.State.SLEEP)
		check_eq([_main.vow.taken, _main.vow.begun, _main.hud.vow_line], [FEW, false, ""], "he sleeps: it waits")
		_looks(BossSim.State.CHASE)
		check(_main.vow.begun and _main._vow_unsaved, "awake: it has begun, and his file is to know")
		check_eq(_main.hud.vow_line, NamesKo.vow_held(FEW, _p.class_id()), "the line says what is asked")
		_main._vow_unsaved = false
		_looks(BossSim.State.DEAD)
		check_eq([_main.vow.taken, _main.hud.vow_line], [FEW, ""], "seen dead before the host's word: it waits for that")
		_main._on_fight_won(_record(row.x, id, row.y), false)
		_told(NetProtocol.Note.CALL_WON)
		check_eq([_main.vow.names.has(FEW), _main.vow.taken, _main._vow_unsaved], [row.z == 1, &"", row.z == 1], "given %d of %d, %d blows" % [row.x, share, row.y])
		check(not _said(NamesKo.VOW_WHY["absent"]), "and nothing more is said of it at his fall")
	_main.vow = Vow.new()


## Not there from the waking on: broken as he sees it, or at the boss's fall.
func _check_absent() -> void:
	for how: String in ["came late", "went and came back", "just come", "went home", "walks home", "down", "elsewhere", "not seen", "another world's"]:
		_main.vow = Vow.new()
		_main.hud._note_texts.clear()
		_takes(FEW)
		var why: String = "absent"
		if how == "came late":
			_goes(BossSim.State.CHASE)
		elif how == "elsewhere":
			_told(NetProtocol.Note.CALL_WON, 0, Config.MAP_DUNGEON2)
			check_eq(_main.vow.taken, FEW, "the other boss's fall is none of it")
			_told(NetProtocol.Note.CALL_WON)
		elif how == "not seen":  # a win told to one whose machine saw nothing of the fight
			_main._show_map(DOWN_THERE)
			_main._on_fight_won(_record(9999, _p.get_instance_id()), false)
		elif how == "just come":
			_goes(BossSim.State.SLEEP, false)  # how a shadow stands before the host's first word
			_main.net.client.combat.last_tick = 0
			_looks(BossSim.State.CHASE)
		else:
			_goes(BossSim.State.SLEEP)
			_looks(BossSim.State.CHASE)
			check(_main.vow.begun, "%s: setup" % how)
			if how == "went and came back":
				_main._show_map(Config.MAP_SURFACE)
				_main._watch_vow_in_session(null)
				check_eq([_main.vow.taken, _main.hud.vow_line], [FEW, ""], "away: no line")
				_goes(BossSim.State.CHASE)
			elif how == "went home":
				why = "reset"
				_looks(BossSim.State.SLEEP)
			elif how == "walks home":  # his one tick of sleep fell between two of the host's words
				why = "reset"
				_looks(BossSim.State.RETURN)
			elif how == "down":
				why = "fell"
				_p.vitals.life = Vitals.Life.DOWN
				_looks(BossSim.State.CHASE)
				_p.vitals.life = Vitals.Life.ALIVE
			else:
				_main.vow.world = "elsewhere"
				_looks(BossSim.State.SLEEP)
				_main._on_fight_won(_record(9999, _p.get_instance_id()), false)
				_told(NetProtocol.Note.CALL_WON)
				check_eq([_main.vow.taken, _main.vow.names.size()], [FEW, 0], "%s: nothing here touches it" % how)
				continue
		check(_main.vow.taken.is_empty() and _said(NamesKo.VOW_WHY[why]), "%s: broken, and said: %s" % [how, str(_main.hud._note_texts)])
	_main.vow = Vow.new()


## The saint's three, a guest's: what works on him or lies in his bag breaks it from the waking on, and is told him on the way; a bottle used in the fight
## too, one used before it does not, nor what another throws at him; the time is the host's word.
func _check_saint() -> void:
	var share: int = Vow.share(NIGHT, 2)
	check(share == BossSim.hp_of(BossSim.SAINT, 2) / 4 and share != Vow.share(FEW, 2), "a part of the saint")
	var told: String = NamesKo.VOW_WOULD_BREAK.format({"held": NamesKo.held([&"armor_t2", 0])})
	for row: Array in [[NIGHT, "", ""], [NIGHT, "late", "ticks"], [DRY, "", ""], [DRY, "bottle", "drank"], [DRY, "before", ""], [DRY, "buff", "held"], [DRY, "mate", ""], [IRON, "", ""],
			[IRON, "silver", "held"], [IRON, "put away", ""], [IRON, "bottle", ""], [IRON, "picked up", "held"]]:
		var id: StringName = row[0]
		var how: String = row[1]
		var what: String = "%s %s" % row.slice(0, 2)
		_main.vow = Vow.new()
		_asks(id)
		_told(NetProtocol.Note.CALL_STANDS, ME)
		check(_main.vow.taken.is_empty(), "%s: the leader's call is another" % what)
		_asks(id)
		_told(NetProtocol.Note.CALL_STANDS, ME, Config.MAP_DUNGEON2)
		check_eq(_main.vow.taken, id, "%s: taken" % what)
		if how in ["silver", "put away"]:
			_p.inventory.slots[9] = ItemStack.new(&"armor_t2", 1, 0)
		_main.hud._note_texts.clear()
		_goes(BossSim.State.SLEEP, true, Config.MAP_DUNGEON2)
		check_eq(_said(told), how in ["silver", "put away"], "%s: told on the way" % what)
		if how == "put away":
			_p.inventory.slots[9] = null
		_p.bottles_used += int(how == "before")
		if how == "buff":
			_p.vitals.buff_ticks = 120
		_looks(BossSim.State.CHASE)
		_p.bottles_used += int(how == "bottle")
		if how == "mate":  # another's flask broke on him
			_p.vitals.buff_ticks = 120
		if how == "picked up":
			_p.inventory.slots[9] = ItemStack.new(&"armor_t2", 1, 0)
		_looks(BossSim.State.CHASE)
		var why: String = row[2]
		check_eq(_main.vow.taken.is_empty(), why in ["drank", "held"], "%s: while they fight" % what)
		_main._on_fight_won(_record(share, _p.get_instance_id(), 0, Vow.number(NIGHT, "ticks", _p.class_id()) + int(how == "late")), true)
		_told(NetProtocol.Note.CALL_WON, 0, Config.MAP_DUNGEON2)
		check_eq([_main.vow.names.has(id), _main.vow.taken], [why.is_empty(), &""], "%s: %s" % [what, str(_main.hud._note_texts)])
		if not why.is_empty() and why != "held":
			check(_said(NamesKo.VOW_WHY[why].format({"seconds": Vow.number(id, "ticks", _p.class_id()) / Config.NET_TICK_RATE})), "%s: said: %s" % [what, str(_main.hud._note_texts)])
		_p.inventory.slots[9] = null
		_p.vitals.buff_ticks = 0
	_main.vow = Vow.new()


## A guest's vow and its world's mark go through his file.
func _check_file() -> void:
	_takes(FEW)
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "guest"
	c.class_id = _p.class_id()
	c.vow = _main.vow.copy()
	var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
	check(back.ok() and back.character.vow.taken == FEW and back.character.vow.world == _main._vow_world(), "read back: %s" % _main._vow_world())
	_main.vow = Vow.new()


## A vow from an earlier evening: gone when the call it was taken with is, once the host has said so, and when the one that stands now was paid by others
## alone. One whose call was heard to stand waits for the word of the win, whichever of the two comes first.
func _check_stale() -> void:
	var progress: WorldProgress = _main.world_progress()
	var paid: int = progress.paid_by(WorldProgress.BOSS_LEADER)
	for how: String in ["over", "another's", "his"] as Array[String]:
		var stood: bool = how == "his"
		progress.set_paid(WorldProgress.BOSS_LEADER, 1 << Config.CLASSES.find("archer" if how == "another's" else _p.class_id()))
		_main.vow = Vow.new()
		_main.vow.take(FEW, _main._vow_world())
		_main._vow_stands = false
		_main.world_progress().heard_calls = -1
		_main._watch_vow_in_session(null)
		check_eq(_main.vow.taken, FEW, "nothing heard yet: it is held")
		_main.world_progress().heard_calls = 1 << WorldProgress.BOSS_LEADER if how != "over" else 1 << WorldProgress.BOSS_SAINT
		_main._watch_vow_in_session(null)
		_main.world_progress().heard_calls = 0
		_main._watch_vow_in_session(null)
		check_eq(_main.vow.taken, FEW if stood else &"", "the call that stands: %s" % how)
	progress.set_paid(WorldProgress.BOSS_LEADER, paid)
	_main.vow = Vow.new()
	_takes(FEW)
	_main._watch_vow_in_session(null)
	check_eq(_main.vow.taken, FEW, "just paid, before the host's bits say it")
	_main.vow = Vow.new()


## The host has the record: his line has the numbers, and a blow too many breaks it at once.
func _check_host() -> void:
	_main.net.role = NetSession.Role.HOST
	_main.net.client = null
	_main.vow.take(FEW, _main._vow_world())
	check_eq(_main.vow.world, _main.world_name, "his own world, by its name")
	_f = _main.arenas[DOWN_THERE].boss
	_f.called = true
	var friend: Player = add_node(Player.new()) as Player
	_looks(BossSim.State.SLEEP)
	_f.wake([_p, friend] as Array[Player])
	_f.record.step([_p, friend] as Array[Player])
	check_eq([_f.sim.hp_max / (2 * _f.record.people), _f.record.people], [Vow.share(FEW, _f.record.people), 2], "a part is of the boss as it is")
	_main._watch_vow_in_session(_f)
	var most: int = Vow.number(FEW, "blows", _p.class_id())
	check(_main.vow.begun and _main.hud.vow_line.contains("0/%d" % most), "his line: %s" % _main.hud.vow_line)
	_f.record.add(_p.get_instance_id(), Did.BLOWS, most + 1)
	_main._watch_vow_in_session(_f)
	check(_main.vow.taken.is_empty() and _main.hud.vow_line.is_empty(), "a blow too many")
	# None taken, in a world that is not saved (it has no name either): nothing breaks when the boss falls.
	var named: String = _main.world_name
	_main.world_name = ""
	_main.hud._note_texts.clear()
	_main._vow_unfought(DOWN_THERE)
	check(_main.hud._note_texts.is_empty(), "no vow, no word of one: %s" % str(_main.hud._note_texts))
	_main.world_name = named
	# One of a later build: this one knows neither its boss nor its fight, and keeps it.
	_main.vow.take(&"of_a_later_build", _main._vow_world())
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2] as Array[int]:
		_main._vow_unfought(map)
	check(_main.vow.taken == &"of_a_later_build" and _main.hud._note_texts.is_empty(), "a vow it does not know stays")
	_main.vow.drop()
	# The saint's: his own bottle breaks it, one a friend throws at him does not, silver does.
	var saint: BossFight = _main.arenas[Config.MAP_DUNGEON2].boss
	saint.called = true
	for row: Array in [[DRY, "bottle", "drank"], [DRY, "mate", ""], [IRON, "silver", "held"]]:
		var id: StringName = row[0]
		var how: String = row[1]
		_main.vow = Vow.new()
		_main.vow.take(id, _main._vow_world())
		_main._show_map(Config.MAP_DUNGEON2)
		_f = saint
		_looks(BossSim.State.SLEEP)
		saint.wake([_p, friend] as Array[Player])
		saint.record.step([_p, friend] as Array[Player])
		_main._watch_vow_in_session(saint)
		check(_main.vow.begun and _main.hud.vow_line.contains("0/%d" % Vow.number(id, "blows", _p.class_id())), "host, %s: his line: %s" % [how, _main.hud.vow_line])
		_p.bottles_used += int(how == "bottle")
		_p.vitals.buff_ticks = 120 if how == "mate" else 0
		_p.inventory.slots[9] = ItemStack.new(&"armor_t2", 1, 0) if how == "silver" else null
		_main.hud._note_texts.clear()
		_main._watch_vow_in_session(saint)
		var why: String = row[2]
		check_eq(_main.vow.taken.is_empty(), not why.is_empty(), "host, %s: %s" % [how, str(_main.hud._note_texts)])
		if not why.is_empty():
			check(_said(NamesKo.VOW_WHY[why].format({"held": NamesKo.held([&"armor_t2", 0])})), "host, %s: said" % how)
		_p.vitals.buff_ticks = 0
		_p.inventory.slots[9] = null
