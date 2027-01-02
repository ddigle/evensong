extends SceneTree
## --look=ma: the band a tall figure's blow leaves in the air (SwingArc), each of his weapon's blows in turn (Strokes) eight ways as it lands, and its next two
## steps to the side and to the eye. Last with a foe before him, in silver, in the third metal (with a foe too), and with each element on it; and the blade of his second key's skill five ways. Where the game has no figure of his class, a plain one. OUT/<class>_<way>_<blow>_<step>.png
const TALL: String = "res://tests/test_tall.gd"  # an exported game has no tests
const NAMES: PackedStringArray = ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]  # in the picture
var _main: Main
var _at: Vector2
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.folk == null:
		await process_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	if TallSheet.of(p.class_id()) == null and ResourceLoader.exists(TALL):
		var plain: TallSheet = (load(TALL) as GDScript).call("whole")
		TallSheet._known[p.class_id()] = plain
		print("FILM no figure of its own: a plain one")
	_at = Arena.spawn_feet(Vector2i(60, 74))
	p.teleport(_at)
	await _wait(240)
	print("FILM %s holds %s, tall %s" % [p.class_id(), p.held_id(), p.character.tall != null])
	var turns: Array = Config.WEAPON_STROKES.get(Config.CLASS_WEAPONS[p.class_id()], [&"only"])
	for way: int in 8:
		for n: int in turns.size():  # one after the other, so that each is the next
			await _blow(way, NAMES[way], 3 if way in [0, 2] else 1)
	var a: Arena = _main.arenas[Config.MAP_SURFACE]
	for way: int in [0, 2, 6] as Array[int]:
		var foe: HereticSim = a.spawn_heretic(_at + _way(way) * 16.0)
		foe.stun_ticks = 600
		await _blow(way, "foe_" + NAMES[way], 1)
		a.heretics.clear()
	var silver: StringName = StringName(String(Config.CLASS_WEAPONS[p.class_id()]) + "_t2")
	p.inventory.slots[0] = ItemStack.new(silver, 1, Gear.max_durability(silver))
	p.inventory.select(0)
	await _blow(0, "silver_right", 1)
	var third: StringName = Vow.third(p.class_id())  # of the third dungeon's metal (Feel.THIRD_METAL): alone, and the two bits off a foe beyond him
	p.inventory.slots[0] = ItemStack.new(third, 1, Gear.max_durability(third))
	p.inventory.select(0)
	for way: int in [0, 2] as Array[int]:
		await _blow(way, "third_" + NAMES[way], 3)
	var struck: HereticSim = a.spawn_heretic(_at + _way(0) * 16.0)
	struck.stun_ticks = 600
	await _blow(0, "third_foe_right", 3)
	a.heretics.clear()
	for element: StringName in Element.ALL:  # its going half has the colour of what is on it (SwingArc.TINTS)
		var with: StringName = StringName("%s_t1_%s" % [Config.CLASS_WEAPONS[p.class_id()], element])
		p.inventory.slots[0] = ItemStack.new(with, 1, Gear.max_durability(with))
		p.inventory.select(0)
		await _blow(0, "%s_right" % element, 3)
	p.inventory.slots[0] = ItemStack.new(silver, 1, Gear.max_durability(silver))
	p.inventory.select(0)
	for way: int in [0, 2, 4, 5, 7] as Array[int]:
		await _skill(way)
	print("FILM done")
	quit()


func _way(way: int) -> Vector2:
	return MapCam.now.on_map(Vector2.from_angle(way * PI / 4.0))


## One blow to `way`, a picture of each of the first `steps` of its band.
func _blow(way: int, what: String, steps: int) -> void:
	var p: Player = _main.player
	p.teleport(_at)
	for t: int in 20:
		_step(way, false)
		await physics_frame
	var seen: int = -1
	for t: int in 50:
		_step(way, t == 0)
		await physics_frame
		if p.swing_arc.visible and p.swing_arc.step > seen and p.swing_arc.step < steps:
			seen = p.swing_arc.step
			print("FILM %s: %s, tick %d, step %d, looks %d in the picture" % [what, p.swing_arc.blow, p.action_tick, seen, p.swing_arc.side])
			await _shot("%s_%s_%d" % [what, p.swing_arc.blow, seen])
	if seen < 0:
		print("FILM %s: bad, nothing was seen" % what)


## The skill to `way`, three pictures of its blade.
func _skill(way: int) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[Config.MAP_SURFACE]
	p.teleport(_at)
	p.skills.cooldowns.fill(0)
	p.skills.resource = 100
	for t: int in 120:
		_step(way, false, Skills.Slot.WEAPON if t == 40 else -1)
		await physics_frame
		for b: Arena.Burst in a.bursts:
			if b.age in [1, 4, 10]:
				print("FILM skill %s: burst %d at age %d" % [NAMES[way], b.kind, b.age])
				await _shot("skill_%s_%d" % [NAMES[way], b.age])


func _step(way: int, uses: bool, skill: int = -1) -> void:
	var p: Player = _main.player
	p.tick_controls(Vector2i.ZERO, p.sim_position + _way(way) * 60.0, true, uses, false, 1.0 / 60.0, false, false, false, skill)


func _shot(what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _main.player.class_id(), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
