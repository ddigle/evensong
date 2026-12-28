class_name CharacterSave
extends RefCounted
## M13a (● game-concept §2 역할 R54, §12 "저장": a character lives on its player's own device apart from the worlds, several of them, any
## of them taken into any world, Terraria style; ● §2 the class is fixed, no swapping): one character as one small text (JSON) file a friend
## may open and change (● R54 "친구끼리라 손댄 파일을 막지는 않는다": no checksum, no signature; read() checks only what keeps a broken or
## hostile file from crashing the game or putting impossible things into a world: a known class, known items in counts their stacks allow,
## grades they can have, durability up to full, armour in the armour slot, numbers that are whole numbers). M13 review: a count past its
## stack's size and durability past full are cut to this build's (Result.fitted) rather than refused, so tuning an 임시값 does not lock a
## character out; the wire's sheet (NetProtocol.decode_sheet) stays strict.
##
## What belongs to the character (saved; README "M13a 캐릭터"): its class, the 24 inventory slots (the hotbar is the first 8) with each
## stack's grade and durability, the selected hotbar slot, the armour worn and its durability, its money (an item, ItemDB.MONEY), and
## what it has ever held (Inventory.seen: recipes unlock on it, ○ gameplay-design §3.5; M13 review: the world's collection does not read it,
## only what came into the inventory in that world, Inventory.gained, ● game-concept §4 "월드마다 독립"). Not saved, each with
## its reason in the README (R82: but its HP, "hp" below): stamina, down / dead (a character comes into a world up, at the altar: ● gameplay-design §5
## "부활 지점: 제단"), a buff or poison running, the class meter, zeal, the ward and the cooldowns (a fresh spawn's), where it stood and
## on which map (the world's altar), a carried altar (the world's: put back in the world file).
##
## File (README "M13a 파일 형식"), one JSON object, ASCII:
##   {"format": "evensong-character", "version": 2, "name": "<name>", "class": "<class>", "saved": "<date time>",
##    "selected": <0..7>, "slots": [<stack or null> x <= 24], "armor": <stack or null>, "seen": ["<item id>", ...],
##    "colors": {"hair": <preset>, "outfit": <preset>}}   (2-2, actors/body_colors.gd; missing = 0, the drawn colours; no version step)
##   optional "bag": {"world": "<world name>", "map": <map id>, "x": <tile>, "y": <tile>}  (playtest2 menus-1b: a dropped bag no respawn
##   named yet; written only then, a bad one is dropped; no version step)
##   optional "hp": <1..PLAYER_HP_MAX>  (R82 p2-base-q2: written only below full; missing or bad = full; no version step)
##   stack = {"item": "<id>", "count": <n>, "grade": "<none|common|fine>", "durability": <points: only for items that wear>}
## format-29 (version 2, docs/design/format.md; made piece by piece on one branch: more keys come with its later commits): a stack of an item
## that wears may have "rune": <1..15>, "element2": "<fire|ice|earth>", "tempered": <1..Config.HAMMER_KEEPS> (each written only when it has
## one; missing = none, and so is a written 0 for "rune" or "tempered", on any item; "element2" has no word for none: an empty or null one
## is refused; more tempered uses than the most are cut with a note, like durability past full). On an item that does not wear any of
## the three (other than a 0) is refused, as is a stack's "element" (the place of a first element: this build writes none). A version 1 file reads as before:
## it is a version 2 file without the new keys, and none of them is read from it (the builds that wrote version 1 ignored them, so a file that
## opened must not close). Every save writes version 2; a build before it refuses that with both numbers and leaves the file alone.
## A UTF-8 byte order mark in front is skipped (an editor may write one).
## A missing "grade" is the item's default, a missing "durability" full, a missing "selected" 0, fewer than 24 slots the rest empty;
## other keys are ignored (the game writes only its own keys when it saves). An unknown id in "seen" is skipped.

const FORMAT: String = "evensong-character"
## The file format's version (an older or newer file is refused with the numbers this build reads).
const VERSION: int = 2
## format-29: the oldest version read (1: no key of version 2 is read from it).
const VERSION_MIN: int = 1
## format-29: a stack's keys that came with version 2, and the place kept for a first element (refused when there).
const KEY_RUNE: String = "rune"
const KEY_ELEMENT2: String = "element2"
const KEY_TEMPERED: String = "tempered"
const KEY_ELEMENT: String = "element"


