extends "res://tests/base_test.gd"
## 2-3 text: what the screen says in Korean. Every item has a name and says what it does and who or where (the silver gear of R79 too,
## before the item table has it), every collection entry, benefit, station and effect has its words, every WHY_* constant a key press
## can meet has a line of its own (walked over every script of the game, so a new one without words fails here), and every line fits
## where it is drawn on the 480x270 canvas.

const C := preload("res://tests/test_combat.gd")
const M := preload("res://tests/test_mining.gd")
const VIEW: Vector2i = Vector2i(480, 270)
## The top of the player standing in the middle of VIEW (a card beside a panel ends over it), and the room between the bars and the notes.
const HEAD_Y: int = 107
const BOSS_ROOM: int = 220
## The new-character panel's left column (300 px less its 8 px margins, the 72 px figure and the 4 px between).
const CLASS_INFO_WIDTH: int = 208
const DIRS: PackedStringArray = ["res://actors", "res://combat", "res://core", "res://items", "res://net", "res://ui", "res://world"]
## WHY_* constants that answer no key press, so the HUD never says them: where the merchant may come down (items/merchant.gd: the rule
## picks another place), and why a lost host's altar was put back (a log line).
const NOT_A_KEY: Dictionary[String, Array] = {
	"res://items/merchant.gd": ["WHY_SURFACE", "WHY_NO_ALTAR", "WHY_DARK", "WHY_ALTAR", "WHY_NOT_OPEN", "WHY_NOT_GRASS", "WHY_GROWING",
		"WHY_DROP", "WHY_UNREACHABLE"],
	"res://core/main.gd": ["WHY_RESTORED_HOST_LEFT"],
}
## ● gameplay-design §7 R79: items of the altar's second tier.
const R79: Array[StringName] = [&"ingot_silver", &"sword_t2", &"bow_t2", &"holy_light_t2", &"pickaxe_t2", &"sickle_t2", &"armor_t2"]


func run() -> Array[String]:
	_check_items()
	_check_words()
	_check_refusals()
	_check_fits()
	_check_prompt_row()
	_check_hud()
	await _check_main()
	_check_request_hints()
	_check_skill_keys()
	_check_key_tags()
	_check_card_fold()
	return failures


## A skill slot's key: on a small cap over the slot's lower edge, or (in Korean, or longer) on one above the slot, whole; cut only when it is wider than
## SKILL_KEY_OUT_MAX_W.
func _check_skill_keys() -> void:
	for row: Array in [["Tab", "Tab을", "Tab으로"], ["Ctrl", "Ctrl을", "Ctrl로"], ["Home", "Home을", "Home으로"], ["PgDn", "PgDn을", "PgDn으로"],
			["Shift", "Shift를", "Shift로"], ["F", "F를", "F로"], ["L", "L을", "L로"]]:
		var key: String = row[0]
		check_eq([NamesKo.josa(key, "을", "를"), NamesKo.with_key(key)] as Array[String], [row[1], row[2]] as Array[String], "%s with its particles" % key)
	var o: Vector2i = Vector2i(100, 200)
	var slot: Rect2i = Rect2i(o, Vector2i(Hud.SLOT, Hud.SLOT))
	for label: String in ["[", "Kp 1", "휠 클릭", "숫1", "Bracketleft", "Mouse Wheel Down"]:
		var shown: String = Hud.skill_key_text(label)
		var w: int = UiText.width(label)
		if w <= Hud.SKILL_KEY_OUT_MAX_W:
			check_eq(shown, label, "the key '%s' shown whole" % label)
		else:
			check(label.begins_with(shown) and UiText.width(shown) <= Hud.SKILL_KEY_OUT_MAX_W and shown.length() >= 1,
				"the key '%s' (%d px) cut to the widest plate: '%s'" % [label, w, shown])
		var plate: Rect2i = Hud.skill_key_plate(o, shown)
		check(plate.end.y == Hud.skill_bar_rect(Config.HOTBAR_SLOTS, VIEW).position.y - 1 - (Hud.skill_slot_origin(0, Config.HOTBAR_SLOTS, VIEW).y - slot.position.y) and absi(plate.get_center().x - slot.get_center().x) <= 1 and plate.size.x == UiText.width(shown) + 2,
			"R84: the key '%s': its plate above the slot and the resource bar over it, centred (%s)" % [label, plate])
	for small: Array in [["1", "1"], ["R", "R"], ["q", "Q"], ["[", ""], ["LB", "LB"], ["Tab", "TAB"], ["Caps", "CAPS"], ["PgUp", "PGUP"], ["Shift", ""], ["숫4", ""], ["휠", ""], ["?", ""]]:
		var label: String = small[0]
		check_eq(Hud.skill_key_small(label), str(small[1]), "the key '%s' on a small cap" % label)
	var last: Rect2i = Rect2i()
	for at: int in 4:
		var cap: Rect2i = Hud.skill_key_cap(Hud.skill_slot_origin(at, Config.HOTBAR_SLOTS, VIEW), "PGUP").grow(1)
		check(not cap.intersects(last) and cap.end.y <= VIEW.y and cap.position.y > VIEW.y - Hud.BOTTOM - Hud.SLOT / 2, "small caps side by side, whole in the picture and over the slot's lower half (%s)" % cap)
		last = cap
	for wide: String in ["Shift", "Space", "숫4"]:
		check_eq(Hud.skill_key_text(wide), wide, "R84: '%s' whole (%d px)" % [wide, UiText.width(wide)])
	# Review (12-12): what a slot draws for a key the player changed is that whole name (not its first three letters).
	var kp1: InputEventKey = InputEventKey.new()
	kp1.physical_keycode = KEY_KP_1
	var bracket: InputEventKey = InputEventKey.new()
	bracket.physical_keycode = KEY_BRACKETLEFT
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_MIDDLE
	var shift: InputEventKey = InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	var rebound: GameSettings = GameSettings.new()
	rebound.bind(&"skill_1", kp1)
	rebound.bind(&"skill_2", bracket)
	rebound.bind(&"skill_3", wheel)
	check_eq([Hud.skill_key_shown(0), Hud.skill_key_shown(1), Hud.skill_key_shown(2), Hud.skill_key_shown(3)], ["1", "2", "3", "R"],
		"setup: the default keys")
	rebound.apply()
	check_eq([Hud.skill_key_shown(0), Hud.skill_key_shown(1), Hud.skill_key_shown(2), Hud.skill_key_shown(3)], ["숫1", "[", "휠", "R"],
		"the slots draw the changed keys' whole names")
	rebound.bind(&"skill_signature", shift)  # R84: too long for a small cap: whole, above the slot
	rebound.apply()
	var r_key: String = Hud.skill_key_shown(3)
	check_eq(r_key, "Shift", "R on Shift draws its whole name")
	# Three wide names side by side: none runs into another nor into the resource bar, and the row's words stand over them all.
	for row: Array in [[&"skill_1", KEY_SHIFT], [&"skill_2", KEY_SPACE], [&"skill_3", KEY_ENTER]]:
		var action: StringName = row[0]
		var code: Key = row[1]
		var key_ev: InputEventKey = InputEventKey.new()
		key_ev.physical_keycode = code
		rebound.bind(action, key_ev)
	rebound.apply()
	var plates: Array[Rect2i] = Hud.skill_key_plates(Config.HOTBAR_SLOTS, VIEW)
	var bar_top: Rect2i = Hud.skill_bar_rect(Config.HOTBAR_SLOTS, VIEW).grow(1)
	for i: int in plates.size():
		check(plates[i].has_area() and not plates[i].intersects(bar_top) and (i == 0 or not plates[i].intersects(plates[i - 1].grow(1))),
			"the plate of slot %d (%s) is clear of the bar and of its neighbour" % [i, plates[i]])
		check(Hud.skill_text_left("집중 100 필요", Config.HOTBAR_SLOTS, VIEW).y + UiText.LINE <= plates[i].position.y, "the words stand over it")
	# A long refusal reaches as far as that line, on the rows wide names lift it to: it goes over the refusal's plate.
	var long: String = "가".repeat(40)
	var line: String = NamesKo.skill(&"guardian_oath")
	var lifted: Rect2i = Rect2i(Hud.skill_text_left(line, Config.HOTBAR_SLOTS, VIEW), Vector2i(UiText.width(line), UiText.LINE))
	check(lifted.intersects(Hud.refused_plate(long, Config.HOTBAR_SLOTS, VIEW)), "setup: they would run into each other")
	var moved: Rect2i = Rect2i(Hud.skill_text_left(line, Config.HOTBAR_SLOTS, VIEW, long), lifted.size)
	check(not moved.intersects(Hud.refused_plate(long, Config.HOTBAR_SLOTS, VIEW)) and moved.position.y < lifted.position.y, "it stands over it: %s" % moved)
	check_eq(Hud.skill_text_left(line, Config.HOTBAR_SLOTS, VIEW, "가"), lifted.position, "a short one leaves it where it was")
	for side: int in [8, 9]:
		var thumb: InputEventMouseButton = InputEventMouseButton.new()
		thumb.button_index = side as MouseButton
		rebound.bind(&"skill_1" if side == 8 else &"skill_2", thumb)
	rebound.apply()
	check_eq([Hud.skill_key_shown(0), Hud.skill_key_shown(1)], ["마8", "마9"], "the thumb buttons keep their numbers")
	for row: Array in [[KEY_HOME, false], [KEY_HOMEPAGE, true]]:
		var code: Key = row[0]
		var home: InputEventKey = InputEventKey.new()
		home.physical_keycode = code
		rebound.bind(&"skill_3", home)
		rebound.apply()
		check_eq(Hud.skill_key_plates(Config.HOTBAR_SLOTS, VIEW)[2].has_area(), row[1], "'%s': one whose name is cut is on no small cap (it would be another key's)" % Hud.skill_key_name(2))
	GameSettings.new().apply()  # the project's keys again
	check_eq(Hud.skill_key_shown(0), "1", "the default key again")
	for plate: Rect2i in Hud.skill_key_plates(Config.HOTBAR_SLOTS, VIEW):
		check(not plate.has_area(), "none of the default keys stands above its slot")


## Review (12-12): a key is shown in [ ] in the prompt and the next step's line, a bracket key ('[', ']', '] 길게') in < > ('[]] 묵상' read as
## nothing); the prompt's box is as wide as what is drawn.
func _check_key_tags() -> void:
	check_eq([Hud.key_tag("F"), Hud.key_tag("Tab"), Hud.key_tag("숫1"), Hud.key_tag("F 길게")], ["[F]", "[Tab]", "[숫1]", "[F 길게]"],
		"other keys in brackets")
	check_eq([Hud.key_tag("]"), Hud.key_tag("["), Hud.key_tag("] 길게")], ["<]>", "<[>", "<] 길게>"], "a bracket key in < >")
	for key: String in ["F", "]"]:
		check_eq(Hud.prompt_rect(key, "묵상", Config.HOTBAR_SLOTS, VIEW).size.x,
			UiText.width(Hud.key_tag(key)) + Config.PROMPT_KEY_GAP + UiText.width("묵상"), "the prompt's box with the key '%s'" % key)


## `text` is finished Korean: some Hangul, no {name} left over, no id or English log word.
func _korean(text: String, what: String) -> void:
	var hangul: bool = false
	for i: int in text.length():
		hangul = hangul or (text.unicode_at(i) >= 0xAC00 and text.unicode_at(i) <= 0xD7A3)
	check(hangul and not text.contains("{") and not text.contains("_"), "%s says it in Korean: '%s'" % [what, text])


func _check_items() -> void:
	var ids: Array[StringName] = ItemDB.ids()
	for id: StringName in R79:
		if not ids.has(id):
			ids.append(id)
	var names: Dictionary[String, StringName] = {}
	NamesKo.throws_told = true  # a Main of another test left its own
	for id: StringName in ids:
		_korean(NamesKo.item(id), "the name of %s" % id)
		check(not names.has(NamesKo.item(id)), "%s shares its name with %s" % [id, names.get(NamesKo.item(id), &"")])
		names[NamesKo.item(id)] = id
		_korean(NamesKo.item_does(id), "what %s does" % id)
		_korean(NamesKo.item_note(id), "who or where of %s" % id)
	for id: StringName in NamesKo.ITEM_INFO:
		check(ids.has(id), "the text of %s belongs to an item" % id)
	# The numbers are Config's, and a potion's are its grade's.
	for g: int in [ItemDB.Grade.COMMON, ItemDB.Grade.FINE]:
		check(NamesKo.item_does(&"potion_healing", g).contains(str(Config.POTION_HEAL_HP[g])), "the healing potion's number, grade %d" % g)
	check(NamesKo.item_does(&"armor_t1").contains(str(Config.ARMOR_DEFENCE[&"armor_t1"])) and
		NamesKo.item_does(&"armor_rare").contains(str(Config.ARMOR_DEFENCE[&"armor_rare"])), "an armour says its own defence")
	for id: StringName in [&"armor_rare", &"armor_rare_fire", &"armor_rare_ice", &"armor_rare_earth"] as Array[StringName]:
		check(NamesKo.item_does(id).contains("스태미나가 %d만" % Gear.dash_cost(ItemStack.new(id, 1, 0))) and Gear.dash_cost(ItemStack.new(id, 1, 0)) < Config.DASH_STAMINA, "%s says what a dash in it takes" % id)
	check(NamesKo.item_does(&"sword_t1").begins_with("피해가 검의 "), "better gear is measured by the plain one: %s" % NamesKo.item_does(&"sword_t1"))
	# What a card claims of a rule is the rule's: a click drinks the poison too, and who hunts the worn hide.
	var warning: String = NamesKo.item_warns(&"potion_poison")
	_korean(warning, "what the poison potion's click does")
	check_eq(InfoCard.of_stack(ItemStack.new(&"potion_poison", 1, ItemDB.Grade.COMMON)).says(warning), Config.DRINK_POISON_HARMS,
		"its card warns of it")
	check(NamesKo.item_note(&"stone_a").contains(NamesKo.item(&"pickaxe_t1")) and Shop.offers().any(func(o: Shop.Offer) -> bool: return o.item == &"pickaxe_t1"),
		"the merchant sells the iron pickaxe, as the stone's card says")  # playtest 12-11 (craft-8)
	for kind: StringName in Config.CREATURES:
		var hunted: Array = Config.CREATURES[kind]["drops_hunter"]
		check(not hunted.any(func(row: Array) -> bool: return row[0] == &"hide_worn"), "no archer's %s gives the worn hide, as its card says" % kind)
	check(NamesKo.item_note(&"hide_worn").begins_with(NamesKo.class_name_of(Config.HUNTER_CLASS) + " 말고"), "the worn hide names who does not get it")
	check_eq(NamesKo.used_at(&"log"), "손 제작 · 작업대", "the stations that take a log")
	check_eq([NamesKo.used_at(&"mushroom_a"), NamesKo.used_at(&"herb_clump")], ["작업대", ""], "a mushroom goes into the soup, a clump of grass into nothing")
	check_eq(NamesKo.used_at(ItemDB.MONEY), "", "nor is money: that a boss is called with it is not told before")
	check_eq(NamesKo.item(&"no_such_item"), "no_such_item", "an unknown id shows as itself")


