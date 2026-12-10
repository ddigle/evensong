extends "res://tests/base_test.gd"
## 2-3 sound round 2 (● game-concept §13 R59; view only): the table (every event has files, each measured, its gain never past the peak; every
## file used and named in the licence file; every event asked for in the code is in the table and the other way round), the voices (one
## moment is one sound, an event's share, who gives way), the world's edits, each kind's warning and act, both bosses, the actions, the bag,
## and in main.tscn the prayer, the altar, nightfall, travel and refusals. What it sounds like is the person's to judge (--sfx-tour).

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const B := preload("res://tests/test_boss.gd")
const B2 := preload("res://tests/test_boss2.gd")
const TICK: float = 1.0 / 60.0
## The folders whose scripts ask for sounds.
const CODE: PackedStringArray = ["res://actors", "res://combat", "res://core", "res://items", "res://net", "res://ui", "res://world"]

var _nodes: Array[Node] = []
var _sfx: Sfx = null


func run() -> Array[String]:
	_check_table()
	_check_files()
	_check_names()
	_check_silent()
	_sfx = Sfx.new()
	add_node(_sfx)
	_check_closed()
	_check_voices()
	_check_edits()
	_check_actions()
	_check_bag()
	_check_kinds()
	_check_skills()
	_check_leader()
	_check_saint()
	await _check_tour()
	_put_back()
	_sfx.get_parent().remove_child(_sfx)
	_sfx.free()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## The tour applies the saved settings (this person's volume, keys, picture set): back to what every game started by flags has, for the rest
## of this file and the next ones (as test_menu leaves them).
static func _put_back() -> void:
	GameSettings.new().apply()
	ArtStyle.fable = false


func cleanup() -> void:
	_put_back()
	super.cleanup()


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	_nodes.append(p)
	return p


## The events heard since the last forget(), in the order they first sounded.
func heard() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_sfx.played.keys())
	return out


func forget(s: Sfx = _sfx) -> void:
	s.played.clear()
	s.left_out = 0
	s._last.clear()
	for v: Sfx.Voice in s._voices + s._ui:
		v.until_ms = -1


func count(ev: StringName) -> int:
	return _sfx.played.get(ev, 0)


# --- the table ---------------------------------------------------------------------------------------------------------------

func _check_table() -> void:
	var labels: Dictionary[String, StringName] = {}
	var low: float = 0.0
	var low_at: String = ""
	for ev: StringName in SfxTable.EVENTS:
		check(SfxTable.voices(ev) >= 1 and SfxTable.weight(ev) in [0, 1, 2], "%s: voices and weight" % ev)
		check(not SfxTable.label(ev).is_empty() and not labels.has(SfxTable.label(ev)), "%s: a name of its own in the tour" % ev)
		labels[SfxTable.label(ev)] = ev
		check(SfxTable.level(ev) <= -15.0 and SfxTable.level(ev) >= -40.0, "%s: a level between a step and a boss's death" % ev)
		for f: String in SfxTable.files(ev):
			if not check(SfxLevels.OF.has(f), "%s: %s is measured (tools/sfx/measure.py)" % [ev, f]):
				continue
			var m: Vector4 = SfxLevels.OF[f]
			var gain: float = SfxTable.gain_db(ev, f)
			check(m.y + gain <= Sfx.PEAK_MAX_DB + 0.01, "%s: %s stays under the peak" % [ev, f])
			check(m.w > m.z and m.z < 0.4, "%s: %s starts soon" % [ev, f])
			var short: float = m.x + gain - SfxTable.level(ev)
			if short < low:
				low = short
				low_at = "%s %s" % [ev, f]
	check(low > -3.0, "every file reaches its event's level within 3 dB (the farthest off: %s %.1f dB)" % [low_at, low])
	for table: Dictionary in [SfxTable.GAP_MS, SfxTable.GROUPS]:
		for key: StringName in table:
			check(SfxTable.EVENTS.has(key), "%s is an event" % key)
	for ev: StringName in SfxTable.TUNED:
		check(SfxTable.EVENTS.has(ev), "%s is an event" % ev)
	note("%d events, %d files, the tour takes %d s" % [SfxTable.EVENTS.size(), SfxLevels.OF.size(), roundi(_tour_sec())])