## One character as the game holds it between the file and a Player (a sheet: `Character` is the rig, actors/character.gd).
class Sheet:
	extends RefCounted
	var name: String = ""
	var class_id: String = ""
	## Config.INVENTORY_SLOTS stacks (null = empty).
	var stacks: Array[ItemStack] = []
	var selected: int = 0
	var armor: ItemStack = null
	var seen: Array[StringName] = []
	var saved_unix: int = 0
	## 2-2: the body's colours (BodyColors presets; 0 = the drawn colour).
	var hair: int = 0
	var outfit: int = 0
	## playtest2 menus-1b: the bag a death on leaving (or a quit while dead) dropped that no respawn has named yet: the world's name (a save
	## name: SaveStore.NAME_CHARS), the map and the tile ("" / -1 = none). Main names it once after the next load into that world.
	var bag_world: String = ""
	var bag_map: int = -1
	var bag_cell: Vector2i = Vector2i.ZERO
	## R82 (p2-base-q2, 사람이 정함 "체력만 저장값"): the HP it comes back with (hp_to_save; where it comes back stays the altar).
	var hp: int = Config.PLAYER_HP_MAX
	## R85 (사람이 정함): the dungeon it was left in (a world's name and Config.MAP_DUNGEON / MAP_DUNGEON2; "" and -1: the surface or none):
	## loaded into that world again it starts at that dungeon's arrival point (Main._resume_place), not at the altar.
	var place_world: String = ""
	var place_map: int = -1

	func _init() -> void:
		stacks.resize(Config.INVENTORY_SLOTS)

	## The money it carries (ItemDB.MONEY in its slots).
	func money() -> int:
		var n: int = 0
		for st: ItemStack in stacks:
			if st != null and st.id == ItemDB.MONEY:
				n += st.count
		return n

	func item_count() -> int:
		var n: int = 0
		for st: ItemStack in stacks:
			if st != null:
				n += 1
		return n

	## One line for the log and `--list-characters`.
	func describe() -> String:
		return "class=%s slots=%d money=%d armor=%s seen=%d" % [class_id, item_count(), money(),
			armor.id if armor != null else "none", seen.size()]

	## Puts this character's things into `inv` (its slots, selection, armour, what it has seen; nothing else of `inv` stays). M13b: what
	## it holds counts as seen too (a hand-edited file may hold an item its "seen" list leaves out; the host and a client then agree).
	func to_inventory(inv: Inventory) -> void:
		inv.load_state(stacks, selected)
		inv.armor = armor.copy() if armor != null else null
		inv.seen.clear()
		for id: StringName in seen:
			inv.seen[id] = true
		for st: ItemStack in stacks:
			if st != null:
				inv.seen[st.id] = true
		if armor != null:
			inv.seen[armor.id] = true
		inv.changed.emit()


## What read() gives: the character, or `error` (then character is null).
class Result:
	extends RefCounted
	var character: Sheet = null
	var error: String = ""
	## Which file it came from (load_from: the file, its .tmp or its .bak).
	var path: String = ""
	## Why the files tried before it did not read ("" = it was the first: the file itself).
	var skipped: String = ""
	## load_from stopped at this file, as WorldSave.Saved.stands (whole: a character file in its form, only with something this build does not
	## know, e.g. a newer build's item).
	var stands: bool = false
	## M13 review: what was fitted to this build (a count past its stack's size, durability past full: a tuned 임시값 or a hand edit); empty =
	## the file is exactly this build's. Main logs it; the write guard wants it empty.
	var fitted: PackedStringArray = []

	func ok() -> bool:
		return error.is_empty()


static func _refused(why: String) -> Result:
	var r: Result = Result.new()
	r.error = why
	return r


## Character `name` of class `class_id` holding what `inv` holds now (a copy).
## R82 (p2-base-q2): the HP a save keeps of vitals `v`: up, its HP; down or dead, what a respawn gives (Config.RESPAWN_HP: leaving down is
## a death, Config.LEAVE_WHILE_DOWN_DIES).
static func hp_to_save(v: Vitals) -> int:
	return clampi(v.hp, 1, Config.PLAYER_HP_MAX) if v.alive() else Config.RESPAWN_HP


