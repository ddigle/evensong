extends "res://tests/base_test.gd"
## The merchant's arrow (gear better than one's own) in the open bag and an open chest (Gear.bettering, Hud.better_slots, ChestPanel.better), and that
## the card of the same slot says so too.

const C := preload("res://tests/test_combat.gd")
## Where a better weapon's icon has its tier's stars, one or two over each other (fable-icons/src/build.py), in the icon's px (the slot's less one).
const TIER_STARS: Array[String] = ["..k..", ".kSk.", "kSWSk", ".kSk.", "..k..", ".kSk.", "kSWSk", ".kSk.", "..k.."]  # build.py's MARK2, both tiers' place and gold
const ARROW: Array[String] = ["...k...", "..kgk..", ".kgggk.", "kgggggk", "kkgggkk", ".kgggk.", ".kkkkk."]  # as it was chosen
const CLASSES: Array[String] = ["paladin", "archer", "cleric", "miner", "herbalist"]


var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_rule()
	_check_cards()
	_check_every_piece()
	_check_anvil_card()
	_check_corner()
	for what: String in ["better", "better_chest", "better_pad", "better_sell", "better_tool"]:
		await _check_show(what)
	for n: Node in _nodes:
		n.free()
	return failures


func _bag(ids: Array[StringName], armor: StringName = &"") -> Inventory:
	var inv: Inventory = Inventory.new()
	for i: int in ids.size():
		if not ids[i].is_empty():
			inv.slots[i] = ItemStack.new(ids[i], 1, 0)
	if not armor.is_empty():
		inv.wear(ItemStack.new(armor, 1, 0))
	return inv


func _marks(inv: Inventory, who: String = "paladin") -> Array[int]:
	return Gear.bettering(inv, who)


## In words: against the weapon in hand, or the one X takes with another thing in hand.
func _check_rule() -> void:
	var none: Array[int] = []
	var inv: Inventory = _bag([&"sword", &"sword_t1", &"sword_t2", &"bow_t2", &"pickaxe", &"armor_t1", &"planks"])
	check_eq(_marks(inv), [1, 2, 5] as Array[int], "the first sword in hand: iron, silver, an armour with none on; no bow")
	inv.select(1)
	check_eq(_marks(inv), [2, 5] as Array[int], "iron in hand: silver alone")
	inv.select(2)
	check_eq(_marks(inv), [5] as Array[int], "silver in hand: no sword")
	inv.select(4)
	check_eq(_marks(inv), [1, 2, 5] as Array[int], "the pickaxe in hand: against the one X takes, the first")
	check_eq(_marks(inv, "archer"), [5] as Array[int], "an archer's bow is the one X takes")
	for tool: int in [0, 1, 3]:
		var one: Inventory = _bag([&"sword_t1", &"pickaxe", &"sword", &""])
		one.select(tool)
		check_eq(_marks(one), none if tool != 2 else [0] as Array[int], "slot %d in hand: the only good sword is what one fights with" % tool)
	inv = _bag([&"sword_t2", &"sword_t1"], &"armor_t2")
	inv.slots[3] = ItemStack.new(&"armor_t1", 1, 0)
	check_eq(_marks(inv), none, "nothing under silver")
	inv.slots[0].durability = 0
	inv.armor.durability = 0
	check_eq(_marks(inv), [1, 3] as Array[int], "over broken silver it is")
	inv = Inventory.new()
	inv.slots[Config.HOTBAR_SLOTS + 2] = ItemStack.new(&"sword", 1, 0)
	check_eq(_marks(inv), [Config.HOTBAR_SLOTS + 2] as Array[int], "no weapon on the hotbar: the one behind it")
	inv.slots[0] = ItemStack.new(&"bow_t2", 1, 0)
	inv.select(3)
	check_eq(_marks(inv), [Config.HOTBAR_SLOTS + 2] as Array[int], "X takes another class's there, which is not what one fights with")
	inv.slots[Config.HOTBAR_SLOTS + 5] = ItemStack.new(&"sword_t2", 1, 0)
	check_eq(_marks(inv), [Config.HOTBAR_SLOTS + 5] as Array[int], "two behind it: the better one alone")
	inv.slots[Config.HOTBAR_SLOTS + 2] = null
	inv.slots[Config.HOTBAR_SLOTS + 5].durability = 0
	check_eq(_marks(inv), none, "one broken and no other: no better than it is")
	inv.wear(ItemStack.new(&"armor_t1", 1, 0))
	check(not Gear.betters(inv, inv.armor, "paladin"), "the armour on is no better than itself")
	check(Gear.bettering(null, "paladin").is_empty(), "no bag")


