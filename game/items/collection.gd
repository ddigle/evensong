class_name Collection
extends RefCounted
## M11b: the world's collection (● game-concept §2, §4: 월드마다 독립, 달성 단위 자원·생물·업적, 베네핏 범위 클래스 / 전체 / 월드; which entries,
## thresholds and benefits are PROVISIONAL, Config "M11b", one table each). One per world: WorldData.collection, the same object on the
## surface's and the dungeon's data (offline Main puts it there), so every rule reaches it from a player's own data on either map. A
## world with none (a test's bare map) simply has no benefits. There is no save until M13. M11c: a session's is the host's (SessionHost):
## the surface's snapshot and content hash carry it, and every client holds a copy from the collection messages (take_rows), which
## only its panel reads.
##
## It belongs to the world, not to a player: a death loses nothing, a new world starts empty, and whoever does the thing registers the
## entry for everyone (the rare ones are archers' by construction). Registered entries stay. What triggers an entry: a kill of a prey
## kind (by anyone), a capture of a rare kind, the first time any player of the world holds an item (note_inventory reads
## Inventory.gained, so every way into an inventory in this world counts; M13 review: what a saved character carried in from another
## world, its `seen` history included, does not, ● §4 "새 월드 = 새 컬렉션"), a count of kills, and what the players of a class did (`did`, one line
## where it is done; docs/design/life.md 1: a page a class, which only that class fills).
##
## The benefits (Config.COLLECTION_BENEFITS lights each at its count): boon (each class's own; arrow_damage: the archer's arrows), defence_bonus (everyone's
## armour defence, also with no armour on), restock_ticks and world_benefit (the merchant, and the flag M12 can read).

## format-29 (docs/design/format.md, protocol v29 and world format 7): the room a world file and the wire keep for it, whatever the table
## holds: ROWS rows (a registered bit and a count each) and CLASSES classes (a chosen skill each). The table (Config.COLLECTION_ENTRIES) and the
## classes (Config.CLASSES) grow at their ends only, since a row and a class are written as their numbers (tests/test_collection.gd pins
## today's names and order). A row's count says how far it has come and nothing else: the registered bit is what counts (thresholds may be
## tuned without a registered row going out). A class's chosen skill is the number of one of its choice
## skills (Skills.choice_numbered: 1..CHOICE_MAX, 0 = none): a lone game keeps what its player chose for key 3 here (Main.keep_choice), fills the slot
## from it (Main._fill_choice) and writes the first one as the class's page opens it (Main._look_door). In a session only the host sets one, by
## the same rule (SessionHost._open_choices; _choose, at a CHOOSE request), and every machine reads it (Skills.fill_choice).
const ROWS: int = 128
const BITS_BYTES: int = ROWS / 8
const COUNT_MAX: int = 0xFFFF
const CLASSES: int = 16
const CHOICE_MAX: int = 3
## The number of the first of Config.COLLECTION_TEST_ENTRIES: the table stays below it.
const TEST_ROWS_AT: int = 112
## The tier whose rows only a world with the third way down has (docs/design/life-third.md 3): with no way there they would stand empty for ever.
const THIRD_TIER: int = 3

## Those rows, in a game that tries the class only (ItemDB.set_trial; tests put others here): no other file or message holds one.
static var test_entries: Array = []
## Entries since the caller last took them (Main's log).
var fresh: Array[StringName] = []
## And the benefits lit since (the logs).
var lit: Array[StringName] = []
## Creatures killed so far (the "kills" rows).
var kills: int = 0
## Whether this world has them (look_at).
var third: bool = false
## Moves whenever something a panel shows changed.
var revision: int = 0
var _done: Dictionary[StringName, bool] = {}
## format-29: every row's count (ROWS of them, 0..COUNT_MAX; a row past the table stays 0) and every class's chosen skill (CLASSES of them).
var _counts: PackedInt32Array = []
var _chosen: PackedByteArray = []
## Whether what is done on this machine counts here: not in a guest's copy, which only takes what the host says.
var counts_here: bool = true
## The table before the classes had their pages: its rows, and how many of them lit the archer's arrows.
const OLD_ROWS: int = 8
const OLD_LIT: int = 3
## The foes a row has counted (row -> their instance ids), each once. This run's memory only, gone once the row is full.
var _met: Dictionary[int, Dictionary] = {}


