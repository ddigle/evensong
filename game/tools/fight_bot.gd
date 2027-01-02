extends SceneTree
## What the bots share that set one player alone (player_bot.gd) against something: the flags, the real game offline with nothing written, a fight for
## every hand, gear, class and seed, a line for each and a table for each hand. A bot extends this and says where it is (map), who is there (set_up), what
## it does beside him (each_tick) and when he has won (won).
##   ... -- [--hands=novice,ordinary] [--classes=paladin,archer] [--gears=basic,iron,silver] [--seeds=1,2,3,4] [--potions=3] [--poison=0] [--herbs=0] [--react=20] [--dash=0.7]
##          [--choice=upheaval] [--only=sweep] [--never=heal,blessing] [--stand=84] [--cancels[=after]] [--flanks] [--minds=1.0] [--cares=1.0] [--soup] [--page] [--zeal=0] [--maps=old|new] [--look=old|ma] [--stats] [--views] [--eyes=now [--hunts=seen]] [--closes[=off]] [--leads] [--taunts] [--swings]
##          [--runes=spits,wide] [--draw=off|all|near|held] [--lag=8] [--shake=4] [--over=off] [--element=earth] [--guard=earth,ice]
## --classes: also thief (the trial class), --gears: also iron-weapon and iron-armour, the one without the other, silver-weapon, silver-iron (that weapon over iron armour and hat), iron-top and iron-hat, that weapon and the one piece. --hands: of PlayerBot.HANDS, --potions: healing potions, --poison and --herbs: the herbalist's own bottles, and herbs for the mist
## (three each; with none of either a herbalist has the weapon's skill alone), --react: how many ticks he takes to see what is coming, --dash: how often he manages the dash he needs,
## --views: a line for every blow, with whether its dealer was on the screen as it began (view_log.gd), --eyes: he notices only what that picture of it shows, --hunts=seen: strikes only whom it shows, and goes for those first (with nobody on it he still knows where the others are),
## --look: ma = a new map seen with its ground turned, which turns where a shot meets a body too (MapCam, Combat.lifted); without it as a game is, as without --maps
## (Config.NEW_MAPS_USUAL: say both, for a table is held against another of the same map alone),
## --closes: a fighter steps up to who walks away from him and swings only what still reaches it, as an ordinary hand does by himself since 2026-12-31 and a novice does not (=off: nobody does, as in the tables before that), --leads: what falls later goes where his foe will be by then,
## --taunts: a paladin taunts whenever he can and somebody is near (left to himself he never does, alone), --swings: what his plain blows came to (swing_log.gd),
## --runes: what is cut into his silver gear (RUNES), each into the first piece it fits; its line then ends with the elites he felled of each kind (elites_of=) and the second he had felled so many as open their talents (hidden only draws: it changes nothing for a bot),
## --draw: whether his arrow goes with the mouse till it leaves the string (the game's own --test-draw; without it as a game is), --lag: his mouse is so many ticks behind his foe, --shake: and so many degrees off (one standard deviation, each way for about a sixth of a second),
## --over=off: he waits out what is left of a swing that has landed before he casts, throws or drinks, as in every table of balance.md that does not say he cuts it; else he does it in its place, as the game lets him (Config.SKILL_CUTS_SWING),
## --element: the basic enchant on the weapon in his hand (Element: its plain blows, no skill's, land harder: fire's on heretics, ice's on beasts, earth's on bosses and shrines), --guard: and on what he wears, a piece each, the coat,
## the hat and on (Gear.PARTS), the last for the rest (ice against what flies, earth against blows; two pieces of one count once, and fire is only a light),
## --choice: the skill in slot 3 (of the class or classes that have it), --only: the one skill he casts, --never: those he leaves alone,
## --stand: how far off he stands with a bow or the holy light (px), --flanks: he goes round behind the horned one while it is at an attack or stands after one, --cancels: he dashes out of every swing that has landed (=after: only once it is over; what he casts over a swing takes the place of that dash, so with --over=off), --minds: between a novice (0) and an ordinary hand
## (1), the share of the attacks he minds, and, if --cares gives no other, of the time he keeps his distance and holds his blows, --soup: he has just eaten one, --page: his class's page of the collection is full (its benefit is lit, and what any five rows light: one more armour), --zeal: percent more on what he lands (the altar's), --maps=new: the wide dungeons a new world has, --stats: what the arena counted, a line a fight. Exit 0 when every fight ran.