static func _tour_sec() -> float:
	var sum: float = 0.0
	for ev: StringName in SfxTable.EVENTS:
		sum += SfxTour.seconds_of(ev)
	return sum


## art/sfx holds exactly the files the table uses, and its licence file names each.
func _check_files() -> void:
	var used: Dictionary[String, bool] = {}
	for ev: StringName in SfxTable.EVENTS:
		for f: String in SfxTable.files(ev):
			used[f] = true
			check(ResourceLoader.exists(Sfx.DIR + f + ".ogg"), "%s.ogg is there" % f)
	var license: String = FileAccess.get_file_as_string(Sfx.DIR + "LICENSE.txt")
	for f: String in DirAccess.get_files_at(Sfx.DIR):
		if not f.ends_with(".ogg"):
			continue
		var name: String = f.get_basename()
		check(used.has(name), "%s is used (a file nobody hears is not kept)" % f)
		check(license.contains(name) or license.contains(_family(name)), "%s: the licence file says where it is from" % f)


## The licence file's older lines name whole families ("footstep_*").
static func _family(name: String) -> String:
	for family: String in ["footstep_", "impact", "knifeSlice", "handleCoins", "handleSmallLeather", "pluck_", "glass_00", "switch_"]:
		if name.begins_with(family):
			return family + "*"
	return "cloth1 - cloth4" if name.begins_with("cloth") else name


## Every &"name" the code hands to Sfx is an event, and every event is named somewhere outside the table.
func _check_names() -> void:
	var asked: RegEx = RegEx.create_from_string("Sfx\\.(?:play|ui|later)\\([^&)]*&\"([a-z_0-9]+)\"(?: if [^&]*else &\"([a-z_0-9]+)\")?")
	var text: String = ""
	var n: int = 0
	for dir: String in CODE:
		for f: String in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd") or f == "sfx_table.gd":
				continue
			var code: String = FileAccess.get_file_as_string(dir.path_join(f))
			text += code
			for m: RegExMatch in asked.search_all(code):
				for g: int in [1, 2]:
					if not m.get_string(g).is_empty():
						n += 1
						check(SfxTable.EVENTS.has(StringName(m.get_string(g))), "%s asks for %s: in the table" % [f, m.get_string(g)])
	check(n > 40, "the code's calls are found (%d)" % n)
	for ev: StringName in SfxTable.EVENTS:
		check(text.contains("&\"%s\"" % ev), "%s is asked for somewhere" % ev)


# --- the voices ---------------------------------------------------------------------------------------------------------------

## Without an Sfx in the tree every call does nothing (tests, tools).
func _check_silent() -> void:
	Sfx.play(&"hit", Vector2.ZERO)
	Sfx.ui(&"select")
	Sfx.refuse()
	Sfx.later(0.1, &"note")
	check(Sfx._live == null, "no Sfx: nothing to play on, nothing wrong")


func _check_closed() -> void:
	check(not _sfx.open, "closed until a frame was drawn")
	Sfx.play(&"hit", Vector2.ZERO)
	check(_sfx.played.is_empty(), "the world being set up is silent")
	_sfx.open = true
	Sfx.play(&"no_such_event", Vector2.ZERO)
	Sfx.play(&"", Vector2.ZERO)
	check(_sfx.played.is_empty(), "an unknown event is nothing")


