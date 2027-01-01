class_name Bench
extends Node
## perf-1211: an in-game benchmark for a machine nobody can measure from here (the Surface, Windows on ARM64). `--bench=<scene>` puts that
## scene's test flags in front of the command line (expand, called by CliOptions.parse: flags given after it win), the Cli autoload adds
## this node, and the scene plays for a fixed number of physics ticks with its --bot script. Every frame and tick is timed; at the end a
## short report goes to stdout and to <saves folder>/bench/<scene>_<time>.txt, and the game quits (exit 0; 1 when the scene never started
## or the wall-clock limit cut it short). It never writes a save (CliOptions: --no-save, and --world / --character / --host / --join are
## errors with it). README "벤치마크".
##
##   --bench=<surface_night|dungeon1_boss|dungeon2_saint>   the scene (SCENES)
##   --bench-seconds=<1..MAX_SECONDS>                       measured game time (default DEFAULT_SECONDS)
##   --bench-warm=<0..MAX_SECONDS>                          warm-up game time before it (default the scene's WARM_TICKS)
##   --bench-parts                                          after it, the 3D picture's GPU time part by part (core/bench_parts.gd)
##   --bench-busy                                           the graphics card is given other work beside the game's (keep_busy)
##   --bench-max-fps=<0..MAX_FPS_LIMIT>                     the frame cap while it runs (default MAX_FPS; 0 = none, vsync only)
##
## Scene keeping, bench only (never in play), as the perf-1211 measurers' probes did so the numbers compare with theirs: the local player's
## HP back to full below REFILL_PCT, an awake boss pushed into phase 2 (BOSS_PHASE2_PCT) and held there (below BOSS_HOLD_LOW_PCT back up
## to BOSS_PHASE2_PCT), the saint's adds called again once they have all been dead ADDS_RECALL_TICKS. The game's print lines are off while
## it runs (a console print costs about 1 ms on this desktop's debug build: perf-1211 item [17]), so evensong.exe and the console wrapper
## measure the same.

const BUSY_SIZE: Vector2i = Vector2i(2048, 2048)
const BUSY: String = "shader_type canvas_item; void fragment() { vec2 p = UV * 9.0; for (int i = 0; i < 2800; i++) { p = sin(p.yx * 1.7 + TIME) + cos(p * 0.9); } COLOR = vec4(p, 0.5, 1.0); }"

