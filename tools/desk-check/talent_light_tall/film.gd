extends SceneTree
## The light before the next blow (TalentLight) on the weapon in a tall figure's hand (--look=ma; TallFigure.weapon), in all eight ways: as he stands, as he runs, and
## as the blow bites and it flies off. The figures are not in this repository (● R124): without game/art/tall/<class>.png and .json it is the small body's.
## One picture for a class, OUT/<class>.png: a column for each way (the picture's right first, then on clockwise), a row for each of the three. And it prints
## how far the light is from the place it had before (REACH), and the most it goes from one tick to the next as he stands and runs (px).
const WAYS: Array[Vector2i] = [Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1)]
const NAMES: PackedStringArray = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]  # in the picture
const CUT: Vector2i = Vector2i(360, 360)

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _sheet: Image = Image.create_empty(CUT.x * 8, CUT.y * 3, false, Image.FORMAT_RGB8)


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
	_main.ensure_combat(_main.current_map)
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	if _blind and p.character.tall == null and TallSheet.of(p.class_id()) != null:
		p.character.be_tall(true)
	p.gear_on = true
	var blade: ItemStack = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
	blade.rune = Talents.FANGS
	p.inventory.slots[p.inventory.selected] = blade
	var at: Vector2 = Arena.spawn_feet(Vector2i(60, 74))
	await _wait(10)
	print("LIGHT_TALL %s, a tall figure: %s" % [p.class_id(), p.character.tall != null])
	for i: int in 8:
		var way: Vector2 = Vector2(WAYS[i]).normalized()
		p.local_input = false
		p.teleport(at - way * 40.0)
		p.test_aim = way * 60.0
		await _wait(40)
		var said: PackedStringArray = [NAMES[i]]
		said.append("runs, most %.1f" % await _follow(p, WAYS[i], 60))
		await _shot(i, 1)
		p.apply_input(Vector2i.ZERO, 1.0 / 60.0)
		await _wait(20)
		said.append("stands, most %.1f" % await _follow(p, Vector2i.ZERO, 40))
		said.append("%.0f from before him" % p.talent_light._at.distance_to(MapCam.now.in_picture(way).normalized() * TalentLight.REACH - Vector2(0, TalentLight.UP)))
		await _shot(i, 0)
		p.local_input = true
		var h: HereticSim = a.spawn_heretic(p.sim_position + way * (20.0 if Combat.attack_for(blade.id).kind == Combat.Kind.MELEE else 60.0), HereticSim.KNIFE)
		h.cooldown = 100000
		_main.talents.slip()
		await _wait(2)
		Input.action_press(&"use_item")
		await _wait(3)
		Input.action_release(&"use_item")
		for t: int in 90:
			h.hp = maxi(h.hp, 60)
			await physics_frame
			if p.talent_light.flying >= 3:
				break
		said.append("bites, flying %d" % p.talent_light.flying)
		await _shot(i, 2)
		a.heretics.clear()
		await _wait(60)
		print("LIGHT_TALL %s" % ", ".join(said))
	if not _blind:
		_sheet.save_png("%s/%s.png" % [_out, p.class_id()])
	print("LIGHT_TALL done")
	quit()


## `ticks` of him going `way` with the light on: the most it went from one to the next.
func _follow(p: Player, way: Vector2i, ticks: int) -> float:
	var most: float = 0.0
	var was: Vector2 = Vector2.INF
	for i: int in ticks:
		_main.talents.slipped = Config.TALENT_SLIP_TICKS
		if way != Vector2i.ZERO:
			p.apply_input(way, 1.0 / 60.0)
		await _wait(1)
		if was != Vector2.INF and i > 3:
			most = maxf(most, was.distance_to(p.talent_light._at))
		was = p.talent_light._at
	return most


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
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