static func from_inventory(name: String, class_id: String, inv: Inventory) -> Sheet:
	var c: Sheet = Sheet.new()
	c.name = name
	c.class_id = class_id
	for i: int in mini(inv.size(), Config.INVENTORY_SLOTS):
		var st: ItemStack = inv.stack_at(i)
		c.stacks[i] = st.copy() if st != null else null
	c.selected = inv.selected
	c.armor = inv.armor.copy() if inv.armor != null else null
	var ids: Array[StringName] = []
	ids.assign(inv.seen.keys())
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	c.seen = ids
	return c


static func _stack_json(st: ItemStack) -> Variant:
	if st == null:
		return null
	var d: Dictionary = {"item": String(st.id), "count": st.count, "grade": ItemDB.GRADE_NAMES[clampi(st.grade, 0,
		ItemDB.GRADE_NAMES.size() - 1)]}
	if st.max_durability() > 0:
		d["durability"] = clampi(st.durability, 0, st.max_durability())
		# format-29: what is cut into the piece and its tempered uses, each only when it has one.
		if st.rune > 0:
			d[KEY_RUNE] = clampi(st.rune, 1, ItemStack.RUNE_MAX)
		if not st.element2_name().is_empty():
			d[KEY_ELEMENT2] = String(st.element2_name())
		if st.tempered > 0:
			d[KEY_TEMPERED] = st.tempered_byte()
	return d


## The file of character `c` (the class comment's form), stamped with the time now.
static func encode(c: Sheet) -> PackedByteArray:
	var slots: Array = []
	for st: ItemStack in c.stacks:
		slots.append(_stack_json(st))
	var seen: Array = []
	for id: StringName in c.seen:
		seen.append(String(id))
	var root: Dictionary = {
		"format": FORMAT, "version": VERSION, "name": c.name, "class": c.class_id,
		"saved": Time.get_datetime_string_from_system(true), "selected": c.selected,
		"slots": slots, "armor": _stack_json(c.armor), "seen": seen, "colors": {"hair": c.hair, "outfit": c.outfit},
	}
	if not c.bag_world.is_empty() and c.bag_map >= 0:
		root["bag"] = {"world": c.bag_world, "map": c.bag_map, "x": c.bag_cell.x, "y": c.bag_cell.y}  # playtest2 menus-1b
	if c.hp < Config.PLAYER_HP_MAX:
		root["hp"] = clampi(c.hp, 1, Config.PLAYER_HP_MAX)  # R82 (p2-base-q2)
	if not c.place_world.is_empty() and c.place_map > Config.MAP_SURFACE:
		root["place"] = {"world": c.place_world, "map": c.place_map}  # R85
	return _ascii(JSON.stringify(root, "\t", false) + "\n").to_ascii_buffer()


## JSON text `text` with every character past ASCII as its \uXXXX escape (a Hangul name's: R83), which JSON reads back as itself.
static func _ascii(text: String) -> String:
	var out: String = ""
	for ch: String in text:
		var code: int = ch.unicode_at(0)
		out += ch if code < 0x80 else "\\u%04x" % code  # a name's characters are all below 0x10000 (SaveStore.name_refusal)
	return out


## Whether `v` is a whole number (JSON numbers come as floats) within lo..hi.
static func _whole(v: Variant, lo: int, hi: int) -> bool:
	if typeof(v) == TYPE_INT:
		var i: int = v
		return i >= lo and i <= hi
	if typeof(v) != TYPE_FLOAT:
		return false
	var f: float = v
	return is_finite(f) and f == floorf(f) and f >= lo and f <= hi


static func _int(v: Variant) -> int:
	if typeof(v) == TYPE_INT:
		var i: int = v
		return i
	var f: float = v
	return int(f)


## The most a count or durability in a file may say before it is fitted (a whole number above this is refused as no number at all).
const FIT_MAX: int = 1 << 30


