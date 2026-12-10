extends "res://tests/base_test.gd"
## 2-3 text: what the screen says in Korean. Every item has a name and says what it does and who or where (the silver gear of R79 too,
## before the item table has it), every collection entry, benefit, station and effect has its words, every WHY_* constant a key press
## can meet has a line of its own (walked over every script of the game, so a new one without words fails here), and every line fits
## where it is drawn on the 480x270 canvas.

const C := preload("res://tests/test_combat.gd")
const VIEW: Vector2i = Vector2i(480, 270)
## The top of the player standing in the middle of VIEW (a card beside a panel ends over it), and the room between the bars and the notes.
const HEAD_Y: int = 107
const BOSS_ROOM: int = 220
const DIRS: PackedStringArray = ["res://actors", "res://combat", "res://core", "res://items", "res://net", "res://ui", "res://world"]
## WHY_* constants that answer no key press, so the HUD never says them: where the merchant may come down (items/merchant.gd: the rule
## picks another place), and why a lost host's altar was put back (a log line).
const NOT_A_KEY: Dictionary[String, Array] = {
	"res://items/merchant.gd": ["WHY_SURFACE", "WHY_NO_ALTAR", "WHY_DARK", "WHY_ALTAR", "WHY_NOT_OPEN", "WHY_NOT_GRASS", "WHY_GROWING",
		"WHY_DROP", "WHY_UNREACHABLE"],
	"res://core/main.gd": ["WHY_RESTORED_HOST_LEFT"],
}
## ● gameplay-design §7 R79: items of the altar's second tier.
const R79: Array[StringName] = [&"ingot_silver", &"sword_t2", &"bow_t2", &"holy_light_t2", &"pickaxe_t2", &"sickle_t2", &"armor_t2"]


func run() -> Array[String]:
	_check_items()
	_check_words()
	_check_refusals()
	_check_fits()
	_check_hud()
	await _check_main()
	_check_request_hints()
	return failures


## `text` is finished Korean: some Hangul, no {name} left over, no id or English log word.
func _korean(text: String, what: String) -> void:
	var hangul: bool = false
	for i: int in text.length():
		hangul = hangul or (text.unicode_at(i) >= 0xAC00 and text.unicode_at(i) <= 0xD7A3)
	check(hangul and not text.contains("{") and not text.contains("_"), "%s says it in Korean: '%s'" % [what, text])


func _check_items() -> void:
	var ids: Array[StringName] = ItemDB.ids()
	for id: StringName in R79:
		if not ids.has(id):
			ids.append(id)
	var names: Dictionary[String, StringName] = {}
	for id: StringName in ids:
		_korean(NamesKo.item(id), "the name of %s" % id)
		check(not names.has(NamesKo.item(id)), "%s shares its name with %s" % [id, names.get(NamesKo.item(id), &"")])
		names[NamesKo.item(id)] = id
		_korean(NamesKo.item_does(id), "what %s does" % id)
		_korean(NamesKo.item_note(id), "who or where of %s" % id)
	for id: StringName in NamesKo.ITEM_INFO:
		check(ids.has(id), "the text of %s belongs to an item" % id)
	# The numbers are Config's, and a potion's are its grade's.
	for g: int in [ItemDB.Grade.COMMON, ItemDB.Grade.FINE]:
		check(NamesKo.item_does(&"potion_healing", g).contains(str(Config.POTION_HEAL_HP[g])), "the healing potion's number, grade %d" % g)
	check(NamesKo.item_does(&"armor_t1").contains(str(Config.ARMOR_DEFENCE[&"armor_t1"])) and
		NamesKo.item_does(&"armor_rare").contains(str(Config.ARMOR_DEFENCE[&"armor_rare"])), "an armour says its own defence")
	check(NamesKo.item_does(&"sword_t1").begins_with("피해가 검의 "), "better gear is measured by the plain one: %s" % NamesKo.item_does(&"sword_t1"))
	# What a card claims of a rule is the rule's: a click drinks the poison too, and who hunts the worn hide.
	var warning: String = NamesKo.item_warns(&"potion_poison")
	_korean(warning, "what the poison potion's click does")
	check_eq(InfoCard.of_stack(ItemStack.new(&"potion_poison", 1, ItemDB.Grade.COMMON)).says(warning), Config.DRINK_POISON_HARMS,
		"its card warns of it")
	for kind: StringName in Config.CREATURES:
		var hunted: Array = Config.CREATURES[kind]["drops_hunter"]
		check(not hunted.any(func(row: Array) -> bool: return row[0] == &"hide_worn"), "no archer's %s gives the worn hide, as its card says" % kind)
	check(NamesKo.item_note(&"hide_worn").begins_with(NamesKo.class_name_of(Config.HUNTER_CLASS) + " 말고"), "the worn hide names who does not get it")
	check_eq(NamesKo.used_at(&"log"), "손 제작 · 작업대", "the stations that take a log")
	check_eq(NamesKo.used_at(&"mushroom_a"), "", "a mushroom is no material")
	check_eq(NamesKo.item(&"no_such_item"), "no_such_item", "an unknown id shows as itself")