const SCENES: PackedStringArray = ["surface_night", "dungeon1_boss", "dungeon2_saint"]
## The map each scene must be on when the window starts (the report says so when it is not).
const SCENE_MAPS: Dictionary[String, int] = {
	"surface_night": Config.MAP_SURFACE, "dungeon1_boss": Config.MAP_DUNGEON, "dungeon2_saint": Config.MAP_DUNGEON2,
}
## PROVISIONAL (perf-1211, no doc): one minute measured per scene (the measurers' windows were 30-60 s).
const DEFAULT_SECONDS: int = 60
const MAX_SECONDS: int = 600
## PROVISIONAL (perf-1211): warm-up ticks per scene, the fight under way and first-use pictures built: the surface measurer's 600; the
## first dungeon's bot waits 300 ticks and walks to the boss (it woke near tick 500-860 in the measurer's runs); the saint wakes at once.
const WARM_TICKS: Dictionary[String, int] = {"surface_night": 600, "dungeon1_boss": 900, "dungeon2_saint": 300}
## PROVISIONAL (perf-1211 target: the Surface at 60 fps): the frame cap while it runs (--bench-max-fps; Godot's own --max-fps is not seen
## by the game's scripts, OS.get_cmdline_args leaves the engine's flags out). A 120 Hz screen would otherwise draw twice per tick.
const MAX_FPS: int = 60
const MAX_FPS_LIMIT: int = 1000
## PROVISIONAL: a frame longer than this missed 60 fps (16.7 ms and some jitter); one longer than HITCH_MS is a hitch a player sees.
const SLOW_FRAME_MS: float = 18.0
const HITCH_MS: float = 33.4
## PROVISIONAL (the measurers' probes: 55-60 %): the local player's HP goes back to full below this percent of the max.
const REFILL_PCT: int = 60
## PROVISIONAL (the dungeon 1 probe): an awake boss is hit down to this percent of its max HP (phase 2), and held there once below
## BOSS_HOLD_LOW_PCT (the dungeon 2 probe), so the window is phase 2 throughout.
const BOSS_PHASE2_PCT: int = 45
const BOSS_HOLD_LOW_PCT: int = 30
## PROVISIONAL (the dungeon 2 probe): the saint's adds called again when all of them have been dead this many ticks.
const ADDS_RECALL_TICKS: int = 240
## The scene must start within this (wall clock), and the whole run must end within its game time x WALL_LIMIT_FACTOR + START_LIMIT_MSEC;
## past either the report is written with what there is (exit 1).
const START_LIMIT_MSEC: int = 180000
const WALL_LIMIT_FACTOR: int = 4
## The surface bot's fight loop: one round per FIGHT_ROUND_TICKS (the measurer's "fight:600,0,20;wait:20").
const FIGHT_ROUND_TICKS: int = 620
const BOSS_FIGHT_TICKS: int = 100000
## ObjectID's validator bits (core/object/object.h: 39 bits above the 24 slot bits): the count of objects made so far.
const VALIDATOR_SHIFT: int = 24
const VALIDATOR_MASK: int = (1 << 39) - 1
const VSYNC_NAMES: PackedStringArray = ["disabled", "enabled", "adaptive", "mailbox"]

enum Stage { WAITING, WARM, MEASURE, DONE }


## First and last in every physics tick and process step (process priorities at the ends), so the time between them is the game's.
class Edge:
	extends Node
	var bench: Bench
	var first: bool = true

	func _physics_process(_delta: float) -> void:
		if first:
			bench.tick_begin()
		else:
			bench.tick_end()

	func _process(_delta: float) -> void:
		if first:
			bench.step_begin()
		else:
			bench.step_end()


var scene: String = ""
var warm_ticks: int = 0
var window_ticks: int = 0
var stage: int = Stage.WAITING
var ticks: int = 0
var cut_short: String = ""
var report_path: String = ""
var report_text: String = ""
var _main: Main = null
var _started_msec: int = 0
var _warm_msec: int = 0
var _window_msec: int = 0
var _limit_msec: int = 0
var _vp: RID
var _headless: bool = false
var _scene_map: int = -1
# one tick
var _tick_t0: int = 0
var _tick_v0: int = 0
var _ticks_in_frame: int = 0
# one frame
var _frame_t0: int = 0
var _tick_in_frame: bool = false
var _step_t0: int = 0
var _last_step_t0: int = 0
var _frame_v0: int = -1
# the window's samples
var tick_ms: PackedFloat64Array = []
var tick_objects: PackedFloat64Array = []
var frame_ms: PackedFloat64Array = []
var busy_ms: PackedFloat64Array = []
var step_ms: PackedFloat64Array = []
var render_cpu_ms: PackedFloat64Array = []
var _vp_cpu_seen: bool = false
var render_gpu_ms: PackedFloat64Array = []
var draw_calls: PackedFloat64Array = []
var canvas_items: PackedFloat64Array = []
var frame_objects: PackedFloat64Array = []
var ticks_per_frame: PackedFloat64Array = []
var heretics_alive: PackedFloat64Array = []
var heretics_active: PackedFloat64Array = []
var pools: PackedFloat64Array = []
var boss_phase2_ticks: int = 0
# the warm-up's worst frames (first-use pictures, shader compiles)
var warm_worst_ms: float = 0.0
var warm_hitches: int = 0
# scene keeping
var refills: int = 0
var boss_holds: int = 0
var adds_recalls: int = 0
var downs: int = 0
var _was_down: bool = false
var _adds_dead_ticks: int = 0