## The arrow and the card on one slot, in the bag, a chest and at the merchant's, whatever is in hand: no arrow over a card that says less damage or
## defence, none missing where it says more. What it is set beside is what X takes (Main.weapon_slot).
func _check_cards() -> void:
	var with_arrow: int = 0
	var without: int = 0
	var shop: Shop = Shop.new()
	for who: String in CLASSES:
		var p: Player = Player.new()
		p.setup(C.open_world(), who, Vector2(160, 160))
		_nodes.append(p)
		var own: StringName = Combat.class_weapon(who)
		var pieces: Array[StringName] = [&"", own, StringName("%s_t1" % own), StringName("%s_t2_fire" % own)]
		for on_bar: StringName in pieces:
			for behind: StringName in pieces:
				for third: StringName in pieces:
					for hand: int in 3:
						var inv: Inventory = _bag([on_bar, &"planks", &"bow_t1" if own != &"bow" else &"sword_t1"] as Array[StringName], &"armor_t1")
						inv.slots[Config.HOTBAR_SLOTS + 1] = ItemStack.new(behind, 1, 0) if not behind.is_empty() else null
						inv.slots[Config.HOTBAR_SLOTS + 2] = ItemStack.new(third, 1, 0, 0 if hand == 2 and third != own else -1) if not third.is_empty() else null
						inv.slots[Config.HOTBAR_SLOTS + 3] = ItemStack.new(&"armor_t2", 1, 0)
						inv.select(hand)
						var fights: ItemStack = inv.stack_at(Main.weapon_slot(inv, who))
						if fights != null and Gear.base(fights.id) == own:
							check(not Gear.betters(inv, fights, who), "%s: what X takes is no better than itself" % who)
							check_eq(Gear.rival(inv, ItemStack.new(own, 1, 0), who), fights, "%s, slot %d in hand: beside what X takes" % [who, hand])
						var marks: Array[int] = _marks(inv, who)
						for i: int in inv.size():
							var s: ItemStack = inv.stack_at(i)
							if s == null or Gear.base(s.id) != own and not Gear.is_armor(s.id):
								check(not marks.has(i), "%s: nothing on slot %d" % [who, i])
								continue
							var says: int = _more_of(InfoCard.of_gear(s, inv, p), s, inv)
							check((says > 0) == marks.has(i) or says == 0 and Gear.rival(inv, s, who) == null, "%s, slot %d in hand, %s of %s: arrow %s, the card %d" % [who, hand, s.id, marks, marks.has(i), says])
							with_arrow += int(marks.has(i))
							without += int(says < 0)
							var there: ItemStack = s.copy()  # the like of it in a chest
							says = _more_of(InfoCard.of_gear(there, inv, p), there, inv)
							check(Gear.betters(inv, there, who) == (says > 0) or says == 0 and Gear.rival(inv, there, who) == null, "%s: %s in a chest" % [who, s.id])
						var more: int = 0
						for k: int in Shop.offers().size():
							var o: Shop.Offer = Shop.offers()[k]
							var piece: ItemStack = ItemStack.new(o.item, 1, o.grade)
							if Gear.base(o.item) == own or Gear.is_armor(o.item):
								more = _says_more(InfoCard.of_offer(shop, inv, k, 0, p))
								check(Gear.betters(inv, piece, who) == (more > 0) or more == 0 and Gear.rival(inv, piece, who) == null, "%s: %s at the merchant's" % [who, o.item])
	check(with_arrow > 100 and without > 100, "setup: %d arrows, %d cards that say less" % [with_arrow, without])


