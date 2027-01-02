extends "res://tests/base_test.gd"
## A material's card shows what it makes (Crafting.makes, InfoCard.Content.icons; docs/design/gear.md, ○): only what the stations' lists show this
## player, bright what those lists would make now; and it fits. A worn piece's card says what repairs it (InfoCard.note_of).

const C := preload("res://tests/test_combat.gd")
const STATIONS: Array[StringName] = [Crafting.HAND, Crafting.WORKBENCH, Crafting.ANVIL, Crafting.ALCHEMY, Crafting.RELIC, Crafting.CIRCLE]
const SILVER: StringName = &"ingot_silver"

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_lists()
	_check_bright()
	NamesKo.throws_told = true  # a Main of another test left its own
	_check_cards()
	_check_when_told()
	_check_mending()
	await _check_shows()
	for n: Node in _nodes:
		n.free()
	return failures


func _all_seen() -> Inventory:
	var inv: Inventory = Inventory.new()
	for id: StringName in ItemDB.ids():
		inv.seen[id] = true
	return inv


static func _named(rows: Array[Array]) -> Array[StringName]:
	var out: Array[StringName] = []
	for row: Array in rows:
		var id: StringName = row[0]
		out.append(id)
	return out


static func _icons_in(c: InfoCard.Content) -> Array[Array]:
	for block: Array in c.blocks:
		if InfoCard.Content.has_icons(block):
			return block[0][2]
	return []


## Nothing the stations do not list for him: with nothing seen, with each material alone, with silver and each other one, with all of them.
func _check_lists() -> void:
	var kinds: Dictionary[StringName, bool] = {}
	for r: Crafting.Recipe in Crafting.recipes():
		kinds[r.station] = true
	for kind: StringName in kinds:
		check(STATIONS.has(kind), "setup: station %s is looked at here" % kind)
	var knows: Array[Inventory] = [Inventory.new(), _all_seen()]
	for id: StringName in ItemDB.ids():
		if ItemDB.get_def(id) == null or Gear.max_durability(id) > 0:
			continue
		for also: Array in [[id], [id, SILVER], [id, &"planks", &"stone_a"]] as Array[Array]:
			var inv: Inventory = Inventory.new()
			for one: StringName in also:
				inv.seen[one] = true
			knows.append(inv)
	var some: int = 0
	var kept_back: int = 0
	for inv: Inventory in knows:
		var listed: Array[Crafting.Recipe] = []
		for kind: StringName in STATIONS:
			listed.append_array(Crafting.shown_recipes(kind, inv))
		for id: StringName in ItemDB.ids():
			var want: Dictionary[StringName, bool] = {}
			for r: Crafting.Recipe in listed:
				if r.forges and r.inputs[0].items().has(id):  # the piece itself: a card of gear has no such row
					continue
				if not r.is_repair() and not r.enchants() and not r.is_upgrade() and r.inputs.any(func(i: Crafting.Ingredient) -> bool: return i.items().has(id)):
					want[r.output] = true
			var got: Array[StringName] = _named(Crafting.makes(id, "paladin", inv))
			if got.size() != want.size() or not got.all(func(out: StringName) -> bool: return want.has(out)):
				check(false, "%s: %s where the stations list %s" % [id, got, want.keys()])
			some += got.size()
			kept_back += Crafting.makes(id, "paladin", knows[1]).size() - got.size()
	check(some > 0 and kept_back > 0, "setup: some shown (%d), some kept back (%d)" % [some, kept_back])
	var silver: Inventory = Inventory.new()
	silver.seen[SILVER] = true
	check_eq(_named(Crafting.makes(SILVER, "paladin", silver)), [&"armor_t2", &"hat_t2"] as Array[StringName], "no planks yet: the armour and its hat, no word of the weapons")
	check(Crafting.makes(SILVER, "paladin", Inventory.new()).is_empty(), "nothing had yet: nothing")
	check(Crafting.makes(ItemDB.MONEY, "paladin", _all_seen()).is_empty(), "money calls a boss: a secret till then")