func _check_voices() -> void:
	_sfx.clock_ms = 1000
	for i: int in 9:
		Sfx.play(&"hound_growl", Vector2(i * 10, 0))
	check(count(&"hound_growl") == 1 and _sfx.left_out == 8, "nine at one moment: one sound")
	for i: int in 20:
		_sfx.clock_ms += 170
		Sfx.play(&"hound_growl", Vector2.ZERO)
		var busy: int = 0
		for v: Sfx.Voice in _sfx._voices:
			busy += 1 if v.busy(_sfx.clock_ms) and v.ev == &"hound_growl" else 0
		check(busy <= SfxTable.voices(&"hound_growl"), "a pack growls with no more than its voices (%d)" % busy)
	# one moment heard near and far: the nearer place
	forget()
	var cam: Camera2D = Camera2D.new()
	add_node(cam)
	cam.make_current()
	Sfx.play(&"hit", Vector2(300, 0))
	Sfx.play(&"hit", Vector2(30, 0))
	var at: float = -1.0
	for v: Sfx.Voice in _sfx._voices:
		if v.ev == &"hit" and v.busy(_sfx.clock_ms):
			at = v.world.global_position.x
	check(count(&"hit") == 1 and at == 30.0, "far, then near at one moment: the one sound is the near one (%s)" % at)
	Sfx.play(&"death", Vector2(Sfx.REACH_PX + 10.0, 0))
	check_eq(count(&"death"), 0, "past its reach: not at all")
	# an event with one file, at a place and flat: the place's player gets back what the two ears split
	_sfx.clock_ms += 5000
	Sfx.play(&"water", Vector2.ZERO)
	_sfx.clock_ms += 5000
	Sfx.ui(&"water")
	var placed: float = NAN
	var flat: float = NAN
	for v: Sfx.Voice in _sfx._voices + _sfx._ui:
		if v.ev == &"water" and v.world != null:
			placed = v.world.volume_db
		elif v.ev == &"water":
			flat = v.flat.volume_db
	check(is_equal_approx(placed - flat, Sfx.MIDDLE_DB), "as loud in the world as flat (%s, %s)" % [placed, flat])
	cam.enabled = false
	# a full house: the small give way to the weighty, never the other way
	forget()
	_sfx.clock_ms = 100000
	var kinds: Array[StringName] = []
	for ev: StringName in SfxTable.EVENTS:
		if SfxTable.weight(ev) == 2:
			kinds.append(ev)
	for i: int in Sfx.VOICES:
		Sfx.play(kinds[i], Vector2.ZERO)
		_sfx._voices[i].until_ms = _sfx.clock_ms + 5000
	_sfx.clock_ms += 100
	Sfx.play(&"step_grass", Vector2.ZERO)
	check_eq(count(&"step_grass"), 0, "a step does not cut a warning")
	Sfx.play(kinds[Sfx.VOICES], Vector2.ZERO)
	check_eq(count(kinds[Sfx.VOICES]), 1, "another warning takes the oldest's voice")
	# a held key knocks, it does not drum
	forget()
	for i: int in 60:
		_sfx.clock_ms += 16
		Sfx.refuse()
	check(count(&"refuse") in [2, 3], "a second of refused presses: two or three soft knocks (%d)" % count(&"refuse"))
	_sfx.clock_ms += 5000
	forget()
	var bus: int = AudioServer.get_bus_index(GameSettings.SFX_BUS)
	var effects: int = AudioServer.get_bus_effect_count(bus)
	Sfx._limit_bus()
	check(effects == 1 and AudioServer.get_bus_effect_count(bus) == 1 and AudioServer.get_bus_effect(bus, 0) is AudioEffectHardLimiter,
		"one limiter on the effects' bus")


# --- the world, the actions, the bag ----------------------------------------------------------------------------------------------

func edit_of(d: WorldData, layer: int, c: Vector2i, value: int) -> StringName:
	var was: int = d.get_value(layer, c)
	var e: EditLog.WorldEdit = EditLog.WorldEdit.new(layer, c, value)
	EditLog.apply_to_data(d, e)
	return SfxEars.edit_event(d, e, was)


