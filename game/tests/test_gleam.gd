extends "res://tests/base_test.gd"
## A name's gleam (Vow.gleams, docs/design/gear-late.md "이름을 벼리기"): the anvil's row and what it takes, the bits that fly in its colour off what each class's
## silver weapon meets, the file, the worn gear's window, and that a session's host is asked for none.

const C := preload("res://tests/test_combat.gd")
const T := preload("res://tests/test_talents.gd")
const SessionHostScript := preload("res://net/session_host.gd")
const AT: Vector2 = Vector2(400, 400)
const PORT: int = 24699

var _seq: int = 0


func run() -> Array[String]:
	_check_rows()
	_check_thief()
	_check_craft()
	_check_names()
	_check_blows()
	_check_file()
	_check_host()
	await _check_game()
	await _check_room()
	return failures


static func _named(names: Array[StringName], gleams: Array[StringName] = []) -> Vow:
	var v: Vow = Vow.new()
	v.names = names.duplicate()
	v.gleams = gleams.duplicate()
	return v


static func _row(class_id: String) -> Crafting.Recipe:
	return Crafting.recipe(StringName("gleam_%s" % Vow.silver(class_id)))


static func _bag(weapon: ItemStack, ingots: int) -> Inventory:
	var inv: Inventory = Inventory.new()
	inv.slots[0] = weapon
	for id: StringName in [weapon.id, &"ingot_silver", Element.plain(weapon.id)] as Array[StringName]:
		inv.note_seen(id)
	inv.add(&"ingot_silver", ingots)
	return inv


func _check_rows() -> void:
	var rows: Array[Crafting.Recipe] = Crafting.recipes().filter(func(r: Crafting.Recipe) -> bool: return r.gleams)
	check_eq(rows.size(), 2 * Config.CLASSES.size(), "one for each class's weapon, and for what it is forged to (test_third_gear)")
	rows = rows.slice(0, Config.CLASSES.size())
	var end: int = Crafting.index_of(&"ingot_third") - Config.SILVER_TOOL_RECIPES.size() - 8  # and a rune stone's (test_rune_stone)
	check_eq(Crafting.recipes().slice(end - rows.size(), end), rows, "after every other row but the silver axe's and a rune stone's, whose index a CRAFT sends")
	for class_id: String in Config.CLASSES:
		var r: Crafting.Recipe = _row(class_id)
		check(r != null and r.output == Vow.silver(class_id) and r.allows(class_id) and Config.CLASSES.count(class_id) == 1 and not r.classes.size() > 1, "%s: his own weapon's" % class_id)
		check(not Crafting.makes_many(r) and not Hammer.heats(r) and not Crafting.pinnable(r, class_id) and not r.moves(), "%s: one at a time, nothing hot, nothing to pin" % class_id)
		check(UiText.width(NamesKo.recipe_label(r)) <= NamesKo.TALENT_ROW_W, "%s: its row is no wider than a talent's" % class_id)
	check(not NamesKo.used_at(&"sword_t2").contains(NamesKo.station(Crafting.ANVIL)), "the weapon's card does not say it goes into the anvil")
	var all: Array[StringName] = []
	all.assign(NamesKo.VOWS.keys())
	var seen: Dictionary[Color, bool] = {}
	for id: StringName in all:
		seen[Vow.gleam(id)] = true
		check(Vow.gleam(id).a == 1.0 and Vow.gleam(id) not in [Feel.MAIL_COLOURS[&"mail_silver"], Feel.THIRD_METAL], "%s: a colour of its own sort" % id)
	check_eq(seen.size(), Config.GLEAMS.size(), "every colour has a name that gleams with it")
	check(Vow.gleam(&"few_wounds") == Vow.gleam(&"stepped_aside") and Vow.gleam(&"few_wounds") != Vow.gleam(&"dry_flask"), "by the boss the vow was for")


