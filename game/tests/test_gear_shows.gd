extends "res://tests/base_test.gd"
## The pictures of --test-gear (core/gear_show.gd), each on a Main of its own, on both villages: what each is for is there. The gear itself: test_gear.gd.

## What the third dungeon's is made of (first_third).
const NEEDS: Dictionary[StringName, StringName] = {&"sword_t3": &"sword_t2", &"armor_t3": &"armor_t2"}


func run() -> Array[String]:
	await _check_shows()
	await _check_shows_on_the_new_map()
	return failures


## The pictures that turn on where he, the anvil, the chests and the merchant stand; the others are drawn over the same place as "compare".
const PLACED: PackedStringArray = ["compare", "hint", "door", "door_bottle", "chest", "many", "batch", "stow", "beside", "mend", "peek", "shop", "sell"]


## The anvil's pictures are there on --map=new too: its village takes the stations on its green (Village.has_green), and a chest beside them (before
## the green they stood outside the village, 23 tiles from the altar, where no chest stands: one stands only in the village or the light).
func _check_shows_on_the_new_map() -> void:
	Village.new_kind = Village.Kind.RIVER
	await _check_shows(PLACED)
	Village.new_kind = Village.Kind.NONE


## --test-gear (core/gear_show.gd): the pictures it is for are there.
func _check_shows(shows: PackedStringArray = GearShow.SHOWS) -> void:
	for what: String in shows:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
		add_node(main)
		await await_frames(2)
		main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=" + what, "--frames=1"])))
		if what.begins_with("hammer"):
			main.set_physics_process(false)  # a blow is gone HAMMER_REST_TICKS later, which a busy machine runs in three drawn frames
		await await_frames(GearShow.AFTER + 3)
		for i: int in 60:  # he is told by the steps, of which a frame drawn may have none
			if (what != "vow_told" or main._vow_told == 2) and (what not in ["low", "broke", "broke_spare"] or not main.hud._wear_flash.is_empty()):
				break
			await tree.physics_frame
		var d: WorldData = main.world.data
		check(Movement.can_stand(d, main.player.sim_position), "%s: he stands where he can" % what)
		if Village.new_kind == Village.Kind.RIVER:
			check(Village.kind_of(d) == Village.Kind.RIVER, "%s: the new map" % what)
			if not what.begins_with("door"):
				check(Village.rect(d).has_point(Aim.feet_cell(main.player.sim_position)), "%s: in its village" % what)
		check_eq(d.footprints(WorldData.PLACEABLE_CHEST).size(), 2 if what == "beside" else 1 if what in ["chest", "batch", "stow", "stow_left", "refill", "refilled", "mend", "peek", "makes_chest", "better_chest", "find", "find_chest", "marks"] else 0, "%s: its chests, none left over" % what)
		match what:
			"vow":
				check(main.crafting_open() and main.hud.crafting.selected_recipe().vow == &"few_wounds" and main.hud.card_now() != null, "vow: its row's card")
			"vow_names":
				check(main.hud.card_now() != null and main.hud.card_now().says(NamesKo.hint("rename")), "vow_names: the card of the weapon's row")
			"vow_held":
				check(main.hud.card_now() != null and main.hud.card_now().says(NamesKo.vow_on(&"few_wounds", "paladin")), "vow_held: what he took, in the same card")
			"vow_row":
				check(main.crafting_open() and main.hud.crafting.selected_recipe().vow == &"few_wounds" and main.hud.card_now().says(NamesKo.refusal(Crafting.WHY_VOW_HELD, "recipe")), "vow_row: its row says it is taken")
			"vow_tomb":
				check(main.crafting_open() and main.hud.card_now().title == NamesKo.VOW_ROW_TOMB, "vow_tomb: its card at the bench")
			"vow_saint":
				check(main.crafting_open() and main.hud.card_now().says(NamesKo.VOW_HOLDS.format({"held": NamesKo.held(Vow.holding(&"remembers_iron", main.player))})), "vow_saint: what breaks it, in the card")
			"vow_told":
				check(main.vow.taken == &"remembers_iron" and main._vow_told == 2 and not main.boss_fight().sim.awake() and Array(main.hud._note_texts).filter(func(t: String) -> bool: return t.contains("이대로 깨우면")).size() == 1,
					"vow_told: at his room, he asleep, and told")
			"marks":
				var bag: Inventory = main.player.inventory
				var seen: Array[bool] = [false, false]
				for s: ItemStack in bag.slots:
					if s != null:
						check(main.hud.vow_mark(s).is_empty() == not (Gear.tier(s.id) >= 2 and s.max_durability() > 0), "%s: %s" % [what, s.id])
						seen[0] = seen[0] or not main.hud.vow_mark(s).is_empty()
						seen[1] = seen[1] or main.hud.chest.ribboned(s)
				check(main.chest_open() and seen == [true, true] and main.hud.card_now() == null and main.hud.slot_piece().id == &"hat_t2", "%s: both kinds on one screen, no card, the silver hat in its slot" % what)
			"marks_card":
				check(main.hud.card_now().icon == &"armor_t2" and main.hud.card_now().says(NamesKo.VOW_CARRIED), "marks_card: why, on its card")
			"marks_fight":
				var bar: Array[ItemStack] = main.player.inventory.slots.slice(0, main.player.inventory.hotbar_size)
				check(main.boss_fight().sim.awake() and main.vow.begun, "marks_fight: he is awake")
				check_eq(bar.filter(func(s: ItemStack) -> bool: return main.hud.vow_mark(s) == NamesKo.VOW_USED).map(func(s: ItemStack) -> StringName: return s.id), Array(GearShow.BOTTLES), "marks_fight: the bottle, the soup and the holy water, on the hotbar")
			"vow_fight", "vow_broken":
				check(main.boss_fight().sim.awake() and main.hud.vow_line.is_empty() == (what == "vow_broken"), "%s: the line under his bar (%s)" % [what, main.hud.vow_line])
			"vow_again", "vow_again_sure":
				var sure: bool = what == "vow_again_sure"
				check(main.boss_fight().defeated() and main.prompt_for(main.player)[1] == NamesKo.PROMPT_AGAIN[int(sure)].format({"row": NamesKo.VOW_ROWS[&"few_wounds"], "price": "40닢"})
					and Array(main.hud._note_texts).any(func(t: String) -> bool: return t.contains("한 번 더")) == sure, "%s: %s, %s" % [what, main.prompt_for(main.player), main.hud._note_texts])
			"vow_kept":
				check(main.vow.shown() == &"few_wounds" and main.hud._held_name.begins_with(NamesKo.VOWS[&"few_wounds"]), "vow_kept: the weapon in hand by its name (%s)" % main.hud._held_name)
			"chest":
				var silver: Crafting.Recipe = main.hud.crafting.selected_recipe()
				check(main.crafting_open() and silver != null and silver.output == &"armor_t2" and Crafting.from_chests(main.player.inventory, silver.inputs[0], main.hud.crafting.chests) > 0, "chest: the row, its silver the chest's")
			"many":
				check(main.crafting_open() and main.player.inventory.count_of(&"ingot_silver") >= Config.CRAFT_MANY, "many: made (%d)" % main.player.inventory.count_of(&"ingot_silver"))
			"pin", "pinned":
				check(main.hud.pinned != null and main.hud.pinned.output == &"armor_t2" and main.crafting_open() == (what == "pinned"), "%s: kept" % what)
				check((main.hud.pin_line().size() == 2) == (what == "pin"), "%s: the line on the screen" % what)
			"hat", "hat_on", "hat_none":
				check(main.hud.card_now() != null and main.hud.card_now().says("입고 있습니다 · 클릭하면 벗습니다" if what == "hat_on" else NamesKo.part_make(&"hat") if what == "hat_none" else NamesKo.part_wear(&"hat")), "%s: the hat's place, its card" % what)
			"hat_iron", "hat_silver", "hat_ice", "hat_earth", "hat_sell":
				var hat: StringName = GearShow.HATS.get(what, &"hat_t1")
				check(main.hud.card_now() != null and main.hud.card_now().icon == hat and main.shop_open() == (what == "hat_sell"), "%s: %s's card" % [what, hat])
			"batch":
				var row: Crafting.Recipe = main.hud.crafting.selected_recipe()
				check(main.crafting_open() and row.id == &"ingot_silver" and main.hud.card_now().says(NamesKo.batch(main.hud.crafting.batch_now())) and main.hud.crafting.batch_now().times == 3, "batch: three, said (%d)" % main.hud.crafting.batch_now().times)
				var up: InputEventKey = InputEventKey.new()
				up.keycode = KEY_SHIFT
				up.physical_keycode = KEY_SHIFT
				Input.parse_input_event(up)
			"stow":
				var bag: Inventory = main.player.inventory
				var from: int = bag.hotbar_size
				check(main.chest_open() and bag.slots[from] == null and bag.slots[from + 1].count == 7 and bag.slots[from + 2].count == 7, "stow: the silver in, the hide and the planks not")
			"refill":
				check(main.chest_open() and main._fills_now() and main.player.inventory.count_of(&"potion_healing") == 1, "refill: one potion left, the header names the key")
			"refilled":
				check(main.chest_open() and main.player.inventory.count_of(&"potion_healing") == 3 and main.player.inventory.count_of(&"torch") == 5
					and main.hud._note_texts.has("채움: %s 2 외 1가지 · 모자람: %s 2" % [NamesKo.item(&"potion_healing"), NamesKo.item(&"holy_water")]), "refilled: %s" % main.hud._note_texts)
			"stow_left":
				var had: Inventory = main.player.inventory
				var first: int = had.hotbar_size
				check(main.chest_open() and had.slots[first].count == 7 and had.slots[first + 1] == null and main.hud.chest.ribboned(had.slots[first]) and main.hud.card_now().says(NamesKo.hint("unstay")),
					"stow_left: the hide in, the silver to stay, its card")
			"peek":
				check(not main.chest_open() and main.hud.prompt.size() == 2 and main.hud.prompt[1] == NamesKo.PROMPT_CHEST and main.hud.peeking, "peek: the chest aimed at, shut: %s" % main.hud.prompt)
				var three: Array[StringName] = main.hud.peek.keys()
				check(three.size() == Hud.PEEKS and three[0] == &"stone_a" and main.hud.peek[&"stone_a"] == 80, "peek: its three, the stones first: %s" % main.hud.peek)
			"beside":
				var past: int = main.player.inventory.hotbar_size
				check(main.chest_open() and main.player.inventory.slots[past] == null and main.player.inventory.slots[past + 1].count == 7 and main.player.inventory.slots[past + 2] == null
					and " / ".join(main.hud._note_texts).contains(" (곁 창고에도)"), "beside: the silver in, the planks into the other: %s" % main.hud._note_texts)
			"mend":
				var mend: Crafting.Recipe = Crafting.recipe(&"repair_sword_t1")
				check(main.crafting_open() and main.hud.crafting.selected_recipe() == mend and main.hud.crafting.mends_from_chest(mend, mend.inputs[0].item), "mend: the row, its iron the chest's")
			"talents", "talents_over":
				var cut: Crafting.Recipe = main.hud.crafting.selected_recipe() if main.crafting_open() else null
				var four: int = main.hud.crafting.recipes.filter(func(r: Crafting.Recipe) -> bool: return r.rune > 0).size()
				check(cut != null and cut.rune == Talents.LEADER and main.hud.card_now() != null and four == 2, "%s: its row and card, and the other's (%d)" % [what, four])
				check_eq(main.hud.card_now().says(NamesKo.talent_goes(Talents.FANGS)), what == "talents_over", "%s: what it takes the place of" % what)
				check(Crafting.refusal(cut, main.player.class_id(), main.player.inventory).is_empty(), "%s: he has what it takes" % what)
				check(main.hud.crafting.in_view(main.hud.crafting.selected), "%s: the row is in the picture" % what)
			"talents_hat":
				var row: Crafting.Recipe = main.hud.crafting.selected_recipe() if main.crafting_open() else null
				check(row != null and row.rune == Talents.SPITS and row.output == &"hat_t2" and main.hud.card_now() != null, "talents_hat: the hat's row and card")
				check(main.hud.crafting.selected > 0 and main.hud.crafting.in_view(main.hud.crafting.selected), "talents_hat: the row is in the picture (%d)" % main.hud.crafting.selected)
				check(Crafting.refusal(row, main.player.class_id(), main.player.inventory).is_empty(), "talents_hat: he has what it takes")
			"hammer", "hammered":
				var h: Hammer = main.hud.crafting.hammer
				check(h != null and h.blow == (Hammer.Blow.HIT if what == "hammered" else Hammer.Blow.NONE), "%s: on the panel" % what)
			"first":
				var said: String = NamesKo.first_silver(&"armor_t2")
				check(main.hud._note_texts.has(said) and main._pieces(&"armor_t2") == 1, "first: made, and the note (%s)" % main.hud._note_texts)
				main.hud._note_texts.clear()
				main.hud._note_until.clear()
				main.player.inventory.add(&"ingot_silver", 10)
				main.hud.crafting.hammer = null  # the first has cooled
				main.craft_row(main.hud.crafting.selected)
				check(main._pieces(&"armor_t2") == 2 and not main.hud._note_texts.has(said), "first: the second is no first")
			"first_third", "first_third_top":
				var bag: Inventory = main.player.inventory
				var own: StringName = Vow.third(main.player.class_id())
				var order: Array[StringName] = [own, own, &"armor_t3", &"armor_t3"]
				if what == "first_third_top":
					order = [&"armor_t3", &"armor_t3", own, own]
				for turn: int in order.size():
					var id: StringName = order[turn]
					if turn > 0:
						main.hud._note_texts.clear()
						main.hud._note_until.clear()
						main.hud.crafting.hammer = null  # the last has cooled
						for need: StringName in [NEEDS[id], &"ingot_third", &"crystal_fire"] as Array[StringName]:
							bag.add(need, 1 if need == NEEDS[id] else 8)
						main.hud.crafting.refresh()
						main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(id)))
					var notes: Array = Array(main.hud._note_texts)
					check_eq(main._pieces(id), turn % 2 + 1, "%s %d: made" % [what, turn])
					check_eq([notes.any(func(t: String) -> bool: return t.begins_with(NamesKo.first_silver(id))), notes.has(NamesKo.third_does(id))], [turn % 2 == 0, turn % 2 == 0], "%s: %s, told of the first time (%s)" % [what, id, notes])
			"hint":
				check(main.hud.prompt.size() == 2 and main.hud.prompt[1] == "제작 · 모루 · 고칠 것 2", "hint: the anvil's prompt counts both: %s" % main.hud.prompt)
				var mine: Inventory = main.player.inventory
				mine.stack_at(mine.selected).durability = mine.stack_at(mine.selected).max_durability()
				await _hud_looks(main)
				check(main.hud.prompt[1] == "제작 · 모루 · 고칠 것 1", "hint: one mended: %s" % main.hud.prompt)
			"door_bottle":
				check(main.hud.prompt.size() == 2 and main.hud.prompt[1] == "던전으로 · 회복 물약 없음", "door_bottle: the potion first: %s" % main.hud.prompt)
				main.hud.held_vow = &"dry_flask"
				check(main.prompt_for(main.player)[1] == "던전으로 · 고칠 것 2", "door_bottle: under a vow to drink nothing: not a word of it (%s)" % main.prompt_for(main.player))
				main.hud.held_vow = &""
				main.player.inventory.add(&"potion_healing", 1)
				check(main.prompt_for(main.player)[1] == "던전으로 · 고칠 것 2", "door_bottle: with one on him: as ever")
			"door":
				check(main.hud.prompt.size() == 2 and main.hud.prompt[1] == "던전으로 · 고칠 것 2", "door: the way down counts both: %s" % main.hud.prompt)
				var worn_down: Inventory = main.player.inventory
				worn_down.stack_at(worn_down.selected).durability = worn_down.stack_at(worn_down.selected).max_durability()
				worn_down.armor.durability = worn_down.armor.max_durability()
				await _hud_looks(main)
				check(main.hud.prompt.size() == 2 and main.hud.prompt[1] == "던전으로", "door: all mended, as before: %s" % main.hud.prompt)
			"worn":
				check(main.hud.worn.visible and main.hud.worn._lines.size() >= 3, "worn: the panel is there")
			"wear":
				check(main.hud.card_now().says(NamesKo.hint("wear")) and main.hud.card_now().says(NamesKo.COMPARE_WORN), "wear: the bag's armour, its card")
			"light":
				check(main.hud.card_now().says("대시 스태미나 35→28") and main.hud.card_now().says(NamesKo.COMPARE_FLINCHES), "light: one trait for the other")
			"light_on":
				check(main.hud._note_texts.has(NamesKo.dash_armor_note(&"armor_rare")) and main.player.dash_cost() == 28 and main.hud.stamina_color() == Hud.STAMINA_FILL, "light_on: said, and 30 is enough (%d)" % main.player.vitals.stamina)
			"shop", "sell":
				var card: InfoCard.Content = main.hud.card_now()
				check(main.shop_open() and card != null and card.says(NamesKo.COMPARE_HAND), "%s: the merchant's card compares" % what)
				check(card != null and card.says(NamesKo.hint("sell_one")) == (what == "sell"), "%s: the right card" % what)
				check_eq(main.hud.shop.class_id, main.player.class_id(), "%s: the shop knows whose" % what)
				if what == "shop":
					check(main.hud.shop.better(main.hud.shop.selected), "shop: the offer picked is marked")
					main.player.inventory.wear(ItemStack.new(&"armor_t2", 1, 0))
					for i: int in Shop.offers().size():
						check(not main.hud.shop.better(i) or not Gear.is_armor(Shop.offers()[i].item), "shop: under silver no armour of his is")
				# A Shift+click on armour, from habit: nothing is sold; a click sells it.
				var lies: int = main.player.inventory.slots.find_custom(func(s: ItemStack) -> bool: return s == null)
				main.player.inventory.slots[lies] = ItemStack.new(&"armor_t1", 1, 0)
				var there: Vector2 = Vector2(Hud.slot_origin(lies, main.player.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5)
				check(main.hud.shop.click_at(there, true) and main.player.inventory.stack_at(lies) != null, "%s: Shift+click keeps the armour" % what)
				main.hud.shop.click_at(there)
				check(main.player.inventory.stack_at(lies) == null, "%s: a click sells it" % what)
				# The empty armour slot: no word of a Shift+click.
				main.player.inventory.armor = null
				_hover_armor(main)
				check(not main.hud.card_now().says(NamesKo.hint("wear")), "%s: the armour slot does not tell of wearing" % what)
			"low":
				check(main.hud._note_texts.has(NamesKo.gear_low(&"sword_t1")), "low: the note is there (%s)" % main.hud._note_texts)
			"broke":
				check(main.hud._note_texts.has(NamesKo.gear_broke(&"sword_t1", true, false)), "broke: the note is there (%s)" % main.hud._note_texts)
			"broke_spare":
				check(main.hud._note_texts.has("은 검이 부서졌습니다 · 철 검은 가방에"), "broke_spare: the note names it (%s)" % main.hud._note_texts)
			"compare":
				check(main.crafting_open() and main.hud.crafting.selected_recipe().output == &"armor_t2", "compare: the anvil on the silver armour")
				main.hud.hover_at(Hud.NOWHERE)
				check(main.hud.card_now().says(NamesKo.COMPARE_STEADY), "beside the iron one worn")
		main.get_parent().remove_child(main)
		main.free()


## The HUD looks at the bag once a physics frame (Hud._process), and a busy machine draws several frames in one: until it has looked at what is
## there now (it writes _shown anew), so that "nothing said" means it saw and said nothing.
func _hud_looks(main: Main) -> void:
	main.hud._shown = "not looked"
	for i: int in 2:
		await (Engine.get_main_loop() as SceneTree).physics_frame
		await await_frames(1)
	check(main.hud._shown != "not looked", "the HUD looked")


func _hover_armor(main: Main) -> void:
	main.hud.hover_at(Vector2(Hud.armor_slot_origin(main.player.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5))