const PlayerBot = preload("res://tools/player_bot.gd")
const ViewLog = preload("res://tools/view_log.gd")
const SwingLog = preload("res://tools/swing_log.gd")

var hands: PackedStringArray = ["novice", "ordinary"]
var classes: PackedStringArray = Config.CLASSES.duplicate()
var gears: PackedStringArray = ["basic", "iron", "silver"]
var seeds: PackedStringArray = ["1", "2", "3", "4"]
var potions: int = 3
var poison: int = 0
var herbs: int = 0
var react: int = PlayerBot.REACT
var dash_chance: float = PlayerBot.DASH_CHANCE
var choice: StringName = &""
var only: StringName = &""
var never: PackedStringArray = []
var cancels: bool = false
var flanks: bool = false
var after: bool = false
var minds: float = 1.0
var cares: float = -1.0
var soup: bool = false
var eyes: String = ""
var hunts_seen: bool = false
var closes: String = ""  # "": as his hand does
var leads: bool = false
var taunts: bool = false
var page: bool = false
var zeal: int = 0
## Why this seed has no such fight (set_up says it at once, each_tick by the end): a line instead of a row in the table.
var left_out: String = ""
var look: String = ""  # --look, as it was given
const RUNES: Dictionary[String, int] = {"fangs": Talents.FANGS, "leader": Talents.LEADER, "wide": Talents.WIDE, "scattered": Talents.SCATTERED, "spits": Talents.SPITS, "hidden": Talents.HIDDEN}
var runes: PackedStringArray = []
var element: String = ""
var guard: PackedStringArray = []
var draw: String = ""
var lag: int = 0
var shake: float = 0.0
var over: bool = true
var stand: float = PlayerBot.FAR_PX
var max_seconds: int = 120


# --- the bot's own ----------------------------------------------------------------------------------------------

## Its flag `flag` with `value`; false: it has no such flag, or not with that value.
func own_flag(_flag: String, _value: String) -> bool:
	return false


## What it is called in its lines.
func title() -> String:
	return ""


func map() -> int:
	return Config.MAP_SURFACE


## Him in place and his foes with him; what is wrong, "" nothing. The arena is empty and quiet, `p` dressed.
func set_up(_a: Arena, _p: Player, _world_seed: int) -> String:
	return ""


## Him: a bot whose foe is no heretic has its own.
func player(main: Main, a: Arena, p: Player, hand: String, gear: String, world_seed: int) -> PlayerBot:
	return PlayerBot.new(main, a, p, hand, gear, world_seed)


## Before every tick, and once when it is over; `bot` is there to be told what to do.
func each_tick(_a: Arena, _bot: PlayerBot) -> void:
	pass


func won(a: Arena) -> bool:
	return a.alive_heretics() == 0


func lost(p: Player) -> bool:
	return not p.vitals.alive()