func _init() -> void:
	_counts.resize(ROWS)
	_counts.fill(0)
	_chosen.resize(CLASSES)
	_chosen.fill(0)


## The Config row of entry `id` ({} = none).
static func row_of(id: StringName) -> Dictionary:
	return row_at(number_of(id))


## Row number `i` ({}: this build has none).
static func row_at(i: int) -> Dictionary:
	if i >= 0 and i < Config.COLLECTION_ENTRIES.size():
		return Config.COLLECTION_ENTRIES[i]
	return test_entries[i - TEST_ROWS_AT] if i >= TEST_ROWS_AT and i < TEST_ROWS_AT + test_entries.size() else {}


static func id_at(i: int) -> StringName:
	return row_at(i)["id"]


static func number_of(id: StringName) -> int:
	for i: int in all_rows():
		if id_at(i) == id:
			return i
	return -1


## The numbers of the rows on page `page` ("": everybody's); `p_third`: with the third tier's.
static func page_rows(page: String, p_third: bool = false) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in all_rows():
		if row_at(i)["page"] == page and (p_third or row_at(i)["tier"] != THIRD_TIER):
			out.append(i)
	return out


## Those of this world.
func rows_on(page: String) -> PackedInt32Array:
	return page_rows(page, third)


## Takes from surface `surface` of this world whether it has the third way down.
func look_at(surface: WorldData) -> void:
	third = surface != null and SurfaceGen.entrance3_rect(surface).has_area()


## How many entries this world has (those of a class being tried aside): what the players are told. What a file and a message hold is the table, whole.
func there_are() -> int:
	return range(total()).filter(func(i: int) -> bool: return third or row_at(i)["tier"] != THIRD_TIER).size()


## How many entries there are in the table (those of a class being tried aside).
static func total() -> int:
	return Config.COLLECTION_ENTRIES.size()


## The collection of the world `d` belongs to (null: none).
static func of(d: WorldData) -> Collection:
	return d.collection if d != null else null


## How many entries are registered (those of a class being tried aside).
func count() -> int:
	return _done.size() if test_entries.is_empty() else _done.keys().filter(func(id: StringName) -> bool: return number_of(id) < total()).size()


## How many of page `page`'s are.
func page_count(page: String) -> int:
	var n: int = 0
	for i: int in rows_on(page):
		n += 1 if has(id_at(i)) else 0
	return n


func has(id: StringName) -> bool:
	return _done.has(id)


## Registers entry `id` (a known one, once). Returns whether it was new.
func register(id: StringName) -> bool:
	if _done.has(id) or row_of(id).is_empty():
		return false
	var all: Array[StringName] = benefits()
	var were: Array[StringName] = all.filter(benefit)
	_done[id] = true
	fresh.append(id)
	revision += 1
	for which: StringName in all:
		if benefit(which) and not were.has(which):
			lit.append(which)
	return true


## Registers entry `id` for what was just done, with its whole count (a row registered before rows were counted has none: arrows_dimmed).
func _enter(id: StringName) -> void:
	if register(id):
		put_count(number_of(id), _need(number_of(id)))


## Registers the entries of rule `how` on `what`.
func _note(how: String, what: StringName) -> void:
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		if row["how"] == how and row["what"] == what:
			var id: StringName = row["id"]
			_enter(id)


## A creature of `kind` was killed, by anyone (a capture is no kill). A rare kind's own entry takes a capture, so its kill only counts.
func note_kill(kind: StringName) -> void:
	kills += 1
	revision += 1
	_note("hunt", kind)
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var need: int = row["count"]
		if row["how"] == "kills" and kills >= need:
			var id: StringName = row["id"]
			_enter(id)


## A creature of `kind` was captured (the archer's to do), with the altar at tier `altar`.
func note_capture(kind: StringName, altar: int = 0) -> void:
	_note("capture", kind)
	did(Config.HUNTER_CLASS, &"capture", 1, 0, -1, altar)


