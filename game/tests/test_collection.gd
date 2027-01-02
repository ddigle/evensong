extends "res://tests/base_test.gd"
## M11b, the world's collection (● game-concept §2, §4: 월드마다 독립, 자원·생물·업적, 클래스 / 전체 / 월드; which entries, thresholds and effects are
## PROVISIONAL, README "임시값" M11b): the table (5~10 entries, every unit, every scope); each entry's trigger and nothing else's; thresholds on
## the exact entry; the benefits in exact numbers (arrows with and without the tier-1 bow and the zeal, on basic attacks and each archer
## skill, nobody else's; defence with and without armour, broken, the minimum, not on poison; the restock time, a restock already running,
## the flag M12 reads); that it stays with the world (death, the maps, the respawn) and that two worlds are two collections; the recipes
## (the archer's snare with any of its inputs, the first-acquire unlock, the rare armour, its defence, durability, wear and repair); the
## panel (open and close, the input gate, a prayer, another panel, going down, no pause, the layout); the whole loop in main.tscn.
## format-29 (docs/design/format.md): the room a world file and the wire keep for it (128 rows, 16 classes) whatever the table holds, today's
## rows and classes by name and order (they are written as numbers), the registered rows as sixteen bytes, a row's count and a class's chosen
## skill (cells only: nothing a player sees reads them), a whole state and a few rows taken from the host.

const TICK: float = 1.0 / 60.0

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_table()
	_check_cells()
	_check_triggers()
	_check_thresholds()
	_check_arrows()
	_check_arrow_skills()
	_check_defence()
	_check_restock()
	_check_two_worlds()
	_check_recipes()
	_check_rare_armour()
	_check_deeds()
	_check_second_tier()
	_check_third_tier()
	_check_everybodys()
	_check_settled()
	_check_tried()
	_check_panel_layout()
	await _check_ally_bag()
	await _check_main()
	await _check_panel()
	await _check_loop()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


static func open_world(size: Vector2i = Vector2i(60, 40)) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_SURFACE
	d.collection = Collection.new()
	return d


static func arena_for(d: WorldData) -> Arena:
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	a.threat_on = true
	a.herd = Creatures.new()
	a.herd.setup(d, 1, false)
	return a


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	p.gear_on = true
	_nodes.append(p)
	return p


## Registers the first `n` entries of the table.
static func fill(c: Collection, n: int) -> void:
	for i: int in n:
		var row: Dictionary = Config.COLLECTION_ENTRIES[i]
		var id: StringName = row["id"]
		c.register(id)


func _check_table() -> void:
	var rows: Array = Config.COLLECTION_ENTRIES
	check_eq(rows.size(), 45, "35 entries, and the ten of a world with the third way down")
	check(rows.size() <= Collection.TEST_ROWS_AT and Collection.TEST_ROWS_AT < Collection.ROWS, "the table stays below the rows of a class being tried")
	var ids: Array[StringName] = []
	var units: Dictionary[String, int] = {}
	for row: Dictionary in rows:
		var id: StringName = row["id"]
		check(not ids.has(id), "%s once" % id)
		ids.append(id)
		var unit: String = row["unit"]
		var had: int = units.get(unit, 0)
		units[unit] = had + 1
		var what: StringName = row["what"]
		match row["how"]:
			"hunt":
				check(Config.CREATURES.has(what) and not Creatures.is_rare(what), "%s: a prey kind" % id)
			"capture":
				check(Config.CREATURES.has(what) and Creatures.is_rare(what), "%s: a rare kind" % id)
			"item":
				check(ItemDB.has(what), "%s: an item" % id)
			"kills":
				var need: int = row["count"]
				check(need > 1, "%s: a count" % id)
			"deed":
				var goal: int = row["count"]
				var page: String = row["page"]
				check(goal > (0 if page.is_empty() else 1) and goal <= Collection.COUNT_MAX and (page.is_empty() or Config.CLASSES.has(page)) and not NamesKo.entry_how(row).is_empty(),
					"%s: a class's or everybody's, a count, its words" % id)
			_:
				fail("%s: an unknown rule" % id)
	check_eq(units, {"creature": 5, "resource": 8, "achievement": 32} as Dictionary[String, int], "● the units 생물, 자원, 업적")
	check_eq(ids, [&"hunt_hare", &"hunt_deer", &"take_lamp_fox", &"take_silver_stag", &"take_ash_owl", &"first_hide_fine", &"first_rare_essence",
		&"hunted_ten", &"paladin_purify", &"paladin_taunt", &"paladin_elite", &"miner_dig", &"miner_iron", &"miner_slam", &"cleric_heal", &"cleric_pray",
		&"cleric_burst", &"herbalist_gather", &"herbalist_brew", &"herbalist_throw", &"crops_reaped", &"elite_down", &"shrine_broken",
		&"favours_done", &"star_found", &"dishes_made", &"called_down", &"paladin_cleanse", &"paladin_corrupted", &"miner_pillar", &"miner_root",
		&"cleric_douse", &"cleric_deep_heal", &"herbalist_reap", &"herbalist_poison", &"paladin_third", &"paladin_third_elite", &"archer_third", &"archer_third_elite",
		&"miner_third", &"miner_third_elite", &"cleric_third", &"cleric_third_elite", &"herbalist_third", &"herbalist_third_elite"] as Array[StringName], "the table")
	for id: String in Config.CLASSES:
		var first: int = Array(Collection.page_rows(id)).filter(func(i: int) -> bool: return Collection.row_at(i)["tier"] == 1).size()
		check_eq(first, 3, "docs/design/life.md 1: the %s's page has three for the first tier" % id)
		check(Collection.page_rows(id).size() == 5 and Config.COLLECTION_BENEFITS[&"class"] == 5, "and two for the second: enough for its benefit")
		var there: int = Array(Collection.page_rows(id)).filter(func(i: int) -> bool: return Collection.row_at(i).has("at")).size()
		check_eq(there, 0 if id == Config.HUNTER_CLASS else 1, "one of the %s's is done in the second dungeon alone" % id)
	check_eq(Config.COLLECTION_BENEFITS, {&"class": 5, &"all": 5, &"world": 8} as Dictionary[StringName, int], "● the three scopes and their counts")
	check_eq(Config.COLLECTION_CLASS, Config.HUNTER_CLASS, "the class benefit is the archer's")
	check_eq(Collection.row_of(&"nothing"), {}, "no such entry")


## format-29: a class (its place in Config.CLASSES) and a chosen skill's number from 1 to Collection.CHOICE_MAX that this build's class has
## (`known`) or has not, as [class, number]; [] when there is none.
static func choice_of(known: bool) -> Array[int]:
	for i: int in Config.CLASSES.size():
		for n: int in range(1, Collection.CHOICE_MAX + 1):
			if Collection.choice_known(i, n) == known:
				return [i, n]
	return []