## 1 where card `c` says more damage or defence than what it is set beside, -1 less, 0 neither.
static func _says_more(c: InfoCard.Content) -> int:
	for block: Array in c.blocks:
		for seg: Array in block:
			var text: String = seg[0]
			if text.contains("→") and (text.begins_with("피해 ") or text.begins_with("방어 ")):
				return 1 if seg[1] == UiText.GOLD else -1 if seg[1] == InfoCard.BAD else 0
	return 0


## The arrow on armour `s` whose defence is that of the one worn: it does something more, and its card says so in its own words (Gear.has_trait).
static func _more_of(c: InfoCard.Content, s: ItemStack, inv: Inventory) -> int:
	var says: int = _says_more(c)
	var on: ItemStack = Gear.rival(inv, s) if Gear.is_armor(s.id) else null
	return 1 if says == 0 and on != null and Gear.has_trait(s) and not Gear.has_trait(on) and c.says(NamesKo.item_does(s.id)) else says


## A row's card at the anvil sets what it makes beside the same: with the pickaxe in hand the first sword on the hotbar, not the silver one behind.
func _check_anvil_card() -> void:
	var p: Player = Player.new()
	p.setup(C.open_world(), "paladin", Vector2(160, 160))
	_nodes.append(p)
	var inv: Inventory = _bag([&"sword", &"pickaxe"] as Array[StringName])
	inv.slots[Config.HOTBAR_SLOTS + 1] = ItemStack.new(&"sword_t2", 1, 0)
	inv.select(1)
	check_eq(_says_more(InfoCard.of_recipe(Crafting.recipe(&"sword_t1"), "paladin", inv, null, null, p)), 1, "iron at the anvil: more than the first sword, which X takes")


## Any two pieces, one in hand or on and one in the bag: the merchant's own rule for the same piece (Gear.betters), with every class.
func _check_every_piece() -> void:
	var ids: Array[StringName] = []
	for id: StringName in ItemDB.ids():
		if Gear.is_armor(id) or Config.WEAPON_ATTACKS.has(Gear.base(id)):
			ids.append(id)
	var marked: int = 0
	for who: String in CLASSES:
		for mine: StringName in ids:
			if not Gear.is_armor(mine) and Gear.base(mine) != Combat.class_weapon(who):
				continue
			for other: StringName in ids:
				var inv: Inventory = _bag([] as Array[StringName], mine) if Gear.is_armor(mine) else _bag([mine] as Array[StringName])
				var s: ItemStack = ItemStack.new(other, 1, 0)
				var want: bool = Gear.betters(inv, s, who)
				inv.slots[Config.HOTBAR_SLOTS + 1] = s  # off the hotbar: on it X might take it
				if _marks(inv, who).has(Config.HOTBAR_SLOTS + 1) != want:
					check(false, "%s, %s with %s in the bag: %s wanted" % [who, mine, other, want])
				marked += int(want)
	check(marked > 100, "setup: some are better: %d" % marked)


static func _clear(arrow: Array[Vector2i], r: Rect2i) -> bool:
	return not arrow.any(func(at: Vector2i) -> bool: return r.has_point(at))


