extends "res://tests/base_test.gd"
## docs/design/gear-late.md "오늘의 차림" in a session (DayFights): each machine sees to its own player from the words every machine is told and the
## heretics it shows; a guest's and the host's go the same way. As tests/test_vow_session.gd: main.tscn offline, made a client with nothing on the wire, then a host.

const SaveWorldTest := preload("res://tests/test_save_world.gd")
const ME: int = 1
const BELOW: int = Config.MAP_DUNGEON2
const BARE_AMBUSH: StringName = &"ambush_bare"
const BARE_PACK: StringName = &"pack_bare"
const IRON_AMBUSH: StringName = &"ambush_in_iron"

var _dir: String = ""
var _main: Main = null
var _p: Player = null
var _a: Arena = null
var _room: Rect2i
var _far: Vector2


func run() -> Array[String]:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	_dir = OS.get_temp_dir().path_join("evensong_test_day_session_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + _dir, "--world=below", "--character=Dresser", "--class=paladin", "--test-no-spawns", "--seed=7"]))
	add_node(_main)
	await await_frames(2)
	_main.set_physics_process(false)
	_p = _main.player
	_p.local_input = false
	_main.ensure_combat(BELOW)
	_main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	_room = QuietRooms.ambushes(_main.world.data.world_seed, _main.worlds[BELOW].data.size, BELOW)[0]
	_far = DungeonGen.arrival_point(_main.worlds[BELOW].data)
	check(_far.distance_to(WayMap.middle_of(_room.get_center())) > FirstDeed.NEAR_PX, "setup: the stairs are far from the ambush")
	var me: NetMember = NetMember.new()
	me.slot = ME
	me.player = _p
	me.class_id = _p.class_id()
	_main.net.members = {ME: me}
	check(Roamers.may_come(_main.worlds[BELOW].data), "setup: a world with rooms for a pack (seed %d)" % _main.world.data.world_seed)
	var beneath: Vector2i = DungeonSet.under(_main.world.data).sizes[BELOW]
	check(DayVow.has_rooms(BARE_PACK, 7, beneath) and DayVow.has_rooms(BARE_AMBUSH, 7, beneath) and DayVow.has_rooms(BARE_AMBUSH, 1, beneath)
		and not DayVow.has_rooms(BARE_PACK, 1, beneath), "a guest who was not there yet is not asked for a pack where none can come")
	_main.net.local = me
	for host: bool in [false, true]:
		_main.net.role = NetSession.Role.HOST if host else NetSession.Role.CLIENT
		if host:
			_main.net.options = CliOptions.new()
			_main.net.host = SessionHost.new(_main.net)
			_main.net.host.arenas = _main.arenas
		else:
			_main.net.client = SessionClient.new(_main.net)
		_main.vow = Vow.new()
		_main.hud.vow = _main.vow
		_check_bench(host)
		_check_ambush(host)
		_check_pack(host)
		_main.net.client = null
		_main.net.host = null
	_check_opened()
	_main.net.local = null
	_main.net.members = {}
	_main.net.role = NetSession.Role.OFFLINE
	_main.queue_free()
	await await_frames(1)
	SaveWorldTest._remove_dir(_dir)
	return failures


func _said(text: String) -> bool:
	return Array(_main.hud._note_texts).any(func(t: String) -> bool: return t.contains(text))


func _rows() -> Array[Crafting.Recipe]:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.RELIC
	_main.open_crafting(at)
	return _main.hud.crafting.recipes.filter(func(r: Crafting.Recipe) -> bool: return r.day)


## His silver, on him (`dressed`) or in the bag.
func _wear(dressed: bool) -> void:
	var inv: Inventory = _p.inventory
	inv.clear()
	inv.slots[0] = ItemStack.new(&"sword_t2", 1, 0)
	for part: int in [Gear.PART_TOP, Gear.PART_HAT] as Array[int]:
		var s: ItemStack = ItemStack.new(&"armor_t2" if part == Gear.PART_TOP else &"hat_t2", 1, 0)
		inv.put_on(part, s if dressed else null)
		if not dressed:
			inv.slots[4 + part] = s


## Vow `id` taken anew on the surface, and he goes down to `feet`, dressed or not. The heretics there are the test's own.
func _goes(id: StringName, feet: Vector2, dressed: bool = false) -> void:
	_stands_on(Config.MAP_SURFACE)
	_main._watch_day_vow()
	_main.vow.drop()
	_main._watch_day_vow()
	_main.vow.take(id, _main._vow_world())
	_main._vow_told = 0
	_wear(dressed)
	_stands_on(BELOW)
	_p.teleport(feet)
	_looks()
	_main.hud._note_texts.clear()


func _stands_on(map: int) -> void:
	_main._show_map(map)
	_p.data = _main.worlds[map].data
	_main.net.local.map_id = map
	if map != BELOW:
		return
	if _main.net.role == NetSession.Role.CLIENT:
		var combat: NetCombat = NetCombat.new()
		combat.map = map
		combat.arena = Arena.mirror(_main.worlds[map].data)
		_main.net.client.combat = combat
	_a = _main.arena_here()
	_a.heretics.clear()


## Ticks of what the main loop looks at.
func _looks(n: int = 1) -> void:
	for i: int in n:
		_main._ticks_run += 1
		_main.hud.tomb_line = ""
		_main._watch_day_vow()


func _hears(note: int, at: Vector2) -> void:
	_main._on_told(note, Aim.feet_cell(at), 0, BELOW)
	_looks()


func _leader(at: Vector2) -> HereticSim:
	var h: HereticSim = _a.spawn_heretic(at, HereticSim.HOUND, true)
	h.id += 1000  # another at each call: a mirror's numbers begin anew
	_a.next_id = h.id + 1
	return h


## The row and its card, for a guest who was never down there too: taken without a word to the host; it says that a session gives the days alone.
func _check_bench(host: bool) -> void:
	var what: String = "host" if host else "guest"
	_wear(true)
	_p.inventory.slots[1] = ItemStack.new(&"sword_t1", 1, 0)
	_p.inventory.slots[2] = ItemStack.new(&"armor_t1", 1, 0)
	var below: WorldData = _main.worlds[BELOW].data
	if not host:
		_main.worlds[BELOW].data = null
	var seen: Array[StringName] = []
	for i: int in DayVow.offered().size():
		var rows: Array[Crafting.Recipe] = _rows()
		var panel: CraftingPanel = _main.hud.crafting
		if check(rows.size() == 1 and panel.shared, "%s, turn %d: a row" % [what, i]):
			var id: StringName = rows[0].vow
			seen.append(id)
			panel.selected = panel.recipes.find(rows[0])
			for class_id: String in Config.CLASS_WEAPONS:
				panel.class_id = class_id
				var card: InfoCard.Content = panel.card(_p)
				var said: String = str(card.blocks)
				check(said.contains(NamesKo.DAY_DOES_TOGETHER.format({"asks": NamesKo.vow_asks(id, class_id)})) and not said.contains(NamesKo.item(Vow.gives(id))) and not said.contains("몫"),
					"%s, %s, %s: no crystal, no half a part: %s" % [what, id, class_id, said])
				check_eq(card.icon, Vow.silver(class_id), "%s, %s, %s: its picture is no crystal either" % [what, id, class_id])
				check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "%s, %s, %s: no taller than a card may be" % [what, id, class_id])
			panel.class_id = _p.class_id()
			_main.net.local_ops.clear()
			_main.hud._note_texts.clear()
			_main.craft_row(panel.selected)
			check_eq([_main.vow.taken, _main.vow.world, _main.net.local_ops.size()], [id, _main._vow_world(), 0], "%s, %s: taken, and no host asked" % [what, id])
			check(_said(NamesKo.DAY_TAKEN_TOGETHER) and UiText.width(NamesKo.DAY_TAKEN_TOGETHER) <= Hud.note_room(Vector2i(480, 270)), "%s, %s: said how it counts: %s" % [what, id, _main.hud._note_texts])
			_main.craft_row(panel.selected)
			check(_main.net.local_ops.is_empty() and _main.hud.refused_now() == NamesKo.refusal(Crafting.WHY_VOW_HELD, "recipe"), "%s, %s: pressed again: said here" % [what, id])
			_main._watch_firsts()
			check_eq(_main.hud.vow_mark(_p.inventory.armor), NamesKo.VOW_STRIP if Vow.number(id, "bare", _p.class_id()) > 0 else NamesKo.VOW_CARRIED, "%s, %s: what breaks it is marked" % [what, id])
		_main.close_crafting()
		_main.vow.drop()
		_main.world_progress().day += Config.DAY_EVERY
	seen.sort()
	var all: Array[StringName] = DayVow.offered()
	all.sort()
	check_eq(seen, all, "%s: each has its day" % what)
	_main.worlds[BELOW].data = below