func _check_cells() -> void:
	# The room, and what is written as a number: today's names in today's order (docs/design/format.md principle 4: such a table grows at its
	# end only).
	check_eq([Collection.ROWS, Collection.BITS_BYTES, Collection.COUNT_MAX, Collection.CLASSES, Collection.CHOICE_MAX], [128, 16, 65535, 16, 3],
		"format-29: room for 128 rows (a bit and a u16 each) and 16 classes (a chosen skill of 1 to 3 each)")
	check(Collection.total() <= Collection.ROWS and Config.CLASSES.size() <= Collection.CLASSES, "the table and the classes fit their room")
	var first: Array[StringName] = []
	for i: int in mini(8, Config.COLLECTION_ENTRIES.size()):
		var row: Dictionary = Config.COLLECTION_ENTRIES[i]
		var id: StringName = row["id"]
		first.append(id)
	check_eq(first, [&"hunt_hare", &"hunt_deer", &"take_lamp_fox", &"take_silver_stag", &"take_ash_owl", &"first_hide_fine", &"first_rare_essence",
		&"hunted_ten"] as Array[StringName], "format-29: the rows 0 to 7 keep their numbers (a file and the wire name a row by its number)")
	check_eq(Config.CLASSES.slice(0, 5), PackedStringArray(["paladin", "miner", "archer", "cleric", "herbalist"]),
		"format-29: the classes 0 to 4 keep theirs (a chosen skill is written at its class's number)")
	check_eq(Collection.all_rows(), PackedInt32Array(range(Collection.total())), "every row of the table, by number")
	# The registered rows: sixteen bytes, row i at bit i, so the first eight bytes are the integer bits() was.
	var c: Collection = Collection.new()
	check(c.bits() == Collection.no_bits() and c.bits().size() == 16 and c.bits().count(0) == 16, "an empty one: sixteen zero bytes")
	fill(c, 3)
	c.register(&"hunted_ten")
	check_eq(Collection.low_bits(c.bits()), 0b10000111, "row i is bit i: the integer of the first 64 rows")
	check_eq(c.bits(), Collection.bits_from(0b10000111), "and back from it")
	check(Collection.bits_known(c.bits()) and Collection.high_bits(c.bits()) == 0, "all of them rows of the table, none past the 64th")
	var far: PackedByteArray = Collection.no_bits()
	far[15] = 0x80
	check(Collection.bit_of(far, 127) and not Collection.bit_of(far, 126) and Collection.low_bits(far) == 0 and Collection.high_bits(far) != 0,
		"the last row is the last byte's top bit")
	if Collection.total() < Collection.ROWS:  # review: a full table has no row past it (its bit would be the first count's byte)
		check(not Collection.bits_known(far), "a row the table has not is known as such")
		var edge: PackedByteArray = Collection.no_bits()
		edge[Collection.total() >> 3] |= 1 << (Collection.total() & 7)
		check(not Collection.bits_known(edge), "so is the first row past the table")
	check_eq(Collection.low_bits(Collection.bits_from(-1)), -1, "64 rows fill the integer (its sign bit is row 63)")
	# A row's count: a cell. It registers nothing, lights nothing, and no row's progress reads it.
	var words: String = c.describe()
	var rev: int = c.revision
	var last: int = Collection.total() - 1
	check(c.put_count(last, Collection.COUNT_MAX) and c.count_at(last) == Collection.COUNT_MAX and c.revision == rev + 1, "the table's last row counts to 65535")
	check(not c.put_count(last, Collection.COUNT_MAX) and c.revision == rev + 1, "the same again changes nothing")
	check(not c.put_count(last, Collection.COUNT_MAX + 1) and not c.put_count(last, -1) and c.count_at(last) == Collection.COUNT_MAX, "nor a count a u16 does not hold")
	check(not c.put_count(Collection.total(), 1) and (Collection.total() == Collection.ROWS or not c.put_count(Collection.ROWS - 1, 1)) and not c.put_count(-1, 1)
		and not c.put_count(Collection.ROWS, 1), "nor a row the table has not")
	check(c.count_at(Collection.total()) == 0 and c.count_at(Collection.ROWS) == 0 and c.count_at(-1) == 0, "which counts nothing")
	check(c.put_count(3, 9) and not c.has(&"take_silver_stag") and c.count() == 4 and c.progress_of(&"take_silver_stag") == 0, "a count registers nothing")
	check_eq(c.describe(), words, "and the collection's words are as they were")
	check(c.counts().size() == Collection.ROWS and c.counts()[3] == 9 and c.counts()[last] == Collection.COUNT_MAX, "every row's count, 128 of them")
	# A class's chosen skill: the number of one of its choice skills (Skills.choice_numbered), 0 for none.
	for i: int in Collection.CLASSES:
		check(Collection.choice_known(i, 0), "class %d: none is always a choice" % i)
		for n: int in range(1, 6):
			var want: bool = i < Config.CLASSES.size() and n <= Collection.CHOICE_MAX and not Skills.choice_numbered(Config.CLASSES[i], n).is_empty()
			check_eq(Collection.choice_known(i, n), want, "class %d, chosen skill %d: known when the class has that number" % [i, n])
	check(not Collection.choice_known(-1, 1) and not Collection.choice_known(Collection.CLASSES, 1) and not Collection.choice_known(0, -1), "no class, no number")
	var has: Array[int] = choice_of(true)
	var has_not: Array[int] = choice_of(false)
	if check(has.size() == 2 and has_not.size() == 2, "this build has a choice skill, and a number no class has yet (%s, %s)" % [has, has_not]):
		rev = c.revision
		check(c.choose(has[0], has[1]) and c.chosen_at(has[0]) == has[1] and c.revision == rev + 1, "a class's chosen skill is kept")
		check(not c.choose(has[0], has[1]) and c.revision == rev + 1, "the same again changes nothing")
		check(not c.choose(has_not[0], has_not[1]) and c.chosen_at(has_not[0]) == (has[1] if has_not[0] == has[0] else 0), "a number the class has not is not taken")
		check(not c.choose(has[0], Collection.CHOICE_MAX + 1) and not c.choose(Config.CLASSES.size(), 1) and not c.choose(Collection.CLASSES, 0) and not c.choose(-1, 0),
			"nor a fourth, nor one for a class that is not there")
		check(c.chosen().size() == Collection.CLASSES and c.chosen()[has[0]] == has[1] and c.chosen().count(0) == Collection.CLASSES - 1, "every class's, 16 of them")
		check_eq(c.describe(), words, "the words still as they were")
	# The whole state from another one (a snapshot's), absolute; then only the rows a message names.
	c.kills = 77
	c.take_fresh()
	var copy: Collection = Collection.new()
	rev = copy.revision
	check(copy.take_from(c) and copy.revision == rev + 1, "a whole state taken: something changed")
	check(copy.bits() == c.bits() and copy.kills == 77 and copy.counts() == c.counts() and copy.chosen() == c.chosen(), "the same rows, kills, counts and chosen skills")
	check_eq(copy.take_fresh().size(), 4, "its four rows are news to it")
	check(not copy.take_from(c) and copy.revision == rev + 1, "the same again changes nothing")
	check_eq(c.rows_differing(copy), PackedInt32Array(), "no row differs")
	c.put_count(0, 3)
	c.register(&"take_ash_owl")
	c.put_count(3, 0)
	check_eq(c.rows_differing(copy), PackedInt32Array([0, 3, 4]), "a count, a count gone and a new row: three rows differ")
	check(copy.take_rows(c.kills, c.chosen(), PackedInt32Array([0, 4]), PackedByteArray([1, 1]), PackedInt32Array([3, 0])), "two of them taken")
	check(copy.has(&"take_ash_owl") and copy.count_at(0) == 3 and copy.count_at(3) == 9 and copy.take_fresh() == ([&"take_ash_owl"] as Array[StringName]),
		"those two are the host's, the third is as it was, the new row is news")
	check_eq(c.rows_differing(copy), PackedInt32Array([3]), "one row still differs")
	check(copy.take_rows(5, Collection.new().chosen(), PackedInt32Array([0, 7, last]), PackedByteArray([0, 0, 0]), PackedInt32Array([0, 0, 1])), "a row named as not registered")
	check(not copy.has(&"hunt_hare") and not copy.has(&"hunted_ten") and copy.count_at(last) == 1 and copy.has(&"hunt_deer") and copy.kills == 5
		and copy.chosen() == Collection.new().chosen(), "goes, its count the host's; the kills and the chosen skills are the message's; the rows not named stay")
	check(copy.take_from(Collection.new()) and copy.count() == 0 and copy.counts() == Collection.new().counts() and copy.kills == 0, "absolute: an empty state empties it")
	# review: what a session's report says of the counts and the chosen skills (hunt_result compares the host's and every client's by these
	# words): "row:count" and "class:number", in the rows' and the classes' order, nothing for a 0. Before, only a session's test read them.
	var told: Collection = Collection.new()
	check_eq([told.describe_counts(), told.describe_chosen()], ["", ""], "a new collection: no count and no chosen skill to tell")
	check(told.put_count(4, 65535) and told.put_count(0, 3) and told.put_count(1, 7) and told.put_count(1, 0), "setup: counts on rows 4 and 0, one put and taken back on row 1")
	check_eq(told.describe_counts(), "0:3,4:65535", "its counts, by row")
	var want: PackedStringArray = []
	for i: int in Config.CLASSES.size():
		for n: int in range(Collection.CHOICE_MAX, 0, -1):  # the class's last skill: a number past 1 where it has one
			if want.size() < 2 and Collection.choice_known(i, n):
				check(told.choose(i, n), "setup: class %d chooses its skill %d" % [i, n])
				want.append("%d:%d" % [i, n])
				break
	if check(not want.is_empty(), "setup: a class of this build has a choice skill"):
		check_eq(told.describe_chosen(), ",".join(want), "its chosen skills, by class (%d of them)" % want.size())
		check_eq(told.describe_counts(), "0:3,4:65535", "the counts' words do not tell of the chosen skills")
		var other: Collection = Collection.new()
		check(other.take_from(told) and other.describe_counts() == told.describe_counts() and other.describe_chosen() == told.describe_chosen(),
			"a copy that took the state says the same of both")
		check(other.put_count(4, 65534) and other.describe_counts() != told.describe_counts() and other.describe() == told.describe(),
			"and one count apart tells in these words, not in the entries' (describe)")


func _check_triggers() -> void:
	# Prey: a kill, anyone's, its own entry only.
	var c: Collection = Collection.new()
	c.note_kill(&"hare")
	check(c.has(&"hunt_hare"), "a hare killed")
	check_eq(c.count(), 1, "that entry only")
	check_eq(c.kills, 1, "one kill")
	c.note_kill(&"hare")
	check_eq(c.count(), 1, "again: no second entry")
	check_eq(c.kills, 2, "two kills")
	check_eq(c.take_fresh(), [&"hunt_hare"] as Array[StringName], "new once")
	check(c.take_fresh().is_empty(), "taken")
	c.note_kill(&"deer")
	check(c.has(&"hunt_deer"), "a deer killed")
	# Rare: a kill registers nothing of its own, a capture does.
	c.note_kill(&"lamp_fox")
	check(not c.has(&"take_lamp_fox"), "a rare kill is no entry")
	check_eq(c.kills, 4, "but a kill")
	var kills_now: int = c.kills
	c.note_capture(&"lamp_fox")
	check(c.has(&"take_lamp_fox"), "a capture is")
	check_eq(c.kills, kills_now, "a capture is no kill")
	c.note_capture(&"hare")
	check_eq(c.count(), 3, "a capture of prey would register nothing")
	# Ten kills.
	var k: Collection = Collection.new()
	for i: int in 9:
		k.note_kill(&"lamp_fox")
	check_eq(k.progress_of(&"hunted_ten"), 9, "nine of ten")
	check(not k.has(&"hunted_ten"), "not yet")
	k.note_kill(&"lamp_fox")
	check(k.has(&"hunted_ten"), "the tenth")
	check_eq(k.progress_of(&"hunted_ten"), 10, "full")
	k.note_kill(&"lamp_fox")
	check_eq(k.progress_of(&"hunted_ten"), 10, "stays full")
	check_eq(k.progress_of(&"hunt_hare"), 0, "another entry: none")
	check_eq(k.progress_of(&"nothing"), 0, "no such entry")
	var flag: Collection = Collection.new()
	flag.kills = 12
	check_eq(flag.progress_of(&"hunted_ten"), 10, "kills past the count stop at its pips (--test-collection)")
	# Items: seen by an inventory, any way in, only the two named.
	var i2: Collection = Collection.new()
	var inv: Inventory = Inventory.new()
	inv.add(&"hide_worn", 3)
	inv.add(&"meat", 3)
	i2.note_inventory(inv)
	check_eq(i2.count(), 0, "a worn hide and meat register nothing")
	inv.add(&"hide_fine", 1)
	i2.note_inventory(inv)
	check(i2.has(&"first_hide_fine"), "the first whole hide")
	inv.remove(inv.slots.size() - 1, 1)
	inv.add(Config.RARE_MATERIAL, 1)
	i2.note_inventory(inv)
	check_eq(i2.count(), 1, "a rare material held is none: its entry is three captures (docs/design/life.md 2)")
	# Sold or spent, the entry stays: it is the world's.
	var i3: Collection = Collection.new()
	var inv2: Inventory = Inventory.new()
	inv2.add(&"hide_fine", 1)
	inv2.remove(0, 1)
	i3.note_inventory(inv2)
	check(i3.has(&"first_hide_fine"), "held once counts")
	# An item from another way in: the chest's path, add_stack.
	var i4: Collection = Collection.new()
	var inv3: Inventory = Inventory.new()
	inv3.add_stack(ItemStack.new(&"hide_fine", 1, ItemDB.Grade.NONE))
	i4.note_inventory(inv3)
	check(i4.has(&"first_hide_fine"), "from a chest as well")
	check(not Collection.new().register(&"nothing"), "an unknown entry is no entry")
	# Through the herd: anyone's kill counts, the world's collection hears.
	var d: WorldData = open_world()
	var a: Arena = arena_for(d)
	var m: Player = player(d, "miner", Vector2(100, 100))
	var hare: CreatureSim = a.herd.spawn(&"hare", Vector2(118, 100))
	hare.idle_ticks = 1000000
	a.hit_creature(hare, hare.hp, m.get_instance_id())
	check(d.collection.has(&"hunt_hare"), "the miner's kill registers it for the world")
	var deer: CreatureSim = a.herd.spawn(&"deer", Vector2(118, 100))
	check(a.herd.poison(deer, deer.hp, Config.POISON_INTERVAL_TICKS * 2, m.get_instance_id()), "poisoned")
	for t: int in Config.POISON_INTERVAL_TICKS + 1:
		a.herd.step([] as Array[Player])
	check(d.collection.has(&"hunt_deer"), "a death by poison is a kill")
	# No collection on a bare world: no error, nothing.
	var bare: WorldData = WorldData.new(Vector2i(40, 30))
	bare.map_id = Config.MAP_SURFACE
	var a2: Arena = arena_for(bare)
	var hare2: CreatureSim = a2.herd.spawn(&"hare", Vector2(100, 100))
	a2.hit_creature(hare2, hare2.hp, m.get_instance_id())
	check_eq(Collection.of(bare), null, "no collection")
	check_eq(Collection.of(null), null, "no world")


func _check_thresholds() -> void:
	var c: Collection = Collection.new()
	var lit: Array[String] = []
	for n: int in range(0, 9):
		check_eq(c.count(), n, "%d registered" % n)
		lit.append("%d:%s%s%s" % [n, "c" if c.benefit(&"archer") else "", "a" if c.benefit(&"all") else "", "w" if c.benefit(&"world") else ""])
		check_eq(c.world_benefit(), n >= 8, "%d: the flag M12 reads" % n)
		if n < 8:
			var row: Dictionary = Config.COLLECTION_ENTRIES[n]
			var id: StringName = row["id"]
			check(c.register(id), "registering %s" % id)
	check_eq(",".join(lit), "0:,1:,2:,3:,4:,5:a,6:a,7:ca,8:caw", "each benefit on its exact entry")
	check_eq(c.describe().get_slice(" ", 0), "8/35", "the log's count")


# --- the class benefit, in numbers -------------------------------------------------------------------------

## The damage of the shot `a` let go last.
static func shot_damage(a: Arena) -> int:
	return a.shots[a.shots.size() - 1].damage


