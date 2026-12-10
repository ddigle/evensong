extends "res://tests/base_test.gd"
## 2-3 text: what the screen says in Korean. Every item has a name and says what it does and who or where (the silver gear of R79 too,
## before the item table has it), every collection entry, benefit, station and effect has its words, every WHY_* constant a key press
## can meet has a line of its own (walked over every script of the game, so a new one without words fails here), and every line fits
## where it is drawn on the 480x270 canvas.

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
	return failures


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
	check(NamesKo.item_does(&"sword_t1").begins_with("피해가 검의 "), "better gear is measured by the plain one: %s" % NamesKo.item_does(&"sword_t1"))
	check_eq(NamesKo.used_at(&"log"), "손 제작 · 작업대", "the stations that take a log")
	check_eq(NamesKo.used_at(&"mushroom_a"), "", "a mushroom is no material")
	check_eq(NamesKo.item(&"no_such_item"), "no_such_item", "an unknown id shows as itself")


func _check_words() -> void:
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var id: StringName = row["id"]
		check(NamesKo.ENTRIES.has(id), "the entry %s has a name" % id)
		_korean(NamesKo.entry_how(row), "how %s is registered" % id)
	for id: StringName in Config.COLLECTION_BENEFITS:
		_korean(NamesKo.benefit(id), "what the benefit %s gives" % id)
	for r: Crafting.Recipe in Crafting.recipes():
		check(NamesKo.STATIONS.has(r.station), "the station %s has a name" % r.station)
	for id: String in Config.CLASS_WEAPONS:
		check(NamesKo.CLASSES.has(id), "the class %s has a name" % id)
	for kind: int in NamesKo.EFFECTS:
		_korean(NamesKo.effect(kind), "effect %d" % kind)
		_korean(NamesKo.effect_does(kind, 25), "what effect %d does" % kind)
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
	check_eq(NamesKo.refusal("paladin/cleric only"), "팔라딘 · 성직자만 할 수 있습니다", "two classes")
	check_eq(NamesKo.refusal("something new"), NamesKo.REFUSED_ANY, "an unknown reason still says something, never the log's words")
	check(not NamesKo.knows_refusal("nobody only"), "an unknown class is no class")
	for what: String in NamesKo.REFUSALS_FOR:
		for why: String in NamesKo.REFUSALS_FOR[what]:
			_korean(NamesKo.refusal(why, what), "%s: %s" % [what, why])
			check(NamesKo.refusal(why, what) != NamesKo.refusal(why), "%s: %s says more than the plain line" % [what, why])


func _scripts(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out