func _check_thief() -> void:
	ItemDB.set_trial(true)
	var r: Crafting.Recipe = _row(Thief.ID)
	check(r != null and r.output == Vow.silver(Thief.ID) and r.allows(Thief.ID) and not r.allows("paladin"), "the thief's blade has a row of its own")
	check(r != null and Crafting.recipes()[-2] == r and Crafting.craft(r, Thief.ID, _bag(ItemStack.new(Vow.silver(Thief.ID), 1, 0), 1)).ok(), "after all the others', and it works")
	r = Crafting.recipes()[-1]
	check(r.gleams and r.output == Vow.third(Thief.ID) and r.allows(Thief.ID) and not r.allows("paladin")
		and Crafting.craft(r, Thief.ID, _bag(ItemStack.new(Vow.third(Thief.ID), 1, 0), 1)).ok(), "and that of what it is forged to, the last of all")
	ItemDB.set_trial(false)


func _check_craft() -> void:
	var r: Crafting.Recipe = _row("paladin")
	var blade: ItemStack = T.piece(&"sword_t2_fire", Talents.LEADER, 40)
	var inv: Inventory = _bag(blade, 1)
	check_eq(Crafting.craft(r, "miner", inv).why, r.class_refusal(), "another's weapon")
	var o: Crafting.Outcome = Crafting.craft(r, "paladin", inv)
	check(o.ok() and o.item == &"sword_t2_fire" and inv.count_of(&"ingot_silver") == 0, "one silver (%s)" % o.why)
	check(inv.slots[0] == blade and blade.id == &"sword_t2_fire" and blade.rune == Talents.LEADER and blade.durability == 40, "the weapon is as it was")
	check_eq(Crafting.craft(r, "paladin", inv).why, Crafting.WHY_MISSING, "none left")
	inv.add(&"ingot_silver", 1)
	var progress: WorldProgress = WorldProgress.new()
	progress.name_gleams = true
	check_eq(Crafting.craft(r, "paladin", inv, progress).why, Crafting.WHY_GLEAMS, "the name has it")
	check(inv.count_of(&"ingot_silver") == 1 and not NamesKo.refusal(Crafting.WHY_GLEAMS, "recipe").is_empty(), "nothing taken, and it is said")
	blade.durability = 0
	progress.name_gleams = false
	check_eq(Crafting.craft(r, "paladin", inv, progress).why, Crafting.WHY_BROKEN_PIECE, "a broken one shows none")
	check(not Crafting.shown_recipes(Crafting.ANVIL, inv).any(func(v: Crafting.Recipe) -> bool: return v.gleams), "no row of it by itself")


func _check_names() -> void:
	var v: Vow = _named([&"first_leader", &"dry_flask"])
	check_eq(v.put_gleam(&"sword_t2", "paladin"), &"dry_flask", "the name it goes by")
	check_eq(v.put_gleam(&"sword_t2", "paladin"), &"", "once")
	check(v.gleams_on(&"sword_t2_ice", "paladin"), "with an element on it")
	v.turn(&"sword_t2", "paladin")
	check(v.goes_by(&"sword_t2", "paladin") == &"first_leader" and not v.gleams_on(&"sword_t2", "paladin"), "its next name has none")
	v.turn(&"sword_t2", "paladin")
	check(v.gleams_on(&"sword_t2", "paladin") and v.copy().gleams == v.gleams and v.copy().gleams_on(&"sword_t2", "paladin"), "back again; a copy has it")
	var none: Vow = _named([])
	check(none.put_gleam(&"sword_t2", "paladin").is_empty() and none.gleams.is_empty() and not none.gleams_on(&"sword_t2", "paladin"), "no name, no gleam")


