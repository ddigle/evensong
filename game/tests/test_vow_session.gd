extends "res://tests/base_test.gd"
## docs/design/gear-late.md "나" in a session. The host is asked for the plain call and his word that it was
## paid takes the vow; a guest, whose boss is a shadow without a record, sees and breaks it by what the host last said of him, and hears with the win whether it was kept; he is to be there
## from the boss's waking on, and to give half of his part. As tests/test_session_notes.gd: main.tscn offline, made a client with nothing on the wire.

const FEW: StringName = &"few_wounds"
const ASIDE: StringName = &"stepped_aside"
const ME: int = 1
const DOWN_THERE: int = Config.MAP_DUNGEON
const NIGHT: StringName = &"short_night"
const DRY: StringName = &"dry_flask"
const IRON: StringName = &"remembers_iron"
const TOMB: StringName = &"unburied"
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
	_check_heard()
	_check_absent()
	_check_saint()
	_check_file()
	_check_stale()
	_check_tomb(false)
	_check_again(false)
	_main.net.client = null
	_check_again(true)
	_check_host()
	_check_tomb(true)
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
		_main.vow.drop()
		_takes(FEW, note)
		check(_main.vow.world != _main.world_name and _said(NamesKo.vow_asks(FEW, _p.class_id())) and _said(NamesKo.VOW_SHARE), "said: %s" % str(_main.hud._note_texts))
	_main.net.local_ops.clear()
	_main.open_crafting(_bench())
	var few: Crafting.Recipe = Crafting.recipe(FEW)
	check_eq(Crafting.refusal(few, _p.class_id(), _p.inventory, _main.world_progress()), Crafting.WHY_VOW_HELD, "his row says it is taken")
	_main.craft_row(_main.hud.crafting.recipes.find(few))
	check(_main.net.local_ops.is_empty() and _main.hud.refused_now() == NamesKo.refusal(Crafting.WHY_VOW_HELD, "recipe"), "pressed again: said here, and the host is not asked for another call")
	_main.close_crafting()
	_main._watch_firsts()
	check_eq(_main.hud.held_vow, FEW, "and his gear window knows it, by the host's world")
	# What breaks one is marked in a session as well.
	for id: StringName in [IRON, &"ambush_in_iron"] as Array[StringName]:
		_main.vow.take(id, _main._vow_world())
		_main._watch_firsts()
		check_eq(_main.hud.vow_mark(ItemStack.new(&"armor_t2", 1, 0)), NamesKo.VOW_CARRIED, "%s: silver, in a session" % id)
	_main.vow.drop()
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
	_p.inventory.slots[8] = ItemStack.new(&"armor_t2", 1, 0)
	check(not _main._day_vow().is_empty(), "the day's: tests/test_day_session.gd")
	_p.inventory.slots[7] = null
	_p.inventory.slots[8] = null
	_main.hud.crafting.vows = _main._vows_open()
	panel.refresh()
	for class_id: String in Config.CLASS_WEAPONS.keys() + [Thief.ID]:
		panel.class_id = class_id
		for id: StringName in Config.VOWS:
			var line: String = NamesKo.vow_now(id, FightRecord.new(), 0, class_id)
			check(UiText.width(line) <= (280 if id == TOMB else 480 - 12), "%s, %s: on one line (%d)" % [id, class_id, UiText.width(line)])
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
				check(said.contains(NamesKo.vow_asks(id, class_id)) and (holds or said.contains(NamesKo.VOW_SHARE) or said.contains(NamesKo.VOW_SHARE_SHORT) or id in [ASIDE, TOMB]),
					"%s: its card says what it asks: %s" % [what, said])
				check_eq(said.contains(NamesKo.VOW_SHARE_NEAR), id == ASIDE, "%s: harder with others, said of the dashes only: %s" % [what, said])
				full += int(said.contains(NamesKo.VOW_SHARE))
				# Alone: what a broken one costs, but where the line of what breaks it now, or the tomb's, takes its room.
				panel.shared = false
				var alone: InfoCard.Content = panel.card(_p)
				panel.shared = true
				said = str(alone.blocks)
				tall = InfoCard.height_of(alone, InfoCard.rows_of(alone).size())
				check(tall <= InfoCard.BESIDE_MAX_H and not said.contains("여럿"), "%s, alone: %d px, %s" % [what, tall, said])
				check(said.contains(NamesKo.VOWS[id]) and (holds or id == TOMB or said.contains("못 지켜도 보상은 그대로입니다")), "%s, alone: a broken one costs the name only: %s" % [what, said])
	check(full > 0, "the whole of it where there is room (%d)" % full)
	note("the whole sentence on %d cards" % full)
	panel.class_id = was
	_main.world_progress().altar_tier = tier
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
	combat.known = heard
	combat.local_slot = ME
	_main.net.client.combat = combat
	_main.net.local.map_id = map
	_main._show_map(map)
	_f = combat.arena.boss
	if heard:
		_looks(state)
	else:
		_main._watch_vow_in_session(_main.net.bots.boss_here())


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
		check_eq(_main.hud.vow_line, NamesKo.vow_now(FEW, FightRecord.new(), id, _p.class_id()), "the line is there before the host's first word")
		_main._vow_unsaved = false
		_looks(BossSim.State.DEAD)
		check_eq([_main.vow.taken, _main.hud.vow_line], [FEW, ""], "seen dead before the host's word: it waits for that")
		_main._on_fight_won(_record(row.x, id, row.y), BossSim.LEADER)
		_told(NetProtocol.Note.CALL_WON)
		check_eq([_main.vow.names.has(FEW), _main.vow.taken, _main._vow_unsaved], [row.z == 1, &"", row.z == 1], "given %d of %d, %d blows" % [row.x, share, row.y])
		check(not _said(NamesKo.VOW_WHY["absent"]), "and nothing more is said of it at his fall")
	_main.vow = Vow.new()


