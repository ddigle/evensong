extends "res://tests/base_test.gd"
## docs/design/gear-late.md: the other set of gear changed whole at the chest (Suit, Main.chest_suit). The rule (every piece in its place, nothing made or
## lost, twice = as before), the window's line and key, a session's guest (the host's part played here; the host's own is test_net_build's), the file.

const LIT: Vector2i = Vector2i(63, 51)
const WORLD: String = "w1"


func run() -> Array[String]:
	_check_places()
	_check_change()
	_check_memory()
	_check_turns()
	_check_cut_coats()
	_check_says()
	_check_file()
	await _check_main()
	return failures


static func gear(id: StringName, durability: int = -1) -> ItemStack:
	var s: ItemStack = ItemStack.new(id, 1, 0)
	if durability >= 0:
		s.durability = durability
	return s


## All of `inv` and `chest`, sorted: what a change may not alter.
static func all_told(inv: Inventory, chest: WorldData.Chest) -> PackedStringArray:
	var out: PackedStringArray = []
	for s: ItemStack in Gear.all_of(inv) + chest.slots:
		if s != null:
			out.append("%s x%d %d %d %d" % [s.id, s.count, s.durability, s.tempered, s.grade])
	out.sort()
	return out


func _check_places() -> void:
	for class_id: String in Config.CLASS_WEAPONS.keys() + [Thief.ID]:
		ItemDB.set_trial(class_id == Thief.ID)
		var own: StringName = Combat.class_weapon(class_id)
		var mine: int = 0
		for id: StringName in ItemDB.ids():
			var place: int = Suit.place_of(id, class_id)
			var def: ItemDB.ItemDef = ItemDB.get_def(id)
			var want: int = -1
			if def.is_armor() and def.durability > 0:
				want = def.part + 1
			elif def.durability > 0 and def.base == own:
				want = 0
				mine += 1
			if place != want:
				check(false, "%s for the %s: place %d, not %d" % [id, class_id, want, place])
		check(mine >= 2 and Suit.place_of(own, class_id) == -1, "%s: %d weapons of its own, the first one is none" % [class_id, mine])
	ItemDB.set_trial(false)


func _check_change() -> void:
	var inv: Inventory = Inventory.new()
	var chest: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	inv.slots[0] = gear(&"pickaxe")
	inv.slots[2] = gear(&"sword_t2", 0)  # broken: it is the one to be changed all the same
	inv.slots[9] = gear(&"sword_t1", 5)
	inv.select(0)
	inv.put_on(Gear.PART_TOP, gear(&"armor_t2", 50))
	inv.slots[4] = ItemStack.new(&"stone_a", 30, 0)
	chest.slots[1] = ItemStack.new(&"stone_a", 9, 0)
	chest.slots[3] = gear(&"sword_t1_fire", 77)
	chest.slots[3].tempered = 3
	chest.slots[5] = gear(&"armor_t1", 60)
	chest.slots[7] = gear(&"hat_t1", 40)
	var all: PackedStringArray = all_told(inv, chest)
	var was: String = inv.describe() + chest.describe()
	var where: int = 3 | 5 << 4 | 7 << 8
	var c: Suit.Changed = Suit.change(chest, inv, "paladin", 0b111, where)
	check(c.ok() and c.off == ({0: &"sword_t2", 1: &"armor_t2", 2: &""} as Dictionary[int, StringName]), "the weapon, the top, and a hat where none was: %s" % c.off)
	check(inv.slots[2].id == &"sword_t1_fire" and inv.slots[2].durability == 77 and inv.slots[2].tempered == 3 and inv.armor.durability == 60
		and inv.piece(Gear.PART_HAT).id == &"hat_t1" and inv.selected == 0, "each where the other was, as worn as it is, the pickaxe still in hand")
	check(chest.slots[3].id == &"sword_t2" and chest.slots[3].broken() and chest.slots[5].id == &"armor_t2" and chest.slots[7] == null and chest.slots[1].count == 9,
		"and in the chest likewise: %s" % chest.describe())
	check_eq(all_told(inv, chest), all, "nothing made, nothing lost")
	check(inv.has_seen(&"sword_t1_fire") and inv.has_seen(&"hat_t1"), "had, as any other thing")
	c = Suit.change(chest, inv, "paladin", 0b111, bare(where, 0b100))
	check(c.ok() and inv.describe() + chest.describe() == was, "once more: as it was")
	c = Suit.change(chest, inv, "paladin", 0b111, bare(where, 0b111))
	check(c.why == Suit.WHY_NOTHING and inv.describe() + chest.describe() == was, "slots he saw empty that are not: none of what lies there is his")
	# What a changed or a spoiled sender may name: a slot with another thing, one slot for two places, a part nothing is worn on for an empty slot.
	for row: Array in [["stones for a sword", 0b1, 1], ["an armour for a hat", 0b100, 5 << 8], ["an empty slot for a hat not worn", 0b100, bare(9 << 8, 0b100)], ["an empty slot for the coat he wears, seen with one", 0b10, 9 << 4], ["another class's sword", 0b1, 3], ["no place", 0, where]]:
		var asked: int = row[1]
		var at: int = row[2]
		c = Suit.change(chest, inv, "archer" if str(row[0]).begins_with("another") else "paladin", asked, at)
		check(c.why == Suit.WHY_NOTHING and inv.describe() + chest.describe() == was, "%s: nothing changes (%s)" % [row[0], c.why])
	c = Suit.change(chest, inv, "paladin", 0b11, 3 | 3 << 4)
	check(c.ok() and c.off.size() == 1 and all_told(inv, chest) == all, "one slot for two places: the first has it (%s)" % c.off)
	Suit.change(chest, inv, "paladin", 0b1, 3)
	inv.put_on(Gear.PART_HAT, gear(&"hat_t2"))
	all = all_told(inv, chest)
	c = Suit.change(chest, inv, "paladin", 0b110, bare(9 << 4 | 9 << 8, 0b110))
	check(c.ok() and c.off.size() == 1 and all_told(inv, chest) == all, "one empty slot for two that are worn: the first goes there, none is lost (%s)" % c.off)
	Suit.change(chest, inv, "paladin", 0b10, 9 << 4)
	inv.put_on(Gear.PART_HAT, null)
	# Two silver ones and the iron one: whichever is in his hand, twice is as it was.
	var had: Array[ItemStack] = [inv.slots[2], inv.slots[9], inv.slots[5], chest.slots[3]]
	inv.slots[2] = gear(&"sword_t2", 11)
	inv.slots[5] = gear(&"sword_t2", 22)
	inv.slots[9] = null
	chest.slots[3] = gear(&"sword_t1", 33)
	was = inv.describe() + chest.describe()
	for hands: Array in [[5, 0], [5, 2], [2, 5], [2, 0], [0, 5], [5, 5]]:
		var first_hand: int = hands[0]
		var then: int = hands[1]
		inv.select(first_hand)
		c = Suit.change(chest, inv, "paladin", 0b1, 3)
		var changed: int = first_hand if first_hand > 0 else 2
		check(c.ok() and inv.slots[changed].id == &"sword_t1" and chest.slots[3].durability == (11 if changed == 2 else 22), "slot %d in hand: that one, or the first" % first_hand)
		inv.select(then)
		c = Suit.change(chest, inv, "paladin", 0b1, 3)
		inv.select(0)
		check(c.ok() and inv.describe() + chest.describe() == was, "slot %d in hand, then %d: as it was (%s)" % [first_hand, then, inv.describe()])
	chest.slots[3] = gear(&"sword_t2", 44)
	inv.select(5)
	c = Suit.change(chest, inv, "paladin", 0b1, 3)
	check(c.ok() and inv.slots[5].durability == 44 and chest.slots[3].durability == 22, "none but silver ones: the one in hand")
	inv.slots[2] = had[0]
	inv.slots[9] = had[1]
	inv.slots[5] = had[2]
	chest.slots[3] = had[3]
	inv.select(0)
	# No weapon to give for the one in the chest: it wants a free slot, the one in hand if that is empty; none: nothing at all changes.
	inv.slots[2] = null
	inv.slots[9] = null
	inv.select(6)
	c = Suit.change(chest, inv, "paladin", 0b11, where)
	check(c.ok() and inv.slots[6].id == &"sword_t1_fire" and chest.slots[3] == null and c.off[0] == &"", "a weapon for none: into the empty hand")
	c = Suit.change(chest, inv, "paladin", 0b11, bare(where, 0b1))
	check(c.ok() and inv.slots[6] == null and chest.slots[3].id == &"sword_t1_fire" and chest.slots[3].tempered == 3, "and back into its slot")
	for i: int in inv.size():
		if inv.slots[i] == null:
			inv.slots[i] = ItemStack.new(&"planks", 1, 0)
	was = inv.describe() + chest.describe()
	c = Suit.change(chest, inv, "paladin", 0b11, where)
	check(c.why == Suit.WHY_FULL and inv.describe() + chest.describe() == was, "a full bag: refused, the armour stays too")