# --- what they share ----------------------------------------------------------------------------------------------

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--hands":
				hands = value.split(",", false)
			"--classes":
				classes = value.split(",", false)
			"--gears":
				gears = value.split(",", false)
			"--seeds":
				seeds = value.split(",", false)
			"--potions":
				potions = value.to_int()
			"--poison":
				poison = value.to_int()
			"--herbs":
				herbs = value.to_int()
			"--react":
				react = value.to_int()
			"--dash":
				dash_chance = value.to_float()
			"--choice":
				choice = StringName(value)
			"--only":
				only = StringName(value)
			"--never":
				never = value.split(",", false)
			"--stand":
				stand = value.to_float()
			"--flanks":
				flanks = true
			"--cancels":
				if arg.contains("=") and value != "after":
					_wrong("%s: --cancels or --cancels=after" % arg)
					return
				cancels = true
				after = value == "after"
			"--minds", "--cares":
				if not value.is_valid_float() or value.to_float() < 0.0 or value.to_float() > 1.0:
					_wrong("%s: from 0 to 1" % arg)
					return
				if arg.begins_with("--minds"):
					minds = value.to_float()
				else:
					cares = value.to_float()
			"--hunts":
				hunts_seen = value == "seen"
				if not hunts_seen:
					_wrong("%s: seen" % arg)
					return
			"--eyes":
				if not ViewLog.VIEWS.has(value):
					_wrong("%s: one of %s" % [arg, ", ".join(ViewLog.VIEWS)])
					return
				eyes = value
			"--element":
				element = value
			"--guard":
				guard = value.split(",", false)
			"--runes":
				runes = value.split(",", false)
			"--draw":
				if not DrawAim.WORDS.has(value):
					_wrong("%s: one of %s" % [arg, ", ".join(DrawAim.WORDS.keys())])
					return
				draw = value
			"--lag", "--shake":
				if not (value.is_valid_int() if arg.begins_with("--lag") else value.is_valid_float()) or value.to_float() < 0.0:
					_wrong("%s: --lag=ticks, --shake=degrees" % arg)
					return
				if arg.begins_with("--lag"):
					lag = value.to_int()
				else:
					shake = value.to_float()
			"--over":
				if arg.contains("=") and value not in ["on", "off"]:
					_wrong("%s: --over or --over=off" % arg)
					return
				over = value != "off"
			"--closes":
				closes = value if arg.contains("=") else "on"
				if closes not in ["on", "off"]:
					_wrong("%s: --closes or --closes=off" % arg)
					return
			"--leads":
				leads = true
			"--taunts":
				taunts = true
			"--soup":
				soup = true
			"--page":
				page = true
			"--maps":
				if not value in ["old", "new"]:
					_wrong("%s: old or new" % arg)
					return
				Village.new_kind = Village.Kind.RIVER if value == "new" else Village.Kind.OAK
			"--look":
				if not value in ["old", "ma"]:
					_wrong("%s: old or ma" % arg)
					return
				look = arg
			"--zeal":
				zeal = value.to_int()
			"--stats", "--views", "--swings":
				pass
			_:
				if not own_flag(arg.get_slice("=", 0), value):
					_wrong("there is no %s" % arg)
					return
	if hunts_seen and eyes.is_empty():
		_wrong("--hunts=seen: with --eyes, which say what he sees")
		return
	if not own_wrong().is_empty():
		_wrong(own_wrong())
		return
	if look == "--look=ma" and Village.new_kind != Village.Kind.RIVER:
		_wrong("--look=ma: only a new map is turned (--maps=new)")
		return
	if not (_known("--hands", hands, PackedStringArray(PlayerBot.HANDS.keys())) and _known("--classes", classes, Config.CLASSES + PackedStringArray([Thief.ID]))
			and _known("--gears", gears, PackedStringArray(["basic"] + PlayerBot.HALF_GEAR.keys() + Config.READY_GEAR.keys()))):
		return
	for c: String in classes:
		if not choice.is_empty() and (not Skills.choices(c).has(choice) or c == Thief.ID) or not only.is_empty() and Skills.slot_of(c, only) < 0 and only != choice:
			_wrong("the %s has no %s, or the bot does not know it" % [c, choice if not choice.is_empty() and not Skills.choices(c).has(choice) else only])
			return
	for id: String in never:
		if not Array(classes).any(func(c: String) -> bool: return Skills.slot_of(c, StringName(id)) >= 0 or Skills.choices(c).has(StringName(id))):
			_wrong("--never=%s: none of %s has it" % [id, ", ".join(classes)])
			return
	if not element.is_empty() and not _known("--element", [element], PackedStringArray(Element.ALL)) or not _known("--guard", guard, PackedStringArray(Element.ALL)):
		return
	if not _known("--runes", runes, PackedStringArray(RUNES.keys())):
		return
	for s: String in seeds:
		if not s.is_valid_int():
			_wrong("--seeds=%s: whole numbers" % s)
			return
	_go.call_deferred()


