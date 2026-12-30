extends "res://tests/base_test.gd"
## The parts in the panel beside the bag (ui/worn_panel.gd: WornPanel.Look): two in the game as it is, the top's and the hat's; six before there are
## pieces for them. The parts' slots stand clear of the bag, the skill row and the notes, the controller walks to each and back, and their cards say no
## more than the panel knows (core/gear_show.gd: --test-gear=slots...).

const SHOWS: PackedStringArray = ["slots_empty", "slots", "slots_full", "slots_pad", "slots_named", "slots_named_full", "slots_two", "slots_pad_empty", "slots_named_empty", "slots_named_pad"]
const WIDE: Array[Array] = [[&"skill_1", KEY_SHIFT], [&"skill_2", KEY_SPACE], [&"skill_3", KEY_ENTER], [&"skill_signature", KEY_SHIFT]]
const INSIDE: int = WornPanel.WIDTH - 2 * WornPanel.PAD - InfoCard.RIM


func run() -> Array[String]:
	await _check_two_parts()
	for what: String in SHOWS:
		await _check_show(what)
	return failures


func _open(what: String) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
	add_node(main)
	await await_frames(2)
	if not what.is_empty():
		main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=" + what, "--frames=1"])))
	await await_frames(GearShow.AFTER + 3)
	return main


## The game as it is: the weapon's row and two places, whatever is on them (the click on one: test_hats.gd).
func _check_two_parts() -> void:
	var main: Main = await _open("")
	var hud: Hud = main.hud
	for worn: Array in [[], [&"armor_t1"], [&"hat_t2_fire"], [&"hat_t1", &"armor_t2_ice"]]:
		main.player.inventory.wear(null)
		main.player.inventory.put_on(Gear.PART_HAT, null)
		for id: StringName in worn:
			main.player.inventory.wear(ItemStack.new(id, 1, 0))
		hud.set_open(true)
		hud._refresh_worn()
		var panel: WornPanel = hud.worn
		var want: Array[Array] = WornPanel.rows(main.player)
		check(panel.visible and panel.look == WornPanel.Look.NAMED and panel.shown() == ([&"hat", &"armor"] as Array[StringName]) and panel.slots().size() == 2, "%s: two places" % [worn])
		check(panel._lines.slice(0, want.size()) == want and panel._weapon == WornPanel.weapon(main.player), "%s: its lines and the weapon" % [worn])
		check_eq(hud.pad_targets().size(), main.player.inventory.size() + 1 + SkillState.SLOT_COUNT + 2, "%s: the controller's places" % [worn])
		for i: int in 2:
			var s: ItemStack = main.player.inventory.piece(Gear.PARTS.find(panel.shown()[i]))
			check_eq(panel.picture(panel.shown()[i]), ItemIcons.texture_for(s.id) if s != null else ItemIcons.outline_of(panel.shown()[i]), "%s: %s: its picture" % [worn, panel.shown()[i]])
		_check_walk(hud, panel, "%s" % [worn])
	main.queue_free()
	await await_frames(1)