## perf-1211: `argv` with the --bench scene's flags in front (none when there is no --bench or its scene is unknown: the parse reports it).
static func expand(argv: PackedStringArray) -> PackedStringArray:
	for raw: String in argv:
		if raw.begins_with("--bench="):
			var out: PackedStringArray = preset_args(raw.substr(8))
			if out.is_empty():
				return argv
			out.append_array(argv)
			return out
	return argv


## The test flags that set `name` up (empty for an unknown scene). The surface: the perf-1211 surface measurer's night fight (surface/kit:
## run.sh and scene_flags.py) in the start village: a walled house with a door, floors, lanterns, ten fields, eight heretics of every kind
## (two elites) with the night's own spawns on, a herd, the altar at tier 2, the paladin fighting in a loop. Dungeon 1: the dungeon 1
## measurer's (runs.sh) miner and four allies at the leader's room past six heretics. Dungeon 2: README's --boss2 line, inside the room.
## All three on the old map as it lies, whatever a game gets where nobody says (Config.NEW_MAPS_USUAL): their places are its places, and so are the numbers before.
static func preset_args(name: String) -> PackedStringArray:
	match name:
		"surface_night":
			var rounds: int = ceili(float(MAX_SECONDS * 2 * Engine.physics_ticks_per_second) / FIGHT_ROUND_TICKS) + 1
			return PackedStringArray(["--map=old", "--look=old", "--seed=1", "--class=paladin", "--time=night", "--test-altar-tier=2", "--test-at=64,58",
				"--test-heretic=60,62/63,63/66,62/68,64/58,64/62,66/66,66/70,62",
				"--test-heretic-kind=knife:elite,crossbow,firebomb,flagellant:elite,priest,hound,bloated,root",
				"--test-creature=hare:3,deer:2", "--test-select=8", "--test-build=" + "/".join(_surface_build()),
				"--test-field=" + "/".join(_surface_fields()),
				"--bot=select:8;aimfoe;" + ";".join(_repeat("fight:600,0,20;wait:20", rounds))])
		"dungeon1_boss":
			return PackedStringArray(["--map=old", "--look=old", "--seed=1", "--class=miner", "--test-boss", "--test-ally=paladin,archer,cleric,herbalist",
				"--test-dungeon-heretic=52,27/51,29/53,29/48,36/56,37/52,41",
				"--test-heretic-kind=knife,crossbow,firebomb,flagellant,priest,knife", "--test-no-spawns", "--test-select=8",
				"--bot=wait:300;walkpath:52,37;aimboss;bossfight:%d,14" % BOSS_FIGHT_TICKS])
		"dungeon2_saint":
			return PackedStringArray(["--map=old", "--look=old", "--seed=3", "--class=paladin", "--boss2=0,3",
				"--bot=aimboss;bossfight:%d,14" % BOSS_FIGHT_TICKS])
	return PackedStringArray()


## The surface measurer's house west of the altar (walls, a door, floors inside and a floor row east) and its lanterns.
static func _surface_build() -> PackedStringArray:
	var out: PackedStringArray = []
	for x: int in range(50, 59):
		out.append("%d,56:wall" % x)
		if x != 54:
			out.append("%d,60:wall" % x)
	for y: int in range(57, 60):
		out.append("50,%d:wall" % y)
		out.append("58,%d:wall" % y)
	for x: int in range(80, 88):
		out.append("%d,58:wall" % x)
	out.append("54,60:door")
	for x: int in range(51, 58):
		for y: int in range(57, 60):
			out.append("%d,%d:floor" % [x, y])
	for x: int in range(72, 89):
		out.append("%d,60:floor" % x)
	for c: Vector2i in [Vector2i(52, 58), Vector2i(56, 58), Vector2i(48, 57), Vector2i(48, 61), Vector2i(66, 59), Vector2i(70, 59),
			Vector2i(79, 57), Vector2i(79, 61), Vector2i(74, 62), Vector2i(77, 64), Vector2i(84, 60), Vector2i(45, 59)]:
		out.append("%d,%d:lantern" % [c.x, c.y])
	return out


