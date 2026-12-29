extends SceneTree
## Films the class's choice skills (key 3) in the running game, on foes that stand round their place, and prints how long the frames took. For list.txt:
##   script|film.gd|--class=paladin --test-choice --test-no-spawns --test-no-creatures --weather=clear
## The foes stand still and are about to strike when it comes down, so the blow shows what it does to them.
## What it finds (the FILM lines, the errors) goes to OUT/film_<class>.txt too: the runner's own log is one for all the lines of this script, and it
## starts four at once, so frame times are only good from a list with one line in it.
## Pictures: OUT/<skill>_<turn>_<ticks since the cast>.png. The turn "first" has a skill's first use in it (its stall, if any), "dark" the light
## that goes down before the blow. They are kept in memory and written when the turn is over, and the frame after each is not counted.

## Ticks after its last blow, when a picture is taken too.
const AFTER: PackedInt32Array = [4, 10, 22, 45, 70]
const TURNS: PackedStringArray = ["first", "day", "night"]
## Only the sword takes the light away.
const DARK: PackedStringArray = ["dark", "night_dark"]
## Those that run in a line are filmed going up the picture too.
const UP: PackedStringArray = ["up"]
## The key held down first (SkillAim), its place on the ground filmed: OUT/<skill>_aim_held.png.
const AIM: PackedStringArray = ["aim", "aim_up"]
## The open ground a turn needs, in tiles round the caster's.
const EAST_ROOM: Rect2i = Rect2i(-2, -4, 13, 9)
const NORTH_ROOM: Rect2i = Rect2i(-4, -10, 9, 13)

## Writes the engine's errors down with the FILM lines.
class Errors:
	extends Logger
	var film: Object

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script: Array[ScriptBacktrace]) -> void:
		var kind: String = "WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR"
		film.call_deferred(&"_say", "%s %s %s (%s:%d %s)" % [kind, code, rationale, file, line, function], false)

## Only the rocks are looked at with a wall behind the foes too (Config.WALL_HIT_*): last, the wall stays.
const WALLED: PackedStringArray = ["wall"]

var _main: Main
var _log: FileAccess
var _errors: Errors = Errors.new()


func _initialize() -> void:
	_errors.film = self
	OS.add_logger(_errors)
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run: does the key work
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	if not blind:
		_log = FileAccess.open("%s/film_%s.txt" % [OS.get_environment("OUT"), _main.player.class_id()], FileAccess.WRITE)
	for line: String in _early:
		_write(line)
	for i: int in 200:
		await process_frame
	await _go_to(EAST_ROOM)
	for skill: StringName in Skills.choices(_main.player.class_id()):
		for name: String in TURNS + PackedStringArray([AIM[0]]) + (DARK if skill == Skills.JUDGEMENT else PackedStringArray()):
			await _turn(skill, name)
	await _go_to(NORTH_ROOM)
	for skill: StringName in Skills.choices(_main.player.class_id()):
		if Skills.num_f(skill, "reach_px") > 0.0:
			for name: String in UP + PackedStringArray([AIM[1]]):
				await _turn(skill, name)
	if Skills.choices(_main.player.class_id()).has(Skills.UPHEAVAL):
		await _go_to(EAST_ROOM)
		for name: String in WALLED:
			await _turn(Skills.UPHEAVAL, name)
	OS.remove_logger(_errors)
	quit()


func _go_to(room: Rect2i) -> void:
	_main.player.teleport(_meadow(_main.player.data, room))
	_main.camera.follow()
	for i: int in 60:
		await process_frame


## Lines said before the file was there.
var _early: PackedStringArray = []


func _say(line: String, out: bool = true) -> void:
	if out:
		print(line)
	if _main == null:
		_early.append(line)
	else:
		_write(line)


func _write(line: String) -> void:
	if _log != null:
		_log.store_line(line)
		_log.flush()


func _turn(skill: StringName, name: String) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	var points: bool = Skills.num_f(skill, "reach_px") <= 0.0
	var reach: float = 0.0 if not Skills.at_point(skill) and points else 36.0 if skill == Skills.ROSE_WINDOW else 80.0 if points else 96.0
	CliOptions.current().test_choice_dark = name.ends_with("dark")
	_main.day_clock.ticks = Config.DAY_TICKS + Config.NIGHT_TICKS / 2 if name.begins_with("night") else Config.DAY_TICKS / 2
	p.skills.choice = skill
	var up: bool = name.ends_with("up")
	var to: Vector2 = p.sim_position + (Vector2(0, -reach) if up else Vector2(reach, 0))
	p.test_aim = to - p.sim_position
	for off: Vector2 in ([Vector2(-20, -8), Vector2(18, 6), Vector2(2, 20), Vector2(4, -24), Vector2(50, 0)] if points \
			else [Vector2(-62, 2), Vector2(-40, -4), Vector2(-16, 4), Vector2(2, -2), Vector2(-30, 44)]) as Array[Vector2]:
		a.spawn_heretic(to + (Vector2(off.y, -off.x) if up else off), HereticSim.KNIFE)
	if WALLED.has(name):
		var x: int = floori((p.sim_position.x + 72.0) / Config.TILE)
		for y: int in range(-2, 2):
			_main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(x, Aim.cell_of(p.sim_position).y + y), Walls.pack(Walls.KIND_ROCK, 0)))
		for h: HereticSim in a.heretics:
			h.pos.x = minf(h.pos.x, x * Config.TILE - Config.FEET_HALF_WIDTH - 1.0)
	for i: int in 30:
		_hold(a)
		await process_frame
	p.skills.start_cooldown(Skills.Slot.CHOICE, 0)
	p.vitals.hp = 40 if skill == Skills.ROSE_WINDOW else p.vitals.hp  # he stands in its light
	if skill == Skills.STAR_RAIN:
		for h: HereticSim in a.heretics:
			a.casts.note(p.get_instance_id(), h)
	Input.action_press(&"skill_3")
	SkillAim.on = AIM.has(name)
	await physics_frame
	await physics_frame
	if SkillAim.on:
		for i: int in 20:
			_hold(a)
			await process_frame
		if not a.casts.list.is_empty() or p.aim.skill(p) != skill:
			_say("FILM %s_%s: not held" % [skill, name])
		if View3D.live != null:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s_held.png" % [OS.get_environment("OUT"), skill, name])
	Input.action_release(&"skill_3")
	await _film(a, "%s_%s" % [skill, name])
	SkillAim.on = false
	a.heretics.clear()
	p.vitals.hp = Config.PLAYER_HP_MAX
	while not a.casts.list.is_empty():
		await process_frame