## Bright: as the station would make it now, with the bag or with the chests beside it; those first.
func _check_bright() -> void:
	var inv: Inventory = _all_seen()
	for i: Crafting.Ingredient in Crafting.recipe(&"sword_t2").inputs:
		inv.add(i.item, i.count)
	for id: StringName in [SILVER, &"planks", &"ingot_iron", &"stone_a", &"wild_healing"] as Array[StringName]:
		var rows: Array[Array] = Crafting.makes(id, "paladin", inv)
		var dim_from: int = rows.size()
		for k: int in rows.size():
			var item: StringName = rows[k][0]
			var can: bool = rows[k][1]
			var made: bool = Crafting.recipes().any(func(r: Crafting.Recipe) -> bool: return r.output == item and not r.is_repair() and not r.enchants() and Crafting.refusal(r, "paladin", inv).is_empty())
			check_eq(can, made, "%s: %s bright as it can be made" % [id, item])
			if not can:
				dim_from = mini(dim_from, k)
			check(can == (k < dim_from), "%s: the bright first" % id)
	var full: Inventory = Crafting.copy_of(inv)
	for i: int in full.size():
		if full.slots[i] == null:
			full.slots[i] = ItemStack.new(&"sword_t1", 1, 0)
	check_eq(Crafting.makes(SILVER, "paladin", full), Crafting.makes(SILVER, "paladin", inv), "a full bag dims nothing")
	var hunter: Inventory = _all_seen()
	for i: Crafting.Ingredient in Crafting.recipe(&"snare").inputs:
		hunter.add(i.item, i.count)
	check([&"snare", true] in Crafting.makes(&"log", "archer", hunter) and [&"snare", false] in Crafting.makes(&"log", "paladin", hunter), "the archer's snare: dim for another")
	_check_counted()
	var silver: Array[Array] = Crafting.makes(SILVER, "paladin", inv)
	check([&"sword_t2", true] in silver and [&"armor_t2", true] in silver and [&"hat_t2", true] in silver, "silver for any one: %s" % [silver])
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == SILVER), 2)
	silver = Crafting.makes(SILVER, "paladin", inv)
	check([&"sword_t2", false] in silver and [&"armor_t2", false] in silver and silver[0] == [&"hat_t2", true], "two bars left: the hat, first: %s" % [silver])
	var store: WorldData.Chest = WorldData.Chest.new()
	Storage.put_in(store.slots, ItemStack.new(SILVER, 10, 0), 10)
	check([&"armor_t2", true] in Crafting.makes(SILVER, "paladin", inv, [store] as Array[WorldData.Chest]), "a chest's silver beside the open station counts")


## Asked again with nothing changed it is not counted again; with a slot written, a stack grown, a thing had, another class, another item or a chest's
## stack changed it is, and right.
func _check_counted() -> void:
	var inv: Inventory = _all_seen()
	var store: WorldData.Chest = WorldData.Chest.new()
	store.slots[0] = ItemStack.new(SILVER, 1, 0)
	var chests: Array[WorldData.Chest] = [store]
	inv.slots[3] = ItemStack.new(SILVER, 2, 0)
	var last: Array[Array] = Crafting.makes(SILVER, "paladin", inv, chests)
	var n: int = Crafting.makes_counted
	check(Crafting.makes(SILVER, "paladin", inv, chests) == last and Crafting.makes_counted == n, "the same: not counted again")
	check([&"armor_t2", false] in last, "setup: three of four")
	store.slots[0].count = 2
	check([&"armor_t2", true] in Crafting.makes(SILVER, "paladin", inv, chests), "one more in the chest")
	check([&"armor_t2", false] in Crafting.makes(SILVER, "paladin", inv), "without the chest")
	inv.slots[3].count = 4
	check([&"armor_t2", true] in Crafting.makes(SILVER, "paladin", inv), "the stack grown")
	inv.slots[3] = null
	check([&"armor_t2", false] in Crafting.makes(SILVER, "paladin", inv), "the slot emptied")
	var herbs: Inventory = _all_seen()
	herbs.slots[0] = ItemStack.new(&"wild_healing", 2, ItemDB.Grade.COMMON)
	var common: Array[Array] = Crafting.makes(&"wild_healing", "herbalist", herbs).duplicate()
	n = Crafting.makes_counted
	herbs.slots[0].grade = ItemDB.Grade.FINE
	Crafting.makes(&"wild_healing", "herbalist", herbs)
	check(Crafting.makes_counted == n + 1 and not common.is_empty(), "another grade: counted again")
	inv.seen.erase(&"planks")
	check_eq(_named(Crafting.makes(SILVER, "paladin", inv)), [&"armor_t2", &"hat_t2"] as Array[StringName], "had other things")