## Row 57, x 60..69, inside the tier-2 light: crops of three kinds, wet and fast, and tilled soil.
static func _surface_fields() -> PackedStringArray:
	var kinds: PackedStringArray = ["healing", "buff", "poison", "healing", "soil"]
	var out: PackedStringArray = []
	for i: int in 10:
		var kind: String = kinds[i % kinds.size()]
		out.append("%d,57:soil" % (60 + i) if kind == "soil" else "%d,57:%s:%d:wet:fast" % [60 + i, kind, i % 4])
	return out


static func _repeat(text: String, n: int) -> PackedStringArray:
	var out: PackedStringArray = []
	for i: int in n:
		out.append(text)
	return out


func _ready() -> void:
	name = &"Bench"
	process_mode = Node.PROCESS_MODE_ALWAYS  # the wall-clock limit runs even while the game is paused
	var options: CliOptions = CliOptions.current()
	scene = options.bench
	var hz: int = Engine.physics_ticks_per_second
	warm_ticks = options.bench_warm * hz
	if options.bench_warm < 0:
		warm_ticks = WARM_TICKS[scene] if WARM_TICKS.has(scene) else 0
	window_ticks = options.bench_seconds * hz
	_scene_map = SCENE_MAPS[scene] if SCENE_MAPS.has(scene) else -1
	_headless = DisplayServer.get_name() == "headless"
	_vp = get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)
	Engine.max_fps = options.bench_max_fps
	if options.bench_busy:
		keep_busy(get_tree().root)
	_started_msec = Time.get_ticks_msec()
	_limit_msec = START_LIMIT_MSEC
	for first: bool in [true, false]:
		var edge: Edge = Edge.new()
		edge.name = &"First" if first else &"Last"
		edge.bench = self
		edge.first = first
		edge.process_mode = Node.PROCESS_MODE_PAUSABLE  # a paused game (Esc) is not measured
		edge.process_priority = -2147483000 if first else 2147483000
		edge.process_physics_priority = edge.process_priority
		add_child(edge)
	RenderingServer.frame_post_draw.connect(_on_post_draw)
	print("EVENSONG_BENCH ready scene=%s warm=%d window=%d ticks" % [scene, warm_ticks, window_ticks])


func _process(_delta: float) -> void:
	if stage != Stage.DONE and Time.get_ticks_msec() - _started_msec > _limit_msec:
		cut_short = "the scene did not start" if stage == Stage.WAITING else "the wall-clock limit"
		finish()


# --- the tick ---------------------------------------------------------------------------------------------------------------------

func tick_begin() -> void:
	if stage == Stage.DONE:
		return
	if stage == Stage.WAITING:
		_main = get_tree().current_scene as Main
		if _main == null or _main.player == null or not is_instance_valid(_main.player):
			return
		stage = Stage.WARM
		_warm_msec = Time.get_ticks_msec()
		var game_msec: int = (warm_ticks + window_ticks) * 1000 / Engine.physics_ticks_per_second
		_limit_msec = (_warm_msec - _started_msec) + game_msec * WALL_LIMIT_FACTOR + START_LIMIT_MSEC
		print("EVENSONG_BENCH start scene=%s about %d s (the game's print lines are off until the report)" % [scene,
			game_msec / 1000])
		Engine.print_to_stdout = false
	_keep_scene()
	if not _tick_in_frame:
		_frame_t0 = Time.get_ticks_usec()
		_tick_in_frame = true
	_tick_v0 = _objects_made()
	_tick_t0 = Time.get_ticks_usec()