## What flies off a foe the basic blow met, for each class.
func _check_blows() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	var foe: Node2D = add_node(Node2D.new()) as Node2D
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera  # whose target is the local player (Feel.local_player)
	Feel.third_shown = false
	for class_id: String in Config.CLASSES:
		var p: Player = Player.new()
		p.local_input = false
		p.setup(C.open_world(Vector2i(60, 40)), class_id, AT + Vector2(-20, 0))
		add_node(p)
		cam.target = p
		cam.global_position = AT
		cam.force_update_scroll()
		var silver: StringName = Vow.silver(class_id)
		var afar: bool = Combat.attack_for(silver).kind != Combat.Kind.MELEE
		var how: HereticSim.Struck = HereticSim.Struck.AFAR if afar else HereticSim.Struck.BY_HAND
		var other: HereticSim.Struck = HereticSim.Struck.BY_HAND if afar else HereticSim.Struck.AFAR
		var blow: Callable = func(id: StringName, by: HereticSim.Struck = how, warded: bool = false, poison: bool = false, left: int = -1) -> Array[Color]:
			p.inventory.slots[p.inventory.selected] = ItemStack.new(id, 1, 0, left)
			p.action_item = id
			for n: Node in feel.get_children():
				feel.remove_child(n)
				n.free()
			feel._metal_frame = -Feel.METAL_SWING_FRAMES
			feel._frame = -1
			Feel.foe_hit(foe, AT, 14, poison, poison, Feel.BODY_UP, Feel.FOE_HEAD_UP, false, warded, Element.Foe.HERETIC, p.get_instance_id(), by)
			var out: Array[Color] = []
			for n: Node in feel.get_children():
				if n is Feel.Shard:
					out.append((n as Feel.Shard).modulate)
			return out
		var plain: Color = Feel.MAIL_COLOURS[&"mail_silver"]
		var bare: Array[Color] = [plain, plain]
		var none: Array[Color] = []
		check_eq(blow.call(silver), bare, "%s, nobody's names: silver's own" % class_id)
		var third: StringName = Vow.third(class_id)
		var red: Array[Color] = [Feel.THIRD_METAL, Feel.THIRD_METAL]
		check_eq(blow.call(third), red, "%s, forged to the third metal: in that one's" % class_id)
		check_eq(blow.call(Element.variant(third, Element.FIRE)), none, "%s: the fire on it says more" % class_id)
		p.deed_names = _named([&"few_wounds"])
		check_eq(blow.call(silver), bare, "%s, a name: silver's own" % class_id)
		p.deed_names.put_gleam(silver, class_id)
		var blue: Color = Config.GLEAMS[Config.CALL_LEADER]
		var two: Array[Color] = [blue, blue]
		check_eq(blow.call(silver), two, "%s: in its colour" % class_id)
		check_eq(blow.call(third), two, "%s: forged, it goes by that name still" % class_id)
		for element: StringName in Element.ALL:
			check_eq(blow.call(Element.variant(silver, element)), two, "%s, %s: whatever the element" % [class_id, element])
		check_eq(blow.call(silver, how, true), none, "%s: not where the pool took half" % class_id)
		check_eq(blow.call(silver, how, false, false, 0), none, "%s: not a broken one" % class_id)
		check_eq(blow.call(silver, other), two if afar else none,
			"%s: met the other way" % class_id)
		check_eq(blow.call(silver, HereticSim.Struck.AFAR_SKILL), none, "%s: no skill's" % class_id)
		if afar:
			check_eq(blow.call(silver, how, false, true), none, "%s: not the poison's last" % class_id)
		var straw: Callable = func(id: StringName) -> Array[Color]:
			blow.call(silver, HereticSim.Struck.AFAR_SKILL)
			Feel.straw_hit(p, AT, 14, &"", id)
			var out: Array[Color] = []
			for n: Node in feel.get_children():
				if n is Feel.Shard:
					out.append((n as Feel.Shard).modulate)
			return out
		var wisps: Array[Color] = [Feel.STRAW, Feel.STRAW]
		check_eq(straw.call(silver), two, "%s: at the scarecrow too" % class_id)
		check_eq(straw.call(Skills.PIERCING_ARROW), wisps, "%s: a skill there throws straw" % class_id)
		check_eq(blow.call(Gear.base(silver)), none, "%s: not his first weapon" % class_id)
		p.deed_names.names.append(&"dry_flask")
		check_eq(blow.call(silver), bare, "%s: another name without one" % class_id)
		p.deed_names.names = [&"few_wounds", &"first_leader"] as Array[StringName]
		p.deed_names.gleams.append(&"first_leader")
		check_eq(blow.call(StringName(String(Gear.base(silver)) + "_t1")), none, "%s: the iron one that goes by a name with a gleam" % class_id)
		p.deed_names.names = [&"few_wounds"] as Array[StringName]
		Feel.third_shown = true
		check_eq(blow.call(silver), none, "%s: not on the third blow, which has its own picture" % class_id)
		Feel.third_shown = false
		cam.target = null
		p.get_parent().remove_child(p)
		p.free()
	Feel.gleamed(foe, AT, Config.GLEAMS[Config.CALL_SAINT])
	check_eq(feel.get_children().filter(func(n: Node) -> bool: return n is Feel.Shard and (n as Feel.Shard).modulate == Config.GLEAMS[Config.CALL_SAINT]).size(), 2, "at the anvil: two fly up")
	for n: Node in [feel, foe, cam] as Array[Node]:
		n.get_parent().remove_child(n)
		n.free()


