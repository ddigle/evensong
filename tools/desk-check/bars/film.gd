extends SceneTree
## Whose is which bar? Four packs, each foe hurt, come at the player by their own rules. Every STEP ticks it is counted where the bars lie, and at SHOTS the world
## stands still for three pictures of one moment: 0 as it was (#570: under the feet only within 14 px), 1 with the reach reckoned by the camera, 2 with the rows
## too: as it is. The last digit of --shot-name= is the place (CELLS; on the old map beside the start), so that a line ends in time.
## Pictures: OUT/<name>_<place>_<pack>_<ticks>_<way>.png. Words: OUT/<name>.txt: SUM <what>_<way> <how many>, and who stood where in each picture.
const CELLS: Array[Vector2i] = [Vector2i(60, 74), Vector2i(94, 34), Vector2i(74, 32)]
const PACKS: Array[Array] = [[&"knife", &"knife", &"flagellant", &"crossbow", &"priest"], [&"knife", &"knife", &"knife", &"knife"],
	[&"hound", &"hound", &"hound", &"knife"], [&"knife", &"flagellant", &"flagellant", &"knife", &"firebomb", &"knife"]]
const LEFT: Array[float] = [0.9, 0.35, 0.6, 0.75, 0.2, 0.5]
const STEP: int = 5
const SHOTS: Array[int] = [90, 170, 250, 320]
var _main: Main
var _tag: String = ""
var _log: FileAccess
var _sum: Dictionary[String, int] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	Main.ready_kit(p)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	SkillAim.on = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-name="):
			_tag = arg.get_slice("=", 1)
	_log = FileAccess.open("%s/%s.txt" % [OS.get_environment("OUT"), _tag], FileAccess.WRITE)
	for i: int in 200:
		await physics_frame
	var a: Arena = _main.arenas[_main.current_map]
	var data: WorldData = _main.worlds[_main.current_map].data
	var home: Vector2 = p.position
	for k: int in CELLS.size():
		if _tag.right(1).is_valid_int() and k != _tag.right(1).to_int():
			continue
		var at: Vector2 = Arena.spawn_feet(CELLS[k]) if _tag.begins_with("new") else home + Vector2(-260.0 + 130.0 * k, 260.0)
		if _tag.begins_with("cave"):
			at = home + Vector2(-30.0 + 30.0 * k, 20.0)
		if not Arena.terrain_can_stand(data, at):
			_log.store_line("NO STAND %d" % k)
			continue
		for pack: int in PACKS.size():
			a.heretics.clear()
			p.vitals.reset()
			p.teleport(at)
			_main.camera.follow()
			for i: int in 40:
				await physics_frame
			var foes: Array[HereticSim] = []
			for i: int in PACKS[pack].size():
				var kind: StringName = PACKS[pack][i]
				var h: HereticSim = a.spawn_heretic(at + Vector2(80.0, 0.0).rotated(TAU * i / PACKS[pack].size() + 0.9 + k) * Vector2(1.0, 0.8), kind)
				h.hp = maxi(int(h.hp * LEFT[i]), 1)
				if i == 1:
					h.slow_pct = 10    # a mark over one of them
					h.slow_ticks = 9999
				foes.append(h)
			for t: int in 330:
				p.vitals.reset()
				p.test_aim = Vector2(40, 0).rotated(t * 0.03)
				await physics_frame
				if t >= 40 and t % STEP == 0:
					await RenderingServer.frame_post_draw
					_count(p)
				if t in SHOTS:
					await _three(p, "%s_%d_%d_%d" % [_tag, k, pack, t])
	for key: String in _sum:
		_log.store_line("SUM %s %d" % [key, _sum[key]])
	_log.close()
	quit()


func _foes() -> Array[Cards3D.Card]:
	return View3D.live.cards._barred


## The bar's y over its foe's feet by way 0 or 1.
func _y(c: Cards3D.Card, way: int) -> float:
	var h: Heretic = c.node
	if way == 0:
		var off: Vector2 = c.at - View3D.live.cards.hero_at
		return 6.0 if absf(off.x) < 14.0 and off.y > -1.0 and off.y < 14.0 else float(h.bar_y())
	return (c.at - View3D.live.cards.up_of(c.at)).y + Cards3D.LOW_BAR_Y - c.loft_at.y if c.low else float(h.bar_y())


func _count(p: Player) -> void:
	var cards: Cards3D = View3D.live.cards
	var me: Vector2 = cards.hero_at - cards.up_of(cards.hero_at, 0.0)
	for way: int in 3:
		var bars: Array[Rect2] = []
		var feet: Array[Vector2] = []
		for c: Cards3D.Card in _foes():
			var y: float = _y(c, way)
			if way == 2:
				y = (c.node as Heretic).bar.position.y - (c.node as Heretic).bar_up
			bars.append(Rect2(c.loft_at + Vector2(-8, y - 1), Vector2(16, 4)))
			feet.append(c.at - cards.up_of(c.at, 0.0))
		for i: int in bars.size():
			_add("bars", way, true)
			_add("on_me", way, bars[i].intersection(Rect2(me + Vector2(-8, -25), Vector2(16, 18))).get_area() > 20.0)
			var on: bool = false
			var same: bool = false
			for j: int in bars.size():
				if j == i:
					continue
				same = same or bars[i].intersection(bars[j]).get_area() > 16.0
				var body: Rect2 = Rect2(feet[j] + Vector2(-7, -21), Vector2(14, 21))
				on = on or bars[i].intersection(body).get_area() > 28.0
			_add("on_another", way, on)
			_add("on_a_bar", way, same)


func _add(what: String, way: int, yes: bool) -> void:
	var key: String = "%s_%d" % [what, way]
	_sum[key] = _sum.get(key, 0) + int(yes)


func _three(p: Player, name: String) -> void:
	View3D.held = true
	View3D.live.set_process(false)
	_main.set_physics_process(false)
	Engine.time_scale = 0.0
	var had: Array[float] = []
	for c: Cards3D.Card in _foes():
		had.append((c.node as Heretic).bar.position.y)
		_log.store_line("FOE %s %s off=%s low=%s drawn=%d" % [name, (c.node as Heretic).kind, (c.at - View3D.live.cards.hero_at).round(), c.low, int((c.node as Heretic).bar.position.y)])
	for way: int in [2, 1, 0] as Array[int]:
		if way < 2:
			for c: Cards3D.Card in _foes():
				(c.node as Heretic).bar.position.y = _y(c, way)
				RenderingServer.canvas_item_set_transform(c.loft, Transform2D(0.0, c.loft_at))
		for i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [OS.get_environment("OUT"), name, way])
	for i: int in had.size():
		(_foes()[i].node as Heretic).bar.position.y = had[i]
	View3D.held = false
	View3D.live.set_process(true)
	_main.set_physics_process(true)
	Engine.time_scale = 1.0