## On which cards, that they fit with it whole, and that it is the first to go.
func _check_cards() -> void:
	var inv: Inventory = _all_seen()
	var most: int = 0
	var tallest: int = 0
	for id: StringName in ItemDB.ids():
		for g: int in ItemDB.Grade.size():
			if ItemDB.normalize_grade(id, g) != g:
				continue
			var s: ItemStack = ItemStack.new(id, ItemDB.get_def(id).stack_max, g)
			var makes: Array[Array] = Crafting.makes(id, "", inv)
			var cards: Array[InfoCard.Content] = [InfoCard.of_sale(s, inv), InfoCard.of_sale(s, inv, null, WorldProgress.new())]
			for hint: String in ["swap", "drop", "store", "take"]:  # one of them, as Hud.card_now
				cards.append(InfoCard.of_gear(s, inv))
				cards[-1].line(NamesKo.hint(hint))
			for c: InfoCard.Content in cards:
				if c != cards[1] or not _icons_in(c).is_empty():  # with what he still buys today under it the longest loses them: then its words are all there (_check_words)
					check_eq(_icons_in(c), makes, "%s: its card's icons" % id)
				check(makes.is_empty() or s.max_durability() <= 0, "%s: gear is no material" % id)
				if s.max_durability() <= 0:
					tallest = maxi(tallest, InfoCard.height_of(c, InfoCard.rows_of(c).size()))
			check(_icons_in(InfoCard.of_stack(s)).is_empty(), "%s: not where nobody's bag is known" % id)
			_check_words(s, cards)
			most = maxi(most, makes.size())
			for row: Array in makes:
				var out: StringName = row[0]
				check(ItemIcons.texture_for(out) != null, "%s has a picture" % out)
	note("the most icons %d, the tallest card with them %d px of %d" % [most, tallest, InfoCard.BAG_MAX_H])
	check(tallest <= InfoCard.BAG_MAX_H, "they fit: %d" % tallest)
	check(most > InfoCard.ICONS_MAX and most - InfoCard.icons_shown(most) < 100, "setup: one has more than a row")
	check_eq([InfoCard.icons_shown(1), InfoCard.icons_shown(InfoCard.ICONS_MAX), InfoCard.icons_shown(InfoCard.ICONS_MAX + 1)], [1, InfoCard.ICONS_MAX, InfoCard.ICONS_MAX - 1], "all, or a place less")
	check(InfoCard.ICONS_MAX * InfoCard.ICON_STEP - 2 <= InfoCard.row_width(), "a full row is as wide as a line of text")
	check((InfoCard.ICONS_MAX - 1) * InfoCard.ICON_STEP + 1 + UiText.width("+99") <= InfoCard.row_width(), "and with +n")
	for i: int in Shop.offers().size():
		check(_icons_in(InfoCard.of_offer(Shop.new(), inv, i, 0)).is_empty(), "no offer of the merchant's")
	var full: InfoCard.Content = InfoCard.of_gear(ItemStack.new(SILVER, 1, 0), inv)
	var rows: int = InfoCard.rows_of(full).size()
	var high: int = InfoCard.height_of(full, rows)
	var bare: InfoCard.Content = InfoCard.of_gear(ItemStack.new(SILVER, 1, 0), inv)
	bare.leave_icons_out()
	check_eq(high - InfoCard.height_of(bare, InfoCard.rows_of(bare).size()), InfoCard.ICONS_H, "the card grows by the icons' own height")
	InfoCard._fit(full, high, [NamesKo.item_note(SILVER)])
	check_eq(InfoCard.height_of(full, InfoCard.rows_of(full).size()), high, "it fits: nothing goes")
	full.leave_out(["", NamesKo.item_note(SILVER)])
	check(not _icons_in(full).is_empty(), "an empty text is not them")
	full = InfoCard.of_gear(ItemStack.new(SILVER, 1, 0), inv)
	InfoCard._fit(full, high - 1, [NamesKo.item_note(SILVER)])
	check(_icons_in(full).is_empty() and full.says(NamesKo.item_note(SILVER)), "a pixel less: they go, the words stay")