func _check_words() -> void:
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var id: StringName = row["id"]
		check(NamesKo.ENTRIES.has(id), "the entry %s has a name" % id)
		_korean(NamesKo.entry_how(row), "how %s is registered" % id)
	for id: StringName in Config.COLLECTION_BENEFITS:
		_korean(NamesKo.benefit(id), "what the benefit %s gives" % id)
	for r: Crafting.Recipe in Crafting.recipes():
		check(NamesKo.STATIONS.has(r.station), "the station %s has a name" % r.station)
	for id: String in Config.CLASS_WEAPONS:
		check(NamesKo.CLASSES.has(id), "the class %s has a name" % id)
	for kind: int in NamesKo.EFFECTS:
		_korean(NamesKo.effect(kind), "effect %d" % kind)
		_korean(NamesKo.effect_does(kind, 25), "what effect %d does" % kind)
	# One word per thing: the key settings say what the panel and the cards say, and a card's key is the one the action has now.
	var labels: Dictionary[StringName, String] = {}
	for row: Array in GameSettings.ACTIONS:
		labels[row[0]] = row[1]
	check_eq(labels[&"collection"], CollectionPanel.TITLE, "the collection's key")
	check(NamesKo.item_note(&"stone_wall").ends_with("%s: %s" % [GameSettings.action_label(&"demolish"), labels[&"demolish"]])
		and NamesKo.refusal(Building.WHY_NOT_BUILT).begins_with(labels[&"demolish"]), "the key that takes a piece down")
	var wood: Crafting.Ingredient = Crafting.Ingredient.new(&"planks", 1)
	check_eq(NamesKo.ingredient(wood), NamesKo.item(&"planks"), "an ingredient")
	wood.others = [&"log", &"hide_worn", &"stone_a"]
	check_eq(NamesKo.ingredient(wood), "널빤지나 통나무나 낡은 가죽이나 돌", "every item that does")
	var spans: PackedStringArray = [NamesKo.span(600 * 60), NamesKo.span(20 * 60), NamesKo.span(90 * 60)]
	check_eq("/".join(spans), "10분/20초/1분 30초", "spans of time")


func _check_refusals() -> void:
	var walked: int = 0
	var skipped: int = 0
	for dir: String in DIRS:
		for path: String in _scripts(dir):
			var script: GDScript = load(path)
			var consts: Dictionary = script.get_script_constant_map()
			for key: String in consts:
				if not key.begins_with("WHY_") or typeof(consts[key]) != TYPE_STRING:
					continue
				walked += 1
				var silent: Array = NOT_A_KEY.get(path, [])
				if silent.has(key):
					skipped += 1
					continue
				var why: String = consts[key]
				# A skill key's own reasons are said over the skill row (Hud.skill_denied).
				if path == "res://combat/skills.gd" and (why == Skills.WHY_RESOURCE or NamesKo.SKILL_REFUSALS.has(why)):
					_korean(NamesKo.skill_refusal(why, "miner"), "%s %s" % [path, key])
					continue
				check(NamesKo.knows_refusal(why), "%s %s '%s' has a line in NamesKo.REFUSALS" % [path, key, why])
				_korean(NamesKo.refusal(why), "%s %s" % [path, key])
	note("refusals: %d WHY_* constants walked, %d answer no key" % [walked, skipped])
	check(walked >= 150, "the walk found the constants: %d" % walked)
	var silent_rows: int = 0
	for path: String in NOT_A_KEY:
		silent_rows += NOT_A_KEY[path].size()
	check_eq(skipped, silent_rows, "every constant listed as no key still exists")
	for r: Crafting.Recipe in Crafting.recipes():
		if not r.classes.is_empty():
			check(NamesKo.knows_refusal(r.class_refusal()), "'%s' names its class" % r.class_refusal())
	check_eq(NamesKo.refusal("paladin/cleric only"), "팔라딘 · 성직자만 할 수 있습니다", "two classes")
	check_eq(NamesKo.refusal("something new"), NamesKo.REFUSED_ANY, "an unknown reason still says something, never the log's words")
	check(not NamesKo.knows_refusal("nobody only"), "an unknown class is no class")
	for what: String in NamesKo.REFUSALS_FOR:
		for why: String in NamesKo.REFUSALS_FOR[what]:
			_korean(NamesKo.refusal(why, what), "%s: %s" % [what, why])
			check(NamesKo.refusal(why, what) != NamesKo.refusal(why), "%s: %s says more than the plain line" % [what, why])