func _film(a: Arena, name: String) -> void:
	var left: int = 0
	var ages: PackedInt32Array = []
	var hit: int = a.stats.get("cast_hits", 0)
	var broke: int = a.stats.get("bolt_bulwark", 0)
	var walled: int = a.stats.get("walled", 0)
	var last: int = Time.get_ticks_usec()
	var ms: PackedFloat32Array = []
	var shots: Dictionary[String, Image] = {}
	var taken: bool = false  # in the frame before
	var begun: bool = false
	var from: int = Engine.get_physics_frames()
	for i: int in 900:
		await process_frame
		var now: int = Time.get_ticks_usec()
		if not taken:
			ms.append((now - last) / 1000.0)
		taken = false
		last = now
		begun = begun or not a.casts.list.is_empty()
		if a.casts.list.is_empty() and (begun or Engine.get_physics_frames() > from + 60):
			break
		_hold(a)
		if ages.is_empty() and begun:
			ages = _ages(a.casts.list[0])
		if begun and a.casts.list[0].skill == Skills.BULWARK and a.casts.list[0].age % 40 == 30 and a.bolts.is_empty() and a.casts.list[0].done == 0:
			_shoot(a, a.casts.list[0].spots[0], [Vector2.LEFT, Vector2(0.6, 0.8)])
		elif begun and a.casts.list[0].cover_left() > 0 and a.casts.list[0].age % 40 == 30 and a.bolts.is_empty():
			_shoot(a, a.casts.list[0].spots[-1], [-a.casts.list[0].dir, a.casts.list[0].dir.orthogonal()])
		if left < ages.size() and not a.casts.list.is_empty() and a.casts.list[0].age >= ages[left]:
			var age: int = a.casts.list[0].age
			if View3D.live != null:
				await RenderingServer.frame_post_draw
				shots["%s/%s_%02d.png" % [OS.get_environment("OUT"), name, age]] = root.get_texture().get_image()
				taken = true
			while left < ages.size() and ages[left] <= age:
				left += 1
		if begun and left == ages.size():
			break
	for path: String in shots:
		shots[path].save_png(path)
	if not begun:
		_say("FILM %s: no cast" % name)
		return
	ms.sort()
	if ms.size() > 2:
		var hits: int = a.stats.get("cast_hits", 0)
		var broken: int = a.stats.get("bolt_bulwark", 0)
		var thrown: int = a.stats.get("walled", 0)
		_say("FILM %s hits=%d broken=%d walled=%d frames=%d max=%.1f ms second=%.1f ms mid=%.1f ms" % [name, hits - hit, broken - broke, thrown - walled, ms.size(), ms[-1], ms[-2], ms[ms.size() / 2]])


## When cast `c` is looked at: early, half way to a late blow, round its first blow and after its last.
static func _ages(c: ChoiceCasts.Cast) -> PackedInt32Array:
	var first: int = c.lands_at(0)
	var last: int = c.lands_at(c.spots.size() - 1)
	var out: PackedInt32Array = [mini(8, first)]
	for t: int in ([first / 2] if first > 60 else []) + [first - 1, first + 1, first + 4, first + 10]:
		if t > out[-1]:
			out.append(t)
	for t: int in AFTER:
		if last + t > out[-1]:
			out.append(last + t)
	if c.cover > 0:  # rocks that stand: whole, flashing (lit and not), sinking, the last of their dust
		for t: int in [c.cover - 32, c.cover - 25, c.cover + 12, c.cover + 44]:
			if last + t > out[-1]:
				out.append(last + t)
	return out


## Bolts that fly `ways` at the bulwark or a rock with feet at `spot`.
static func _shoot(a: Arena, spot: Vector2, ways: Array[Vector2]) -> void:
	for way: Vector2 in ways:
		var b: BossFight.Bolt = BossFight.Bolt.new()
		b.id = a.next_id
		a.next_id += 1
		b.origin = Combat.body_point(spot) - way * 110.0
		b.pos = b.origin
		b.dir = way
		b.speed = 200.0
		b.left = 90
		b.damage = 1
		a.bolts.append(b)


## Till the first blow the foes are kept on their spots with their arms raised.
func _hold(a: Arena) -> void:
	if not a.casts.list.is_empty() and a.casts.list[0].done > 0:
		return
	for h: HereticSim in a.heretics:
		h.state = HereticSim.State.ATTACK
		h.state_ticks = 6


## Ground out of the altar's light with `room` round it, where nothing stops the blow.
static func _meadow(d: WorldData, room: Rect2i) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				var c: Vector2i = mid + Vector2i(x, y)
				if _open(d, Rect2i(c + room.position, room.size)):
					return Arena.spawn_feet(c)
	return Arena.spawn_feet(mid)


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true
