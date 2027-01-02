extends "res://tests/base_test.gd"
## The third dungeon's gear (docs/design/gear-third.md): silver forged anew at the anvil with all that is in it, what it does as silver did and by how much more, that
## silver mends it, its cards, the host's craft, and that nobody who never held the third ore sees a row or a word of any of it.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const SessionHostScript := preload("res://net/session_host.gd")
const WEAPONS: Dictionary[String, StringName] = {"paladin": &"sword", "archer": &"bow", "cleric": &"holy_light", "miner": &"pickaxe", "herbalist": &"sickle"}
const WORD: String = "셋째"  # what all of it is called till it has its names

var _seq: int = 0


func run() -> Array[String]:
	_check_rows()
	_check_forge()
	_check_which()
	_check_numbers()
	_check_as_silver()
	_check_fire()
	_check_unseen()
	_check_cards()
	_check_host()
	await _check_game()
	return failures


static func _pieces() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(Config.GEAR_REPAIR_THIRD.keys())
	return out


static func _of(third: StringName) -> StringName:
	return StringName(String(third).replace("_t3", "_t2"))


## A bag of who has all it takes: bars and crystals for one of them, seen.
static func _bag(gear: Array[ItemStack], bars: int = 4, crystals: int = 8) -> Inventory:
	var inv: Inventory = Inventory.new()
	for i: int in gear.size():
		inv.slots[i] = gear[i]
		inv.note_seen(Element.plain(gear[i].id))
	inv.add(&"ingot_third", bars)
	inv.add(&"crystal_ice", crystals / 2)
	inv.add(&"crystal_fire", crystals - crystals / 2)
	return inv


func _check_rows() -> void:
	var first: int = Crafting.index_of(&"ingot_third")
	var rows: Array[Crafting.Recipe] = Crafting.recipes()
	check(rows.slice(0, first).all(func(r: Crafting.Recipe) -> bool: return not String(r.id).contains("_t3") and not r.inputs.any(func(i: Crafting.Ingredient) -> bool: return String(i.item).contains("_third")))
		and rows.slice(first).all(func(r: Crafting.Recipe) -> bool: return String(r.output).contains("_t3") or r.output == &"ingot_third" or r.call == Config.CALL_DEMON or r.output == Config.ALTAR_UPGRADE3), "all of its rows after all there were: a CRAFT index keeps its meaning")
	var forges: Array[Crafting.Recipe] = rows.filter(func(r: Crafting.Recipe) -> bool: return r.forges)
	check_eq(forges.map(func(r: Crafting.Recipe) -> StringName: return r.output), _pieces(), "one for each piece")
	for r: Crafting.Recipe in forges:
		var at: String = String(r.id)
		check(r.inputs[0].item == _of(r.output) and r.inputs[0].stays and r.inputs[0].items().size() == 1 + Element.ALL.size() and not r.enchants() and not r.for_him(), at + ": of the silver one, whatever is on it")
		check(r.station == Crafting.ANVIL and r.classes.is_empty() and Hammer.heats(r) and Crafting.pinnable(r, "miner") and not Crafting.makes_many(r), at + ": at the anvil, anyone's, with a blow after it, and it may be kept on the screen")
		check_eq(r.inputs.slice(1).map(func(i: Crafting.Ingredient) -> int: return i.count), [2, 4] if Gear.part_of(r.output) == Gear.PART_HAT else [4, 8] if Gear.is_armor(r.output) else [4, 4], at + ": bars and crystals")
		check_eq(r.inputs[2].items()[-1], &"crystal_ice", at + ": the ice, that puts out fire, goes last")
		check(UiText.width(NamesKo.recipe_label(r)) <= NamesKo.TALENT_ROW_W, at + ": its row has room beside three materials")
		check(ItemDB.has(Element.variant(r.output, Element.ICE)) and Crafting.recipe(Element.variant(r.output, Element.ICE)).station == Crafting.CIRCLE, at + ": enchanted as the silver")
	check_eq(NamesKo.ingredient(Crafting.recipe(&"sword_t3").inputs[2]), NamesKo.ANY_CRYSTAL, "any crystal")