## A player of `class_id` ("": nobody in particular) did `what` (a "deed" row's: of his class's page or everybody's), `n` times. `foe` (an instance id, 0: none): each counts once for a row.
## `map`: where; a row of one map (`at`) counts only there. `altar`: the altar's tier; one with an `after` counts from that on.
func did(class_id: String, what: StringName, n: int = 1, foe: int = 0, map: int = -1, altar: int = 0) -> void:
	if not counts_here or n <= 0:
		return
	for i: int in all_rows():
		var row: Dictionary = row_at(i)
		var id: StringName = row["id"]
		if row["how"] != "deed" or row["page"] not in [class_id, ""] or row["what"] != what or row.get("at", map) != map or has(id):
			continue
		if row["tier"] == THIRD_TIER and not third or row.get("after", 0) > altar:
			continue
		if foe != 0:
			var met: Dictionary = _met.get_or_add(i, {})
			if met.has(foe):
				continue
			met[foe] = true
		var need: int = row["count"]
		put_count(i, mini(_counts[i] + n, need))
		if _counts[i] >= need:
			_met.erase(i)
			register(id)


## Whether what row `row` asks for lies where nobody can go yet, or is a creature that does not come yet, with the altar at tier `altar`.
static func shut(row: Dictionary, altar: int) -> bool:
	var tier: int = row["tier"]
	var what: StringName = row["what"]
	return row.has("at") and altar < tier - 1 or row.get("after", 0) > altar or row["unit"] == "creature" and Creatures.tier_of(what) > altar


## `did`, by player `p` in the world he is in (null, or no collection there: nothing).
static func deed(p: Player, what: StringName, n: int = 1, foe: Object = null) -> void:
	var c: Collection = of(p.data) if p != null else null
	if c != null:
		c.did(p.class_id(), what, n, foe.get_instance_id() if foe != null else 0, p.data.map_id, WorldProgress.tier_of(p.data))


## `foe` counts as another one from here on: a boss called back (BossFight.call_back).
func meet_anew(foe: Object) -> void:
	for met: Dictionary in _met.values():
		met.erase(foe.get_instance_id())


## By the player with node instance id `by` (gone: nothing).
static func deed_by(by: int, what: StringName, n: int = 1, foe: Object = null) -> void:
	deed(Creatures.player_of(by), what, n, foe)


## The rows of what a world runs out of (`left`): with none left in the maps one can go to (`maps`; null: not made yet, so nobody knows) they are
## full, whatever was counted. So a world where all of it was done before there was such a row is not without it for ever. And those the world itself
## tells of (`there`) have what it tells, and one that asks for less than was done already is full.
func settle(maps: Array[WorldData]) -> void:
	if not counts_here:
		return
	for i: int in total():
		var row: Dictionary = row_at(i)
		if has(id_at(i)):
			continue
		if row.has("there"):
			var deed_done: StringName = row["what"]
			var seen: int = _there(deed_done, maps)
			if seen >= _need(i):
				_enter(id_at(i))
			elif seen > _counts[i]:
				put_count(i, seen)
		elif row["how"] == "deed" and _counts[i] >= _need(i):
			register(id_at(i))  # it asked for more when that was done
		if not row.has("left"):
			continue
		var what: StringName = row["left"]
		if none_left(what, maps):
			register(id_at(i))


## How much of `what` the world shows was done, whenever and by whomever: heretics' altars and shrines in ruins, favours the villagers had.
static func _there(what: StringName, maps: Array[WorldData]) -> int:
	var n: int = 0
	for d: WorldData in maps:
		if d == null:
			continue
		if what == &"shrine":
			n += d.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_SHRINE_BROKEN)
			n += d.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
		if what == &"favour" and d.map_id == Config.MAP_SURFACE and d.progress != null:
			for id: StringName in VillagerTalk.IDS:  # not all of `tales`: the hare has its cell there (LostHare)
				n += d.progress.tale(id)
	return n


static func none_left(what: StringName, maps: Array[WorldData]) -> bool:
	for d: WorldData in maps:
		if d == null:
			return false
		if what == &"corruption" and Purify.corrupted_count(d) > 0:
			return false
		if what == &"iron" and d.map_id != Config.MAP_SURFACE:
			var walls: PackedByteArray = d.layers[WorldData.Layer.WALL]
			if d.layers[WorldData.Layer.ORE].has(Walls.ORE_IRON) or walls.count(0) == walls.size():
				return false  # a dungeon with no wall is not made yet
	return not maps.is_empty()