func tick_end() -> void:
	if stage != Stage.WARM and stage != Stage.MEASURE:
		return
	var dt: float = (Time.get_ticks_usec() - _tick_t0) / 1000.0
	var made: int = _objects_made() - _tick_v0 - 1
	ticks += 1
	_ticks_in_frame += 1
	if stage == Stage.MEASURE:
		tick_ms.append(dt)
		tick_objects.append(made)
		var a: Arena = _main.arenas.get(_main.current_map, null)
		var alive: int = 0
		var active: int = 0
		if a != null:
			for h: HereticSim in a.heretics:
				if h.alive():
					alive += 1
					if h.state != HereticSim.State.IDLE:
						active += 1
		heretics_alive.append(alive)
		heretics_active.append(active)
		pools.append(a.pools.size() if a != null else 0)
		var f: BossFight = _main.boss_fight()
		if f != null and f.sim != null and f.sim.alive() and f.sim.phase >= 2:
			boss_phase2_ticks += 1
	if stage == Stage.WARM and ticks >= warm_ticks:
		stage = Stage.MEASURE
		ticks = 0
		_window_msec = Time.get_ticks_msec()
		if _main.current_map != _scene_map:
			cut_short = "not on the scene's map (on %s)" % Config.MAP_NAMES[_main.current_map]
	elif stage == Stage.MEASURE and ticks >= window_ticks:
		finish()


## Bench only: keeps the scene going (the class comment).
func _keep_scene() -> void:
	var p: Player = _main.player
	if p == null or not is_instance_valid(p):
		return
	var down: bool = p.vitals.life != Vitals.Life.ALIVE
	if down and not _was_down:
		downs += 1
	_was_down = down
	if not down and p.vitals.hp * 100 < Config.PLAYER_HP_MAX * REFILL_PCT:
		p.vitals.hp = Config.PLAYER_HP_MAX
		refills += 1
	var f: BossFight = _main.boss_fight()
	if f == null or f.sim == null or f.sim.state == BossSim.State.SLEEP or not f.sim.alive():
		return
	var s: BossSim = f.sim
	var held: int = s.hp_max * BOSS_PHASE2_PCT / 100
	if s.phase < 2:
		if s.hp > held:
			f.hit(s.hp - held, p.get_instance_id(), true)  # through the rules: phase 2 and its adds as a fight has them
	elif s.hp * 100 < s.hp_max * BOSS_HOLD_LOW_PCT:
		s.hp = held
		boss_holds += 1
	if s.phase >= 2 and s.adds_called:
		var a: Arena = f.arena()
		var any: bool = false
		for h: HereticSim in a.heretics:
			if h.alive() and s.adds.has(h.id):
				any = true
				break
		_adds_dead_ticks = 0 if any else _adds_dead_ticks + 1
		if _adds_dead_ticks > ADDS_RECALL_TICKS:
			s.adds_called = false
			_adds_dead_ticks = 0
			adds_recalls += 1


# --- the frame --------------------------------------------------------------------------------------------------------------------

func step_begin() -> void:
	var now: int = Time.get_ticks_usec()
	if not _tick_in_frame:
		_frame_t0 = now
	if stage == Stage.MEASURE:
		if _last_step_t0 > 0:
			var ms: float = (now - _last_step_t0) / 1000.0
			frame_ms.append(ms)
		ticks_per_frame.append(_ticks_in_frame)
		draw_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		canvas_items.append(RenderingServer.viewport_get_render_info(_vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,
			RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME))
		var vp_cpu: float = RenderingServer.viewport_get_measured_render_time_cpu(_vp)
		_vp_cpu_seen = _vp_cpu_seen or vp_cpu > 0.0  # D3D12 does not measure it (0): not reported, not a frame setup alone
		render_cpu_ms.append(vp_cpu + RenderingServer.get_frame_setup_time_cpu())
		render_gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(_vp))
		var v: int = _objects_made()
		if _frame_v0 >= 0:
			frame_objects.append(v - _frame_v0 - 1)
		_frame_v0 = v
	elif stage == Stage.WARM and _last_step_t0 > 0:
		var warm_ms: float = (now - _last_step_t0) / 1000.0
		warm_worst_ms = maxf(warm_worst_ms, warm_ms)
		if warm_ms > HITCH_MS:
			warm_hitches += 1
	_last_step_t0 = now
	_ticks_in_frame = 0
	_step_t0 = Time.get_ticks_usec()