func _check_words() -> void:
	# Playtest 12-11 (start-14): the particle after a word follows its last syllable ("줍기·상호작용과", "대시와").
	check_eq(NamesKo.josa("줍기·상호작용", "과", "와"), "줍기·상호작용과", "과 after a closed syllable")
	check_eq(NamesKo.josa("대시", "과", "와"), "대시와", "와 after an open one")
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var id: StringName = row["id"]
		check(NamesKo.ENTRIES.has(id), "the entry %s has a name" % id)
		_korean(NamesKo.entry_how(row), "how %s is registered" % id)
	for id: StringName in Collection.benefits():
		_korean(NamesKo.benefit(id), "what the benefit %s gives" % id)
		check(NamesKo.BENEFITS_LIT.has(id) and UiText.width(NamesKo.benefit_lit(id)) <= VIEW.x - 16, "and as it is lit, in one line: %s" % NamesKo.benefit_lit(id))
	for r: Crafting.Recipe in Crafting.recipes():
		check(NamesKo.STATIONS.has(r.station), "the station %s has a name" % r.station)
		if r.is_repair():  # quality 12-11: the anvil's rows say what they repair (its kind; the card names it whole)
			var label: String = NamesKo.recipe_label(r)
			var what: String = label.trim_suffix(" " + NamesKo.REPAIR)
			check(label.ends_with(" " + NamesKo.REPAIR) and not what.is_empty() and NamesKo.item(r.repair).ends_with(what)
				and NamesKo.recipe(r).begins_with(NamesKo.item(r.repair)), "the repair row %s names what it repairs: '%s'" % [r.id, label])
	var bench: Dictionary[String, StringName] = {}
	for r: Crafting.Recipe in Crafting.recipes_for(Crafting.RELIC):
		var label: String = NamesKo.recipe_label(r)
		check(r.day or not bench.has(label), "the relic bench's row '%s' is one thing's alone (%s, %s)" % [label, r.id, bench.get(label, &"")])
		check(r.vow.is_empty() or r.day or label.ends_with("다짐") and not label.contains(NamesKo.VOWS[r.vow]), "a vow's row says that it is one and what it asks, not what it gives: '%s'" % label)
		bench[label] = r.id
	var enchants: Dictionary[String, StringName] = {}
	for r: Crafting.Recipe in Crafting.recipes():
		if r.enchants() and not r.moves() and not r.for_him():  # a talent's row says which (test_talents)
			var label: String = NamesKo.recipe_label(r)
			check(not enchants.has(label), "the circle's row '%s' is one thing's alone (%s, %s)" % [label, r.id, enchants.get(label, &"")])
			check(label.replace(" ", "").begins_with(NamesKo.item(r.inputs[0].item).replace(" ", "")) and label.ends_with(NamesKo.ELEMENTS[Element.of(r.output)]), "it says what goes in and what goes on: '%s'" % label)
			enchants[label] = r.id
	for id: String in Config.CLASS_WEAPONS:
		check(NamesKo.CLASSES.has(id), "the class %s has a name" % id)
		# Playtest 12-11: what it does, two lines beside its figure in the 300 px new-character panel (its left column: 208 px).
		for line: String in NamesKo.class_info(id):
			_korean(line, "what the class %s does" % id)
			check(UiText.width(line) <= CLASS_INFO_WIDTH, "%s: '%s' fits beside the figure (%d px)" % [id, line, UiText.width(line)])
	for kind: int in NamesKo.EFFECTS:
		_korean(NamesKo.effect(kind), "effect %d" % kind)
		_korean(NamesKo.effect_does(kind, 25), "what effect %d does" % kind)
	# One word per thing: the key settings say what the panel and the cards say, and a card's key is the one the action has now.
	var labels: Dictionary[StringName, String] = {}
	for row: Array in GameSettings.ACTIONS:
		labels[row[0]] = row[1]
	check_eq(labels[&"collection"], CollectionPanel.TITLE, "the collection's key")
	# playtest2 start-q3: the workbench's card names what its first Tab shows (the bag that just made one: stones, logs) and says the rest
	# come with their inputs (○ gameplay-design §3.5: a row shows once its inputs were seen).
	var first_bag: Inventory = Inventory.new()
	for id: StringName in [&"stone_a", &"log", Forest.AXE, Crafting.WORKBENCH]:
		first_bag.seen[id] = true
	var first_rows: Array[StringName] = []
	for r: Crafting.Recipe in Crafting.shown_recipes(Crafting.WORKBENCH, first_bag):
		first_rows.append(r.output)
	check(first_rows.has(&"planks") and first_rows.has(Building.STONE_WALL) and first_rows.has(Building.STONE_FLOOR)
		and not first_rows.has(Building.DOOR) and not first_rows.has(Crafting.ANVIL), "the first Tab: planks, walls, floors (%s)" % [first_rows])
	var bench_says: String = NamesKo.item_does(Crafting.WORKBENCH)
	check(bench_says.contains("널빤지, 벽, 바닥을 만듭니다") and bench_says.contains("재료를 얻으면 문, 모루"),
		"the workbench's card says so: %s" % bench_says)
	# playtest2 dungeon2-q4: the money (은화, dropped beside 은광석) says it is no material of the silver gear.
	check(NamesKo.item_note(ItemDB.MONEY).contains("은 장비 재료가 아닙니다"), "the money's card: no silver material (%s)" % NamesKo.item_note(ItemDB.MONEY))
	# playtest2 base-4: every build piece's card says what it costs outside the light (Building.cost_at takes it for each of them).
	for piece: StringName in Building.PIECES:
		var flat: bool = piece == Building.LANTERN and Config.LANTERN_COST_FLAT  # R82 (p2-base-q3): the lantern's is 1 everywhere
		var note: String = NamesKo.item_note(piece)
		check(note.contains("제단 빛 밖에서도 1개") if flat else note.contains("제단 빛 밖에 ") and note.contains(" %d개가 듭니다" % Config.BUILD_COST_OUTSIDE_LIGHT),  # of putting it up, not of making it
			"%s's card says the cost outside the light: %s" % [piece, NamesKo.item_note(piece)])
		for r: Crafting.Recipe in Crafting.recipes():
			if r.output == piece:
				check(not InfoCard.of_recipe(r, "paladin", Inventory.new(), null).says(note), "%s: not where it is made, beside what making it takes" % piece)
	check(NamesKo.item_note(&"stone_wall").ends_with("%s: %s" % [GameSettings.action_label(&"demolish"), labels[&"demolish"]])
		and NamesKo.refusal(Building.WHY_NOT_BUILT).begins_with(labels[&"demolish"]), "the key that takes a piece down")
	var wood: Crafting.Ingredient = Crafting.Ingredient.new(&"planks", 1)
	check_eq(NamesKo.ingredient(wood), NamesKo.item(&"planks"), "an ingredient")
	wood.others = [&"log", &"hide_worn", &"stone_a"]
	check_eq(NamesKo.ingredient(wood), "널빤지나 통나무나 낡은 가죽이나 돌", "every item that does")
	# playtest2 dungeon1-4, start-2: the plain stones, short, and the first goal's line says the same words.
	var stones: Crafting.Ingredient = Crafting.Ingredient.new(&"stone_a", 2)
	for id: StringName in Config.STONES.slice(1):
		stones.others.append(id)
	check_eq(NamesKo.ingredient(stones), "아무 돌", "every stone (R83)")
	check(NamesKo.NEXT_STONES.contains(NamesKo.ingredient(stones)), "the first goal names them alike")
	# Review: words that name a rule follow it (a rule changed without its words fails here): the axe's stones, the dead bag's half.
	var axe_stones: int = -1
	for row: Array in Config.BUILD_RECIPES:
		var inputs: Array = row[3]
		var first: Array = inputs[0]
		if row[0] == "hand" and row[1] == &"axe" and inputs.size() == 1 and first[0] == Config.STONES:
			axe_stones = first[1]
	for line: String in [NamesKo.HAND_EMPTY, NamesKo.HAND_EMPTY_OPEN]:
		check(line.contains("돌 %d개" % axe_stones), "'%s' says the hand axe's stones (%d)" % [line, axe_stones])
	check_eq(NamesKo.DEAD_BAG.contains("절반"), Config.DEATH_DROP_RULE == Config.DEATH_DROP_HALF, "the dead bag's words follow the drop rule")
	var spans: PackedStringArray = [NamesKo.span(600 * 60), NamesKo.span(20 * 60), NamesKo.span(90 * 60)]
	check_eq("/".join(spans), "10분/20초/1분 30초", "spans of time")


func _check_refusals() -> void:
	var walked: int = 0
	var skipped: int = 0
	for dir: String in DIRS:
		for path: String in _scripts(dir):
			var script: GDScript = load(path)
			var consts: Dictionary = script.get_script_constant_map()
			for key: String in consts:
				if not key.begins_with("WHY_") or typeof(consts[key]) != TYPE_STRING:
					continue
				walked += 1
				var silent: Array = NOT_A_KEY.get(path, [])
				if silent.has(key):
					skipped += 1
					continue
				var why: String = consts[key]
				# A skill key's own reasons are said over the skill row (Hud.skill_denied).
				if path == "res://combat/skills.gd" and (why == Skills.WHY_RESOURCE or NamesKo.SKILL_REFUSALS.has(why)):
					_korean(NamesKo.skill_refusal(why, "miner"), "%s %s" % [path, key])
					continue
				check(NamesKo.knows_refusal(why), "%s %s '%s' has a line in NamesKo.REFUSALS" % [path, key, why])
				_korean(NamesKo.refusal(why), "%s %s" % [path, key])
	note("refusals: %d WHY_* constants walked, %d answer no key" % [walked, skipped])
	check(walked >= 150, "the walk found the constants: %d" % walked)
	var silent_rows: int = 0
	for path: String in NOT_A_KEY:
		silent_rows += NOT_A_KEY[path].size()
	check_eq(skipped, silent_rows, "every constant listed as no key still exists")
	for r: Crafting.Recipe in Crafting.recipes():
		if not r.classes.is_empty():
			check(NamesKo.knows_refusal(r.class_refusal()), "'%s' names its class" % r.class_refusal())
	check_eq(NamesKo.refusal("paladin/cleric only"), "팔라딘 · 인도자만 할 수 있습니다", "two classes")
	check_eq(NamesKo.refusal("something new"), NamesKo.REFUSED_ANY, "an unknown reason still says something, never the log's words")
	check(not NamesKo.knows_refusal("nobody only"), "an unknown class is no class")
	check(not NamesKo.refusal(WorldItems.WHY_NOT_PORTAL, "travel").contains("혼자"), "2-4b: a session opens the second dungeon too: no way there is never 'solo only'")
	for what: String in NamesKo.REFUSALS_FOR:
		for why: String in NamesKo.REFUSALS_FOR[what]:
			_korean(NamesKo.refusal(why, what), "%s: %s" % [what, why])
			check(NamesKo.refusal(why, what) != NamesKo.refusal(why), "%s: %s says more than the plain line" % [what, why])
	for why: String in NamesKo.REFUSALS_GREEN:
		_korean(NamesKo.refusal(why, "", true), "green: %s" % why)
		check(NamesKo.REFUSALS.has(why) and NamesKo.refusal(why, "", true) != NamesKo.refusal(why), "green: %s is a plain line's reason, said with the greens named" % why)


