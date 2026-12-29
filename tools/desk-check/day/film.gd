extends SceneTree
## Not pictures but a list: one whole day of a lone player in the village, from its first light to the next morning, at the game's own speed (a day: 15
## minutes), and every speech bubble, note and line of the HUD as it comes and goes. Without a window too. What it looks for: two who speak at once, a note
## pushed out before its time, three notes at once, the same words twice, a bubble cut short, two days that do not agree. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=0 --test-altar-tier=2 --test-no-spawns --test-no-creatures
## Without the tier the farmer lives there alone. --time: the tick since the world began, so its day too (day 23 begins at 22 * 54000). The player walks as fast as one does and puts what he was asked for
## into his bag piece by piece out in the field; he lights the pilgrim's road on a day one is due, and goes round with the dance.
## Fast, a day in a minute: godot --headless --fixed-fps 60 --script ... (what comes and in which order holds, how long a note stays does not: it goes by the
## real clock). DAYMEM lines: the memory every MEM_TICKS.
## Lines: DAY <day> <tick> <hour> ..., at the end DAYSUM ...; with a window a picture as something is found: OUT/day_<day>_<tick>_<what>.png

const STEP: float = Config.WALK_SPEED / Config.NET_TICK_RATE
## How long he reads before he goes on, and how long one piece of a thing takes him (ticks).
const READS: int = 150
const PIECE: int = 100
const MEM_TICKS: int = 5000


class Line:
	extends RefCounted
	var text: String = ""
	var from: int = 0
	var until: int = 0  # msec, as the HUD has it

var main: Main
var out: String = ""
var blind: bool = true
var first: int = 1
var last_tick: int = 0  # since the world began
var notes: Array[Line] = []
var bubbles: Dictionary[String, Line] = {}
var lefts: Dictionary[String, float] = {}
var pairs: Dictionary[String, int] = {}  # who speak at once -> since
var prompt: String = ""
var step: String = ""
var refused: String = ""
var crowd: int = 0
var said: Dictionary[String, int] = {}  # day and words -> how often
var sums: PackedStringArray = []
var apart: int = -1
var pressed: int = -100
var mem_at: int = -1
var quiet: bool = false  # DAY_QUIET=1: only the course and the memory


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _now() -> int:
	return (main.world_progress().day - 1) * DayClock.cycle() + main.day_clock.ticks


func _log(what: String) -> void:
	print("DAY %d %05d %s %s" % [main.world_progress().day, main.day_clock.ticks, DayClock.PHASE_NAMES[main.day_clock.phase()], what])


func _found(what: String, shot: String) -> void:
	_log("FOUND " + what)
	sums.append("%d %05d %s" % [main.world_progress().day, main.day_clock.ticks, what])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/day_%02d_%05d_%s.png" % [out, main.world_progress().day, main.day_clock.ticks, shot])


func _count(text: String, kind: String) -> void:
	var key: String = "%d|%s|%s" % [main.world_progress().day, kind, text]
	said[key] = said.get(key, 0) + 1
	if said[key] == 2:
		_found("TWICE today, %s: %s" % [kind, text], "twice")


