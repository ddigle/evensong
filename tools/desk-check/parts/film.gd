extends SceneTree
## A figure put together of pieces (TallParts, --test-parts), as it is played: he runs in a ring, looking all eight ways, and puts on and takes off as he goes: iron
## armour, a helmet, an iron and a silver sword, the long coat, a hidden hat; then other faces and hair on the same body. Then he stands and strikes each of the
## eight ways, with another weapon every other time. It is for list.txt's paladin.
## Pictures: OUT/parts_<number>.png, 30 for each second of the game however long they take, 640 x 400 round him; OUT/parts.txt: which number shows what.
## Without a window it says what he is seen in after each change.
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
const SIDE: int = 26  # ticks: of the ring
const EACH: int = 78  # and between two changes
const CUT: Vector2i = Vector2i(640, 400)
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()
var _main: Main
var _ticks: int = 0
var _n: int = 0
var _said: PackedStringArray = []
var _saves: Array[int] = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if _blind:
		_main.add_child(View3D.new(_main))  # there is none without a window, and without it nobody has a figure of his own
	var p: Player = _main.player
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	p.local_input = false
	p.teleport(Arena.spawn_feet(Vector2i(60, 74)))
	for i: int in 30 if _blind else 200:
		await physics_frame
	Engine.max_physics_steps_per_frame = 1  # a picture that takes long holds the game up, and none of its ticks is missed
	var inv: Inventory = p.inventory
	var changes: Dictionary[String, Callable] = {
		"trousers": func() -> void: pass,
		"iron armour": func() -> void: inv.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE),
		"iron helmet": func() -> void: inv.worn[0] = ItemStack.new(&"hat_t1", 1, ItemDB.Grade.NONE),
		"iron sword": func() -> void: _hold(&"sword_t1"),
		"silver helmet": func() -> void: inv.worn[0] = ItemStack.new(&"hat_t2", 1, ItemDB.Grade.NONE),
		"silver sword": func() -> void: _hold(&"sword_t2"),
		"hat hidden": func() -> void: inv.hide_hat = true,
		"long coat": func() -> void: inv.armor = ItemStack.new(&"armor_rare", 1, ItemDB.Grade.NONE),
		"cleric": func() -> void: _is(&"face_cleric", &"hair_cleric"),
		"miner": func() -> void: _is(&"face_miner", &"hair_miner"),
		"herbalist in iron": func() -> void:
			_is(&"face_herbalist", &"hair_herbalist")
			inv.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE),
		"archer, helmet": func() -> void:
			_is(&"face_archer", &"hair_archer")
			inv.hide_hat = false,
	}
	var way: int = 0
	for what: String in changes:
		changes[what].call()
		for t: int in EACH:
			way = (_ticks / SIDE) % WAYS.size()
			_step(WAYS[way], way, false)
			await _shown(what if t == 2 else "")
	_is(&"face_paladin", &"hair_paladin")
	var arms: Array[StringName] = [&"sword_t2", &"sword_t1", &"sword", &"sword_t2"]
	for i: int in WAYS.size():
		_hold(arms[i / 2])
		for t: int in 46:
			_step(Vector2i.ZERO, i, t in range(6, 10))
			await _shown("blow %d" % i if t == 22 else "")
	for id: int in _saves:
		WorkerThreadPool.wait_for_task_completion(id)
	if not _blind:
		FileAccess.open(_out + "/parts.txt", FileAccess.WRITE).store_string("\n".join(_said))
	print("PARTS done, %d pictures" % _n)
	quit()


func _hold(id: StringName) -> void:
	_main.player.inventory.slots[_main.player.inventory.selected] = ItemStack.new(id, 1, ItemDB.Grade.NONE)


func _is(face: StringName, hair: StringName) -> void:
	_main.player.character.first = [&"skin", face, hair, &"trousers"] as Array[StringName]


func _step(go: Vector2i, way: int, uses: bool) -> void:
	var p: Player = _main.player
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.tick_controls(go, p.sim_position + Vector2(WAYS[way]).normalized() * 60.0, true, uses, false, 1.0 / 60.0)


func _shown(what: String) -> void:
	await physics_frame
	_ticks += 1
	if not what.is_empty():
		var c: Character = _main.player.character
		_said.append("%04d %s: %s" % [_n, what, c.dress])
		if c.tall == null:
			print("PARTS %s: no figure" % what)
		else:
			print("PARTS %04d %s: %s | %s, seen %s | at %s" % [_n, what, c.dress, c.tall.seen_move(),
				c.tall.get_children().filter(func(s: Node) -> bool: return (s as Sprite2D).visible).map(func(s: Node) -> String: return s.name), _main.player.sim_position])
	if _blind or _ticks % 2 == 1:
		return
	await RenderingServer.frame_post_draw
	var all: Image = root.get_texture().get_image()
	var img: Image = all.get_region(Rect2i((all.get_size() - CUT) / 2 - Vector2i(0, 40), CUT))
	var file: String = "%s/parts_%04d.png" % [_out, _n]
	_saves.append(WorkerThreadPool.add_task(func() -> void: img.save_png(file)))
	_n += 1