## What is wrong with the flags of its own taken together, "" for nothing.
func own_wrong() -> String:
	return ""


## `runes` cut into what of his gear they fit, one a piece; what is wrong, "" nothing.
func _cut(p: Player) -> String:
	var gear: Array[ItemStack] = Gear.wearing(p.inventory)
	for i: int in p.inventory.size():
		if p.inventory.stack_at(i) != null and not gear.has(p.inventory.stack_at(i)):
			gear.append(p.inventory.stack_at(i))
	if not runes.is_empty():
		p.talents = Talents.new()  # Main hands him his on its own frames, which a bot's fight has none of
	for word: String in runes:
		var at: int = gear.find_custom(func(s: ItemStack) -> bool: return Talents.fits(s.id, RUNES[word]) and s.rune == Talents.NONE)
		if at < 0:
			return "--runes=%s: nothing of his is left to cut it into" % word
		gear[at].rune = RUNES[word]
	return _enchant(p)


## `element` put on his weapon and `guard` on what he wears; what is wrong, "" nothing.
func _enchant(p: Player) -> String:
	if not element.is_empty():
		var w: ItemStack = p.inventory.selected_stack()
		w.id = Element.variant(w.id, element)
		if ItemDB.get_def(w.id) == null:
			return "--element=%s: his weapon takes none" % element
	var worn: Array[ItemStack] = Gear.wearing(p.inventory)
	if guard.size() > worn.size():
		return "--guard=%s: he wears %d" % [",".join(guard), worn.size()]
	for i: int in (worn.size() if not guard.is_empty() else 0):
		worn[i].id = Element.variant(worn[i].id, guard[mini(i, guard.size() - 1)])
	return ""


func _known(flag: String, given: PackedStringArray, known: PackedStringArray) -> bool:
	for one: String in given:
		if not known.has(one):
			_wrong("%s=%s is not one of %s" % [flag, one, ", ".join(known)])
			return false
	return true


func _wrong(why: String) -> void:
	push_error("fight_bot: " + why)
	quit(2)


func _go() -> void:
	for hand: String in hands:
		var fights: Array[PlayerBot.Fight] = []
		for gear: String in gears:
			for c: String in classes:
				for s: String in seeds:
					var f: PlayerBot.Fight = await _fight(hand, c, gear, s.to_int())
					if f == null:
						quit(1)
						return
					if not left_out.is_empty():
						print("EVENSONG_BOT %s left out: class=%s gear=%s seed=%s %s" % [title(), c, gear, s, left_out])
						continue
					print(f.line("%s hand=%s" % [title(), hand]))
					fights.append(f)
		print("\n%s, %s, %s, react %d, minds %s, cares %s, %d potions, soup %s, page %s, zeal %d, %d poison, %d herbs, %d seeds\n%s\n%s\n" % [title(), hand,
			PlayerBot.seen_as(), react, minds, cares if cares >= 0.0 else minds, potions, soup, page, zeal, poison, herbs, seeds.size(), PlayerBot.table(fights), PlayerBot.said()])
	quit(0)