## The host's word of a fight that is on, as it comes over the wire: `r` has the numbers of the node with instance id `who`; `slot`: whose they are.
func _hears(r: FightRecord, who: int, boss: int, on: bool = true, slot: int = ME) -> void:
	var combat: NetCombat = _main.net.client.combat
	var e: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(combat.map, [r.event(who, slot, boss, on)] as Array[NetProtocol.ShotEvent]))
	check(e.ok and combat.on_shots(e), "setup: the word is read")


## While they fight he sees what the host counts of him, and a blow too many breaks the vow there; the time runs on by itself, but only the host's says it is over.
func _check_heard() -> void:
	var id: int = _p.get_instance_id()
	var most: int = Vow.number(FEW, "blows", _p.class_id())
	for by: int in [ME, ME + 1] as Array[int]:
		_main.vow = Vow.new()
		_main.hud._note_texts.clear()
		_takes(FEW)
		_goes(BossSim.State.SLEEP)
		_looks(BossSim.State.CHASE)
		_hears(_record(0, id, most, 60), id, WorldProgress.BOSS_LEADER, true, by)
		_looks(BossSim.State.CHASE)
		check(_main.hud.vow_line.contains("%d/%d" % [most if by == ME else 0, most]), "told of slot %d: %s" % [by, _main.hud.vow_line])
		var noted: int = _main.hud._note_texts.size()
		_main.net.local_ops.clear()
		_hears(_record(0, id, most + 1, 90), id, WorldProgress.BOSS_LEADER, true, by)
		_looks(BossSim.State.CHASE)
		check_eq([_main.vow.taken.is_empty(), _main.hud.vow_line.is_empty(), _said(NamesKo.VOW_WHY["blows"].format({"n": most + 1}))], [by == ME, by == ME, by == ME],
			"one more, of slot %d: %s" % [by, str(_main.hud._note_texts)])
		# A vow that breaks is his alone to hear of: a friend's leaves no word here, and his own machine sends none of it.
		check(_main.hud._note_texts.size() == noted + int(by == ME) and _main.net.local_ops.is_empty(), "slot %d's: said to himself (%s)" % [by, str(_main.hud._note_texts)])
	_main.vow = Vow.new()
	_takes(ASIDE)
	_goes(BossSim.State.SLEEP)
	_looks(BossSim.State.CHASE)
	var limit: int = Vow.number(ASIDE, "ticks", _p.class_id())
	var seconds: int = limit / Config.NET_TICK_RATE
	_hears(_record(0, id, 0, 0), id, WorldProgress.BOSS_LEADER)
	_looks(BossSim.State.CHASE)
	check(_main.hud.vow_line.contains("5/%d" % Vow.number(ASIDE, "near", _p.class_id())) and _main.hud.vow_line.contains("%d초" % seconds), "slipped past, and the time: %s" % _main.hud.vow_line)
	var combat: NetCombat = _main.net.client.combat
	combat._fight_heard[WorldProgress.BOSS_LEADER] -= 10 * Config.NET_TICK_RATE
	_looks(BossSim.State.CHASE)
	check(_main.hud.vow_line.contains("%d초" % (seconds - 10)), "ten seconds with no word: %s" % _main.hud.vow_line)
	combat._fight_heard[WorldProgress.BOSS_LEADER] -= limit
	_looks(BossSim.State.CHASE)
	check(_main.vow.taken == ASIDE and _main.hud.vow_line.contains(" 0초"), "its own clock breaks nothing: %s" % _main.hud.vow_line)
	_hears(_record(0, id, 0, limit + 1), id, WorldProgress.BOSS_LEADER)
	_looks(BossSim.State.CHASE)
	check(_main.vow.taken.is_empty() and _said(NamesKo.VOW_WHY["ticks"].format({"seconds": seconds})), "the host's does: %s" % str(_main.hud._note_texts))
	_hears(_record(0, id, 0, limit + 1), id, WorldProgress.BOSS_LEADER, false)
	check(combat.fight_on(WorldProgress.BOSS_LEADER, id) == null and combat.won != null, "won: nothing is on")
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
			_main._on_fight_won(_record(9999, _p.get_instance_id()), BossSim.LEADER)
		elif how == "just come":
			_goes(BossSim.State.SLEEP, false)  # how a shadow stands before the host's first word
			_main.net.client.combat.known = true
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
				_main._on_fight_won(_record(9999, _p.get_instance_id()), BossSim.LEADER)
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
	var told: String = NamesKo.would_break([&"armor_t2", 0])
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
		_main._on_fight_won(_record(share, _p.get_instance_id(), 0, Vow.number(NIGHT, "ticks", _p.class_id()) + int(how == "late")), BossSim.SAINT)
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