func _check_file() -> void:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.class_id = "paladin"
	c.vow.names = [&"few_wounds", &"later"] as Array[StringName]
	c.vow.gleams = [&"few_wounds", &"later"] as Array[StringName]
	var root: Dictionary = {}
	var wrote: PackedByteArray = CharacterSave.encode(c)
	check(CharacterSave._read_root(wrote, root).is_empty(), "it reads")
	check_eq(root.get("gleams"), ["few_wounds", "later"], "written")
	var back: CharacterSave.Sheet = CharacterSave.read(wrote).character
	check(back != null and back.vow.gleams == c.vow.gleams and back.vow.names == c.vow.names, "and read, one of a later build too")
	c.vow.gleams.clear()
	root.clear()
	var old: PackedByteArray = CharacterSave.encode(c)
	check(CharacterSave._read_root(old, root).is_empty() and not root.has("gleams"), "none: no key")
	var opened: CharacterSave.Result = CharacterSave.read(old)
	check(opened.character != null and opened.character.vow.gleams.is_empty() and opened.character.vow.names == c.vow.names and CharacterSave.encode(opened.character) == old,
		"a file from before it: its names, no gleam, and written back as it was")
	for bad: Array in [[["few_wounds", "few_wounds"], 1, 0], [["few_wounds", "of_a_later_build"], 2, 0], [[], 0, 0], ["few_wounds", 0, 1], [["few_wounds", 3, "No Name", "few_wounds"], 1, 1], [{}, 0, 1]] as Array[Array]:
		var fitted: PackedStringArray = []
		var got: Array[StringName] = CharacterSave._read_gleams(bad[0], fitted)
		check_eq([got.size(), fitted.size()], [bad[1], bad[2]], "%s: what reads, and a note (%s)" % [bad[0], fitted])