func _check_forge() -> void:
	for element: StringName in [&"", Element.EARTH] as Array[StringName]:
		for third: StringName in _pieces():
			for worn: bool in ([false, true] if Gear.is_armor(third) else [false]) as Array[bool]:
				var what: String = "%s %s%s" % [third, element, " worn" if worn else ""]
				var s: ItemStack = ItemStack.new(_of(third) if element.is_empty() else Element.variant(_of(third), element), 1, 0, 30)
				s.rune = {Gear.PART_TOP: Talents.WIDE, Gear.PART_HAT: Talents.SPITS}.get(Gear.part_of(third), Talents.LEADER)
				s.stone = RuneStone.STEADY
				s.tempered = 3
				var inv: Inventory = _bag([s] as Array[ItemStack], 5, 9)
				if worn:
					inv.slots[0] = null
					inv.put_on(Gear.part_of(third), s)
				var r: Crafting.Recipe = Crafting.recipe(third)
				var o: Crafting.Outcome = Crafting.craft(r, "miner", inv)
				check(o.ok() and o.piece == s and o.item == s.id and (inv.piece(Gear.part_of(third)) if worn else inv.slots[0]) == s, "%s: forged, the very piece where it was (%s)" % [what, o.why])
				check_eq([s.id, s.durability, s.rune, s.stone, s.tempered], [third if element.is_empty() else Element.variant(third, element), Config.GEAR_DURABILITY[third],
					{Gear.PART_TOP: Talents.WIDE, Gear.PART_HAT: Talents.SPITS}.get(Gear.part_of(third), Talents.LEADER), RuneStone.STEADY, 3], what + ": whole, with its element, talent, stone and tempered uses")
				check(Talents.working(s) == s.rune and RuneStone.working(s) == s.stone and inv.has_seen(s.id), what + ": and they work")
				check_eq([inv.count_of(&"ingot_third"), inv.count_of(&"crystal_fire") + inv.count_of(&"crystal_ice")], [5 - r.inputs[1].count, 9 - r.inputs[2].count], what + ": for the bars and the crystals")
				check(inv.count_of(&"crystal_ice") >= mini(4, 9 - r.inputs[2].count), what + ": the ice last")
				check_eq(Crafting.craft(r, "miner", inv).why, Crafting.WHY_MISSING, what + ": once")
	# a broken one, whose element is gone with the break, too
	var broken: ItemStack = ItemStack.new(&"bow_t2", 1, 0, 0)
	broken.rune = Talents.FANGS
	check(Crafting.craft(Crafting.recipe(&"bow_t3"), "archer", _bag([broken] as Array[ItemStack])).ok() and broken.id == &"bow_t3" and not broken.broken() and broken.rune == Talents.FANGS, "a broken one as well, and it is whole")
	# the ore in hand is melted in the same press, out of a chest beside the anvil too
	var chest: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	chest.slots[0] = ItemStack.new(&"ore_third", 3, 0)
	var inv: Inventory = _bag([ItemStack.new(&"sword_t2", 1, 0)] as Array[ItemStack], 1)
	inv.note_seen(&"ore_third")
	var o: Crafting.Outcome = Crafting.craft(Crafting.recipe(&"sword_t3"), "paladin", inv, null, null, [chest] as Array[WorldData.Chest])
	check(o.ok() and o.steps.size() == 3 and chest.slots[0] == null and inv.slots[0].id == &"sword_t3", "the ore is melted for it first (%s, %d)" % [o.why, o.steps.size()])
	# a full bag is no hindrance: nothing comes into it
	var full: Inventory = _bag([ItemStack.new(&"sword_t2", 1, 0)] as Array[ItemStack], 5, 10)
	for i: int in full.size():
		full.slots[i] = ItemStack.new(&"stone_block", 99, 0) if full.slots[i] == null else full.slots[i]
	check(Crafting.craft(Crafting.recipe(&"sword_t3"), "paladin", full).ok(), "with a full bag")
	# silver that lies in a chest is not taken out unseen
	var far: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	far.slots[0] = ItemStack.new(&"sword_t2", 1, 0)
	inv = _bag([] as Array[ItemStack])
	inv.note_seen(&"sword_t2")
	check_eq(Crafting.craft(Crafting.recipe(&"sword_t3"), "paladin", inv, null, null, [far] as Array[WorldData.Chest]).why, Crafting.WHY_MISSING, "the sword in the chest stays there")


