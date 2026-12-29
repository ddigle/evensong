extends "res://tests/base_test.gd"
## A material's card shows what it makes (Crafting.makes, InfoCard.Content.icons; docs/design/gear.md, ○): only what the stations' lists show this
## player, bright what those lists would make now; and it fits.

const STATIONS: Array[StringName] = [Crafting.HAND, Crafting.WORKBENCH, Crafting.ANVIL, Crafting.ALCHEMY, Crafting.RELIC, Crafting.CIRCLE]
const SILVER: StringName = &"ingot_silver"


func run() -> Array[String]:
	_check_lists()
	_check_bright()
	_check_cards()
	await _check_shows()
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
	check_eq(_named(Crafting.makes(SILVER, "paladin", silver)), [&"armor_t2"] as Array[StringName], "no planks yet: the armour, no word of the weapons")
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
	check([&"sword_t2", true] in silver and [&"armor_t2", false] in silver, "silver for a sword: %s" % [silver])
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
	inv.slots[3] = ItemStack.new(SILVER, 4, 0)
	var last: Array[Array] = Crafting.makes(SILVER, "paladin", inv, chests)
	var n: int = Crafting.makes_counted
	check(Crafting.makes(SILVER, "paladin", inv, chests) == last and Crafting.makes_counted == n, "the same: not counted again")
	check([&"armor_t2", false] in last, "setup: five of six")
	store.slots[0].count = 2
	check([&"armor_t2", true] in Crafting.makes(SILVER, "paladin", inv, chests), "one more in the chest")
	check([&"armor_t2", false] in Crafting.makes(SILVER, "paladin", inv), "without the chest")
	inv.slots[3].count = 6
	check([&"armor_t2", true] in Crafting.makes(SILVER, "paladin", inv), "the stack grown")
	inv.slots[3] = null
	check([&"armor_t2", false] in Crafting.makes(SILVER, "paladin", inv), "the slot emptied")
	inv.seen.erase(&"planks")
	check_eq(_named(Crafting.makes(SILVER, "paladin", inv)), [&"armor_t2"] as Array[StringName], "had other things")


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
			var cards: Array[InfoCard.Content] = [InfoCard.of_sale(s, inv)]
			for hint: String in ["swap", "drop", "store", "take"]:  # one of them, as Hud.card_now
				cards.append(InfoCard.of_gear(s, inv))
				cards[-1].line(NamesKo.hint(hint))
			for c: InfoCard.Content in cards:
				check_eq(_icons_in(c), makes, "%s: its card's icons" % id)
				check(makes.is_empty() or s.max_durability() <= 0, "%s: gear is no material" % id)
				if s.max_durability() <= 0:
					tallest = maxi(tallest, InfoCard.height_of(c, InfoCard.rows_of(c).size()))
			check(_icons_in(InfoCard.of_stack(s)).is_empty(), "%s: not where nobody's bag is known" % id)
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
	var bare: InfoCard.Content = InfoCard.of_stack(ItemStack.new(SILVER, 1, 0))
	check_eq(high - InfoCard.height_of(bare, InfoCard.rows_of(bare).size()), InfoCard.ICONS_H, "the card grows by the icons' own height")
	InfoCard._fit(full, high, [NamesKo.item_note(SILVER)])
	check_eq(InfoCard.height_of(full, InfoCard.rows_of(full).size()), high, "it fits: nothing goes")
	full.leave_out(["", NamesKo.item_note(SILVER)])
	check(not _icons_in(full).is_empty(), "an empty text is not them")
	full = InfoCard.of_gear(ItemStack.new(SILVER, 1, 0), inv)
	InfoCard._fit(full, high - 1, [NamesKo.item_note(SILVER)])
	check(_icons_in(full).is_empty() and full.says(NamesKo.item_note(SILVER)), "a pixel less: they go, the words stay")


## --test-gear=makes...: each picture has it.
func _check_shows() -> void:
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
			check([&"sword_t2", true] in got and [&"armor_t2", false] in got, "%s: both kinds: %s" % [what, got])
		check(c.says("만드는 것") == (what == "makes_named"), "%s: words before them only there" % what)
		check(main.hud.card.visible and main.hud.card.rect.position.y >= 0, "%s: on the screen" % what)
		main.queue_free()
		await await_frames(2)
		check(InfoCard.test_label.is_empty() and not InfoCard.test_own, "%s: put back after it" % what)