## [the stack in JSON value `v` (null = an empty slot), why it is none ("" = fine)]. M13 review: a count past its stack's size and durability
## past full are cut to this build's (noted in `fitted`: a tuned 임시값 must not lock the character out, and a hand edit cannot put more into
## a world than a stack holds); a count below 1, a negative or broken number stays a refusal. format-29: `version` is the file's: from 2 on the
## stack's "rune", "element2" and "tempered" are read (_read_marks) and "element" refused.
static func _read_stack(v: Variant, where: String, fitted: PackedStringArray, version: int = VERSION) -> Array:
	if v == null:
		return [null, ""]
	if typeof(v) != TYPE_DICTIONARY:
		return [null, "%s is not a stack" % where]
	var d: Dictionary = v
	var item_v: Variant = d.get("item", null)
	if typeof(item_v) != TYPE_STRING:
		return [null, "%s has no item id" % where]
	var item_s: String = item_v
	var id: StringName = StringName(item_s)
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	if def == null:
		return [null, "%s: unknown item '%s'" % [where, item_s]]
	var count_v: Variant = d.get("count", null)
	if not _whole(count_v, 1, FIT_MAX):
		return [null, "%s: %s count must be a whole number 1..%d" % [where, item_s, def.stack_max]]
	var count: int = _int(count_v)
	if count > def.stack_max:
		fitted.append("%s: %s count %d cut to its stack's %d" % [where, item_s, count, def.stack_max])
		count = def.stack_max
	var grade: int = ItemDB.normalize_grade(id)
	if d.has("grade"):
		var grade_v: Variant = d["grade"]
		var grade_s: String = grade_v if typeof(grade_v) == TYPE_STRING else ""
		grade = ItemDB.grade_from_name(grade_s)
		if not ItemDB.valid_grade(id, grade):
			return [null, "%s: %s cannot have grade '%s'" % [where, item_s, grade_s]]
	var st: ItemStack = ItemStack.new(id, count, grade)
	if def.durability > 0:
		st.durability = def.durability
		if d.has("durability"):
			if not _whole(d["durability"], 0, FIT_MAX):
				return [null, "%s: %s durability must be a whole number 0..%d" % [where, item_s, def.durability]]
			st.durability = _int(d["durability"])
			if st.durability > def.durability:
				fitted.append("%s: %s durability %d cut to full (%d)" % [where, item_s, st.durability, def.durability])
				st.durability = def.durability
	if version >= 2:
		var marks_why: String = _read_marks(d, st, "%s: %s" % [where, item_s], fitted)
		if not marks_why.is_empty():
			return [null, marks_why]
	return [st, ""]


## format-29: the version 2 keys of stack `d` into `st` (`what`: its slot and item, for the words). Returns "" or why the stack is none: a
## rune that is no whole number 0..15, a second element that is none of Element.ALL, tempered uses that are no whole number from 0, any of
## them (not 0) on an item that does not wear, an "element" key. More tempered uses than Config.HAMMER_KEEPS are cut, noted in `fitted`.
static func _read_marks(d: Dictionary, st: ItemStack, what: String, fitted: PackedStringArray) -> String:
	if d.has(KEY_ELEMENT):
		return "%s has \"%s\", which this game does not read (an element is part of the item's id)" % [what, KEY_ELEMENT]
	if d.has(KEY_RUNE):
		if not _whole(d[KEY_RUNE], 0, ItemStack.RUNE_MAX):
			return "%s rune must be a whole number 0..%d" % [what, ItemStack.RUNE_MAX]
		st.rune = _int(d[KEY_RUNE])
	if d.has(KEY_ELEMENT2):
		var element_v: Variant = d[KEY_ELEMENT2]
		var at: int = Element.ALL.find(StringName(str(element_v))) if typeof(element_v) == TYPE_STRING else -1
		if at < 0:
			return "%s element2 must be one of %s" % [what, ", ".join(Element.ALL)]
		st.element2 = at + 1
	if d.has(KEY_TEMPERED):
		if not _whole(d[KEY_TEMPERED], 0, FIT_MAX):
			return "%s tempered must be a whole number 0..%d" % [what, Config.HAMMER_KEEPS]
		st.tempered = _int(d[KEY_TEMPERED])
	if st.max_durability() <= 0 and st.marked():
		st.rune = 0
		st.element2 = 0
		st.tempered = 0
		return "%s does not wear: it has no rune, no second element and no tempered uses" % what
	if st.tempered > Config.HAMMER_KEEPS:
		fitted.append("%s tempered %d cut to the most (%d)" % [what, st.tempered, Config.HAMMER_KEEPS])
		st.tempered = Config.HAMMER_KEEPS
	return ""


## Whether `bytes` are a whole character file, whatever its version and what it holds (a cut-off one is no JSON).
static func is_whole(bytes: PackedByteArray) -> bool:
	var root: Dictionary = {}
	return _read_root(bytes, root).is_empty()