func _check_which() -> void:
	for hand: int in [0, 1] as Array[int]:
		var inv: Inventory = _bag([ItemStack.new(&"sword_t2", 1, 0), ItemStack.new(&"sword_t2_fire", 1, 0)] as Array[ItemStack])
		inv.select(hand)
		check(Crafting.craft(Crafting.recipe(&"sword_t3"), "paladin", inv).ok() and Gear.is_third(inv.slots[hand].id) and not Gear.is_third(inv.slots[1 - hand].id), "%d: of two the one in hand" % hand)


func _check_numbers() -> void:
	for class_id: String in WEAPONS:
		var base: StringName = WEAPONS[class_id]
		var third: ItemStack = ItemStack.new(StringName("%s_t3" % base), 1, 0)
		check_eq([Gear.attack_damage(third, 100), Gear.base(third.id), Gear.tier(third.id), third.durability], [250, base, 3, 200], "%s: two and a half times %s" % [third.id, base])
		check(Gear.follows(third.id, _of(third.id)) and Combat.attack_for(third.id) != null and Combat.attack_for(third.id).damage == Combat.attack_for(base).damage, "%s: fights as it" % third.id)
	var inv: Inventory = Inventory.new()
	inv.wear(ItemStack.new(&"armor_t3", 1, 0))
	inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t3", 1, 0))
	check_eq(Gear.defence(inv), 7, "a set takes seven (spine.md)")
	check_eq([Config.GEAR_DURABILITY[&"armor_t3"], Config.GEAR_DURABILITY[&"hat_t3"]], [160, 160], "and lasts longer than silver")
	check(Gear.defence(inv) > 0 and Gear.after_armor(4, inv) == 2, "never more than half of a blow")
	for third: StringName in _pieces():
		var bag: Inventory = Inventory.new()
		bag.slots[0] = ItemStack.new(third, 1, 0, 20)
		bag.note_seen(third)
		bag.add(&"ingot_silver", 2)
		check(Crafting.craft(Crafting.recipe(StringName("repair_%s" % third)), "miner", bag).ok() and bag.slots[0].durability == Config.GEAR_DURABILITY[third] and bag.count_of(&"ingot_silver") == 1, "%s: one silver bar mends it" % third)
		check(Shop.pays_for(third) == 0 and not Shop.offers().any(func(x: Shop.Offer) -> bool: return x.item == third), "%s: not bought and not sold" % third)
	check_eq([Shop.pays_for(&"ore_third"), Shop.pays_for(&"ingot_third"), Shop.lane_of(&"ore_third")], [Shop.pays_for(&"ore_iron"), 0, &"ore"], "the merchant buys what ore is left, as iron's")