func _scripts(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


# --- it fits -----------------------------------------------------------------------------------------------------------------

func _check_fits() -> void:
	var grid: int = Hud.slot_origin(0, Config.HOTBAR_SLOTS, VIEW).y - Hud.ROW_GAP
	var tallest: int = 0
	for id: StringName in ItemDB.ids():
		for g: int in ItemDB.Grade.size():
			if ItemDB.normalize_grade(id, g) != g:
				continue
			var stack: ItemStack = ItemStack.new(id, ItemDB.get_def(id).stack_max, g)
			var held: InfoCard.Content = InfoCard.of_stack(stack)
			held.line(NamesKo.hint("store"))
			tallest = maxi(tallest, maxi(_card_fits(held, "%s %d" % [id, g]), _card_fits(InfoCard.of_sale(stack), "%s %d sold" % [id, g])))
	var inv: Inventory = Inventory.new()
	var shop: Shop = Shop.new()
	for i: int in Shop.offers().size():
		tallest = maxi(tallest, _card_fits(InfoCard.of_offer(shop, inv, i, Config.SHOP_RESTOCK_TICKS), "offer %d" % i))
	# The effects' rows (the four the HUD can show at once) stay readable over a card at the left of the grid.
	var effects_end: int = Hud.effect_icon_at(3).y + EffectMarks.FABLE_SIZE + 2  # the larger of the two sets
	check(grid - tallest - UiText.LINE >= effects_end, "the tallest card (%d px, and a refusal's line) starts under the effects: %d >= %d" % [
		tallest, grid - tallest - UiText.LINE, effects_end])
	check(InfoCard.MARGIN + InfoCard.WIDTH <= Hud.slot_origin(Config.HOTBAR_SLOTS, Config.HOTBAR_SLOTS, VIEW).x, "and ends left of the grid")
	# Beside a panel it ends over the player in the view's middle.
	var beside: int = 0
	var progress: WorldProgress = WorldProgress.new()
	for r: Crafting.Recipe in Crafting.recipes():
		for who: String in ["miner", "herbalist"]:
			var h: int = _card_fits(InfoCard.of_recipe(r, who, inv, progress), "recipe %s" % r.id)
			check(InfoCard.MARGIN + h <= HEAD_Y, "recipe %s for a %s: %d px, over the player's head" % [r.id, who, h])
			beside = maxi(beside, h)
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		beside = maxi(beside, _card_fits(InfoCard.of_entry(row, Collection.new()), "an entry"))
	check(InfoCard.MARGIN + beside <= HEAD_Y, "the tallest card beside a panel (%d px) ends over the player's head" % beside)
	note("cards: %d px at the grid, %d px beside a panel" % [tallest, beside])
	# The panels' own words.
	for kind: StringName in NamesKo.STATIONS:
		var rows: Array[Crafting.Recipe] = Crafting.recipes_for(kind)
		if rows.is_empty():
			continue
		var n: int = 1
		for r: Crafting.Recipe in rows:
			n = maxi(n, CraftingPanel.inputs_shown(r))
		var wide: int = CraftingPanel.width_for(n) + CraftingPanel.NAME_GAP + CraftingPanel.names_width(rows)
		var grid_end: int = VIEW.x - Hud.slot_origin(Config.HOTBAR_SLOTS, Config.HOTBAR_SLOTS, VIEW).x
		check(VIEW.x - CraftingPanel.MARGIN - wide >= grid_end, "%s's panel (%d px wide) is clear of the grid (it ends at %d)" % [kind, wide, grid_end])
	for j: int in CollectionPanel.BENEFITS.size():
		var which: StringName = CollectionPanel.BENEFITS[j]
		var need: int = Config.COLLECTION_BENEFITS[which]
		check(21 + UiText.width(NamesKo.benefit(which)) + 4 + UiText.width("%d/%d" % [need, need]) + 3 <= CollectionPanel.benefit_rect(j, VIEW).size.x,
			"the benefit %s fits its line" % which)
	for saint: bool in [false, true]:
		for exposed: bool in [false, true]:
			for warded: bool in [false, true]:
				var said: int = UiText.width(NamesKo.boss(saint)) + Hud.BOSS_STATE_GAP + UiText.width(NamesKo.boss_state(saint, exposed, warded))
				check(said <= BOSS_ROOM, "the boss's name and state fit the view's top middle: %d px" % said)
	check(Hud.BOSS_NAME_TOP + UiText.LINE <= Hud.boss_bar_at(VIEW).y, "the boss's name sits over its bar")
	var widest: String = NamesKo.HAND_EMPTY
	# playtest: interact: F's own words, the altar's note (a note's line at the top right, as wide as a refusal's at most).
	for said: String in [NamesKo.F_FACE_ENTRANCE, NamesKo.F_FACE_STAIRS, NamesKo.F_VILLAGE, NamesKo.F_ASH.format(NamesKo.facts()),
			NamesKo.F_CROP, NamesKo.ALTAR_LIFTED]:
		widest = _wider(widest, said)
	for words: String in [NamesKo.PROMPT_PILLAR, NamesKo.PROMPT_SHRINE, NamesKo.PROMPT_ASH_SHRINE, NamesKo.PROMPT_HARVEST, NamesKo.PROMPT_DRY]:
		var line: int = UiText.width("[" + GameSettings.action_label(&"use_item") + "]") + Config.PROMPT_KEY_GAP + UiText.width(words)
		check(line <= VIEW.x - 2 * InfoCard.MARGIN, "the prompt '%s' fits its line: %d px" % [words, line])
	for why: String in NamesKo.REFUSALS:
		widest = _wider(widest, NamesKo.refusal(why))
	for what: String in NamesKo.REFUSALS_FOR:
		for why: String in NamesKo.REFUSALS_FOR[what]:
			widest = _wider(widest, NamesKo.refusal(why, what))
	check(UiText.width(widest) <= VIEW.x - 2 * InfoCard.MARGIN, "the widest refusal fits one line: '%s' %d px" % [widest, UiText.width(widest)])


static func _wider(a: String, b: String) -> String:
	return b if UiText.width(b) > UiText.width(a) else a


## Every row of card `c` inside its frame; returns its height.
func _card_fits(c: InfoCard.Content, what: String) -> int:
	var inside: int = InfoCard.WIDTH - 2 * InfoCard.PAD
	check(18 + UiText.width(c.title) <= inside, "%s: the title '%s' fits" % [what, c.title])
	var rows: Array[Array] = InfoCard.rows_of(c)
	for row: Array in rows:
		for seg: Array in row:
			var x: int = seg[0]
			var text: String = seg[1]
			check(x + UiText.width(text) <= inside, "%s: '%s' fits" % [what, text])
	return InfoCard.height_of(c, rows.size())


# --- the HUD -----------------------------------------------------------------------------------------------------------------

func _check_hud() -> void:
	var p: Player = Player.new()
	p.setup(C.open_world(), "cleric", Arena.spawn_feet(Vector2i(10, 10)))
	add_node(p)
	var hud: Hud = Hud.new()
	add_node(hud)
	hud.bind(p.inventory)
	hud.bind_player(p)
	var view: Vector2i = hud.view_size()
	p.inventory.clear()
	p.inventory.add(&"potion_healing", 2, ItemDB.Grade.FINE)
	p.inventory.add(&"log", 5)
	p.inventory.select(0)
	check(hud.card_now() == null, "no card while nothing is open")
	hud.set_open(true)
	hud.hover_at(Vector2(-99, -99))
	check_eq(hud.card_now().title, NamesKo.item(&"potion_healing", ItemDB.Grade.FINE), "the card tells of the stack in hand")
	hud.hover_at(Vector2(Hud.slot_origin(1, p.inventory.hotbar_size, view)) + Vector2(5, 5))
	check_eq(hud.card_now().title, NamesKo.item(&"log"), "and of the slot under the mouse")
	hud.hover_at(Vector2(Hud.armor_slot_origin(p.inventory.hotbar_size, view)) + Vector2(5, 5))
	check_eq(hud.card_now().title, InfoCard.of_armor(null).title, "and of the empty armour slot")
	# A refusal: one line, the card's last while a panel is open.
	var full: String = NamesKo.refusal(WorldItems.WHY_FULL)
	hud.refuse(full)
	check_eq(hud.refused_now(), full, "a refusal shows")
	hud._refresh_card()
	var blocks: int = hud.card.content.blocks.size()
	check(hud.card.visible and hud.card.content.says(full), "in the card while the grid is open")
	hud.refuse(full)
	hud._refresh_card()
	check_eq(hud.card.content.blocks.size(), blocks, "the same one again does not stack")
	hud.hover_at(Vector2(Hud.slot_origin(1, p.inventory.hotbar_size, view)) + Vector2(5, 5))
	hud._refresh_card()
	check_eq(hud.refused_now(), "", "over another thing it goes")
	hud.refuse(full)
	hud._refused_until = 0
	check_eq(hud.refused_now(), "", "and it shows for a moment only")
	# The effects: poison, the ward and the zeal each with a name, and what they do while they are new.
	p.vitals.poison_ticks = 60
	p.skills.ward_ticks = 60
	p.skills.ward_pct = 50
	p.skills.zeal_ticks = 60
	p.skills.zeal_pct = 20
	check_eq(Hud.effect_kinds(p), [EffectMarks.Kind.POISON, EffectMarks.Kind.WARD, EffectMarks.Kind.ZEAL] as Array[int], "poison, ward, zeal")
	hud.set_open(false)
	hud.effects_key()
	check(hud.effect_words(p, EffectMarks.Kind.WARD).contains("50%"), "a new effect says its number: %s" % hud.effect_words(p, EffectMarks.Kind.WARD))
	hud._effect_since[EffectMarks.Kind.WARD] = -Hud.EFFECT_WORDS_MS - 1
	check_eq(hud.effect_words(p, EffectMarks.Kind.WARD), NamesKo.effect(EffectMarks.Kind.WARD), "later only its name")


# --- the keys ----------------------------------------------------------------------------------------------------------------

## main.tscn offline: what a refused key says.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	p.inventory.clear()
	p.inventory.seen.clear()
	var d: WorldData = main.world.data
	p.teleport(d.altar_center_px() + Vector2(0, 2.5 * Config.TILE))
	p.aim_sector = Aim.Sector.SOUTH
	check(Prayer.in_circle(d, p.sim_position), "in the prayer's circle")
	main.pick_up()
	check_eq(main.hud.refused_now(), "", "F there with nothing to pick up is the prayer's tap: nothing is said")
	p.teleport(Arena.spawn_feet(_open_tile(d, d.altar_rect.position + Vector2i(-12, 2))))
	p.aim_sector = Aim.Sector.SOUTH
	main.pick_up()
	check_eq(main.hud.refused_now(), NamesKo.refusal(WorldItems.WHY_NOTHING, "pickup"), "F with nothing there")
	_check_f_words(main, p, d)
	p.teleport(Arena.spawn_feet(_open_tile(d, d.altar_rect.position + Vector2i(-12, 2))))
	p.aim_sector = Aim.Sector.SOUTH
	main.demolish()
	check_eq(main.hud.refused_now(), NamesKo.refusal(Building.WHY_NOT_BUILT), "the right click on open ground")
	main.toggle_hand()
	check(main.hud.refused_now() == NamesKo.HAND_EMPTY and not main.crafting_open(), "C before any recipe is known: %s" % main.hud.refused_now())
	main.unequip_armor()
	check_eq(main.hud.refused_now(), NamesKo.refusal(Gear.WHY_NO_ARMOR), "no armour to take off")
	# A click with a thing no click uses, then with an empty hand; a button held on from before says nothing.
	p.inventory.add(&"wild_healing", 1)
	p.inventory.select(0)
	_click(main, p, false)
	check_eq(main.hud.refused_now(), "", "a held button says nothing")
	_click(main, p, true)
	check_eq(main.hud.refused_now(), NamesKo.refusal(WorldItems.WHY_NOT_TOOL), "a click with an herb")
	p.inventory.clear()
	_click(main, p, true)
	check_eq(main.hud.refused_now(), NamesKo.refusal(WorldItems.WHY_EMPTY, "use"), "a click with an empty hand")
	_check_shut_out(main)
	# The merchant: the card's period is the world's, a purchase without silver says so.
	var tile: Vector2i = Merchant.tile_of(d)
	p.teleport(Arena.spawn_feet(tile + Vector2i(0, 1)))
	main.open_shop(tile)
	if check(main.shop_open(), "the shop opens"):
		check_eq(main.hud.shop.restock, main.world_collection().restock_ticks(Shop.restock_ticks), "the period it tells is the world's")
		main.shop_buy(0)
		check_eq(main.hud.refused_now(), NamesKo.refusal(Shop.WHY_MONEY), "no silver")
		main.close_shop()
	# The collection: the move keys pick the entry the card tells of.
	main.toggle_collection()
	if check(main.collection_open(), "the collection opens"):
		for action: StringName in [&"move_right", &"move_down", &"move_left"]:
			var e: InputEventAction = InputEventAction.new()
			e.action = action
			e.pressed = true
			main._collection_input(e)
		check_eq(main.hud.collection.selected, CollectionPanel.COLUMNS, "right, down, left: the second row's first entry")
		var id: StringName = main.hud.collection.selected_row()["id"]
		check_eq(main.hud.card_now().title, NamesKo.entry(id), "the card tells of it")
		main.close_collection()


## playtest (interact): what F says where "주울 것이 없습니다" misled, and a pick up done clearing an older refusal; a ripe crop's F and prompt.
func _check_f_words(main: Main, p: Player, d: WorldData) -> void:
	# start-13: the refusal of the F before goes when a stone is picked up.
	var c: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
	d.set_value(WorldData.Layer.VEGETATION, c, WorldItems.value_of(&"stone_b"))
	check_ne(main.hud.refused_now(), "", "the refusal still shows")
	main.pick_up()
	check(p.inventory.count_of(&"stone_b") == 1 and main.hud.refused_now() == "", "a stone picked up: the older refusal gone ('%s')" %
		main.hud.refused_now())
	p.inventory.clear()
	p.inventory.seen.clear()
	# craft-1: a standing piece of the start village is scenery (a world made with the village: the new set's).
	var vd: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, true)
	var piece: Vector2i = _village_piece(vd)
	if check(piece != Walls.NO_CELL, "a village piece with open ground south of it"):
		var villager: Player = Player.new()
		villager.setup(vd, "miner", Arena.spawn_feet(piece + Vector2i(0, 1)))
		add_node(villager)
		check_eq(Main.nothing_here(villager, piece), NamesKo.F_VILLAGE, "F on a village piece")
		check_eq(Main.nothing_here(villager, piece + Vector2i(1, 1)), "", "F on the open ground beside it: the plain words")
	# start-4: beside the entrance, looking elsewhere: where to look (F still acts on the tile looked at).
	p.teleport(DungeonGen.arrival_below(SurfaceGen.entrance_rect(d)))
	var side: int = -1
	for s: int in [Aim.Sector.EAST, Aim.Sector.WEST, Aim.Sector.SOUTH]:
		var t: Vector2i = Aim.target_cell(p.sim_position, s)
		if side < 0 and not WorldItems.is_portal(d, t) and WorldItems.pickup_check(d, p.sim_position, t) == WorldItems.WHY_NOTHING:
			side = s
	if check(side >= 0, "a tile beside the entrance's arrival with nothing on it"):
		p.aim_sector = side
		main.hud._refused_until = 0
		main.pick_up()
		check(main.current_map == Config.MAP_SURFACE and main.hud.refused_now() == NamesKo.F_FACE_ENTRANCE,
			"F beside the entrance looking away: no travel, says to look at it ('%s')" % main.hud.refused_now())
	# night-11: ash says who washes it (a class that cannot channel); the paladin's F there is his channel, no words.
	var ash: Vector2i = Walls.NO_CELL
	for i: int in d.layers[WorldData.Layer.CORRUPTION].size():
		var a: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		if ash == Walls.NO_CELL and Purify.is_corrupted(d, a) and d.get_value(WorldData.Layer.PLACEABLE, a) == WorldData.PLACEABLE_NONE \
				and d.in_bounds(a + Vector2i(0, 1)) and not _near_way(d, a + Vector2i(0, 1)):
			ash = a
	if check(ash != Walls.NO_CELL, "ash away from the ways"):
		var miner: Player = Player.new()
		miner.setup(d, "miner", Arena.spawn_feet(ash + Vector2i(0, 1)))
		miner.purify_on = true
		add_node(miner)
		check_eq(Main.nothing_here(miner, ash), NamesKo.F_ASH.format(NamesKo.facts()), "F on ash by a miner: the paladin's or holy water")
		p.teleport(Arena.spawn_feet(ash + Vector2i(0, 1)))
		check_eq(Main.nothing_here(p, ash), "", "the paladin's F there is his channel: no words")
	# craft-5: a ripe crop in the prayer's circle: the prompt says the sickle; F on it is taken (no prayer tap) and says so.
	p.teleport(d.altar_center_px() + Vector2(0, 2.5 * Config.TILE))
	p.aim_sector = Aim.Sector.SOUTH
	var crop: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
	var was: int = d.get_value(WorldData.Layer.VEGETATION, crop)
	d.set_value(WorldData.Layer.VEGETATION, crop, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value())
	var click: String = GameSettings.action_label(&"use_item")
	check_eq(main.prompt_for(p), PackedStringArray([click, NamesKo.PROMPT_HARVEST]), "a ripe crop: the sickle's prompt")
	main.hud._refused_until = 0
	check(main.pick_up() and main.hud.refused_now() == NamesKo.F_CROP and p.prayer_role == Prayer.Role.NONE,
		"F on it: taken, no meditation, the sickle said ('%s')" % main.hud.refused_now())
	# Where F means something else there, it stays that: meditating (F ends it), a downed ally beside (F held revives).
	p.prayer_role = Prayer.Role.MEDITATING
	check(not main._crop_takes_f(p, crop) and main.prompt_for(p)[1] == "묵상 끝내기", "meditating: F ends it, not the crop's")
	p.prayer_role = Prayer.Role.NONE
	var downed: Player = main.add_ally("archer", true)
	downed.teleport(p.sim_position + Vector2(10, 0))
	check(not main._crop_takes_f(p, crop) and main.prompt_for(p)[1] == "소생", "a downed ally beside: F revives, not the crop's")
	main.allies.erase(downed)
	downed.queue_free()
	# A sown dry field: in the circle F still meditates (its words); elsewhere the field says it wants water.
	d.set_value(WorldData.Layer.VEGETATION, crop, Farming.Field.new(Farming.KIND_HEALING, 1).value())
	check_eq(main.prompt_for(p)[1], "묵상", "sown and dry in the circle: F's meditation said")
	d.set_value(WorldData.Layer.VEGETATION, crop, was)
	p.teleport(Arena.spawn_feet(_open_tile(d, d.altar_rect.position + Vector2i(-12, 2))))
	p.aim_sector = Aim.Sector.SOUTH
	var dry: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
	d.set_value(WorldData.Layer.VEGETATION, dry, Farming.Field.new(Farming.KIND_HEALING, 1).value())
	check_eq(main.prompt_for(p), PackedStringArray([click, NamesKo.PROMPT_DRY]), "sown and dry elsewhere: it wants water")
	d.set_value(WorldData.Layer.VEGETATION, dry, 0)
	main.hud._refused_until = 0