func _check_memory() -> void:
	var chest: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	var s: Suit = Suit.new()
	check(s.is_empty() and s.pieces(chest).is_empty() and s.mask(chest) == 0, "nothing put away: no set")
	chest.slots[2] = gear(&"sword_t1")
	chest.slots[4] = gear(&"hat_t1")
	s.remember(WORLD, 0, Vector2i(3, 4), 0, &"sword_t1", 2)
	s.remember(WORLD, 0, Vector2i(3, 4), 2, &"hat_t1", 4)
	s.remember(WORLD, 0, Vector2i(3, 4), 1, &"", 5)
	check(s.mask(chest) == 0b111 and s.words(0b111) == bare(2 | 5 << 4 | 4 << 8, 0b10) and s.words(0b100) == 4 << 8 and s.pieces(chest).keys() == [0, 2], "three places, two with something: %x" % s.words(0b111))
	chest.slots[4] = gear(&"hat_t2")
	chest.slots[5] = ItemStack.new(&"stone_a", 1, 0)
	check(s.mask(chest) == 0b1 and s.ids.size() == 3, "another hat there, stones where the armour was to go: not asked for, not forgotten yet")
	s.prune(chest)
	check_eq(s.ids, {0: &"sword_t1"} as Dictionary[int, StringName], "forgotten")
	s.remember(WORLD, 0, Vector2i(3, 4), 2, &"hat_t2", 2)
	check(not s.ids.has(0) and s.slots[2] == 2, "one slot holds one thing: the later")
	s.remember(WORLD, 0, Vector2i(9, 9), 1, &"armor_t1", 0)
	check(s.ids.size() == 1 and s.is_at(WORLD, 0, Vector2i(9, 9)) and not s.is_at("w2", 0, Vector2i(9, 9)) and not s.is_at(WORLD, 1, Vector2i(9, 9)), "another chest: a new set, there alone")
	chest.slots[0] = null
	s.remember(WORLD, 0, Vector2i(9, 9), 1, &"", 0)
	check_eq(s.mask(chest), 0, "only what would be taken off: no set to change into")
	s.prune(chest)
	check(s.is_empty(), "and nothing worth remembering")
	chest.slots[0] = gear(&"sword_t1")
	s.remember(WORLD, 0, Vector2i(9, 9), 0, &"sword_t1", 0)
	s.remember(WORLD, 0, Vector2i(9, 9), 2, &"", 3)
	s.prune(chest)
	check_eq(s.ids.size(), 2, "with a sword beside it: that the hat comes off again is remembered")
	s.prune(chest, 0)
	check(s.is_empty(), "the sword's slot has another piece in it since, just put there: a new set begins")