## The JSON object of character file `bytes` into `root`. Returns "" or why it is none.
static func _read_root(bytes: PackedByteArray, root: Dictionary) -> String:
	if bytes.is_empty() or bytes.size() > Config.CHARACTER_FILE_MAX_BYTES:
		return "empty or larger than %d bytes" % Config.CHARACTER_FILE_MAX_BYTES
	if bytes.size() >= 3 and bytes[0] == 0xEF and bytes[1] == 0xBB and bytes[2] == 0xBF:
		bytes = bytes.slice(3)  # a UTF-8 mark an editor put in front (Notepad's "UTF-8 with BOM"): the text after it is what counts
	for b: int in bytes:
		if (b < 0x20 and b != 0x09 and b != 0x0a and b != 0x0d) or b > 0x7e:
			return "not plain ASCII text (byte %d)" % b
	var json: JSON = JSON.new()
	if json.parse(bytes.get_string_from_ascii()) != OK:
		return "not JSON (line %d: %s)" % [json.get_error_line(), json.get_error_message()]
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return "not a JSON object"
	var object: Dictionary = parsed
	root.assign(object)
	var format_v: Variant = root.get("format", null)
	if typeof(format_v) != TYPE_STRING or str(format_v) != FORMAT:
		return "not a character file (format is not '%s')" % FORMAT
	return ""


## Character file `bytes` without the place and the bag it has in world `world`, all else as it is written there (another build's words too);
## empty: it has none there, or it is no character file.
static func without_world(bytes: PackedByteArray, world: String) -> PackedByteArray:
	var root: Dictionary = {}
	if not _read_root(bytes, root).is_empty():
		return PackedByteArray()
	var had: int = root.size()
	for key: String in ["place", "bag"]:
		var v: Variant = root.get(key, null)
		if typeof(v) == TYPE_DICTIONARY:
			var d: Dictionary = v
			if str(d.get("world", "")) == world:
				root.erase(key)
	if root.size() == had:
		return PackedByteArray()
	return _ascii(JSON.stringify(_ints(root), "\t", false) + "\n").to_ascii_buffer()


## Parsed JSON `v` with its whole numbers whole again (JSON reads every number as a float).
static func _ints(v: Variant) -> Variant:
	if _whole(v, -FIT_MAX, FIT_MAX):
		return _int(v)
	if typeof(v) == TYPE_ARRAY:
		var list: Array = v
		return list.map(_ints)
	if typeof(v) == TYPE_DICTIONARY:
		var from: Dictionary = v
		var out: Dictionary = {}
		for k: Variant in from:
			out[k] = _ints(from[k])
		return out
	return v