func _check_as_silver() -> void:
	for class_id: String in WEAPONS:
		var third: StringName = Vow.third(class_id)
		check(ItemDB.has(third) and Vow.is_silver(third, class_id) and Vow.is_silver(Element.variant(third, Element.FIRE), class_id) and not Vow.is_iron(third, class_id), "%s: his own" % third)
		var vow: Vow = Vow.new()
		vow.names.assign([&"few_wounds"])
		check(not vow.goes_by(Vow.silver(class_id), class_id).is_empty() and vow.goes_by(third, class_id) == vow.goes_by(Vow.silver(class_id), class_id), "%s: goes by the name its silver had" % third)
		for other: String in WEAPONS:
			check(other == class_id or not Vow.is_silver(third, other), "%s: not %s's" % [third, other])
	for third: StringName in _pieces():
		check(Gear.is_silver(third) and Gear.is_third(third) and Gear.is_third(Element.variant(third, Element.ICE)) and not Gear.is_third(_of(third)), "%s: what silver did it does" % third)
		for rune: int in range(1, Talents.LAST + 1):
			check_eq(Talents.fits(third, rune), Talents.fits(_of(third), rune), "%s, talent %d" % [third, rune])
			check_eq(Crafting.recipe(StringName("talent_%d_%s" % [rune, third])) != null, Talents.fits(third, rune), "%s, talent %d: its row" % [third, rune])
		check(Vow.breaks_carried(&"iron_ambush", "paladin", ItemStack.new(third, 1, 0)) == Vow.breaks_carried(&"iron_ambush", "paladin", ItemStack.new(_of(third), 1, 0)), "%s: a vow in iron" % third)
		check(Feel.MAIL.has(third) == Gear.is_armor(third), "%s: how it sounds on him" % third)
	var inv: Inventory = Inventory.new()
	inv.wear(ItemStack.new(&"armor_t3", 1, 0))
	inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t3", 1, 0))
	check(Gear.steady(inv) and Gear.firm_shot(inv.piece(Gear.PART_HAT)) and Gear.dash_cost(inv.armor) == Config.DASH_STAMINA, "the coat stands in a pool, the hat against what flies")
	check(not Gear.first_silver(inv, &"sword_t2"), "who has it is past his first silver")
	check([&"sword_t3", &"armor_t3", &"hat_t3", &"sword_t2"].map(func(id: StringName) -> bool: return Gear.first_third(inv, id)) == [true, false, false, false], "a first for each part of him")
	inv.slots[7] = ItemStack.new(&"bow_t3_ice", 1, 0, 0)
	check(not Gear.first_made(inv, &"sword_t3") and Gear.first_made(Inventory.new(), &"sword_t2") and not Gear.first_made(Inventory.new(), &"sword_t1"), "broken and in the bag he has it")
	for third: StringName in _pieces():
		check(UiText.width(NamesKo.third_does(third)) <= Hud.note_room(Vector2i(480, 270)), "%s: what it does is one line of a note" % third)


## Burning ground under who wears `coat` and `hat` (&"": none, "-": broken): what it stops. [whether he walked on, whether his arrow flew, whether he
## drank it up], and in `lost` the HP each took.
func _burned(coat: String, hat: String, lost: Array[int], gear_on: bool = true) -> Array[bool]:
	var out: Array[bool] = []
	for what: String in ["walk", "shoot", "drink"]:
		var a: Arena = K.kind_arena(C.open_world(Vector2i(40, 20)))
		var at: Vector2 = C.feet(Vector2i(12, 10))
		var p: Player = add_node(Player.new()) as Player
		p.setup(a.data, "archer", at)
		p.gear_on = gear_on
		p.potions_on = true
		p.inventory.clear()
		for id: String in [coat, hat]:
			if not id.is_empty():
				p.inventory.put_on(Gear.part_of(StringName(id.trim_prefix("-"))), ItemStack.new(StringName(id.trim_prefix("-")), 1, 0, 0 if id.begins_with("-") else 100))
		var held: StringName = &"potion_buff" if what == "drink" else &"bow"
		p.inventory.add(held, 1)
		p.inventory.select(0)
		var did: Array[StringName] = []
		p.action_impact.connect(func(i: StringName, _an: int, _t: Vector2i) -> void: did.append(i))
		var stood: int = 0
		for t: int in 45:
			if t == 4:
				a._lay_fire(p.sim_position, 4)
			var from: Vector2 = p.sim_position
			p.begin_tick()
			p.step_frame(p.make_frame(Vector2i.RIGHT if what == "walk" else Vector2i.ZERO, p.sim_position + Vector2(60, 0), true, what != "walk" and t == 0, false), 1.0 / 60.0)
			a.step([p] as Array[Player])
			stood += 1 if t < 12 and p.sim_position == from else 0
			if what == "walk" and t == 11:
				break
		lost.append(Config.PLAYER_HP_MAX - p.vitals.hp)
		out.append(stood == 0 if what == "walk" else did.has(held))
		p.free()
	return out


