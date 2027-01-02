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
## format-29 (version 2, docs/design/format.md): a stack of an item
## that wears may have "rune": <1..15>, "element2": "<fire|ice|earth>", "stone": <1..3> (a rune stone, RuneStone), "tempered": <1..Config.HAMMER_KEEPS> (each written only when it has
## one; missing = none, and so is a written 0 for "rune" or "tempered", on any item; "element2" has no word for none: an empty or null one
## is refused; more tempered uses than the most are cut with a note, like durability past full). On an item that does not wear any of
## the three (other than a 0) is refused, as is a stack's "element" (the place of a first element: this build writes none). A version 1 file reads as before:
## it is a version 2 file without the new keys, and none of them is read from it (the builds that wrote version 1 ignored them, so a file that
## opened must not close). Every save writes version 2; a build before it refuses that with both numbers and leaves the file alone.
## format-29, the keys that came with version 2 beside a stack's (none is read from a version 1 file):
##   "worn": {"hat": <stack or null>, "gloves": .., "bottom": .., "shoes": .., "cloak": ..}  (the five parts beside "armor", which is the
##   top: Gear.PARTS. A missing part, a missing or a null "worn" is nothing worn. A piece that is not of its part, a part this game has not
##   and a "worn" that is neither are refused. This build has items of the first of the five, the hats.)
##   "hide_hat": <true|false>  (the hat is worn and not shown; anything else is false with a note)
##   "gifts": ["<name>", ...]  (the once-only gifts it has had, by name: this build's is "hat", give_hat. The names are kept
##   as written, in the file's order, a second mention of one left out; a name is 1..GIFT_NAME_MAX of a-z 0-9 _ and there are at most
##   GIFTS_MAX: anything else is refused, since a gift forgotten is a gift given twice)
##   optional "pinned": "<recipe id>"  (the recipe kept on the screen, Hud.pinned; written only while there is one. One this build does
##   not know, or its class may not keep, is dropped with a note, never a refusal)
##   optional "stays": ["<item id>", ...]  (what is to stay in the bag when the chest's key puts its like away, ChestPanel.stays; written only while
##   there is one. Added after version 2 was fixed, so the number is the same: a build without it carries the key as it is. A name this
##   build has no item for is kept and written back, without a note; what cannot be an item's name is left out with one, never a refusal)
##   optional "deeds": {"names": ["<vow>", ...], "taken": {"vow": "<vow>", "world": "<world name>", "begun": <true|false>},
##   "days": n, "today": {"world": "<world name>", "day": n}, "afresh": {"world": "<world name>"}, "fewest": n}  (Vow: the deeds
##   his silver weapon goes by, the last one shown, and the one a boss was called back with; the vows of the day done in all, and where and on which day the last; the world he
##   began in with empty hands, and the fewest days that ever took him, 1 up; written only when there is something. A name this
##   build has no vow for is kept and written back; what cannot be a name is left out with a note, never a refusal. Added like "stays")
##   optional "suit": {"world": "<world name>", "map": n, "x": n, "y": n, "at": {"weapon": ["<item id>", <chest slot>], "<part>": [...]}}  (Suit: the
##   chest the player's other set lies in and what of it in which slot, "" where nothing was worn; written only while there is one. The chest is asked
##   whether it still has it: a build that only carried the key may have changed what lies there. What does not read is left out with a note, never a
##   refusal. Added like "stays")
##   optional "loadout": [{"<item id>": [n, <hotbar slot, -1: none>], ...}, ...]  (Loadout: what of the things that are used up he had on him the last times
##   he went down into a dungeon, the last one first; written only while there is one. What does not read is left out with a note, never a refusal; a name
##   this build has no item for is kept. Added like "stays")
##   optional "gleams": ["<vow>", ...]  (Vow.gleams: the names of "deeds" he had silver put into at the anvil; written only while there is one. Beside "deeds" and not in it:
##   a build without the key carries it, but writes "deeds" anew. A name this build has none for is kept. What cannot be a name is left out with a note, never a refusal)
##   optional "talents": {"<kind>": n, ...}  (Talents: how many elites of each kind of the second dungeon he felled, 1 up; written only once there is one. A kind
##   this build does not know is kept; what does not read is left out with a note, never a refusal. Added like "stays". What is cut into a piece is its "rune")
## A UTF-8 byte order mark in front is skipped (an editor may write one).
## A missing "grade" is the item's default, a missing "durability" full, a missing "selected" 0, fewer than 24 slots the rest empty.
## An unknown id in "seen" is skipped.
## format-29, the keys this build has no word for (not in KEYS: a later build's, docs/design/format.md "캐릭터 저장 2"): kept as they are
## read and written back after its own (Sheet.kept, _kept_of), whatever the file's version, so that a key added after the format was
## frozen is not lost when its file goes through this build. Together they are at most KEPT_MAX_BYTES of text, each value one this
## build's file holds as it is; otherwise, as before version 2, none is kept, with a note. Whoever adds such a key builds it knowing that it may have gone through a
## build that only carried it (it does not point at anything that build may change, such as a bag slot's number).