## Of `s`, sold (the first two of `cards`) and held: with the pictures not in words as well what it is for, but something of what it is or where it
## comes from, and no word at the merchant's of its being sold; without them all its words.
func _check_words(s: ItemStack, cards: Array[InfoCard.Content]) -> void:
	var short: Array[String] = [NamesKo.item_does(s.id, s.grade, true), NamesKo.item_note(s.id, true)]
	var whole: Array[String] = [NamesKo.item_does(s.id, s.grade), NamesKo.item_note(s.id)]
	check(not "".join(whole).contains("‹") and not "".join(whole).contains("›") and not "".join(short).contains("›"), "%s: the marks are not shown" % s.id)
	if s.max_durability() > 0:
		return
	check(not "".join(short).is_empty(), "%s: more than a name and pictures" % s.id)
	for i: int in cards.size():
		var drawn: bool = not _icons_in(cards[i]).is_empty()
		for k: int in 2:
			var words: String = short[k] if drawn else whole[k]
			if i < 2:
				for sells: String in NamesKo.SELLS:
					words = words.trim_suffix(sells).strip_edges()
			check(words.is_empty() or cards[i].says(words), "%s, card %d: '%s'" % [s.id, i, words])
			check(short[k] == whole[k] or not drawn or not cards[i].says(whole[k]), "%s, card %d: the pictures say '%s'" % [s.id, i, whole[k]])


## The merchant's crystals to who never had one, where an element is put on his gear, and who throws a potion.
func _check_when_told() -> void:
	var knows: Inventory = _all_seen()
	var fresh: Inventory = Inventory.new()
	for i: int in Shop.offers().size():
		var id: StringName = Shop.offer_at(i).item
		if Element.CRYSTALS.has(id):
			var of: String = NamesKo.CRYSTAL_NEW.format({"element": NamesKo.ELEMENTS[Element.ALL[Element.CRYSTALS.find(id)]]})
			check(InfoCard.of_offer(Shop.new(), fresh, i, 0).says(of) and InfoCard.of_offer(Shop.new(), knows, i, 0).says(NamesKo.item_does(id)), "%s: '%s' till he had one" % [id, of])
	var who: Player = Player.new()
	who.setup(C.open_world(), "paladin", Vector2(160, 160))
	_nodes.append(who)
	var sword: ItemStack = ItemStack.new(&"sword_t2", 1, 0)
	var at: String = InfoCard._used_line(sword)
	check(not at.is_empty() and not InfoCard.of_stack(sword, who).says(at), "no crystal yet: not where one goes")
	who.inventory.seen[Element.CRYSTALS[1]] = true
	check(InfoCard.of_stack(sword, who).says(at), "one had: '%s'" % at)
	var was: bool = NamesKo.throws_told
	for told: bool in [true, false]:
		NamesKo.throws_told = told
		check_eq(NamesKo.item_note(&"potion_healing").is_empty() and NamesKo.item_note(&"potion_buff").is_empty(), not told, "who throws them: %s" % told)
		check(not NamesKo.item_note(&"potion_poison").is_empty(), "his own he is told of either way")
	NamesKo.throws_told = was


