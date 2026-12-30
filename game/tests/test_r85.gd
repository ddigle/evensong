extends "res://tests/base_test.gd"
## R85 (사람이 정함 12-15): the decisions' rules that no other test file holds. A weapon's card says whose first it is, the character keeps
## the dungeon it was in, the boss's fall said once, the creatures' boxes fit the new pictures, the crossbow's recoil, the plain shield,
## the field's top edge in more shapes, no human voice among the sounds, long names cut in the room list, the HUD by revision, the herd
## stepped less on an empty surface, heretics looking for a target every few ticks. (The autosave line: a print, read by the human.)


func run() -> Array[String]:
	_check_first_weapon_card()
	_check_place()
	_check_creature_boxes()
	_check_recoil()
	_check_plain_shield()
	_check_no_voices()
	_check_room_names()
	_check_herd_stride()
	_check_retarget()
	return failures


func _player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = add_node(Player.new()) as Player
	p.setup(d, class_id, at)
	return p


static func _open(size: Vector2i = Vector2i(60, 40)) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_SURFACE
	return d


func _check_first_weapon_card() -> void:
	var bad: PackedStringArray = []
	for id: StringName in NamesKo.ITEM_INFO:
		var note: String = NamesKo.item_note(id)
		if note.contains("의 무기") and not note.contains("의 무기 스킬"):
			bad.append(String(id))
	check(bad.is_empty(), "no card says '<class>의 무기' (%s)" % ", ".join(bad))
	var want: String = NamesKo.josa(NamesKo.class_name_of("paladin"), "이", "가") + " 처음 드는 무기"
	check(NamesKo.item_note(&"sword").begins_with(want), "the sword: %s" % NamesKo.item_note(&"sword"))
	# R116 (사람이 정함): the iron and the silver ones are nobody's first; their card says whose weapon skills they serve.
	for class_id: String in NamesKo.CLASSES:
		var own: StringName = Combat.class_weapon(class_id)
		check(NamesKo.item_note(own).contains(NamesKo.josa(NamesKo.class_name_of(class_id), "이", "가") + " 처음 드는 무기"), "%s: %s" % [own, NamesKo.item_note(own)])
		for tier: String in ["_t1", "_t2"]:
			var id: StringName = StringName(String(own) + tier)
			check_eq(NamesKo.item_note(id), NamesKo.class_name_of(class_id) + "의 무기 스킬에 쓰입니다. 모루에서 고칩니다.", "%s's card" % id)
			var c: InfoCard.Content = InfoCard.of_stack(ItemStack.new(id, 1, 0))
			check(c.says(NamesKo.item_note(id)), "%s: on the card in the bag" % id)


func _check_place() -> void:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "r85"
	c.class_id = "miner"
	var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
	check(back.ok() and back.character.place_world.is_empty() and back.character.place_map == -1, "no place: none read back")
	c.place_world = "home"
	c.place_map = Config.MAP_DUNGEON2
	back = CharacterSave.read(CharacterSave.encode(c))
	check(back.ok() and back.character.place_world == "home" and back.character.place_map == Config.MAP_DUNGEON2,
		"the dungeon it was in comes back (%s)" % back.error)
	# loop 12-23: a world with a Hangul name (R83) is remembered as well: the file is ASCII, so the name goes in as JSON escapes
	c.name = "광부님"
	c.place_world = "우리집"
	c.bag_world = "우리집2"
	c.bag_map = Config.MAP_SURFACE
	c.bag_cell = Vector2i(3, 4)
	var raw: PackedByteArray = CharacterSave.encode(c)
	back = CharacterSave.read(raw)
	check(back.ok() and back.character.place_world == "우리집" and back.character.bag_world == "우리집2" and back.character.bag_cell == Vector2i(3, 4),
		"a Hangul world: its dungeon and its bag come back (%s, %s)" % [back.character.place_world, back.character.bag_world])
	var wide: int = 0
	for b: int in raw:
		wide += 1 if b == 0 or b > 0x7F else 0
	check(wide == 0 and str(JSON.parse_string(raw.get_string_from_ascii())["name"]) == "광부님", "the file stays plain ASCII, its own name whole")
	c.place_map = Config.MAP_SURFACE
	back = CharacterSave.read(CharacterSave.encode(c))
	check(back.ok() and back.character.place_world.is_empty(), "the surface is no place to keep (the altar is where it starts)")


func _check_creature_boxes() -> void:
	for kind: StringName in Config.CREATURES:
		var row: Dictionary = Config.CREATURES[kind]
		var tall: float = CreatureView.height_of(kind, true)
		var r: float = row.get("hit_radius_px", 0.0)
		var h: float = row.get("hit_height_px", 0.0)
		check(is_equal_approx(h, tall), "%s: its box is as tall as its new picture (%.0f, %.0f)" % [kind, h, tall])
		check(r >= 6.0 and r <= 12.0, "%s: radius %.0f" % [kind, r])