## A host knows no name of a guest's: it takes the silver of who asks, whatever its own player's name has, and nothing where there is none.
func _check_host() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	world.data.put_placeable(Rect2i(Vector2i(60, 50), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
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
	var inv: Inventory = m.player.inventory
	inv.clear()
	inv.slots[0] = ItemStack.new(&"bow_t2", 1, 0)
	inv.note_seen(&"bow_t2")
	inv.add(&"ingot_silver", 1)
	for t: int in Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	_seq += 1
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(_seq, Vector2i.ZERO)
	f.op = NetProtocol.Op.CRAFT
	f.map = Config.MAP_SURFACE
	f.recipe = Crafting.index_of(_row("archer").id)
	m.player.begin_tick()
	host.run_frame(m, f)
	check(m.ops_refused.is_empty() and inv.count_of(&"ingot_silver") == 0 and inv.slots[0].id == &"bow_t2" and inv.slots[0].rune == 0, "one silver, and nothing else (%s)" % str(m.ops_refused.keys()))
	for t: int in Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	f.seq += 1
	m.player.begin_tick()
	host.run_frame(m, f)
	check(m.ops_refused.keys() == [Crafting.WHY_MISSING], "with none left: refused (%s)" % str(m.ops_refused.keys()))


static func _day_row() -> Crafting.Recipe:
	return Crafting.recipes()[Crafting.recipes().find_custom(func(r: Crafting.Recipe) -> bool: return r.day)]


func _shown(main: Main) -> int:
	return main.hud.crafting.recipes.find_custom(func(r: Crafting.Recipe) -> bool: return r.gleams)


## The card of every name, with the silver there, without, and with its gleam: none is taller than may be, and each has the name in it.
func _check_cards(main: Main, row: int) -> void:
	var panel: CraftingPanel = main.hud.crafting
	var p: Player = main.player
	var kept: Array[Array] = [main.vow.names.duplicate(), main.vow.gleams.duplicate()]
	var silver: Array[ItemStack] = p.inventory.slots.duplicate()
	for id: StringName in NamesKo.VOWS:
		for state: String in ["to be made", "no silver", "has its gleam"] as Array[String]:
			main.vow.names = [id] as Array[StringName]
			main.vow.gleams.assign([id] if state == "has its gleam" else [])
			for i: int in p.inventory.size():
				p.inventory.slots[i] = null if state == "no silver" and silver[i] != null and silver[i].id == &"ingot_silver" else silver[i]
			panel.refresh()
			panel.selected = _shown(main)
			if not check(panel.selected >= 0 or state == "has its gleam", "%s, %s: a row" % [id, state]) or panel.selected < 0:
				continue
			var card: InfoCard.Content = panel.card(p)
			var tall: int = InfoCard.height_of(card, InfoCard.rows_of(card).size())
			check(card.says(NamesKo.gleam_on(id)) and tall <= InfoCard.BESIDE_MAX_H, "%s, %s: the card names it, %d px tall" % [id, state, tall])
			check_eq(card.says(NamesKo.GLEAM_DOES), state != "no silver", "%s, %s: all of what it does where there is room" % [id, state])
	main.vow.names.assign(kept[0])
	main.vow.gleams.assign(kept[1])
	for i: int in p.inventory.size():
		p.inventory.slots[i] = silver[i]
	panel.refresh()
	panel.selected = row


## In a room: what he had put on a name alone is his there too, and another gets its own at the anvil there: the host takes the silver, his own machine keeps it.
func _check_room() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--host=%d" % PORT, "--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	for i: int in 600:
		if main.net.role == NetSession.Role.HOST and main.player != null and main.net.active:
			break
		await await_frames(1)
	await await_frames(4)
	if check(main.net.role == NetSession.Role.HOST and main.player != null, "setup: a room"):
		var p: Player = main.player
		var silver: StringName = Vow.silver(p.class_id())
		p.inventory.slots[p.inventory.selected] = ItemStack.new(silver, 1, 0)
		for id: StringName in [silver, &"ingot_silver", &"planks"] as Array[StringName]:
			p.inventory.note_seen(id)
		p.inventory.add(&"ingot_silver", 2)
		main.vow.names = [&"dry_flask", &"few_wounds"] as Array[StringName]
		main.vow.gleams = [&"few_wounds"] as Array[StringName]
		check(p.deed_names == main.vow and Feel.gleam_of(p, silver) == Config.GLEAMS[Config.CALL_LEADER], "it flies there too")
		main.vow.turn(silver, p.class_id())
		var station: Crafting.StationAt = Crafting.StationAt.new()
		station.kind = Crafting.ANVIL
		station.rect = Rect2i(Aim.feet_cell(p.sim_position) + Vector2i(0, -2), Config.ANVIL_FOOTPRINT)
		main.current_world().data.put_placeable(station.rect, WorldData.PLACEABLE_ANVIL)
		main.open_crafting(station)
		var row: int = _shown(main)
		if check(main.hud.crafting.shared and row > 0, "at the anvil: a row for the other"):
			main.craft_row(row)
			check(main.vow.gleams == [&"few_wounds", &"dry_flask"] and Feel.gleam_of(p, silver) == Config.GLEAMS[Config.CALL_SAINT], "pressed: its gleam at once (%s)" % str(main.vow.gleams))
			main.craft_row(row)
			check_eq(main.hud.refused_now(), NamesKo.refusal(Crafting.WHY_GLEAMS, "recipe"), "pressed again: refused here, and the host not asked")
			for i: int in 60:
				await await_frames(1)
			check(p.inventory.count_of(&"ingot_silver") == 1 and main.net.local.ops_refused.is_empty(), "the host took one silver of two, once (%d left, %s)" % [
				p.inventory.count_of(&"ingot_silver"), main.net.local.ops_refused])
			for i: int in p.inventory.size():
				if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == &"ingot_silver":
					p.inventory.remove(i, 1)
			main.vow.names.append(&"first_leader")
			main.hud.crafting.refresh()
			main.craft_row(_shown(main))
			check(main.vow.gleams.size() == 2 and main.hud.refused_now() == NamesKo.refusal(Crafting.WHY_MISSING, "recipe"), "with no silver: none, and he is told (%s, %s)" % [main.vow.gleams, main.hud.refused_now()])
		main.close_crafting()
	main.get_parent().remove_child(main)
	main.free()


func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(4)
	var p: Player = main.player
	var panel: CraftingPanel = main.hud.crafting
	var silver: StringName = Vow.silver(p.class_id())
	check(p.deed_names == main.vow, "his names are his player's")
	for id: StringName in [silver, &"ingot_silver", &"planks"] as Array[StringName]:
		p.inventory.note_seen(id)
	var bag: Inventory = p.inventory
	bag.slots[bag.selected] = ItemStack.new(silver, 1, 0)
	bag.add(&"ingot_silver", 3)
	var station: Crafting.StationAt = Crafting.StationAt.new()
	station.kind = Crafting.ANVIL
	station.rect = Rect2i(Aim.feet_cell(p.sim_position) + Vector2i.RIGHT, Vector2i.ONE)
	station.map = main.current_world().data.map_id
	main.open_crafting(station)
	check_eq(_shown(main), -1, "no name: no row")
	main.close_crafting()
	main.vow.names = [&"dry_flask", &"few_wounds"] as Array[StringName]
	main.open_crafting(station)
	var row: int = _shown(main)
	if check(row > 0, "a name: a row"):
		check(panel.recipes[row - 1] == Crafting.recipe(silver), "under the row of his weapon (%s)" % panel.recipes[row - 1].id)
		check(panel.selected != row, "never the one it opens on")
		check(panel.tag_ink(panel.recipes[row]) == Config.GLEAMS[Config.CALL_LEADER] and panel.tag_ink(_day_row()) == CraftingPanel.VOW_TAG_INKS["i"], "its tag is in the colour that name would have")
		panel.selected = row
		var card: InfoCard.Content = panel.card(p)
		check(card.says(NamesKo.gleam_on(&"few_wounds")) and InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "its card names the name, no taller than may be (%d)" %
			InfoCard.height_of(card, InfoCard.rows_of(card).size()))
		main.craft_row(row)
		check(main.vow.gleams == [&"few_wounds"] and bag.count_of(&"ingot_silver") == 2, "pressed: its gleam, for one silver (%s)" % str(main.vow.gleams))
		check_eq(_shown(main), row, "its row stays where it was")
		main.craft_row(row)
		check(bag.count_of(&"ingot_silver") == 2 and main.vow.gleams.size() == 1 and main.hud.refused_now() == NamesKo.refusal(Crafting.WHY_GLEAMS, "recipe"), "pressed again: refused, nothing paid")
		main.turn_name()
		check_eq(panel.tag_ink(panel.recipes[_shown(main)]), Config.GLEAMS[Config.CALL_SAINT], "the tag with the name")
		check(main.vow.goes_by(silver, p.class_id()) == &"dry_flask" and Crafting.refusal(panel.recipes[_shown(main)], p.class_id(), bag, main.world_progress()).is_empty(),
			"another name chosen beside it: this one may have its own")
		main.turn_name()
		_check_cards(main, row)
	main.close_crafting()
	main.open_crafting(station)
	check_eq(_shown(main), -1, "opened again: nothing to do for that name")
	main.close_crafting()
	main.hud.worn._who = p
	main.hud.worn.vow = main.vow
	check(main.hud.worn.gleams(bag.slots[bag.selected]), "the window of his gear: in its colour")
	var iron: ItemStack = ItemStack.new(StringName(String(Gear.base(silver)) + "_t1"), 1, 0)
	main.vow.names = [&"few_wounds", &"first_leader"] as Array[StringName]
	main.vow.gleams.append(&"first_leader")
	check(main.hud.worn.goes_by(iron) == &"first_leader" and main.hud.worn.gleams(bag.slots[bag.selected]) and not main.hud.worn.gleams(iron), "the silver one's alone: nothing flies off iron")
	main.vow.gleams.erase(&"first_leader")
	main.vow.names = [&"few_wounds", &"dry_flask"] as Array[StringName]
	check(not main.hud.worn.gleams(bag.slots[bag.selected]), "not under a name without one")
	main.open_crafting(station)
	main.close_crafting()
	bag.slots[bag.selected] = null
	main.open_crafting(station)
	check_eq(_shown(main), -1, "without the weapon: no row")
	main.close_crafting()
	main.get_parent().remove_child(main)
	main.free()
