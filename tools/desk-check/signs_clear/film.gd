extends SceneTree
## Warnings on the ground where something would cover them: a crossbow's line and a firebomb's ring behind the bushes south of the river village, and under the
## village's trees, down in it and up on its hill. Each twice, a frame apart: as it is, and as it was before the plants and the shade left them out.
## OUT/<ma | was>_<field | shade | hill>_<line | ring>_<now | before>.png
const FIELD: Vector2i = Vector2i(60, 74)
const FAR: float = 72.0
const EVEN: Vector2i = Vector2i(29, 21)  # the village's own tile that lies in the middle of its scene
var _main: Main
var _before: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	RenderingServer.frame_pre_draw.connect(_forget)
	_go()


## Before a frame is drawn: what gives way knows of no warning, if it is to be as it was.
func _forget() -> void:
	if not _before or View3D.live == null:
		return
	var mats: Array[ShaderMaterial] = View3D.live.decor.told()
	if View3D.live.town != null:
		mats.append_array(View3D.live.town.told)
	for m: ShaderMaterial in mats:
		m.set_shader_parameter(&"signs", null)


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	var look: String = "ma" if MapCam.now.dotted else "was"
	await _at("%s_field" % look, FIELD, Vector2(-1, 0))
	for up: bool in [false, true] as Array[bool]:
		var under: Vector3i = _shaded(up)
		print("EVENSONG_FILM shade at %s, told %d" % [under, View3D.live.town.told.size() if View3D.live.town != null else -1])
		await _at("%s_%s" % [look, "hill" if up else "shade"], Vector2i(under.x, under.y), Vector2(-1, 0) if under.z == 0 else Vector2(0, -1))
	print("EVENSONG_FILM done")
	quit()


## One of each before the player on tile `c`, `from` where the shooter stands.
func _at(name: String, c: Vector2i, from: Vector2) -> void:
	var p: Player = _main.player
	var at: Vector2 = Arena.spawn_feet(c)
	print("EVENSONG_FILM %s stands: %s" % [name, Arena.terrain_can_stand(p.data, at) and Arena.terrain_can_stand(p.data, at + from * FAR)])
	p.teleport(at)
	await _wait(200)
	var arena: Arena = _main.arena_here()
	for kind: StringName in [HereticSim.CROSSBOW, HereticSim.FIREBOMB] as Array[StringName]:
		p.vitals.hp = Config.PLAYER_HP_MAX
		var h: HereticSim = arena.spawn_heretic(at + from * FAR, kind)
		for i: int in 400:
			await physics_frame
			if h.telegraphing() and h.telegraph() - h.state_ticks <= 8:
				break
		print("EVENSONG_FILM %s %s warned: %s" % [name, kind, h.telegraphing()])
		var both: Array[Image] = []  # written only then: that takes longer than the line lies there
		for was: bool in [false, true] as Array[bool]:
			_before = was
			await process_frame
			await RenderingServer.frame_post_draw
			both.append(root.get_texture().get_image())
		_before = false
		for i: int in 2:
			both[i].save_png("%s/%s_%s_%s.png" % [OS.get_environment("OUT"), name, "line" if kind == HereticSim.CROSSBOW else "ring", ["now", "before"][i]])
		arena.heretics.erase(h)
		await _wait(150)
		p.teleport(at)


## The tile of the village, `up` on its hill or down, and whether the shooter stands west (0) or north (1) of it, where the way between them lies deepest in
## the trees' shade.
func _shaded(up: bool) -> Vector3i:
	var p: Player = _main.player
	var o: Vector2i = Village.origin_of(p.data)
	var mat: ShaderMaterial = null
	for m: ShaderMaterial in View3D.live.town.told if View3D.live.town != null else [] as Array[ShaderMaterial]:
		if m.shader.resource_path.ends_with("/pools.gdshader"):
			mat = m
	if mat == null:
		return Vector3i(FIELD.x, FIELD.y, 0)
	var map: Texture2D = mat.get_shader_parameter(&"pools")
	var img: Image = map.get_image()
	if img.is_compressed():
		img.decompress()
	var box: Vector4 = mat.get_shader_parameter(&"box")
	var land: Texture2D = mat.get_shader_parameter(&"ground")
	var high: Image = land.get_image()
	if high.is_compressed():
		high.decompress()
	var best: Vector3i = Vector3i(FIELD.x, FIELD.y, 0)
	var least: float = INF
	for y: int in range(6, 40):
		for x: int in range(8, 54):
			for way: int in 2:
				var sum: float = 0.0
				for k: int in range(-3, 6):
					var t: Vector2i = Vector2i(x - k, y) if way == 0 else Vector2i(x, y - k)
					if not Arena.terrain_can_stand(p.data, Arena.spawn_feet(o + t)):
						sum = INF
						break
					var uv: Vector2 = (Vector2(t - EVEN) - Vector2(box.x, box.y)) / Vector2(box.z, box.w)
					var on: float = high.get_pixelv(Vector2i((uv.clampf(0.0, 0.999) * Vector2(high.get_size())).floor())).r
					if on < 0.95 if up else on > 0.05:
						sum = INF
						break
					sum += img.get_pixelv(Vector2i((uv.clampf(0.0, 0.999) * Vector2(img.get_size())).floor())).r
				if sum < least:
					least = sum
					best = Vector3i(o.x + x, o.y + y, way)
	return best


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