const FORMAT: String = "evensong-character"
## The file format's version (an older or newer file is refused with the numbers this build reads).
const VERSION: int = 2
## format-29: the oldest version read (1: no key of version 2 is read from it).
const VERSION_MIN: int = 1
## format-29: a stack's keys that came with version 2, and the place kept for a first element (refused when there).
const KEY_RUNE: String = "rune"
const KEY_ELEMENT2: String = "element2"
const KEY_TEMPERED: String = "tempered"
const KEY_STONE: String = "stone"
const KEY_ELEMENT: String = "element"
## format-29: the keys of the file's object this build reads or writes. Any other is kept and written back (Sheet.kept).
const KEYS: PackedStringArray = ["format", "version", "name", "class", "saved", "selected", "slots", "armor", "seen", "colors", "bag", "hp",
	"place", "worn", "hide_hat", "pinned", "gifts", "stays", "deeds", "suit", "loadout", "talents", "gleams"]
## format-29: the most text (JSON on one line, ASCII) the kept keys may be together. PROVISIONAL (docs/design/format.md: a record per
## boss and a mark per bag slot are a few hundred bytes; the file's own most is about 10 KB of Config.CHARACTER_FILE_MAX_BYTES).
const KEPT_MAX_BYTES: int = 8192
## format-29: the most gifts a file names and the longest name. PROVISIONAL (the hat is the only one yet).
const GIFTS_MAX: int = 64
## The most names in "stays". PROVISIONAL (there are at most 254 items: docs/design/format.md).
const STAYS_MAX: int = 256
const HAT_GIFT: String = "hat"
const GIFT_NAME_MAX: int = 32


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
	## format-29: what is worn on the five parts beside the top (Inventory.worn: hat, gloves, bottom, shoes, cloak; null = nothing).
	var worn: Array[ItemStack] = [null, null, null, null, null]
	## format-29: the hat is worn and not shown.
	var hide_hat: bool = false
	## format-29: the recipe kept on the screen (Hud.pinned; &"" = none). The screen's, not the inventory's: Main carries it.
	var pinned: StringName = &""
	## What is to stay in the bag (ChestPanel.stays), by item name, as marked. The screen's too.
	var stays: Array[StringName] = []
	## The set of gear he last put into a chest (the screen's too, ChestPanel.suit).
	var suit: Suit = Suit.new()
	## What he takes along into a dungeon (the screen's too, ChestPanel.loadout).
	var loadout: Loadout = Loadout.new()
	## The deeds of his silver weapon, and the vow he is under (Main's).
	var vow: Vow = Vow.new()
	## The elites he felled for his talents (Main's).
	var talents: Talents = Talents.new()
	## format-29: the once-only gifts it has had, by name, as the file wrote them (give_hat).
	var gifts: PackedStringArray = []
	## format-29: the file's keys this build has no word for, as they were read (written back after its own: encode).
	var kept: Dictionary = {}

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
	## format-29: the other five parts and the hidden hat too.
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
		for i: int in inv.worn.size():
			inv.worn[i] = worn[i].copy() if i < worn.size() and worn[i] != null else null
			if inv.worn[i] != null:
				inv.seen[inv.worn[i].id] = true
		inv.hide_hat = hide_hat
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