## Whether a way to another map lies within two tiles of tile `c`.
func _near_way(d: WorldData, c: Vector2i) -> bool:
	for y: int in range(c.y - 2, c.y + 3):
		for x: int in range(c.x - 2, c.x + 3):
			if d.in_bounds(Vector2i(x, y)) and WorldItems.is_portal(d, Vector2i(x, y)):
				return true
	return false


## A standing piece of the start village with a tile south of it to stand on, outside the prayer's circle and away from every way.
func _village_piece(d: WorldData) -> Vector2i:
	var r: Rect2i = Village.rect(d)
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var c: Vector2i = Vector2i(x, y)
			var feet: Vector2 = Arena.spawn_feet(c + Vector2i(0, 1))
			if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_VILLAGE and Movement.can_stand(d, feet) \
					and not Prayer.in_circle(d, feet) and not _near_way(d, c) \
					and d.get_value(WorldData.Layer.PLACEABLE, c + Vector2i(1, 1)) != WorldData.PLACEABLE_VILLAGE:
				return c
	return Walls.NO_CELL


func _click(main: Main, p: Player, pressed: bool) -> void:
	main.hud._refused_until = 0
	var f: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, p.sim_position + Vector2(0, 40), true, pressed, true)
	check_eq(f.op, NetProtocol.Op.NONE, "and nothing is asked of the host")


