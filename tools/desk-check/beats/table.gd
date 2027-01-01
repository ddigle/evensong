extends SceneTree
## --look=ma, no window needed (--headless --fixed-fps 60): each of a class's own blows, each of the eight ways, at a foe that stands: on which tick from the one the rules
## land it on each thing begins: its picture (the sheet's `lands`), the rules' harm, the band, the pose that holds, the foe that rocks, the spark, the shake, each
## sound (s:), the shot. Equal rows are told once; what a blow by hand has on another tick, or never, is told as LATE. Where the game has no figure of his class, a plain one.
const TALL: String = "res://tests/test_tall.gd"  # an exported game has no tests
const EVER: Array[String] = ["rule", "picture", "band", "holds", "rocks", "spark", "shake"]
var _main: Main
var _at: Vector2
var _t: int = 0
var _rows: Dictionary[String, PackedInt32Array] = {}  # what a blow did -> the ways
var _late: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	if View3D.live == null and DisplayServer.get_name() == "headless":  # a window has its own, a moment later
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
		print("BEAT no figure of its own: a plain one")
	_at = Arena.spawn_feet(Vector2i(60, 74))
	p.teleport(_at)
	await _wait(240)
	await _go_on()
	for row: String in _rows:
		print("BEAT %s %s | ways %s" % [p.class_id(), row, _rows[row]])
	print("BEAT done: %d late" % _late)
	quit()


func _go_on() -> void:
	var p: Player = _main.player
	var turns: Array = Config.WEAPON_STROKES.get(Config.CLASS_WEAPONS[p.class_id()], [&"only"])
	var n: int = turns.size()
	for way: int in 8:
		for k: int in n:
			await _blow(way)
		await _wait(160)


func _way(way: int) -> Vector2:
	return MapCam.now.on_map(Vector2.from_angle(way * PI / 4.0))


func _blow(way: int) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[Config.MAP_SURFACE]
	p.teleport(_at)
	var melee: bool = Combat.attack_of(p, p.inventory.selected_stack().id).kind == Combat.Kind.MELEE
	var h: HereticSim = a.spawn_heretic(_at + _way(way) * (18.0 if melee else 40.0), HereticSim.KNIFE)
	h.hp = 4000
	h.stun_ticks = 600
	for t: int in 20:
		_step(way, false)
		await _tick()
	var first: Dictionary[String, int] = {}
	var sounds: Dictionary[StringName, int] = Sfx._live.played.duplicate()
	var shots: int = a.shots.size()
	var trauma: float = _main.camera.trauma
	var frame_was: int = -1
	var frames: PackedInt32Array = []
	var land: int = -1
	var move: StringName = &""
	var bits: int = Feel._live.get_child_count()
	for t: int in 50:
		_step(way, t == 0)
		await _tick()
		if t == 0:
			land = p.landing_tick()
			move = p.character.tall.seen_move() if p.character.tall != null else &""
		if p.action_anim < 0:
			break
		var at: int = p.action_tick - land
		var f: int = p.character.tall._shown
		frames.append(f)
		var m: TallSheet.Move = p.character.tall.sheet.moves[p.character.tall.seen_move()]
		var in_it: int = m.lands[p.character.tall._row] if p.character.tall._row < m.lands.size() else -1
		if f == in_it:
			_note(first, "picture", at)
		if h.hp < 4000:
			_note(first, "rule", at)
		if p.swing_arc.visible:
			_note(first, "band", at)
		for ev: StringName in Sfx._live.played:
			if Sfx._live.played[ev] > sounds.get(ev, 0):
				_note(first, "s:" + ev, at)
		if a.shots.size() > shots:
			_note(first, "shot", at)
		if _main.camera.trauma > trauma + 0.001:
			_note(first, "shake", at)
		trauma = _main.camera.trauma
		if p._hold_to >= 0:
			_note(first, "holds", at)
		if Feel._live.get_child_count() > bits:
			_note(first, "spark", at)
		var view: Heretic = _seen(h.id)
		if view != null and view._rocks_left > 0:
			_note(first, "rocks", at)
	var keys: Array = first.keys()
	keys.sort()
	var line: PackedStringArray = []
	for k: String in keys:
		line.append("%s %d" % [k, first[k]])
		if melee and first[k] != 0:
			_late += 1
			print("LATE %s %s way %d: %s %d" % [p.class_id(), move, way, k, first[k]])
	for k: String in EVER if melee else [] as Array[String]:
		if not first.has(k) and (k != "picture" or move != TallSheet.IDLE):  # a plain figure has no blow of its own
			_late += 1
			print("LATE %s %s way %d: %s never" % [p.class_id(), move, way, k])
	var row: String = "%s: %s | pictures %s" % [move, ", ".join(line), "".join(Array(frames).map(func(v: int) -> String: return str(v)))]
	if not _rows.has(row):
		_rows[row] = []
	_rows[row].append(way)
	a.heretics.clear()
	await _wait(3)


func _note(first: Dictionary[String, int], what: String, at: int) -> void:
	if not first.has(what):
		first[what] = at


func _seen(id: int) -> Heretic:
	for n: Node in _main.find_children("*", "Heretic", true, false):
		if (n as Heretic).sim_id == id:
			return n as Heretic
	return null


func _step(way: int, uses: bool) -> void:
	var p: Player = _main.player
	p.tick_controls(Vector2i.ZERO, p.sim_position + _way(way) * 60.0, true, uses, false, 1.0 / 60.0, false, false, false, -1)


func _tick() -> void:
	_t += 1
	Sfx._live.clock_ms = _t * 17
	await physics_frame


func _wait(n: int) -> void:
	for i: int in n:
		await _tick()