func _check_ambush(host: bool) -> void:
	var who: String = "host" if host else "guest"
	var middle: Vector2 = WayMap.middle_of(_room.get_center())
	var edge: Vector2 = Arena.spawn_feet(_room.position)
	for how: String in ["kept", "sprung far off", "gone at its end", "in armour", "put on in it", "fell", "left", "taken in it", "gave up"]:
		var what: String = "%s, %s" % [who, how]
		_main.world_progress().day += Config.DAY_EVERY
		var days: int = _main.vow.days
		var earth: int = 0
		_goes(BARE_AMBUSH, _far if how == "sprung far off" else edge, how == "in armour")
		if _a.ambush != null:
			_a.ambush.shut_out = Config.AMBUSH_SHUT_OUT if how == "gave up" else 0
		check_eq(_main.hud.tomb_line.is_empty(), how == "sprung far off", "%s: a line by the room" % what)
		if how == "taken in it":
			_main.vow.drop()
			_looks()
		_hears(NetProtocol.Note.AMBUSHED, middle)
		if how == "taken in it":
			_main.vow.take(BARE_AMBUSH, _main._vow_world())
			_looks()
		var begun: bool = how not in ["sprung far off", "in armour", "taken in it"]
		check_eq([_main.vow.begun, _said(NamesKo.DAY_BARE_DRESSED)], [begun, how == "in armour"], "%s: whether it is his (%s)" % [what, _main.hud._note_texts])
		match how:
			"sprung far off":
				_p.teleport(edge)
				_looks()
				check(_main.hud.tomb_line.is_empty(), "%s: come to it later: no line, that room rests" % what)
			"in armour":
				_wear(false)
			"gone at its end":
				_p.teleport(_far)
			"put on in it":
				_wear(true)
			"fell":
				_p.vitals.life = Vitals.Life.DOWN
			"left":
				_stands_on(Config.MAP_SURFACE)
		_looks(3)
		_p.vitals.life = Vitals.Life.ALIVE
		var broken: bool = how in ["put on in it", "fell", "left"]
		check_eq(_main.vow.taken.is_empty(), broken, "%s: broken in it (%s)" % [what, _main.hud._note_texts])
		if not broken:
			earth = _p.inventory.count_of(&"crystal_earth")
			_hears(NetProtocol.Note.AMBUSH_BEATEN, middle)
		var kept: bool = how == "kept" or how == "gave up" and not host  # a guest is not told that they gave up
		check_eq([_main.vow.days, _main.vow.taken], [days + int(kept), &"" if kept or broken else BARE_AMBUSH], "%s: over (%s)" % [what, _main.hud._note_texts])
		check_eq([_said("해낸 날 %d" % _main.vow.days), _said(NamesKo.DAY_UNDECIDED)], [kept, how == "gone at its end" or how == "gave up" and host], "%s: said (%s)" % [what, _main.hud._note_texts])
		check_eq(_p.inventory.count_of(&"crystal_earth"), earth if not broken else _p.inventory.count_of(&"crystal_earth"), "%s: and no crystal" % what)
		if how in ["in armour", "sprung far off", "gone at its end"]:  # it holds for the next, on another visit too
			if how == "in armour":
				_stands_on(Config.MAP_SURFACE)
				_looks()
				_stands_on(BELOW)
			_p.teleport(edge)
			_looks()
			_hears(NetProtocol.Note.AMBUSHED, middle)
			check(_main.vow.begun, "%s: the next one is his" % what)
	# In iron, silver in the bag as somebody else springs it by him: broken, as alone.
	_goes(IRON_AMBUSH, edge)
	_hears(NetProtocol.Note.AMBUSHED, middle)
	check(_main.vow.taken.is_empty() and _said("오늘의 차림이 깨졌습니다"), "%s, silver in his bag: broken (%s)" % [who, _main.hud._note_texts])