## The arrow (eyes new to the game chose it): its place, its green in a dark rim, a head wider than its stem. No other mark's px are under it.
func _check_corner() -> void:
	check_eq(ShopPanel.BETTER, ARROW as Array, "the shape chosen")
	check_eq(ShopPanel.BETTER_AT, Vector2i(-Hud.GAP, 7), "on the left edge of the slot, as far as the slot before it")
	check_eq(ShopPanel.BETTER_COLORS["g"], Color8(0xa8, 0xd8, 0x5c), "green: gold read as a blessing")
	check(ShopPanel.BETTER_COLORS["k"].get_luminance() < 0.15, "a dark rim")
	var px: Dictionary[Vector2i, Color] = ShopPanel.better_px(Vector2i(100, 50))
	var arrow: Array[Vector2i] = []
	var wide: Array[int] = []
	for y: int in ShopPanel.BETTER.size():
		var row: String = ShopPanel.BETTER[y]
		wide.append(row.count("g"))
		check(wide[y] == 0 or row.contains("g".repeat(wide[y])) and row.count("g") + 2 * row.find("g") == row.length(), "row %d: filled, in the middle" % y)
		check(row == row.reverse(), "row %d: the same on both sides" % y)
		for x: int in row.length():
			var at: Vector2i = ShopPanel.BETTER_AT + Vector2i(x, y)
			check_eq(px.get(Vector2i(100, 50) + at), ShopPanel.BETTER_COLORS.get(row[x]), "(%d, %d): drawn as it is written" % [x, y])
			if row[x] != ".":
				arrow.append(at)
			if row[x] == "g":
				for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT] as Array[Vector2i]:
					check(px.has(Vector2i(100, 50) + at + by), "(%d, %d): green within the rim" % [x, y])
	check_eq(px.size(), arrow.size(), "and nothing else drawn")
	check_eq(wide, [0, 1, 3, 5, 3, 3, 0] as Array[int], "a head of five on a stem of three, rows of the rim alone over and under it")
	for y: int in TIER_STARS.size():
		for x: int in TIER_STARS[y].length():
			var at: Vector2i = Vector2i(x + 1, y + 1)
			check(TIER_STARS[y][x] == "." or not arrow.has(at) or TIER_STARS[y][x] == "k" and px[Vector2i(100, 50) + at] == ShopPanel.BETTER_COLORS["k"], "(%d, %d): no star's px, or its dark rim under the arrow's" % [at.x, at.y])
	check(arrow.all(func(at: Vector2i) -> bool: return at.x >= -Hud.GAP), "nothing on the slot before")
	for id: StringName in ItemDB.ids():
		if Gear.is_armor(id) or Config.WEAPON_ATTACKS.has(Gear.base(id)):
			var icon: Image = ItemIcons.texture_for(id).get_image()
			var hidden: int = arrow.filter(func(at: Vector2i) -> bool: return at.x > 0 and icon.get_pixel(at.x - 1, at.y - 1).a8 > 0).size()
			check(hidden <= 8, "%s: %d px of it under the arrow: its grip shows" % [id, hidden])
	check(_clear(arrow, Rect2i(Hud.DUR_AT, Hud.DUR_SIZE)), "clear of the durability")
	check(_clear(arrow, Rect2i(Hud.SLOT - 2 - Hud.NEEDED, 2, Hud.NEEDED, Hud.NEEDED)), "clear of the corner of what is needed")
	var starred: int = 0
	for id: StringName in ItemDB.ids():
		if Config.WEAPON_ATTACKS.has(Gear.base(id)) and Element.of(id).is_empty() and id != Gear.base(id):
			starred += 1
			var img: Image = ItemIcons.texture_for(id).get_image()
			for y: int in TIER_STARS.size() if String(Gear.base(id)) + "_t2" == String(id) else 4:
				for x: int in TIER_STARS[y].length():
					var there: Color = img.get_pixel(x, y)
					check(TIER_STARS[y][x] not in ["S", "W"] or there.a8 == 255 and there.get_luminance() > 0.6, "%s: a star's px at (%d, %d), as TIER_STARS has it" % [id, x, y])
			var first: Image = ItemIcons.texture_for(StringName(String(Gear.base(id)) + "_t1")).get_image()
			check_eq(img.get_pixel(2, 2), first.get_pixel(2, 2), "%s: a star is the same gold in every tier, so only their number tells" % id)
	check(starred >= 10, "setup: %d with stars" % starred)
	var stone: Rect2i = Rect2i(Vector2i.ONE + ItemIcons.ELEMENT_AT, Vector2i(str(ItemIcons.ELEMENT_MARK[0]).length(), ItemIcons.ELEMENT_MARK.size()))
	check(_clear(arrow, stone), "clear of an element's stone")
	check(Rect2i(1, 1, ItemIcons.SIZE, ItemIcons.SIZE).encloses(stone), "the stone within the icon")
	check(not stone.intersects(Rect2i(Hud.DUR_AT, Hud.DUR_SIZE)), "the stone clear of the durability")
	check(not stone.intersects(Rect2i(Hud.SLOT - 2 - Hud.NEEDED, 2, Hud.NEEDED, Hud.NEEDED)), "the stone clear of the corner of what is needed")
	for id: StringName in ItemDB.ids():
		if Gear.max_durability(id) <= 0:
			continue
		var each: int = Shop.pays_for_stack(ItemStack.new(id, 1, 0))
		var digits: int = str(each).length() * 4 - 1
		var price: Rect2i = Rect2i(Hud.SLOT - 3 - digits, 2, digits + 1, 6)
		check(_clear(arrow, price), "%s: clear of its price, %d" % [id, each])
		check(not stone.intersects(price), "%s: the stone clear of its price" % id)
		check(Shop.offers().all(func(o: Shop.Offer) -> bool: return o.item != id or str(o.cap).length() * 4 <= Hud.SLOT - 3 - (ShopPanel.BETTER_AT.x + str(ShopPanel.BETTER[0]).length()) + 1), "%s: clear of how many he has" % id)
	for r: Crafting.Recipe in Crafting.recipes():
		check(Gear.max_durability(r.output) <= 0 or r.out_grade != ItemDB.Grade.FINE, "%s: no gear is FINE" % r.id)