func _check_arrows() -> void:
	check_eq(Collection.arrow_hit(12), 13, "12: 1.2 rounds to 1")
	check_eq(Collection.arrow_hit(16), 18, "16: 1.6 rounds to 2")
	check_eq(Collection.arrow_hit(18), 20, "18")
	check_eq(Collection.arrow_hit(8), 9, "8")
	check_eq(Collection.arrow_hit(3), 4, "at least 1")
	check_eq(Collection.arrow_hit(0), 0, "nothing stays nothing")
	check_eq(Collection.arrow_hit(15), 17, "1.5 rounds up")
	# Basic attacks: [item, entries, zeal, want].
	for row: Array in [[&"bow", 0, -1, 12], [&"bow", 6, -1, 12], [&"bow", 7, -1, 13], [&"bow", 8, -1, 13], [&"bow_t1", 0, -1, 18], [&"bow_t1", 7, -1, 20],
			[&"bow", 0, 20, 14], [&"bow", 7, 20, 16], [&"bow_t1", 0, 20, 22], [&"bow_t1", 7, 20, 24]]:
		var item: StringName = row[0]
		var entries: int = row[1]
		var pct: int = row[2]
		var want: int = row[3]
		var d: WorldData = open_world()
		fill(d.collection, entries)
		var a: Arena = arena_for(d)
		var p: Player = player(d, "archer", Vector2(100, 100))
		if pct > 0:
			p.skills.zeal_pct = pct
			p.skills.zeal_ticks = 600
		var stack: ItemStack = ItemStack.new(item, 1, ItemDB.Grade.NONE, Gear.max_durability(item)) if Gear.tier(item) > 0 else ItemStack.new(item, 1, ItemDB.Grade.NONE)
		a.player_attack(p, item, 0, [p] as Array[Player], 255, Gear.attack_damage(stack, Combat.attack_for(item).damage))
		check_eq(shot_damage(a), want, "%s, %d entries, zeal %d: %d" % [item, entries, pct, want])
	# Nobody else's arrows, and only arrows.
	var d2: WorldData = open_world()
	fill(d2.collection, 8)
	var a2: Arena = arena_for(d2)
	var m: Player = player(d2, "miner", Vector2(100, 100))
	a2.player_attack(m, &"bow", 0, [m] as Array[Player])
	check_eq(shot_damage(a2), 12, "a miner's arrow: the class benefit is the archer's")
	var r: Player = player(d2, "archer", Vector2(100, 100))
	a2.player_attack(r, &"holy_light", 0, [r] as Array[Player])
	check_eq(shot_damage(a2), Combat.attack_for(&"holy_light").damage, "an archer's bolt is no arrow")
	# A melee swing: the creature's HP says.
	var h: HereticSim = a2.spawn_heretic(Vector2(118, 100))
	var hp: int = h.hp
	a2.player_attack(r, &"sword", 0, [r] as Array[Player])
	check_eq(hp - h.hp, Combat.attack_for(&"sword").damage, "an archer's sword is no arrow")
	# On a creature too (the same arrow).
	var d3: WorldData = open_world()
	fill(d3.collection, 7)
	var a3: Arena = arena_for(d3)
	var q: Player = player(d3, "archer", Vector2(100, 100))
	var stag: CreatureSim = a3.herd.spawn(&"silver_stag", Vector2(200, 100))
	stag.idle_ticks = 1000000
	a3.player_attack(q, &"bow", Combat.aim_code(Creatures.aim_point(stag) - Combat.aim_origin(q.sim_position)), [q] as Array[Player])
	var party: Array[Player] = [q]
	for t: int in 60:
		a3.step(party)
	check_eq(stag.hp, stag.hp_max() - 13, "the raised arrow on a rare creature")
	# No collection: as before.
	var bare: WorldData = WorldData.new(Vector2i(40, 30))
	bare.map_id = Config.MAP_SURFACE
	var a4: Arena = arena_for(bare)
	var b: Player = player(bare, "archer", Vector2(100, 100))
	a4.player_attack(b, &"bow", 0, [b] as Array[Player])
	check_eq(shot_damage(a4), 12, "no collection: 12")


func _landed_skill(a: Arena, p: Player, id: StringName) -> Skills.Landed:
	var party: Array[Player] = [p]
	p.action_aim = 0
	p.action_slot = 0
	p.action_target = Vector2(160, 100)
	p.action_skill_slot = Skills.slot_of(p.class_id(), id)
	return Skills.land(p, id, a, party)


func _check_arrow_skills() -> void:
	# [skill, entries, zeal, tier-1, want]: base 14, 8; the rain's own table.
	var rain: int = Skills.num_i(Skills.ARROW_RAIN, "damage") + 40 * Skills.num_i(Skills.ARROW_RAIN, "damage_per_focus_pct") / 100
	for row: Array in [[Skills.PIERCING_ARROW, 0, 0, false, 13], [Skills.PIERCING_ARROW, 7, 0, false, 14], [Skills.PIERCING_ARROW, 7, 20, false, 17],
			[Skills.FAN_SHOT, 0, 0, false, 8], [Skills.FAN_SHOT, 7, 0, false, 9], [Skills.FAN_SHOT, 0, 0, true, 12], [Skills.FAN_SHOT, 7, 0, true, 13],
			[Skills.FAN_SHOT, 7, 20, true, 16], [Skills.ARROW_RAIN, 0, 0, false, rain], [Skills.ARROW_RAIN, 7, 0, false, Collection.arrow_hit(rain)]]:
		var id: StringName = row[0]
		var entries: int = row[1]
		var pct: int = row[2]
		var t1: bool = row[3]
		var want: int = row[4]
		var d: WorldData = open_world()
		fill(d.collection, entries)
		var a: Arena = arena_for(d)
		var p: Player = player(d, "archer", Vector2(100, 100))
		if pct > 0:
			p.skills.zeal_pct = pct
			p.skills.zeal_ticks = 600
		p.inventory.add(&"bow_t1" if t1 else &"bow", 1)
		p.skills.resource = 40
		var r: Skills.Landed = _landed_skill(a, p, id)
		if not check(r.ok(), "%s lands: %s" % [id, r.why]):
			continue
		var got: int = r.damage
		if id == Skills.PIERCING_ARROW:
			got = r.shot.damage
		check_eq(got, want, "%s, %d entries, zeal %d, tier-1 %s" % [id, entries, pct, t1])
		for s: Arena.Shot in r.shots:
			check_eq(s.damage, want, "%s: every arrow" % id)
		if r.strike != null:
			check_eq(r.strike.damage, want, "%s: the strike's" % id)
	# The holy burst and the others are no arrows, for a cleric nor anyone.
	var d2: WorldData = open_world()
	fill(d2.collection, 8)
	var a2: Arena = arena_for(d2)
	var c: Player = player(d2, "cleric", Vector2(100, 100))
	c.inventory.add(&"holy_light", 1)
	check_eq(_landed_skill(a2, c, Skills.HOLY_BURST).damage, Skills.num_i(Skills.HOLY_BURST, "damage"), "the holy burst: as before")


# --- the all-classes benefit -----------------------------------------------------------------------------------

## What a knife of Config.HERETIC_DAMAGE takes off a player of `class_id` on a world with `entries` entries, wearing `armor` and its hat
## (&"" = none, `left` their durability).
func _knife(class_id: String, entries: int, armor: StringName, left: int = -1) -> int:
	var d: WorldData = open_world()
	fill(d.collection, entries)
	var p: Player = player(d, class_id, Vector2(100, 100))
	if not armor.is_empty():
		for id: StringName in [armor, Config.HAT_OF[armor]] as Array[StringName]:
			p.inventory.wear(ItemStack.new(id, 1, ItemDB.Grade.NONE, left if left >= 0 else Gear.max_durability(id)))
	p.take_hit(Config.HERETIC_DAMAGE, true)
	return Config.PLAYER_HP_MAX - p.vitals.hp


func _check_defence() -> void:
	check_eq(Config.HERETIC_DAMAGE, 12, "the knife")
	for class_id: String in Config.CLASSES:
		check_eq(_knife(class_id, 4, &""), 12, "%s, 4 entries, no armour" % class_id)
		check_eq(_knife(class_id, 5, &""), 11, "%s, 5 entries, no armour: 1 off" % class_id)
		check_eq(_knife(class_id, 5, &"armor_t1"), 7, "%s, 5 entries, tier-1: 4 + 1" % class_id)
	check_eq(_knife("archer", 4, &"armor_t1"), 8, "4 entries, tier-1: 4")
	check_eq(_knife("archer", 4, &"armor_rare"), 7, "4 entries, rare: 5")
	check_eq(_knife("archer", 5, &"armor_rare"), 6, "5 entries, rare: 5 + 1, half of it")
	check_eq(_knife("archer", 8, &"armor_rare"), 6, "8 entries: the same")
	check_eq(_knife("paladin", 5, &"armor_t1", 0), 11, "broken armour: only the world's")
	check_eq(Gear.after_armor(2, null, 1), 1, "half of 2")
	check_eq(Gear.after_armor(1, null, 1), 1, "a hit of 1 lands")
	check_eq(Gear.after_armor(0, null, 1), 0, "nothing stays nothing")
	check_eq(Gear.after_armor(12, null), 12, "no extra: as before")
	# Not a knife (armored false: poison, the fall): nothing off, as the armour's.
	var d: WorldData = open_world()
	fill(d.collection, 5)
	var p: Player = player(d, "archer", Vector2(100, 100))
	p.take_hit(12)
	check_eq(p.vitals.hp, Config.PLAYER_HP_MAX - 12, "an unarmoured kind of hit: whole")
	# The worn piece wears as before, none worn wears nothing.
	var q: Player = player(d, "archer", Vector2(100, 100))
	q.inventory.wear(ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 100))
	q.take_hit(12, true)
	check_eq(q.inventory.armor.durability, 100 - Config.GEAR_WEAR_PER_HIT, "the armour's wear as before")
	check_eq(Collection.defence_bonus(d), 1, "the world's defence")
	check_eq(Collection.defence_bonus(null), 0, "no world")
	# gear_on off (M7's rule): no armour rule at all.
	var off: Player = player(d, "archer", Vector2(100, 100))
	off.gear_on = false
	off.take_hit(12, true)
	check_eq(off.vitals.hp, Config.PLAYER_HP_MAX - 12, "gear off: whole")


# --- the world benefit --------------------------------------------------------------------------------------------

func _check_restock() -> void:
	check_eq(Config.SHOP_RESTOCK_TICKS, 10 * 60 * 60, "10 game minutes")
	check_eq(Config.COLLECTION_RESTOCK_TICKS, 7 * 60 * 60, "7 game minutes")
	var seven: int = 7 * 60 * 60
	var ten: int = 10 * 60 * 60
	var lit: Collection = Collection.new()
	fill(lit, 8)
	var dark: Collection = Collection.new()
	fill(dark, 7)
	check_eq(lit.restock_ticks(ten), seven, "lit: 7 minutes")
	check_eq(dark.restock_ticks(ten), ten, "not lit: 10")
	check_eq(lit.restock_ticks(100), 100, "a test's shorter period stays")
	check_eq(lit.restock_ticks(0), 0, "a shop that does not restock still does not")
	# The whole period, tick by tick.
	var s: Shop = Shop.new()
	for t: int in seven - 1:
		if s.step(lit):
			fail("restocked before 7 minutes (tick %d)" % t)
			break
	check_eq(s.restocks, 0, "none one tick before")
	check(s.step(lit), "on the tick")
	check(s.restocks == 1 and s.clock == 0, "the clock starts over")
	# Not lit: the old period.
	var s2: Shop = Shop.new()
	for t2: int in seven:
		if s2.step(dark):
			fail("restocked before 10 minutes")
			break
	check_eq(s2.restocks, 0, "7 minutes with 7 entries: none")
	s2.clock = ten - 1
	check(s2.step(dark), "10 minutes: restock")
	# No collection: as before.
	var s3: Shop = Shop.new()
	s3.clock = ten - 2
	check(not s3.step() and s3.step(), "no collection: 10 minutes")
	# A restock already running when it lights: the clock is kept. Before the new time: at 7 minutes.
	var s4: Shop = Shop.new()
	s4.clock = 5 * 60 * 60
	check(not s4.step(lit), "5 minutes in: not yet")
	s4.clock = seven - 1
	check(s4.step(lit), "at 7 minutes")
	# Past it already: the next tick, once, and then 7 minutes from there.
	var s5: Shop = Shop.new()
	s5.stock[&"holy_water"] = 0
	s5.clock = 8 * 60 * 60
	check(s5.step(lit), "8 minutes in when it lights: the next tick")
	check_eq(s5.restocks, 1, "one restock")
	check_eq(s5.left_of(&"holy_water"), Shop.offer_of(&"holy_water").cap, "the stock is back")
	check_eq(s5.clock, 0, "and the clock starts over")
	check(not s5.step(lit), "not again on the next")
	# The test hook's zero stays "never" (Shop.restock_ticks).
	var hook: int = Shop.restock_ticks
	Shop.restock_ticks = 0
	check(not Shop.new().step(lit), "never stays never")
	Shop.restock_ticks = hook