## Whoever holds `inv` has held what came into it in this world (Inventory.gained, M13 review: not a saved character's carried history):
## the "item" rows.
func note_inventory(inv: Inventory) -> void:
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var id: StringName = row["id"]
		var what: StringName = row["what"]
		if row["how"] == "item" and not has(id) and inv.gained.has(what):
			_enter(id)


## M11c: the registered entries as bits (bit i = Config.COLLECTION_ENTRIES row i). format-29: BITS_BYTES bytes, row i in byte i / 8 at bit
## i % 8 (an integer would overflow at the 64th row), so its first eight bytes read as an integer are the number this gave before.
func bits() -> PackedByteArray:
	var out: PackedByteArray = no_bits()
	for i: int in all_rows():
		if has(id_at(i)):
			out[i >> 3] |= 1 << (i & 7)
	return out


## format-29: no row registered, as bits.
static func no_bits() -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(BITS_BYTES)
	out.fill(0)
	return out


## format-29: the bits whose first 64 rows are the bits of the integer `low` (bit i = row i), the rest none (tests, an old file's u16).
static func bits_from(low: int) -> PackedByteArray:
	var out: PackedByteArray = no_bits()
	out.encode_s64(0, low)
	return out


## format-29: the rows 0 to 63 of `p_bits` as one integer (what bits() was before; WorldData.content_hash), and the rows 64 to 127.
static func low_bits(p_bits: PackedByteArray) -> int:
	return p_bits.decode_s64(0)


static func high_bits(p_bits: PackedByteArray) -> int:
	return p_bits.decode_s64(8)


## format-29: whether row `i` is set in `p_bits`.
static func bit_of(p_bits: PackedByteArray, i: int) -> bool:
	return (p_bits[i >> 3] & (1 << (i & 7))) != 0


## format-29: whether `p_bits` (BITS_BYTES of them) names only rows this build's table has.
static func bits_known(p_bits: PackedByteArray) -> bool:
	for i: int in range(total(), ROWS):
		if bit_of(p_bits, i) and row_at(i).is_empty():
			return false
	return true


## format-29: every row of this build's table, by number (what a collection message names for someone who just arrived).
static func all_rows() -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in total():
		out.append(i)
	for i: int in test_entries.size():
		out.append(TEST_ROWS_AT + i)
	return out


## format-29: how far row `i` has come (0 for a row past the table), and every row's (ROWS of them, a copy).
func count_at(i: int) -> int:
	return _counts[i] if i >= 0 and i < ROWS else 0


func counts() -> PackedInt32Array:
	return _counts.duplicate()


## format-29: row `i`'s count becomes `n`. Returns whether it changed: not for a row the table has not, nor a count a u16 does not hold.
func put_count(i: int, n: int) -> bool:
	if row_at(i).is_empty() or n < 0 or n > COUNT_MAX or _counts[i] == n:
		return false
	_counts[i] = n
	revision += 1
	return true


## format-29: whether `n` is a chosen skill the class at `class_index` (Config.CLASSES) may have here: 0 (none), or the number of one of this
## build's choice skills of that class. A class this build has not, or a number past CHOICE_MAX, has none but 0.
static func choice_known(class_index: int, n: int) -> bool:
	if n == 0:
		return true
	if class_index < 0 or class_index >= Config.CLASSES.size() or n < 0 or n > CHOICE_MAX:
		return false
	return not Skills.choice_numbered(Config.CLASSES[class_index], n).is_empty()


## format-29: the chosen skill of the class at `class_index` (0 = none), and every class's (CLASSES of them, a copy).
func chosen_at(class_index: int) -> int:
	return _chosen[class_index] if class_index >= 0 and class_index < CLASSES else 0


func chosen() -> PackedByteArray:
	return _chosen.duplicate()


## format-29: the class at `class_index` has chosen skill `n` (choice_known). Returns whether it changed.
func choose(class_index: int, n: int) -> bool:
	if class_index < 0 or class_index >= CLASSES or not choice_known(class_index, n) or _chosen[class_index] == n:
		return false
	_chosen[class_index] = n
	revision += 1
	return true


