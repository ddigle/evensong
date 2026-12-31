extends SceneTree
## What lies on the ground in the flat game's px, seen in the turned look: the skills' rings (SkillVfx.GROUND), the zones, the warnings before a strike, and
## tilled soil, on the open grass south of the river village, on its plaza and in a tree's shade. OUT/<day | night>_<what>.png
const PLACES: Dictionary[String, Vector2i] = {"grass": Vector2i(60, 74), "plaza": Vector2i(69, 53), "shade": Vector2i.ZERO}
const VILLAGE: Rect2i = Rect2i(38, 30, 52, 36)  # seed 8
const KINDS: Array[int] = [Arena.BurstKind.SLAM, Arena.BurstKind.HOLY, Arena.BurstKind.TAUNT, Arena.BurstKind.OATH, Arena.BurstKind.RAIN, Arena.BurstKind.ROCKS, Arena.BurstKind.HEAVY,
	Arena.BurstKind.BODY_BURST]
var _main: Main
var _look: String
var _id: int = 90000


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	_look = CliOptions.current().time_pin
	var p: Player = _main.player
	await _wait(200)
	_main.hud.canvas.visible = false
	p.local_input = false
	var a: Arena = _main.arena_here()
	for where: String in PLACES:
		var c: Vector2i = PLACES[where] if PLACES[where] != Vector2i.ZERO else _shaded(p.data)
		var at: Vector2 = Arena.spawn_feet(c)
		print("EVENSONG_FILM %s %s at %s stands %s" % [_look, where, c, Arena.terrain_can_stand(p.data, at)])
		p.teleport(at)
		_main.camera.follow()
		if where != "shade":
			for i: int in 9:
				_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c + Vector2i(3 + i % 3, i / 3), Terrain.SOIL))
		await _wait(60)
		for kind: int in KINDS:
			if where == "grass" or kind in [Arena.BurstKind.SLAM, Arena.BurstKind.OATH]:
				await _burst(a, p, where, kind, at)
		for kind: int in [Arena.ZoneKind.BLESSING, Arena.ZoneKind.MIST] as Array[int]:
			var z: Arena.Zone = Arena.Zone.new()
			_id += 1
			z.id = _id
			z.kind = kind
			z.pos = at
			z.radius = 40.0
			z.duration = 60
			z.interval = 1000
			a.zones.append(z)
			await _wait(30)
			await _shot("%s_zone_%d" % [where, kind])
			a.zones.clear()
			await _wait(5)
		for kind: int in [Arena.StrikeKind.ARROWS, Arena.StrikeKind.ROCKS] as Array[int]:
			var s: Arena.Strike = Arena.Strike.new()
			_id += 1
			s.id = _id
			s.kind = kind
			s.pos = at + MapCam.now.on_map(Vector2.RIGHT) * 30.0
			s.radius = 32.0
			s.delay = 60
			a.strikes.append(s)
			await _wait(30)
			await _shot("%s_strike_%d" % [where, kind])
			a.strikes.clear()
			await _wait(5)
	print("EVENSONG_FILM done")
	quit()


## Beside a tree of the village, on the side its shade falls on at noon (north, a little east of it).
func _shaded(d: WorldData) -> Vector2i:
	for y: int in range(VILLAGE.position.y, VILLAGE.end.y):
		for x: int in range(VILLAGE.position.x, VILLAGE.end.x):
			var c: Vector2i = Vector2i(x, y)
			if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE and Arena.terrain_can_stand(d, Arena.spawn_feet(c + Vector2i(1, -1))):
				return c + Vector2i(1, -1)
	return PLACES["plaza"]


func _burst(a: Arena, p: Player, where: String, kind: int, at: Vector2) -> void:
	var b: Arena.Burst = Arena.Burst.new()
	_id += 1
	b.id = _id
	b.kind = kind
	var strip: StringName = SkillVfx.BURSTS[kind][0]
	b.radius = SkillVfx.drawn_radius(strip)
	b.aim = Combat.aim_code(MapCam.now.on_map(Vector2.RIGHT))
	b.pos = at
	b.owner_id = p.get_instance_id() if kind == Arena.BurstKind.TAUNT else 0
	a.bursts.append(b)
	for t: int in Config.SKILL_BURST_TICKS:
		await physics_frame
		if t in [4, 11, 18]:
			await _shot("%s_%d_%02d" % [where, kind, t])
	await _wait(12)


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(Rect2i(480, 220, 960, 640)).save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, what])


func _wait(n: int) -> void:
	for i: int in n:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