func _check_two_worlds() -> void:
	var a: WorldData = open_world()
	var b: WorldData = open_world()
	fill(a.collection, 7)
	check_eq(b.collection.count(), 0, "월드마다 독립: another world's starts empty")
	check_ne(a.collection, b.collection, "two objects")
	var p: Player = player(a, "archer", Vector2(100, 100))
	var q: Player = player(b, "archer", Vector2(100, 100))
	check_eq(Collection.arrow_damage(12, p), 13, "this world's benefit")
	check_eq(Collection.arrow_damage(12, q), 12, "not the other's")
	for slot: int in [Skills.Slot.IDENTITY, Skills.Slot.WEAPON]:
		var plain: int = Skills.num_i(Skills.kit_skill("archer", slot), "damage")
		var card: String = str(InfoCard.of_skill("archer", slot, null, p).blocks)
		check(card.contains("피해 %d" % Collection.arrow_hit(plain)) and str(InfoCard.of_skill("archer", slot, null, q).blocks).contains("피해 %d" % plain),
			"the skill's card tells the damage with the benefit (%d, not %d): %s" % [Collection.arrow_hit(plain), plain, card])


# --- recipes and the rare armour ------------------------------------------------------------------------------------

static func recipe_inputs(r: Crafting.Recipe) -> String:
	var parts: PackedStringArray = []
	for i: Crafting.Ingredient in r.inputs:
		parts.append("%s x%d" % ["/".join(i.items()), i.count])
	return ", ".join(parts)


func _check_recipes() -> void:
	var snare: Crafting.Recipe = Crafting.recipe(Capture.SNARE)
	if not check(snare != null, "the snare has a recipe"):
		return
	check_eq(snare.station, Crafting.WORKBENCH, "at the basic workbench")
	check_eq(snare.out_count, 2, "two snares")
	check_eq(recipe_inputs(snare), "planks/log x1, hide_worn/hide_fine x1", "wood and any hide")
	check_eq(snare.classes, PackedStringArray(["archer"]), "the archer's")
	var armor: Crafting.Recipe = Crafting.recipe(&"armor_rare")
	if not check(armor != null, "the armour has a recipe"):
		return
	check_eq(armor.station, Crafting.ANVIL, "at the anvil")
	check_eq(armor.out_count, 1, "one")
	check_eq(recipe_inputs(armor), "rare_essence x3, hide_fine x2", "● the rare material is required")
	check(armor.classes.is_empty(), "anyone's")
	# Appended: the indices before them keep their meaning.
	var n: int = Crafting.index_of(Config.ALTAR_UPGRADE)  # M12a: the altar upgrade comes after them (2-3: and the silver rows after that)
	check_eq(Crafting.index_of(Capture.SNARE), n - 3, "appended")
	check_eq(Crafting.index_of(&"armor_rare"), n - 2, "appended")
	check_eq(Crafting.index_of(&"repair_armor_rare"), n - 1, "its repair last (before M12a's altar upgrade)")
	check_eq(Crafting.index_of(&"stone_wall"), 26 + Config.GEAR_REPAIR_MATERIAL.size() - 6, "M7b's rows where they were")
	# Every mix of the snare's inputs, the archer's; the class rule.
	for wood: StringName in [&"planks", &"log"]:
		for hide: StringName in [&"hide_worn", &"hide_fine"]:
			var inv: Inventory = Inventory.new()
			inv.add(wood, 1)
			inv.add(hide, 1)
			check(Crafting.unlocked(snare, inv), "%s + %s unlocks it" % [wood, hide])
			for class_id: String in Config.CLASSES:
				if class_id != "archer":
					check_eq(Crafting.refusal(snare, class_id, inv), "archer only", "%s: not %s's" % [wood, class_id])
			check_eq(Crafting.refusal(snare, "archer", inv), "", "%s + %s: the archer's" % [wood, hide])
			var o: Crafting.Outcome = Crafting.craft(snare, "archer", inv)
			check(o.ok() and o.item == Capture.SNARE and o.count == 2, "made")
			check_eq(inv.count_of(Capture.SNARE), 2, "two snares")
			check_eq(inv.count_of(wood) + inv.count_of(hide), 0, "the inputs are gone")
	# With both kinds of hide the worn one goes, the whole one stays for the armour.
	var both: Inventory = Inventory.new()
	both.add(&"planks", 2)
	both.add(&"log", 2)
	both.add(&"hide_fine", 1)
	both.add(&"hide_worn", 1)
	check(Crafting.craft(snare, "archer", both).ok(), "made")
	check_eq(both.count_of(&"hide_fine"), 1, "the whole hide stays")
	check_eq(both.count_of(&"hide_worn"), 0, "the worn one went")
	check_eq(both.count_of(&"planks"), 1, "a plank went")
	check_eq(both.count_of(&"log"), 2, "the logs stay")
	check_eq(Crafting.shown_input(both, snare.inputs[0]), &"planks", "the panel shows what is held")
	check_eq(Crafting.shown_input(both, snare.inputs[1]), &"hide_fine", "the second of them too")
	check_eq(Crafting.shown_input(Inventory.new(), snare.inputs[1]), &"hide_worn", "none held: the first")
	# Missing, and locked.
	var part: Inventory = Inventory.new()
	check_eq(Crafting.refusal(snare, "archer", part), Crafting.WHY_LOCKED, "nothing seen: locked")
	part.add(&"log", 1)
	check(not Crafting.unlocked(snare, part), "wood alone: locked")
	part.add(&"hide_worn", 1)
	check(Crafting.unlocked(snare, part), "both seen: unlocked")
	part.remove(1, 1)
	check_eq(Crafting.refusal(snare, "archer", part), Crafting.WHY_MISSING, "seen, not held: missing")
	# armor_rare: the first-acquire rule (M6), both inputs.
	var inv2: Inventory = Inventory.new()
	check(not Crafting.unlocked(armor, inv2), "nothing seen: locked")
	inv2.add(&"hide_fine", 2)
	check(not Crafting.unlocked(armor, inv2), "the hide alone: locked")
	inv2.add(Config.RARE_MATERIAL, 2)
	check(Crafting.unlocked(armor, inv2), "the first rare material unlocks it")
	check(Crafting.shown_recipes(Crafting.ANVIL, inv2).has(armor), "the anvil shows it")
	check_eq(Crafting.refusal(armor, "paladin", inv2), Crafting.WHY_MISSING, "two of three: missing")
	inv2.add(Config.RARE_MATERIAL, 1)
	for class_id2: String in Config.CLASSES:
		var copy: Inventory = Crafting.copy_of(inv2)
		var o2: Crafting.Outcome = Crafting.craft(armor, class_id2, copy)
		check(o2.ok(), "%s may make it (any class)" % class_id2)
		check_eq(copy.count_of(&"armor_rare"), 1, "%s: one armour" % class_id2)
		check_eq(copy.count_of(Config.RARE_MATERIAL) + copy.count_of(&"hide_fine"), 0, "%s: its inputs gone" % class_id2)
		var made: ItemStack = copy.stack_at(0)
		check_eq(made.durability, Config.GEAR_DURABILITY[&"armor_rare"], "%s: at full durability" % class_id2)


func _check_rare_armour() -> void:
	check_eq(Config.ARMOR_DEFENCE[&"armor_rare"] + Config.ARMOR_DEFENCE[Config.HAT_OF[&"armor_rare"]], 5, "● R116: defence 5 with its hat, the silver's")
	check_eq(Config.ARMOR_DEFENCE[&"armor_t1"], Config.ARMOR_T1_DEFENCE, "the tier-1's stays")
	check(Config.GEAR_DURABILITY[&"armor_rare"] >= Config.GEAR_DURABILITY[&"armor_t1"], "at least the tier-1's durability")
	check_eq(Config.GEAR_DURABILITY[&"armor_rare"], 140, "140")
	check(Gear.is_armor(&"armor_rare"), "it goes in the armour slot")
	var inv: Inventory = Inventory.new()
	inv.add(&"armor_rare", 1)
	inv.select(0)
	check_eq(Gear.equip_refusal(inv, 0), "", "it can be put on")
	check_eq(Gear.equip(inv, 0), "", "put on")
	check_eq(Gear.defence(inv), 3, "its defence")
	# Wear: a knife, a death.
	check(Gear.wear_armor(inv), "a knife wears it")
	check_eq(inv.armor.durability, 139, "by the rule's point")
	check_eq(Gear.wear_on_death(inv, Gear.in_use(inv, "paladin")), 1, "a death wears it")
	check_eq(inv.armor.durability, 139 - ceili(140.0 * Config.GEAR_DEATH_WEAR_PCT / 100.0), "by the rule's share")
	# Broken: no defence, repaired with any hides at the anvil, the worn ones first.
	inv.armor.durability = 0
	check_eq(Gear.defence(inv), 0, "broken: none")
	var repair: Crafting.Recipe = Crafting.recipe(&"repair_armor_rare")
	if not check(repair != null, "it has a repair"):
		return
	check(repair.is_repair() and repair.repair == &"armor_rare" and repair.station == Crafting.ANVIL, "at the anvil")
	check_eq(repair.inputs[0].items(), [&"hide_worn", &"hide_fine"] as Array[StringName], "its materials")
	check_eq(repair.inputs[0].count, Config.GEAR_REPAIR_COST_ANYONE, "anyone's cost")
	inv.add(&"hide_fine", 2)
	check_eq(Crafting.shown_input(inv, repair.inputs[0]), &"hide_fine", "the panel shows the hides it holds")
	inv.add(&"hide_worn", 1)
	inv.seen[&"armor_rare"] = true
	check_eq(Crafting.parts(inv, repair.inputs[0]), [[&"hide_worn", 1], [&"hide_fine", 1]] as Array[Array], "the row shows one of each")
	var o: Crafting.Outcome = Crafting.craft(repair, "miner", inv)
	check(o.ok(), "repaired: %s" % o.why)
	var poor: Inventory = Inventory.new()  # never had a whole hide
	poor.wear(ItemStack.new(&"armor_rare", 1, 0, 5))
	poor.add(&"hide_worn", 1)
	check_eq(Crafting.parts(poor, repair.inputs[0]), [[&"hide_worn", 2]] as Array[Array], "one worn hide: the row asks for two of them")
	check_eq(Crafting.refusal(repair, "miner", poor), Crafting.WHY_MISSING, "one is not enough")
	poor.add(&"hide_worn", 1)
	check(Crafting.shown_recipes(Crafting.ANVIL, poor).has(repair) and Crafting.craft(repair, "miner", poor).ok(), "two worn hides alone do it")
	check(poor.armor.durability == 140 and poor.count_of(&"hide_worn") == 0, "whole, both gone")
	check_eq(inv.armor.durability, 140, "full again")
	check_eq([inv.count_of(&"hide_worn"), inv.count_of(&"hide_fine")], [0, 1], "the worn hide went first, then a whole one")
	# The shop neither sells it nor buys it, and the wire's slot carries it.
	check_eq(Shop.pays_for(&"armor_rare"), 0, "he does not buy it")
	check_eq(Shop.price_of(&"armor_rare"), -1, "he does not sell it")
	check_eq(Shop.price_of(Config.RARE_MATERIAL), -1, "nor the material")
	check_eq(Shop.price_of(Capture.SNARE), -1, "nor the snare")
	check_eq(Shop.pays_for(Capture.SNARE), 0, "he does not buy a snare")
	check(Shop.pays_for(Config.RARE_MATERIAL) > Shop.pays_for(&"hide_fine"), "the material is worth more than a hide")