## ● 2027-01-02: the coat keeps who walks walking, the hat who does something doing it; each alone, and no less hurt. Silver and a broken one do neither.
func _check_fire() -> void:
	var goes_on: Dictionary[String, Array] = {" ": [false, false, false], "armor_t2 hat_t2": [false, false, true], "armor_t3 ": [true, false, false],
		" hat_t3": [false, true, true], "armor_t3 hat_t3": [true, true, true], "-armor_t3 -hat_t3": [false, false, false]}
	for worn: String in goes_on:
		var lost: Array[int] = []
		check_eq(str(_burned(worn.get_slice(" ", 0), worn.get_slice(" ", 1), lost)), str(goes_on[worn]), "'%s' in a fire: his walk, his shot, his drink go on" % worn)
		check(lost.all(func(hp: int) -> bool: return hp > 0), "'%s': it burns him all the same (%s)" % [worn, lost])
	check_eq(str(_burned("armor_t3", "hat_t3", [] as Array[int], false)), str([false, false, false]), "where nobody's armour counts: as bare")
	var p: Player = add_node(Player.new()) as Player
	p.setup(C.open_world(Vector2i(40, 20)), "archer", C.feet(Vector2i(12, 10)))
	p.gear_on = true
	p.inventory.wear(ItemStack.new(&"armor_t3", 1, 0))
	p.inventory.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t3", 1, 0))
	check(p.take_hit(6, true, false, Element.Hit.BLOW) & PlayerSim.HURT != 0 and p.vitals.staggered(), "a knife staggers him as ever")
	p.vitals.invuln_ticks = 0
	p.vitals.hurt_ticks = 0
	p.vitals.hp = 1
	check(p.take_hit(6, true, false, Element.Hit.FIRE) & PlayerSim.DOWNED != 0, "the last of his HP a fire takes too")
	p.free()
	for id: StringName in Config.FIRE_ARMOR:
		var silver: ItemStack = ItemStack.new(_of(id), 1, 0)
		var third: ItemStack = ItemStack.new(id, 1, 0)
		var says: PackedStringArray = [NamesKo.COMPARE_FIRE_COAT, NamesKo.COMPARE_FIRE_COAT_NOT] if id == &"armor_t3" else [NamesKo.COMPARE_FIRE_HAT, NamesKo.COMPARE_FIRE_HAT_NOT]
		check(str(InfoCard.compare("", silver, third)).contains(says[0]) and str(InfoCard.compare("", third, silver)).contains(says[1]), "%s beside its silver: the card tells it" % id)
	for says: String in [NamesKo.item(&"armor_t3") + NamesKo.FIRE_COAT_DOES, NamesKo.hat_note(&"hat_t3")]:
		check(UiText.width(says) <= UiText.width(NamesKo.STEADY_ARMOR_NOTE), "a short note (%d px): %s" % [UiText.width(says), says])


## --third-dungeon's alone: who never held the ore sees no row, no count of new ones and no word of it, whatever else he has.
func _check_unseen() -> void:
	for class_id: String in WEAPONS:
		var inv: Inventory = Inventory.new()
		var fresh: FreshRows = FreshRows.new()
		fresh.look(inv, class_id)
		for id: StringName in ItemDB.ids():
			if not String(id).contains("_t3") and not String(id).contains("_third"):
				inv.note_seen(id)
		for id: StringName in [Vow.silver(class_id), &"ingot_silver", &"crystal_fire", &"crystal_ice", &"crystal_earth"] as Array[StringName]:
			inv.add(id, 20 if Gear.max_durability(id) == 0 else 1)
		inv.wear(ItemStack.new(&"armor_t2", 1, 0))
		inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t2", 1, 0))
		for kind: StringName in Crafting.STATION_ICON:
			check(not Crafting.shown_recipes(kind, inv).any(func(r: Crafting.Recipe) -> bool: return NamesKo.recipe(r).contains(WORD)), "%s, %s: no row" % [class_id, kind])
		check(not fresh.look(inv, class_id).any(func(r: Crafting.Recipe) -> bool: return NamesKo.recipe(r).contains(WORD)), class_id + ": nothing new of it")
		for id: StringName in ItemDB.ids():
			if String(id).contains("_t3") or String(id).contains("_third"):
				continue
			var card: InfoCard.Content = InfoCard.of_stack(ItemStack.new(id, 1, 0))
			check(not _text(card).contains(WORD) and not str(Crafting.makes(id, class_id, inv)).contains("_t3") and not str(Crafting.makes(id, class_id, inv)).contains("_third"), "%s: %s's card says nothing of it" % [class_id, id])
		# and with the ore in his bag he does: the bar, and what he has the silver for
		inv.add(&"ore_third", 1)
		var rows: Array = Crafting.shown_recipes(Crafting.ANVIL, inv).filter(func(r: Crafting.Recipe) -> bool: return r.forges or r.output == &"ingot_third").map(func(r: Crafting.Recipe) -> StringName: return r.output)
		check(rows.has(&"ingot_third") and rows.has(Vow.third(class_id)) and rows.has(&"armor_t3") and rows.find(&"hat_t3") == rows.find(&"armor_t3") + 1, "%s: the ore in hand, its rows (%s)" % [class_id, rows])
		var news: Array = fresh.look(inv, class_id).map(func(r: Crafting.Recipe) -> StringName: return r.output)
		check(news.has(Vow.third(class_id)) and news.has(&"armor_t3") and news.has(&"hat_t3"), "%s: and they are new (%s)" % [class_id, news])


