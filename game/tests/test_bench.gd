extends "res://tests/base_test.gd"
## perf-1211: the in-game benchmark (core/bench.gd). Each scene's flags still parse (they are test flags that change with the game), flags
## given with --bench win over the scene's, a bench never saves, and one short headless run finishes, prints its report line and writes the
## report file into the saves folder's bench/.

const SaveWorldTest := preload("res://tests/test_save_world.gd")
## The short run: the game's start plus about two seconds of game time.
const CHILD_DEADLINE_SEC: float = 90.0

var _dir: String = ""


func run() -> Array[String]:
	_check_flags()
	_check_without()
	_dir = OS.get_temp_dir().path_join("evensong_test_bench_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	await _check_run()
	SaveWorldTest._remove_dir(_dir)
	return failures


func _check_flags() -> void:
	for scene: String in Bench.SCENES:
		var o: CliOptions = CliOptions.parse(PackedStringArray(["--bench=" + scene]))
		check_eq(o.errors, PackedStringArray(), "%s: its flags parse" % scene)
		check_eq(o.bench, scene, "%s: the scene" % scene)
		check(o.no_save, "%s: never saves" % scene)
		check(o.map_old and o.look == "old", "%s: the old map as it lies, whatever is usual" % scene)
		check(not o.no_village and not o.bot.is_empty(), "%s: a village and a bot" % scene)
		check(Bench.WARM_TICKS.has(scene) and Bench.SCENE_MAPS.has(scene), "%s: a warm-up and a map" % scene)
	var night: CliOptions = CliOptions.parse(PackedStringArray(["--bench=surface_night"]))
	check_eq([night.class_id, night.time_pin, night.test_heretics.size(), night.test_altar_tier], ["paladin", "night", 8, 2],
		"surface_night: the measurer's night fight")
	var boss: CliOptions = CliOptions.parse(PackedStringArray(["--bench=dungeon1_boss"]))
	check(boss.test_boss and boss.test_allies.size() == 4 and boss.test_dungeon_heretics.size() == 6, "dungeon1_boss: the leader's room")
	var saint: CliOptions = CliOptions.parse(PackedStringArray(["--bench=dungeon2_saint", "--class=archer", "--bench-seconds=5",
		"--bench-warm=0", "--bench-max-fps=0"]))
	check(saint.boss2 and saint.test_boss, "dungeon2_saint: the saint's room")
	check_eq([saint.class_id, saint.bench_seconds, saint.bench_warm, saint.bench_max_fps], ["archer", 5, 0, 0],
		"flags given with --bench win")
	var plain: CliOptions = CliOptions.parse(PackedStringArray(["--class=miner"]))
	check(plain.bench.is_empty() and not plain.no_save and plain.bot.is_empty(), "no --bench: nothing added")
	check_eq(Bench.static_memory_text(true, 229 * 1048576), "static 229 MB", "debug build: the static memory")
	check_eq(Bench.static_memory_text(false, 0), "static not reported (release)", "release build: static memory is not counted, not 0 MB")
	for argv: PackedStringArray in [PackedStringArray(["--bench=nowhere"]), PackedStringArray(["--bench=surface_night", "--world=home"]),
			PackedStringArray(["--bench=surface_night", "--character=me"]), PackedStringArray(["--bench=surface_night", "--host"]),
			PackedStringArray(["--bench=surface_night", "--bench-seconds=0"]),
			PackedStringArray(["--bench=surface_night", "--bench-warm=%d" % (Bench.MAX_SECONDS + 1)]),
			PackedStringArray(["--bench=surface_night", "--bench-max-fps=-1"])]:
		check(not CliOptions.parse(argv).errors.is_empty(), "%s is an error" % " ".join(argv))  # with --host two: the scene's own --look is one too


## R112: the river village without some of its savings.
func _check_without() -> void:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--bench=surface_night", "--map=new", "--bench-without=steps,shade"]))
	check_eq([o.errors.size(), Array(o.bench_without)], [0, ["steps", "shade"]], "--bench-without: several")
	check(not o.bench_busy and CliOptions.parse(PackedStringArray(["--bench=surface_night", "--bench-busy"])).bench_busy, "--bench-busy: only when asked for")
	check_eq(CliOptions.parse(PackedStringArray(["--bench=surface_night", "--bench-without=nothing"])).errors.size(), 1, "one it does not know is an error")
	var known: Dictionary[String, bool] = {}
	for kind: String in BenchTown.KINDS:
		for shader: String in BenchTown.KINDS[kind]:
			check(not known.has(shader), "%s is weighed once" % shader)
			known[shader] = true
			check(ResourceLoader.exists("res://view3d/town/%s.gdshader" % shader), "%s: a shader of the village" % shader)


func _check_run() -> void:
	var log_path: String = _dir.path_join("bench.log")
	var saves: String = _dir.path_join("saves")
	var args: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path, "--",
		"--bench=dungeon2_saint", "--bench-seconds=2", "--bench-warm=0", "--bench-busy", "--save-dir=" + saves]
	var t0: int = Time.get_ticks_msec()
	var pid: int = OS.create_process(OS.get_executable_path(), args, false)
	if not check(pid > 0, "the bench started"):
		return
	var deadline: int = Time.get_ticks_msec() + int(CHILD_DEADLINE_SEC * 1000.0)
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await tree.create_timer(0.05).timeout
	if OS.is_process_running(pid):
		OS.kill(pid)
		fail("the bench did not quit within %.0f s" % CHILD_DEADLINE_SEC)
		return
	check_eq(OS.get_process_exit_code(pid), 0, "the bench exits 0")
	var text: String = FileAccess.get_file_as_string(log_path)
	check_has(text, "EVENSONG_BENCH done scene=dungeon2_saint ok=true", "the report's last line")
	check_has(text, "physics tick ms", "the report on stdout")
	var reports: PackedStringArray = DirAccess.get_files_at(saves.path_join("bench"))
	check(reports.size() == 1 and reports[0].begins_with("dungeon2_saint_"), "one report file in the saves folder's bench/ (%s)" % [str(reports)])
	if reports.size() == 1:
		var report: String = FileAccess.get_file_as_string(saves.path_join("bench").path_join(reports[0]))
		check_has(report, "window 120 ticks", "the report file: two seconds measured")
		check_has(report, "old map, look old, seed 3", "the report file: the world it was measured in")
		check(not report.contains("NOT A FULL RUN"), "a full run")
	check_has(text, "memory    static ", "the report's memory line")
	# Worlds and characters are saved in sub-folders (save_store.gd): every file under the saves folder, not only its top.
	var want: PackedStringArray = []
	for f: String in reports:
		want.append("bench/" + f)
	check_eq(_files_under(saves), want, "no save written: only the report, in bench/")
	note("short bench run %d ms" % (Time.get_ticks_msec() - t0))


## Every file under `dir`, as paths relative to it ("bench/x.txt"), sorted.
static func _files_under(dir: String, rel: String = "") -> PackedStringArray:
	var out: PackedStringArray = []
	var here: String = dir.path_join(rel) if not rel.is_empty() else dir
	for f: String in DirAccess.get_files_at(here):
		out.append(rel.path_join(f) if not rel.is_empty() else f)
	for sub: String in DirAccess.get_directories_at(here):
		out.append_array(_files_under(dir, rel.path_join(sub) if not rel.is_empty() else sub))
	out.sort()
	return out