## Several coats in the chest: the key goes round them, each with the weapon and the hat that go with it, and nothing is made or lost on the way.
func _check_turns() -> void:
	var inv: Inventory = Inventory.new()
	inv.slots[0] = gear(&"sword_t2_fire")
	inv.slots[1] = ItemStack.new(&"stone_a", 4, 0)
	inv.put_on(Gear.PART_TOP, gear(&"armor_t2"))
	inv.put_on(Gear.PART_HAT, gear(&"hat_t2"))
	var chest: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	var lie: Dictionary[int, StringName] = {1: &"sword_t2_ice", 3: &"armor_rare", 4: &"hat_t1", 6: &"armor_t1", 7: &"bow_t2", 9: &"sword_t1", 10: &"armor_t2", 12: &"pickaxe_t2"}
	for i: int in lie:
		chest.slots[i] = gear(lie[i])
	chest.slots[14] = ItemStack.new(&"ingot_iron", 5, 0)
	chest.slots[15] = gear(&"armor_t1", 3)  # a worse one of the same sort
	var all: PackedStringArray = all_told(inv, chest)
	var silver: Array[StringName] = [&"sword_t2_fire", &"armor_t2", &"hat_t2"]
	var iron: Array[StringName] = [&"sword_t1", &"armor_t1", &"hat_t1"]
	var rare: Array[StringName] = [&"sword_t2_fire", &"armor_rare", &"hat_t2"]
	var last: Suit = null
	for i: int in 9:
		var s: Suit = Suit.in_turn(chest, inv, "paladin", last)
		if not check(s != null, "press %d: there is one to change into" % i):
			return
		var done: Suit.Changed = Suit.change(chest, inv, "paladin", s.mask(chest), s.words(s.mask(chest)))
		s.turned(done.off)
		last = s
		var on: Array[StringName] = []
		for place: int in 3:
			on.append(Suit.worn(inv, "paladin", place).id)
		check_eq(on, [iron, rare, silver][i % 3], "press %d: with the sword and the hat that go with it, his own fire and not the ice beside it" % i)
		check(done.ok() and inv.armor.durability == inv.armor.max_durability(), "press %d: the better of two alike" % i)
		check_eq(all_told(inv, chest), all, "press %d: nothing made, nothing lost" % i)
	check_eq(Suit.in_turn(chest, inv, "paladin", last, true).ids[1], &"armor_t1", "iron is wanted: iron first")
	inv.put_on(Gear.PART_TOP, gear(&"armor_rare"))
	for i: int in chest.slots.size():  # they lie elsewhere by now
		if chest.slots[i] != null and chest.slots[i].id in [&"armor_rare", &"hat_t1"]:
			chest.slots[i] = null
	check_eq([Suit.in_turn(chest, inv, "paladin").ids[1], Suit.in_turn(chest, inv, "paladin", null, true).ids[1]], [&"armor_t2", &"armor_t1"], "from the rare one too, else what is next")
	inv.put_on(Gear.PART_HAT, gear(&"hat_t2", 0))
	chest.slots[0] = gear(&"hat_t1", 0)
	check(not Suit.in_turn(chest, inv, "paladin").ids.has(2) and Suit.in_turn(chest, inv, "paladin", null, true).ids[2] == &"hat_t1",
		"a broken hat for a broken one: with iron alone, where it is iron that counts")
	inv.put_on(Gear.PART_TOP, null)
	check_eq(Suit.in_turn(chest, inv, "paladin").ids[1], &"armor_t1", "with no coat on: the first of them")
	check(Suit.in_turn(chest, inv, "archer").ids[0] == &"bow_t2", "an archer has the bow of it, not the sword")
	inv.put_on(Gear.PART_TOP, gear(&"armor_t1"))
	check(Suit.in_turn(chest, inv, "paladin") == null, "one sort of coat but his own: what he put away last, as ever")


static func cut(id: StringName, rune: int, left: int = -1) -> ItemStack:
	var s: ItemStack = gear(id, left)
	s.rune = rune
	return s


## Silver coats with other talents are other coats; a bare one beside them is none.
func _check_cut_coats() -> void:
	var inv: Inventory = Inventory.new()
	inv.slots[0] = gear(&"sword_t2")
	inv.put_on(Gear.PART_TOP, cut(&"armor_t2", Talents.WIDE))
	var chest: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	chest.slots[2] = cut(&"armor_t2", Talents.SCATTERED, 40)
	chest.slots[3] = cut(&"armor_t2", Talents.SCATTERED)
	chest.slots[5] = gear(&"armor_t1")
	chest.slots[6] = gear(&"armor_t2")
	chest.slots[8] = cut(&"armor_t2", Talents.WIDE, 30)
	var all: PackedStringArray = all_told(inv, chest)
	var last: Suit = null
	var went: Array = []
	for i: int in 6:
		var s: Suit = Suit.in_turn(chest, inv, "paladin", last)
		if not check(s != null, "press %d: there is a coat to change into" % i):
			return
		var says: String = NamesKo.suit_coat(chest.slots[s.slots[1]])
		var done: Suit.Changed = Suit.change(chest, inv, "paladin", s.mask(chest), s.words(s.mask(chest)))
		s.turned(done.off)
		last = s
		went.append([inv.armor.id, inv.armor.rune, inv.armor.durability == inv.armor.max_durability(), says])
		check_eq(all_told(inv, chest), all, "press %d: nothing made, nothing lost" % i)
	var round_once: Array = [[&"armor_t2", Talents.SCATTERED, true, "은 갑옷 · " + NamesKo.talent(Talents.SCATTERED)], [&"armor_t1", 0, true, "철 갑옷"],
		[&"armor_t2", Talents.WIDE, true, "은 갑옷 · " + NamesKo.talent(Talents.WIDE)]]
	check_eq(went, round_once + round_once, "the two talents and the iron one go round, the better of two alike, and never the bare one")
	chest.slots.fill(null)
	chest.slots[2] = cut(&"armor_t2", Talents.SCATTERED, 0)
	chest.slots[4] = gear(&"armor_t1")
	inv.put_on(Gear.PART_TOP, gear(&"armor_t1", 10))
	chest.slots[6] = gear(&"armor_t2")
	check_eq(Suit.in_turn(chest, inv, "paladin").slots[1], 6, "a broken one's talent does nothing: the bare one is a coat beside it")
	chest.slots[2] = cut(&"armor_t2", Talents.SCATTERED)
	check(Suit.in_turn(chest, inv, "paladin") == null, "whole again: one sort of coat besides his own")
	chest.slots[2] = null
	inv.put_on(Gear.PART_TOP, cut(&"armor_t2", Talents.WIDE))
	check(Suit.in_turn(chest, inv, "paladin") == null, "his own has a talent: the bare one in the chest is no coat to change into")