func _check_show(what: String) -> void:
	var main: Main = await _open(what)
	var hud: Hud = main.hud
	var panel: WornPanel = hud.worn
	var named: bool = panel.look == WornPanel.Look.NAMED
	check(panel.visible and panel.slots().size() == (2 if what == "slots_two" else 6), "%s: its slots" % what)
	check_eq(named, what.begins_with("slots_named") or what == "slots_two", "%s: the look" % what)
	var filled: int = panel.test_worn.values().filter(func(s: ItemStack) -> bool: return s != null).size()
	check_eq(filled, 0 if what in ["slots_empty", "slots_pad_empty", "slots_named_empty", "slots_named_pad"] else 6 if what.contains("full") or what == "slots_pad" else 2, "%s: how many are worn" % what)
	# The sum is the rules' own, and the parts' numbers come to it.
	var sum: int = 0
	for part: StringName in panel.shown():
		sum += panel.part_defence(part)
	check_eq(sum, Gear.defence(main.player.inventory), "%s: the parts add up" % what)
	check_eq(str(panel._lines[0][0]), NamesKo.worn_sum(sum, Collection.defence_bonus(main.player.data)), "%s: the sum first, under the slots" % what)
	if what == "slots_pad":
		check(Pad.on and panel.part_at(hud.pad_at) == &"hat" and hud.card_now().title == NamesKo.PARTS[&"hat"], "pad: on the hat, its card")
	if what in ["slots_pad_empty", "slots_named_pad"]:
		check(Pad.on and panel.part_at(hud.pad_at) == &"cloak" and hud.card_now().says(NamesKo.PART_EMPTY), "%s: on the empty cloak's, its card" % what)
	_check_pictures(panel, what)
	_check_cards(hud, panel, what)
	_check_walk(hud, panel, what)
	var col_was: Collection = main.player.data.collection
	main.player.data.collection = Collection.new()  # its share in the sum, the longest
	main.player.data.collection.put_test(Config.COLLECTION_BENEFITS[&"all"], 0)
	for wide: bool in [false, true]:
		if wide:
			var keys: GameSettings = GameSettings.new()
			for row: Array in WIDE:
				var action: StringName = row[0]
				var code: Key = row[1]
				var ev: InputEventKey = InputEventKey.new()
				ev.physical_keycode = code
				keys.bind(action, ev)
			keys.apply()
			check(Pad.on or Hud.skill_text_lift(Config.HOTBAR_SLOTS, Config.VIEW_SIZE) > 0, "setup: wide key names lift it (a controller's are short)")
		# In the game's own view: the tests' window is taller.
		panel.show_for(main.player, Hud.worn_at(Config.HOTBAR_SLOTS, Config.VIEW_SIZE), Hud.skill_text_lift(Config.HOTBAR_SLOTS, Config.VIEW_SIZE) == 0)
		_check_place(hud, panel, "%s%s" % [what, ", wide key names" if wide else ""])
	GameSettings.new().apply()
	main.player.data.collection = col_was
	main.queue_free()
	await await_frames(2)
	check(not Pad.on, "%s: the controller is put down after it" % what)


func _check_place(hud: Hud, panel: WornPanel, what: String) -> void:
	var view: Vector2i = Config.VIEW_SIZE
	var hot: int = Config.HOTBAR_SLOTS
	var r: Rect2i = panel.rect
	note("%s: %d x %d px of %d, %d lines" % [what, r.size.x, r.size.y, r.end.y - Hud.notes_end(), panel._lines.size()])
	check(r.position.y >= Hud.notes_end(), "%s: under the notes: %s" % [what, r])
	check(r.position.x > Hud.slot_origin(hot - 1, hot, view).x + Hud.SLOT and r.end.x <= view.x, "%s: right of the bag" % what)
	check(r.end.y < Hud.skill_slot_origin(0, hot, view).y, "%s: over the skill row" % what)
	check(r.position.x > InfoCard.MARGIN + InfoCard.WIDTH, "%s: clear of a card left of the bag" % what)
	var inside: Rect2i = r.grow(-WornPanel.PAD)
	var all: Array[Rect2i] = panel.slots()
	for i: int in all.size():
		check(inside.encloses(all[i]), "%s: slot %d inside" % [what, i])
		for j: int in i:
			check(not all[i].intersects(all[j]), "%s: slots %d and %d apart" % [what, i, j])
		if panel.look == WornPanel.Look.NAMED:
			var end: int = all[i + 1].position.x if i % 2 == 0 else inside.end.x
			check(all[i].end.x + 3 + UiText.width(NamesKo.PARTS[panel.shown()[i]] + " +9") < end, "%s: part %d's words" % [what, i])
	check(not panel._lines.is_empty(), "%s: the sum at least" % what)
	var first: int = all[-1].end.y
	check(r.end.y - WornPanel.PAD - panel._lines.size() * UiText.LINE >= first, "%s: the lines under the slots" % what)
	var dying: Array[Array] = WornPanel.death_rows(hud.player, panel._weapon)
	var told: int = dying.filter(func(row: Array) -> bool: return panel._lines.has(row)).size()
	check(told == 0 or told == dying.size(), "%s: what a death wears is told whole or not at all" % what)
	for row: Array in panel._lines:
		check(UiText.width(str(row[0])) <= INSIDE, "%s: '%s' fits" % [what, row[0]])