func _scripts(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


# --- it fits -----------------------------------------------------------------------------------------------------------------

func _check_fits() -> void:
	var grid: int = Hud.slot_origin(0, Config.HOTBAR_SLOTS, VIEW).y - Hud.ROW_GAP
	var tallest: int = 0
	for id: StringName in ItemDB.ids():
		for g: int in ItemDB.Grade.size():
			if ItemDB.normalize_grade(id, g) != g:
				continue
			var stack: ItemStack = ItemStack.new(id, ItemDB.get_def(id).stack_max, g)
			var held: InfoCard.Content = InfoCard.of_stack(stack)
			held.line(NamesKo.hint("store"))
			tallest = maxi(tallest, maxi(_card_fits(held, "%s %d" % [id, g]), _card_fits(InfoCard.of_sale(stack), "%s %d sold" % [id, g])))
			for spent: int in [0, Config.SHOP_DAY_BUYS[0] - 1, Config.SHOP_DAY_BUYS[0]] as Array[int]:
				var day: WorldProgress = WorldProgress.new()
				day.bought[Shop.lane_of(id)] = spent
				tallest = maxi(tallest, _card_fits(InfoCard.of_sale(stack, null, null, day), "%s %d, %d spent today" % [id, g, spent]))
	var inv: Inventory = Inventory.new()
	var shop: Shop = Shop.new()
	for i: int in Shop.offers().size():
		tallest = maxi(tallest, _card_fits(InfoCard.of_offer(shop, inv, i, Config.SHOP_RESTOCK_TICKS), "offer %d" % i))
	# The effects' rows (the four the HUD can show at once; the signs fill them up and then stand elsewhere: Hud.sign_at) stay readable over a card at the left of the grid.
	var effects_end: int = Hud.effect_icon_at(Hud.SIGN_ROWS - 1).y + EffectMarks.FABLE_SIZE + 2  # the larger of the two sets
	check(grid - tallest - UiText.LINE >= effects_end, "the tallest card (%d px, and a refusal's line) starts under the effects: %d >= %d" % [
		tallest, grid - tallest - UiText.LINE, effects_end])
	check(InfoCard.MARGIN + InfoCard.WIDTH <= Hud.slot_origin(Config.HOTBAR_SLOTS, Config.HOTBAR_SLOTS, VIEW).x, "and ends left of the grid")
	# Beside a panel it ends over the player in the view's middle.
	var beside: int = 0
	var progress: WorldProgress = WorldProgress.new()
	for r: Crafting.Recipe in Crafting.recipes():
		for who: String in ["miner", "herbalist"]:
			var h: int = _card_fits(InfoCard.of_recipe(r, who, inv, progress), "recipe %s" % r.id)
			check(InfoCard.MARGIN + h <= HEAD_Y, "recipe %s for a %s: %d px, over the player's head" % [r.id, who, h])
			beside = maxi(beside, h)
	# Playtest 12-11 (craft-7): a recipe's card says what its item's card says when it is paid for: the chest's light rule, the poison's warning.
	var held: Inventory = Inventory.new()
	held.add(&"planks", 20)
	held.add(&"ingot_iron", 4)
	held.add(&"wild_poison", 2)
	var known: WorldProgress = WorldProgress.new()
	for pair: Array in [[&"storage_chest", false], [&"potion_poison", true]]:
		var out: StringName = pair[0]
		var warns: bool = pair[1]
		for r: Crafting.Recipe in Crafting.recipes():
			if r.output != out or r.is_repair():
				continue
			var rc: InfoCard.Content = InfoCard.of_recipe(r, "herbalist", held, known)
			check(rc.says(NamesKo.item_warns(out)) if warns else rc.says(NamesKo.item_note(out)), "the %s recipe's card says %s" % [r.id,
				"its warning" if warns else "where it goes"])
			check(not warns or not InfoCard.of_recipe(r, "paladin", held, known).says(NamesKo.item_warns(out)), "%s: not to who cannot make it" % r.id)
	# Playtest 12-11 (dungeon2-10): an upgrade made says so, nothing in rust; before, the saint's relic's says where the relic comes from.
	var raised: WorldProgress = WorldProgress.new()
	raised.raise_altar()
	raised.raise_altar()
	var no_relic: Inventory = Inventory.new()
	no_relic.seen[Config.BOSS_RELIC] = true  # known from before (a character's knowledge goes from world to world), not held
	no_relic.seen[Config.SAINT_RELIC] = true
	for r: Crafting.Recipe in Crafting.recipes():
		if not r.is_upgrade() or r.from_tier() >= Config.ENTRANCE3_TIER:  # (the third's: test_altar2.gd)
			continue
		var done: InfoCard.Content = InfoCard.of_recipe(r, "paladin", no_relic, raised)
		var rust: bool = done.blocks.any(func(b: Array) -> bool: return b.any(func(seg: Array) -> bool: return seg[1] == InfoCard.BAD))
		check(done.says(NamesKo.UPGRADE_DONE) and not rust, "%s made: done, nothing in rust" % r.id)
		check(not done.says(NamesKo.upgrade_next(Config.SAINT_RELIC)), "and at the top tier no next relic")
		if r.from_tier() == 0:
			var one: WorldProgress = WorldProgress.new()
			one.raise_altar()
			var first_done: InfoCard.Content = InfoCard.of_recipe(r, "paladin", Inventory.new(), one)
			check(first_done.says(NamesKo.upgrade_next(Config.SAINT_RELIC)), "tier 1 made: the next relic and where it comes from")
			var fh: int = _card_fits(first_done, "recipe %s made at tier 1" % r.id)
			check(InfoCard.MARGIN + fh <= HEAD_Y, "and it ends over the player's head: %d px" % fh)
		var before: WorldProgress = WorldProgress.new()
		for t: int in r.from_tier():
			before.raise_altar()
		var ahead: InfoCard.Content = InfoCard.of_recipe(r, "paladin", no_relic, before)
		check_eq(ahead.says(NamesKo.SAINT_RELIC_FROM), r.inputs.any(func(i: Crafting.Ingredient) -> bool: return i.item == Config.SAINT_RELIC),
			"%s before: where the saint's relic comes from" % r.id)
		check(UiText.wrap(NamesKo.SAINT_RELIC_FROM, InfoCard.row_width()).size() == 1, "on one card row")
		var ah: int = _card_fits(ahead, "recipe %s before" % r.id)
		check(InfoCard.MARGIN + ah <= HEAD_Y and not ahead.says(NamesKo.UPGRADE_DONE), "and it ends over the player's head: %d px" % ah)
	# R83 (craft-4): fine herbs do for the plain potion too, so its card counts them.
	var fine: Inventory = Inventory.new()
	fine.add(&"wild_healing", 13, ItemDB.Grade.FINE)
	for r: Crafting.Recipe in Crafting.recipes():
		if r.output != &"potion_healing":
			continue
		var pc: InfoCard.Content = InfoCard.of_recipe(r, "herbalist", fine, known)
		check_eq(Crafting.have_input(fine, r.inputs[0]), 13, "the %s card counts the fine herbs" % r.id)
		var ph: int = _card_fits(pc, "recipe %s with fine herbs" % r.id)
		check(InfoCard.MARGIN + ph <= HEAD_Y, "and it ends over the player's head: %d px" % ph)
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		beside = maxi(beside, _card_fits(InfoCard.of_entry(row, Collection.new()), "an entry"))
	# Playtest 12-11: every skill says what it does, and every slot's card fits.
	for id: StringName in Skills.ALL:
		_korean(NamesKo.skill_does(id), "what the skill %s does" % id)
	check(Config.PALADIN_CONVICTION_PER_HP == 1 and Config.CLERIC_FAITH_PER_HP == 1, "a HP fills 1 of conviction and of faith, as the R cards say")
	check(NamesKo.resource_how("cleric").contains(NamesKo.skill(Skills.HEAL) + " 스킬"), "faith comes of that skill's heal, not of the blessing whose card says so: %s" % NamesKo.resource_how("cleric"))
	for class_id: String in Config.CLASSES:
		_korean(NamesKo.resource_how(class_id), "how the %s's meter fills" % class_id)
		for slot: int in SkillState.SLOT_COUNT:
			var sc: InfoCard.Content = InfoCard.of_skill(class_id, slot)
			for block: Array in sc.blocks:
				_korean(str(block[0][0]), "%s's skill card %d" % [class_id, slot])
			_card_fits(sc, "%s's skill card %d" % [class_id, slot])
	for gone: StringName in [&"sword_t1", &"bow_t2", &"armor_t1", &"armor_t2", &"sword_t1_fire"]:
		var dead: InfoCard.Content = InfoCard.of_stack(ItemStack.new(gone, 1, 0, 0))
		check(dead.says(NamesKo.gear_broken(gone)) and not dead.says(NamesKo.item_does(gone, 0)) and InfoCard.of_stack(ItemStack.new(gone, 1, 0, 5)).says(NamesKo.item_does(gone, 0)),
			"a broken %s tells what it does now: %s" % [gone, NamesKo.gear_broken(gone)])
		_korean(NamesKo.gear_broken(gone), "a broken piece")
	# A weapon skill's number is the one of the weapon in hand (Skills.weapon_damage).
	for row: Array in [["sword", 20], ["sword_t1", 30], ["sword_t2", 40], ["bow_t2", 20]]:
		var said: String = InfoCard.of_skill("paladin", Skills.Slot.WEAPON, ItemStack.new(StringName(str(row[0])), 1, 0, 50)).blocks[0][0][0]
		check(said.contains("피해 %d," % row[1]), "the paladin's weapon skill with %s: %s" % [row[0], said])
	# A skill of keys 1 and R: with the class's best weapon in the bag, held or not (Skills.class_damage).
	var digger: Player = Player.new()
	digger.setup(WorldData.new(Vector2i(8, 8)), "miner", Vector2(64, 64))
	digger.gear_on = true
	digger.inventory.add(&"pickaxe_t2", 1)
	var rocks: String = InfoCard.of_skill("miner", Skills.Slot.SIGNATURE, null, digger).blocks[0][0][0]
	check(rocks.contains("피해 48,"), "the rockfall's card with silver in the bag: %s" % rocks)
	digger.free()
	_check_rain_card()
	_check_cards_tell()
	_check_empty_stations()
	check(InfoCard.MARGIN + beside <= HEAD_Y, "the tallest card beside a panel (%d px) ends over the player's head" % beside)
	note("cards: %d px at the grid, %d px beside a panel" % [tallest, beside])
	# The panels' own words.
	for kind: StringName in NamesKo.STATIONS:
		var rows: Array[Crafting.Recipe] = Crafting.recipes_for(kind)
		if rows.is_empty():
			continue
		var n: int = 1
		for r: Crafting.Recipe in rows:
			n = maxi(n, CraftingPanel.inputs_shown(r))
		var wide: int = CraftingPanel.width_for(n) + CraftingPanel.NAME_GAP + CraftingPanel.names_width(rows) + CraftingPanel.NAME_PAD_RIGHT
		var grid_end: int = VIEW.x - Hud.slot_origin(Config.HOTBAR_SLOTS, Config.HOTBAR_SLOTS, VIEW).x
		check(VIEW.x - CraftingPanel.MARGIN - wide >= grid_end, "%s's panel (%d px wide) is clear of the grid (it ends at %d)" % [kind, wide, grid_end])
		for id: String in NamesKo.CLASSES:  # and with whose a row is behind its name: clear of it still, or every row stands above it
			var his: Array[Crafting.Recipe] = rows.filter(func(r: Crafting.Recipe) -> bool: return not r.for_him() or r.allows(id))  # another's talents it never shows
			var more: int = wide + CraftingPanel.names_width(his, id) - CraftingPanel.names_width(rows)
			check(VIEW.x - CraftingPanel.MARGIN - more >= grid_end or CraftingPanel.rows_fit(VIEW, rows.size(), more) >= rows.size(),
				"%s's panel for %s (%d px wide, %d rows) is clear of the grid (it ends at %d)" % [kind, id, more, rows.size(), grid_end])
			check(VIEW.x - CraftingPanel.MARGIN - more >= InfoCard.WIDTH + 2 * InfoCard.MARGIN, "%s's panel for %s leaves room for its card" % [kind, id])
	var shop_inside: int = Config.HOTBAR_SLOTS * Hud.SLOT + (Config.HOTBAR_SLOTS - 1) * Hud.GAP - 2 * 3  # the shop panel's, 3 px in from its padding
	check(UiText.width(ShopPanel.BUYS_TOO) <= shop_inside, "the merchant's line that he buys fits his panel: %d px" % UiText.width(ShopPanel.BUYS_TOO))
	var dearest: int = Shop.offers().map(func(o: Shop.Offer) -> int: return str(o.price).length()).max()
	check(Hud.SLOT + 2 + ShopPanel.COIN_SIZE + 4 * dearest <= ShopPanel.ENTRY_W and ShopPanel.COIN.size() == ShopPanel.COIN_SIZE, "the dearest price beside its coin fits its entry")
	for which: StringName in Collection.benefits():
		for on: String in ["", String(which)]:
			var apart: int = CollectionPanel.benefit_rect(0, VIEW).size.x - CollectionPanel.BENEFIT_TEXT_X - CollectionPanel.BENEFIT_END \
				- UiText.width(NamesKo.benefit(which)) - UiText.width(CollectionPanel.waits_text(which, 0, on))
			check(apart >= CollectionPanel.BENEFIT_APART, "what the benefit %s gives and what it waits for stand apart on page '%s': %d px" % [which, on, apart])
	for who: StringName in BossSim.WHO:
		for exposed: bool in [false, true]:
			for warded: bool in [false, true]:
				var said: int = UiText.width(NamesKo.boss(who)) + Hud.BOSS_STATE_GAP + UiText.width(NamesKo.boss_state(who, exposed, warded))
				check(said <= BOSS_ROOM, "the boss's name and state fit the view's top middle: %d px" % said)
	check(Hud.BOSS_NAME_TOP + UiText.LINE <= Hud.boss_bar_at(VIEW).y, "the boss's name sits over its bar")
	var widest: String = NamesKo.HAND_EMPTY
	# playtest: interact: F's own words, the altar's note (a note's line at the top right, as wide as a refusal's at most).
	for said: String in [NamesKo.F_FACE_ENTRANCE, NamesKo.F_FACE_STAIRS, NamesKo.F_VILLAGE, NamesKo.F_ASH.format(NamesKo.facts()),
			NamesKo.F_CROP, NamesKo.ALTAR_LIFTED]:
		widest = _wider(widest, said)
	for words: String in [NamesKo.PROMPT_PILLAR, NamesKo.PROMPT_SHRINE, NamesKo.PROMPT_ASH_SHRINE, NamesKo.PROMPT_SHRINE_ARM,
			NamesKo.PROMPT_ASH_SHRINE_ARM, NamesKo.PROMPT_HARVEST, NamesKo.PROMPT_DRY, NamesKo.PROMPT_PURIFY,
			NamesKo.PROMPT_IN_RING[NamesKo.PROMPT_PURIFY], NamesKo.PROMPT_IN_RING[NamesKo.PROMPT_PURIFY_WIDE]]:
		var line: int = UiText.width(Hud.key_tag(GameSettings.action_label(&"use_item"))) + Config.PROMPT_KEY_GAP + UiText.width(words)
		check(line <= VIEW.x - 2 * InfoCard.MARGIN, "the prompt '%s' fits its line: %d px" % [words, line])
	for why: String in NamesKo.REFUSALS:
		widest = _wider(widest, NamesKo.refusal(why))
	for what: String in NamesKo.REFUSALS_FOR:
		for why: String in NamesKo.REFUSALS_FOR[what]:
			widest = _wider(widest, NamesKo.refusal(why, what))
	for why: String in NamesKo.REFUSALS_GREEN:
		widest = _wider(widest, NamesKo.refusal(why, "", true))
	check(UiText.width(widest) <= VIEW.x - 2 * InfoCard.MARGIN, "the widest refusal fits one line: '%s' %d px" % [widest, UiText.width(widest)])
	_check_milestone_fits()


## Playtest 12-11 (milestones): the new notes on their plates stay right of the effects' rows (their widest words); the prayer's own notes
## right of the HUD's lamps grid too, and its words under the prompt within the view.
func _check_milestone_fits() -> void:
	var effects_end: int = Hud.effect_icon_at(0).x + EffectMarks.FABLE_SIZE + Hud.EFFECT_ICON_GAP
	var words: int = 0
	for kind: int in NamesKo.EFFECTS:
		words = maxi(words, UiText.width(NamesKo.effect(kind) + " · " + NamesKo.effect_does(kind, 100)))
	effects_end += words
	var room: int = VIEW.x - 4 - 2 * Hud.NOTE_PAD - effects_end
	var r: Prayer.Result = Prayer.Result.new()
	r.lit = Config.PRAYER_TURNS
	r.zeal_pct = 100
	var prayer: PackedStringArray = [NamesKo.prayer_opens(false), NamesKo.prayer_opens(true), NamesKo.prayer_done(r, true),
		NamesKo.prayer_done(r, false), NamesKo.PRAYER_DONE_NO_FAITH.format({"lit": 9, "n": 9}), NamesKo.PRAYER_STOPPED, NamesKo.PRAYER_NOBODY,
		NamesKo.PRAYER_NOBODY_OTHERS, NamesKo.PRAYER_NOBODY_ENDED]
	var ids: Array[StringName] = []
	for id: StringName in ItemDB.ids():
		if Storage.STOWED.has(ItemDB.get_def(id).kind):
			ids.append(id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return UiText.width(NamesKo.item(a)) > UiText.width(NamesKo.item(b)))
	var stowed: Storage.Stowed = Storage.Stowed.new()
	stowed.full = true
	for i: int in 12:
		stowed.items[ids[i]] = 99
	var stowed_lines: PackedStringArray = [NamesKo.stowed(stowed)]
	stowed.beside = true
	stowed_lines.append(NamesKo.stowed(stowed))
	stowed.full = false
	stowed_lines.append(NamesKo.stowed(stowed))
	var lines: PackedStringArray = [NamesKo.entrance2_open(Vector2i(-9, 9)), NamesKo.entrance2_open(Vector2i(9, -9)), NamesKo.ENTRANCE2_HOLDS, NamesKo.ENTRANCE3_HOLDS, NamesKo.VILLAGE_UNDRAWN, NamesKo.BOSS_FELL,
		NamesKo.SAINT_FELL, NamesKo.DEMON_FELL, NamesKo.LAST_EVENING, NamesKo.POT_HANGS_BARE, NamesKo.RELIC_GOT[Config.DEMON_RELIC], NamesKo.boss_reset(BossSim.DEMON), NamesKo.boss_reset(BossSim.LEADER), NamesKo.boss_reset(BossSim.SAINT), NamesKo.PILLAR_DEBRIS, NamesKo.saint_warded_note(),
		NamesKo.SAINT_WARDED_HOW, NamesKo.RELIC_USE, NamesKo.AMBUSHED, NamesKo.AMBUSH_BEATEN, NamesKo.GROUND_BREATHES, NamesKo.LAVA_SPILLS,
		NamesKo.ROOT_GULPED, NamesKo.SPIT_BURST]
	lines.append_array(stowed_lines)
	lines.append_array(NamesKo.RELIC_GOT.values())
	for ring: int in NamesKo.AMBUSH_MORE:
		for called: int in 2:
			lines.append(NamesKo.told(NetProtocol.Note.AMBUSH_MORE, Ambush.told_of(ring, called), Config.MAP_DUNGEON2))
	for by: Array in NamesKo.AMBUSHED_BY.values():
		lines.append_array(PackedStringArray(by))
	for note: int in NetProtocol.Note.values():
		if note == NetProtocol.Note.AMBUSH_MORE:
			continue  # above: its end says nothing
		for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2] as Array[int]:
			for i: int in Config.CLASSES.size():
				lines.append(NamesKo.told(note, i, map))
			lines.append(NamesKo.told(note, 0, map, NamesKo.friend_name("가".repeat(40), "archer")))
	lines.append(NamesKo.SEAL_HERE)
	lines.append_array([NamesKo.ASH_LEFT.format({"n": 13}), NamesKo.RECLAIMED, NamesKo.RECLAIMED_EVERY])
	var nine: WorldProgress = WorldProgress.new()
	nine.people = Config.MAX_PLAYERS
	nine.tales[Belfry.KEY] = Belfry.STAGES * Belfry.SIXTEEN
	for id: StringName in VillagerTalk.IDS:
		var share: VillagerTalk.Request = Belfry.share(nine, id)
		for left: int in 4:
			lines.append_array([NamesKo.tower_gave(share, left), NamesKo.tower_by_other(id, left)])
		lines.append(NamesKo.tower_hint(id))
		for have: int in [share.count - 1, share.count] as Array[int]:
			lines.append(NamesKo.tower_count(VillagerTalk.Visit._errand_of(id, share, have)))
	for stage: int in range(1, Belfry.STAGES + 2):
		lines.append(NamesKo.tower_dawn(stage, Vector2(1, 1)))
	lines.append(NamesKo.TOWER_BELL)
	for turn: int in NamesKo.COMPASS.size():
		lines.append(NamesKo.RECLAIMED_GREW.format({"what": "약초와 버섯이", "way": NamesKo.COMPASS[turn]}))
		lines.append(NamesKo.RECLAIMED_GREW_ON.format({"n": 3, "what": "약초와 버섯이", "way": ", ".join([NamesKo.COMPASS[turn], NamesKo.COMPASS[turn - 1], NamesKo.COMPASS[turn - 2]])}))
		for ore: StringName in [&"ore_copper", &"ore_iron", &"ore_silver"] as Array[StringName]:
			lines.append_array([NamesKo.sensed(99, 98, ore, turn, 12), NamesKo.sensed(99, 99, ore, turn, 12)])
	lines.append(NamesKo.CALL_EACH)
	lines.append(NamesKo.CALL_EACH_HERE)
	lines.append(NamesKo.PACK_ROAMS)
	lines.append_array(PackedStringArray(NamesKo.MIXED.values()))
	lines.append_array(PackedStringArray(NamesKo.PAIRS.values()))
	for turn: int in NamesKo.COMPASS.size():
		lines.append(NamesKo.HAULER_FAR.format({"at": NamesKo.bag_where(turn, 99, Config.MAP_DUNGEON)}))
		lines.append(NamesKo.told(NetProtocol.Note.PACK_DEN, turn + 99 * NamesKo.COMPASS.size(), Config.MAP_DUNGEON2))
	for n: int in range(2, 10):
		lines.append(NamesKo.boss_grown(BossSim.LEADER, n, 1.0 + 0.8 * (n - 1)))
		lines.append(NamesKo.boss_grown(BossSim.SAINT, n, 1.0 + 0.8 * (n - 1)))
		lines.append(NamesKo.boss_grown(BossSim.DEMON, n, 1.0 + 0.8 * (n - 1)))
	for note: int in range(NetProtocol.Note.PROCESSION_COMES, NetProtocol.Note.PROCESSION_NONE + 1):
		for turn: int in NamesKo.COMPASS.size():
			lines.append(NamesKo.told(note, turn, Config.MAP_SURFACE))
	lines.append_array(NamesKo.RELIC_BENCH_HOW.values())  # playtest2 dungeon2-q6
	lines.append_array(NamesKo.PROMPT_NOTES.values())  # quality 12-11
	lines.append_array([NamesKo.PURIFY_IN_VAIN, NamesKo.field_done(true), NamesKo.field_done(false)])
	var wants: Dictionary[StringName, Array] = {}  # who may all ask for the same thing one day, and how much
	for who: StringName in Config.VILLAGER_REQUESTS:
		for row: Array in VillagerTalk.every_row(who):
			var what: StringName = row[0]
			var most: int = row[3]
			lines.append(NamesKo.errand([who] as Array[StringName], what, most, most))
			var asked: Array = wants.get_or_add(what, [])
			for before: Array in asked.duplicate():
				var them: Array = before[0]
				var all: Array[StringName] = []
				all.assign(them)
				if not all.has(who):
					all.append(who)
					var n: int = before[1]
					lines.append(NamesKo.errand(all, what, n + most, n + most))
					asked.append([all, n + most])
			asked.append([[who], most])
	check_eq([Vector2i(6, 7), Vector2i(7, 7), Vector2i(9, 7)].map(func(n: Vector2i) -> String: return NamesKo.errand([&"farmer"] as Array[StringName], &"log", n.x, n.y)),
		["농부의 부탁 · 통나무 6/7", "농부의 부탁 · 통나무 7/7 · 다 모았습니다", "농부의 부탁 · 통나무 7/7 · 다 모았습니다"], "an errand's count: up to what is wanted, and only then all of it")
	check_eq([1, 2, 3, 4].map(func(n: int) -> String: return NamesKo.errand_of(VillagerTalk.IDS.slice(0, n))), ["농부의 부탁 · ", "농부와 여관 주인의 부탁 · ",
		"농부 외 둘의 부탁 · ", "농부 외 셋의 부탁 · "], "whose errand it is")
	lines.append_array(prayer)
	var longest: String = "가".repeat(Config.SAVE_NAME_MAX)  # playtest together-7: the widest name a room note can carry
	lines.append_array([NamesKo.room_joined(longest, "paladin"), NamesKo.room_left(longest, "paladin"), NamesKo.room_joined("", "herbalist"),
		NamesKo.room_left("", "herbalist")])
	for text: String in lines:
		_korean(text, "a milestone note")
		check(UiText.width(text) <= room, "'%s' (%d px) stays right of the effects' words (%d px of room)" % [text, UiText.width(text), room])
	var grid_end: int = Hud.lamps_rect(VIEW).end.x
	for text: String in prayer:
		check(Hud.note_plate(Vector2i(VIEW.x - 4, 4), text, false).position.x > grid_end, "'%s' stays right of the lamps grid" % text)
	for text: String in [NamesKo.prayer_answer(), NamesKo.prayer_turn_of("herbalist")]:
		_korean(text, "the prompt's words")
		check(UiText.width(text) <= VIEW.x / 2, "'%s' fits under the prompt" % text)