## The line's words fit beside the window's edges, of every coat, whole or broken, and with every talent.
func _check_says() -> void:
	var room: int = 8 * Hud.SLOT + 7 * Hud.GAP - 4
	check_eq(NamesKo.SUIT_COAT_W, room, "the room its words are measured by")
	for id: StringName in ItemDB.ids():
		if Gear.part_of(id) == Gear.PART_TOP:
			for left: int in [-1, 0]:
				var says: String = NamesKo.suit_coat(gear(id, left))
				check(UiText.width(says) <= room, "%s: %d of %d px" % [says, UiText.width(says), room])
				check(left != 0 or says == NamesKo.item(Element.plain(id)), "a broken one does nothing (%s)" % says)
				for rune: int in range(1, Talents.LAST + 1):
					var tells: String = NamesKo.suit_coat(cut(id, rune, left))
					check(UiText.width(tells) <= room, "%s: %d of %d px" % [tells, UiText.width(tells), room])
					check(tells.contains(NamesKo.talent(rune)) == (Talents.fits(id, rune) and left != 0), "%s with talent %d, %d left: %s" % [id, rune, left, tells])
	check_eq([NamesKo.suit_coat(gear(&"armor_t2_ice")), NamesKo.suit_coat(gear(&"armor_rare")), NamesKo.suit_coat(gear(&"armor_t1"))],
		["은 갑옷: 웅덩이에 움찔하지 않음", "희귀 갑옷: 대시 스태미나 35→28", "철 갑옷"], "what each alone does")