## The armour and the hat worn show their own icon, an empty part its own outline (test_items: the six files) and no other's; so does a part whose pieces are no
## items yet (WornPanel.lent).
func _check_pictures(panel: WornPanel, what: String) -> void:
	check(ItemIcons.outline_of(&"nose") == null, "no such part")
	var had: Array[Texture2D] = []
	for part: StringName in panel.shown():
		var s: ItemStack = panel.test_worn[part]
		var tex: Texture2D = panel.picture(part)
		var seen: Color = UiText.DIM * panel.shade(part)
		check(seen.is_equal_approx(UiText.DIM if s == null or part in [&"armor", &"hat"] else UiText.INK), "%s: %s: an outline as bright as the words where something is worn" % [what, part])
		if s != null and part in [&"armor", &"hat"]:
			check(tex != null and tex == ItemIcons.texture_for(s.id), "%s: %s: what is worn there" % [what, part])
			continue
		check(tex != null and tex.resource_path.get_file() == "slot_%s_f01.png" % part and not had.has(tex), "%s: %s: its outline" % [what, part])
		check(ItemIcons._cache.values().has(tex), "%s: %s: kept while it is drawn" % [what, part])
		had.append(tex)


func _check_cards(hud: Hud, panel: WornPanel, what: String) -> void:
	var was: Vector2 = hud.hover_point
	for i: int in panel.shown().size():
		hud.hover_at(Rect2(panel.slots()[i]).get_center())
		var part: StringName = panel.shown()[i]
		var c: InfoCard.Content = hud.card_now()
		var empty: bool = panel.test_worn[part] == null
		var real: bool = not empty and part in [&"armor", &"hat"]
		check((c.picture != null) == (not empty and not real) and (c.icon == &"") != real, "%s: %s's card has no other part's picture" % [what, part])
		check(c != null and c.title.begins_with(NamesKo.PARTS[part]) and c.says(NamesKo.PART_EMPTY) == empty, "%s: %s's card" % [what, part])
		check(empty or c.says(NamesKo.part_defence(panel.part_defence(part))) == (panel.part_defence(part) > 0), "%s: %s's defence, if it has any" % [what, part])
	hud.hover_at(was)


## The controller, one step at a time as a player presses it: from the slot in hand to each part and back to the bag. A skill's slot, which hides the
## panel, is no dead end.
func _check_walk(hud: Hud, panel: WornPanel, what: String) -> void:
	var was: Vector2 = hud.pad_at
	hud.hover_at(Hud.NOWHERE)
	hud._refresh_worn()
	var start: Rect2i = Rect2i(Hud.slot_origin(0, Config.HOTBAR_SLOTS, hud.view_size()), Vector2i(Hud.SLOT, Hud.SLOT))
	for back: bool in [false, true]:
		var froms: Array[Rect2i] = [start]
		if back:
			froms = panel.slots()
		for from: Rect2i in froms:
			var seen: Dictionary[Rect2i, bool] = {from: true}
			var next: Array[Rect2i] = [from]
			while not next.is_empty():
				var at: Rect2i = next.pop_back()
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					hud._pad_stand(at)
					hud._refresh_worn()
					hud.pad_step(d)
					var to: Rect2i = Hud._target_at(hud.pad_targets(), hud.pad_at)
					if to.has_area() and not seen.has(to):
						seen[to] = true
						next.append(to)
			if back:
				check(seen.has(start), "%s: from %s back to the bag" % [what, from])
			else:
				for i: int in panel.slots().size():
					check(seen.has(panel.slots()[i]), "%s: the controller comes to %s" % [what, panel.shown()[i]])
	# Along the line: right goes to the next part.
	if panel.look == WornPanel.Look.LINE:
		hud.hover_at(Hud.NOWHERE)
		hud._refresh_worn()
		var all: Array[Rect2i] = panel.slots()
		hud._pad_stand(all[0])
		for i: int in range(1, all.size()):
			hud.pad_step(Vector2i.RIGHT)
			check(all[i].has_point(Vector2i(hud.pad_at)), "%s: right to %s" % [what, panel.shown()[i]])
	hud.pad_at = was
	hud.hover_at(was)