## Quality 12-11 (code 1): the prompt over the hotbar and the skill row's line stand on nearly the same rows, so the prompt ends before the
## skill row (every fixed one, and picking up the longest item name) and the skill line never starts left of it (and stays in the view).
func _check_prompt_row() -> void:
	var row_x: int = Hud.skill_slot_origin(0, Config.HOTBAR_SLOTS, VIEW).x
	var f: String = GameSettings.action_label(&"interact")
	var click: String = GameSettings.action_label(&"use_item")
	var rows: Array[PackedStringArray] = [[f + " 길게", NamesKo.DOWN_WAKE], [f + " 길게", NamesKo.DOWN_GIVE_UP],
		[f, "봉인됨 — 제단 %d단계" % Config.ENTRANCE2_TIER], [f, NamesKo.way_prompt(Config.MAP_DUNGEON2, Config.INVENTORY_SLOTS + 1)],
		[f, NamesKo.way_prompt(Config.MAP_DUNGEON, 1, &"potion_healing")], [f, NamesKo.way_prompt(Config.MAP_DUNGEON2, 1, &"potion_healing")]]
	for words: String in [NamesKo.PROMPT_PILLAR, NamesKo.PROMPT_SHRINE, NamesKo.PROMPT_ASH_SHRINE, NamesKo.PROMPT_SHRINE_ARM,
			NamesKo.PROMPT_ASH_SHRINE_ARM, NamesKo.PROMPT_HARVEST, NamesKo.PROMPT_DRY, NamesKo.PROMPT_PURIFY,
			NamesKo.PROMPT_IN_RING[NamesKo.PROMPT_PURIFY], NamesKo.PROMPT_IN_RING[NamesKo.PROMPT_PURIFY_WIDE]]:
		rows.append(PackedStringArray([click, words]))
	rows.append(PackedStringArray(["", NamesKo.crop_grows(110 * 60, 50 * 60)]))
	for kind: StringName in Crafting.STATION_OF.values():  # playtest2 base-6: the station Tab opens, named
		rows.append(PackedStringArray([GameSettings.action_label(&"toggle_inventory"), NamesKo.station_prompt(kind, Config.INVENTORY_SLOTS + 1)]))  # every slot and the armour worn down
		rows.append(PackedStringArray([GameSettings.action_label(&"toggle_inventory"), NamesKo.station_prompt(kind, 0, 99)]))
	rows.append(PackedStringArray([GameSettings.action_label(&"toggle_inventory"), NamesKo.station_prompt(Crafting.RELIC, 0, 0, true)]))
	var longest: String = ""
	for id: StringName in ItemDB.ids():
		for g: int in ItemDB.Grade.size():
			if ItemDB.normalize_grade(id, g) == g:
				longest = _wider(longest, "줍기 · " + NamesKo.item(id, g))
	rows.append(PackedStringArray([f, longest]))
	for row: PackedStringArray in rows:
		var r: Rect2i = Hud.prompt_rect(row[0], row[1], Config.HOTBAR_SLOTS, VIEW)
		check(r.end.x + 2 <= row_x, "the prompt '[%s] %s' ends before the skill row: %d < %d" % [row[0], row[1], r.end.x + 2, row_x])
		var plate: Rect2i = Hud.prompt_plate(row[0], row[1], Config.HOTBAR_SLOTS, VIEW)
		check(plate.position.x < r.position.x and plate.end.x > r.end.x and plate.end.x <= row_x and plate.end.y < Hud.slot_origin(0, Config.HOTBAR_SLOTS, VIEW).y
			and not plate.intersects(Hud.refused_plate(row[1], Config.HOTBAR_SLOTS, VIEW)), "its plate: clear of the skill row, the hotbar and a refusal: %s" % plate)
	var lines: PackedStringArray = []
	for id: StringName in Skills.ALL:
		lines.append(NamesKo.skill(id))
	for why: String in NamesKo.SKILL_REFUSALS:
		lines.append(NamesKo.skill_refusal(why, ""))
	for class_id: String in Config.CLASSES:
		lines.append(NamesKo.skill_refusal(Skills.WHY_RESOURCE, class_id))
	lines.append(NamesKo.SKILL_NO_POTION)
	for line: String in lines:
		var at: Vector2i = Hud.skill_text_left(line, Config.HOTBAR_SLOTS, VIEW)
		var plate: Rect2i = Hud.note_plate(at, line, true)
		check(plate.position.x >= row_x and plate.end.x <= VIEW.x, "the skill line '%s' on its plate starts over the row and ends in the view: %s" % [line, plate])


static func _wider(a: String, b: String) -> String:
	return b if UiText.width(b) > UiText.width(a) else a


## The line that says what a press does is ivory while it would, dim while it would do nothing (InfoCard.keys).
func _check_keys(hud: Hud, bag: Inventory) -> void:
	var view: Vector2i = hud.view_size()
	var wear: String = NamesKo.WEAR_FROM_BAG + " " + NamesKo.hint("wear")
	check_eq(_ink(hud.card_now(), wear), UiText.DIM, "nothing in the bag to wear: dim")
	var kept: Array[ItemStack] = bag.slots.duplicate()
	bag.slots[bag.slots.size() - 1] = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE)
	check_eq(_ink(hud.card_now(), wear), UiText.INK, "an armour in it: ivory")
	var chest: WorldData.Chest = WorldData.Chest.new()
	hud.chest.open_for(chest, Rect2i(0, 0, 2, 1), 0, bag)
	hud.hover_at(Vector2(Hud.slot_origin(1, bag.hotbar_size, view)) + Vector2(5, 5))
	check_eq(_ink(hud.card_now(), NamesKo.hint("store")), UiText.INK, "room in the chest")
	for i: int in chest.slots.size():
		chest.slots[i] = ItemStack.new(&"sword", 1, ItemDB.Grade.NONE)
	check_eq(_ink(hud.card_now(), NamesKo.hint("store")), UiText.DIM, "none left in it")
	var at: Vector2 = Vector2.ZERO
	while hud.chest.chest_slot_at(at) < 0 and at.y < view.y:
		at = at + Vector2(8, 0) if at.x < view.x else Vector2(0, at.y + 8)
	hud.hover_at(at)
	check_eq(_ink(hud.card_now(), NamesKo.hint("take")), UiText.INK, "room in the bag")
	for i: int in bag.slots.size():
		bag.slots[i] = ItemStack.new(&"stone_a", ItemStack.new(&"stone_a", 1, ItemDB.Grade.NONE).max_count(), ItemDB.Grade.NONE)
	check_eq(_ink(hud.card_now(), NamesKo.hint("take")), UiText.DIM, "none left in it")
	hud.chest.close()
	check_eq(_ink(InfoCard.of_sale(bag.slots[0], bag), NamesKo.hint("sell")), UiText.DIM, "no cell free for his silver: one stone is not sold")
	bag.slots[1] = null
	check_eq(_ink(InfoCard.of_sale(bag.slots[0], bag), NamesKo.hint("sell")), UiText.INK, "a free cell: sold")
	for i: int in bag.slots.size():
		bag.slots[i] = kept[i]


## The colour card `c` says `text` in (clear: it does not say it).
static func _ink(c: InfoCard.Content, text: String) -> Color:
	for block: Array in c.blocks:
		for seg: Array in block:
			if seg[0] == text:
				return seg[1]
	return Color.TRANSPARENT


## Review (12-12), playtest2 dungeon1-4: a segment of a flowed row wider than a whole row on its own (a long ingredient) folds onto rows of its
## own, its last piece flowing on with the next segment; every row fits with its rim.
func _check_card_fold() -> void:
	var long: String = "아주 길고 긴 재료 이름이 붙은 시험용 광석과 나무와 돌의 묶음 ×12"
	check(UiText.width(long) > InfoCard.row_width(), "setup: '%s' (%d px) is wider than a row (%d px)" % [long, UiText.width(long),
		InfoCard.row_width()])
	var c: InfoCard.Content = InfoCard.Content.new("시험")
	c.blocks.append([["재료", UiText.DIM], [long, UiText.INK], ["돌 1", UiText.INK]])
	var rows: Array[Array] = InfoCard.rows_of(c)
	var said: PackedStringArray = []
	for row: Array in rows:
		for seg: Array in row:
			said.append(str(seg[1]))
	check(rows.size() >= 3 and "".join(said).replace(" ", "") == ("재료" + long + "돌 1").replace(" ", ""),
		"the long segment folded onto rows of its own, nothing lost: %s" % [said])
	_card_fits(c, "a card with a segment wider than a row")


## Every row of card `c` inside its frame; returns its height.
## The arrow rain's two numbers, with the least and all of the focus: they go with the best bow in the bag, and are what it does.
func _check_rain_card() -> void:
	var p: Player = Player.new()
	p.setup(WorldData.new(Vector2i(8, 8)), "archer", Vector2(64, 64))
	p.gear_on = true
	for row: Array in [[&"", 10, 22], [&"bow_t1", 15, 33], [&"bow_t2", 20, 44]]:
		var bow: StringName = row[0]
		if not bow.is_empty():
			p.inventory.add(bow, 1)
		var told: String = InfoCard.of_skill("archer", Skills.Slot.SIGNATURE, null, p).blocks[0][0][0]
		check(told.contains("피해 %d~%d." % [row[1], row[2]]), "the arrow rain's card with %s: %s" % [bow, told])
		check_eq([Skills.class_damage(p, Skills.focus_damage(30)), Skills.class_damage(p, Skills.focus_damage(100))], [row[1], row[2]], "and that is what it does")
	p.free()


## What a skill's card has to tell, by its row's numbers (the cards looked over, 12-29): a number left out of the words fails here.
const CARD_TELLS: Dictionary[StringName, Array] = {
	&"taunt": ["pull_radius_px", "taunt_ticks"], &"piercing_arrow": ["damage"], &"heal": ["heal_hp"], &"ground_slam": ["damage"], &"potion_throw": [],
	&"crushing_blow": ["damage", "stun_ticks"], &"fan_shot": ["damage", "arrows"], &"holy_burst": ["damage"], &"heavy_strike": ["damage"],
	&"sweep": ["damage", "slow_ticks", "slow_pct"], &"guardian_oath": ["radius_px", "ward_ticks", "ward_pct"], &"arrow_rain": ["damage", "damage_most"],
	&"blessing": ["radius_px", "duration_ticks", "interval_beat", "heal_hp"], &"rockfall": ["damage", "stun_ticks"],
	&"healing_mist": ["duration_ticks", "interval_beat", "heal_hp"],
	&"judgement": ["damage", "taunt_ticks"], &"upheaval": ["reach_px", "damage", "cover_ticks"], &"spirit_herd": ["reach_px", "damage"],
	&"night_forest": ["damage", "slow_ticks", "slow_pct"], &"bulwark": ["radius_px", "delay_ticks", "damage"],
	&"star_rain": ["marks_ticks", "most", "range_px", "damage"], &"evening_bell": ["radius_px", "tolls", "damage"],
	&"rose_window": ["delay_ticks", "heal_every", "heal_hp", "damage"], &"bright_vein": ["radius_px", "damage", "endurance", "endurance_max"],
	&"moon_caps": ["radius_px", "poison_ticks", "poison_boss_ticks", "poison_every", "damage"],
}


func _check_cards_tell() -> void:
	check_eq([NamesKo.skill_on_boss(&"rockfall"), NamesKo.skill_on_boss(&"sweep"), NamesKo.skill_on_boss(&"ground_slam")],
		["우두머리는 0.4초만 기절하고, 깬 뒤 4초 동안 다시 기절하지 않습니다.", "우두머리는 밀리지 않고 1.5초 동안 20%만 느려집니다.", "우두머리는 밀리지 않습니다."], "the leaders' line")
	# Each class's answer to one kind of heretic (gameplay-design §8) is on one of its cards.
	for row: Array in [["paladin", "쏘거나 던지는"], ["archer", "보호막은 한 번에"], ["cleric", "불과 오염 웅덩이"], ["miner", "돌진할 때 맞으면 1.7초 기절"], ["herbalist", "사제의 치유와 보호막"]]:
		var cards: String = ""
		for slot: int in [Skills.Slot.IDENTITY, Skills.Slot.WEAPON, Skills.Slot.SIGNATURE]:
			cards += str(InfoCard.of_skill(str(row[0]), slot).blocks)
		check(cards.contains(str(row[1])), "the %s's cards say whom they answer: %s" % row)
	for key: String in ["stun_pct", "stun_immune_ticks", "slow_pct"]:
		check_eq(Config.BOSS[key], Config.BOSS2[key], "the same of either leader (%s): one line does for both" % key)
	var infos: Dictionary[StringName, String] = NamesKo.SKILL_INFO.duplicate()
	infos.merge(NamesKo.CHOICE_INFO)
	check_eq(infos.size(), CARD_TELLS.size(), "every skill's card is looked over")
	# A flask comes down inside the wall of light, and a swing knocks away no spit and no bolt of a leader's: the cards name what is meant as the down screen does.
	check(infos[&"bulwark"].contains(NamesKo.FELLED_BY[&"bolt"].trim_suffix("에")), "the wall of light stops the leader's bolts, by their name: %s" % infos[&"bulwark"])
	check(NamesKo.SWAT.contains(NamesKo.FELLED_BY[&"crossbow"].trim_suffix("에") + "의 화살"), "a swing knocks away a crossbow's: %s" % NamesKo.SWAT)
	for id: StringName in infos:
		for key: String in CARD_TELLS.get(id, ["?"]):
			check(infos[id].contains("{%s}" % key), "%s's card tells its %s: %s" % [id, key, infos[id]])
		check(not NamesKo.skill_does(id).contains("{"), "%s's card has every number: %s" % [id, NamesKo.skill_does(id)])
		var told: bool = id == &"taunt" or NamesKo.SKILL_INFO.has(id) and (infos[id].contains("{stun_ticks}") or infos[id].contains("{slow_ticks}") or Skills.num_f(id, "push_px") > 0.0)
		check_eq(not NamesKo.skill_on_boss(id).is_empty(), told, "%s's card says what a leader has of its stun, slow or push: '%s'" % [id, NamesKo.skill_on_boss(id)])
		var rests: String = NamesKo.skill_rests(id)
		check(rests.is_empty() == (Skills.cooldown_ticks(id) <= 0), "%s tells how long it rests" % id)
		var far: float = Skills.num_f(id, "range_px")
		if far > 0.0:
			check((rests + NamesKo.skill_does(id)).contains("%d칸" % roundi(far / Config.TILE)), "%s tells how far off it may be put: %s" % [id, rests])
		for row: String in UiText.wrap(NamesKo.skill_does(id), InfoCard.row_width()):
			check(not row.ends_with(UiText.WITH_NUMBER), "%s's card keeps the number by its word: %s" % [id, row])


## A station with no row yet (an alchemy table before the first herb, a friend's anvil): its card says what is made there, in the words of the thing's own.
func _check_empty_stations() -> void:
	for kind: StringName in [Crafting.ALCHEMY, Crafting.WORKBENCH, Crafting.ANVIL, Crafting.RELIC, Crafting.CIRCLE]:
		var does: String = NamesKo.station_does(kind)
		_korean(does, "what the %s is for" % kind)
		check(NamesKo.item_does(Crafting.station_icon(kind)).contains(does), "the %s says it as its thing's card does: '%s'" % [kind, does])
		check(not does.contains("곁에서") and not does.contains(GameSettings.action_label(&"toggle_inventory")) and not does.contains(". "),
			"one sentence, without the key he has just pressed: '%s'" % does)
		var c: InfoCard.Content = InfoCard.of_empty_station(kind)
		check(str(c.blocks[0]).contains(does), "the card of the empty %s begins with it: %s" % [kind, c.blocks])
		check_eq(c.blocks.size(), 2, "and how its rows come is under it")
		check(str(c.blocks[1]).contains("제작법이 나타납니다."), "which says what comes: %s" % [c.blocks])
		check(_card_fits(c, "the empty %s" % kind) <= InfoCard.BESIDE_MAX_H, "the card of the empty %s is no taller than a card" % kind)
	check_eq(NamesKo.station_does(Crafting.ALCHEMY), "약초로 물약을 만듭니다.", "the alchemy table's")
	check_eq(NamesKo.station_does(Crafting.HAND), "", "the hand is no thing that stands")
	check(str(InfoCard.of_empty_station(Crafting.HAND).blocks[0]).contains("아직 아는 제작법이 없습니다."), "where no card says it the old line stays")


func _card_fits(c: InfoCard.Content, what: String) -> int:
	var inside: int = InfoCard.WIDTH - 2 * InfoCard.PAD
	check(18 + UiText.width(c.title) <= inside, "%s: the title '%s' fits" % [what, c.title])
	var rows: Array[Array] = InfoCard.rows_of(c)
	for row: Array in rows:
		for seg: Array in row:
			var x: int = seg[0]
			var text: String = seg[1]
			# playtest2 dungeon1-4: UiText.draw's rim reaches 1 px past width(): it stays inside too (the frame's padding on the right).
			check(x + UiText.width(text) + InfoCard.RIM <= inside, "%s: '%s' fits with its rim" % [what, text])
	return InfoCard.height_of(c, rows.size())


