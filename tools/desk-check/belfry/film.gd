extends SceneTree
## Films the village's bell tower (Belfry) from its six sides of being: before it begins, staked out with two shares there, each stage, and standing; then the
## evening's bell by the altar and in the first dungeon, with what is heard. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/belfry<tag>_<0 .. 5 | bell | below>.png; the sound of both evenings: OUT/belfry<tag>_<bell | below>.wav; the course on stdout.

const RING_TICKS: int = 600

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _tag: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = "_" + a.trim_prefix("--tag=")
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(60)
	var p: WorldProgress = _main.world_progress()
	var before: Vector2 = Belfry.foot(_main.world.data) + Vector2(0.0, 40.0)
	_main.player.sim_position = before
	await _wait(60)
	await _shot("0")
	for stage: int in range(1, Belfry.STAGES + 2):
		p.tales[Belfry.KEY] = stage * Belfry.SIXTEEN + (5 if stage <= Belfry.STAGES else 0)  # the farmer's and the smith's share lie there
		_main.raise_village()
		await _wait(200)
		await _shot(str(stage))
	_main.player.sim_position = _main.world.spawn_point(0)
	await _ring("bell")
	_main.travel(Config.MAP_DUNGEON)
	await _wait(60)
	await _ring("below")
	quit()


## The evening begins: the first toll's picture, and all three to be heard.
func _ring(what: String) -> void:
	_main._first_dusk_said = true
	_main.world_ticks = DayClock.cycle()
	var tape: AudioEffectRecord = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, tape)
	tape.set_recording_active(true)
	_main.day_clock.pinned = false
	_main.day_clock.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS - 30)
	await _wait(90)
	await _shot(what)
	await _wait(RING_TICKS)
	tape.set_recording_active(false)
	var heard: AudioStreamWAV = tape.get_recording()
	if heard != null:
		print("FILM belfry%s %s: %.1f s of sound, the loudest %d of 32767" % [_tag, what, heard.get_length(), _loudest(heard)])
		if not _blind:
			heard.save_to_wav("%s/belfry%s_%s.wav" % [_out, _tag, what])
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	_main.day_clock.set_ticks(9000)
	await _wait(30)


static func _loudest(heard: AudioStreamWAV) -> int:
	var most: int = 0
	var bytes: PackedByteArray = heard.data
	for i: int in range(0, bytes.size() - 1, 2):
		most = maxi(most, absi(bytes.decode_s16(i)))
	return most


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	print("FILM belfry%s %s: stage %d, tolls %d, %s" % [_tag, what, Belfry.stage(_main.world_progress()), _main._tolls, _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/belfry%s_%s.png" % [_out, _tag, what])
