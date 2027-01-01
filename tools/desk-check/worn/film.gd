extends SceneTree
## --look=ma: what he wears is seen on him (Gear.look_of): in his own clothes, in iron, in iron with a hat, in silver with a hat, in the rare hide; as he stands, runs,
## strikes, holds a torch and drinks, to the right and toward the eye. OUT/<class>_<what he wears>_<what he does>_<way>.png.
## The lines "FILM ..." say which layers show it; "bad": none does, or one does that should not. It needs the sheets with those layers in art/tall (they are not in this repository).
const SUITS: Dictionary[String, Array] = {"own": [&"", &""], "iron": [&"armor_t1", &""], "iron_hat": [&"armor_t1", &"hat_t1"], "silver_hat": [&"armor_t2", &"hat_t2"], "hide": [&"armor_rare", &""]}
const WAYS: Dictionary[String, Vector2i] = {"right": Vector2i(1, -1), "down": Vector2i(1, 1)}  # in the picture -> tiles
var _main: Main
var _from: Vector2
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	_from = p.sim_position
	await _wait(240)
	p.character.be_tall(TallSheet.of(p.class_id()) != null)  # headless there is no View3D to say so
	if p.character.tall == null:
		print("FILM bad: no figure of its own in this build")
		quit()
		return
	var blade: StringName = Config.CLASS_WEAPONS[p.class_id()]
	for suit: String in SUITS:
		var top: StringName = SUITS[suit][0]
		var hat: StringName = SUITS[suit][1]
		p.inventory.put_on(Gear.PART_TOP, null if top.is_empty() else ItemStack.new(top, 1, ItemDB.Grade.NONE, Gear.max_durability(top)))
		p.inventory.put_on(Gear.PART_HAT, null if hat.is_empty() else ItemStack.new(hat, 1, ItemDB.Grade.NONE, Gear.max_durability(hat)))
		for way: String in WAYS:
			await _does(suit, way, "stands", blade, false, -1)
			await _does(suit, way, "strikes", blade, false, 1)
			await _does(suit, way, "runs", blade, true, -1)
			await _does(suit, way, "torch", &"torch", true, -1)
			await _does(suit, way, "drinks", &"potion_healing", false, 1)
	print("FILM done")
	quit()


func _does(suit: String, way: String, what: String, item: StringName, goes: bool, uses: int) -> void:
	var p: Player = _main.player
	p.teleport(_from)
	p.vitals.hp = 50
	p.inventory.slots[0] = ItemStack.new(item, 1, ItemDB.Grade.NONE)
	p.inventory.select(0)
	var step: Vector2i = WAYS[way]
	var to: Vector2 = _from + Vector2(step) * 64.0
	for t: int in 40:
		p.tick_controls(step if goes else Vector2i.ZERO, to, true, false, false, 1.0 / 60.0)
		await physics_frame
	if uses > 0:
		p.tick_controls(Vector2i.ZERO, to, true, true, false, 1.0 / 60.0)
		for t: int in 18:
			await physics_frame
			p.tick_controls(Vector2i.ZERO, to, true, false, false, 1.0 / 60.0)
	p.character.tall.show_now()
	var on: Array = p.character.tall._on.filter(TallSheet.is_worn)
	var due: int = TallActs.worn(Gear.look_of(p.inventory)).size()
	print("FILM %s %s %s %s: %s%s" % [p.class_id(), suit, what, way, on, "" if on.size() == due else " bad"])
	await _shot("%s_%s_%s_%s" % [p.class_id(), suit, what, way])
	await _wait(30)


func _shot(named: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), named])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