# --- the panel ---------------------------------------------------------------------------------------------------------

# --- what the players of a class did --------------------------------------------------------------------------------------

func _check_deeds() -> void:
	var d: WorldData = open_world()
	var c: Collection = d.collection
	var a: Arena = arena_for(d)
	a.kinds_on = true
	# Only that class's, up to the row's count; the row is then the world's.
	c.did("miner", &"purify", 5)
	check_eq(c.progress_of(&"paladin_purify"), 0, "a miner's holy water is no paladin's")
	c.did("paladin", &"purify", 199)
	check(c.progress_of(&"paladin_purify") == 199 and not c.has(&"paladin_purify"), "199 of 200")
	c.did("paladin", &"purify", 9)
	check(c.has(&"paladin_purify") and c.count_at(Collection.number_of(&"paladin_purify")) == 200, "two hundred: it is registered, the count stops")
	check_eq(c.take_fresh(), [&"paladin_purify"] as Array[StringName], "news once")
	var copy: Collection = Collection.new()
	copy.counts_here = false
	copy.did("paladin", &"purify", 200)
	copy.settle([d] as Array[WorldData])
	check(copy.count() == 0 and copy.counts() == Collection.new().counts(), "a guest's copy counts nothing by itself")
	# The taunt, the slam and the burst: a foe once for each row.
	var pal: Player = player(d, "paladin", Vector2(100, 100))
	var miner: Player = player(d, "miner", Vector2(100, 100))
	var cleric: Player = player(d, "cleric", Vector2(100, 100))
	var herb: Player = player(d, "herbalist", Vector2(100, 100))
	var all: Array[Player] = [pal, miner, cleric, herb]
	var one: HereticSim = a.spawn_heretic(Vector2(118, 100))
	var two: HereticSim = a.spawn_heretic(Vector2(100, 118))
	for h: HereticSim in [one, two] as Array[HereticSim]:
		h.hp = 1000
	for k: int in 2:
		a.taunt(pal, 60.0, 60)
		a.slam(miner, 60.0, 1, 0.0)
		a.area_hit(cleric, Vector2(100, 100), 60.0, 1, Arena.BurstKind.HOLY)
	check_eq([c.progress_of(&"paladin_taunt"), c.progress_of(&"miner_slam"), c.progress_of(&"cleric_burst")], [2, 2, 2], "two foes, twice each: two")
	# An elite is everyone's who hit or taunted it, once, whoever kills it.
	var elite: HereticSim = a.spawn_heretic(Vector2(118, 110))
	elite.elite = true
	a.pull(elite, pal.get_instance_id(), 60)
	a.hit_heretic(elite, 100000, miner.get_instance_id())
	check_eq(c.progress_of(&"paladin_elite"), 1, "the miner's blow, the paladin's too")
	var alone: HereticSim = a.spawn_heretic(Vector2(118, 110))
	alone.elite = true
	a.hit_heretic(alone, 100000, miner.get_instance_id())
	check_eq(c.progress_of(&"paladin_elite"), 1, "one no paladin touched is not his")
	# The heal, the blessing.
	miner.vitals.hp = Config.PLAYER_HP_MAX - 10
	cleric.action_skill_target = miner.get_instance_id()
	check(Skills.land(cleric, Skills.HEAL, a, all).ok(), "setup: the heal lands")
	check_eq(c.progress_of(&"cleric_heal"), 10, "what it gave back")
	pal.vitals.hp = Config.PLAYER_HP_MAX - 3
	var z: Arena.Zone = a.add_zone(Arena.ZoneKind.BLESSING, Vector2(100, 100), 60.0, 60, 10, 5, cleric.get_instance_id(), cleric.get_instance_id())
	a._pulse(z, all)
	check_eq(c.progress_of(&"cleric_heal"), 13, "and the blessing's")
	# The flask: foes once, a friend each time it does something for him, never oneself.
	for k: int in 2:
		for q: Player in all:
			q.vitals.hp = Config.PLAYER_HP_MAX - 50
		for item: StringName in [&"potion_poison", &"potion_healing"]:
			var f: Arena.Flask = Arena.Flask.new()
			f.item = item
			f.grade = ItemDB.Grade.COMMON
			f.owner_id = herb.get_instance_id()
			a._splash(f, Vector2(108, 108), [pal, herb] as Array[Player])
	check_eq(c.progress_of(&"herbalist_throw"), 4, "two foes once each, the paladin twice, not the herbalist")
	# A day's prayers count once, whichever cleric's.
	d.progress = WorldProgress.new()
	var pr: Prayer = Prayer.new()
	pr.setup(d, 1)
	pr._led(miner)
	pr._led(cleric)
	pr._led(cleric)
	check_eq(c.progress_of(&"cleric_pray"), 1, "one a day")
	d.progress.marks = 0
	pr._led(cleric)
	check_eq(c.progress_of(&"cleric_pray"), 2, "and the next day's")
	# The herbs and the potions, by the class that does it.
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(6, 6), 0)
	check(herb.inventory.add(&"wild_healing", 40) == 0, "setup: herbs")
	var brewed: int = 0
	for r: Crafting.Recipe in Crafting.recipes():
		if brewed == 0 and r.output == &"potion_healing" and Crafting.refusal(r, "herbalist", herb.inventory, null, d).is_empty():
			check(Crafting.craft(r, "herbalist", herb.inventory, null, d).ok() and Crafting.craft(r, "paladin", herb.inventory, null, d) != null, "setup: brewed")
			brewed = r.out_count
	check(brewed > 0 and c.progress_of(&"herbalist_brew") == brewed, "the potions a herbalist made (%d)" % brewed)
	c.did("herbalist", &"gather", 30)
	check(c.has(&"herbalist_gather"), "thirty herbs")


## The second tier's: in the second dungeon alone, or wherever it is done.
func _check_second_tier() -> void:
	var up: WorldData = open_world()
	var c: Collection = up.collection
	var deep: WorldData = open_world()
	deep.map_id = Config.MAP_DUNGEON2
	deep.collection = c
	var got: Array[int] = []
	for d: WorldData in [up, deep] as Array[WorldData]:
		var a: Arena = arena_for(d)
		a.kinds_on = true
		var pal: Player = player(d, "paladin", Vector2(100, 100))
		var miner: Player = player(d, "miner", Vector2(100, 100))
		var cleric: Player = player(d, "cleric", Vector2(100, 100))
		var herb: Player = player(d, "herbalist", Vector2(100, 100))
		var elite: HereticSim = a.spawn_heretic(Vector2(118, 110))
		elite.elite = true
		a.hit_heretic(elite, 100000, pal.get_instance_id())
		miner.vitals.hp = Config.PLAYER_HP_MAX - 10
		cleric.action_skill_target = miner.get_instance_id()
		check(Skills.land(cleric, Skills.HEAL, a, [miner, cleric] as Array[Player]).ok(), "setup: the heal lands")
		# Poison in it as it falls, by the poison or by anyone's blow; none in it: not hers.
		for k: int in 3:
			var foe: HereticSim = a.spawn_heretic(Vector2(118, 110))
			foe.hp = 1
			if k < 2:
				a.poison_heretic(foe, 5, 60, herb.get_instance_id())
			if k == 0:
				a._poison_damage(foe, 5)
			else:
				a.hit_heretic(foe, 100, miner.get_instance_id())
			check(not foe.alive(), "setup: it fell")
		var root: HereticSim = a.spawn_heretic(Vector2(118, 100), HereticSim.ROOT)
		root.hp = 1000
		for k: int in 2:
			check_eq(a.dig_roots(miner, &"pickaxe", Aim.feet_cell(root.pos)), 1, "setup: dug at")
		for id: StringName in [&"paladin_corrupted", &"cleric_deep_heal", &"herbalist_poison", &"miner_root"]:
			got.append(c.progress_of(id))
	check_eq(got, [0, 0, 0, 0, 1, 10, 2, 1] as Array[int], "only below; the root once")
	check(c.progress_of(&"paladin_elite") == 2 and c.progress_of(&"cleric_heal") == 20, "the first tier's: anywhere")
	# Fires and pools put out, and crops.
	var a_up: Arena = arena_for(up)
	var healer: Player = player(up, "cleric", Vector2(100, 100))
	a_up.fires.append(Arena.Fire.new())
	a_up.fires[0].pos = Vector2(100, 100)
	a_up.fires[0].radius = 10.0
	a_up.douse_fires(Vector2(100, 100), 24.0, healer.get_instance_id())
	check(a_up.fires.is_empty() and c.progress_of(&"cleric_douse") == 1, "a fire a cleric put out")
	c.did("miner", &"reap", 5)
	c.did("herbalist", &"reap", 5)
	check(c.progress_of(&"herbalist_reap") == 5 and c.progress_of(&"crops_reaped") == 10, "crops a herbalist reaped, and everybody's")
	# What lies behind a door still shut shows its name alone.
	var row: Dictionary = Collection.row_of(&"miner_root")
	check(Collection.shut(row, 0) and not Collection.shut(row, Config.ENTRANCE2_TIER) and not Collection.shut(Collection.row_of(&"miner_pillar"), 0), "shut until the altar opens it")
	check(InfoCard.of_entry(row, c, 0).blocks.size() < InfoCard.of_entry(row, c, 1).blocks.size(), "its card: the name, and that it is shut")
	for id: StringName in [&"take_silver_stag", &"take_ash_owl"] as Array[StringName]:
		check(Collection.shut(Collection.row_of(id), 0) and not Collection.shut(Collection.row_of(id), 1), "%s: a creature that does not come yet" % id)
	check(not Collection.shut(Collection.row_of(&"take_lamp_fox"), 0) and not Collection.shut(Collection.row_of(&"hunt_deer"), 0), "the others do")