# --- the HUD -----------------------------------------------------------------------------------------------------------------

func _check_hud() -> void:
	var p: Player = Player.new()
	p.setup(C.open_world(), "cleric", Arena.spawn_feet(Vector2i(10, 10)))
	add_node(p)
	var hud: Hud = Hud.new()
	add_node(hud)
	hud.bind(p.inventory)
	hud.bind_player(p)
	var view: Vector2i = hud.view_size()
	p.inventory.clear()
	p.inventory.add(&"potion_healing", 2, ItemDB.Grade.FINE)
	p.inventory.add(&"log", 5)
	p.inventory.select(0)
	check(hud.card_now() == null, "no card while nothing is open")
	# playtest2 dungeon2-q6: the leader's relic says where its bench is made (the anvil), under the goal (the goal the newest line).
	hud._note_texts.clear()
	hud._note_until.clear()
	hud._watch_relics({}, {Config.BOSS_RELIC: 1})
	check(hud._note_texts.size() == 2 and hud._note_texts[0] == NamesKo.RELIC_GOT[Config.BOSS_RELIC]
		and hud._note_texts[1].contains(NamesKo.item(Crafting.ANVIL)), "the leader's relic: the goal, then where its bench is made (%s)" % [
		hud._note_texts])
	hud._note_texts.clear()
	hud._note_until.clear()
	var stood: bool = hud.relic_bench
	hud.relic_bench = true
	hud._watch_relics({}, {Config.SAINT_RELIC: 1})
	check_eq(hud._note_texts, PackedStringArray([NamesKo.RELIC_GOT[Config.SAINT_RELIC]]), "the saint's: the goal alone where the bench stands")
	hud.relic_bench = stood
	# A world whose altar never gets so far: one brought from another world asks for nothing.
	hud._note_texts.clear()
	hud._note_until.clear()
	hud._relic_told.clear()
	hud.altar_tier = 2
	for top: int in [2, 3] as Array[int]:
		hud.altar_top = top
		hud._watch_relics({}, {Config.DEMON_RELIC: 1})
		check_eq(hud._note_texts.has(NamesKo.RELIC_GOT[Config.DEMON_RELIC]), top == 3, "the third relic, in a world whose last tier is %d" % top)
	# An altar past that tier already: a spare relic asks for nothing.
	hud._note_texts.clear()
	hud._note_until.clear()
	hud._relic_told.clear()
	hud.altar_tier = 1
	hud._watch_relics({}, {Config.BOSS_RELIC: 1})
	check(hud._note_texts.is_empty(), "the altar is at tier 1: the leader's relic is not told to raise it (%s)" % [hud._note_texts])
	hud._watch_relics({}, {Config.SAINT_RELIC: 1})
	check(hud._note_texts.has(NamesKo.RELIC_GOT[Config.SAINT_RELIC]), "the saint's is")
	hud.altar_tier = 0
	hud._note_texts.clear()
	hud._note_until.clear()
	hud.set_open(true)
	hud.hover_at(Vector2(-99, -99))
	check_eq(hud.card_now().title, NamesKo.item(&"potion_healing", ItemDB.Grade.FINE), "the card tells of the stack in hand")
	hud.hover_at(Vector2(Hud.slot_origin(1, p.inventory.hotbar_size, view)) + Vector2(5, 5))
	check_eq(hud.card_now().title, NamesKo.item(&"log"), "and of the slot under the mouse")
	hud.hover_at(Vector2(Hud.slot_origin(0, p.inventory.hotbar_size, view)) + Vector2(5, 5))
	check(hud.card_now().says(NamesKo.hint("drop")), "the held stack's card says how it goes down")
	var potions: ItemStack = p.inventory.slots[0]
	p.inventory.slots[0] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE)
	check(hud.card_now().says(NamesKo.hint("drop")), "a whole sword's too")
	p.inventory.slots[0].durability = 3
	check(not hud.card_now().says(NamesKo.hint("drop")), "a worn one never goes down, so its card does not say so")
	p.inventory.slots[0] = potions
	hud.hover_at(Vector2(Hud.armor_slot_origin(p.inventory.hotbar_size, view)) + Vector2(5, 5))
	check_eq(hud.card_now().title, InfoCard.of_armor(null).title, "and of the empty armour slot")
	_check_keys(hud, p.inventory)
	# A refusal: one line, the card's last while a panel is open.
	var full: String = NamesKo.refusal(WorldItems.WHY_FULL)
	hud.refuse(full)
	check_eq(hud.refused_now(), full, "a refusal shows")
	hud._refresh_card()
	var blocks: int = hud.card.content.blocks.size()
	check(hud.card.visible and hud.card.content.says(full), "in the card while the grid is open")
	hud.refuse(full)
	hud._refresh_card()
	check_eq(hud.card.content.blocks.size(), blocks, "the same one again does not stack")
	hud.hover_at(Vector2(Hud.slot_origin(1, p.inventory.hotbar_size, view)) + Vector2(5, 5))
	hud._refresh_card()
	check_eq(hud.refused_now(), "", "over another thing it goes")
	hud.refuse(full)
	hud._refused_until = 0
	check_eq(hud.refused_now(), "", "and it shows for a moment only")
	# The effects: poison, the ward and the zeal each with a name, and what they do while they are new.
	p.vitals.poison_ticks = 60
	p.skills.ward_ticks = 60
	p.skills.ward_pct = 50
	p.skills.zeal_ticks = 60
	p.skills.zeal_pct = 20
	check_eq(Hud.effect_kinds(p), [EffectMarks.Kind.POISON, EffectMarks.Kind.WARD, EffectMarks.Kind.ZEAL] as Array[int], "poison, ward, zeal")
	hud.set_open(false)
	hud.effects_key()
	check(hud.effect_words(p, EffectMarks.Kind.WARD).contains("50%"), "a new effect says its number: %s" % hud.effect_words(p, EffectMarks.Kind.WARD))
	hud._effect_since[EffectMarks.Kind.WARD] = -Hud.EFFECT_WORDS_MS - 1
	check_eq(hud.effect_words(p, EffectMarks.Kind.WARD), NamesKo.effect(EffectMarks.Kind.WARD), "later only its name")
	# Playtest 12-11 (start-9): a skill slot has a card of its own, with the bag closed or open: the R slot's names what it spends and how
	# the meter fills; the locked slot 3 says what it is.
	p.skills_on = true
	hud.hover_at(Vector2(Hud.skill_slot_origin(Skills.Slot.SIGNATURE, p.inventory.hotbar_size, view)) + Vector2(5, 5))
	var sig: InfoCard.Content = hud.card_now()
	check(sig != null and sig.title == NamesKo.skill(&"blessing") and sig.says(NamesKo.resource_how("cleric")),
		"the R slot's card, bag closed: the blessing and how faith fills (%s)" % (sig.title if sig != null else "no card"))
	hud._refresh_card()
	check(hud.card.visible and hud.card.rect.end.y <= Hud.skill_text_at(p.inventory.hotbar_size, view).y and hud.card.rect.end.x <= view.x,
		"over the skill row, on the screen: %s" % hud.card.rect)
	# Playtest 12-11 integration: a refusal then (F's long words) is the card's last line, as beside a panel: the card would cover its line.
	hud.refuse(full)
	hud._refresh_card()
	check(hud.card.content.says(full), "a refusal under a skill's card: its last line")
	hud._refused_until = 0
	hud.set_open(true)
	hud.hover_at(Vector2(Hud.skill_slot_origin(Skills.Slot.CHOICE, p.inventory.hotbar_size, view)) + Vector2(5, 5))
	var choice: InfoCard.Content = hud.card_now()
	check(choice != null and choice.title == NamesKo.SKILL_CHOICE, "bag open: the locked slot 3's card")
	hud.hover_at(Vector2(Hud.skill_slot_origin(Skills.Slot.WEAPON, p.inventory.hotbar_size, view)) + Vector2(5, 5))
	var weapon: InfoCard.Content = hud.card_now()
	check(weapon != null and weapon.title == NamesKo.skill(&"holy_burst"), "the weapon slot's card is its class weapon's skill")
	hud.set_open(false)
	p.skills_on = false
	hud.hover_at(Vector2(Hud.skill_slot_origin(Skills.Slot.SIGNATURE, p.inventory.hotbar_size, view)) + Vector2(5, 5))
	check(hud.card_now() == null, "no skill row, no skill card")
	# Playtest 12-11 (dungeon2-8): the anvil's whole list ends over the skill row's bar and counts the rows past its ends.
	var anvil: Crafting.StationAt = Crafting.StationAt.new()
	anvil.kind = Crafting.ANVIL
	anvil.rect = Rect2i(10, 10, 2, 1)
	var cp: CraftingPanel = hud.crafting
	var anvil_rows: Array[Crafting.Recipe] = []
	for r: Crafting.Recipe in Crafting.recipes_for(Crafting.ANVIL):
		if not r.is_repair() and (not r.for_him() or r.allows("miner")):  # another's talents it never shows
			anvil_rows.append(r)
	var bar_frame: int = Hud.skill_bar_rect(Config.HOTBAR_SLOTS, VIEW).position.y - 1
	var tall: Rect2i = CraftingPanel.panel_rect_for(VIEW, anvil_rows.size(), 3)
	check(tall.end.y <= bar_frame, "the anvil's %d rows end over the skill row's bar: %d <= %d" % [anvil_rows.size(), tall.end.y, bar_frame])
	check(CraftingPanel.rows_fit(VIEW, anvil_rows.size()) < anvil_rows.size(), "not all of them fit at 480x270")
	# The station's name and the word at the header's right end stay apart ("작업대G:" read as one), in every window, by the keyboard and by a controller.
	var tightest: int = 1000
	for kind: StringName in NamesKo.STATIONS:
		var here: Crafting.StationAt = Crafting.StationAt.new()
		here.kind = kind
		here.rect = anvil.rect
		cp.open_for(here, p.inventory, "miner")
		var wide: PackedInt32Array = []
		for pad: bool in [false, true]:
			Pad.on = pad
			wide.append(cp.panel_rect().size.x)
			for what: String in ["pad_pin", "pad_unpin"] if pad else ["pin", "unpin"]:
				var room: int = cp.head_room(NamesKo.hint(what))
				tightest = mini(tightest, room)
				check(room >= 8, "'%s' and '%s' stand %d px apart" % [NamesKo.station(kind), NamesKo.hint(what), room])
			check(cp.panel_rect().position.x >= InfoCard.WIDTH + 2 * InfoCard.MARGIN, "%s's window leaves room for its card" % kind)
		Pad.on = false
		check(absi(wide[1] - wide[0]) <= 4, "%s's window is as wide with a controller: %s" % [kind, wide])
	note("a window's name and its key's word: %d px apart at the least" % tightest)
	cp.open_for(anvil, p.inventory, "miner")
	cp.recipes.clear()
	while cp.recipes.size() <= CraftingPanel.rows_fit(view):  # this test's view may be taller: the list made longer than it
		cp.recipes.append_array(anvil_rows)
	cp.move_selection(0)
	var shown: int = cp.fit()
	check(cp.panel_rect().end.y <= Hud.skill_bar_rect(p.inventory.hotbar_size, view).position.y - 1, "here too")
	check_eq(cp.rows_past(), Vector2i(0, cp.recipes.size() - shown), "on the first row the rows below are counted")
	cp.move_selection(-1)
	check(cp.in_view(cp.recipes.size() - 1) and cp.rows_past() == Vector2i(cp.recipes.size() - shown, 0), "on the last, the rows above")
	check(cp.row_rect(cp.recipes.size() - 1).end.y + 1 + UiText.LINE <= cp.panel_rect().end.y, "the count's line is under the last row")
	# The wheel goes through the list under the mouse; what a key framed is not what a click elsewhere makes.
	var made: Array[int] = []
	var note_made: Callable = func(i: int) -> void: made.append(i)
	cp.craft_requested.connect(note_made)
	var third: Vector2 = Rect2(cp.row_rect(cp.first + 2)).get_center()
	cp.wheel(-1, third)
	check(cp.first == cp.recipes.size() - shown - 1 and cp.selected == cp.first + 2, "a notch up: the list goes on, the frame stays under the mouse")
	check(cp.click_at(third) == cp.selected and made == ([cp.selected] as Array[int]), "a click makes the framed one")
	made.clear()
	cp.move_selection(1)
	cp._rests = third  # where the mouse is
	cp.click_at(third)
	check(made.is_empty() and cp.selected == cp.first + 2, "after a key a click on another row only frames it")
	cp.click_at(third)
	check_eq(made, [cp.selected] as Array[int], "the next makes it")
	cp.craft_requested.disconnect(note_made)
	cp.close()
	# Playtest 12-11 (together-11): a stronger zeal over a weaker one (a prayer's over a meditation's) says its number again; a weaker not.
	hud._effect_since[EffectMarks.Kind.ZEAL] = -Hud.EFFECT_WORDS_MS - 1
	hud.effects_key()
	check_eq(hud.effect_words(p, EffectMarks.Kind.ZEAL), NamesKo.effect(EffectMarks.Kind.ZEAL), "an old zeal: its name")
	p.skills.zeal_pct = 23
	hud.effects_key()
	check(hud.effect_words(p, EffectMarks.Kind.ZEAL).contains("23%"), "a stronger one: its number again (%s)" % hud.effect_words(p, EffectMarks.Kind.ZEAL))
	hud._effect_since[EffectMarks.Kind.ZEAL] = -Hud.EFFECT_WORDS_MS - 1
	p.skills.zeal_pct = 5
	hud.effects_key()
	check_eq(hud.effect_words(p, EffectMarks.Kind.ZEAL), NamesKo.effect(EffectMarks.Kind.ZEAL), "a weaker one: no")
	_check_notes(hud)