func step_end() -> void:
	if stage == Stage.MEASURE:
		step_ms.append((Time.get_ticks_usec() - _step_t0) / 1000.0)


func _on_post_draw() -> void:
	if stage == Stage.MEASURE and _frame_t0 > 0:
		busy_ms.append((Time.get_ticks_usec() - _frame_t0) / 1000.0)
	_tick_in_frame = false


## Objects made in this process so far (ObjectDB's validator counter; making one to read it counts one).
static func _objects_made() -> int:
	var o: Object = Object.new()
	var id: int = o.get_instance_id()
	o.free()
	return (id >> VALIDATOR_SHIFT) & VALIDATOR_MASK


# --- the report -------------------------------------------------------------------------------------------------------------------

func finish() -> void:
	if stage == Stage.DONE:
		return
	var measured: bool = stage == Stage.MEASURE
	stage = Stage.DONE
	Engine.print_to_stdout = true
	if RenderingServer.frame_post_draw.is_connected(_on_post_draw):
		RenderingServer.frame_post_draw.disconnect(_on_post_draw)
	report_text = _report(measured)
	if measured and CliOptions.current().bench_parts:
		report_text += "\n" + "\n".join(await BenchParts.new().run(_main))
	print(report_text)
	var dir: String = CliOptions.current().save_root().path_join("bench")
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	report_path = dir.path_join("%s_%s.txt" % [scene, stamp])
	var file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
	if file == null:
		printerr("EVENSONG_BENCH could not write %s: %s" % [report_path, error_string(FileAccess.get_open_error())])
	else:
		file.store_string(report_text + "\n")
		file.close()
	var ok: bool = measured and cut_short.is_empty() and file != null
	print("EVENSONG_BENCH done scene=%s ok=%s fps=%.1f frame_p95=%.2f busy_p95=%.2f tick_p95=%.2f draw_calls=%d renderer=%s/%s arch=%s build=%s report=%s"
		% [scene, ok, _fps(), _pct(frame_ms, 95), _pct(busy_ms, 95), _pct(tick_ms, 95), roundi(_pct(draw_calls, 50)),
		RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(), Engine.get_architecture_name(),
		"debug" if OS.is_debug_build() else "release", ProjectSettings.globalize_path(report_path)])
	get_tree().quit(0 if ok else 1)


func _fps() -> float:
	var wall: float = (Time.get_ticks_msec() - _window_msec) / 1000.0 if _window_msec > 0 else 0.0
	return frame_ms.size() / wall if wall > 0.0 else 0.0