## A blow that only another class may land says whose it is: a rare creature's refused mark, a pillar's (once in a while), and only near the
## player who struck.
func _check_shut_out(main: Main) -> void:
	var p: Player = main.player
	check_eq(p.class_id(), "paladin", "the player of these checks")
	var surface: Arena = main.arenas[Config.MAP_SURFACE]
	var fox: CreatureSim = surface.herd.spawn(&"lamp_fox", p.sim_position + Vector2(0, 18))
	main.hud._refused_until = 0
	main._say_shut_out()
	check_eq(main.hud.refused_now(), "", "no blow, no word")
	p.start_action(RigData.Anim.SWORD, &"sword")
	main._say_shut_out()
	check_eq(main.hud.refused_now(), "", "the swing has met nothing yet")
	surface.player_attack(p, &"sword", Combat.aim_code(Vector2.DOWN), [p] as Array[Player])
	check(fox.refused_ticks > 0 and fox.hp == fox.hp_max(), "the fox takes nothing and shows its mark")
	p.action_anim = -1
	main._say_shut_out()
	check_eq(main.hud.refused_now(), NamesKo.refusal(Capture.WHY_NOT_ARCHER, "hunt"), "whose the rare creatures are")
	var reach: float = Combat.attack_for(&"sword").reach
	fox.pos = p.sim_position + Vector2(0, reach + RequestHint.BLOW_SLACK_PX + 1.0)
	check_eq(RequestHint.shut_out(p, surface.herd, null, reach)[0], "", "another player's blow farther off says nothing here")
	surface.herd.list.erase(fox)
	main.travel(Config.MAP_DUNGEON)
	var fight: BossFight = main.boss_fight()
	if not check(fight != null and fight.pillars.size() > 0, "the boss room has its pillars"):
		return
	var words: String = NamesKo.refusal(RequestHint.WHY_PILLAR, "pillar")
	for again: bool in [false, true]:
		main.hud._refused_until = 0
		p.teleport(fight.pillars[0].centre() + Vector2(-20, 0))
		p.start_action(RigData.Anim.SWORD, &"sword")
		fight.blow(0, p.get_instance_id(), false)
		main._say_shut_out()
		check_eq(main.hud.refused_now(), "" if again else words, "a pillar, %s" % ("the mark alone the next time" if again else "once"))
	# A miner beside a pillar an ally's shot marked: only a blow of his that does not count there is spoken of.
	var miner: Player = Player.new()
	miner.setup(p.data, "miner", p.sim_position)
	add_node(miner)
	for item: StringName in [&"pickaxe", &"pickaxe_t1", Skills.GROUND_SLAM, &"bow"]:
		miner.action_item = item
		fight.pillars[0].refused_ticks = Config.PILLAR_REFUSED_SHOW_TICKS
		check_eq(RequestHint.shut_out(miner, null, fight, reach)[1], "pillar" if item == &"bow" else "", "a miner's %s" % item)
	# playtest (dungeon1-12): a miner with a pickaxe looking at a whole pillar is told what a click does there; nobody else is.
	fight.pillars[0].refused_ticks = 0
	var pillar: Vector2i = fight.pillars[0].tile
	var click: String = GameSettings.action_label(&"use_item")
	for who: Player in [miner, p]:
		who.teleport(Arena.spawn_feet(pillar + Vector2i(-1, 0)))
		who.aim_sector = Aim.Sector.EAST
		who.inventory.clear()
		who.inventory.add(&"pickaxe" if who == miner else &"sword", 1)
		who.inventory.select(0)
		var shown: PackedStringArray = main.prompt_for(who)
		if who == miner:
			check_eq(shown, PackedStringArray([click, NamesKo.PROMPT_PILLAR]), "a miner with a pickaxe at a whole pillar")
		else:
			check(shown.is_empty() or shown[1] != NamesKo.PROMPT_PILLAR, "a paladin at it: no pillar words (%s)" % [shown])
	p.inventory.clear()
	p.action_anim = -1
	main.travel(Config.MAP_SURFACE)