## The third tier's rows: two more on each class's page where there is a third way down, and not a trace of them where there is none.
func _check_third_tier() -> void:
	for third: bool in [false, true]:
		var d: WorldData = open_world()
		if third:
			d.put_placeable(Rect2i(2, 2, 2, 2), WorldData.PLACEABLE_ENTRANCE3)
		var c: Collection = d.collection
		c.look_at(d)
		check_eq([c.third, c.there_are()], [third, 45 if third else 35], "a third way down %s: so many entries" % third)
		for id: String in [""] + Array(Config.CLASSES):
			check_eq(c.rows_on(id).size(), 10 if id.is_empty() else 7 if third else 5, "a third way down %s: page %s" % [third, id])
		# The captures count from the altar's second tier on, and the page's first three do as ever.
		c.note_capture(&"lamp_fox", 1)
		check_eq([c.progress_of(&"first_rare_essence"), c.progress_of(&"archer_third")], [1, 0], "a capture before the second tier")
		c.note_capture(&"lamp_fox", 2)
		check_eq([c.progress_of(&"first_rare_essence"), c.progress_of(&"archer_third")], [2, int(third)], "a third way down %s: and after it" % third)
		# What is done below counts below.
		for map: int in [Config.MAP_DUNGEON2, Config.MAP_DUNGEON3]:
			for row: Dictionary in Config.COLLECTION_ENTRIES:
				if row.get("at", -1) == Config.MAP_DUNGEON3:
					var page: String = row["page"]
					var what: StringName = row["what"]
					c.did(page, what, 2, 0, map, 2)
		for id: StringName in [&"paladin_third", &"paladin_third_elite", &"archer_third_elite", &"miner_third", &"cleric_third", &"herbalist_third"] as Array[StringName]:
			check_eq(c.progress_of(id), 2 if third else 0, "a third way down %s: %s, counted there alone" % [third, id])
		c.did("miner", &"dig", 298, 0, Config.MAP_DUNGEON3, 2)
		check_eq([c.has(&"miner_third"), c.page_count("miner")], [third, int(third)], "a third way down %s: registered, on his page" % third)
	# A swing of his pickaxe down there is one of them.
	var below: WorldData = cave(2, 0)
	below.map_id = Config.MAP_DUNGEON3
	var col: Collection = Collection.new()
	below.collection = col
	col.third = true
	for k: int in 8:
		for e: EditLog.WorldEdit in Mining.strike(below, Arena.spawn_feet(Vector2i(5, 6)), "miner", Inventory.new(), Vector2i(5, 5)).edits:
			EditLog.apply_to_data(below, e)
	check(col.progress_of(&"miner_third") > 0 and col.progress_of(&"miner_third") == col.progress_of(&"miner_dig"), "what he mined there")
	# The cards: shut until the altar is there, the captures' with from when.
	for id: StringName in [&"miner_third", &"archer_third"] as Array[StringName]:
		var row: Dictionary = Collection.row_of(id)
		check(Collection.shut(row, 1) and not Collection.shut(row, 2), "%s: shut until tier 2" % id)
		check(InfoCard.of_entry(row, col, 1).says(NamesKo.entry_shut(row)) and InfoCard.of_entry(row, col, 2).says(NamesKo.entry_how(row)), "%s: its card" % id)
	check(NamesKo.entry_shut(Collection.row_of(&"archer_third")).contains("2단계"), "the captures': from when")
	check(CollectionPanel.has_heading("miner") and not CollectionPanel.has_heading("miner", true), "no room for the heading over two rows of cells")
	# Down from any cell of the first row, on a page whose second has but two.
	var panel: CollectionPanel = CollectionPanel.new()
	_nodes.append(panel)
	panel.collection = col
	for third: bool in [true, false]:
		col.third = third
		var to: Array[int] = []
		for from: int in [0, 1, 2, 4]:
			panel.turn_to("miner", from)
			panel.move_selection(CollectionPanel.COLUMNS)
			to.append(panel.selected)
		check_eq(to, [5, 6, 6, 6] if third else [0, 1, 2, 4], "a third way down %s: down from the first row" % third)


## Everybody's page: whoever does it, and what the world itself shows was done.
func _check_everybodys() -> void:
	var d: WorldData = open_world()
	var c: Collection = d.collection
	c.did("miner", &"reap", 12)
	c.did("cleric", &"reap", 8)
	check(c.has(&"crops_reaped") and not c.has(&"herbalist_gather"), "twenty tiles of crops, whoever reaped them")
	var a: Arena = arena_for(d)
	a.kinds_on = true
	var plain: HereticSim = a.spawn_heretic(Vector2(118, 110))
	a.hit_heretic(plain, 100000, 0)
	check(not c.has(&"elite_down"), "a plain one is no elite")
	var elite: HereticSim = a.spawn_heretic(Vector2(118, 110))
	elite.elite = true
	a.hit_heretic(elite, 100000, 0)
	check(c.has(&"elite_down") and c.progress_of(&"paladin_elite") == 0, "an elite that fell to nobody's blow: everybody's, not the paladin's")
	# A world that had counted past what a row asks for now has it.
	var heal: int = Collection.number_of(&"cleric_heal")
	c.put_count(heal, Collection._need(heal) + 50)
	c.put_count(Collection.number_of(&"herbalist_throw"), Collection._need(Collection.number_of(&"herbalist_throw")) - 1)
	c.settle([d, null] as Array[WorldData])
	check(c.has(&"cleric_heal") and not c.has(&"herbalist_throw"), "counted past it before: registered; one short: not")
	# A ruin and the favours are read from the world, also those from before there were such rows; a surface alone is enough.
	d.progress = WorldProgress.new()
	d.progress.tales = {&"farmer": 3, &"smith": 1}
	c.settle([d, null] as Array[WorldData])
	check(c.progress_of(&"favours_done") == 4 and not c.has(&"favours_done") and not c.has(&"shrine_broken"), "four favours, whoever's; no ruin")
	d.progress.tales[&"smith"] = 2
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(9, 9), WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	c.settle([d, null] as Array[WorldData])
	check(c.has(&"favours_done") and c.has(&"shrine_broken") and c.count_at(Collection.number_of(&"favours_done")) == 5, "the fifth, and a shrine in ruins")
	# A dish is everybody's, no potion.
	var cook: Inventory = Inventory.new()
	for r: Crafting.Recipe in Crafting.recipes():
		if Meal.is_dish(r.output) and c.progress_of(&"dishes_made") == 0:
			for ing: Crafting.Ingredient in r.inputs:
				cook.add(ing.items()[0], ing.count)
			check(Crafting.craft(r, "archer", cook, null, d).ok(), "setup: %s" % r.output)
			check(c.progress_of(&"dishes_made") == r.out_count and c.progress_of(&"herbalist_brew") == 0, "a dish, and no potion")


## A cave of `n` rock tiles, `iron` of them iron.
static func cave(n: int, iron: int) -> WorldData:
	var d: WorldData = WorldData.new(Vector2i(60, 40))
	d.map_id = Config.MAP_DUNGEON
	for i: int in n:
		var at: Vector2i = Vector2i(5 + i, 5)
		d.set_value(WorldData.Layer.WALL, at, Walls.pack(Walls.KIND_ROCK, 0))
		d.set_value(WorldData.Layer.ORE, at, Walls.ORE_IRON if i < iron else Walls.ORE_NONE)
	return d


func _check_settled() -> void:
	# The pickaxe: rock and ore, the iron for itself, by a miner.
	var d: WorldData = cave(3, 1)
	d.collection = Collection.new()
	var c: Collection = d.collection
	for class_id: String in ["paladin", "miner"]:
		for k: int in 8:
			var x: int = 5 if class_id == "miner" else 7
			for e: EditLog.WorldEdit in Mining.strike(d, Arena.spawn_feet(Vector2i(x, 6)), class_id, Inventory.new(), Vector2i(x, 5)).edits:
				EditLog.apply_to_data(d, e)
	check(d.layers[WorldData.Layer.WALL].count(0) == d.layers[WorldData.Layer.WALL].size(), "setup: all three dug")
	check(c.progress_of(&"miner_dig") == 2 and c.progress_of(&"miner_iron") == 1, "the miner's two tiles, one of them iron (%s)" % c.describe_counts())
	# What a world runs out of: with none left the row is full.
	var top: WorldData = open_world()
	top.collection = c
	c.settle([top, null] as Array[WorldData])
	c.settle([top, cave(0, 0)] as Array[WorldData])
	check(not c.has(&"miner_iron"), "a dungeon that is not here or not made yet is not one without iron")
	check(not Collection.new().has(&"paladin_purify"), "setup")
	c.settle([top, cave(4, 2)] as Array[WorldData])
	check(not c.has(&"miner_iron"), "iron left")
	c.settle([top, cave(4, 0)] as Array[WorldData])
	check(c.has(&"miner_iron") and c.has(&"paladin_purify"), "no iron and no corruption left anywhere: both rows are full")
	var ash: Collection = Collection.new()
	top.set_value(WorldData.Layer.CORRUPTION, Vector2i(9, 9), 1)
	ash.settle([top, cave(4, 0)] as Array[WorldData])
	check(ash.has(&"miner_iron") and not ash.has(&"paladin_purify"), "a corrupted tile left")
	check(Collection.new().bits() != ash.bits() and ash.take_lit().is_empty(), "one entry lights nothing")


## Rows of a class that is only being tried: known to a file and the wire by numbers of their own, in no count and no benefit, on a page only it has.
func _check_tried() -> void:
	var was: Array = Collection.test_entries
	Collection.test_entries = [{"id": &"try_one", "page": "thief", "tier": 1, "unit": "achievement", "how": "deed", "what": &"chain", "count": 2, "pic": &"flurry"}]
	var c: Collection = Collection.new()
	c.did("thief", &"chain")
	check(c.progress_of(&"try_one") == 1 and c.count_at(Collection.TEST_ROWS_AT) == 1, "it counts, at its own number")
	c.did("thief", &"chain")
	check(c.has(&"try_one") and c.count() == 0 and Collection.total() == Config.COLLECTION_ENTRIES.size(), "registered, in no count")
	var sent: NetProtocol.RowsState = NetProtocol.decode_rows(NetProtocol.encode_rows(c, Collection.all_rows()))
	check(sent.ok and sent.rows[-1] == Collection.TEST_ROWS_AT and sent.registered[-1] == 1, "the wire knows it")
	check(Collection.bits_known(c.bits()), "a file too")
	var panel: CollectionPanel = CollectionPanel.new()
	panel.mine = "paladin"
	check(not panel.pages().has("thief"), "nobody else sees its page")
	panel.mine = "thief"
	check_eq(panel.pages()[-1], "thief", "it does")
	panel.free()
	var bits: PackedByteArray = c.bits()
	Collection.test_entries = was
	check(not Collection.bits_known(bits), "a build without it does not know the row")