## The tomb's, a guest's or the host's (`host`): taken without a word to anyone; begun where he stands as it is opened, by whomever. A guest's line says what is
## asked, and he is told whether he kept it with the numbers of the win, before or after he sees the tomb empty; if his host's word of it comes without them, he was not there.
func _check_tomb(host: bool) -> void:
	var below: WorldData = _main.worlds[Config.MAP_DUNGEON2].data
	var t: Tomb = _main.arenas[Config.MAP_DUNGEON2].tomb
	var id: int = _p.get_instance_id()
	var tier: int = _main.world_progress().altar_tier
	_main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	var options: CliOptions = _main.net.options
	if host:
		_main.net.options = CliOptions.new()
		_main.net.host = SessionHost.new(_main.net)
		_main.net.host.arenas = _main.arenas
	for how: String in ["kept", "kept, the numbers first", "share", "blows", "left", "told of", "no word", "another's opening", "not in the room"]:
		if host and how in ["kept, the numbers first", "no word", "told of"]:
			continue
		var what: String = "%s, %s" % ["host" if host else "guest", how]
		_set_tomb(below, WorldData.PLACEABLE_TOMB_SEALED)
		_main.vow = Vow.new()
		_main._vow_unsaved = false
		_main.net.local_ops.clear()
		_main.hud._note_texts.clear()
		_main.open_crafting(_bench())
		_main.craft_row(_main.hud.crafting.recipes.find(Crafting.recipe(TOMB)))
		_main.close_crafting()
		check_eq([_main.vow.taken, _main.vow.world, _main._vow_unsaved, _main.net.local_ops.size()], [TOMB, _main._vow_world(), true, 0], "%s: taken, and no host asked" % what)
		check(_said(NamesKo.VOW_SHARE), "%s: and half a part is asked" % what)
		_to(Config.MAP_DUNGEON2)
		_p.teleport(Arena.spawn_feet(Vector2i(t.rect.position.x + 1, t.rect.end.y)))
		if how == "not in the room":
			_p.teleport(Arena.spawn_feet(t.floor.position - Vector2i(9, 9)))
		_sees()
		var shut: FightRecord = FightRecord.new()
		shut.pack = 0 if host else -1
		check_eq(_main.hud.tomb_line, "" if how == "not in the room" else NamesKo.vow_now(TOMB, shut, id, _p.class_id()), "%s: shut" % what)
		if how == "told of":  # a friend pressed F: who is in it, and so how many
			_main._on_told(NetProtocol.Note.TOMB_WARNED, t.rect.position, Tomb.warning(3, 1), Config.MAP_DUNGEON2)
			_sees()
			shut.pack = 1
			check(_main.hud.tomb_line == NamesKo.vow_now(TOMB, shut, id, _p.class_id()) and _main.hud.tomb_line.contains("0/%d" % Vow.blows(TOMB, _p.class_id(), shut)), "%s: %s" % [what, _main.hud.tomb_line])
		if how == "another's opening":
			_to(Config.MAP_SURFACE)
			_sees()
		t.record = FightRecord.new()
		t.record.people = 2
		_set_tomb(below, WorldData.PLACEABLE_TOMB_OPEN)
		if how == "another's opening":
			_to(Config.MAP_DUNGEON2)
		_main._vow_unsaved = false
		_sees()
		if how in ["another's opening", "not in the room"]:
			check_eq([_main.vow.taken, _main.vow.begun, _main.hud.tomb_line], [TOMB, false, "" if how == "not in the room" else NamesKo.VOW_TOMB_NEXT], "%s: none of it" % what)
			_set_tomb(below, WorldData.PLACEABLE_TOMB_EMPTY)
			_main._on_tomb_won(_at_tomb(id, 0, 9))
			_sees()
			check(_main.vow.taken == TOMB and not _said("깨졌습니다"), "%s: held for the next" % what)
			continue
		check(_main.vow.begun and _main._vow_unsaved, "%s: begun, and his file is to know" % what)
		t.record.pack = 1 if how == "told of" else 0
		check_eq(_main.hud.tomb_line, NamesKo.vow_now(TOMB, t.record, id, _p.class_id()), "%s: his line" % what)
		if how == "told of":
			var most: int = Vow.blows(TOMB, _p.class_id(), t.record)
			_hears(_at_tomb(id, 0, most), id, FightRecord.TOMB)
			_sees()
			check(_main.hud.tomb_line.contains("%d/%d" % [most, most]), "%s: %s" % [what, _main.hud.tomb_line])
			_hears(_at_tomb(id, 0, most + 1), id, FightRecord.TOMB)
			_sees()
			check(_main.vow.taken.is_empty() and _said("%d번째로 맞았습니다" % (most + 1)), "%s: broken there: %s" % [what, str(_main.hud._note_texts)])
			var note: NetProtocol.ShotEvent = SessionHost._note_event(NetProtocol.Note.TOMB_WON, t.rect.position, 0, Config.MAP_DUNGEON2)
			_main.net.client.combat.on_shots(NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON2, [note] as Array[NetProtocol.ShotEvent])))
			check(_main.net.client.combat.fight_on(FightRecord.TOMB, id) == null, "%s: won by others: the next one begins with nothing" % what)
			for state: int in [WorldData.PLACEABLE_TOMB_EMPTY, WorldData.PLACEABLE_TOMB_SEALED]:
				_set_tomb(below, state)
				_sees()
			check_eq(_main._tomb_told, -1, "%s: brought back, others may be in it" % what)
			continue
		if how == "left":
			_p.teleport(Arena.spawn_feet(t.floor.position - Vector2i(9, 9)))
			_sees()
			check(_main.vow.taken.is_empty() and _said(NamesKo.VOW_WHY["left"]), "%s: broken there" % what)
			continue
		var r: FightRecord = _at_tomb(id, 99 if how == "share" else 100, Vow.number(TOMB, "blows", _p.class_id()) + int(how == "blows"))
		if host:
			t.record = r
		elif how == "kept, the numbers first":
			_main._on_tomb_won(r)
		_set_tomb(below, WorldData.PLACEABLE_TOMB_EMPTY)
		_sees()
		if not host and how != "kept, the numbers first":
			check_eq([_main.vow.taken, _main.hud.tomb_line], [TOMB, ""], "%s: empty, and he waits for the numbers" % what)
			for i: int in 200:
				_sees()
			check(_main.vow.taken == TOMB, "%s: however long that takes" % what)
			if how != "no word":
				_main._on_tomb_won(r)
		_main._on_told(NetProtocol.Note.TOMB_WON, t.rect.position, 0, Config.MAP_DUNGEON2)
		var kept: bool = how.begins_with("kept")
		check_eq([_main.vow.taken, _main.vow.names.has(TOMB), _main._tomb_on], [&"", kept, false], "%s: over: %s" % [what, str(_main.hud._note_texts)])
		var said: String = {"share": "99/100", "blows": "번째로 맞았습니다", "no word": NamesKo.VOW_WHY["absent"]}.get(how, "이름")
		check(_said(said), "%s: said (%s)" % [what, str(_main.hud._note_texts)])
	_set_tomb(below, WorldData.PLACEABLE_TOMB_SEALED)
	_to(Config.MAP_SURFACE)
	_main.vow = Vow.new()
	_main.world_progress().altar_tier = tier
	if host:
		_main.net.host = null
	_main.net.options = options


