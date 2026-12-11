extends SceneTree
## soak-1211 fixture (tests/test_sfx.gd runs it as a child process): an Sfx in the tree starts sounds every frame, as a game does (steps,
## swings, hits), and the game quits while they play. Before the fix the engine often kept their playbacks at exit ("ObjectDB instances were
## leaked", "N resources still in use at exit"): a session test fails on that ERROR line in a child's log, and the soak runs printed it when
## a game ended mid-sound.

const EVENTS: Array[StringName] = [&"step_grass", &"pickaxe", &"hurt", &"swing", &"pickup", &"stairs", &"coins", &"step_stone"]
## Frames of sounds before the quit (a headless frame is a millisecond or two).
const SOUND_FRAMES: int = 40

var _frames: int = 0
var _sfx: Sfx


func _initialize() -> void:
	_sfx = Sfx.new()
	root.add_child(_sfx)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	Sfx.play(EVENTS[_frames % EVENTS.size()], Vector2(10 + _frames, 10))
	if _frames == 3 + SOUND_FRAMES:
		print("EVENSONG_SFX_EXIT quit")
		quit()
	return false