func _check_edits() -> void:
	var d: WorldData = C.open_world()
	var c: Vector2i = Vector2i(5, 5)
	var wall: int = WorldData.Layer.WALL
	var piece: int = WorldData.Layer.PLACEABLE
	var field: int = WorldData.Layer.VEGETATION
	check_eq(edit_of(d, wall, c, Walls.KIND_DOOR), &"build_wood", "a door built")
	check_eq(edit_of(d, wall, c, Walls.KIND_DOOR_OPEN), &"door_open", "opened")
	check_eq(edit_of(d, wall, c, Walls.KIND_DOOR), &"door_close", "closed")
	check_eq(edit_of(d, wall, c, 0), &"demolish", "taken down")
	check_eq(edit_of(d, wall, c, Walls.KIND_STONE), &"build_stone", "a stone wall")
	check_eq(edit_of(d, wall, c, Walls.KIND_STONE), &"", "the same value again: nothing")
	edit_of(d, wall, c, 0)
	d.set_value(wall, c, Walls.KIND_ROCK)
	check_eq(edit_of(d, wall, c, 0), &"rock_break", "bare rock breaks")
	d.set_value(wall, c, Walls.KIND_ROCK)
	d.set_value(WorldData.Layer.ORE, c, 1)
	check_eq(edit_of(d, wall, c, 0), &"ore_break", "rock with ore in it")
	check_eq(edit_of(d, WorldData.Layer.ORE, c, 0), &"", "its ore's own edit: the same moment")
	check_eq(edit_of(d, WorldData.Layer.FLOOR_PIECE, c, 1), &"build_wood", "a floor laid")
	check_eq(edit_of(d, WorldData.Layer.FLOOR_PIECE, c, 0), &"demolish", "and lifted")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_TREE), &"", "a tree grows back: silent")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_STUMP), &"tree_fall", "a tree falls")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_TORCH), &"torch", "a torch")
	check_eq(edit_of(d, piece, c, 0), &"demolish", "taken away")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_ASH_SHRINE), &"", "the generator's shrine: silent")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_ASH_SHRINE_BROKEN), &"shrine_break", "a shrine breaks")
	check_eq(edit_of(d, WorldData.Layer.CORRUPTION, c, 1), &"", "the corruption creeps: silent")
	check_eq(edit_of(d, WorldData.Layer.CORRUPTION, c, 0), &"purify", "purified")
	var dry: Farming.Field = Farming.Field.new(1, 0, false)
	check_eq(edit_of(d, field, c, dry.value()), &"plant", "a seed goes in")
	check_eq(edit_of(d, field, c, Farming.Field.new(1, 0, true).value()), &"", "watered: the can's own sound")
	var ripe: Farming.Field = Farming.Field.new(1, 0, true)
	while not ripe.ripe() and ripe.stage < 20:
		ripe.stage += 1
	check_eq(edit_of(d, field, c, ripe.value()), &"", "it grows: silent")
	check_eq(edit_of(d, field, c, Farming.Field.new(Farming.KIND_NONE, 0, true).value()), &"harvest", "harvested")


func _check_actions() -> void:
	check_eq(Sfx.action_event(RigData.Anim.SWORD, &"sword"), &"sword", "a sword")
	check_eq(Sfx.action_event(RigData.Anim.SWORD), &"sword", "another machine's player (its item unknown here)")
	check_eq(Sfx.action_event(RigData.Anim.WATERING, &"watering_can"), &"water", "the watering can")
	check_eq(Sfx.action_event(RigData.Anim.PICKAXE, Mining.PICKAXE, false), &"swing", "a pickaxe at nothing")
	check_eq(Sfx.action_event(RigData.Anim.AXE, Forest.AXE, true), &"axe", "an axe at a tree")
	check_eq(Sfx.action_event(RigData.Anim.MAGIC, &"potion_healing"), &"drink", "a potion drunk")
	check_eq(Sfx.action_event(RigData.Anim.MAGIC, Purify.HOLY_WATER), &"pour", "holy water")
	check_eq(Sfx.action_event(RigData.Anim.WALK), &"", "walking")
	for skill: StringName in Config.SKILLS:
		var row: Dictionary = Config.SKILLS[skill]
		var anim: int = row["anim"]
		check(Sfx.HEARD_WHERE_THEY_LAND.has(skill) != (not Sfx.action_event(anim, skill).is_empty()), "%s: heard once" % skill)