## Playtest 12-11 (dungeon1-8): notes of two lengths (a goal's stays Config.NOTE_GOAL_MS): a newer, shorter one goes first and leaves
## no empty row; each note's plate is on the screen; in a boss fight they stand under its bar.
func _check_notes(hud: Hud) -> void:
	# Quality 12-11: a short prompt says what it leaves out once, as a note.
	hud._note_texts.clear()
	hud._note_until.clear()
	for i: int in 3:
		hud.show_prompt(GameSettings.action_label(&"use_item"), NamesKo.PROMPT_SHRINE)
	hud.show_prompt("")
	hud.show_prompt(GameSettings.action_label(&"use_item"), NamesKo.PROMPT_SHRINE)
	check_eq(hud._note_texts, PackedStringArray([NamesKo.SHRINE_STOPS]), "the shrine's prompt: what breaking it does, once")
	hud.show_prompt("")
	hud._note_texts.clear()
	hud._note_until.clear()
	hud.note(NamesKo.ENTRANCE2_HOLDS, Config.NOTE_GOAL_MS)
	hud.note(NamesKo.PRAYER_STOPPED)
	check(hud._note_until[1] - hud._note_until[0] >= Config.NOTE_GOAL_MS - Config.NOTE_MS - 50, "a goal's note stays longer")
	hud._note_until[0] = Time.get_ticks_msec() - 1
	hud._text_key()
	check_eq(hud._note_texts, PackedStringArray([NamesKo.ENTRANCE2_HOLDS]), "the newer, shorter note went first; the older stays")
	var view: Vector2i = hud.view_size()
	var plate: Rect2i = Hud.note_plate(hud.notes_at(), NamesKo.ENTRANCE2_HOLDS, false)
	check(Rect2i(Vector2i.ZERO, view).encloses(plate) and plate.position.y < 8 + (hud.next_step_rows() * (UiText.LINE + 1) if hud.next_step_shown() else 0), "its plate at the top right, on the screen: %s" % plate)
	# A long note goes on in the next row, never over the bars at the top left.
	for long: String in [NamesKo.ROAD_FIRST, NamesKo.ARROWS_DIMMED, "가나다 ".repeat(60).strip_edges(), NamesKo.ENTRANCE2_HOLDS]:
		hud._note_texts = PackedStringArray([long])
		hud._note_until = PackedInt64Array([Time.get_ticks_msec() + Config.NOTE_GOAL_MS])
		var rows: PackedStringArray = hud.note_rows()[0]
		check_eq(" ".join(rows), long, "all of it is there, in %d rows" % rows.size())
		for r: String in rows:
			check(Hud.note_plate(hud.notes_at(), r, false).position.x >= Hud.bars_end(), "clear of the bars: %s" % r)
	hud._note_texts = PackedStringArray([NamesKo.ENTRANCE2_HOLDS])
	hud.show_boss(0.5, 1, false)
	check(hud.notes_at().y > Hud.boss_bar_at(view).y + Hud.BOSS_BAR.y, "in a boss fight the notes stand under its bar: %s" % hud.notes_at())
	hud.player.vitals.life = Vitals.Life.DOWN
	check(hud.notes_at().y > Hud.centre_stack_end(), "down: under the down bars and their words: %s" % hud.notes_at())
	hud.down_alone = true
	check_eq(hud.down_help(), NamesKo.DOWN_ALONE, "alone, and nobody knows by what")
	hud.player.felled_by = &"knife"
	check(hud.down_help().contains(GameSettings.action_label(&"dash")) and hud.down_help() != NamesKo.DOWN_ALONE, "to a blow without a dash: what would have helped (%s)" % hud.down_help())
	var widest: int = maxi(UiText.width(NamesKo.down_line(false)), UiText.width(hud.down_help()))
	for by: StringName in NamesKo.DOWN_HOW:
		check(NamesKo.FELLED_BY.has(by), "%s is something that puts him down" % by)
		hud.player.felled_by = by
		check(hud.down_help().contains(GameSettings.action_label(&"dash")) and not hud.down_help() in [NamesKo.DOWN_ALONE, NamesKo.DOWN_DASH.format({"dash": GameSettings.action_label(&"dash")})],
			"to the %s: what is never struck by it (%s)" % [by, hud.down_help()])
		widest = maxi(widest, UiText.width(hud.down_help()))
	for by: StringName in NamesKo.DOWN_WAYS:
		hud.player.felled_by = by
		check_eq(hud.down_help(), NamesKo.DOWN_WAYS[by].format({"dash": GameSettings.action_label(&"dash")}), "to %s without a dash: its own words" % by)
		widest = maxi(widest, UiText.width(hud.down_help()))
	hud.player.felled_by = &"fire_hits"
	check_eq(hud.down_help(), NamesKo.DOWN_ALONE, "to the ground on fire: nothing that would not have helped")
	hud.raising = 0.5
	check_eq(hud.down_help(), NamesKo.DOWN_LIGHT, "but not while a light is about to raise him")
	hud.raising = 0.0
	hud.down_alone = false
	check_eq(hud.down_help(), NamesKo.DOWN_HELP, "nor with a friend who could come")
	for by: StringName in NamesKo.FELLED_BY:
		widest = maxi(widest, UiText.width(NamesKo.down(by, 30)))
	for boss: bool in [false, true]:
		var top: int = Hud.DOWN_TOP + (Hud.DOWN_BOSS_DROP if boss else 0)
		for risen: bool in [false, true]:
			for gives_up: bool in [false, true]:
				var block: Rect2i = Hud.down_plate(top, widest, Hud.down_help_y(top, risen, gives_up), view)
				check(Rect2i(Vector2i.ZERO, view).encloses(block) and block.end.y <= Hud.centre_stack_end(boss) and (not boss or block.position.y > Hud.boss_bar_at(view).y + Hud.BOSS_BAR.y),
					"its plate (boss %s, revived %s, giving up %s): under the boss bar, over the notes: %s" % [boss, risen, gives_up, block])
	var named: int = UiText.LINE + 2 + Hud.DOWN_BAR.y + 3 + Hud.REVIVE_GAP + Hud.DOWN_BAR.y / 2 - 5  # the top of the revive bar's name
	check(Hud.down_help_y(0, true, false) >= named + UiText.LINE, "the help line clear of the revive bar's name")
	hud.player.vitals.life = Vitals.Life.DEAD
	hud.dead_bag = true
	check(hud.notes_at().y >= Hud.COUNT_TOP + 5 * Hud.COUNT_SCALE + Hud.DEAD_BAG_GAP + UiText.LINE, "dead with a bag: the notes under its line: %s"
		% hud.notes_at())
	hud.player.worst = &"burn"
	hud.player.worst_blows = 12
	check_eq(hud.dead_lines(), PackedStringArray([NamesKo.DEAD_BAG]), "what the down screen cannot tell him how to get out of: nothing more")
	for by: StringName in NamesKo.DOWN_HOW:
		hud.player.worst = by
		var told: PackedStringArray = hud.dead_lines()
		check(told.size() == 2 and told[0].contains(NamesKo.FELLED_BY[by]) and told[0].contains("12") and told[1] == NamesKo.DEAD_BAG, "what took the most, over the bag's line: %s" % told)
		check(UiText.width(told[0]) <= UiText.width(NamesKo.DEAD_BAG), "no wider than that (%d px)" % UiText.width(told[0]))
		check(hud.notes_at().y >= Hud.COUNT_TOP + 5 * Hud.COUNT_SCALE + Hud.DEAD_BAG_GAP + Hud.DEAD_ROW + UiText.LINE, "the notes under both: %s" % hud.notes_at())
	hud.player.worst = &""
	hud.dead_bag = false
	check(hud.dead_lines().is_empty(), "nothing to say: nothing")
	hud.player.vitals.life = Vitals.Life.ALIVE
	hud.show_boss(-1.0, 0, false)
	# Playtest 12-11 (dungeon1-2): the relic watcher. A bag first seen with a relic says nothing; one more relic says what it is for (the
	# goal's time); a bag that held nothing yet (a client's before the host's first message) says nothing when its things come.
	var held: Inventory = hud.inventory
	hud._note_texts.clear()
	hud._note_until.clear()
	var bag: Inventory = Inventory.new()
	bag.add(Config.SAINT_RELIC, 1)
	hud.bind(bag)
	hud._text_key()
	check(hud._note_texts.is_empty(), "a relic in a bag seen first is not news: %s" % ", ".join(hud._note_texts))
	bag.add(Config.BOSS_RELIC, 1)
	hud._text_key()
	check(hud._note_texts.size() == 2 and hud._note_texts[0] == NamesKo.RELIC_GOT[Config.BOSS_RELIC]
		and hud._note_texts[1] == NamesKo.RELIC_BENCH_HOW[Config.BOSS_RELIC]
		and hud._note_until[0] - Time.get_ticks_msec() > Config.NOTE_MS, "the leader's relic got: what it is for (%s)" % ", ".join(hud._note_texts))
	hud._text_key()
	check_eq(hud._note_texts.size(), 2, "said once")
	# Review: put in a chest and taken back (or picked up from the death bag), it is not news again.
	var slot: int = -1
	for i: int in bag.size():
		if bag.stack_at(i) != null and bag.stack_at(i).id == Config.BOSS_RELIC:
			slot = i
	bag.remove(slot, 1)
	hud._text_key()
	bag.add(Config.BOSS_RELIC, 1)
	hud._text_key()
	check_eq(hud._note_texts.size(), 2, "a relic taken out and back is said once")
	var fresh: Inventory = Inventory.new()
	hud.bind(fresh)
	hud._text_key()
	hud._text_key()
	fresh.add(&"log", 3)
	fresh.add(Config.SAINT_RELIC, 1)
	hud._text_key()
	check_eq(hud._note_texts.size(), 2, "an empty bag's first things (a client's character) are not news")
	fresh.add(Config.SAINT_RELIC, 1)
	hud._text_key()
	check_eq(hud._note_texts[0], NamesKo.RELIC_GOT[Config.SAINT_RELIC], "then the saint's relic got is")
	hud._note_texts.clear()
	hud._note_until.clear()
	hud._relic_told.clear()
	hud.relic_bench = true
	fresh.add(Config.BOSS_RELIC, 1)
	hud._text_key()
	check(hud._note_texts.size() == 1 and hud._note_texts[0] == NamesKo.RELIC_GOT[Config.BOSS_RELIC], "with a relic bench there: not how to make one")
	hud.relic_bench = false
	hud.bind(held)
	hud._note_texts.clear()
	hud._note_until.clear()


# --- the keys ----------------------------------------------------------------------------------------------------------------

## main.tscn offline: what a refused key says.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	p.inventory.clear()
	p.inventory.seen.clear()
	var d: WorldData = main.world.data
	p.teleport(d.altar_center_px() + Vector2(0, 2.5 * Config.TILE))
	p.aim_sector = Aim.Sector.SOUTH
	check(Prayer.in_circle(d, p.sim_position), "in the prayer's circle")
	main.pick_up()
	check_eq(main.hud.refused_now(), "", "F there with nothing to pick up is the prayer's tap: nothing is said")
	p.teleport(Arena.spawn_feet(_open_tile(d, d.altar_rect.position + Vector2i(-12, 2))))
	p.aim_sector = Aim.Sector.SOUTH
	main.pick_up()
	check_eq(main.hud.refused_now(), NamesKo.refusal(WorldItems.WHY_NOTHING, "pickup"), "F with nothing there")
	_check_f_words(main, p, d)
	_check_ore_words(main)
	p.teleport(Arena.spawn_feet(_open_tile(d, d.altar_rect.position + Vector2i(-12, 2))))
	p.aim_sector = Aim.Sector.SOUTH
	main.demolish()
	check_eq(main.hud.refused_now(), NamesKo.refusal(Building.WHY_NOT_BUILT), "the right click on open ground")
	main.toggle_hand()
	var hand_empty: String = NamesKo.HAND_EMPTY if Village.present(d) else NamesKo.HAND_EMPTY_OPEN  # no village there: not "마을 밖"
	check(main.hud.refused_now() == hand_empty and not main.crafting_open(), "C before any recipe is known: %s" % main.hud.refused_now())
	main.unequip_armor()
	check_eq(main.hud.refused_now(), NamesKo.refusal(Gear.WHY_NO_ARMOR), "no armour to take off")
	# A relic bench seen up there is still there for whoever takes the leader's relic below (a session knows only the map he is on).
	main._gone_at = -999999
	main._stations_gone()
	check(not main.hud.relic_bench, "no relic bench stands")
	p.inventory.add(&"relic_bench", 1)
	main._stations_gone()
	check(main.hud.relic_bench, "one in the bag")
	var up_there: WorldData = p.data
	var role: int = main.net.role
	p.data = WorldData.new()
	p.data.map_id = Config.MAP_DUNGEON
	main.net.role = NetSession.Role.HOST
	main._gone_at = -999999
	main._stations_gone()
	check(main.hud.relic_bench, "still known in the dungeon")
	main.net.role = role as NetSession.Role
	p.data = up_there
	p.inventory.remove(p.inventory.slots.find_custom(func(st: ItemStack) -> bool: return st != null and st.id == &"relic_bench"), 1)
	# Playtest 12-11 (together-8): with the bag open a click on it is the bag's: a right click takes nothing down, a left click between two
	# slots swings nothing; off the bag the right click still does.
	main.hud.set_open(true)
	var view: Vector2i = main.hud.view_size()
	var hb: int = p.inventory.hotbar_size
	var gap: Vector2 = Vector2(Hud.slot_origin(hb + 1, hb, view)) + Vector2(Hud.SLOT + 1, 5)  # between two slots of a bag row
	check(main.hud.over_bag(gap) and main.hud.slot_at(gap) < 0, "a gap between two bag slots is on the bag")
	main.hud._refused_until = 0
	_mouse(main, MOUSE_BUTTON_RIGHT, gap)
	check_eq(main.hud.refused_now(), "", "a right click on the open bag takes nothing down")
	p._press_taken = false
	_mouse(main, MOUSE_BUTTON_LEFT, gap)
	check(p._press_taken, "a left click between two bag slots is the bag's: the hand swings nothing")
	p._press_taken = false
	_mouse(main, MOUSE_BUTTON_RIGHT, Vector2(view.x - 8, 8))
	check_eq(main.hud.refused_now(), NamesKo.refusal(Building.WHY_NOT_BUILT), "a right click off the bag is the world's")
	main.hud.set_open(false)
	# A click with a thing no click uses, then with an empty hand; a button held on from before says nothing.
	p.inventory.add(&"wild_healing", 1)
	p.inventory.select(0)
	_click(main, p, false)
	check_eq(main.hud.refused_now(), "", "a held button says nothing")
	_click(main, p, true)
	check_eq(main.hud.refused_now(), NamesKo.refusal(WorldItems.WHY_NOT_TOOL), "a click with an herb")
	p.inventory.clear()
	_click(main, p, true)
	check_eq(main.hud.refused_now(), NamesKo.refusal(WorldItems.WHY_EMPTY, "use"), "a click with an empty hand")
	_check_shut_out(main)
	# The merchant: the card's period is the world's, a purchase without silver says so.
	var tile: Vector2i = Merchant.tile_of(d)
	p.teleport(Arena.spawn_feet(tile + Vector2i(0, 1)))
	main.open_shop(tile)
	if check(main.shop_open(), "the shop opens"):
		check_eq(main.hud.shop.restock, main.world_collection().restock_ticks(Shop.restock_ticks), "the period it tells is the world's")
		main.shop_buy(0)
		check_eq(main.hud.refused_now(), NamesKo.refusal(Shop.WHY_MONEY), "no silver")
		check_eq(main.hud._note_texts[0], NamesKo.sells_how(&""), "and, an empty bag, what brings some")
		check(Shop.pays_for(&"log") == Shop.pays_for(&"wild_healing") and Shop.pays_for(&"log") == Shop.pays_for(&"wild_buff"), "one price for all it names")
		p.inventory.clear()
		for of: Array in [[&"stone_a", 9], [&"mushroom_a", 3], [&"wild_healing", 2], [&"ore_iron", 3], [&"potion_healing", 3], [&"sword_t1", 1], [&"rare_essence", 2], [&"ingot_iron", 4]]:
			var id: StringName = of[0]
			var n: int = of[1]
			p.inventory.add(id, n)
		check_eq(Main.best_to_sell(p.inventory), &"wild_healing", "of a full bag: the herbs, not the anvil's things, his gear nor the fox's essence")
		check_eq(Main.best_to_sell(p.inventory, null, 2), &"mushroom_a", "a herbalist's own herbs: the next best")
		check_eq(Main.best_to_sell(p.inventory, null, 1), &"mushroom_a", "one to spare brings less than three mushrooms")
		var today: WorldProgress = main.sale_day()
		check(today != null and today == main.world_progress() and main.hud.shop.day == today, "alone the merchant's day is the world's")
		today.bought[&"herb"] = Config.SHOP_DAY_BUYS[0]
		check_eq(Main.best_to_sell(p.inventory, today), &"mushroom_a", "the herbs' money spent: the next best")
		check(NamesKo.sells_how(&"", [&"herb"]).begins_with("들의 약초를 ") and NamesKo.sells_how(&"", [&"wood"]).begins_with("들의 통나무를 ")
			and NamesKo.sells_how(&"", []).is_empty(), "what lies outside: only the lanes he still buys")
		check_eq(NamesKo.LANES.keys(), Config.SHOP_LANES.keys(), "every lane has its name")
		p.inventory.clear()
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main.shop_buy(0)
		check(main.hud._note_texts.is_empty(), "once a sitting")
		main._sells_told = false
		var spent: Dictionary[StringName, int] = today.bought.duplicate()
		today.bought.clear()
		check(Shop.still_buys(&"wild_healing", today) > 0, "setup: he buys herbs again")
		var was: String = p.character.class_id
		p.character.class_id = "herbalist"
		main.shop_buy(0)
		check_eq(main.hud._note_texts, PackedStringArray([NamesKo.sells_how(&"", [&"wood"])]), "a herbalist without his three herbs: the logs, not the herbs")
		p.character.class_id = was
		today.bought = spent
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		# The day's money: a stack cut short says so, the next click is refused with tomorrow, the card says the same.
		p.inventory.add(&"log", 60)
		var logs: int = _slot_of(p.inventory, &"log")
		var card: InfoCard.Content = InfoCard.of_sale(p.inventory.stack_at(logs), p.inventory, p, today)
		check(card.says(NamesKo.still_buys(&"wood", Config.SHOP_DAY_BUYS[0])) and card.says("50개에 100"), "the card: what he still buys, and what the stack brings today")
		main.shop_sell(logs, true)
		check(p.inventory.count_of(&"log") == 10 and today.bought[&"wood"] == Config.SHOP_DAY_BUYS[0] and main.hud._note_texts.has(NamesKo.SOLD_PART), "sold in part, and told why")
		main.shop_sell(logs, false)
		check_eq(main.hud.refused_now(), NamesKo.still_buys(&"wood", 0), "no more today")
		check(p.inventory.count_of(&"log") == 10 and InfoCard.of_sale(p.inventory.stack_at(logs), p.inventory, p, today).says(NamesKo.still_buys(&"wood", 0)), "and the card")
		today.bought.clear()
		main.hud._refused_until = 0
		p.inventory.clear()
		# Playtest 12-11 (together-8): a left click on a bag slot with the shop open is the shop's (a sale): the bag leaves it to the panel.
		p._press_taken = false
		_mouse(main, MOUSE_BUTTON_LEFT, Vector2(Hud.slot_origin(0, hb, view)) + Vector2(9, 9))
		check(not p._press_taken, "a click on a bag slot with the shop open is left to the shop")
		# ... and the shop sells on it (the panel reads the mouse itself, which a headless run does not move: it is called straight).
		p.inventory.add(&"stone_a", 3)
		var money: int = Shop.money_in(p.inventory)
		check(main.hud.shop.click_at(Vector2(Hud.slot_origin(_slot_of(p.inventory, &"stone_a"), hb, view)) + Vector2(9, 9)),
				"the shop takes a click on a stone in the bag as a sale")
		check(Shop.money_in(p.inventory) > money, "and the stone sold brings silver")
		main.close_shop()
	# The same with a chest open: a click on a bag slot is the chest's, and it stores the stack.
	p.inventory.add(&"stone_a", 2)
	var box: WorldData.Chest = WorldData.Chest.new()
	main.hud.chest.open_for(box, Rect2i(1, 1, 2, 1), main.current_map, p.inventory)
	main.hud.set_open(true)
	var stone_at: Vector2 = Vector2(Hud.slot_origin(_slot_of(p.inventory, &"stone_a"), hb, view)) + Vector2(9, 9)
	p._press_taken = false
	_mouse(main, MOUSE_BUTTON_LEFT, stone_at)
	check(not p._press_taken, "a click on a bag slot with a chest open is left to the chest")
	check(main.hud.chest.click_at(stone_at), "the chest takes a click on a stone in the bag")
	check(not box.is_empty(), "and the stone goes into the chest")
	main.hud.chest.close()
	main.hud.set_open(false)
	# The collection: the move keys pick the entry the card tells of.
	main.toggle_collection()
	if check(main.collection_open(), "the collection opens"):
		for action: StringName in [&"move_right", &"move_down", &"move_left"]:
			var e: InputEventAction = InputEventAction.new()
			e.action = action
			e.pressed = true
			main._collection_input(e)
		var panel: CollectionPanel = main.hud.collection
		check(panel.selected == 0 and panel.page == p.class_id(), "right, down, left: the first entry again (a page of three has no second row)")
		var id: StringName = main.hud.collection.selected_row()["id"]
		check_eq(main.hud.card_now().title, NamesKo.entry(id), "the card tells of it")
		main.close_collection()