## The hats came after the armours and took over a part of what they gave (docs/design/gear.md 1): a character's file from before them is given,
## once, the hat that goes with the best armour it wears or carries (Config.HAT_OF), on. "gifts" holds that it was, also when there was no armour
## to go by. Main gives it where it has read the file. Returns the hat (&"": none).
static func give_hat(c: Sheet) -> StringName:
	if c.gifts.has(HAT_GIFT) or c.gifts.size() >= GIFTS_MAX:
		return &""
	c.gifts.append(HAT_GIFT)
	var best: StringName = &""
	for s: ItemStack in [c.armor] + c.stacks:
		var hat: StringName = Config.HAT_OF.get(Element.plain(s.id), &"") if s != null else &""
		if not hat.is_empty() and (best.is_empty() or Config.ARMOR_DEFENCE[hat] > Config.ARMOR_DEFENCE[best]):
			best = hat
	if best.is_empty() or c.worn[Gear.PART_HAT - 1] != null:
		return &""
	c.worn[Gear.PART_HAT - 1] = ItemStack.new(best, 1, ItemDB.Grade.NONE)
	return best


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
	for i: int in c.worn.size():
		c.worn[i] = inv.worn[i].copy() if i < inv.worn.size() and inv.worn[i] != null else null  # format-29
	c.hide_hat = inv.hide_hat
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
		if st.stone > 0:
			d[KEY_STONE] = clampi(st.stone, 1, ItemStack.STONE_MAX)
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
	var worn: Dictionary = {}
	for i: int in Gear.PARTS.size() - 1:
		worn[String(Gear.PARTS[i + 1])] = _stack_json(c.worn[i] if i < c.worn.size() else null)  # format-29
	var root: Dictionary = {
		"format": FORMAT, "version": VERSION, "name": c.name, "class": c.class_id,
		"saved": Time.get_datetime_string_from_system(true), "selected": c.selected,
		"slots": slots, "armor": _stack_json(c.armor), "worn": worn, "hide_hat": c.hide_hat, "seen": seen,
		"colors": {"hair": c.hair, "outfit": c.outfit}, "gifts": Array(c.gifts),
	}
	if not c.pinned.is_empty():
		root["pinned"] = String(c.pinned)  # format-29
	if not c.stays.is_empty():
		root["stays"] = c.stays.slice(0, STAYS_MAX).map(func(id: StringName) -> String: return String(id))
	if not c.suit.is_empty() and not c.suit.world.is_empty():
		var at: Dictionary = {}
		for place: int in c.suit.ids:
			at[String(Suit.place_name(place))] = [String(c.suit.ids[place]), c.suit.slots[place]]
		root["suit"] = {"world": c.suit.world, "map": c.suit.map, "x": c.suit.cell.x, "y": c.suit.cell.y, "at": at}
	if not c.loadout.trips.is_empty():
		root["loadout"] = c.loadout.trips.map(func(trip: Dictionary) -> Dictionary:
			var out: Dictionary = {}
			for id: StringName in trip:
				var had: Vector2i = trip[id]
				out[String(id)] = [had.x, had.y]
			return out)
	var deeds: Dictionary = {}
	if not c.vow.names.is_empty():
		deeds["names"] = c.vow.names.map(func(id: StringName) -> String: return String(id))
	if not c.vow.taken.is_empty() and not c.vow.world.is_empty():
		deeds["taken"] = {"vow": String(c.vow.taken), "world": c.vow.world, "begun": c.vow.begun}
	if c.vow.days > 0:
		deeds["days"] = c.vow.days
	if not c.vow.day_world.is_empty():
		deeds["today"] = {"world": c.vow.day_world, "day": c.vow.day_done}
	if not c.vow.afresh.is_empty():
		deeds["afresh"] = {"world": c.vow.afresh}
	if c.vow.fewest > 0:
		deeds["fewest"] = c.vow.fewest
	if not deeds.is_empty():
		root["deeds"] = deeds
	if not c.vow.gleams.is_empty():
		root["gleams"] = c.vow.gleams.map(func(id: StringName) -> String: return String(id))
	if not c.talents.felled.is_empty():
		var felled: Dictionary = {}
		for kind: StringName in c.talents.felled:
			felled[String(kind)] = c.talents.felled[kind]
		root["talents"] = felled
	if not c.bag_world.is_empty() and c.bag_map >= 0:
		root["bag"] = {"world": c.bag_world, "map": c.bag_map, "x": c.bag_cell.x, "y": c.bag_cell.y}  # playtest2 menus-1b
	if c.hp < Config.PLAYER_HP_MAX:
		root["hp"] = clampi(c.hp, 1, Config.PLAYER_HP_MAX)  # R82 (p2-base-q2)
	if not c.place_world.is_empty() and c.place_map > Config.MAP_SURFACE:
		root["place"] = {"world": c.place_world, "map": c.place_map}  # R85
	for key: Variant in c.kept:
		if not KEYS.has(str(key)):
			root[key] = c.kept[key]  # format-29: a later build's keys, after this build's own (never one of its own names, written here or not)
	return _ascii(JSON.stringify(root, "\t", false) + "\n").to_ascii_buffer()