func _check_bag() -> void:
	var one: Dictionary[StringName, int] = {&"log": 3}
	var more: Dictionary[StringName, int] = {&"log": 4}
	var made: Dictionary[StringName, int] = {&"log": 1, &"planks": 2}
	check_eq(Sfx.bag_event(one, more, &""), &"pickup", "picked up")
	check_eq(Sfx.bag_event(more, one, &""), &"", "used: heard by what used it")
	check_eq(Sfx.bag_event(one, more, Sfx.AT_SHOP), &"coins", "at the merchant")
	check_eq(Sfx.bag_event(more, one, Sfx.AT_CHEST), &"chest_move", "into the chest")
	for kind: StringName in [Crafting.HAND, Crafting.WORKBENCH, Crafting.ANVIL, Crafting.ALCHEMY, Crafting.RELIC]:
		check(Sfx.CRAFT_EVENTS.has(kind) and Sfx.bag_event(one, made, kind) == Sfx.CRAFT_EVENTS[kind], "made at %s" % kind)


# --- the fights ---------------------------------------------------------------------------------------------------------------

## A view on `a`, its first look taken.
func view_on(a: Arena, players: Array[Player]) -> CombatView:
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var entities: Node2D = Node2D.new()
	root.add_child(entities)
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(a, entities)
	forget()
	view.sync(players)
	check(_sfx.played.is_empty(), "the first look only remembers: %s" % [heard()])
	return view


## `n` ticks of `a`, looked at every one.
func watch(a: Arena, view: CombatView, players: Array[Player], n: int) -> void:
	for i: int in n:
		K.ticks(a, players, 1)
		_sfx.clock_ms += 17
		view.sync(players)


func _check_kinds() -> void:
	var acts: Dictionary[StringName, Array] = {
		HereticSim.KNIFE: [&"knife_ready", &"knife_swing"], HereticSim.CROSSBOW: [&"crossbow_wind", &"crossbow"],
		HereticSim.FIREBOMB: [&"bomb_light", &"bomb_throw", &"fire_burst"], HereticSim.FLAGELLANT: [&"whip_ready", &"whip_charge"],
		HereticSim.HOUND: [&"hound_growl", &"hound_lunge"], HereticSim.BLOATED: [&"swell", &"body_burst"],
		HereticSim.ROOT: [&"root_ready", &"spit"],
	}
	for kind: StringName in acts:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), kind)
		var p: Player = player(d, "paladin", h.pos + Vector2(18 if kind == HereticSim.KNIFE or kind == HereticSim.BLOATED else 60, 0))
		var ps: Array[Player] = [p]
		var view: CombatView = view_on(a, ps)
		for i: int in 400:
			watch(a, view, ps, 1)
			p.vitals.hp = Config.PLAYER_HP_MAX
			if heard().has(acts[kind][-1]):
				break
		var got: Array[StringName] = heard()
		for ev: StringName in acts[kind]:
			check(got.has(ev), "%s: %s is heard (%s)" % [kind, ev, got])
		check(got.find(acts[kind][0]) < got.find(acts[kind][1]), "%s: the warning comes first" % kind)
		view.get_parent().queue_free()
	# the priest works on another heretic
	var dp: WorldData = C.open_world(Vector2i(40, 20))
	var ap: Arena = K.kind_arena(dp)
	var priest: HereticSim = ap.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.PRIEST)
	var hurt: HereticSim = ap.spawn_heretic(C.feet(Vector2i(14, 10)))
	hurt.hp = 5
	var pp: Player = player(dp, "paladin", priest.pos + Vector2(96, 0))
	var party: Array[Player] = [pp]
	var pv: CombatView = view_on(ap, party)
	for i: int in 300:
		watch(ap, pv, party, 1)
		pp.vitals.hp = Config.PLAYER_HP_MAX
		if count(&"priest_cast") > 0:
			break
	check(heard().find(&"priest_chant") >= 0 and heard().find(&"priest_chant") < heard().find(&"priest_cast"), "the priest: chant, then cast %s" % [heard()])
	# a hidden map is silent, and what went on there is not caught up on
	pv.entities.visible = false
	forget()
	ap.add_burst(Arena.BurstKind.SLAM, priest.pos, 20.0)
	pv.sync(party)
	pv.entities.visible = true
	pv.sync(party)
	check_eq(count(&"slam"), 0, "what happened on a hidden map")
	pv.get_parent().queue_free()