## Row `i` of the table as the host has it: registered or not, its count. What this copy did not have goes into `fresh`. Returns whether
## anything changed (no revision: the caller's).
func _put_row(i: int, want: bool, n: int) -> bool:
	var id: StringName = id_at(i)
	var changed: bool = _counts[i] != n
	_counts[i] = n
	if want == has(id):
		return changed
	if want:
		_done[id] = true
		fresh.append(id)
	else:
		_done.erase(id)
	return true


## The host's kills and chosen skills as this copy's. Returns whether anything changed (no revision: the caller's).
func _put_rest(p_kills: int, p_chosen: PackedByteArray) -> bool:
	var changed: bool = p_kills != kills or p_chosen != _chosen
	kills = p_kills
	_chosen = p_chosen.duplicate()
	return changed


## M11c: the host's state (bits(), `p_kills`; format-29: counts(), chosen()) as this copy's, absolute: what it did not have goes into
## `fresh` (the log), what the host does not have goes. Returns whether anything changed. The values are a decoder's (NetProtocol.
## decode_collection) or another Collection's: rows and classes this build has not hold nothing.
func take_state(p_bits: PackedByteArray, p_kills: int, p_counts: PackedInt32Array, p_chosen: PackedByteArray) -> bool:
	var changed: bool = _put_rest(p_kills, p_chosen)
	for i: int in all_rows():
		changed = _put_row(i, bit_of(p_bits, i), p_counts[i]) or changed
	if changed:
		revision += 1
	return changed


## format-29: the whole state of `other` as this copy's (take_state).
func take_from(other: Collection) -> bool:
	return take_state(other.bits(), other.kills, other.counts(), other.chosen())


## format-29: a collection message's state as this copy's (NetProtocol.decode_rows): the kills and the chosen skills absolute, and of the
## rows only those it names: row `rows[k]` is registered or not (`registered[k]`: 1 / 0) with the count `p_counts[k]`; the others stay.
func take_rows(p_kills: int, p_chosen: PackedByteArray, rows: PackedInt32Array, registered: PackedByteArray, p_counts: PackedInt32Array) -> bool:
	var changed: bool = _put_rest(p_kills, p_chosen)
	for k: int in rows.size():
		changed = _put_row(rows[k], registered[k] != 0, p_counts[k]) or changed
	if changed:
		revision += 1
	return changed


## format-29: the rows of the table whose registered bit or count is not `other`'s (what a collection message names after a change).
func rows_differing(other: Collection) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in all_rows():
		var id: StringName = id_at(i)
		if has(id) != other.has(id) or _counts[i] != other._counts[i]:
			out.append(i)
	return out


## M11b: --test-collection: the first `n` entries (table order) registered, `p_kills` kills counted.
func put_test(n: int, p_kills: int) -> void:
	kills = p_kills
	var rows: Array = Config.COLLECTION_ENTRIES
	for i: int in mini(n, there_are()):
		var row: Dictionary = rows[i]
		var id: StringName = row["id"]
		register(id)


## A page's rows registered, all of them or the first `n` (tests, screenshots).
func put_test_page(page: String, n: int = ROWS) -> void:
	for i: int in rows_on(page).slice(0, n):
		register(id_at(i))


## The entries registered since the last call, oldest first (emptied).
func take_fresh() -> Array[StringName]:
	var out: Array[StringName] = fresh
	fresh = []
	return out


func take_lit() -> Array[StringName]:
	var out: Array[StringName] = lit
	lit = []
	return out


## Of the entries `news`, all registered, oldest first: how many there were with the `i`th in and the later ones not yet.
func count_with(news: Array[StringName], i: int) -> int:
	return count() - news.slice(i + 1).filter(func(id: StringName) -> bool: return number_of(id) < total()).size()


## How far entry `id` has come, of its row's `count` (a registered one is full).
func progress_of(id: StringName) -> int:
	var row: Dictionary = row_of(id)
	if row.is_empty():
		return 0
	var need: int = row["count"]
	if has(id):
		return need
	match row["how"]:
		"kills":
			return mini(kills, need)
		"deed":
			return mini(_counts[number_of(id)], need)
	return 0