## JSON text `text` with every character past ASCII as its \uXXXX escape (a Hangul name's: R83), which JSON reads back as itself.
## format-29: one past U+FFFF as the two escapes JSON has for it (a name has none, SaveStore.name_refusal; a later build's key may: _kept_of).
static func _ascii(text: String) -> String:
	var out: String = ""
	for ch: String in text:
		var code: int = ch.unicode_at(0)
		if code >= 0x10000:
			out += "\\u%04x\\u%04x" % [0xd800 + ((code - 0x10000) >> 10), 0xdc00 + ((code - 0x10000) & 0x3ff)]
		else:
			out += ch if code < 0x80 else "\\u%04x" % code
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
	if d.has(KEY_STONE):
		if not _whole(d[KEY_STONE], 0, ItemStack.STONE_MAX):
			return "%s stone must be a whole number 0..%d" % [what, ItemStack.STONE_MAX]
		st.stone = _int(d[KEY_STONE])
	if d.has(KEY_TEMPERED):
		if not _whole(d[KEY_TEMPERED], 0, FIT_MAX):
			return "%s tempered must be a whole number 0..%d" % [what, Config.HAMMER_KEEPS]
		st.tempered = _int(d[KEY_TEMPERED])
	if st.max_durability() <= 0 and st.marked():
		st.rune = 0
		st.element2 = 0
		st.stone = 0
		st.tempered = 0
		return "%s does not wear: it has no rune, no second element, no rune stone and no tempered uses" % what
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


## Character file `bytes` without the place and the bag it has in world `world`, the vow taken there and the day's last kept there (Vow), all else as it is written there (another build's words too);
## empty: it has none there, or it is no character file.
static func without_world(bytes: PackedByteArray, world: String) -> PackedByteArray:
	var root: Dictionary = {}
	if not _read_root(bytes, root).is_empty():
		return PackedByteArray()
	var deeds: Dictionary = root["deeds"] if typeof(root.get("deeds")) == TYPE_DICTIONARY else {}
	var had: bool = _erase_of(root, "place", world)
	had = _erase_of(root, "bag", world) or had
	var held: bool = _erase_of(deeds, "taken", world)
	held = _erase_of(deeds, "afresh", world) or held
	if _erase_of(deeds, "today", world) or held:
		had = true
		if deeds.is_empty():
			root.erase("deeds")
	if not had:
		return PackedByteArray()
	return _ascii(JSON.stringify(_ints(root), "\t", false) + "\n").to_ascii_buffer()


## Takes `key` out of `from` when it is of world `world`; whether it was.
static func _erase_of(from: Dictionary, key: String, world: String) -> bool:
	var v: Dictionary = from[key] if typeof(from.get(key)) == TYPE_DICTIONARY else {}
	return str(v.get("world", "")) == world and from.erase(key)


## The largest whole number a JSON number holds exactly (2^53).
const WHOLE_MAX: int = 1 << 53


## Parsed JSON `v` with its whole numbers whole again (JSON reads every number as a float). format-29: up to WHOLE_MAX (it was FIT_MAX: a
## later build's number past that, a tick count, came back with ".0" behind it).
static func _ints(v: Variant) -> Variant:
	if _whole(v, -WHOLE_MAX, WHOLE_MAX):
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