## Every burst, strike and zone a skill leaves is heard once, when it shows.
func _check_skills() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var none: Array[Player] = []
	var view: CombatView = view_on(a, none)
	for kind: int in Arena.BurstKind.values():
		forget()
		_sfx.clock_ms += 3000
		a.add_burst(kind, Vector2(160, 160), 20.0)
		view.sync(none)
		_sfx.clock_ms += 300
		view.sync(none)
		check(SfxEars.BURSTS.has(kind) and heard() == [SfxEars.BURSTS[kind]] and count(SfxEars.BURSTS[kind]) == 1,
			"burst %s is heard once: %s" % [Arena.BurstKind.find_key(kind), heard()])
	for kind: int in Arena.StrikeKind.values():
		check(SfxEars.STRIKES.has(kind), "strike %d has its call" % kind)
	for kind: int in Arena.ZoneKind.values():
		check(SfxEars.ZONES.has(kind), "zone %d has its sound" % kind)
	for kind: StringName in Config.HERETIC_KINDS:
		check(SfxEars.WARN.has(kind), "%s has a warning" % kind)
	view.get_parent().queue_free()


func _check_leader() -> void:
	var d: WorldData = B.open_dungeon()
	var pillars: Array[Vector2i] = [Vector2i(17, 12)]
	var a: Arena = B.fight_on(d, B.test_room(pillars))
	var f: BossFight = a.boss
	var p: Player = player(d, "paladin", B.near_home(a, Vector2(24, 0)))
	var party: Array[Player] = [p]
	var view: CombatView = view_on(a, party)
	f.wake(party)
	_look(view, party)
	check(heard().has(&"boss_wake"), "it wakes: %s" % [heard()])
	for row: Array in [[BossSim.Attack.CLEAVE, &"boss_warn_cleave", &"boss_cleave"], [BossSim.Attack.VOLLEY, &"boss_warn_fire", &"boss_volley"],
			[BossSim.Attack.BURN, &"boss_warn_fire", &"boss_erupt"]]:
		var what: int = row[0]
		_attack(a, view, party, what)
		var got: Array[StringName] = heard()
		check(got.find(row[1]) >= 0 and got.find(row[1]) < got.find(row[2]), "attack %d: %s then %s: %s" % [row[0], row[1], row[2], got])
	_check_turns(a, view, party, &"boss_phase", &"boss_death")


func _check_saint() -> void:
	var pillars: Array[Vector2i] = [Vector2i(25, 15)]
	var a: Arena = B2.saint_on(pillars)
	var f: BossFight = a.boss
	var p: Player = player(a.data, "miner", B.near_home(a, Vector2(30, 0)))
	var party: Array[Player] = [p]
	var view: CombatView = view_on(a, party)
	f.wake(party)
	_look(view, party)
	check(heard().has(&"saint_wake"), "the saint wakes: %s" % [heard()])
	for row: Array in [[BossSim.Attack.SCATTER, &"saint_warn_scatter", &"pool_land"], [BossSim.Attack.CROSS, &"saint_warn_cross", &"saint_light"],
			[BossSim.Attack.SLAM, &"saint_warn_slam", &"saint_slam"]]:
		var what: int = row[0]
		_attack(a, view, party, what)
		var got: Array[StringName] = heard()
		check(got.find(row[1]) >= 0 and got.find(row[1]) < got.find(row[2]), "attack %d: %s then %s: %s" % [row[0], row[1], row[2], got])
	# its pillar: cracks, leans, lands; another's blow rings off
	forget()
	var pillar: BossFight.Pillar = f.pillars[0]
	pillar.refused_ticks = 20
	_look(view, party)
	check(heard().has(&"clink"), "a blow that is not a miner's: %s" % [heard()])
	for i: int in 200:
		if not pillar.whole():
			break
		f.blow(0, p.get_instance_id(), true)
		_look(view, party)
	check(count(&"pillar_crack") > 0 and count(&"pillar_fall") == 1, "it cracks, then leans: %s" % [heard()])
	f.sim.recover = 9999
	watch(a, view, party, 90)
	check_eq(count(&"pillar_land"), 1, "and lands: %s" % [heard()])
	_check_turns(a, view, party, &"saint_phase", &"saint_death")