func _check_panel_layout() -> void:
	var view: Vector2i = Config.VIEW_SIZE
	var p: Rect2i = CollectionPanel.panel_rect_for(view)
	check(Rect2i(Vector2i.ZERO, view).encloses(p), "the panel fits the view (%s)" % p)
	var hotbar_top: int = Hud.slot_origin(0, Config.HOTBAR_SLOTS, view).y
	check(p.end.y < hotbar_top, "above the hotbar")
	check(not p.has_point(view / 2) and not p.has_point(view / 2 - Vector2i(0, 24)), "clear of the player in the view's middle (nothing pauses behind it)")
	check_eq(CollectionPanel.rows(), 2, "two rows: everybody's ten")
	var seen: Array[Rect2i] = []
	var rows: Array = Config.COLLECTION_ENTRIES
	for j: int in Config.CLASSES.size() + 2:  # with a class being tried
		seen.append(CollectionPanel.tab_rect(j, view))
	for i: int in CollectionPanel.rows() * CollectionPanel.COLUMNS:
		seen.append(CollectionPanel.cell_rect(i, view))
	for i: int in seen.size():
		check(p.encloses(seen[i]), "tab or cell %d inside the panel" % i)
		for k: int in i:
			check(not seen[i].intersects(seen[k]), "tab or cell %d overlaps none" % i)
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		var img: Image = CollectionPanel.picture_of(row)
		check(img != null and img.get_width() <= CollectionPanel.CELL - 2 and img.get_height() <= CollectionPanel.CELL - 2,
			"%s's picture fits its cell (%s)" % [row["id"], img.get_size()])
		var shadow: Image = CollectionPanel.shadow_of(img)
		var drawn: int = 0
		var wrong: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				if img.get_pixel(x, y).a8 >= 128:
					drawn += 1
					if shadow.get_pixel(x, y) != CollectionPanel.SILHOUETTE:
						wrong += 1
		check(drawn > 20, "%s draws something" % row["id"])
		check_eq(wrong, 0, "%s: its silhouette is one dark colour" % row["id"])
	var kills: int = 7
	check(CollectionPanel.cell_rect(kills, view).encloses(CollectionPanel.bar_rect(kills, view)), "a cell's bar inside it")
	var cell: Rect2i = CollectionPanel.cell_rect(kills, view)
	for k: int in 10:
		var pip: Rect2i = CollectionPanel.pip_rect(kills, k, 10, view)
		check(cell.encloses(pip), "pip %d inside its cell" % k)
		for k2: int in k:
			check(not pip.intersects(CollectionPanel.pip_rect(kills, k2, 10, view)), "pips %d and %d apart" % [k, k2])
	for id: String in [""] + Array(Config.CLASSES) + [Thief.ID]:
		check(UiText.width("%s · %s" % [CollectionPanel.TITLE, NamesKo.page(id)]) + UiText.width("10/10") + 6 <= p.size.x - 2 * CollectionPanel.PAD, "the header has room for %s" % NamesKo.page(id))
	for j: int in CollectionPanel.BENEFIT_LINES:
		var b: Rect2i = CollectionPanel.benefit_rect(j, view)
		check(p.encloses(b), "benefit %d inside the panel" % j)
		check(b.position.y >= CollectionPanel.cell_rect(kills, view).end.y, "benefit %d under the cells" % j)
		check(b.size.x >= 28, "room for the mark and its count")
	var heading: Rect2i = Rect2i(CollectionPanel.heading_at(view), Vector2i(UiText.width(NamesKo.BENEFITS_FOR), UiText.LINE))
	check(p.encloses(heading) and not heading.intersects(CollectionPanel.benefit_rect(0, view)), "what the benefits are for stands over them")
	for id: String in [""] + Array(Config.CLASSES):
		check_eq(CollectionPanel.has_heading(id), not range(Collection.page_rows(id).size()).any(func(i: int) -> bool: return CollectionPanel.cell_rect(i, view).intersects(heading)),
			"page %s: only where no cell is" % id)
	for which: StringName in Collection.benefits():
		check(CollectionPanel.mark_texture(which).get_size() == Vector2(16, 16), "%s's mark" % which)
		var need: int = Collection.needed_for(which)
		check(CollectionPanel.waits_text(which, need - 1).ends_with("1개 더") and CollectionPanel.waits_text(which, need) == NamesKo.BENEFIT_HELD
			and CollectionPanel.waits_text(which, need + 3) == NamesKo.BENEFIT_HELD, "%s's line counts down to its own number, and is his from there on" % which)
		_check_card(which, need)


## The card of benefit `which`'s line: in full, with every number, what it takes, and that he has it.
func _check_card(which: StringName, need: int) -> void:
	var col: Collection = Collection.new()
	var before: InfoCard.Content = InfoCard.of_benefit(which, col)
	check(not str(before.blocks).contains("{") and before.says(NamesKo.benefit_does(which)), "%s: told in full: %s" % [which, before.blocks])
	check(before.says(NamesKo.benefit_takes(which, need)) and NamesKo.benefit_takes(which, need).contains("%d개" % need) and before.says(NamesKo.deeds_now(0)), "%s: and what it takes" % which)
	if Config.CLASSES.has(String(which)):
		col.put_test_page(String(which))
	else:
		col.put_test(need, 0)
	check(col.benefit(which) and InfoCard.of_benefit(which, col).says(NamesKo.BENEFIT_TAKEN), "%s: he has it" % which)
	check(InfoCard.height_of(before, InfoCard.rows_of(before).size()) <= InfoCard.BESIDE_MAX_H, "%s: its card fits beside the panel" % which)


## The mouse or the pad on a benefit's line: its card; the keys that go along the entries take it off again.
func _check_pointed(panel: CollectionPanel, view: Vector2i) -> void:
	var shown: Array[StringName] = panel.shown_benefits()
	for j: int in shown.size():
		panel.point_at(Rect2(CollectionPanel.benefit_rect(j, view)).get_center())
		check_eq(panel.pointed, shown[j], "line %d is %s's" % [j, shown[j]])
	panel.move_selection(1)
	check_eq(panel.pointed, &"", "the keys go on along the entries")
	panel.point_at(Rect2(CollectionPanel.cell_rect(0, view)).get_center())
	check_eq(panel.pointed, &"", "a cell is no benefit's")


func _main() -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.arenas[Config.MAP_SURFACE].spawning = false
	main.arenas[Config.MAP_DUNGEON].spawning = false
	main.spawn("archer")
	main.player.local_input = false
	return main


## A key pressed (an InputEventAction, the way Main reads it).
static func press(main: Main, action: StringName) -> void:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = true
	main._unhandled_input(e)


## M11 review: what an ally holds counts too.
func _check_ally_bag() -> void:
	var main: Main = await _main()
	var col: Collection = main.world_collection()
	var ally: Player = main.add_ally("miner", false)
	ally.inventory.add(&"hide_fine", 1)
	check(not col.has(&"first_hide_fine"), "main: not yet")
	main.step_creatures()
	check(col.has(&"first_hide_fine"), "main: the first whole hide, in an ally's bag")


func _check_main() -> void:
	var main: Main = await _main()
	var col: Collection = main.world_collection()
	check(col != null, "main: a collection")
	check_eq(col.count(), 0, "main: it starts empty")
	check_eq(main.worlds[Config.MAP_DUNGEON].data.collection, col, "main: the same object on the dungeon's data")
	check_eq(main.arenas[Config.MAP_SURFACE].herd.data.collection, col, "main: the herd reaches it")
	# Death: the collection stays.
	var p: Player = main.player
	var herd: Creatures = main.arenas[Config.MAP_SURFACE].herd
	var hare: CreatureSim = herd.spawn(&"hare", main.world.data.altar_center_px() + Vector2(0.0, Config.safe_radius_px() + 60.0))
	herd.hit(hare, hare.hp, p.get_instance_id())
	main.step_creatures()
	check(col.has(&"hunt_hare"), "main: registered")
	check(col.take_fresh().is_empty(), "main: taken for the log")
	p.inventory.add(&"hide_fine", 4)
	main.step_creatures()
	check(col.has(&"first_hide_fine"), "main: the first whole hide in the local player's bag")
	p.take_hit(Config.PLAYER_HP_MAX)
	for t: int in Config.DOWN_TICKS + Config.RESPAWN_TICKS + 4:
		p.begin_tick()
		p.step_frame(NetProtocol.InputFrame.new(), TICK)
		if p.vitals.alive():
			break
	check(p.vitals.alive(), "main: dead and back")
	check_eq(col.count(), 2, "main: a death loses nothing")
	check_eq(main.world_collection(), col, "main: the same collection")
	# The dungeon: the benefits reach a player there.
	fill(col, 8)
	main.step_creatures()
	main.travel(Config.MAP_DUNGEON)
	check_eq(Collection.of(p.data), col, "main: below, the same collection")
	check_eq(Collection.arrow_damage(12, p), 13, "main: the arrows below")
	check_eq(Collection.defence_bonus(p.data), 1, "main: the defence below")
	main.travel(Config.MAP_SURFACE)
	check_eq(col.count(), 8, "main: back up, all of it")
	# The world benefit through Main's clock.
	var sh: Shop = main.world_shop()
	sh.clock = Config.COLLECTION_RESTOCK_TICKS - 1
	var before: int = sh.restocks
	main.step_shop()
	check_eq(sh.restocks, before + 1, "main: the shop's clock reads the world benefit")
	# His arrows were lit by any three rows once: the archer of such a world is told what they ask for now (kept over a save: tests/test_save_main.gd).
	var old: Collection = Collection.new()
	old.note_kill(&"hare")
	old.note_kill(&"deer")
	old.note_capture(&"lamp_fox")
	check(old.count() == 3 and not old.arrows_dimmed(), "rows entered by this build are none of that time")
	for i: int in 3:
		old.put_count(i, 0)
	check(old.arrows_dimmed(), "three from before the pages: they have no count")
	main.world.data.collection = old
	for t: int in 2 * Config.COLLECTION_LOOK_TICKS + 1:
		main._ticks_run = t
		main._say_arrows()
	var said: String = NamesKo.arrows_dimmed(old.page_count("archer"))
	check(main.hud._note_texts.count(said) == 1 and UiText.width(said) <= Config.VIEW_SIZE.x - 16, "told once, in one line: %s" % said)
	check(not old.arrows_dimmed() and old.count() == 3, "and never again, the rows as they were")
	main.world.data.collection = col
	# A world swapped in (tests, a client gone offline) gets its own collection with its arena.
	var other: WorldData = SurfaceGen.generate(2)
	main.world.load_data(other)
	check(main.ensure_combat(Config.MAP_SURFACE), "main: the arena of the new data")
	check(other.collection != null and other.collection != col, "main: another world, another collection")
	check_eq(other.collection.count(), 0, "main: empty")
	check(other.rare_zone != null, "main: and its own zone")
	main.get_parent().remove_child(main)
	main.free()