func _check_show(what: String) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=" + what, "--frames=1"])))
	await await_frames(GearShow.AFTER + 3)
	var inv: Inventory = main.player.inventory
	var marked: Array[StringName] = []
	for slot: int in main.hud.better_slots():
		marked.append(inv.stack_at(slot).id)
	marked.sort()
	var want: Array[StringName] = [&"armor_t2", &"sword_t1", &"sword_t2_fire"]
	want.sort()
	check_eq(marked, want, "%s: marked in the bag" % what)
	var other: int = inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.max_durability() <= 0 and s.id != &"sword")
	inv.select(other)
	marked.clear()
	for slot: int in main.hud.better_slots():
		marked.append(inv.stack_at(slot).id)
	marked.sort()
	check(other >= 0 and other < inv.hotbar_size and marked == want, "%s: the same with %s in hand: %s" % [what, inv.stack_at(other).id, marked])
	check(main.hud.open and main.chest_open() == (what == "better_chest") and main.shop_open() == (what in ["better_sell", "better_tool"]) and Pad.on == (what == "better_pad"), "%s: where" % what)
	if what == "better_chest":
		var there: Array[StringName] = []
		for i: int in main.hud.chest.chest.slots.size():
			if main.hud.chest.better(i):
				there.append(main.hud.chest.chest.slots[i].id)
		check_eq(there, [&"sword_t2", &"armor_t2_fire"] as Array[StringName], "marked in the chest: no bow, nor the first sword")
		main.close_chest()
	elif main.shop_open():
		if what == "better_tool":
			inv.select(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"pickaxe"))
			var iron: int = Shop.offers().find_custom(func(o: Shop.Offer) -> bool: return o.item == &"sword_t1")
			check(inv.selected >= 0 and main.hud.shop.selected == iron and main.hud.shop.better(iron), "the pickaxe in hand: the merchant's iron sword is better than the first one, whatever lies in the bag")
			check_eq(_says_more(main.hud.card_now()), 1, "and its card says so")
		main.close_shop()
	main.hud.set_open(false)
	check(main.hud.better_slots().is_empty(), "%s: the bag shut: none on the hotbar" % what)
	main.queue_free()
	await await_frames(2)
	check(not Pad.on, "%s: the controller is put down after it" % what)
