extends SceneTree
## What shines and floats in the turned look (--look=ma), on the open ground south of the river village: torches (and in the crystals' hues), a torch and a bottle as
## they leave the hand, what heals (one drink, a place that heals), a taunt, the light of the talents, the pilgrim's lamp, the leaves in the wind.
## OUT/<class>_<ma | was>[_night]_<what>_<n>.png
const FIELD: Vector2i = Vector2i(60, 74)
var _main: Main
var _look: String
var _at: Vector2
var _right: Vector2
var _down: Vector2


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	_look = "%s_%s" % [p.class_id(), "ma" if MapCam.now.dotted else "was"]
	if "--time=night" in OS.get_cmdline_user_args() or "--time=night" in OS.get_cmdline_args():
		_look += "_night"
	_right = MapCam.now.on_map(Vector2.RIGHT)
	_down = MapCam.now.on_map(Vector2.DOWN)
	_at = Arena.spawn_feet(FIELD)
	print("EVENSONG_FILM %s stands %s, tall %s" % [p.class_id(), Arena.terrain_can_stand(p.data, _at), p.character.tall != null])
	p.teleport(_at)
	await _wait(260)
	var a: Arena = _main.arena_here()
	var w: GameWorld = _main.current_world()
	var cells: Array[Vector2i] = []
	for i: int in 4:
		var c: Vector2i = Aim.cell_of(_at + _right * (-90.0 + 60.0 * i) - _down * 44.0)
		cells.append(c)
		w.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TORCH)
		w.fixtures.update_cell(c)
	await _wait(10)
	for i: int in 3:
		var item: StringName = CrystalLight.COLOURS.keys()[i]
		w.fixtures._colour_flame(cells[i + 1], item)
	for k: int in 4:
		await _shot("torch_%d" % k)
		await _wait(7)
	if p.class_id() == "paladin":
		p.start_action(RigData.Anim.MAGIC, &"taunt")
		p.action_skill = Skills.TAUNT
		p.action_skill_slot = Skills.Slot.IDENTITY
		for t: int in 48:
			await physics_frame
			_step(_down)
			if t % 3 == 0:
				await _shot("taunt_%02d" % t)
		await _wait(30)
	# A torch and a bottle, out of the picture, to its right and up it.
	for i: int in 3:
		var way: Vector2 = [_down, _right, -_down][i]
		_step(way)
		await _wait(20)
		for torch: bool in [true, false] as Array[bool]:
			var to: Vector2 = _at + way * 80.0
			p.start_action(RigData.Anim.THROW, TorchThrow.TORCH if torch else &"potion_healing")
			p.action_skill = &"-"  # nothing of the rules: only his arm
			var flies: int = Player.impact_tick_of(p.action_item, RigData.Anim.THROW)
			for t: int in flies + 26:
				await physics_frame
				p.action_tick = t
				if t == flies:
					if torch:
						var from: Vector2 = Combat.body_point(p.sim_position)
						_main.torch_out = TorchThrow.Flight.new(w, from, Aim.cell_of(to), 0, CombatView.thrown_aside(p, from))
					else:
						a.throw_potion(p, &"potion_healing", 0, to)
				if t >= flies and (t - flies) % 4 == 0:
					await _shot("%s_%d_%02d" % ["stick" if torch else "bottle", i, t - flies])
			p.action_anim = -1
			p.action_skill = &""
			p.action_tick = 0
			await _wait(50)
			if _main.torch_out != null:
				_main.torch_out.gone()
				_main.torch_out = null
	_step(_down)
	View3D.live.debris.mend(p.position, 12)
	for k: int in 8:
		await _wait(7)
		await _shot("mend_%d" % k)
	a.add_zone(Arena.ZoneKind.MIST, _at + _right * 60.0, 40.0, 300, 60, 1, p.get_instance_id())
	for k: int in 3:
		await _wait(40)
		await _shot("mist_%d" % k)
	View3D.live.debris.shards(_at + _right * 40.0, 12.0, _right, true)
	for k: int in 4:
		await _wait(4)
		await _shot("shards_%d" % k)
	var pilgrim: PilgrimView = PilgrimView.new()
	w.entities.add_child(pilgrim)
	var s: Villagers.Spot = Villagers.Spot.new()
	s.outdoors = true
	s.shown = 1.0
	for way: int in 4:
		s.pos = _at - _right * 40.0
		s.facing = way as RigData.Dir
		pilgrim.show_spot(s, Vector2.ZERO)
		await _wait(12)
		await _shot("pilgrim_%d" % way)
	print("EVENSONG_FILM done")
	quit()


func _step(way: Vector2) -> void:
	_main.player.tick_controls(Vector2i.ZERO, _main.player.sim_position + way * 60.0, true, false, false, 1.0 / 60.0, false)


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	var im: Image = root.get_texture().get_image()
	im.get_region(Rect2i(460, 140, 1000, 760)).save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