## His vow broke and the boss lies dead: by the door of the room F is for it, a guest's and the host's (`host`) alike. The first press says what it is, to him alone;
## the second asks the host for the plain call, and his word takes the vow. A friend's press before his: he pays for his own until the boss wakes.
func _check_again(host: bool) -> void:
	var who: String = "host" if host else "guest"
	var progress: WorldProgress = _main.world_progress()
	var options: CliOptions = _main.net.options
	var bag: Array[ItemStack] = _p.inventory.slots.duplicate()
	if host:
		_main.net.role = NetSession.Role.HOST
		_main.net.options = CliOptions.new()
		_main.net.host = SessionHost.new(_main.net)
		_main.net.host.arenas = _main.arenas
		for map: int in [DOWN_THERE, Config.MAP_DUNGEON2] as Array[int]:
			progress.keep_fight(_main.arenas[map].boss)
	for id: StringName in [FEW, NIGHT] as Array[StringName]:
		var map: int = DOWN_THERE if id == FEW else Config.MAP_DUNGEON2
		var boss: int = WorldProgress.BOSS_LEADER if id == FEW else WorldProgress.BOSS_SAINT
		var price: int = Main.call_price(id)
		for first: bool in [true, false]:  # he is the first to pay, or a friend was
			var what: String = "%s, %s, %s" % [who, id, "first" if first else "after a friend"]
			_main.vow = Vow.new()
			_main.vow.take(id, _main._vow_world())
			_main.vow.broke()
			progress.heard_calls = 0
			progress.set_paid(boss, 0)
			_main.net.local.map_id = map
			if host:
				_to(map)
				_f = _main.arenas[map].boss
				_f.called = false
				_f.sim.state = BossSim.State.DEAD
			else:
				_goes(BossSim.State.DEAD, true, map)
				_p.data = _main.worlds[map].data
			_p.data.drops.clear()
			_p.teleport(Arena.spawn_feet(Main.outside_door(_f.room, _p.data)))
			for i: int in _p.inventory.slots.size():
				_p.inventory.slots[i] = null
			check(not _main._vow_again(), "%s: the moment he falls: no" % what)
			for i: int in Config.VOW_AGAIN_TICKS:
				_main._rest_vow(_main.boss_fight())
			check_eq(_does(), FKey.Does.AGAIN, "%s: a while after: F is for it" % what)
			if not first:
				_f.called = true
				_f.sim.state = BossSim.State.SLEEP
				progress.heard_calls = 1 << boss
				progress.set_paid(boss, 1 << Config.CLASSES.find("archer"))
				check_eq(_does(), FKey.Does.AGAIN, "%s: he stands there again: his own is to be paid yet" % what)
				_f.sim.state = BossSim.State.CHASE
				check_ne(_does(), FKey.Does.AGAIN, "%s: awake: too late" % what)
				_f.sim.state = BossSim.State.SLEEP
				_main.hud._note_texts.clear()
				_main._on_told(NetProtocol.Note.CALL_STANDS, Walls.NO_CELL, ME + 1, map)
				check(not _said("성물 제작대"), "%s: nor is he sent to the bench (%s)" % [what, _main.hud._note_texts])
			_main._again_sure = 0
			_main._call_asked = null
			_main.net.local_ops.clear()
			_main.hud._note_texts.clear()
			_p.inventory.add(ItemDB.MONEY, price - 1)
			_main.pick_up()
			check(_main.net.local_ops.is_empty() and _main._again_sure == 0 and _said_now(NamesKo.AGAIN_SHORT.format({"price": price, "crystals": price / 20, "have": price - 1})), "%s: a coin short: said, nothing asked" % what)
			_p.inventory.add(ItemDB.MONEY, 1)
			_main.pick_up()
			check(_main.net.local_ops.is_empty() and _said((NamesKo.AGAIN_OFFER if first else NamesKo.AGAIN_JOIN).format({"asks": NamesKo.vow_asks(id, _p.class_id()), "price": "%d닢" % price})),
				"%s: the first says what is asked, and no host hears of it" % what)
			check_eq(_main.prompt_for(_p)[1], NamesKo.PROMPT_AGAIN[1 if first else 2].format({"price": "%d닢" % price}), "%s: and that the next one pays" % what)
			for i: int in Tomb.SURE_FROM_TICKS + 1:
				_main._rest_vow(_main.boss_fight())
			_main.pick_up()
			var f: NetProtocol.InputFrame = _main.net.local_ops.back() if _main.net.local_ops.size() == 1 else null
			check(f != null and f.op == NetProtocol.Op.CRAFT and Crafting.recipe_at(f.recipe).id == Vow.boss_of(id) and _main.vow.taken.is_empty() and _p.inventory.count_of(ItemDB.MONEY) == price,
				"%s: the second asks for the plain call, and nothing is taken before the host's word" % what)
			check(not _said("한 번 더 누르세요"), "%s: and it says so no more (%s)" % [what, _main.hud._note_texts])
			_main._again_sure = 1
			_main.pick_up()
			check_eq(_main.net.local_ops.size(), 1, "%s: one call at a time" % what)
			_told(NetProtocol.Note.CALL_STANDS, ME + 1, map)
			check(_main.vow.taken.is_empty() and _main.vow.again == id, "%s: another's payment is not his" % what)
			_told(NetProtocol.Note.CALL_STANDS if first else NetProtocol.Note.CALL_PAID, ME, map)
			check_eq([_main.vow.taken, _main.vow.begun, _main.vow.again], [id, false, &""], "%s: paid: it is on him" % what)
			check(_said(NamesKo.VOW_SHARE), "%s: and half a part is asked" % what)
			_f.called = true
			_looks(BossSim.State.SLEEP)
			var asks: String = NamesKo.VOW_TAKEN.format({"asks": NamesKo.vow_asks(id, _p.class_id())})
			check_eq(Array(_main.hud._note_texts).count(asks), 1, "%s: and said once, though he stands by the room already" % what)
			_f.called = true
			_f.sim.state = BossSim.State.SLEEP
			progress.heard_calls = 1 << boss
			progress.set_paid(boss, 1 << Config.CLASSES.find(_p.class_id()))
			check_ne(_does(), FKey.Does.AGAIN, "%s: and no more of it" % what)
			if host:
				_f.called = false
				_f.sim.state = BossSim.State.SLEEP
	progress.set_paid(WorldProgress.BOSS_LEADER, 0)
	progress.set_paid(WorldProgress.BOSS_SAINT, 0)
	progress.heard_calls = 0
	_p.inventory.slots = bag
	_main._call_asked = null
	_main.net.local_ops.clear()
	_main.net.local.map_id = Config.MAP_SURFACE
	_to(Config.MAP_SURFACE)
	_main.vow = Vow.new()
	_main.net.host = null
	_main.net.options = options
	if host:
		progress.fights.clear()