func _report(measured: bool) -> String:
	var hz: int = Engine.physics_ticks_per_second
	var lines: PackedStringArray = []
	var info: Dictionary = Engine.get_version_info()
	lines.append("Evensong bench: %s, %s" % [scene, Time.get_datetime_string_from_system(false, true)])
	if not cut_short.is_empty():
		lines.append("NOT A FULL RUN: %s" % cut_short)
	var arch: String = Engine.get_architecture_name()
	var cpu: String = OS.get_processor_name()
	var emulated: bool = arch == "x86_64" and (cpu.containsn("snapdragon") or cpu.containsn("qualcomm") or cpu.containsn("oryon"))
	lines.append("build     %s %s, Godot %s, net v%d%s" % ["debug" if OS.is_debug_build() else "release", arch, info.get("string", "?"),
		NetProtocol.VERSION, " (an x64 build on an ARM CPU: emulated)" if emulated else ""])
	if _main != null and _main.world != null:
		var land: WorldData = _main.world.data
		lines.append("world     %s map, look %s, seed %d" % ["new" if Village.kind_of(land) == Village.Kind.RIVER else "old", "ma" if MapCam.of(land).turns != 0 else "old", land.world_seed])
	var mem: Dictionary = OS.get_memory_info()
	var ram: int = mem.get("physical", 0)
	lines.append("machine   %s, %d threads, %.1f GB, %s %s" % [cpu, OS.get_processor_count(), ram / 1073741824.0,
		OS.get_name(), OS.get_version()])
	var driver: PackedStringArray = OS.get_video_adapter_driver_info()
	var adapter: String = RenderingServer.get_video_adapter_name()
	lines.append("gpu       %s (%s), API %s, driver %s" % [adapter if not adapter.is_empty() else "none",
		RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_api_version(),
		" ".join(driver) if not driver.is_empty() else "?"])
	# What runs (after any fallback); the flags asked for are not visible here (OS.get_cmdline_args leaves the engine's own out).
	lines.append("renderer  %s / %s (the project's default: %s / %s)" % [RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(), ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
		ProjectSettings.get_setting_with_override("rendering/rendering_device/driver")])
	var root: Window = get_tree().root
	if _headless:
		lines.append("display   headless (no picture: render numbers not reported)")
	else:
		var screen: int = DisplayServer.window_get_current_screen()
		var vsync: int = DisplayServer.window_get_vsync_mode()
		lines.append("display   window %dx%d (view %dx%d), screen %dx%d at %.0f Hz, vsync %s, max fps %d" % [root.size.x, root.size.y,
			roundi(root.get_visible_rect().size.x), roundi(root.get_visible_rect().size.y), DisplayServer.screen_get_size(screen).x,
			DisplayServer.screen_get_size(screen).y, DisplayServer.screen_get_refresh_rate(screen),
			VSYNC_NAMES[vsync] if vsync >= 0 and vsync < VSYNC_NAMES.size() else str(vsync), Engine.max_fps])
		lines.append("picture   %s" % ("low (--low)" if View3D.low else "full, step %d of %d (%.2f of the window)" % [View3D.eased, View3D.last_step(), root.scaling_3d_scale]))
		if CliOptions.current().bench_busy:
			lines.append("busy      the card had other work beside this (--bench-busy)")
		if not CliOptions.current().bench_without.is_empty():
			lines.append("without   %s (--bench-without)%s" % [", ".join(CliOptions.current().bench_without),
				"; squares: this build has no %s" % Town3D.WHOLE if CliOptions.current().bench_without.has("squares") and not ResourceLoader.exists(Town3D.WHOLE) else ""])
		for e: Array in View3D.eased_when if _window_msec > 0 else []:  # a step inside the window: its numbers are of two pictures
			var when: int = e[0]
			var at: float = when - _window_msec
			lines.append("          came to step %d %.1f s %s the window began (%.1f ms a frame, gpu %.1f)" % [e[1], absf(at) / 1000.0, "before" if at < 0.0 else "AFTER", e[2], e[3]])
	var wall: float = (Time.get_ticks_msec() - _window_msec) / 1000.0 if _window_msec > 0 else 0.0
	lines.append("run       warm-up %d ticks, window %d ticks (%.1f s game time, %.1f s wall)" % [warm_ticks, tick_ms.size(),
		float(tick_ms.size()) / hz, wall])
	if not measured:
		lines.append("(nothing measured)")
		return "\n".join(lines)
	lines.append("load      heretics alive %d / %d / %d (min / median / max), not idle %d / %d / %d, pools %d, boss phase 2 %d%% of ticks" % [
		roundi(_pct(heretics_alive, 0)), roundi(_pct(heretics_alive, 50)), roundi(_pct(heretics_alive, 100)),
		roundi(_pct(heretics_active, 0)), roundi(_pct(heretics_active, 50)), roundi(_pct(heretics_active, 100)), roundi(_pct(pools, 50)),
		boss_phase2_ticks * 100 / maxi(tick_ms.size(), 1)])
	lines.append("kept      hp refills %d, downs %d, boss held %d, adds recalled %d (bench only)" % [refills, downs, boss_holds,
		adds_recalls])
	var slow: int = 0
	var hitches: int = 0
	for ms: float in frame_ms:
		if ms > SLOW_FRAME_MS:
			slow += 1
		if ms > HITCH_MS:
			hitches += 1
	lines.append("fps       %.1f, frames over %.0f ms %.1f%%, over %.1f ms %d (warm-up: worst %.0f ms, over %.1f ms %d)" % [_fps(),
		SLOW_FRAME_MS, slow * 100.0 / maxi(frame_ms.size(), 1), HITCH_MS, hitches, warm_worst_ms, HITCH_MS, warm_hitches])
	lines.append("%-26s %8s %8s %8s %8s %7s" % ["", "median", "p95", "p99", "worst", "n"])
	lines.append(_row("frame interval ms", frame_ms, true))
	lines.append(_row("main thread busy ms", busy_ms, not _headless))
	lines.append(_row("physics tick ms", tick_ms, true))
	lines.append(_row("process step ms", step_ms, true))
	lines.append(_row("render cpu ms", render_cpu_ms, _vp_cpu_seen))
	lines.append(_row("render gpu ms", render_gpu_ms, _reported(render_gpu_ms)))
	lines.append(_row("draw calls", draw_calls, _reported(draw_calls), true))
	lines.append(_row("canvas items drawn", canvas_items, _reported(canvas_items), true))
	lines.append(_row("ticks per frame", ticks_per_frame, true, true))
	lines.append(_row("objects made per tick", tick_objects, true, true))
	lines.append(_row("objects made per frame", frame_objects, true, true))
	lines.append("memory    %s, video %.0f MB, nodes %d, objects %d" % [static_memory_text(OS.is_debug_build(), OS.get_static_memory_usage()),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, roundi(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		roundi(Performance.get_monitor(Performance.OBJECT_COUNT))])
	return "\n".join(lines)


## The report's static memory: the engine counts it only in debug builds (a release export, the Surface's too, reads 0).
static func static_memory_text(debug: bool, bytes: int) -> String:
	return "static %.0f MB" % (bytes / 1048576.0) if debug else "static not reported (release)"


func _row(label: String, values: PackedFloat64Array, reported: bool, whole: bool = false) -> String:
	if not reported or values.is_empty():
		return "%-26s %s" % [label, "not reported"]
	var cells: PackedStringArray = []
	for p: int in [50, 95, 99, 100]:
		if whole:
			cells.append("%8d" % roundi(_pct(values, p)))
		else:
			cells.append("%8.2f" % _pct(values, p))
	return "%-26s %s %7d" % [label, " ".join(cells), values.size()]


static func _reported(values: PackedFloat64Array) -> bool:
	for v: float in values:
		if v > 0.0:
			return true
	return false


## The `p`th percentile of `values` (nearest rank; 0 = the least, 100 = the most; 0 when empty).
static func _pct(values: PackedFloat64Array, p: int) -> float:
	if values.is_empty():
		return 0.0
	var sorted: PackedFloat64Array = values.duplicate()
	sorted.sort()
	var i: int = clampi(ceili(p / 100.0 * sorted.size()) - 1, 0, sorted.size() - 1)
	return sorted[i]


## A picture nobody sees and that costs the graphics card some six milliseconds a frame (measured: an RTX 5090). The game leaves a quick card idle for most of a frame: it then goes up and
## down between two clocks, and the same scene took 0.31 ms or 0.47. Not for a small machine: there it would only heat it.
static func keep_busy(root: Window) -> void:
	var v: SubViewport = SubViewport.new()
	v.name = &"Busy"
	v.size = BUSY_SIZE
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var s: Shader = Shader.new()
	s.code = BUSY
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = s
	var r: ColorRect = ColorRect.new()
	r.size = Vector2(BUSY_SIZE)
	r.material = m
	v.add_child(r)
	root.add_child.call_deferred(v)