## format-29: the keys of file object `root` this build has no word for (not in KEYS), to be written back as they are (Sheet.kept): all of
## them, or none with a note in `fitted` when together they are more than KEPT_MAX_BYTES of text (or half a file as it is written), or would not read back from a file as
## the values they are (a control character in a string, which _read_root refuses; a number of more digits than JSON.stringify writes).
static func _kept_of(root: Dictionary, fitted: PackedStringArray) -> Dictionary:
	var kept: Dictionary = {}
	for key: Variant in root:
		if not KEYS.has(str(key)):
			kept[key] = _ints(root[key])
	if kept.is_empty():
		return kept
	var text: String = _ascii(JSON.stringify(kept, "", false))
	var json: JSON = JSON.new()
	# the file is written with tabs: lists deep inside lists grow by them, and a file over CHARACTER_FILE_MAX_BYTES is never written
	var plain: bool = text.length() <= KEPT_MAX_BYTES and _ascii(JSON.stringify(kept, "\t", false)).length() <= Config.CHARACTER_FILE_MAX_BYTES / 2
	for i: int in text.length() if plain else 0:
		plain = plain and text.unicode_at(i) >= 0x20 and text.unicode_at(i) <= 0x7e
	if plain and json.parse(text) == OK and typeof(json.data) == TYPE_DICTIONARY:
		var back: Dictionary = _ints(json.data)
		if back == kept:  # value for value, the lists and objects inside them too
			return kept
	var names: PackedStringArray = []
	for key: Variant in kept:
		names.append(str(key).left(GIFT_NAME_MAX))
	fitted.append("%d keys this game does not know (%s) are not kept: more than %d bytes together, or a value this game's file cannot hold as it is" % [
		kept.size(), ", ".join(names).left(120), KEPT_MAX_BYTES])
	return {}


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
	var top_why: String = Gear.worn_refusal(armor, Gear.PART_TOP)  # format-29: and "armor" is the top (no build that wrote version 1 had another part)
	if not top_why.is_empty():
		return _refused(top_why)
	c.armor = armor
	if version >= 2:
		var v2_why: String = _read_v2(root, c, fitted)
		if not v2_why.is_empty():
			return _refused(v2_why)
	c.kept = _kept_of(root, fitted)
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


## format-29: the keys of version 2 beside a stack's ("worn", "hide_hat", "pinned", "gifts": the class comment) from `root` into `c`
## (its class is read already). Returns "" or why the file is none.
static func _read_v2(root: Dictionary, c: Sheet, fitted: PackedStringArray) -> String:
	var worn_v: Variant = root.get("worn", null)
	if worn_v != null and typeof(worn_v) != TYPE_DICTIONARY:
		return "worn is not an object"
	var worn: Dictionary = worn_v if worn_v != null else {}
	for key: Variant in worn:
		var part: int = Gear.PARTS.find(StringName(str(key)))
		if part < Gear.PART_HAT:
			return "worn has a part '%s', which this game has not (the top is \"armor\")" % str(key).left(GIFT_NAME_MAX)
		var got: Array = _read_stack(worn[key], "worn %s" % key, fitted)
		var why: String = got[1]
		var piece: ItemStack = got[0]
		if why.is_empty():
			why = Gear.worn_refusal(piece, part)
		if not why.is_empty():
			return why
		c.worn[part - 1] = piece
	if root.has("hide_hat"):
		var hide_v: Variant = root["hide_hat"]
		if typeof(hide_v) == TYPE_BOOL:
			var hide: bool = hide_v
			c.hide_hat = hide
		else:
			fitted.append("hide_hat %s is neither true nor false: the hat is shown" % str(root["hide_hat"]).left(GIFT_NAME_MAX))
	if root.has("pinned"):
		var pinned_v: Variant = root["pinned"]
		var r: Crafting.Recipe = Crafting.recipe(StringName(str(pinned_v))) if typeof(pinned_v) == TYPE_STRING else null
		if Crafting.pinnable(r, c.class_id):
			c.pinned = r.id
		else:
			fitted.append("pinned %s is no recipe this game's %s may keep on the screen: none is kept" % [str(pinned_v).left(GIFT_NAME_MAX),
				c.class_id])
	c.stays = _read_stays(root.get("stays", []), fitted)
	c.vow = _read_deeds(root.get("deeds", {}), fitted)
	c.vow.gleams = _read_gleams(root.get("gleams", []), fitted)
	c.talents = _read_talents(root.get("talents", {}), fitted)
	c.suit = _read_suit(root.get("suit", {}), fitted)
	c.loadout = _read_loadout(root.get("loadout", []), fitted)
	var gifts_v: Variant = root.get("gifts", [])
	if typeof(gifts_v) != TYPE_ARRAY:
		return "gifts is not a list"
	var gifts: Array = gifts_v
	if gifts.size() > GIFTS_MAX:
		return "gifts has %d entries, at most %d" % [gifts.size(), GIFTS_MAX]
	for v: Variant in gifts:
		if typeof(v) != TYPE_STRING or not gift_name(str(v)):
			return "gifts has '%s', which is no gift's name (1..%d of a-z, 0-9 and _)" % [str(v).left(GIFT_NAME_MAX), GIFT_NAME_MAX]
		if not c.gifts.has(str(v)):
			c.gifts.append(str(v))
	return ""