func _fight(hand: String, c: String, gear: String, world_seed: int) -> PlayerBot.Fight:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = PlayerBot.flags(c, PackedStringArray(["--world=FightBot", "--no-save", "--seed=%d" % world_seed, "--weather=clear"] + (["--third-dungeon"] if map() == Config.MAP_DUNGEON3 else []) + ([] if look.is_empty() else [look]) + ([] if draw.is_empty() else ["--test-draw=" + draw]) + [
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_fight_bot_%d" % OS.get_process_id())]))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	if map() != Config.MAP_SURFACE:
		main.travel(map())
	main.ensure_combat(map())
	var a: Arena = main.arenas[map()]
	var p: Player = main.player
	if a.day != null:
		a.day.pin("night")
	a.spawning = false
	a.herd = null
	a.heretics.clear()
	a.elite_rest = 0
	var why: String = PlayerBot.dress(p, gear, {&"potion_healing": potions,
		&"potion_poison": poison if c == Potions.HERB_CLASS else 0, Config.HERBALIST_MATERIAL_ITEM: herbs if c == Potions.HERB_CLASS else 0})
	left_out = ""
	if why.is_empty():
		why = _cut(p)
	if why.is_empty():
		why = set_up(a, p, world_seed)
	if not why.is_empty():
		_wrong("%s %s seed %d: %s" % [c, gear, world_seed, why])
		return null
	if not left_out.is_empty():
		root.remove_child(main)
		main.free()
		return PlayerBot.Fight.new()
	var bot: PlayerBot = player(main, a, p, hand, gear, world_seed)
	bot.react = react
	bot.dash_chance = dash_chance
	bot.only = only
	bot.never = never
	bot.cancels = cancels
	bot.flanks = flanks
	bot.after = after
	bot.minds = minds
	bot.cares = cares if cares >= 0.0 else minds
	bot.stand = stand
	bot.lag = lag
	bot.shake = shake
	bot.casts_over = over
	if not closes.is_empty():
		bot.closes = closes == "on"
	bot.leads = leads
	bot.taunts = "ready" if taunts else "never"
	p.skills.choice = choice
	if page:
		if p.data.collection == null:
			p.data.collection = Collection.new()
		p.data.collection.put_test_page(p.class_id())
		if not p.data.collection.benefit(&"all"):  # the rows of a class only being tried count for nothing (Collection.count): what everyone gets of so many entries he has of another's
			p.data.collection.put_test_page("paladin", Collection.needed_for(&"all"))
	if soup:
		p.meal.fill()
	if zeal > 0:
		p.skills.zeal_pct = zeal
		p.skills.zeal_ticks = Config.PRAYER_ZEAL_TICKS
	var views: ViewLog = ViewLog.new(a, p) if OS.get_cmdline_user_args().has("--views") else null
	if not eyes.is_empty():
		bot.eyes = (views if views != null else ViewLog.new(a, p)).sees.bind(ViewLog.VIEWS.find(eyes))
		bot.hunts_seen = hunts_seen
	if views != null:
		print("EVENSONG_VIEW covers %s" % views.covers())
	var swings: SwingLog = SwingLog.new(a, bot) if OS.get_cmdline_user_args().has("--swings") else null
	var opened: Dictionary[StringName, int] = {}  # the second the third elite of a kind fell
	for t: int in max_seconds * Config.NET_TICK_RATE:
		each_tick(a, bot)
		if views != null:
			views.before()
		if swings != null:
			swings.before()
		bot.step()
		if not runes.is_empty():
			for k: StringName in p.talents.felled:
				if p.talents.felled[k] >= Config.TALENT_ELITES and not opened.has(k):
					opened[k] = t / Config.NET_TICK_RATE
		if views != null:
			views.after("%s hand=%s class=%s gear=%s seed=%d" % [title(), hand, c, gear, world_seed])
		if swings != null:
			swings.after()
		if bot.over(won(a), lost(p)):
			break
	each_tick(a, bot)  # what the last tick did is in its notes too
	if not runes.is_empty():
		bot.fight.note += " elites_of=%s open=%s" % [",".join(p.talents.felled.keys().map(func(k: StringName) -> String: return "%s:%d" % [k, p.talents.felled[k]])),
			",".join(opened.keys().map(func(k: StringName) -> String: return "%s@%d" % [k, opened[k]]))]
	if swings != null:
		print(swings.line("%s hand=%s class=%s gear=%s seed=%d result=%s seconds=%.1f taken=%d" % [title(), hand, c, gear, world_seed, bot.fight.result, bot.fight.seconds, bot.fight.taken]))
	if OS.get_cmdline_user_args().has("--stats"):
		print("EVENSONG_BOT stats %s" % a.stats)
	root.remove_child(main)
	main.free()
	return bot.fight
