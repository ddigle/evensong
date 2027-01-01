extends SceneTree
## What a blow of our own leaves on the ground (OurRings3D.BLOWS; before it, the flat game's strips, so the same film run on an older build is the other half of the
## pair), on the open grass south of the river village by day and at night, and in a room of the first dungeon. OUT/<day | night | below>_<what>.png: a sheet, the blow
## AGES ticks old. The small ones are the third blow of a sword and of a bow, and the mark of whom a blow threw against a wall.
const AGES: Array[int] = [1, 4, 7, 10, 13, 16]
const COLUMNS: int = 3
const GRASS: Vector2i = Vector2i(60, 74)  # seed 8
const ROOM: Vector2i = Vector2i(13, 13)
const ASIDE: float = 20.0  ## px right of him in the picture: he does not stand on it
const HEAVY_ON: float = 15.0  ## and the heavy blow lands so much farther on, at its own reach of 24 (SkillVfx.GROUND)
## Name -> the burst's kind, how far it reaches (px), whether it is a basic blow's (Arena.Burst.blow), and how wide a picture of it is (px of the window).
const WHAT: Dictionary[String, Array] = {"heavy": [Arena.BurstKind.HEAVY, 24.0, false, 420], "slam": [Arena.BurstKind.SLAM, 40.0, false, 760],
	"holy": [Arena.BurstKind.HOLY, 24.0, false, 520], "rain": [Arena.BurstKind.RAIN, 32.0, false, 640], "rocks": [Arena.BurstKind.ROCKS, 28.0, false, 600],
	"oath": [Arena.BurstKind.OATH, 64.0, false, 1120], "taunt": [Arena.BurstKind.TAUNT, 64.0, false, 1120], "taunt_wide": [Arena.BurstKind.TAUNT, 112.0, false, 1900],
	"small_slam": [Arena.BurstKind.SLAM, 14.0, true, 420], "small_rain": [Arena.BurstKind.RAIN, 10.0, true, 420], "small_heavy": [Arena.BurstKind.HEAVY, 16.0, false, 420]}
var _main: Main
var _id: int = 90000


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var below: bool = CliOptions.current().start_map == Config.MAP_DUNGEON
	while _main.world == null or _main.world.data == null or below and _main.current_map != Config.MAP_DUNGEON:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	await _wait(150)
	p.local_input = false
	_main.hud.canvas.visible = false
	var a: Arena = _main.arena_here()
	var at: Vector2 = Arena.spawn_feet(ROOM if below else GRASS)
	print("FILM stands %s at %s" % [Arena.terrain_can_stand(p.data, at), at])
	p.teleport(at)
	_main.camera.follow()
	await _wait(60)
	for what: String in WHAT:
		var sheet: Image = await _blow(a, WHAT[what], at + MapCam.now.on_map(Vector2.RIGHT) * ASIDE, blind)
		if sheet != null:
			sheet.save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), "below" if below else CliOptions.current().time_pin, what])
		print("FILM %s" % what)
	print("FILM done")
	quit()


func _blow(a: Arena, row: Array, at: Vector2, blind: bool) -> Image:
	var b: Arena.Burst = Arena.Burst.new()
	_id += 1
	b.id = _id
	b.kind = row[0]
	b.radius = row[1]
	b.blow = row[2]
	b.aim = Combat.aim_code(MapCam.now.on_map(Vector2.RIGHT))
	b.pos = at
	var wide: int = row[3]
	var aside: float = ASIDE + (HEAVY_ON * b.radius / 24.0 if b.kind == Arena.BurstKind.HEAVY else 0.0)
	var cut: Vector2i = Vector2i(wide, mini(wide * 2 / 3, 1060))
	var sheet: Image = null if blind else Image.create_empty(cut.x * COLUMNS, cut.y * ceili(float(AGES.size()) / COLUMNS), false, Image.FORMAT_RGB8)
	a.bursts.append(b)
	while a.bursts.has(b):
		await physics_frame
		var i: int = AGES.find(b.age)
		if i < 0 or blind:
			continue
		await RenderingServer.frame_post_draw
		var seen: Image = root.get_texture().get_image()
		seen.convert(Image.FORMAT_RGB8)
		var middle: Vector2i = Vector2i(seen.get_width() / 2 + roundi(aside * MapCam.DOTS_PX * seen.get_height() / 540.0), int(seen.get_height() * 0.58))  # beside his feet
		sheet.blit_rect(seen, Rect2i(middle - cut / 2, cut), Vector2i(i % COLUMNS, i / COLUMNS) * cut)
	await _wait(20)
	return sheet


func _wait(n: int) -> void:
	for i: int in n:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