func _check_file() -> void:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "abc"
	c.class_id = "paladin"
	check(not CharacterSave.encode(c).get_string_from_ascii().contains("suit"), "no set: no word of it in the file")
	c.suit.remember("guest-1f", 0, Vector2i(60, 50), 0, &"sword_t1_fire", 15)
	c.suit.remember("guest-1f", 0, Vector2i(60, 50), 1, &"an_item_of_later", 0)
	c.suit.remember("guest-1f", 0, Vector2i(60, 50), 2, &"", 3)
	var bytes: PackedByteArray = CharacterSave.encode(c)
	var r: CharacterSave.Result = CharacterSave.read(bytes)
	check(r.ok() and r.fitted.is_empty() and r.character.suit.ids == c.suit.ids and r.character.suit.slots == c.suit.slots and r.character.suit.is_at("guest-1f", 0, Vector2i(60, 50))
		and not r.character.kept.has("suit"), "written and read back whole (%s, %s)" % [r.error, r.fitted])
	c.suit = Suit.new()
	c.kept = {"suit": {"world": "old"}}
	check(not CharacterSave.encode(c).get_string_from_ascii().contains("suit"), "never carried beside its own")
	for bad: Variant in [[], "x", 3, {"at": {}}, {"world": "w", "map": 0, "x": 1, "y": 1}, {"world": "a/b", "map": 0, "x": 1, "y": 1, "at": {}}, {"world": "w", "map": 99, "x": 1, "y": 1, "at": {}},
			{"world": "w", "map": 0, "x": 1, "y": 1, "at": {"weapon": ["sword_t1", 16], "hat": "no", "armor": ["A B", 1], "gloves": ["", 2.5]}}]:
		var root: Dictionary = JSON.parse_string(bytes.get_string_from_ascii())
		root["suit"] = bad
		r = CharacterSave.read(JSON.stringify(root).to_ascii_buffer())
		check(r.ok() and r.character.suit.is_empty() and r.fitted.size() == 1, "%s: no set, a note, no refusal (%s)" % [str(bad).left(60), r.fitted])


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	var data: WorldData = main.world.data
	for at: Vector2i in [LIT, LIT + Vector2i(-5, 0)] as Array[Vector2i]:
		data.put_placeable(Rect2i(at + Vector2i(-1, 0), Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	p.teleport(Arena.spawn_feet(LIT + Vector2i(0, 1)))
	var rect: Rect2i = data.footprint_at(LIT)
	var inv: Inventory = p.inventory
	inv.clear()
	inv.slots[1] = gear(&"sword_t1", 30)
	inv.slots[8] = gear(&"hat_t1")
	inv.slots[9] = gear(&"armor_t1")
	inv.slots[10] = gear(&"bow_t1")
	inv.slots[11] = ItemStack.new(&"stone_a", 4, 0)
	inv.slots[2] = gear(&"sword_t2")
	inv.put_on(Gear.PART_TOP, gear(&"armor_t2"))
	inv.put_on(Gear.PART_HAT, gear(&"hat_t2", 0))
	main.open_chest(rect)
	var panel: ChestPanel = main.hud.chest
	if not check(main.chest_open() and p.class_id() == "paladin", "setup: a paladin at the chest"):
		return
	var top: int = panel.panel_rect().position.y
	var first: Vector2i = panel.slot_origin(0)
	main.chest_store(10)
	main.chest_store(11)
	check(panel.suit_pieces().is_empty() and panel.suit_height() == 0 and panel.panel_rect().position.y == top, "a bow and stones: no set of his, no line")
	var before: String = inv.describe()
	main._chest_input(_action(&"craft_hand"))
	check(inv.describe() == before and main.hud._note_texts.is_empty() and main.chest_open(), "the key does nothing then")
	for slot: int in [1, 8, 9]:
		main.chest_store(slot)
	check_eq(panel.suit_pieces().keys(), [0, 1, 2], "the sword, the armour and the hat put away: the set")
	check(panel.slot_origin(0) == first and panel.panel_rect().position.y == top - panel.suit_height() and panel.suit_height() > Hud.SLOT and panel.panel_rect().position.y >= 0,
		"a line more: the slots stay where they were, the window is inside the view (%s)" % panel.panel_rect())
	check_eq([panel.suit_wear(), panel.suit_told()], [NamesKo.SUIT_LOW, NamesKo.hint("suit")], "the sword is at its last quarter: said before the key is pressed")
	panel.chest.slots[panel.suit.slots[2]].durability = 0
	check_eq(panel.suit_wear(), NamesKo.SUIT_BROKEN, "a broken hat comes before it")
	panel.chest.slots[panel.suit.slots[2]].durability = panel.chest.slots[panel.suit.slots[2]].max_durability()
	await await_frames(2)
	# A foe is after him: not now.
	var all: PackedStringArray = all_told(inv, panel.chest)
	before = inv.describe()
	p.meal.foes = true
	main.chest_suit()
	check(inv.describe() == before and _said(main, Suit.WHY_FOES), "a foe near that is after somebody: not now, and why (%s)" % main.hud._note_texts)
	p.meal.foes = false
	main.hud._note_texts.clear()
	main.hud._wear_flash.clear()
	main._chest_input(_action(&"craft_hand"))
	await await_frames(3)
	check(inv.slots[2].id == &"sword_t1" and inv.armor.id == &"armor_t1" and inv.piece(Gear.PART_HAT).id == &"hat_t1" and main.chest_open(), "the key: all three on (%s)" % Gear.describe_worn(inv))
	check_eq(all_told(inv, panel.chest), all, "nothing made, nothing lost")
	check(main.hud._note_texts.has(NamesKo.SUIT_DONE_LEFT) and main.hud._wear_flash.is_empty() and not main.hud._note_texts.has(NamesKo.gear_low(&"sword_t1")), "one word of it; the worn sword is no news (%s)" % main.hud._note_texts)
	check_eq([panel.suit_pieces().size(), panel.suit_wear()], [3, NamesKo.SUIT_BROKEN], "the silver set lies there now, its hat broken")
	main.chest_suit()
	check_eq(inv.describe(), before, "once more: as it was")
	# Two of one kind, the one in the chest broken: it did not break just now.
	var iron: ItemStack = panel.chest.slots[panel.suit.slots[1]]
	panel.chest.slots[panel.suit.slots[1]] = gear(&"armor_t2", 0)
	panel.suit.ids[1] = &"armor_t2"
	await await_frames(2)
	main.hud._note_texts.clear()
	for broken: bool in [true, false]:
		main.chest_suit()
		await await_frames(2)
		check(inv.armor.broken() == broken and main.hud._wear_flash.is_empty() and not Array(main.hud._note_texts).any(func(t: String) -> bool: return t.contains("부서졌습니다")), "a broken one of the same kind put on: no news of a break (%s)" % main.hud._note_texts)
	panel.chest.slots[panel.suit.slots[1]] = iron
	panel.suit.ids[1] = &"armor_t1"
	# The vow that wants iron alone: one line more, for an iron set alone.
	panel.plain_wanted = true
	var tall: int = panel.suit_height()
	main.chest_suit()
	check(tall == Hud.SLOT + 3 + UiText.LINE and panel.suit_says() != NamesKo.SUIT_PLAIN, "the iron set is for the plain vow, the silver one is not")
	main.chest_suit()
	check_eq(panel.suit_says(), NamesKo.SUIT_PLAIN, "and it says so")
	main.chest_suit()
	check(UiText.width(NamesKo.SUIT_PLAIN) <= panel.panel_rect().size.x - 2 * ChestPanel.PAD - 4 and panel.panel_rect_for(Vector2i(480, 270)).position.y >= 2 * UiText.LINE, "it fits, and the tallest window ends well under the top (%s)" % panel.panel_rect_for(Vector2i(480, 270)))
	main.chest_suit()
	for place: int in [0, 1, 2]:
		var kept: ItemStack = panel.chest.slots[panel.suit.slots[place]]
		panel.chest.slots[panel.suit.slots[place]] = null
		check(panel.suit_pieces().size() == 2 and panel.suit_plain() == (place == 2), "without the %s: %s" % [Suit.place_name(place), "the line stays" if place == 2 else "no set to fight in"])
		panel.chest.slots[panel.suit.slots[place]] = kept
	panel.plain_wanted = false
	var bound: Dictionary = Pad.binds.duplicate()
	Pad.on = true
	check(panel.suit_pieces().size() == 3 and panel.suit_told().begins_with(Pad.label_of(&"craft_hand")), "with a controller: its button (%s)" % panel.suit_told())
	var worn: String = Gear.describe_worn(inv)
	for times: int in 2:
		var push: InputEventJoypadButton = InputEventJoypadButton.new()
		push.button_index = JOY_BUTTON_RIGHT_STICK
		for down: bool in [true, false]:
			push = push.duplicate()
			push.pressed = down
			Input.parse_input_event(push)
			Input.flush_buffered_events()
		await await_frames(1)
		check(main.chest_open() and (Gear.describe_worn(inv) == worn) == (times == 1), "the right stick pressed: changed, and back (%s)" % Gear.describe_worn(inv))
	Pad.binds[&"craft_hand"] = Pad.PIN
	check(panel.suit_pieces().is_empty(), "one that stows there: no line for a button that does another thing")
	Pad.binds[&"craft_hand"] = bound[&"craft_hand"]
	Pad.on = false
	check(not main._plain_wanted(), "before the saint fell nobody asks for it")
	main.world_progress().defeat_boss2()
	check(main._plain_wanted(), "the saint fell: his vow wants iron")
	main.vow.take(&"dry_flask", main._vow_world())
	check(not main._plain_wanted() and main.vow.taken == &"dry_flask", "another of his is taken: not this one, and looking lets go of nothing")
	main.vow.take(&"remembers_iron", main._vow_world())
	check(main._plain_wanted(), "taken: now it is wanted")
	main.vow.keep()
	check(not main._plain_wanted(), "kept: no more")
	main.vow.names.clear()
	# Shut and opened again; what somebody took is forgotten; another chest has its own.
	main.close_chest()
	main.open_chest(rect)
	check_eq(panel.suit_pieces().size(), 3, "it is still there")
	main.close_chest()
	panel.chest = null
	var chest: WorldData.Chest = data.chest_at(rect.position)
	var hat: int = panel.suit.slots[2]
	var taken: ItemStack = chest.slots[hat]
	chest.slots[hat] = null
	main.open_chest(rect)
	check(panel.suit_pieces().keys() == [0, 1] and not panel.suit.ids.has(2), "the hat is gone: a set of two")
	main.chest_suit()
	check(inv.piece(Gear.PART_HAT).id == &"hat_t2" and inv.armor.id == &"armor_t1", "the hat he wears stays on")
	main.chest_suit()
	chest.slots[hat] = taken
	await _check_asked(main)
	_check_stored(main)
	main.close_chest()
	var beside: Rect2i = data.footprint_at(LIT + Vector2i(-5, 0))
	p.teleport(Arena.spawn_feet(LIT + Vector2i(-5, 1)))
	main.open_chest(beside)
	check(panel.is_open() and panel.suit_pieces().is_empty() and panel.suit.ids.size() == 2, "the other chest shows none, and nothing is forgotten")
	_check_bare(main)
	_check_round(main, beside, rect)
	await _check_two_asked(main)
	main.close_chest()


## All of the set is on him and he had nothing on before: the chest is empty, and what he puts there next is a set of its own.
func _check_bare(main: Main) -> void:
	var inv: Inventory = main.player.inventory
	var panel: ChestPanel = main.hud.chest
	for how: String in ["he took all of it", "somebody took what lay there"]:
		inv.clear()
		for part: int in Gear.PARTS.size():
			inv.put_on(part, null)
		for i: int in panel.chest.slots.size():
			panel.chest.slots[i] = null
		var first: Array[StringName] = [&"sword_t1", &"armor_t1", &"hat_t1"]
		if how != "he took all of it":
			inv.slots[4] = gear(&"sword_t2")
		for i: int in first.size():
			inv.slots[9 + i] = gear(first[i])
			main.chest_store(9 + i)
		main.hud._note_texts.clear()
		main.chest_suit()
		check_eq(main.hud._note_texts.has(NamesKo.SUIT_DONE), how == "he took all of it", "%s: with nothing on before, nothing is said to lie there (%s)" % [how, main.hud._note_texts])
		check(Suit.worn(inv, "paladin", 0).id == &"sword_t1" and inv.armor.id == &"armor_t1" and inv.piece(Gear.PART_HAT).id == &"hat_t1", "%s: all on" % how)
		for i: int in panel.chest.slots.size():
			panel.chest.slots[i] = null
		inv.slots[9] = gear(&"sword_t2")
		main.chest_store(9)
		check_eq(panel.suit_pieces().keys(), [0], "%s: a sword put away after it: the line shows a sword" % how)
		main.chest_suit()
		check(Suit.worn(inv, "paladin", 0).id == &"sword_t2" and inv.armor != null and inv.piece(Gear.PART_HAT) != null, "%s: and the sword is what the key changes, his coat and hat stay on (%s)" % [how, Gear.describe_worn(inv)])


## Three coats and the key: the window says which is next and what it does, before each press; only looking into such a chest forgets nothing of another.
func _check_round(main: Main, here: Rect2i, there: Rect2i) -> void:
	var inv: Inventory = main.player.inventory
	var panel: ChestPanel = main.hud.chest
	main.close_chest()
	inv.clear()
	inv.slots[0] = gear(&"sword_t2")
	inv.put_on(Gear.PART_TOP, gear(&"armor_t2"))
	inv.put_on(Gear.PART_HAT, gear(&"hat_t2"))
	var chest: WorldData.Chest = main.world.data.chest_at(here.position)
	chest.slots.fill(null)
	chest.slots[2] = gear(&"armor_rare")
	chest.slots[5] = gear(&"armor_t1")
	chest.slots[6] = gear(&"sword_t1")
	chest.slots[7] = gear(&"hat_t1")
	panel.suit = Suit.new()
	panel.suit.remember(panel.world, main.current_map, there.position, Suit.WEAPON, &"sword_t1", 0)
	main.vow.take(&"dry_flask", main._vow_world())  # else the saint's vow, to be had since he fell, wants iron
	main.open_chest(here)
	check(panel.suit.is_at(panel.world, main.current_map, there.position), "only looked into: the other chest's set is remembered still")
	check(not main._plain_wanted(), "setup: no vow that wants iron")
	var iron: String = NamesKo.suit_coat(gear(&"armor_t1"))
	var rare: String = NamesKo.suit_coat(gear(&"armor_rare"))
	var silver: String = NamesKo.suit_coat(gear(&"armor_t2"))
	var all: PackedStringArray = all_told(inv, chest)
	var said: Array[String] = []
	var worn: Array[StringName] = []
	for i: int in 4:
		said.append(panel.suit_says())
		main.chest_suit()
		worn.append(inv.armor.id)
	check_eq([said, worn], [[iron, rare, silver, iron], [&"armor_t1", &"armor_rare", &"armor_t2", &"armor_t1"]], "each said, then on, and round again")
	check(all_told(inv, chest) == all and panel.suit.is_at(panel.world, main.current_map, here.position), "nothing lost, and it is this chest that is remembered now")
	check_eq([Suit.worn(inv, "paladin", 0).id, inv.piece(Gear.PART_HAT).id], [&"sword_t1", &"hat_t1"], "all of it iron")
	main.close_chest()
	main.open_chest(here)
	check_eq(panel.suit_says(), rare, "opened again: the same one is next")
	main.chest_suit()
	main.close_chest()
	main.vow.take(&"remembers_iron", main._vow_world())
	main.open_chest(here)
	check(panel.suit_says() == NamesKo.SUIT_PLAIN and panel.suit_pieces()[1].id == &"armor_t1", "a vow that wants iron: the iron one first")
	main.chest_suit()
	check_eq(panel.suit_says(), rare, "and on from there")
	main.vow.names.clear()
	main.vow.keep()
	main.vow.names.clear()
	for i: int in chest.slots.size():
		if chest.slots[i] != null and chest.slots[i].id == &"armor_rare":
			main.chest_take(i)
	check(panel.suit_says() == silver and panel.suit_pieces().size() == 3, "one of them taken out: another round is not to be had, but the one that is left")
	main.chest_store(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"armor_rare"))
	check(panel.turn != null and panel.suit_says() == rare, "put back: all three again")
	inv.clear()
	inv.put_on(Gear.PART_TOP, null)
	inv.put_on(Gear.PART_HAT, null)
	chest.slots.fill(null)
	main.close_chest()
	main.open_chest(here)


## A chest slot for each place (SLOT_BITS) as a request has them, those of `places` seen empty.
static func bare(where: int, places: int) -> int:
	return where | places << Suit.places() * Suit.SLOT_BITS


## The bag has changed (or not) and is drawn; a frame or two later the answer is read (over a link: test_net_build).
func _answered(main: Main) -> void:
	main.net.role = NetSession.Role.OFFLINE  # nobody at the other end: its frames want one
	main.set_physics_process(false)
	await await_frames(2)
	main.net.role = NetSession.Role.CLIENT
	main.net.local_ops.clear()
	main._await_suit()
	main.net.role = NetSession.Role.OFFLINE
	main.set_physics_process(true)
	await await_frames(2)


## Two silver swords, the iron one put on for the second of them, and another thing in hand by the time the host's word comes.
func _check_two_asked(main: Main) -> void:
	var inv: Inventory = main.player.inventory
	var panel: ChestPanel = main.hud.chest
	inv.clear()
	for part: int in Gear.PARTS.size():
		inv.put_on(part, null)
	for i: int in panel.chest.slots.size():
		panel.chest.slots[i] = null
	inv.slots[2] = gear(&"sword_t2", 11)
	inv.slots[5] = gear(&"sword_t2", 22)
	inv.slots[9] = gear(&"sword_t1", 33)
	main.chest_store(9)
	var was: String = inv.describe()
	inv.select(5)
	for back: bool in [false, true]:
		main.net.role = NetSession.Role.CLIENT
		main.net.local_ops.clear()
		main.chest_suit()
		var f: NetProtocol.InputFrame = main.net.local_ops[0]
		Suit.change_at(main.world.data, main.player.sim_position, inv, "paladin", f.cell, f.slot, f.count)
		inv.select(0)
		await _answered(main)
		check(panel.suit.ids[0] == (&"sword_t1" if back else &"sword_t2") and panel.suit_pieces().size() == 1 and (inv.describe() == was) == back,
			"a guest with two silver swords, %s (%s, %s)" % ["and back" if back else "the second of them changed", panel.suit.ids, inv.describe()])


## This machine a guest, the host's part played here (Suit.change_at): one request, the line and the bag as they are till the answer, then what truly was.
func _check_asked(main: Main) -> void:
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var panel: ChestPanel = main.hud.chest
	var before: String = inv.describe()
	var spare: Array[int] = [panel.chest.slots.find(null), panel.chest.slots.rfind(null)]
	panel.chest.slots[spare[0]] = gear(&"armor_rare")
	panel.chest.slots[spare[1]] = gear(&"armor_rare_ice")
	for role: NetSession.Role in [NetSession.Role.OFFLINE, NetSession.Role.CLIENT, NetSession.Role.HOST] as Array[NetSession.Role]:
		main.net.role = role
		main._line_up()
		check_eq(panel.turn != null, role == NetSession.Role.OFFLINE, "two coats more lie there: in a session they may be a friend's (%d)" % role)
	main.net.role = NetSession.Role.OFFLINE
	for i: int in spare:
		panel.chest.slots[i] = null
	main._line_up()
	for case: String in ["done", "back", "refused"]:
		main.net.role = NetSession.Role.CLIENT
		main.net.local_ops.clear()
		main.hud._note_texts.clear()
		main.hud._refused = ""
		var held: String = inv.describe()
		var line: Array = panel.suit_pieces().values()
		main.chest_suit()
		main.chest_suit()
		if not check(main.net.local_ops.size() == 1 and inv.describe() == held, "%s: one request however often the key is pressed, nothing changed yet" % case):
			break
		var f: NetProtocol.InputFrame = main.net.local_ops[0]
		check_eq([f.op, f.map, f.cell, f.slot], [NetProtocol.Op.SUIT, main.current_map, panel.rect.position, 0b11], "the chest and the two places: %s" % f.describe_op())
		if case != "refused":
			var c: Suit.Changed = Suit.change_at(main.world.data, p.sim_position, inv, p.class_id(), f.cell, f.slot, f.count)
			check_eq([c.why, c.edits.size()], ["", 2], "%s: the host's part, an edit for each slot" % case)
		main._await_suit()
		check(main.hud._note_texts.is_empty() and main._suit_asked != null and panel.suit_pieces().values() == line, "%s: no word before the answer, the line as it was" % case)
		await _answered(main)
		check(main._suit_asked == null and panel.suit_asked.is_empty() and panel.suit_pieces().size() == 2, "%s: the set that lies there now" % case)
		if case == "refused":
			check(inv.describe() == held and _said(main, Suit.WHY_NOTHING), "refused: said so (%s)" % main.hud._note_texts)
		else:
			check(main.hud._note_texts.has(NamesKo.SUIT_DONE_LEFT) and main.hud._note_texts.size() == 1, "%s: said once, no word of worn gear (%s)" % [case, main.hud._note_texts])
			check(inv.armor.id == (&"armor_t1" if case == "done" else &"armor_t2") and panel.suit.ids[1] == (&"armor_t2" if case == "done" else &"armor_t1"), "%s: and remembered the other way round" % case)
	# Two of one kind, the one in the chest broken: the bag changes a frame or two before the answer is read, and it is no news then either.
	var top: int = panel.suit.slots[1]
	var iron: ItemStack = panel.chest.slots[top]
	panel.chest.slots[top] = gear(&"armor_t2", 0)
	panel.suit.ids[1] = &"armor_t2"
	main.hud._note_texts.clear()
	for broken: bool in [true, false]:
		main.net.role = NetSession.Role.CLIENT
		main.chest_suit()
		var f: NetProtocol.InputFrame = main.net.local_ops[0]
		Suit.change_at(main.world.data, p.sim_position, inv, p.class_id(), f.cell, f.slot, f.count)
		await _answered(main)
		check(inv.armor.broken() == broken and not main.hud.wear_quiet and main.hud._wear_flash.is_empty() and not Array(main.hud._note_texts).any(func(t: String) -> bool: return t.contains("부서졌습니다")),
			"a broken one of the same kind: no news of a break (%s)" % main.hud._note_texts)
	panel.chest.slots[top] = iron
	panel.suit.ids[1] = &"armor_t1"
	# The coat is gone from there before his request is read: his own stays on, and what did change goes back with the next.
	main.net.role = NetSession.Role.CLIENT
	main.hud._note_texts.clear()
	main.chest_suit()
	var late: NetProtocol.InputFrame = main.net.local_ops[0]
	panel.chest.slots[top] = null
	Suit.change_at(main.world.data, p.sim_position, inv, p.class_id(), late.cell, late.slot, late.count)
	main.net.local_ops.clear()
	main._await_suit()
	check(inv.armor != null and inv.armor.id == &"armor_t2" and panel.chest.slots[top] == null and main.hud._note_texts.has(NamesKo.SUIT_DONE_LEFT) and panel.suit_pieces().keys() == [0],
		"a friend took the coat first: the sword is changed, his own coat stays on (%s, %s)" % [Gear.describe_worn(inv), main.hud._note_texts])
	# In its stead lies another one of a friend's: that is on him now, his own where it lay, and the key gives it back.
	panel.chest.slots[top] = gear(&"armor_t1_fire")
	panel.suit.ids[1] = &"armor_t1"
	main.net.local_ops.clear()
	main._suit_asked = late
	main._suit_off = {1: gear(&"armor_t2")}
	main._suit_on = {1: gear(&"armor_t1")}
	Suit.change_at(main.world.data, p.sim_position, inv, p.class_id(), late.cell, 0b10, late.count)
	main._await_suit()
	check(inv.armor.id == &"armor_t1_fire" and panel.suit_pieces().has(1) and panel.chest.slots[top].id == &"armor_t2", "another coat lay there: his own is the set's now (%s)" % panel.chest.describe())
	Suit.change(panel.chest, inv, "paladin", 0b11, panel.suit.words(0b11))
	panel.chest.slots[top] = iron
	panel.suit.ids[0] = panel.chest.slots[panel.suit.slots[0]].id
	panel.suit.ids[1] = &"armor_t1"
	# And the other way round: a friend's coat lies where there was none.
	late.count = bare(panel.suit.slots[1] << Suit.SLOT_BITS, 0b10)
	var held_back: String = inv.describe() + panel.chest.describe()
	late.slot = 0b10
	check(Suit.change_at(main.world.data, p.sim_position, inv, p.class_id(), late.cell, late.slot, late.count).why == Suit.WHY_NOTHING and inv.describe() + panel.chest.describe() == held_back,
		"a slot he saw empty has a coat in it now: it is not his to put on")
	# The host is lost before the answer: nothing more to wait for, and no word of a refusal.
	main.hud._note_texts.clear()
	main.hud._refused = ""
	main.chest_suit()
	check(main._suit_asked != null and main.hud.wear_quiet, "setup: asked")
	main.net.role = NetSession.Role.OFFLINE
	main._await_suit()
	check(main._suit_asked == null and not main.hud.wear_quiet and panel.suit_asked.is_empty() and main.hud._note_texts.is_empty() and main.hud._refused.is_empty(), "the host is lost: over, without a word (%s)" % main.hud._note_texts)
	main.net.local_ops.clear()
	# Refused, with a place that has nothing on either side: that is no change.
	var hat: ItemStack = inv.put_on(Gear.PART_HAT, null)
	var free: int = panel.chest.slots.find(null)
	panel.suit.remember(panel.world, panel.map, panel.rect.position, Gear.PART_HAT + 1, &"", free)
	main.net.role = NetSession.Role.CLIENT
	main.hud._note_texts.clear()
	main.chest_suit()
	check_eq(main.net.local_ops[0].slot, 0b111, "asked for with it")
	main.net.local_ops.clear()
	main._await_suit()
	check(_said(main, Suit.WHY_NOTHING) and not main.hud._note_texts.has(NamesKo.SUIT_DONE_LEFT) and not main.hud._note_texts.has(NamesKo.SUIT_DONE), "refused is refused (%s)" % main.hud._note_texts)
	main.net.role = NetSession.Role.OFFLINE
	panel.suit.forget(Gear.PART_HAT + 1)
	inv.put_on(Gear.PART_HAT, hat)
	check_eq(inv.describe(), before, "(the bag as it was)")


## A guest puts three pieces away faster than the host answers (his part played here): each is remembered where it truly went, the window shut or not.
func _check_stored(main: Main) -> void:
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var panel: ChestPanel = main.hud.chest
	var had: Array[ItemStack] = Storage.copy_slots(panel.chest)
	var bag: Array[ItemStack] = inv.slots.duplicate()
	var kept: Suit = panel.suit
	panel.suit = Suit.new()
	panel.chest.slots.fill(null)
	panel.chest.slots[1] = gear(&"hat_t1", 60)  # another's, of the same kind
	inv.slots[8] = gear(&"sword_t1", 61)
	inv.slots[9] = gear(&"armor_t1", 62)
	inv.slots[10] = gear(&"hat_t1", 63)
	inv.slots[11] = gear(&"hat_t2", 64)
	main.net.role = NetSession.Role.CLIENT
	main.net.local_ops.clear()
	for slot: int in [8, 9, 10]:
		main.chest_store(slot)
	main._find_put_away()
	check(main.net.local_ops.size() == 3 and panel.suit.is_empty() and panel.suit_pieces().is_empty(), "asked for, nothing there yet: nothing remembered")
	panel.chest.slots[0] = ItemStack.new(&"stone_a", 1, 0)  # a friend was first at the slot they would have gone to
	for i: int in 3:
		var f: NetProtocol.InputFrame = main.net.local_ops[i]
		check(Storage.transfer(main.world.data, p.sim_position, inv, f.cell, false, f.slot).ok(), "the host's part")
		if i == 1:
			main._find_put_away()
			check_eq(panel.suit.slots, {0: 2, 1: 3} as Dictionary[int, int], "two came: they are remembered")
	main._find_put_away()
	check(panel.suit.slots == ({0: 2, 1: 3, 2: 4} as Dictionary[int, int]) and panel.suit_pieces()[2].durability == 63 and main._put_away.is_empty(), "all three, each in its own slot, the other's hat not taken for his: %s" % panel.suit.slots)
	main.net.local_ops.clear()
	main.chest_store(11)
	for t: int in Config.NET_SWAP_WAIT_TICKS:
		main._find_put_away()
	check(main._put_away.is_empty() and panel.suit.ids[2] == &"hat_t1", "one that never got there: given up, the old one stays")
	main.net.local_ops.clear()
	main.net.role = NetSession.Role.OFFLINE
	panel.suit = kept
	for i: int in had.size():
		panel.chest.slots[i] = had[i]
	for i: int in bag.size():
		inv.slots[i] = bag[i]


static func _said(main: Main, why: String) -> bool:
	return main.hud._note_texts.has(NamesKo.refusal(why)) or main.hud.refused_now() == NamesKo.refusal(why)


static func _action(id: StringName) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = id
	e.pressed = true
	return e
