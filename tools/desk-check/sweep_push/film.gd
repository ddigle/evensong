extends SceneTree
## The herbalist's sweep throws whom it meets a tile from his feet (docs/design/combat.md "휩쓸기의 밀침"): three knives about him, one of them before a rock, and a
## hound that lies there. The three go outward, the one before the rock no farther than it and no more hurt; the hound stays. The FILM lines say how far each went.
## OUT/<flat | ma>_<before | ticks since it landed>.png, the middle of the picture at three times its size.
const AGES: PackedInt32Array = [1, 4, 10, 20]
const AT: Array[Vector2] = [Vector2(20, 0), Vector2(2, -20), Vector2(4, 20), Vector2(17, 15)]
const NAMES: PackedStringArray = ["right", "up, a rock behind it", "down", "a hound that lies"]
const ROOM: Rect2i = Rect2i(-5, -5, 11, 11)
const CROP: Vector2i = Vector2i(260, 190)
var _main: Main
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.folk == null:
		await process_frame
	_main.camera.lead_on = false
	await _wait(200)
	var p: Player = _main.player
	var c: Vector2i = _meadow(p.data)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c + Vector2i(0, -3), Walls.pack(Walls.KIND_ROCK, 0)))
	p.teleport(Arena.spawn_feet(c))
	p.inventory.select(Config.START_WEAPON_SLOT)
	p.test_aim = Vector2(40, 0)
	var foes: Array[HereticSim] = []
	for i: int in AT.size():
		var h: HereticSim = _main.arena_here().spawn_heretic(p.sim_position + AT[i], HereticSim.HOUND if i == 3 else HereticSim.KNIFE)
		h.stun_ticks = 600
		foes.append(h)
	await _wait(90)
	await _shot("before")
	var had: int = foes[0].hp
	var hp: PackedInt32Array = []
	for h: HereticSim in foes:
		hp.append(h.hp)
	Input.action_press(&"skill_2")
	await _wait(2)
	Input.action_release(&"skill_2")
	for i: int in 60:
		if foes[0].hp < had:
			break
		await physics_frame
	var gone: int = 0
	for age: int in AGES:
		await _wait(age - gone)
		gone = age
		await _shot(str(age))
	for i: int in foes.size():
		print("FILM %s: from %.0f to %.0f px from his feet, %d hp less" % [NAMES[i], AT[i].length(), foes[i].pos.distance_to(p.sim_position), hp[i] - foes[i].hp])
	quit()


func _shot(what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	var whole: Image = root.get_texture().get_image()
	var k: float = whole.get_width() / root.get_visible_rect().size.x
	var side: Vector2i = Vector2i(Vector2(CROP) * k)
	var from: Vector2i = (Vector2i(View3D.live.on_screen(_main.player.sim_position) * k) - side / 2).clamp(Vector2i.ZERO, whole.get_size() - side)
	var part: Image = whole.get_region(Rect2i(from, side))
	part.resize(CROP.x * 3, CROP.y * 3, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), "ma" if MapCam.now == MapCam.MA else "flat", what])


## A tile with open ground round it, out of the light (third/film.gd).
static func _meadow(d: WorldData) -> Vector2i:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				if _open(d, Rect2i(mid + Vector2i(x, y) + ROOM.position, ROOM.size)):
					return mid + Vector2i(x, y)
	return mid


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