## Every benefit there is: &"all", &"world" and each class's, by its id.
static func benefits() -> Array[StringName]:
	var out: Array[StringName] = [&"all", &"world"]
	for id: String in Config.CLASSES:
		out.append(StringName(id))
	return out


## Whether benefit `which` (one of `benefits`) is lit, how many entries that takes, and how many count for it.
func benefit(which: StringName) -> bool:
	return counted_for(which) >= needed_for(which)


static func needed_for(which: StringName) -> int:
	return Config.COLLECTION_BENEFITS.get(which, Config.COLLECTION_BENEFITS[&"class"])


func counted_for(which: StringName) -> int:
	return count() if which == &"all" or which == &"world" else page_count(String(which))


## Whether the class of player `p` has its benefit in the world he is in.
static func boon(p: Player) -> bool:
	var c: Collection = of(p.data) if p != null else null
	return c != null and c.benefit(StringName(p.class_id()))


## Whether the archer's arrows were stronger here once and are not now: any OLD_LIT rows lit them, his page's five do. A row registered then has no count;
## one entered since has its whole (_enter), and `told_dimmed` gives these theirs, so that it is told once in a world's life.
func arrows_dimmed() -> bool:
	return counts_here and not benefit(StringName(Config.COLLECTION_CLASS)) and _uncounted().size() >= OLD_LIT


func told_dimmed() -> void:
	for i: int in _uncounted():
		put_count(i, _need(i))


func _uncounted() -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in OLD_ROWS:
		if has(id_at(i)) and _counts[i] == 0:
			out.append(i)
	return out


static func _need(i: int) -> int:
	return row_at(i)["count"]


## The world benefit (M12 can read this; M11b's effect is restock_ticks).
func world_benefit() -> bool:
	return benefit(&"world")


## The merchant's restock period from `base` (the shop's own): Config.COLLECTION_RESTOCK_TICKS while the world benefit is lit, never longer
## than `base` (a test's short period stays, and a shop that does not restock, 0, still does not).
func restock_ticks(base: int) -> int:
	return mini(base, Config.COLLECTION_RESTOCK_TICKS) if world_benefit() else base


## `amount` of arrow damage with the class benefit: Config.COLLECTION_ARROW_PCT more, rounded to nearest, at least 1 (0 stays 0).
static func arrow_hit(amount: int) -> int:
	if amount <= 0:
		return amount
	return amount + maxi((amount * Config.COLLECTION_ARROW_PCT + 50) / 100, 1)


## The damage arrows of player `p` deal, from `amount` (after the tier-1 rule, before the zeal): raised while the class benefit is lit
## and `p` is its class. The caller knows it is an arrow (a basic attack of kind ARROW, one of the class's arrow skills).
static func arrow_damage(amount: int, p: Player) -> int:
	return arrow_hit(amount) if p != null and p.class_id() == Config.COLLECTION_CLASS and boon(p) else amount


## The armour defence the world `d` belongs to gives everyone (Gear.after_armor adds it to the worn armour's, or to none).
static func defence_bonus(d: WorldData) -> int:
	var c: Collection = of(d)
	return Config.COLLECTION_DEFENCE if c != null and c.benefit(&"all") else 0


## One line for logs and tests ("3/8 kills=2 hunt_hare,hunt_deer,...").
func describe() -> String:
	var parts: PackedStringArray = []
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var id: StringName = row["id"]
		if has(id):
			parts.append(String(id))
	return "%d/%d kills=%d %s" % [count(), there_are(), kills, ",".join(parts)]


## format-29 (review): the rows that have a count as "row:count", and the classes that have a chosen skill as "class:number", each joined by
## commas ("" when there is none): what a session's report says of them (hunt_result), so that the host's and every client's are compared.
func describe_counts() -> String:
	var parts: PackedStringArray = []
	for i: int in _counts.size():
		if _counts[i] != 0:
			parts.append("%d:%d" % [i, _counts[i]])
	return ",".join(parts)


func describe_chosen() -> String:
	var parts: PackedStringArray = []
	for i: int in _chosen.size():
		if _chosen[i] != 0:
			parts.append("%d:%d" % [i, _chosen[i]])
	return ",".join(parts)