## The names in "stays", each once, in the file's order, those this build has no item for among them (written back: a later build's item is still
## to stay there). Only a list the player made for ease: a bad one never keeps a character out.
static func _read_stays(v: Variant, fitted: PackedStringArray) -> Array[StringName]:
	var out: Array[StringName] = []
	if typeof(v) != TYPE_ARRAY:
		fitted.append("stays is not a list: nothing is to stay")
		return out
	var list: Array = v
	var dropped: int = 0
	for name: Variant in list:
		if typeof(name) != TYPE_STRING or not gift_name(str(name)):
			dropped += 1
		elif not out.has(StringName(str(name))):
			if out.size() < STAYS_MAX:
				out.append(StringName(str(name)))
			else:
				dropped += 1
	if dropped > 0:
		fitted.append("stays: %d entries left out (no item's name, or past the first %d)" % [dropped, STAYS_MAX])
	return out


## "suit" (see the top): what of it reads.
static func _read_suit(v: Variant, fitted: PackedStringArray) -> Suit:
	var out: Suit = Suit.new()
	var suit: Dictionary = v if typeof(v) == TYPE_DICTIONARY else {"at": null}
	if suit.is_empty():
		return out
	var at_v: Variant = suit.get("at", null)
	if typeof(suit.get("world", null)) != TYPE_STRING or not SaveStore.name_refusal(str(suit["world"])).is_empty() or typeof(at_v) != TYPE_DICTIONARY \
			or not _whole(suit.get("map", null), 0, Config.MAP_NAMES.size() - 1) or not _whole(suit.get("x", null), 0, 1 << 16) \
			or not _whole(suit.get("y", null), 0, 1 << 16):
		fitted.append("suit names no chest: no set is remembered")
		return out
	var at: Dictionary = at_v
	var dropped: int = 0
	for place: int in Suit.places():
		if not at.has(String(Suit.place_name(place))):
			continue
		var pair_v: Variant = at[String(Suit.place_name(place))]
		var pair: Array = pair_v if typeof(pair_v) == TYPE_ARRAY else []
		if pair.size() == 2 and typeof(pair[0]) == TYPE_STRING and (str(pair[0]).is_empty() or gift_name(str(pair[0]))) \
				and _whole(pair[1], 0, Config.CHEST_SLOTS - 1) and not out.slots.values().has(_int(pair[1])):
			out.remember(str(suit["world"]), _int(suit["map"]), Vector2i(_int(suit["x"]), _int(suit["y"])), place, StringName(str(pair[0])), _int(pair[1]))
		else:
			dropped += 1
	if dropped > 0:
		fitted.append("suit: %d places left out (no item's name and slot of a chest)" % dropped)
	return out


## "loadout" (see the top): what of it reads.
static func _read_loadout(v: Variant, fitted: PackedStringArray) -> Loadout:
	var out: Loadout = Loadout.new()
	var list: Array = v if typeof(v) == TYPE_ARRAY else [v]
	var dropped: int = 0
	for trip_v: Variant in list:
		var trip: Dictionary = trip_v if typeof(trip_v) == TYPE_DICTIONARY else {}
		var fit: Dictionary[StringName, Vector2i] = {}
		for name: Variant in trip:
			var pair_v: Variant = trip[name]
			var pair: Array = pair_v if typeof(pair_v) == TYPE_ARRAY else []
			if gift_name(str(name)) and pair.size() == 2 and _whole(pair[0], 1, Loadout.MOST) and _whole(pair[1], Loadout.NO_SLOT, Config.HOTBAR_SLOTS - 1) \
					and fit.size() < Loadout.ITEMS_MAX:
				fit[StringName(str(name))] = Vector2i(_int(pair[0]), _int(pair[1]))
			else:
				dropped += 1
		if fit.is_empty() or out.trips.size() >= Loadout.TRIPS:
			dropped += 1
		else:
			out.trips.append(fit)
	if dropped > 0:
		fitted.append("loadout: %d entries left out (no item's name, number and slot, or past the last %d trips)" % [dropped, Loadout.TRIPS])
	return out