func _check_recoil() -> void:
	check(Heretic.RECOIL_PX.size() * Heretic.RECOIL_STEP_TICKS > 0 and Heretic.RECOIL_PX[0] > Heretic.RECOIL_PX[-1],
		"the crossbow's recoil: largest at the shot, then less")
	var h: HereticSim = HereticSim.new()
	h.kind = HereticSim.CROSSBOW
	check(Heretic.recoil(h) == Vector2.ZERO, "not shooting: no recoil")


func _check_plain_shield() -> void:
	var img: Image = (load("res://art/fable/sig_paladin_shield_f01.png") as Texture2D).get_image()
	var gold: int = 0
	for y: int in img.get_height():
		for x: int in 64:  # the front and side cells (the back's third cell is its leather grip)
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5 and c.s > 0.35 and c.h * 360.0 >= 35.0 and c.h * 360.0 <= 60.0:
				gold += 1
	check(gold == 0, "the paladin's shield, front and side: no gold cross (%d gold px)" % gold)


func _check_no_voices() -> void:
	var voiced: PackedStringArray = ["crea2_human_01", "crea2_human_02", "crea2_human_06", "chant11"]
	for ev: StringName in SfxTable.EVENTS:
		var files: String = SfxTable.EVENTS[ev][SfxTable.Col.FILES]
		for f: String in files.split(","):
			check(not voiced.has(f), "%s: no human voice (%s)" % [ev, f])
	for ev: StringName in [&"taunt", &"whip_charge", &"priest_chant"]:
		var files: String = SfxTable.EVENTS[ev][SfxTable.Col.FILES]
		for f: String in files.split(","):
			check(ResourceLoader.exists(Sfx.DIR + f + ".ogg"), "%s: its file is there (%s)" % [ev, f])


func _check_room_names() -> void:
	var long: String = "가나다라마바사아자차카타파하거너더러머버서어저처커터퍼허고노도로"
	var line: String = NamesKo.room_line(long, "herbalist", true)
	check(line.contains(NamesKo.CUT_MARK) and UiText.width(NamesKo.cut_to(long, NamesKo.ROOM_NAME_MAX_W)) <= NamesKo.ROOM_NAME_MAX_W,
		"a long name is cut in the room list (%s)" % line)
	check(NamesKo.room_line("안나", "herbalist", false) == "안나 · " + NamesKo.class_name_of("herbalist"), "a short one is whole")
	for id: StringName in NamesKo.VOWS:
		for class_id: String in Config.CLASSES:
			var whole: String = NamesKo.room_line(long, class_id, true, id)
			check(UiText.width(whole) <= NamesKo.ROOM_LINE_MAX_W and whole.contains(NamesKo.VOWS[id]) and whole.find(NamesKo.CUT_MARK) >= 4, "with a name of deeds: %s (%d)" % [whole, UiText.width(whole)])
	check_eq(NamesKo.room_line("안나", "archer", false, &"few_wounds"), "안나 · 아처 · 온전한 활", "a short one is whole then too")


func _check_herd_stride() -> void:
	var d: WorldData = _open(Vector2i(80, 60))
	var herd: Creatures = Creatures.new()
	herd.setup(d, 1, false)
	var c: CreatureSim = herd.spawn(&"hare", Vector2(400, 300))
	var none: Array[Player] = []
	c.flash_ticks = 100
	for t: int in Config.HERD_EMPTY_STRIDE * 3:
		herd.step(none, Config.HERD_EMPTY_STRIDE)
	check_eq(100 - c.flash_ticks, 3, "nobody on the surface: one step in %d" % Config.HERD_EMPTY_STRIDE)
	check_eq(c.clock, herd.clock, "and its clock is still the herd's (a client draws by it)")
	var p: Player = _player(d, "archer", Vector2(100, 100))
	var some: Array[Player] = [p]
	c.flash_ticks = 100
	for t: int in 4:
		herd.step(some, Config.HERD_EMPTY_STRIDE)
	check_eq(100 - c.flash_ticks, 4, "someone there: every tick")


func _check_retarget() -> void:
	var d: WorldData = _open(Vector2i(80, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var p1: Player = _player(d, "paladin", Vector2(200, 300))
	var p2: Player = _player(d, "archer", Vector2(300, 300))
	var h: HereticSim = a.spawn_heretic(Vector2(260, 300))
	var players: Array[Player] = [p1, p2]
	a.step(players)
	check(h.has_target and h.target_id == p2.get_instance_id(), "new, it looks at once: the nearer one")
	p1.teleport(Vector2(255, 300))
	var switched_at: int = -1
	for t: int in Config.HERETIC_RETARGET_TICKS + 1:
		a.step(players)
		if h.target_id == p1.get_instance_id():
			switched_at = t
			break
	check(switched_at > 0 and switched_at < Config.HERETIC_RETARGET_TICKS + 1,
		"a nearer one is seen at its next look, not at once (tick %d)" % switched_at)
