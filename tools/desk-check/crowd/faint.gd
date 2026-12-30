extends "film.gd"
## How well is a boss's sign seen on a floor in warm lamplight, in the shade, by a lamp that a crystal colours, and under everybody's skills? In each of
## these the blow comes, the moment stands still, and is taken with each strength of the dark under the sign (warn.gdshader bare) and without the signs.
## Pictures (the middle of the screen, AREA): OUT/faint_<fight>_<plain|skills|fire|ice|earth>_<ticks>_<bare in %|none>.png
## Words: OUT/crowd_<class>_<fight>.txt, "FAINT <fight>_<case>_<ticks> <x>,<y>,<sign> ...": places in each of the signs, in the pictures' pixels.

const AGES: PackedInt32Array = [12, 24]
const BARE: PackedInt32Array = [0, 60, 75, 85]
const AREA: Rect2i = Rect2i(360, 150, 1200, 760)
const COLOURED: Dictionary[String, StringName] = {"fire": &"crystal_fire", "ice": &"crystal_ice", "earth": &"crystal_earth"}
const LAMP_AT: Vector2 = Vector2(-26, 34)  ## from the middle of the fight (px): beside the local player
const STEP: int = 4


func _round(round: String, middle: Vector2) -> void:
	if round != "quiet":
		return
	_main.hud.visible = false
	_main.first_dodge.knows = true  # no word over the head
	if View3D.live == null:  # without a screen: the course, and where things would be
		_main.add_child(View3D.new(_main))
		while View3D.live == null:
			await process_frame
	await _case("plain", middle, AGES, BARE)
	await _case("skills", middle, [AGES[-1], 34], [0, 75])
	if _fight in ["cleave", "slam"]:
		for name: String in COLOURED:
			var c: Vector2i = _lamp(middle + LAMP_AT)
			_drop(COLOURED[name], c + Vector2i.LEFT)
			await _case(name, middle, [AGES[-1]], [0, 75])
			var w: GameWorld = _main.current_world()
			w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE))
			for id: int in w.data.drop_ids():
				w.apply_edit(EditLog.WorldEdit.drop_remove(id))


## A lamp on the free tile nearest to `at`.
func _lamp(at: Vector2) -> Vector2i:
	var w: GameWorld = _main.current_world()
	var c: Vector2i = Vector2i(_near(_all[0], at) / Config.TILE)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN))
	return c


func _drop(item: StringName, c: Vector2i) -> void:
	var w: GameWorld = _main.current_world()
	w.apply_edit(EditLog.WorldEdit.drop_put(WorldData.Drop.new(w.data.new_drop_id(), item, 1, 0, c * Config.TILE + Vector2i.ONE * (Config.TILE / 2))))


## The fires come under the same three in every case.
func _danger(a: Arena) -> void:
	for i: int in _all.size():
		_boss().sim.threat[_all[i].get_instance_id()] = 1000 - i
	super(a)


func _case(name: String, middle: Vector2, ages: PackedInt32Array, tries: PackedInt32Array) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	for p: Player in _all:
		p.teleport(_near(p, middle + STANDS[p.class_id()]))
		p.skills.choice = Skills.choices(p.class_id())[0]
		p.skills.resource = 100
		for slot: int in 4:
			p.skills.start_cooldown(slot, 0)
		var due: Array[int] = []
		if name == "skills":
			due = [Skills.Slot.SIGNATURE, Skills.Slot.CHOICE]
		_due[p] = due
	for i: int in 100:  # what was there before is over, and a lamp has its colour
		await physics_frame
		_keep()
	for age: int in DANGER_AT + ages[-1] + 1:
		await physics_frame
		_keep()
		if age == DANGER_AT:
			_danger(a)
		if name == "skills":
			for p: Player in _all:
				_press(p, age, a, middle)
		if ages.has(age - DANGER_AT):
			await _take("%s_%s_%d" % [_fight, name, age - DANGER_AT], a, tries)
	_let_go()
	for i: int in 200 if name == "skills" else 60:
		await physics_frame
		_keep()


func _take(name: String, a: Arena, tries: PackedInt32Array) -> void:
	var line: String = "FAINT %s" % name
	var signs: Array[DeepSign] = DeepWarn.signs(a)
	for i: int in signs.size():
		var r: Rect2i = Rect2i(signs[i].at, Vector2i.ZERO).grow(ceili(signs[i].wide + signs[i].length))
		for y: int in range(r.position.y, r.end.y, STEP):
			for x: int in range(r.position.x, r.end.x, STEP):
				if signs[i].covers(Vector2(x, y)):
					var s: Vector2i = Vector2i(_ground_px(Vector2(x, y))) - AREA.position
					line += " %d,%d,%d" % [s.x, s.y, i]
	_say(line)
	if View3D.live.delve == null:  # no picture of a wide dungeon in this build
		return
	paused = true
	var signs_drawn: DeepWarn = View3D.live.delve.warn
	var look: ShaderMaterial = signs_drawn.material_override
	_say("FAINT_AT %s lit %.2f image %s scale %s" % [name, look.get_shader_parameter(&"lit"), root.get_texture().get_size(), root.get_final_transform().get_scale()])
	for t: int in tries:
		look.set_shader_parameter(&"bare", t / 100.0)
		await _still("faint_%s_%d" % [name, t])
	signs_drawn.visible = false
	await _still("faint_%s_none" % name)
	signs_drawn.visible = true
	paused = false


func _still(name: String) -> void:
	for i: int in 2:
		await process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_shots["%s/%s.png" % [OS.get_environment("OUT"), name]] = root.get_texture().get_image().get_region(AREA)


## Where on the screen's picture the bare ground at `p` is.
func _ground_px(p: Vector2) -> Vector2:
	var v: View3D = View3D.live
	return v.cam.unproject_position(v.ground.at(p) + v.position) * root.get_final_transform().get_scale()