## The first slot of `inv` holding `id` (-1 = none).
static func _slot_of(inv: Inventory, id: StringName) -> int:
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == id:
			return i
	return -1


## Mouse button `button` pressed and let go at view px `at`, through main's viewport as the window would send it.
func _mouse(main: Main, button: MouseButton, at: Vector2) -> void:
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		main.get_viewport().push_input(e, true)


## An ore met without a pickaxe: F and a blow say what digs it and who sells one, a blow not again at once nor with a foe beside.
func _check_ore_words(main: Main) -> void:
	var cave: WorldData = M._cave(Vector2i(10, 10), [Rect2i(3, 3, 4, 4)])
	cave.set_value(WorldData.Layer.ORE, Vector2i(2, 4), Walls.ORE_COPPER)
	cave.set_value(WorldData.Layer.ORE, Vector2i(2, 5), Walls.ORE_IRON)
	var who: Player = Player.new()
	who.setup(cave, "paladin", M._feet(Vector2i(3, 4)))
	add_node(who)
	who.inventory.clear()
	var keep: Player = main.player
	main.player = who
	var struck: Callable = func(item: StringName, at: Vector2i) -> String:
		main.hud._refused_until = 0
		main._say_ore(item, at)
		return main.hud.refused_now()
	var none: String = NamesKo.refusal(Mining.WHY_NO_PICK)
	check(none.contains("상인") and Shop.price_of(&"pickaxe_t1") > 0, "who sells one")
	check_eq(_request_words(main, who, Vector2i(2, 4)), none, "F on copper")
	check_eq(_request_words(main, who, Vector2i(2, 5)), NamesKo.refusal(Mining.WHY_IRON), "F on iron: a pickaxe would not help")
	check_eq(Main.nothing_here(who, Vector2i(2, 3)), "", "F on bare rock: the plain words")
	main._ore_quiet_until = 0
	check_eq(struck.call(&"sword", Vector2i(2, 3)), "", "a sword on bare rock: nothing")
	check_eq(struck.call(&"torch", Vector2i(2, 4)), "", "nor with what is no weapon")
	check_eq(struck.call(&"sword", Vector2i(2, 4)), none, "a sword on copper")
	check_eq(struck.call(&"sword", Vector2i(2, 4)), "", "the next blow: not again")
	main._ore_quiet_until = 0
	who.inventory.add(&"pickaxe_t1", 1)
	check_eq(struck.call(&"axe", Vector2i(2, 4)), NamesKo.refusal(Mining.WHY_PICK), "the axe, a pickaxe in the bag")
	main._ore_quiet_until = 0
	check_eq(struck.call(&"pickaxe_t1", Vector2i(2, 4)), "", "the pickaxe itself")
	var arena: Arena = main.arenas[main.current_map]
	var before: Array[HereticSim] = arena.heretics.duplicate()
	arena.heretics.clear()
	var foe: HereticSim = arena.spawn_heretic(who.sim_position + Vector2(30, 0))
	check(foe != null, "setup: a foe")
	check_eq(struck.call(&"sword", Vector2i(2, 4)), "", "a foe beside him: the blow was his")
	arena.heretics.assign(before)
	main.player = keep


## playtest (interact): what F says where "주울 것이 없습니다" misled, and a pick up done clearing an older refusal; a ripe crop's F and prompt.
## The words of a session's F (a PICKUP request: Main._on_request_made, on a host's own player and a client's) by player `who` on tile `at`.
static func _request_words(main: Main, who: Player, at: Vector2i) -> String:
	var keep: Player = main.player
	main.player = who
	main.hud._refused_until = 0
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.PICKUP)
	f.cell = at
	main._on_request_made(f)
	main.player = keep
	return main.hud.refused_now()


func _check_f_words(main: Main, p: Player, d: WorldData) -> void:
	# start-13: the refusal of the F before goes when a stone is picked up.
	var c: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
	d.set_value(WorldData.Layer.VEGETATION, c, WorldItems.value_of(&"stone_b"))
	check_ne(main.hud.refused_now(), "", "the refusal still shows")
	main.pick_up()
	check(p.inventory.count_of(&"stone_b") == 1 and main.hud.refused_now() == "", "a stone picked up: the older refusal gone ('%s')" %
		main.hud.refused_now())
	p.inventory.clear()
	p.inventory.seen.clear()
	# craft-1: a standing piece of the start village is scenery (a world made with the front village).
	var vd: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, Village.Kind.FRONT)
	var piece: Vector2i = _village_piece(vd)
	if check(piece != Walls.NO_CELL, "a village piece with open ground south of it"):
		var villager: Player = Player.new()
		villager.setup(vd, "miner", Arena.spawn_feet(piece + Vector2i(0, 1)))
		add_node(villager)
		check_eq(Main.nothing_here(villager, piece), NamesKo.F_VILLAGE, "F on a village piece")
		check_eq(_request_words(main, villager, piece), NamesKo.F_VILLAGE, "in a session too (craft-1)")
		check_eq(Main.nothing_here(villager, piece + Vector2i(1, 1)), "", "F on the open ground beside it: the plain words")
		# loop 12-23: the axe on the village's own tree (or house) says so, in a session too; a swing at open ground says nothing.
		villager.inventory.clear()
		villager.inventory.add(&"axe", 1)
		var here: RequestHint.Around = RequestHint.Around.new()
		check_eq(_hint(villager, here, NetProtocol.Op.USE, 0, piece, RigData.Anim.AXE)[0], Forest.WHY_VILLAGE, "the axe on a village piece")
		check_eq(NamesKo.refusal(Forest.chop_refusal(vd, villager.sim_position, &"axe", piece)), NamesKo.F_VILLAGE, "in F's words")
		check_eq(_hint(villager, here, NetProtocol.Op.USE, 0, piece + Vector2i(1, 1), RigData.Anim.AXE)[0], "", "at open ground: nothing said")
	# start-4: beside the entrance, looking elsewhere: where to look (F still acts on the tile looked at).
	p.teleport(DungeonGen.arrival_below(SurfaceGen.entrance_rect(d)))
	var side: int = -1
	for s: int in [Aim.Sector.EAST, Aim.Sector.WEST, Aim.Sector.SOUTH]:
		var t: Vector2i = Aim.target_cell(p.sim_position, s)
		if side < 0 and not WorldItems.is_portal(d, t) and WorldItems.pickup_check(d, p.sim_position, t) == WorldItems.WHY_NOTHING:
			side = s
	if check(side >= 0, "a tile beside the entrance's arrival with nothing on it"):
		p.aim_sector = side
		main.hud._refused_until = 0
		main.pick_up()
		check(main.current_map == Config.MAP_SURFACE and main.hud.refused_now() == NamesKo.F_FACE_ENTRANCE,
			"F beside the entrance looking away: no travel, says to look at it ('%s')" % main.hud.refused_now())
		# In a session the same F is a PICKUP request: its hint (Main._on_request_made, the host's player and a client's) says the same.
		main.hud._refused_until = 0
		var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.PICKUP)
		f.cell = Aim.target_cell(p.sim_position, p.aim_sector)
		main._on_request_made(f)
		check_eq(main.hud.refused_now(), NamesKo.F_FACE_ENTRANCE, "in a session the request's hint says the same (start-4)")
	# dungeon2-12: beside the second dungeon's way up, looking elsewhere: the stairs' words, offline and in a session.
	var d2: WorldData = DungeonGen.generate2(Config.DEFAULT_SEED)
	var climber: Player = Player.new()
	climber.setup(d2, "miner", DungeonGen.arrival_point(d2))
	add_node(climber)
	var away: Vector2i = Walls.NO_CELL
	for s2: int in [Aim.Sector.EAST, Aim.Sector.WEST, Aim.Sector.SOUTH]:
		var t2: Vector2i = Aim.target_cell(climber.sim_position, s2)
		if away == Walls.NO_CELL and not WorldItems.is_portal(d2, t2) and WorldItems.pickup_check(d2, climber.sim_position, t2) == WorldItems.WHY_NOTHING:
			away = t2
	if check(away != Walls.NO_CELL, "a tile beside the second dungeon's arrival with nothing on it"):
		check_eq(Main.nothing_here(climber, away), NamesKo.F_FACE_STAIRS, "F beside the stairs looking away (dungeon2-12)")
		check_eq(_request_words(main, climber, away), NamesKo.F_FACE_STAIRS, "in a session too (dungeon2-12)")
	# night-11: ash says who washes it (a class that cannot channel); the paladin's F there is his channel, no words.
	var ash: Vector2i = Walls.NO_CELL
	for i: int in d.layers[WorldData.Layer.CORRUPTION].size():
		var a: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		if ash == Walls.NO_CELL and Purify.is_corrupted(d, a) and d.get_value(WorldData.Layer.PLACEABLE, a) == WorldData.PLACEABLE_NONE \
				and d.in_bounds(a + Vector2i(0, 1)) and not _near_way(d, a + Vector2i(0, 1)):
			ash = a
	if check(ash != Walls.NO_CELL, "ash away from the ways"):
		var miner: Player = Player.new()
		miner.setup(d, "miner", Arena.spawn_feet(ash + Vector2i(0, 1)))
		miner.purify_on = true
		add_node(miner)
		check_eq(Main.nothing_here(miner, ash), NamesKo.F_ASH.format(NamesKo.facts()), "F on ash by a miner: the paladin's or holy water")
		check_eq(_request_words(main, miner, ash), NamesKo.F_ASH.format(NamesKo.facts()), "in a session too (night-11)")
		p.teleport(Arena.spawn_feet(ash + Vector2i(0, 1)))
		check_eq(Main.nothing_here(p, ash), "", "the paladin's F there is his channel: no words")
	# night-11: a standing ash shrine says what a click does there wherever the spread runs: offline (Main.spread), and on a session's
	# client, which has no spread of its own (its host's runs).
	var shrines: Array[Rect2i] = d.footprints(WorldData.PLACEABLE_ASH_SHRINE)
	if check(not shrines.is_empty() and main.spread != null, "a small shrine standing, the spread running"):
		var below: Vector2i = shrines[0].position + Vector2i(0, shrines[0].size.y)
		p.teleport(Arena.spawn_feet(below))
		p.aim_sector = Aim.Sector.NORTH
		p.purify_on = false  # the prompt, not the paladin's channel on the ash around it
		var click: String = GameSettings.action_label(&"use_item")
		var want: PackedStringArray = PackedStringArray([click, NamesKo.PROMPT_ASH_SHRINE])
		var in_hand: ItemStack = p.inventory.slots[p.inventory.selected]
		p.inventory.slots[p.inventory.selected] = ItemStack.new(&"potion_healing", 1, ItemDB.Grade.COMMON)
		check_eq(main.prompt_for(p)[1], NamesKo.PROMPT_ASH_SHRINE_ARM, "with a potion in hand, which the click would drink: with a weapon")
		p.inventory.slots[p.inventory.selected] = ItemStack.new(&"sword", 1, ItemDB.Grade.NONE)
		check_eq(main.prompt_for(p), want, "aimed at a small shrine: what a click does")
		var own: CorruptionSpread = main.spread
		main.spread = null
		main.net.role = NetSession.Role.CLIENT
		check_eq(main.prompt_for(p), want, "and on a session's client (its host's spread)")
		p.inventory.slots[p.inventory.selected] = in_hand
		main.net.role = NetSession.Role.OFFLINE
		main.spread = own
		p.purify_on = true
	# craft-5: a ripe crop in the prayer's circle: the prompt says the sickle; F on it is taken (no prayer tap) and says so.
	p.teleport(d.altar_center_px() + Vector2(0, 2.5 * Config.TILE))
	p.aim_sector = Aim.Sector.SOUTH
	var crop: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
	var was: int = d.get_value(WorldData.Layer.VEGETATION, crop)
	d.set_value(WorldData.Layer.VEGETATION, crop, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value())
	var click: String = GameSettings.action_label(&"use_item")
	check_eq(main.prompt_for(p), PackedStringArray([click, NamesKo.PROMPT_HARVEST]), "a ripe crop: the sickle's prompt")
	main.hud._refused_until = 0
	check(main.pick_up() and main.hud.refused_now() == NamesKo.F_CROP and p.prayer_role == Prayer.Role.NONE,
		"F on it: taken, no meditation, the sickle said ('%s')" % main.hud.refused_now())
	# Where F means something else there, it stays that: meditating (F ends it), a downed ally beside (F held revives).
	p.prayer_role = Prayer.Role.MEDITATING
	check(not main._crop_takes_f(p, crop) and main.prompt_for(p)[1] == "묵상 끝내기", "meditating: F ends it, not the crop's")
	check(not main.pick_up(), "whatever he aims at: the tap is the meditation's")
	p.prayer_role = Prayer.Role.NONE
	var downed: Player = main.add_ally("archer", true)
	downed.teleport(p.sim_position + Vector2(10, 0))
	check(not main._crop_takes_f(p, crop) and main.prompt_for(p)[1] == "소생", "a downed ally beside: F revives, not the crop's")
	main.allies.erase(downed)
	downed.queue_free()
	# A sown dry field: in the circle F still meditates (its words); elsewhere the field says it wants water.
	d.set_value(WorldData.Layer.VEGETATION, crop, Farming.Field.new(Farming.KIND_HEALING, 1).value())
	check_eq(main.prompt_for(p)[1], NamesKo.PROMPT_DRY, "sown and dry in the circle he began in: the field's words")
	main.circle_ticks = -1
	check_eq(main.prompt_for(p)[1], NamesKo.prompt_meditate(true), "been out of it: F's meditation said")
	d.set_value(WorldData.Layer.VEGETATION, crop, was)
	p.teleport(Arena.spawn_feet(_open_tile(d, d.altar_rect.position + Vector2i(-12, 2))))
	p.aim_sector = Aim.Sector.SOUTH
	var dry: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
	d.set_value(WorldData.Layer.VEGETATION, dry, Farming.Field.new(Farming.KIND_HEALING, 1).value())
	check_eq(main.prompt_for(p), PackedStringArray([click, NamesKo.PROMPT_DRY]), "sown and dry elsewhere: it wants water")
	# watered: how long it needs, and the water's time while that is shorter; the HUD shows it with no key
	main.ensure_farm(d.map_id)
	var farm: Farm = main.farms[d.map_id]
	farm.rain = false
	d.set_value(WorldData.Layer.VEGETATION, dry, Farming.Field.new(Farming.KIND_HEALING, 0, true).value())
	farm.sync_cell(dry)
	check_eq(main.prompt_for(p), PackedStringArray(["", "익기까지 2분 40초 · 물은 1분"]), "watered: what it needs")
	main._show_prompt()
	check(main.hud.prompt.size() == 2 and Hud.prompt_rect("", main.hud.prompt[1], Config.HOTBAR_SLOTS, VIEW).size.x == UiText.width(main.hud.prompt[1]), "shown, the words alone")
	farm.rain = true
	check_eq(main.prompt_for(p)[1], "익기까지 2분 40초", "in the rain the water does not run out")
	farm.rain = false
	d.set_value(WorldData.Layer.VEGETATION, dry, Farming.Field.new(Farming.KIND_HEALING, 3, true).value())
	check_eq(main.prompt_for(p)[1], "익기까지 40초", "water enough: only how long")
	d.set_value(WorldData.Layer.VEGETATION, dry, Farming.Field.new(Farming.KIND_HEALING, 3, true, false, true).value())
	check(main.prompt_for(p).is_empty() or not main.prompt_for(p)[1].contains("익기"), "withered: nothing of it")
	d.set_value(WorldData.Layer.VEGETATION, dry, Farming.Field.new(Farming.KIND_HEALING, 3, true).value())
	main.net.role = NetSession.Role.CLIENT
	check(main.prompt_for(p).is_empty() or not main.prompt_for(p)[1].contains("익기"), "a session's guest does not know")
	main.net.role = NetSession.Role.OFFLINE
	d.set_value(WorldData.Layer.VEGETATION, dry, 0)
	farm.sync_cell(dry)
	main._show_prompt()
	check(main.hud.prompt.is_empty() or not main.hud.prompt[1].contains("익기"), "and gone with it")
	d.set_value(WorldData.Layer.VEGETATION, dry, 0)
	main.hud._refused_until = 0