## One tick, and what is on the screen after it.
func _tick() -> void:
	await physics_frame
	last_tick = _now()
	if last_tick / MEM_TICKS != mem_at:
		mem_at = last_tick / MEM_TICKS
		print("DAYMEM %d %05d static=%.2f MB objects=%d nodes=%d orphans=%d resources=%d" % [main.world_progress().day, main.day_clock.ticks,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	if quiet:
		return
	_look_notes()
	_look_bubbles()
	var p: String = " ".join(main.hud.prompt)
	if p != prompt:
		prompt = p
		_log("prompt %s" % (p if not p.is_empty() else "-"))
	var s: String = " ".join(main.hud.next_step) if main.hud.next_step_shown() else ""
	if s != step:
		step = s
		_log("goal %s" % (s if not s.is_empty() else "-"))
	var r: String = main.hud.refused_now()
	if r != refused:
		refused = r
		if not r.is_empty():
			_log("refused %s" % r)
	if main.visit != null and main.visit.today != main.world_progress().day:
		if apart < 0:
			apart = last_tick
	elif apart >= 0:
		_log("days apart for %d ticks" % (last_tick - apart))
		apart = -1


func _look_notes() -> void:
	var texts: PackedStringArray = main.hud._note_texts
	var untils: PackedInt64Array = main.hud._note_until
	var now: int = Time.get_ticks_msec()
	var still: Array[Line] = []
	var taken: Array[int] = []
	for l: Line in notes:
		var at: int = -1
		for i: int in texts.size():
			if not taken.has(i) and texts[i] == l.text and untils[i] == l.until:
				at = i
				break
		if at >= 0:
			taken.append(at)
			still.append(l)
		elif l.until - now > 100:
			var again: bool = false
			for i: int in texts.size():
				again = again or not taken.has(i) and texts[i].get_slice(" · ", 0) == l.text.get_slice(" · ", 0)
			if again:
				_log("note counted on: %s" % l.text)
			else:
				_found("PUSHED OUT %.1f s before its time, after %.1f s: %s" % [(l.until - now) / 1000.0, (last_tick - l.from) / 60.0, l.text], "pushed")
		else:
			_log("note gone after %.1f s: %s" % [(last_tick - l.from) / 60.0, l.text])
	notes = still
	for i: int in range(texts.size() - 1, -1, -1):  # the oldest first
		if taken.has(i):
			continue
		var l: Line = Line.new()
		l.text = texts[i]
		l.until = untils[i]
		l.from = last_tick
		notes.append(l)
		_log("note (%d up) %s" % [texts.size(), l.text])
		_count(l.text, "note")
	var many: int = texts.size() if texts.size() >= 3 else 0
	if many > crowd:
		_found("%d NOTES at once: %s" % [many, " / ".join(texts)], "notes")
	crowd = many


## Everyone who speaks or may: name -> figure.
func _speakers() -> Dictionary[String, VillagerView]:
	var all: Dictionary[String, VillagerView] = {}
	if main.folk != null:
		for v: VillagerView in main.folk.views:
			if is_instance_valid(v):
				all[String(v.id)] = v
	if is_instance_valid(main.pilgrim.view):
		all["pilgrim"] = main.pilgrim.view
	return all


func _look_bubbles() -> void:
	var all: Dictionary[String, VillagerView] = _speakers()
	for who: String in bubbles.keys():
		if not all.has(who) or not all[who].bubble.talking():
			if lefts[who] > 0.1:
				_found("CUT %.1f s before its time: %s: %s" % [lefts[who], who, bubbles[who].text], "cut")
			bubbles.erase(who)
	for who: String in all:
		var b: SpeechBubble = all[who].bubble
		if not b.talking():
			continue
		var text: String = " ".join(b.lines)
		if not bubbles.has(who) or bubbles[who].text != text or b.left > lefts[who]:
			if bubbles.has(who) and lefts[who] > 0.1:
				var how: String = "by his own F" if last_tick - pressed <= 3 else "BY ITSELF"
				_found("REPLACED " + how + " %.1f s before its time: %s: %s -> %s" % [lefts[who], who, bubbles[who].text, text], "replaced")
			var l: Line = Line.new()
			l.text = text
			l.from = last_tick
			bubbles[who] = l
			var far: float = all[who].position.distance_to(main.player.sim_position)
			_log("says %s (%.1f s, %d px off): %s" % [who, b.left, roundi(far), text])
			_count("%s: %s" % [who, text], "word")
		lefts[who] = b.left
	var now: Dictionary[String, int] = {}
	var names: Array[String] = []
	names.assign(bubbles.keys())
	names.sort()
	for i: int in names.size():
		for j: int in range(i + 1, names.size()):
			var key: String = names[i] + " + " + names[j]
			now[key] = pairs.get(key, last_tick)
			if not pairs.has(key):
				_found("TWO SPEAK, laid over by %s: %s [%s] [%s]" % [_over(all[names[i]], all[names[j]]), key, bubbles[names[i]].text, bubbles[names[j]].text], "two")
	for key: String in pairs:
		if not now.has(key):
			_log("two spoke for %.1f s: %s" % [(last_tick - pairs[key]) / 60.0, key])
	pairs = now


## About how much of one bubble lies on the other as the 3D view shows them (px; without a window it is only near).
func _over(a: VillagerView, b: VillagerView) -> String:
	var ra: Rect2i = _rect(a)
	var rb: Rect2i = _rect(b)
	var r: Rect2i = ra.intersection(rb)
	return "%dx%d of %dx%d" % [r.size.x, r.size.y, mini(ra.size.x, rb.size.x), mini(ra.size.y, rb.size.y)] if r.has_area() else "nothing"


func _rect(v: VillagerView) -> Rect2i:
	var off: Vector2 = v.position - main.player.sim_position
	var head: Vector2i = Vector2i(Vector2(240.0 + off.x, 150.0 + off.y / MapCam.LAND.per_px() + VillagerView.TOP_Y))
	return SpeechBubble.box(SpeechBubble.size_of(v.bubble.lines), head, Rect2i(Vector2i.ZERO, Config.VIEW_SIZE))


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await _tick()


func _wait_for(tick: int) -> void:
	while _now() < tick:
		await _tick()


## He walks to `to` (world px) by open ground, or until `done`.
func _walk(to: Vector2, done: Callable = func() -> bool: return false) -> void:
	for p: Vector2 in _way(main.player.sim_position, to):
		while main.player.sim_position.distance_to(p) > 0.01:
			if done.call():
				return
			var at: Vector2 = main.player.sim_position
			main.player.aim_sector = Aim.sector(p - at, main.player.aim_sector)
			main.player.teleport(at.move_toward(p, STEP))
			main.camera.follow()
			await _tick()


func _way(from: Vector2, to: Vector2) -> PackedVector2Array:
	var d: WorldData = main.world.data
	var grid: AStarGrid2D = AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, d.size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var blocked: PackedByteArray = d.blocked_grid()
	for i: int in blocked.size():
		var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		if blocked[i] != 0 and not Movement.can_stand(d, Villagers.feet(c)):
			grid.set_point_solid(c)
	var a: Vector2i = Aim.feet_cell(from)
	grid.set_point_solid(a, false)
	var way: PackedVector2Array = []
	for c: Vector2i in grid.get_id_path(a, Aim.feet_cell(to), true).slice(1):
		way.append(Villagers.feet(c))
	return way


## He goes up to villager `id`, wherever it walks: whether he got there.
func _go_to(id: StringName) -> bool:
	var v: VillagerView = _speakers().get(String(id))
	for i: int in 12:
		if v == null or not v.visible:
			_log("he does not find %s" % id)
			return false
		if v.position.distance_to(main.player.sim_position) <= Config.VILLAGER_TALK_PX - 4.0:
			main.player.aim_sector = Aim.sector(v.position - main.player.sim_position, main.player.aim_sector)
			return true
		await _walk(v.position, func() -> bool: return v.position.distance_to(main.player.sim_position) <= Config.VILLAGER_TALK_PX - 6.0)
	return false


func _talk(id: StringName, why: String) -> void:
	if await _go_to(id):
		await _wait(20)  # he presses F
		_log("F at %s: %s" % [id, why])
		pressed = last_tick
		main.talk_to(id)
		await _wait(READS)


## Out of doors now, the nearest first.
func _out() -> Array[StringName]:
	var ids: Array[StringName] = []
	for v: VillagerView in main.folk.views:
		if v.visible:
			ids.append(v.id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return _far(a) < _far(b))
	return ids


func _far(id: StringName) -> float:
	return _speakers()[String(id)].position.distance_to(main.player.sim_position)


func _go() -> void:
	out = OS.get_environment("OUT")
	quiet = not OS.get_environment("DAY_QUIET").is_empty()
	blind = DisplayServer.get_name() == "headless" or out.is_empty()
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	main = current_scene
	first = maxi(CliOptions.current().time_start, 0) / DayClock.cycle() + 1
	main.player.local_input = false
	var p: WorldProgress = main.world_progress()
	if first > 1:  # the dawn before: its morning's words too
		p.day = first - 1
		main.world_ticks = (first - 1) * DayClock.cycle()
		main.day_clock.set_ticks(DayClock.cycle() - 5 * 60)
	else:
		main.day_clock.set_ticks(0)
	while main.folk == null:
		await physics_frame
	await _course()
	for i: String in sums:
		print("DAYSUM %s" % i)
	for key: String in said:
		if said[key] > 1:
			print("DAYSUM said %d times: %s" % [said[key], key])
	quit()


func _course() -> void:
	var day: int = (first - 1) * DayClock.cycle()
	var d: WorldData = main.world.data
	var altar: Vector2 = d.altar_center_px()
	var home: Vector2 = altar + Vector2(0.0, 4.5 * Config.TILE)
	await _wait_for(day + 60)
	await _walk(home)
	_log("COURSE the round of the morning: who is out is asked")
	await _wait_for(day + Config.VILLAGER_STAGGER_TICKS * 4)
	var asked: Array[StringName] = []
	while asked.size() < 4 and _now() < day + 12000:
		var next: Array[StringName] = _out().filter(func(id: StringName) -> bool: return not asked.has(id))
		if next.is_empty():
			await _wait(60)
			continue
		asked.append(next[0])
		await _talk(next[0], "asks")
	_log("COURSE out in the field: what they asked for")
	var field: Vector2 = altar + Vector2(0.0, WorldProgress.radius_px(d) + 5.0 * Config.TILE)
	await _walk(field)
	for id: StringName in asked:
		var r: VillagerTalk.Request = main.visit.open_request(id, main.world_progress())
		while r != null and VillagerTalk.held(main.player.inventory, r.item) < r.count:
			_log("picks up %s" % r.item)
			if main.player.inventory.add(r.item, 1, ItemDB.Grade.COMMON if String(r.item).begins_with("potion") else ItemDB.Grade.NONE) > 0:
				_log("the bag is full")
				break
			await _wait(PIECE)
	_log("COURSE back, and handed over")
	await _walk(home)
	for id: StringName in asked:
		await _talk(id, "hands over")
	for id: StringName in asked:
		await _talk(id, "talks again")
	_log("COURSE the garden")
	await _garden()
	if PilgrimRoad.comes(first):
		_log("COURSE the pilgrim's road")
		await _light_road()
	_log("COURSE about the village till the dusk")
	while _now() < day + Feast.TOLD_AT - 300:
		for id: StringName in _out():
			if _now() < day + Feast.TOLD_AT - 300:
				await _go_to(id)
				await _wait(120)
		await _walk(home)
		await _wait(600)
	_log("COURSE the evening")
	await _walk(home)
	await _wait_for(day + Feast.TOLD_AT + 1200)
	for id: StringName in _out():
		await _talk(id, "good evening")
	await _wait_for(day + Feast.TURNS_FROM + 60)
	if main.feast:
		await _dance(day, altar)
	_log("COURSE by the altar through the night")
	await _walk(home)
	while _now() < day + Pilgrim.LEAVES - 600:
		if is_instance_valid(main.pilgrim.view):
			var v: VillagerView = main.pilgrim.view
			await _walk(v.position, func() -> bool: return not is_instance_valid(v) or v.position.distance_to(main.player.sim_position) < 30.0)
			if not main.pilgrim.view == null and not _out().is_empty() and _now() < day + Config.DAY_TICKS + Config.VILLAGER_HOME_TICKS:
				await _talk(_out()[0], "with the pilgrim there")
			await _wait(600)
			await _walk(home + Vector2(0.0, 100.0))
			await _wait(300)
		await _walk(home)
		await _wait(300)
	_log("COURSE the dawn and the next morning")
	await _wait_for(day + DayClock.cycle() + Config.VILLAGER_STAGGER_TICKS)
	while _now() < day + DayClock.cycle() + 9000:
		for id: StringName in _out():
			await _go_to(id)
			await _wait(200)
		await _wait(60)


## Along the garden's beds: some dry, some he waters.
func _garden() -> void:
	var d: WorldData = main.world.data
	var kind: Village.Kind = Village.kind_of(d)
	var farm: Farm = main.farms[Config.MAP_SURFACE]
	var n: int = 0
	for off: Vector2i in Village.layout(kind).soil:
		var c: Vector2i = off + Village.origin_for(d.size, kind)
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE if n % 4 == 3 else 1).value()))
		farm.sync_cell(c)
		n += 1
	n = 0
	for off: Vector2i in Village.layout(kind).soil:
		var c: Vector2i = off + Village.origin_for(d.size, kind)
		var by: Vector2i = c + Vector2i.LEFT
		if not Movement.can_stand(d, Villagers.feet(by)) or n >= 8:
			continue
		await _walk(Villagers.feet(by))
		main.player.aim_sector = Aim.Sector.EAST
		await _wait(60)
		for e: EditLog.WorldEdit in farm.water(Arena.spawn_feet(by), c).edits:
			main.world.apply_edit(e)
		await _wait(60)
		n += 1


func _light_road() -> void:
	var d: WorldData = main.world.data
	for p: PilgrimRoad.Post in PilgrimRoad.wanted(PilgrimRoad.posts(d)):
		var c: Vector2i = PilgrimRoad.spot(d, p)
		if c.x < 0:
			continue
		await _walk(Villagers.feet(c) + Vector2(0.0, 1.5 * Config.TILE))
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN))
		await _wait(60)


func _dance(day: int, altar: Vector2) -> void:
	_log("COURSE in the dance")
	while _now() < day + Feast.UNTIL - 1200:
		var way: Vector2i = DanceAlong.steer(main.day_clock.ticks, main.player.sim_position, altar)
		if way != Vector2i.ZERO:
			main.player.teleport(main.player.sim_position + Vector2(way).normalized() * STEP)
		await _tick()
		if posmod(main.day_clock.ticks - Feast.TURNS_FROM, Feast.TURN_TICKS) == Feast.round_ticks() + 40:  # in the rest, he talks to who stands by him
			var who: StringName = main.folk.near(main.player.sim_position)
			if not who.is_empty():
				_log("F at %s: in the dance" % who)
				pressed = last_tick
				main.talk_to(who)