static func _text(c: InfoCard.Content) -> String:
	return c.title + ": " + " / ".join(c.blocks.map(func(block: Array) -> String: return " | ".join(block.map(func(row: Array) -> String: return str(row[0])))))


func _check_cards() -> void:
	var p: Player = add_node(Player.new()) as Player
	for class_id: String in WEAPONS:
		for third: StringName in [Vow.third(class_id), &"armor_t3", &"hat_t3"] as Array[StringName]:
			for element: StringName in [&"", Element.FIRE, Element.EARTH] as Array[StringName]:
				for how: String in ["whole", "broken", "two", "short", "ore"]:
					if how == "broken" and not element.is_empty():
						continue
					var s: ItemStack = ItemStack.new(_of(third) if element.is_empty() else Element.variant(_of(third), element), 1, 0, 0 if how == "broken" else 100)
					if how != "broken":
						s.rune = Talents.WIDE if third == &"armor_t3" else Talents.SPITS if third == &"hat_t3" else Talents.LEADER
						s.stone = RuneStone.STEADY if how == "whole" else RuneStone.NONE
					var inv: Inventory = _bag([s] as Array[ItemStack], 1 if how == "short" else 0 if how == "ore" else 4, 20)
					if how == "ore":
						inv.add(&"ore_third", 9)
					if how == "two":
						inv.slots[9] = ItemStack.new(_of(third), 1, 0)
						inv.select(4)
					var r: Crafting.Recipe = Crafting.recipe(third)
					var card: InfoCard.Content = InfoCard.of_recipe(r, class_id, inv, null, null, p)
					var what: String = "%s, %s, %s %s" % [class_id, third, how, element]
					check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "%s: it fits (%s)" % [what, _text(card)])
					check(card.says(NamesKo.COMPARE_FORGE) and _text(card).contains("%d→%d" % [s.durability, Config.GEAR_DURABILITY[third]]), "%s: what it changes, and whole again (%s)" % [what, _text(card)])
					if how == "two":
						check(card.says(NamesKo.FORGES_HOLD), "%s: which of them (%s)" % [what, _text(card)])
					if how == "whole":
						check(card.says("재능, 룬석은 그대로 남습니다." if element.is_empty() else "원소, 재능, 룬석은 남습니다."), "%s: what goes along (%s)" % [what, _text(card)])
					if how == "broken":
						check(not _text(card).contains("남습니다"), "%s: nothing in it, nothing said (%s)" % [what, _text(card)])