## Whether a way to another map lies within two tiles of tile `c`.
func _near_way(d: WorldData, c: Vector2i) -> bool:
	for y: int in range(c.y - 2, c.y + 3):
		for x: int in range(c.x - 2, c.x + 3):
			if d.in_bounds(Vector2i(x, y)) and WorldItems.is_portal(d, Vector2i(x, y)):
				return true
	return false


## A standing piece of the start village with a tile south of it to stand on, outside the prayer's circle and away from every way.
func _village_piece(d: WorldData) -> Vector2i:
	var r: Rect2i = Village.rect(d)
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var c: Vector2i = Vector2i(x, y)
			var feet: Vector2 = Arena.spawn_feet(c + Vector2i(0, 1))
			if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_VILLAGE and Movement.can_stand(d, feet) \
					and not Prayer.in_circle(d, feet) and not _near_way(d, c) \
					and d.get_value(WorldData.Layer.PLACEABLE, c + Vector2i(1, 1)) != WorldData.PLACEABLE_VILLAGE:
				return c
	return Walls.NO_CELL


func _click(main: Main, p: Player, pressed: bool) -> void:
	main.hud._refused_until = 0
	var f: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, p.sim_position + Vector2(0, 40), true, pressed, true)
	check_eq(f.op, NetProtocol.Op.NONE, "and nothing is asked of the host")


## A blow that only another class may land says whose it is: a rare creature's refused mark, a pillar's (once in a while), and only near the
## player who struck.
func _check_shut_out(main: Main) -> void:
	var p: Player = main.player
	check_eq(p.class_id(), "paladin", "the player of these checks")
	var surface: Arena = main.arenas[Config.MAP_SURFACE]
	var fox: CreatureSim = surface.herd.spawn(&"lamp_fox", p.sim_position + Vector2(0, 18))
	main.hud._refused_until = 0
	main._say_shut_out()
	check_eq(main.hud.refused_now(), "", "no blow, no word")
	p.start_action(RigData.Anim.SWORD, &"sword")
	main._say_shut_out()
	check_eq(main.hud.refused_now(), "", "the swing has met nothing yet")
	surface.player_attack(p, &"sword", Combat.aim_code(Vector2.DOWN), [p] as Array[Player])
	check(fox.refused_ticks > 0 and fox.hp == fox.hp_max(), "the fox takes nothing and shows its mark")
	p.action_anim = -1
	main._say_shut_out()
	check_eq(main.hud.refused_now(), NamesKo.refusal(Capture.WHY_NOT_ARCHER, "hunt"), "whose the rare creatures are")
	var reach: float = Combat.attack_for(&"sword").reach
	fox.pos = p.sim_position + Vector2(0, reach + RequestHint.BLOW_SLACK_PX + 1.0)
	check_eq(RequestHint.shut_out(p, surface.herd, null, reach)[0], "", "another player's blow farther off says nothing here")
	surface.herd.list.erase(fox)
	main.travel(Config.MAP_DUNGEON)
	var fight: BossFight = main.boss_fight()
	if not check(fight != null and fight.pillars.size() > 0, "the boss room has its pillars"):
		return
	var words: String = NamesKo.refusal(RequestHint.WHY_PILLAR, "pillar")
	for again: bool in [false, true]:
		main.hud._refused_until = 0
		p.teleport(fight.pillars[0].centre() + Vector2(-20, 0))
		p.start_action(RigData.Anim.SWORD, &"sword")
		fight.blow(0, p.get_instance_id(), false)
		main._say_shut_out()
		check_eq(main.hud.refused_now(), "" if again else words, "a pillar, %s" % ("the mark alone the next time" if again else "once"))
	# A miner beside a pillar an ally's shot marked: only a blow of his that does not count there is spoken of.
	var miner: Player = Player.new()
	miner.setup(p.data, "miner", p.sim_position)
	add_node(miner)
	for item: StringName in [&"pickaxe", &"pickaxe_t1", Skills.GROUND_SLAM, &"bow"]:
		miner.action_item = item
		fight.pillars[0].refused_ticks = Config.PILLAR_REFUSED_SHOW_TICKS
		check_eq(RequestHint.shut_out(miner, null, fight, reach)[1], "pillar" if item == &"bow" else "", "a miner's %s" % item)
	# playtest (dungeon1-12): a miner with a pickaxe looking at a whole pillar is told what a click does there; nobody else is.
	fight.pillars[0].refused_ticks = 0
	var pillar: Vector2i = fight.pillars[0].tile
	var click: String = GameSettings.action_label(&"use_item")
	for who: Player in [miner, p]:
		who.teleport(Arena.spawn_feet(pillar + Vector2i(-1, 0)))
		who.aim_sector = Aim.Sector.EAST
		who.inventory.clear()
		who.inventory.add(&"pickaxe" if who == miner else &"sword", 1)
		who.inventory.select(0)
		var shown: PackedStringArray = main.prompt_for(who)
		if who == miner:
			check_eq(shown, PackedStringArray([click, NamesKo.PROMPT_PILLAR]), "a miner with a pickaxe at a whole pillar")
		else:
			check(shown.is_empty() or shown[1] != NamesKo.PROMPT_PILLAR, "a paladin at it: no pillar words (%s)" % [shown])
	_check_dead_boss_pillars(main, fight, miner, reach)
	p.inventory.clear()
	p.action_anim = -1
	main.travel(Config.MAP_SURFACE)


## The boss dead, the pillars still standing fall on nobody: nothing says that they would.
func _check_dead_boss_pillars(main: Main, fight: BossFight, miner: Player, reach: float) -> void:
	for alive: bool in [true, false]:
		if not alive:
			fight.sim.hp = 0
			fight.sim.state = BossSim.State.DEAD
		miner.action_item = &"bow"
		fight.pillars[0].refused_ticks = Config.PILLAR_REFUSED_SHOW_TICKS
		check_eq(RequestHint.shut_out(miner, null, fight, reach)[1], "pillar" if alive else "", "a miner's bow at a pillar, its boss alive: %s" % alive)
		var shown: PackedStringArray = main.prompt_for(miner)
		check_eq(not shown.is_empty() and shown[1] == NamesKo.PROMPT_PILLAR, alive, "his pickaxe's words")
		for offline: bool in [true, false]:
			fight.set_pillar_hits(1, BossFight.Pillar.hits_per_state() - 1)  # the next blow cracks it
			fight.take_events()
			main._watch_boss(fight)
			main._pillar_said = false
			main.hud._note_texts.clear()
			main.hud._note_until.clear()
			fight.blow(1, miner.get_instance_id(), true)
			if offline:
				main._log_boss(main.arenas[Config.MAP_DUNGEON])
			else:
				main._watch_boss(fight)
			check_eq(main.hud._note_texts.has(NamesKo.PILLAR_DEBRIS), alive, "what its fall does, offline: %s" % offline)
	fight.reset("test")
	fight.take_events()
	main.hud._note_texts.clear()
	main.hud._note_until.clear()


## The nearest tile west or south of `from` with nothing on it nor on the tile south of it.
func _open_tile(d: WorldData, from: Vector2i) -> Vector2i:
	for k: int in 200:
		var c: Vector2i = from + Vector2i(-(k / 10), k % 10)
		if _bare(d, c) and _bare(d, c + Vector2i(0, 1)):
			return c
	fail("no open tile near %s" % from)
	return from


func _bare(d: WorldData, c: Vector2i) -> bool:
	return d.in_bounds(c) and d.get_value(WorldData.Layer.VEGETATION, c) == 0 \
		and d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE and not Walls.blocks(d, c) and d.drops_at(c).is_empty()


# --- a session's player ------------------------------------------------------------------------------------------------------

## What this machine says against a request is what the rule itself says, and asking changes nothing.
func _check_request_hints() -> void:
	var d: WorldData = C.open_world()
	d.map_id = Config.MAP_SURFACE
	var p: Player = Player.new()
	p.setup(d, "archer", Arena.spawn_feet(Vector2i(10, 10)))
	add_node(p)
	p.inventory.clear()
	p.inventory.add(&"torch", 3)
	p.inventory.add(&"seed_healing", 2)
	p.inventory.add(&"hoe", 1)
	p.inventory.add(&"stone_wall", 1)
	var here: Vector2i = Vector2i(10, 11)
	var around: RequestHint.Around = RequestHint.Around.new()
	around.party = [p]
	check_eq(_hint(p, around, NetProtocol.Op.PICKUP, 0, here), [WorldItems.WHY_NOTHING, "pickup"], "F on nothing")
	check_eq(_hint(p, around, NetProtocol.Op.DEMOLISH, 0, here)[0], Building.WHY_NOT_BUILT, "nothing to take down")
	check_eq(_hint(p, around, NetProtocol.Op.DOOR, 0, here)[0], Building.WHY_NO_DOOR, "no door")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 0, here)[0], "", "a torch may go down")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 0, Vector2i(20, 11))[0], WorldItems.WHY_REACH, "not that far")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 1, here)[0], Farming.WHY_NOT_TILLED, "a seed on grass")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 2, here, RigData.Anim.HOE)[0], Farming.till_refusal(d, p.sim_position, here), "the hoe")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 3, here)[0], Building.WHY_COST, "one wall is too few out of the light")
	check_eq(_hint(p, around, NetProtocol.Op.ARMOR, 0, here)[0], Gear.WHY_NOT_ARMOR, "a torch is no armour")
	check_eq(_hint(p, around, NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, here)[0], Gear.WHY_NO_ARMOR, "none worn")
	# format-29: the request names any slot of the bag and the part to take off; showing or hiding the hat is never refused.
	p.inventory.slots[20] = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE)
	check_eq(_hint(p, around, NetProtocol.Op.ARMOR, 20, here)[0], "", "format-29: armour in the bag may be put on from there")
	p.inventory.slots[20] = null
	check_eq(_hint(p, around, NetProtocol.Op.ARMOR, 20, here)[0], Gear.WHY_EMPTY, "an empty slot of the bag")
	p.inventory.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE)
	check_eq([Array(RequestHint.refused(p, Main.request(NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, Gear.PART_HAT), around))[0],
		Array(RequestHint.refused(p, Main.request(NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, Gear.PART_TOP), around))[0]], [Gear.WHY_NO_ARMOR, ""],
		"a top on and no hat: nothing to take off the head, the top may come off")
	p.inventory.armor = null
	check_eq(Array(RequestHint.refused(p, Main.request(NetProtocol.Op.ARMOR, NetProtocol.ARMOR_HAT, 1), around))[0], "", "hiding the hat is never refused")
	check_eq(_hint(p, around, NetProtocol.Op.CHEST, 0, here)[0], Storage.WHY_NO_CHEST, "no chest")
	check_eq(_hint(p, around, NetProtocol.Op.PRAY, 0, here)[0], Prayer.WHY_NO_ALTAR, "no altar to pray at")
	# loop 12-23: G (solo always said why; a session's player, the host's own too, heard nothing)
	check_eq(_hint(p, around, NetProtocol.Op.DROP, -1, here), ["", "drop"], "the held torches go down")
	check_eq(_hint(p, around, NetProtocol.Op.DROP, 9, here)[0], WorldItems.WHY_EMPTY, "an empty slot")
	check_eq(_hint(p, around, NetProtocol.Op.DROP, 0, Vector2i(20, 11))[0], WorldItems.WHY_REACH, "not that far")
	d.set_value(WorldData.Layer.PLACEABLE, here, WorldData.PLACEABLE_TREE)
	check_eq(_hint(p, around, NetProtocol.Op.DROP, 0, here)[0], WorldItems.WHY_BLOCKED, "not into a tree")
	d.set_value(WorldData.Layer.PLACEABLE, here, WorldData.PLACEABLE_NONE)
	var worn: ItemStack = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE)
	worn.durability = 3
	p.inventory.slots[9] = worn
	check_eq(_hint(p, around, NetProtocol.Op.DROP, 9, here)[0], WorldItems.WHY_WORN, "worn gear stays in the bag")
	p.inventory.slots[9] = null
	p.prayer_role = Prayer.Role.PRAYING
	check_eq([_hint(p, around, NetProtocol.Op.DROP, 0, here)[0], _hint(p, around, NetProtocol.Op.DEMOLISH, 0, here)[0],
		_hint(p, around, NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, here)[0]],
		[Skills.WHY_PRAYING, Skills.WHY_PRAYING, Skills.WHY_PRAYING], "praying: none of them, nor the armour off")
	p.prayer_role = Prayer.Role.NONE
	# v29: a CHOOSE (key 3's skill in a session): the panel has said what is against it (Main.choose_skill), the rest is the host's to judge.
	for n: int in Collection.CHOICE_MAX + 1:
		check_eq(Array(RequestHint.refused(p, Main.choose_request(n), around)), ["", "choose"], "a CHOOSE of %d: nothing said against it" % n)
	# v29: a HAND (a villager's request handed over in a session): one each a day, for all who play.
	around.progress = WorldProgress.new()
	around.progress.served.append(&"smith")
	for i: int in VillagerTalk.IDS.size():
		check_eq(RequestHint.refused(p, Main.request(NetProtocol.Op.HAND, i, 3), around)[0], VillagerTalk.WHY_SERVED if VillagerTalk.IDS[i] == &"smith" else "",
			"a HAND to %s" % VillagerTalk.IDS[i])
	around.progress.tales[Belfry.KEY] = Belfry.SIXTEEN + 1
	for id: StringName in VillagerTalk.IDS:
		check_eq(RequestHint.refused(p, Main.request(NetProtocol.Op.HAND, NetProtocol.hand_slot(id, true), 3), around)[0], Belfry.WHY_NONE if id == &"farmer" else "", "a share to %s" % id)
	around.progress = null
	var at_stone: NetProtocol.InputFrame = Main.request(NetProtocol.Op.HAND, VillagerTalk.IDS.find(&"smith"), 3)
	at_stone.thing = true
	check_eq(RequestHint.refused(p, at_stone, around)[0], VillageTales.hone_refusal(around.progress, p.inventory.selected_stack()), "his grindstone is another matter")
	var recipes: Array[Crafting.Recipe] = Crafting.recipes()
	for i: int in recipes.size():
		check_eq(RequestHint.refused(p, Main.craft_request(i), around)[0], Crafting.refusal(recipes[i], "archer", p.inventory), "recipe %s" % recipes[i].id)
	var sword: ItemStack = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE)
	for i: int in p.inventory.size():
		if p.inventory.stack_at(i) == null:
			p.inventory.slots[i] = sword.copy()
	d.drops[7] = WorldData.Drop.new(7, &"log", 1, ItemDB.Grade.NONE, here * Config.TILE + Vector2i(8, 8))
	check_eq(_hint(p, around, NetProtocol.Op.PICKUP, 0, here)[0], WorldItems.WHY_FULL, "a full bag")
	check(p.inventory.count_of(&"torch") == 3 and p.inventory.count_of(&"stone_wall") == 1 and d.drops.size() == 1
		and d.get_value(WorldData.Layer.PLACEABLE, here) == WorldData.PLACEABLE_NONE, "asking took and changed nothing")
	# Review (12-12), playtest2 dungeon1-3: a session guest who is no miner swinging at iron ore hears the iron line (the merchant sells some),
	# as offline; rock breaks (no line), bedrock is only too hard.
	var cave: WorldData = M._cave(Vector2i(10, 10), [Rect2i(3, 3, 4, 4)])
	cave.set_value(WorldData.Layer.ORE, Vector2i(2, 4), Walls.ORE_IRON)
	var digger: Player = Player.new()
	digger.setup(cave, "archer", M._feet(Vector2i(3, 4)))
	add_node(digger)
	digger.inventory.clear()
	digger.inventory.add(Mining.PICKAXE, 1)
	var down_here: RequestHint.Around = RequestHint.Around.new()
	down_here.party = [digger]
	check_eq(_hint(digger, down_here, NetProtocol.Op.USE, 0, Vector2i(2, 4), RigData.Anim.PICKAXE)[0], Mining.WHY_IRON,
		"a guest's pickaxe on iron: the iron line")
	check_eq(_hint(digger, down_here, NetProtocol.Op.USE, 0, Vector2i(3, 2), RigData.Anim.PICKAXE)[0], "", "on rock: it breaks")
	check_eq(_hint(digger, down_here, NetProtocol.Op.USE, 0, Vector2i(0, 4), RigData.Anim.PICKAXE)[0], Mining.WHY_TOO_HARD, "on bedrock: too hard")
	# The one before that wall is who he points at: his blow lands, and nothing is said of the wall.
	down_here.fight = Arena.new()
	down_here.fight.setup(cave, 1)
	down_here.fight.spawning = false
	digger.teleport(M._feet(Vector2i(4, 4)))
	down_here.fight.spawn_heretic(M._feet(Vector2i(3, 4)))
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT] as Array[Vector2]:
		var swing: NetProtocol.InputFrame = Main.request(NetProtocol.Op.USE, 0)
		swing.cell = Vector2i(2, 4)
		swing.anim = RigData.Anim.PICKAXE
		swing.aim = Combat.aim_code(way)
		check_eq(RequestHint.refused(digger, swing, down_here)[0], "" if way == Vector2.LEFT else Mining.WHY_IRON, "someone before the iron, aimed %s" % way)


func _hint(p: Player, around: RequestHint.Around, op: int, slot: int, cell: Vector2i, anim: int = -1) -> Array:
	var f: NetProtocol.InputFrame = Main.request(op, slot)
	f.cell = cell
	f.anim = anim
	return Array(RequestHint.refused(p, f, around))