## "gleams" (see the top): what of it reads.
static func _read_gleams(v: Variant, fitted: PackedStringArray) -> Array[StringName]:
	var out: Array[StringName] = []
	if typeof(v) != TYPE_ARRAY:
		fitted.append("gleams is not a list: none")
		return out
	var list: Array = v
	var dropped: int = 0
	for name: Variant in list:
		if typeof(name) != TYPE_STRING or not gift_name(str(name)) or out.size() >= GIFTS_MAX:
			dropped += 1
		elif not out.has(StringName(str(name))):
			out.append(StringName(str(name)))
	if dropped > 0:
		fitted.append("gleams: %d entries left out" % dropped)
	return out


## "talents" (see the top): what of it reads.
static func _read_talents(v: Variant, fitted: PackedStringArray) -> Talents:
	var out: Talents = Talents.new()
	if typeof(v) != TYPE_DICTIONARY:
		fitted.append("talents is not an object: none")
		return out
	var felled: Dictionary = v
	var dropped: int = 0
	for kind: Variant in felled:
		if gift_name(str(kind)) and _whole(felled[kind], 1, FIT_MAX) and out.felled.size() < GIFTS_MAX:
			out.felled[StringName(str(kind))] = _int(felled[kind])
		else:
			dropped += 1
	if dropped > 0:
		fitted.append("talents: %d entries left out" % dropped)
	return out


## "deeds" (see the top): what of it reads.
static func _read_deeds(v: Variant, fitted: PackedStringArray) -> Vow:
	var out: Vow = Vow.new()
	if typeof(v) != TYPE_DICTIONARY:
		fitted.append("deeds is not an object: none")
		return out
	var deeds: Dictionary = v
	var names: Variant = deeds.get("names", [])
	var dropped: int = 0 if typeof(names) == TYPE_ARRAY else 1
	if dropped == 0:
		var list: Array = names
		for name: Variant in list:
			if typeof(name) != TYPE_STRING or not gift_name(str(name)) or out.names.size() >= GIFTS_MAX:
				dropped += 1
			elif not out.names.has(StringName(str(name))):
				out.names.append(StringName(str(name)))
	if deeds.has("taken"):
		var t: Dictionary = deeds["taken"] if typeof(deeds["taken"]) == TYPE_DICTIONARY else {}
		if gift_name(str(t.get("vow", ""))) and SaveStore.name_refusal(str(t.get("world", ""))).is_empty() and typeof(t.get("begun", false)) == TYPE_BOOL:
			out.take(StringName(str(t["vow"])), str(t["world"]))
			out.begun = t.get("begun", false)
		else:
			dropped += 1
	if deeds.has("days"):
		if _whole(deeds["days"], 0, FIT_MAX):
			out.days = _int(deeds["days"])
		else:
			dropped += 1
	if deeds.has("today"):
		var last: Dictionary = deeds["today"] if typeof(deeds["today"]) == TYPE_DICTIONARY else {}
		if SaveStore.name_refusal(str(last.get("world", ""))).is_empty() and _whole(last.get("day"), 0, FIT_MAX):
			out.day_world = str(last["world"])
			out.day_done = _int(last["day"])
		else:
			dropped += 1
	if deeds.has("afresh"):
		var run: Dictionary = deeds["afresh"] if typeof(deeds["afresh"]) == TYPE_DICTIONARY else {}
		if SaveStore.name_refusal(str(run.get("world", ""))).is_empty():
			out.afresh = str(run["world"])
		else:
			dropped += 1
	if deeds.has("fewest"):
		if _whole(deeds["fewest"], 1, FIT_MAX):
			out.fewest = _int(deeds["fewest"])
		else:
			dropped += 1
	if dropped > 0:
		fitted.append("deeds: %d entries left out" % dropped)
	return out


## format-29: whether `name` can be a gift's name in a file (or an item's: "stays"): 1..GIFT_NAME_MAX of a-z, 0-9 and _.
static func gift_name(name: String) -> bool:
	if name.is_empty() or name.length() > GIFT_NAME_MAX:
		return false
	for i: int in name.length():
		var ch: int = name.unicode_at(i)
		if not ((ch >= 0x61 and ch <= 0x7a) or (ch >= 0x30 and ch <= 0x39) or ch == 0x5f):
			return false
	return true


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