func _does() -> FKey.Does:
	return _main._pressed(_p, Aim.target_cell(_p.sim_position, _p.aim_sector))


func _said_now(text: String) -> bool:
	return _main.hud.refused_now() == text or _said(text)


## On map `map`, as travelling there leaves him.
func _to(map: int) -> void:
	_main._show_map(map)
	_p.data = _main.worlds[map].data


static func _set_tomb(d: WorldData, to: int) -> void:
	for e: EditLog.WorldEdit in Tomb.edits(Tomb.on(d), to):
		EditLog.apply_to_data(d, e)


## A tick of what the main loop looks at of the tomb.
func _sees() -> void:
	var was: int = _main._tomb_was
	_main._watch_tomb()
	_main._watch_tomb_vow(was)


## The numbers of a win at the tomb by two, of whom `who` had 100 to give.
func _at_tomb(who: int, given: int, blows: int) -> FightRecord:
	var r: FightRecord = FightRecord.new()
	r.people = 2
	r.add(who, Did.DAMAGE, given)
	r.add(who, FightRecord.PART, 100)
	r.add(who, Did.BLOWS, blows)
	return r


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
	var noted: int = _main.hud._note_texts.size()
	_f.record.add(friend.get_instance_id(), Did.BLOWS, most + 1)
	_main._watch_vow_in_session(_f)
	check(_main.vow.begun and _main.hud._note_texts.size() == noted and _main.hud.vow_line.contains("0/%d" % most), "a friend's blow too many: nothing of it on the host's screen")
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