## The character in file bytes `bytes`, or a Result with `error` (the class comment's checks).
static func read(bytes: PackedByteArray) -> Result:
	var root: Dictionary = {}
	var not_one: String = _read_root(bytes, root)
	if not not_one.is_empty():
		return _refused(not_one)
	var version_v: Variant = root.get("version", null)
	if not _whole(version_v, 0, 1 << 30):
		return _refused("no version")
	var version: int = _int(version_v)
	if version < VERSION_MIN or version > VERSION:
		return _refused("character file version %d, this game reads %d to %d" % [version, VERSION_MIN, VERSION])
	var c: Sheet = Sheet.new()
	var fitted: PackedStringArray = []
	var class_v: Variant = root.get("class", null)
	if typeof(class_v) != TYPE_STRING or not Config.CLASSES.has(str(class_v)):
		return _refused("class must be one of %s" % ", ".join(Config.CLASSES))
	c.class_id = str(class_v)
	var name_v: Variant = root.get("name", "")
	c.name = str(name_v) if typeof(name_v) == TYPE_STRING else ""
	var selected_v: Variant = root.get("selected", 0)
	if not _whole(selected_v, 0, Config.HOTBAR_SLOTS - 1):
		return _refused("selected must be 0..%d" % (Config.HOTBAR_SLOTS - 1))
	c.selected = _int(selected_v)
	if not root.has("slots"):
		return _refused("no slots")  # one wrong letter in the word opened the character with an empty bag, and the next save made it so for good
	var slots_v: Variant = root.get("slots", [])
	if typeof(slots_v) != TYPE_ARRAY:
		return _refused("slots is not a list")
	var slots: Array = slots_v
	if slots.size() > Config.INVENTORY_SLOTS:
		return _refused("%d slots, at most %d" % [slots.size(), Config.INVENTORY_SLOTS])
	for i: int in slots.size():
		var got: Array = _read_stack(slots[i], "slot %d" % (i + 1), fitted, version)
		var why: String = got[1]
		if not why.is_empty():
			return _refused(why)
		c.stacks[i] = got[0]
	var armor_got: Array = _read_stack(root.get("armor", null), "armor", fitted, version)
	var armor_why: String = armor_got[1]
	if not armor_why.is_empty():
		return _refused(armor_why)
	var armor: ItemStack = armor_got[0]
	if armor != null and (not Gear.is_armor(armor.id) or armor.count != 1):
		return _refused("armor holds %s, which is no armour" % armor.id)
	c.armor = armor
	var seen_v: Variant = root.get("seen", [])
	if typeof(seen_v) != TYPE_ARRAY:
		return _refused("seen is not a list")
	var seen: Array = seen_v
	if seen.size() > 4 * ItemDB.count():
		return _refused("seen has %d entries" % seen.size())
	for v: Variant in seen:
		if typeof(v) == TYPE_STRING and ItemDB.has(StringName(str(v))) and not c.seen.has(StringName(str(v))):
			c.seen.append(StringName(str(v)))
	var colors_v: Variant = root.get("colors", {})
	if typeof(colors_v) == TYPE_DICTIONARY:
		var colors: Dictionary = colors_v
		c.hair = _color_index(colors.get("hair", 0), BodyColors.HAIR_PRESETS.size(), "hair", fitted)
		c.outfit = _color_index(colors.get("outfit", 0), BodyColors.OUTFIT_PRESETS.size(), "outfit", fitted)
	if _whole(root.get("hp", null), 1, Config.PLAYER_HP_MAX):
		c.hp = _int(root["hp"])  # R82 (p2-base-q2): a bad one is full HP, never a refusal
	var bag_v: Variant = root.get("bag", null)  # playtest2 menus-1b: only a note, so a bad one is dropped, never a refusal
	if typeof(bag_v) == TYPE_DICTIONARY:
		var bag: Dictionary = bag_v
		var world_v: Variant = bag.get("world", "")
		if typeof(world_v) == TYPE_STRING and SaveStore.name_refusal(str(world_v)).is_empty() \
				and _whole(bag.get("map", null), 0, Config.MAP_NAMES.size() - 1) and _whole(bag.get("x", null), 0, 1 << 16) \
				and _whole(bag.get("y", null), 0, 1 << 16):
			c.bag_world = str(world_v)
			c.bag_map = _int(bag["map"])
			c.bag_cell = Vector2i(_int(bag["x"]), _int(bag["y"]))
	var place_v: Variant = root.get("place", null)  # R85: a bad one is the altar, never a refusal
	if typeof(place_v) == TYPE_DICTIONARY:
		var place: Dictionary = place_v
		var pworld_v: Variant = place.get("world", "")
		if typeof(pworld_v) == TYPE_STRING and SaveStore.name_refusal(str(pworld_v)).is_empty() \
				and _whole(place.get("map", null), Config.MAP_SURFACE + 1, Config.MAP_NAMES.size() - 1):
			c.place_world = str(pworld_v)
			c.place_map = _int(place["map"])
	var r: Result = Result.new()
	r.character = c
	r.fitted = fitted
	return r


## 2-2: a "colors" entry: a preset index, or 0 (the drawn colour) with a note when it is not one (a look never locks a character out).
static func _color_index(v: Variant, count: int, what: String, fitted: PackedStringArray) -> int:
	if _whole(v, 0, count - 1):
		return _int(v)
	fitted.append("colors %s %s is no preset (0..%d): the drawn colour" % [what, str(v), count - 1])
	return 0


## The character in file `path` and, when it does not read, the next of SaveStore.candidates (its .bak, its .tmp): the first that reads,
## with `path` set to that file; else a Result with every file's refusal. A missing file: error "missing". A whole file that only this build
## does not read, or one that cannot be opened now, is not passed over (Result.stands).
static func load_from(path: String) -> Result:
	var tried: PackedStringArray = []
	for p: String in SaveStore.candidates(path):
		var bytes: PackedByteArray = SaveStore.read_bytes(p, Config.CHARACTER_FILE_MAX_BYTES)
		var r: Result = read(bytes)
		if r.ok():
			r.path = p
			r.skipped = "; ".join(tried)
			return r
		var held: bool = bytes.is_empty() and SaveStore.held(p)
		tried.append("%s: %s" % [p.get_file(), r.error if not held else "cannot be opened now"])
		if held or is_whole(bytes):
			r = _refused("; ".join(tried))
			r.stands = true
			return r
	return _refused("missing" if tried.is_empty() else "; ".join(tried))