## Every worn piece, with an element or not: the anvil's own row (its material, held / needed) in its note, in the bag, a chest, at the merchant's
## and worn; not a whole one's. The note takes no more room than it did and no card loses another line to it.
func _check_mending() -> void:
	var who: Player = Player.new()
	who.setup(C.open_world(), "paladin", Vector2(160, 160))
	who.third_on = true
	_nodes.append(who)
	var told: int = 0
	var gone: int = 0
	var on_its_own: int = 0
	var cut: int = 0
	for id: StringName in ItemDB.ids():
		var most: int = Gear.max_durability(id)
		var old: String = NamesKo.item_note(id)
		if most <= 0:
			check_eq(InfoCard.note_of(ItemStack.new(id, 1, 0), _all_seen()), old, "%s: nothing to mend" % id)
			continue
		var row: Crafting.Recipe = Crafting.recipes().filter(func(r: Crafting.Recipe) -> bool: return r.is_repair() and r.repair == Element.plain(id))[0]
		var by: String = NamesKo.ingredient(row.inputs[0])
		if row.inputs[0].items().size() > 1:
			check(row.inputs[0].items().all(func(one: StringName) -> bool: return NamesKo.item(one).ends_with(" 가죽")), "%s: either is a hide" % id)
			by = "가죽"
		check(old.contains(". 모루에서 ") and old.ends_with("고칩니다."), "%s: its note ends with the anvil: %s" % [id, old])
		for held: int in [0, 1, 30, 120] as Array[int]:
			for mine: StringName in [&"", Gear.base(id) if not Gear.is_armor(id) else &"armor_t1"] as Array[StringName]:
				var inv: Inventory = Inventory.new()
				if held > 0:
					inv.add(row.inputs[0].item, held)
				if Gear.is_armor(mine):
					inv.wear(ItemStack.new(mine, 1, 0))
				elif not mine.is_empty():
					inv.add(mine, 1)
				check_eq(InfoCard.note_of(ItemStack.new(id, 1, 0), inv), old, "%s whole: as before" % id)
				for left: int in [most - 1, most / 2, 1, 0] as Array[int]:
					var s: ItemStack = ItemStack.new(id, 1, 0, left)
					var note_now: String = InfoCard.note_of(s, inv)
					var mends: String = "모루 수리: %s %d/%d" % [by, held, row.inputs[0].count]
					check(note_now.ends_with(". " + mends) or note_now.ends_with(".\n" + mends), "%s: %s" % [id, note_now])
					var longer: int = UiText.wrap(note_now, InfoCard.row_width()).size() - UiText.wrap(old, InfoCard.row_width()).size()
					check(longer <= 0 or longer == 1 and UiText.wrap(note_now, InfoCard.row_width())[-1] == mends, "%s: as many rows as before, or one of its own: %s" % [id, note_now])
					check(note_now.contains("\n") == (UiText.wrap(note_now.replace("\n", " "), InfoCard.row_width()).size() > UiText.wrap(old, InfoCard.row_width()).size()), "%s: on its own only where it would run over: %s" % [id, note_now])
					on_its_own += int(longer == 1)
					var after: Array[InfoCard.Content] = [InfoCard.of_gear(s, inv, who), InfoCard.of_sale(s, inv, who)]
					Gear.repair_on = false
					var before: Array[InfoCard.Content] = [InfoCard.of_gear(s, inv, who), InfoCard.of_sale(s, inv, who)]
					Gear.repair_on = true
					for k: int in 2:
						var short: String = note_now.get_slice("\n", note_now.get_slice_count("\n") - 1)
						told += int(after[k].says(short) or after[k].says(note_now))
						gone += int(not after[k].says(short) and not after[k].says(note_now))
						cut += int(short != note_now and after[k].says(short))
						check(InfoCard.height_of(after[k], InfoCard.rows_of(after[k]).size()) <= InfoCard.BAG_MAX_H, "%s: it fits" % id)
						check(not before[k].says(note_now), "setup: no repairs, the old words")
						after[k].reword(note_now, old)
						after[k].reword(short, old)
						var lost: Array[Array] = before[k].blocks.filter(func(b: Array) -> bool: return not after[k].blocks.has(b))
						check(lost.is_empty() or note_now.contains("\n") and lost.size() == 1 and str(lost[0][0][0]) == InfoCard.third_line(s, who),
							"%s (%d left): every other line is still there, but the third blow's, the first to go: %s" % [id, left, lost])
						check(note_now.contains("\n") or after[k].blocks == before[k].blocks, "%s (%d left): and no more of them" % [id, left])
					if Gear.is_armor(id):
						check(InfoCard.of_armor(s, "", inv).says(note_now), "%s worn: said too" % id)
	note("what repairs it: on %d cards, no room for the note on %d; on a line of its own in %d notes, alone on %d cards" % [told, gone, on_its_own, cut])
	check(on_its_own > 0 and cut > 0, "setup: some notes run over, and some cards have room for what repairs it alone")
	check(told > gone, "it is there on most")
	var store: WorldData.Chest = WorldData.Chest.new()
	Storage.put_in(store.slots, ItemStack.new(SILVER, 5, 0), 5)
	check(InfoCard.note_of(ItemStack.new(&"sword_t2", 1, 0, 9), Inventory.new(), [store] as Array[WorldData.Chest]).ends_with(" 5/1"), "a chest's beside the open anvil counts")