func _look(view: CombatView, party: Array[Player]) -> void:
	_sfx.clock_ms += 500
	view.sync(party)


## One attack from its start to a second after its blow.
func _attack(a: Arena, view: CombatView, party: Array[Player], what: int) -> void:
	for p: Player in party:
		p.vitals.hp = Config.PLAYER_HP_MAX
	_sfx.clock_ms += 5000
	forget()
	a.boss.sim.recover = 9999
	a.boss.begin_attack(what, party[0], party)
	for i: int in BossSim.attack_int(what, "telegraph") + 60:
		a.boss.sim.recover = 9999
		watch(a, view, party, 1)
		party[0].vitals.hp = Config.PLAYER_HP_MAX


## Half its HP, then none.
func _check_turns(a: Arena, view: CombatView, party: Array[Player], half: StringName, dead: StringName) -> void:
	_sfx.clock_ms += 5000
	forget()
	var b: BossSim = a.boss.sim
	b.hp -= 1
	_look(view, party)
	check(heard().has(&"boss_hit") or heard().has(&"ward_hit"), "a blow on it: %s" % [heard()])
	b.phase = 2
	_look(view, party)
	check(heard().has(half), "%s: %s" % [half, heard()])
	b.hp = 0
	b.state = BossSim.State.DEAD
	_look(view, party)
	check(heard().has(dead), "%s: %s" % [dead, heard()])
	view.get_parent().queue_free()


# --- the tour and the game ------------------------------------------------------------------------------------------------------