func _check_host() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	var s: NetSession = NetSession.new()
	add_node(s)
	s.world = world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	var m: NetMember = s.add_member(2, 7, "archer", Arena.spawn_feet(Vector2i(60, 52)), RigData.Dir.NORTH)
	m.gate = InputGate.new()
	host._equip(m)
	world.data.put_placeable(Rect2i(Vector2i(60, 50), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	var inv: Inventory = m.player.inventory
	inv.clear()
	inv.slots[0] = ItemStack.new(&"bow_t2_fire", 1, 0, 40)
	inv.note_seen(&"bow_t2_fire")
	var row: int = Crafting.index_of(&"bow_t3")
	check_eq(_ask_row(host, m, row), Crafting.WHY_LOCKED, "a guest who never held the ore")
	inv.add(&"ore_third", 4)
	inv.add(&"crystal_ice", 4)
	check_eq(_ask_row(host, m, row), "", "with it: forged, the ore melted first")
	check(inv.slots[0].id == &"bow_t3_fire" and inv.slots[0].durability == 200 and inv.count_of(&"ore_third") == 0 and inv.count_of(&"crystal_ice") == 0 and m.inventory_dirty and m.hot == inv.slots[0],
		"his bow, its fire on it, paid for, hot for one more blow, and his bag is sent him")
	check_eq(_ask_row(host, m, row), Crafting.WHY_MISSING, "the same again")


func _ask_row(host: SessionHost, m: NetMember, n: int) -> String:
	for t: int in Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	_seq += 1
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(_seq, Vector2i.ZERO)
	f.op = NetProtocol.Op.CRAFT
	f.map = Config.MAP_SURFACE
	f.recipe = n
	m.ops_refused.clear()
	m.player.begin_tick()
	host.run_frame(m, f)
	return "" if m.ops_refused.is_empty() else str(m.ops_refused.keys()[0])


func _check_game() -> void:
	# the bag is told what was forged on him from what he put on
	var on: Array[StringName] = [&"armor_t3_fire", &"hat_t2"]
	var was: Array[StringName] = [&"armor_t2_fire", &"hat_t2"]
	var none: Dictionary[StringName, int] = {}
	var back: Dictionary[StringName, int] = {&"armor_t2_fire": 1}
	check_eq([Hud.forged_on(was, on, none, none), Hud.forged_on(was, on, none, back), Hud.forged_on(was, was, none, none), Hud.forged_on([] as Array[StringName], on, none, none)], [&"armor_t3_fire", &"", &"", &""],
		"the coat forged where it is; put on in the silver one's place; nothing; over nothing")
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures", "--class=paladin"]))
	add_node(main)
	await await_frames(4)
	main.set_physics_process(false)
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var station: Crafting.StationAt = Crafting.StationAt.new()
	station.kind = Crafting.ANVIL
	station.rect = Rect2i(Aim.feet_cell(p.sim_position) + Vector2i.RIGHT, Vector2i.ONE)
	station.map = main.current_world().data.map_id
	inv.slots[inv.selected] = ItemStack.new(&"sword_t2_ice", 1, 0, 50)
	inv.note_seen(&"sword_t2_ice")
	inv.wear(ItemStack.new(&"armor_t2", 1, 0, 50))
	inv.note_seen(&"armor_t2")
	inv.add(&"ingot_third", 8)
	inv.add(&"crystal_fire", 12)
	main.open_crafting(station)
	var panel: CraftingPanel = main.hud.crafting
	check_eq(panel.selected_recipe().id, &"sword_t3", "the window opens on the better weapon")
	main.craft_row(panel.selected)
	check(inv.selected_stack().id == &"sword_t3_ice" and panel.hammer != null and panel.hammer.piece == inv.selected_stack(), "a press forges what is in his hand, and it is hot for a blow")
	for i: int in Config.HAMMER_FROM_TICKS:
		panel.hammer.step()
	main.craft_row(panel.recipes.find(Crafting.recipe(&"sword_t3")))
	check_eq(inv.selected_stack().tempered, Config.HAMMER_KEEPS, "which it takes")
	main.craft_row(panel.recipes.find(Crafting.recipe(&"armor_t3")))
	check(inv.armor != null and inv.armor.id == &"armor_t3" and inv.armor.durability == 160, "and the coat on his back")
	main.close_crafting()
	main.queue_free()
	await await_frames(1)