## --test-gear=makes..., cost...: each picture has it.
func _check_shows() -> void:
	for what: String in ["cost", "cost_worn"] as Array[String]:
		var stage: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		stage.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
		add_node(stage)
		await await_frames(2)
		stage._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=" + what, "--frames=1"])))
		await await_frames(GearShow.AFTER + 3)
		var piece: ItemStack = stage.player.inventory.armor if what == "cost_worn" else stage.player.inventory.stack_at(stage.player.inventory.selected)
		var told: String = InfoCard.note_of(piece, stage.player.inventory)
		check(told.contains(" 1/2") and stage.hud.card_now().icon == piece.id and stage.hud.card_now().says(told), "%s: %s" % [what, told])
		stage.queue_free()
		await await_frames(2)
	for what: String in ["makes", "makes_chest", "makes_sell", "makes_pad", "makes_many", "chest", "makes_named", "makes_log", "makes_log_own"] as Array[String]:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
		add_node(main)
		await await_frames(2)
		main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=" + what, "--frames=1"])))
		await await_frames(GearShow.AFTER + 3)
		if what == "chest":  # the anvil open, the silver in the chest beside it: a bag's card counts it as the row does
			var bag: Inventory = main.player.inventory
			var on: Vector2 = Vector2(Hud.slot_origin(bag.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == SILVER), bag.hotbar_size, main.hud.view_size())) + Vector2(5, 5)
			main.hud.hover_at(on)
			check(main.crafting_open() and [&"armor_t2", true] in _icons_in(main.hud.card_now()), "at the anvil: with the chest's silver")
			# A worn piece's card counts the same chest: a silver sword's in the bag, a silver armour's on.
			bag.wear(ItemStack.new(&"armor_t2", 1, 0, 9))
			var free: int = bag.slots.find(null)
			bag.slots[free] = ItemStack.new(&"sword_t2", 1, 0, 9)
			var held: int = bag.count_of(SILVER)
			var with_chest: int = Crafting.have_input(bag, Crafting.recipe(&"repair_sword_t2").inputs[0], main.hud.crafting.chests)
			var view: Vector2i = main.hud.view_size()
			for at: Vector2i in [Hud.slot_origin(free, bag.hotbar_size, view), Hud.armor_slot_origin(bag.hotbar_size, view)] as Array[Vector2i]:
				main.hud.hover_at(Vector2(at) + Vector2(5, 5))
				var worn: InfoCard.Content = main.hud.card_now()
				check(worn.blocks.any(func(b: Array) -> bool: return b.any(func(seg: Array) -> bool: return str(seg[0]).contains(" %d/1" % with_chest))), "at the anvil: %s is mended with the chest's silver too: %s" % [worn.icon, worn.blocks])
			check(free >= 0 and with_chest > held, "setup: %d in the bag, %d with the chest's" % [held, with_chest])
			bag.wear(null)
			bag.slots[free] = null
			main.close_crafting()
			main.hud.set_open(true)
			main.hud.hover_at(on)
			check([&"armor_t2", false] in _icons_in(main.hud.card_now()), "away from it: with the bag's alone: %s" % [_icons_in(main.hud.card_now())])
			main.queue_free()
			await await_frames(2)
			continue
		var c: InfoCard.Content = main.hud.card_now()
		check(main.chest_open() == (what == "makes_chest") and main.shop_open() == (what == "makes_sell") and Pad.on == (what == "makes_pad"), "%s: where" % what)
		check(c != null and c.icon == (&"planks" if what == "makes_many" else &"log" if what.begins_with("makes_log") else SILVER), "%s: the card" % what)
		var got: Array[Array] = _icons_in(c) if c != null else [] as Array[Array]
		if what == "makes_many":
			check(got.size() > InfoCard.ICONS_MAX, "%s: more than a row: %d" % [what, got.size()])
		elif what.begins_with("makes_log"):
			check(_named(got).has(&"snare") == (what == "makes_log") and _named(got).has(&"planks"), "%s: the archer's snare: %s" % [what, got])
		else:
			check([&"hat_t2", true] in got and [&"armor_t2", false] in got, "%s: both kinds: %s" % [what, got])
		check(c.says("만드는 것") == (what == "makes_named"), "%s: words before them only there" % what)
		check(main.hud.card.visible and main.hud.card.rect.position.y >= 0, "%s: on the screen" % what)
		main.queue_free()
		await await_frames(2)
		check(InfoCard.test_label.is_empty() and not InfoCard.test_own, "%s: put back after it" % what)