func _check_tour() -> void:
	check(CliOptions.parse(PackedStringArray(["--sfx-tour"])).sfx_tour, "--sfx-tour parses")
	var tour: SfxTour = (load(SfxTour.SCENE) as PackedScene).instantiate() as SfxTour
	add_node(tour)
	await await_frames(1)
	check(tour.at == 0 and tour.sfx.played.has(tour.events[0]), "it starts with the first event")
	tour.sfx.clock_ms = 0
	var guard: int = 0
	while not tour.over() and guard < 20000:
		tour.sfx.clock_ms += 100
		tour._process(0.1)
		guard += 1
	for ev: StringName in SfxTable.EVENTS:
		check(tour.sfx.played.has(ev), "the tour plays %s" % ev)
	check_eq(tour.sfx.played.get(&"lamp_lit", 0), SfxScene.LAMP_STEPS.size(), "the lamps up their scale")
	check_between(guard * 0.1, 60.0, 200.0, "and takes two or three minutes")
	tour.go(3)
	tour.mark()
	check_eq(tour.marked, [tour.events[3]] as Array[StringName], "a marked event is kept for the end's list")
	tour.get_parent().remove_child(tour)
	tour.free()
	_sfx._enter_tree()


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	var s: Sfx = main.get_node(^"Sfx") as Sfx
	var scene: SfxScene = main.get_node(^"SfxScene") as SfxScene
	_sfx = s
	check(s.open and scene != null, "the game has both")
	for m: int in main.arenas:
		main.arenas[m].spawning = false
	main.spawn("cleric")
	var p: Player = main.player
	p.local_input = false
	var r: Rect2i = main.world.data.altar_rect
	p.teleport(Arena.spawn_feet(Vector2i(r.position.x + 1, r.end.y)))
	s.clock_ms = 1000000
	# a world just loaded or joined (not the one of the last look) is told its tier
	scene._data = null
	forget()
	var tier: int = main.world_progress().altar_tier
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	main.world.tier_changed.emit()
	main.world.altar_moved.emit()
	scene._physics_process(TICK)
	main.world.tier_changed.emit()
	check(s.played.is_empty(), "told its altar's tier, nothing was raised: %s" % [heard()])
	main.world_progress().altar_tier = tier
	scene._physics_process(TICK)
	forget()
	# a refused key
	p.skill_refused.emit(0, Skills.HOLY_BURST, Skills.WHY_COOLDOWN)
	check_eq(count(&"refuse"), 1, "a refused skill knocks: %s" % [heard()])
	s.clock_ms += 1000
	p.potion_refused.emit("drink", "no")
	check_eq(count(&"refuse"), 2, "a refused potion too")
	# another map; awake at the altar after a death (the view is still far from there)
	forget()
	scene._map = Config.MAP_DUNGEON
	scene._physics_process(TICK)
	check_eq(count(&"stairs"), 1, "to another map: %s" % [heard()])
	p.vitals.life = Vitals.Life.DEAD
	scene._physics_process(TICK)
	s.clock_ms += 5000
	p.vitals.life = Vitals.Life.ALIVE
	scene._physics_process(TICK)
	scene._physics_process(TICK)
	check(count(&"revive") == 1 and count(&"stairs") == 1, "awake again, once: %s" % [s.played])
	# nightfall and dawn, once each
	main.day_clock.pinned = false
	main.day_clock.set_ticks(Config.DAY_TICKS - 1)
	scene._physics_process(TICK)
	forget()
	main.day_clock.set_ticks(Config.DAY_TICKS)
	for i: int in 5:
		s.clock_ms += 1000
		scene._physics_process(TICK)
	check_eq(count(&"nightfall"), 1, "nightfall, once")
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	for i: int in 5:
		s.clock_ms += 1000
		scene._physics_process(TICK)
	check_eq(count(&"dawn"), 1, "dawn, once")
	# a prayer's lamps
	var pr: Prayer = main.shown_prayer()
	if check(pr != null, "the surface has its prayer"):
		forget()
		pr.phase = Prayer.Phase.TURNS
		scene._physics_process(TICK)
		check_eq(count(&"prayer_start"), 1, "a prayer starts: %s" % [heard()])
		for i: int in pr.lamps.size():
			s.clock_ms += 900
			pr.lamps[i] = Prayer.Lamp.OUT if i == 2 else Prayer.Lamp.LIT
			scene._physics_process(TICK)
		check(count(&"lamp_lit") == pr.lamps.size() - 1 and count(&"lamp_out") == 1, "each lamp, lit or failed: %s" % [s.played])
		s.clock_ms += 900
		pr.phase = Prayer.Phase.IDLE
		scene._physics_process(TICK)
		check_eq(count(&"prayer_end"), 1, "and its end")
	# the altar lifted, set down, raised; the far seal after it
	forget()
	var was: Rect2i = main.world.data.altar_rect
	main.world.altar_moved.emit()
	check_eq(count(&"altar_set"), 1, "the altar set down")
	main.world.data.altar_rect = Rect2i()
	main.world.altar_moved.emit()
	check_eq(count(&"altar_lift"), 1, "and lifted")
	main.world.data.altar_rect = was
	check(SurfaceGen.entrance2_rect(main.world.data).has_area(), "the world has its sealed entrance")
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	main.world.tier_changed.emit()
	check(count(&"altar_raise") == 1 and count(&"seal_break") == 0, "and raised: %s" % [heard()])
	await main.get_tree().create_timer(SfxScene.SEAL_AFTER + 0.2).timeout
	check_eq(count(&"seal_break"), 1, "then the far seal breaks")
	# a door in the shown world, not in the hidden one
	forget()
	var c: Vector2i = Vector2i(r.position.x - 3, r.end.y + 2)
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.KIND_DOOR))
	s.clock_ms += 1000
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.KIND_DOOR_OPEN))
	check(count(&"build_wood") == 1 and count(&"door_open") == 1, "a door built and opened: %s" % [heard()])
	main.world.visible = false
	s.clock_ms += 1000
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.KIND_DOOR))
	check_eq(count(&"door_close"), 0, "a map nobody here looks at is silent")
	main.world.visible = true
	forget()
	check(not main.world.apply_edit(EditLog.WorldEdit.new(main.world.data.layers.size(), c, 1)) and s.played.is_empty(),
		"an edit on a layer that is none: refused, silent, no error")
	main.hud.note("a note")
	check_eq(count(&"note"), 1, "a note in the HUD")
	main.hud._sounds()
	s.clock_ms += 1000
	p.inventory.add(&"log", 1)
	main.hud._sounds()
	check_eq(count(&"pickup"), 1, "one more in the bag: %s" % [heard()])