func _check_pack(host: bool) -> void:
	var who: String = "host" if host else "guest"
	var at: Vector2 = Arena.spawn_feet(_room.get_center())
	for how: String in ["kept", "at one blow", "far off", "lost by them", "come to it late", "fell far off", "gone before it", "undressed in time", "struck in armour", "an elite of no pack",
			"heard first as it howls", "struck before it howls"]:
		var what: String = "%s, %s" % [who, how]
		_main.world_progress().day += Config.DAY_EVERY
		var days: int = _main.vow.days
		var by: Vector2 = at + Vector2(40, 0)
		var dressed: bool = how in ["undressed in time", "struck in armour"]
		var away: bool = how in ["far off", "lost by them", "come to it late"]
		_goes(BARE_PACK, _far if away else by, dressed)
		var other: HereticSim = _leader(at + Vector2(100, 0))  # one that came up by itself, before the pack
		var lead: HereticSim = _leader(at)
		var stands: bool = how in ["heard first as it howls", "struck before it howls"]
		lead.walking = not stands
		_looks()
		if how == "lost by them":  # over twenty tiles off it is heard, and not seen
			_p.teleport(at + Vector2(20 * Config.TILE, 0))
			_looks()
		if stands:
			check(_main.hud.tomb_line.is_empty(), "%s: it stands, and nobody knows it for a leader" % what)
		elif not away or how == "lost by them":
			check(_main.hud.tomb_line.contains("오늘의 차림"), "%s: heard before it sees anybody (%s)" % [what, _main.hud.tomb_line])
		check(not _main.vow.begun, "%s: nothing begun" % what)
		if how == "lost by them":
			_p.teleport(_far)
			_looks()
		_main.hud._note_texts.clear()
		if how == "gone before it":
			_p.teleport(_far)
			_looks()
		if how == "an elite of no pack":
			lead.state = HereticSim.State.CHASE
			other.state = HereticSim.State.DEAD
			_looks(2)
			check(_main.vow.begun and _main.vow.days == days, "%s: not this one's fall" % what)
		if how == "struck before it howls":  # from out of its sight: it howls a tick later, hurt by then
			lead.hp -= 1
			_looks()
		if how != "at one blow":
			_main._on_told(NetProtocol.Note.PACK_HOWLS, Aim.feet_cell(at), 0, BELOW)
			lead.state = HereticSim.State.CHASE
			_looks(2)
		check_eq(_main.vow.begun, not away and not dressed and how not in ["at one blow", "gone before it"], "%s: whether it is his" % what)
		if dressed:
			check(_main.hud.tomb_line.contains("벗을 것"), "%s: still to take off (%s)" % [what, _main.hud.tomb_line])
			lead.hp -= int(how == "struck in armour")
			_looks()
			_wear(false)
			_looks()
			check_eq([_main.vow.begun, _said(NamesKo.DAY_BARE_DRESSED)], [how == "undressed in time", how == "struck in armour"], "%s: off now (%s)" % [what, _main.hud._note_texts])
		if how == "lost by them":  # unhurt: it is his from here on, though it howls no more
			lead.state = HereticSim.State.IDLE
			_looks()
			_p.teleport(by)
			_looks()
			lead.state = HereticSim.State.CHASE
			_looks()
			check(_main.vow.begun, "%s: his now" % what)
		elif how in ["come to it late", "gone before it"]:
			lead.hp -= 1
			_looks()
		if away or how == "gone before it":
			_p.teleport(by)
		elif how == "fell far off":
			_p.teleport(_far)
		lead.hp -= int(how != "at one blow")
		if how != "far off":
			_looks(2)
		lead.state = HereticSim.State.DEAD
		_looks(2)
		var kept: bool = how in ["kept", "at one blow", "lost by them", "undressed in time", "an elite of no pack", "heard first as it howls", "struck before it howls"]
		check_eq([_main.vow.days, _main.vow.taken], [days + int(kept), &"" if kept else BARE_PACK], "%s: over (%s)" % [what, _main.hud._note_texts])
		check_eq(_said(NamesKo.DAY_UNDECIDED), how == "fell far off", "%s: said (%s)" % [what, _main.hud._note_texts])
	# One that leads nobody comes at him and falls: no pack.
	var had: int = _main.vow.days
	_goes(BARE_PACK, at + Vector2(40, 0))
	var alone: HereticSim = _leader(at)
	alone.state = HereticSim.State.CHASE
	_looks(2)
	check(not _main.vow.begun and _main.hud.tomb_line.is_empty(), "%s, an elite by itself: no fight of his" % who)
	alone.state = HereticSim.State.DEAD
	_looks(2)
	check_eq([_main.vow.days, _main.vow.taken], [had, BARE_PACK], "%s, an elite by itself: it falls" % who)
	# One held while the dens are all cleansed: let go only where he can see that none is about.
	_goes(BARE_PACK, at + Vector2(40, 0))
	var d: WorldData = _main.worlds[BELOW].data
	var ground: PackedByteArray = d.layers[WorldData.Layer.CORRUPTION].duplicate()
	d.layers[WorldData.Layer.CORRUPTION].fill(0)
	check(not Roamers.may_come(d), "setup: no den left")
	var last: HereticSim = _leader(at)
	_looks(2 * Main.DAY_MARK_LOOK_TICKS)
	check_eq(_main.vow.taken, BARE_PACK, "%s: one is about still" % who)
	_stands_on(Config.MAP_SURFACE)
	_looks(2 * Main.DAY_MARK_LOOK_TICKS)
	check_eq(_main.vow.taken, BARE_PACK, "%s: up here he cannot tell" % who)
	_stands_on(BELOW)
	_looks(2 * Main.DAY_MARK_LOOK_TICKS)
	check(_main.vow.taken.is_empty() and not _said("깨졌습니다") and last != null, "%s: none about, none to come: let go of" % who)
	d.layers[WorldData.Layer.CORRUPTION] = ground


## A game played alone is opened to others in the middle of its fight, or a session's left: that fight is none, the vow is held, and nothing is said.
func _check_opened() -> void:
	_main.net.role = NetSession.Role.OFFLINE
	_goes(BARE_AMBUSH, Arena.spawn_feet(_room.position))
	_main.arenas[BELOW].ambush.on = true
	_main.arenas[BELOW].ambush.sprung += 1
	_looks()
	check(_main.vow.begun, "setup: alone, begun")
	_main.net.role = NetSession.Role.HOST
	_main.net.host = SessionHost.new(_main.net)
	_main.net.host.arenas = _main.arenas
	_main.hud._note_texts.clear()
	_looks(2)
	check(_main.vow.taken == BARE_AMBUSH and not _main.vow.begun and _main.hud._note_texts.is_empty(), "opened: held, and not in a fight (%s)" % [_main.hud._note_texts])
	_main.net.host = null
	_main.vow.drop()