## The nearest tile west or south of `from` with nothing on it nor on the tile south of it.
func _open_tile(d: WorldData, from: Vector2i) -> Vector2i:
	for k: int in 200:
		var c: Vector2i = from + Vector2i(-(k / 10), k % 10)
		if _bare(d, c) and _bare(d, c + Vector2i(0, 1)):
			return c
	fail("no open tile near %s" % from)
	return from


func _bare(d: WorldData, c: Vector2i) -> bool:
	return d.in_bounds(c) and d.get_value(WorldData.Layer.VEGETATION, c) == 0 \
		and d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE and not Walls.blocks(d, c) and d.drops_at(c).is_empty()


# --- a session's player ------------------------------------------------------------------------------------------------------

## What this machine says against a request is what the rule itself says, and asking changes nothing.
func _check_request_hints() -> void:
	var d: WorldData = C.open_world()
	d.map_id = Config.MAP_SURFACE
	var p: Player = Player.new()
	p.setup(d, "archer", Arena.spawn_feet(Vector2i(10, 10)))
	add_node(p)
	p.inventory.clear()
	p.inventory.add(&"torch", 3)
	p.inventory.add(&"seed_healing", 2)
	p.inventory.add(&"hoe", 1)
	p.inventory.add(&"stone_wall", 1)
	var here: Vector2i = Vector2i(10, 11)
	var around: RequestHint.Around = RequestHint.Around.new()
	around.party = [p]
	check_eq(_hint(p, around, NetProtocol.Op.PICKUP, 0, here), [WorldItems.WHY_NOTHING, "pickup"], "F on nothing")
	check_eq(_hint(p, around, NetProtocol.Op.DEMOLISH, 0, here)[0], Building.WHY_NOT_BUILT, "nothing to take down")
	check_eq(_hint(p, around, NetProtocol.Op.DOOR, 0, here)[0], Building.WHY_NO_DOOR, "no door")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 0, here)[0], "", "a torch may go down")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 0, Vector2i(20, 11))[0], WorldItems.WHY_REACH, "not that far")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 1, here)[0], Farming.WHY_NOT_TILLED, "a seed on grass")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 2, here, RigData.Anim.HOE)[0], Farming.till_refusal(d, p.sim_position, here), "the hoe")
	check_eq(_hint(p, around, NetProtocol.Op.USE, 3, here)[0], Building.WHY_COST, "one wall is too few out of the light")
	check_eq(_hint(p, around, NetProtocol.Op.ARMOR, 0, here)[0], Gear.WHY_NOT_ARMOR, "a torch is no armour")
	check_eq(_hint(p, around, NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, here)[0], Gear.WHY_NO_ARMOR, "none worn")
	check_eq(_hint(p, around, NetProtocol.Op.CHEST, 0, here)[0], Storage.WHY_NO_CHEST, "no chest")
	check_eq(_hint(p, around, NetProtocol.Op.PRAY, 0, here)[0], Prayer.WHY_NO_ALTAR, "no altar to pray at")
	var recipes: Array[Crafting.Recipe] = Crafting.recipes()
	for i: int in recipes.size():
		check_eq(RequestHint.refused(p, Main.craft_request(i), around)[0], Crafting.refusal(recipes[i], "archer", p.inventory), "recipe %s" % recipes[i].id)
	var sword: ItemStack = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE)
	for i: int in p.inventory.size():
		if p.inventory.stack_at(i) == null:
			p.inventory.slots[i] = sword.copy()
	d.drops[7] = WorldData.Drop.new(7, &"log", 1, ItemDB.Grade.NONE, here * Config.TILE + Vector2i(8, 8))
	check_eq(_hint(p, around, NetProtocol.Op.PICKUP, 0, here)[0], WorldItems.WHY_FULL, "a full bag")
	check(p.inventory.count_of(&"torch") == 3 and p.inventory.count_of(&"stone_wall") == 1 and d.drops.size() == 1
		and d.get_value(WorldData.Layer.PLACEABLE, here) == WorldData.PLACEABLE_NONE, "asking took and changed nothing")


func _hint(p: Player, around: RequestHint.Around, op: int, slot: int, cell: Vector2i, anim: int = -1) -> Array:
	var f: NetProtocol.InputFrame = Main.request(op, slot)
	f.cell = cell
	f.anim = anim
	return Array(RequestHint.refused(p, f, around))
