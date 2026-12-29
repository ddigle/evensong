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
## world, its `seen` history included, does not, ● §4 "새 월드 = 새 컬렉션"), and a count of kills.
##
## The benefits (Config.COLLECTION_BENEFITS lights each at its count): arrow_damage (the archer's arrows), defence_bonus (everyone's
## armour defence, also with no armour on), restock_ticks and world_benefit (the merchant, and the flag M12 can read).

## format-29 (docs/design/format.md, protocol v29 and world format 7): the room a world file and the wire keep for it, whatever the table
## holds: ROWS rows (a registered bit and a count each) and CLASSES classes (a chosen skill each). The table (Config.COLLECTION_ENTRIES) and the
## classes (Config.CLASSES) grow at their ends only, since a row and a class are written as their numbers (tests/test_collection.gd pins
## today's names and order). A row's count says how far it has come and nothing else: the registered bit is what counts (thresholds may be
## tuned without a registered row going out), and nothing raises a count yet. A class's chosen skill is the number of one of its choice
## skills (Skills.choice_numbered: 1..CHOICE_MAX, 0 = none): a lone game started with --test-choice keeps what its player chose for key 3 here
## (Main.keep_choice) and fills the slot from it (Main._fill_choice). Without the flag the cell is neither read nor written and stays as the
## file had it (Main.choice_plays: how the choice skills come into the game is not decided yet). In a session the host's flag counts and only
## the host sets one (SessionHost._choose, at a CHOOSE request).
const ROWS: int = 128
const BITS_BYTES: int = ROWS / 8
const COUNT_MAX: int = 0xFFFF
const CLASSES: int = 16
const CHOICE_MAX: int = 3

## Entries since the caller last took them (Main's log).
var fresh: Array[StringName] = []
## Creatures killed so far (the "kills" rows).
var kills: int = 0
## Moves whenever something a panel shows changed.
var revision: int = 0
var _done: Dictionary[StringName, bool] = {}
## format-29: every row's count (ROWS of them, 0..COUNT_MAX; a row past the table stays 0) and every class's chosen skill (CLASSES of them).
var _counts: PackedInt32Array = []
var _chosen: PackedByteArray = []


func _init() -> void:
	_counts.resize(ROWS)
	_counts.fill(0)
	_chosen.resize(CLASSES)
	_chosen.fill(0)


## The Config row of entry `id` ({} = none).
static func row_of(id: StringName) -> Dictionary:
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		if row["id"] == id:
			return row
	return {}


## How many entries there are.
static func total() -> int:
	return Config.COLLECTION_ENTRIES.size()


## The collection of the world `d` belongs to (null: none).
static func of(d: WorldData) -> Collection:
	return d.collection if d != null else null


## How many entries are registered.
func count() -> int:
	return _done.size()


func has(id: StringName) -> bool:
	return _done.has(id)


## Registers entry `id` (a known one, once). Returns whether it was new.
func register(id: StringName) -> bool:
	if _done.has(id) or row_of(id).is_empty():
		return false
	_done[id] = true
	fresh.append(id)
	revision += 1
	return true


## Registers the entries of rule `how` on `what`.
func _note(how: String, what: StringName) -> void:
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		if row["how"] == how and row["what"] == what:
			var id: StringName = row["id"]
			register(id)


## A creature of `kind` was killed, by anyone (a capture is no kill). A rare kind's own entry takes a capture, so its kill only counts.
func note_kill(kind: StringName) -> void:
	kills += 1
	revision += 1
	_note("hunt", kind)
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var need: int = row["count"]
		if row["how"] == "kills" and kills >= need:
			var id: StringName = row["id"]
			register(id)


## A creature of `kind` was captured.
func note_capture(kind: StringName) -> void:
	_note("capture", kind)


## Whoever holds `inv` has held what came into it in this world (Inventory.gained, M13 review: not a saved character's carried history):
## the "item" rows.
func note_inventory(inv: Inventory) -> void:
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var id: StringName = row["id"]
		var what: StringName = row["what"]
		if row["how"] == "item" and not has(id) and inv.gained.has(what):
			register(id)


## M11c: the registered entries as bits (bit i = Config.COLLECTION_ENTRIES row i). format-29: BITS_BYTES bytes, row i in byte i / 8 at bit
## i % 8 (an integer would overflow at the 64th row), so its first eight bytes read as an integer are the number this gave before.
func bits() -> PackedByteArray:
	var out: PackedByteArray = no_bits()
	var rows: Array = Config.COLLECTION_ENTRIES
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		var id: StringName = row["id"]
		if has(id):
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
		if bit_of(p_bits, i):
			return false
	return true


## format-29: every row of this build's table, by number (what a collection message names for someone who just arrived).
static func all_rows() -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in total():
		out.append(i)
	return out


## format-29: how far row `i` has come (0 for a row past the table), and every row's (ROWS of them, a copy).
func count_at(i: int) -> int:
	return _counts[i] if i >= 0 and i < ROWS else 0


func counts() -> PackedInt32Array:
	return _counts.duplicate()


## format-29: row `i`'s count becomes `n`. Returns whether it changed: not for a row the table has not, nor a count a u16 does not hold.
func put_count(i: int, n: int) -> bool:
	if i < 0 or i >= total() or n < 0 or n > COUNT_MAX or _counts[i] == n:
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
	var row: Dictionary = Config.COLLECTION_ENTRIES[i]
	var id: StringName = row["id"]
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
	for i: int in total():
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
	var rows: Array = Config.COLLECTION_ENTRIES
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		var id: StringName = row["id"]
		if has(id) != other.has(id) or _counts[i] != other._counts[i]:
			out.append(i)
	return out


## M11b: --test-collection: the first `n` entries (table order) registered, `p_kills` kills counted.
func put_test(n: int, p_kills: int) -> void:
	kills = p_kills
	var rows: Array = Config.COLLECTION_ENTRIES
	for i: int in mini(n, rows.size()):
		var row: Dictionary = rows[i]
		var id: StringName = row["id"]
		register(id)


## The entries registered since the last call, oldest first (emptied).
func take_fresh() -> Array[StringName]:
	var out: Array[StringName] = fresh
	fresh = []
	return out


## How far entry `id` has come, of its row's `count` (a registered one is full).
func progress_of(id: StringName) -> int:
	var row: Dictionary = row_of(id)
	if row.is_empty():
		return 0
	var need: int = row["count"]
	if has(id):
		return need
	return mini(kills, need) if row["how"] == "kills" else 0


## Whether benefit `which` (&"class", &"all", &"world") is lit.
func benefit(which: StringName) -> bool:
	var at: int = Config.COLLECTION_BENEFITS[which]
	return count() >= at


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
	if p == null or p.class_id() != Config.COLLECTION_CLASS:
		return amount
	var c: Collection = of(p.data)
	return arrow_hit(amount) if c != null and c.benefit(&"class") else amount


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
	return "%d/%d kills=%d %s" % [count(), total(), kills, ",".join(parts)]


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