func _check_panel() -> void:
	var main: Main = await _main()
	var p: Player = main.player
	var panel: CollectionPanel = main.hud.collection
	check(not main.collection_open(), "closed at the start")
	check(InputMap.has_action(&"collection"), "the key's action")
	var keys: Array[InputEvent] = InputMap.action_get_events(&"collection")
	var key: InputEventKey = keys[0] as InputEventKey
	check_eq(key.physical_keycode, KEY_K, "K")
	press(main, &"collection")
	check(main.collection_open() and panel.visible, "K opens it")
	check_eq([panel.page, panel.selected, panel.selected_row()["id"]], ["archer", 0, &"take_lamp_fox"], "on the archer's own page")
	_check_pointed(panel, main.hud.view_size())
	panel.point_at(Rect2(CollectionPanel.benefit_rect(1, main.hud.view_size())).get_center())
	check_eq(main.hud.card_now().title, NamesKo.benefit(&"all"), "the card is that line's")
	for j: int in CollectionPanel.BENEFIT_LINES:
		check(main.hud.pad_targets().has(CollectionPanel.benefit_rect(j, main.hud.view_size())), "the pad comes to line %d" % j)
	panel.selected = 0
	panel.pointed = &""
	press(main, &"move_left")
	check_eq([panel.page, panel.selected], ["miner", 4], "left of the first cell: the page before, its last one")
	press(main, &"move_right")
	press(main, &"move_down")
	check_eq([panel.page, panel.selected], ["archer", 0], "and back; with no row below, down stays")
	for i: int in 4:
		press(main, &"move_right")
	check_eq([panel.page, panel.selected], ["archer", 4], "to its last")
	press(main, &"move_right")
	check_eq([panel.page, panel.selected], ["cleric", 0], "right of the last cell: the page after")
	var tab: Vector2 = CollectionPanel.tab_rect(0, main.hud.view_size()).get_center()
	check(main.hud.pad_targets().size() == 5 + 6 + CollectionPanel.BENEFIT_LINES and panel.click_at(tab) and panel.page == "" and not panel.click_at(Vector2.ZERO), "a tab's click, everybody's")
	press(main, &"move_right")
	press(main, &"move_down")
	check_eq([panel.page, panel.selected, panel.selected_row()["id"]], ["", 6, &"favours_done"], "down: the one below")
	check(p.ui_locked, "the player stands")
	check(not main.hud.open, "no inventory with it")
	# The input gate: move keys, a use and a skill key do nothing; the game goes on.
	var from: Vector2 = p.sim_position
	p.begin_tick()
	p.tick_controls(Vector2i(1, 0), p.sim_position + Vector2(30, 0), true, true, true, TICK)
	check_eq(p.sim_position, from, "the gate: no move")
	check_eq(p.action_anim, -1, "the gate: no use")
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, p.sim_position, false, false, false, TICK, false, false, true)
	check_eq(p.skills.refused_why, Skills.WHY_PANEL, "the gate: a skill key is refused")
	var herd: Creatures = main.arenas[Config.MAP_SURFACE].herd
	var clock: int = herd.clock
	main.step_creatures()
	check_eq(herd.clock, clock + 1, "no pause: the world's clock runs")
	press(main, &"toggle_inventory")
	check(not main.collection_open() and not p.ui_locked, "Tab closes it")
	press(main, &"collection")
	check(main.collection_open(), "open")
	press(main, &"collection")
	check(not main.collection_open(), "K closes it")
	press(main, &"collection")
	press(main, &"ui_cancel")
	check(not main.collection_open(), "Esc closes it")
	check(not p.ui_locked, "the player is free")
	# While it is open no other panel opens.
	press(main, &"collection")
	press(main, &"craft_hand")
	check(not main.crafting_open(), "C does nothing")
	main.open_shop(Vector2i(10, 10))
	check(not main.shop_open(), "the shop stays shut")
	press(main, &"ui_cancel")
	# Another panel open: K does nothing.
	p.inventory.add(&"log", 4)
	main.toggle_hand()
	check(main.crafting_open(), "the hand panel")
	main.toggle_collection()
	check(not main.collection_open(), "another panel open: refused")
	main.close_crafting()
	# Down closes it, and refuses it.
	press(main, &"collection")
	check(main.collection_open(), "open again")
	p.take_hit(Config.PLAYER_HP_MAX)
	main._check_crafting()
	check(not main.collection_open(), "down: closed")
	check(not p.ui_locked, "down: the keys are its own")
	main.toggle_collection()
	check(not main.collection_open(), "down: refused")
	main.get_parent().remove_child(main)
	main.free()
	# While praying: refused.
	var m2: Main = await _main()
	m2.spawn("cleric")
	var c: Player = m2.player
	c.local_input = false
	c.prayer_role = Prayer.Role.PRAYING
	m2.toggle_collection()
	check(not m2.collection_open(), "praying: refused")
	c.prayer_role = Prayer.Role.NONE
	m2.toggle_collection()
	check(m2.collection_open(), "after the prayer it opens")
	# The panel follows the world while it is open.
	var seen: int = m2.hud.collection._seen
	m2.world_collection().register(&"hunt_hare")
	await await_frames(2)
	check_ne(m2.hud.collection._seen, seen, "it redraws what changed")
	m2.close_collection()
	check_eq(m2.hud.collection.collection, null, "closed: it holds nothing")
	# A bot's K.
	check_eq(NetBot.new().parse("collection;wait:2;collection"), "", "the bot's K")
	m2.bot = NetBot.new()
	m2.bot.parse("collection")
	m2._bot_tick(TICK)
	check(m2.collection_open(), "the bot opens it")
	m2.bot = null
	m2.get_parent().remove_child(m2)
	m2.free()


## The whole loop on the real world, through the real rules and Main: hunt with arrows, pick up, craft snares at a workbench, wound and
## snare the three rare creatures, make the armour at an anvil, ten kills: the archer's page and everybody's, all three
## benefits.
func _check_loop() -> void:
	var main: Main = await _main()
	var p: Player = main.player
	var w: GameWorld = main.world
	var col: Collection = main.world_collection()
	var herd: Creatures = main.arenas[Config.MAP_SURFACE].herd
	herd.spawning = false
	var z: RareZone = w.data.rare_zone
	check(z != null, "loop: the zone")
	p.teleport(z.center_px())
	# Prey in the zone's middle, one at a time, shot with the bow.
	var bow: int = -1
	for i: int in p.inventory.size():
		var s: ItemStack = p.inventory.stack_at(i)
		if s != null and s.id == &"bow":
			bow = i
	check(bow >= 0, "loop: the archer's bow")
	p.inventory.select(bow)
	for kind: StringName in [&"hare", &"deer"]:
		var c: CreatureSim = herd.spawn(kind, p.sim_position + Vector2(90, 0))
		c.idle_ticks = 1000000
		c.hp = 1
		var aim: Vector2 = Creatures.aim_point(c)
		for t: int in 120:
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, aim, true, t == 0, t == 0, TICK)
			main.step_combat(TICK)
			main.step_creatures()
			if not c.alive():
				break
		check(not c.alive(), "loop: the arrow killed the %s" % kind)
		check(col.has(StringName("hunt_%s" % kind)), "loop: %s's entry" % kind)
		# Its drops, picked up with F from the next tile.
		var cell: Vector2i = Aim.feet_cell(c.pos)
		for dr: WorldData.Drop in w.data.drops_at(cell):
			var got: WorldItems.Outcome = WorldItems.pickup(w.data, Arena.spawn_feet(cell + Vector2i(-1, 0)), "archer", p.inventory, cell)
			for e: EditLog.WorldEdit in got.edits:
				w.apply_edit(e)
			check(got.ok(), "loop: %s picked up" % dr.item)
		for t2: int in Config.CREATURE_CORPSE_TICKS + 1:
			main.step_creatures()
	check(col.has(&"first_hide_fine"), "loop: the first whole hide")
	check_eq(p.inventory.count_of(&"hide_fine"), 3, "loop: a hare's and a deer's")
	check_eq(p.inventory.count_of(&"meat"), 3, "loop: and their meat")
	check_eq(col.count(), 3, "loop: three entries")
	check(not col.benefit(&"archer"), "loop: not yet the class benefit")
	# A workbench, snares.
	var inv: Inventory = p.inventory
	inv.add(&"planks", 1)
	var snare: Crafting.Recipe = Crafting.recipe(Capture.SNARE)
	check(Crafting.craft(snare, p.class_id(), inv).ok(), "loop: snares made")
	inv.add(&"planks", 1)
	check(Crafting.craft(snare, p.class_id(), inv).ok(), "loop: more snares")
	check_eq(inv.count_of(Capture.SNARE), 4, "loop: four snares")
	check_eq(inv.count_of(&"hide_fine"), 1, "loop: two whole hides went (no worn one)")
	# The three rare creatures, wounded by real arrows from close by, then the snare.
	w.data.progress.altar_tier = 1  # the stag and the owl come, with him far off
	p.teleport(Vector2(0.0 if w.data.rare_zone.center.x > w.data.size.x / 2 else w.data.size.x * Config.TILE - 1.0, w.data.rare_zone.center_px().y))
	herd.spawning = true
	for t5: int in 2 * Config.CREATURE_SPAWN_RETRY_TICKS:
		main.step_creatures()
	herd.spawning = false
	for kind2: StringName in [&"lamp_fox", &"silver_stag", &"ash_owl"]:
		var r: CreatureSim = null
		for c2: CreatureSim in herd.list:
			if c2.kind == kind2:
				r = c2
		if not check(r != null and r.bound, "loop: %s is there" % kind2):
			continue
		herd.rest(r)
		r.state_ticks = -100000  # it rests: the walk up is not this test's
		p.teleport(r.pos + Vector2(-Config.CAPTURE_TEST_NEAR_PX, 0.0))
		p.inventory.select(bow)
		var mouse: Vector2 = Creatures.aim_point(r)
		var shots: int = 0
		while not r.can_be_taken() and shots < 12:
			shots += 1
			var hp: int = r.hp
			for t3: int in 120:
				p.begin_tick()
				p.tick_controls(Vector2i.ZERO, mouse, true, t3 == 0, t3 == 0, TICK)
				main.step_combat(TICK)
				main.step_creatures()
				if r.hp != hp or not r.alive():
					break
			# It bolted: back to rest, in reach.
			herd.rest(r)
			r.state_ticks = -100000
			p.teleport(r.pos + Vector2(-Config.CAPTURE_TEST_NEAR_PX, 0.0))
			mouse = Creatures.aim_point(r)
			for t4: int in Player.action_ticks(RigData.Anim.BOW):
				p.begin_tick()
				p.tick_controls(Vector2i.ZERO, mouse, true, false, false, TICK)
		if not check(r.can_be_taken(), "loop: %s wounded down to its threshold in %d arrows (%d HP)" % [kind2, shots, r.hp]):
			continue
		var slot: int = -1
		for i2: int in inv.size():
			var st: ItemStack = inv.stack_at(i2)
			if st != null and st.id == Capture.SNARE:
				slot = i2
		inv.select(slot)
		var snares: int = inv.count_of(Capture.SNARE)
		for t5: int in Capture.impact_tick() + 1:
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, mouse, true, t5 == 0, t5 == 0, TICK)
			main.step_combat(TICK)
			main.step_creatures()
		check_eq(inv.count_of(Capture.SNARE), snares - 1, "loop: %s: one snare" % kind2)
		check(col.has(StringName("take_%s" % kind2)), "loop: %s's entry" % kind2)
		for t6: int in Player.action_ticks(Config.CAPTURE_ANIM):
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, mouse, true, false, false, TICK)
	check_eq(inv.count_of(Config.RARE_MATERIAL), 3, "loop: three of the material")
	check(col.has(&"first_rare_essence"), "loop: three captures")
	check(col.benefit(&"archer"), "loop: the archer's five: the class benefit lit")
	check_eq(col.count(), 7, "loop: seven entries")
	check(col.benefit(&"all"), "loop: the all-classes benefit lit")
	check(not col.world_benefit(), "loop: not the world's yet")
	# The anvil's recipe shows itself by the first-acquire rule.
	inv.add(&"hide_fine", 1)
	var armor: Crafting.Recipe = Crafting.recipe(&"armor_rare")
	check(Crafting.shown_recipes(Crafting.ANVIL, inv).has(armor), "loop: the rare armour unlocked")
	check(Crafting.craft(armor, p.class_id(), inv).ok(), "loop: the rare armour made")
	check_eq(inv.count_of(Config.RARE_MATERIAL), 0, "loop: the material spent")
	var at: int = -1
	for i3: int in inv.size():
		var st2: ItemStack = inv.stack_at(i3)
		if st2 != null and st2.id == &"armor_rare":
			at = i3
	inv.select(at if at < inv.hotbar_size else 0)
	if at >= inv.hotbar_size:
		inv.move(at, 0)
	check_eq(Gear.equip(inv, inv.selected), "", "loop: put on")
	inv.wear(ItemStack.new(&"hat_t2", 1, 0))  # the hat that goes with it
	# Ten kills: eight more prey by any means.
	while col.kills < 10:
		var c3: CreatureSim = herd.spawn(&"hare", z.center_px() + Vector2(40, 0))
		herd.hit(c3, c3.hp, p.get_instance_id())
		main.step_creatures()
	check_eq(col.count(), 8, "loop: all eight")
	check(col.world_benefit(), "loop: the world benefit lit")
	# The end state, in numbers.
	check_eq(Collection.arrow_damage(12, p), 13, "loop: arrows")
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.vitals.invuln_ticks = 0
	var hp2: int = p.vitals.hp
	p.take_hit(Config.HERETIC_DAMAGE, true)
	check_eq(hp2 - p.vitals.hp, 6, "loop: the knife, 5 + 1 off, half of it")
	p.vitals.invuln_ticks = 0
	hp2 = p.vitals.hp
	p.take_hit(16, true)
	check_eq(hp2 - p.vitals.hp, 10, "loop: of a blow of 16 all of the 5 + 1")
	check_eq(col.restock_ticks(Config.SHOP_RESTOCK_TICKS), Config.COLLECTION_RESTOCK_TICKS, "loop: the merchant's 7 minutes")
	note("loop: %s" % col.describe())
