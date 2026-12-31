extends SceneTree
## A tall figure (--look=ma) that drinks, eats and throws, in all eight ways: the bottle its sheet has drawn and no other beside it (TallActs.DRINK), what it eats
## in its hand and at its mouth (TallFigure.to_mouth), from behind neither; and no light of its next blow by it, which it has as it stands again (TalentLight.away).
## The figures are not in this repository (● R124): without game/art/tall/<class>.png and .json it is the small body's.
## One picture for a class, OUT/<class>.png: a column for each way (the picture's right first, then on clockwise; he goes a few steps that way first, for who
## only aims elsewhere keeps the way he was shown: WayShown), a row for each of ROWS. And it prints what is seen of each: the way, if it is another than that, the
## figure's movement, whether something is held to the mouth, and the light.
const WAYS: Array[Vector2i] = [Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1)]
const NAMES: PackedStringArray = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]  # in the picture
## What, by which action, and how far through the ticks till it works.
const ROWS: Array[Array] = [[&"potion_healing", Config.DRINK_ANIM, 0.8], [&"meat", Config.DRINK_ANIM, 0.1], [&"meat", Config.DRINK_ANIM, 0.8],
	[&"pot_stew", Config.DRINK_ANIM, 0.8], [&"potion_poison", RigData.Anim.THROW, 0.7], [&"", -1, 0.0]]
const CUT: Vector2i = Vector2i(300, 300)
const CELL: Vector2i = Vector2i(60, 74)

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _sheet: Image = Image.create_empty(CUT.x * WAYS.size(), CUT.y * ROWS.size(), false, Image.FORMAT_RGB8)


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.hud.visible = false
	_main.camera.lead_on = false
	await _wait(30 if _blind else 260)
	var p: Player = _main.player
	if _blind and p.character.tall == null and TallSheet.of(p.class_id()) != null:
		p.character.be_tall(true)
	p.gear_on = true
	var blade: ItemStack = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
	blade.rune = Talents.FANGS
	p.inventory.slots[p.inventory.selected] = blade
	print("MOUTHFUL %s, a tall figure: %s, with a bottle drawn: %s" % [p.class_id(), p.character.tall != null, p.character.tall != null and p.character.tall.sheet.moves.has(TallActs.DRINK)])
	for row: int in ROWS.size():
		var item: StringName = ROWS[row][0]
		var anim: int = ROWS[row][1]
		var far: float = ROWS[row][2]
		var said: PackedStringArray = []
		for i: int in WAYS.size():
			var way: Vector2 = Vector2(WAYS[i]).normalized()
			p.local_input = false
			p.teleport(Arena.spawn_feet(CELL) - way * 30.0)
			p.test_aim = way * 60.0
			for t: int in 24:
				p.apply_input(WAYS[i], 1.0 / 60.0)
				await _wait(1)
			p.apply_input(Vector2i.ZERO, 1.0 / 60.0)
			p.local_input = true
			await _wait(8)
			if anim >= 0:
				p.action_aim = Combat.aim_code(way)  # as the rules do (PlayerSim)
				p.start_action(anim, item)
				await _wait(maxi(roundi(far * Player.impact_tick_of(item, anim)), 1))
			var seen: int = p.character.side
			said.append("%s%s %s%s%s" % [NAMES[i], " (seen %s)" % NAMES[seen] if seen >= 0 and seen != i else "", p.character.tall.seen_move() if p.character.tall != null else &"small",
				" +%s" % p.character.tall.to_mouth(1.0) if anim == Config.DRINK_ANIM and p.character.tall != null and p.character.tall.to_mouth(1.0).is_finite() else "",
				", the light" if p.talent_light.visible else ""])
			await _shot(i, row)
			while p.action_anim >= 0:
				await _wait(1)
		print("MOUTHFUL %s: %s" % [item if not item.is_empty() else &"stands", "; ".join(said)])
	if not _blind:
		_sheet.save_png("%s/%s.png" % [_out, p.class_id()])
	print("MOUTHFUL done")
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		_main.talents.slipped = Config.TALENT_SLIP_TICKS
		await physics_frame


func _shot(column: int, row: int) -> void:
	if _blind:
		return
	paused = true
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var all: Image = root.get_texture().get_image()
	all.convert(Image.FORMAT_RGB8)
	_sheet.blit_rect(all, Rect2i(all.get_size() / 2 - CUT / 2 - Vector2i(0, 60), CUT), Vector2i(column * CUT.x, row * CUT.y))
	paused = false
