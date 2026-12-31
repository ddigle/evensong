extends SceneTree
## Tells what this machine says of a dawn in a session (tests/test_net_life.gd), in a game played by its own flags and bot:
##   godot --headless --path game --script res://tests/fixtures/dawn_driver.gd -- <flags of a host or a guest>
## The host's world is on the day before a morning in fog, the farmer's last favour done on it, and its day stands still until the guest has the world and
## its hour (his marker `dawn`, in --net-out): however slow the machines are, he is there for it. The bots wait for it too. Lines:
##   DAWN day <n>              the day of the world here, as it changes
##   DAWN told <what>          a note of the morning on the screen: dawn=<NamesKo.Grown>, ring, kept or farmer

const MARK: String = "dawn.marker"


## The bot of the flags, asleep while the day stands still.
class Sleeper:
	extends NetBot
	var main: Main

	func step(feet: Vector2 = Vector2.ZERO) -> NetBot.Action:
		if main.day_clock.pinned or main.net.role == NetSession.Role.CLIENT and main._day_seen == 0:
			var still: NetBot.Action = NetBot.Action.new()
			still.mouse = feet
			return still
		return super.step(feet)


var _notes: PackedStringArray = []
var _day: int = 0


## The first day of world `p_seed` from the third on that breaks in fog, not the day before too.
static func foggy(p_seed: int) -> int:
	var day: int = 3
	while Weather.kind_of(p_seed, day, 0) != Weather.Kind.FOG or Weather.kind_of(p_seed, day - 1, 0) == Weather.Kind.FOG:
		day += 1
	return day


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	var main: Main = current_scene
	var o: CliOptions = CliOptions.current()
	var sleeper: Sleeper = Sleeper.new()
	sleeper.main = main
	sleeper.parse(o.bot)
	main.net.bots.bot = sleeper
	var hosts: bool = main.net.role == NetSession.Role.HOST
	if hosts:
		main.day_clock.pinned = true
		var p: WorldProgress = main.world_progress()
		p.day = foggy(main.world.data.world_seed) - 1
		p.tales[&"farmer"] = VillageTales.GIVES
		p.serve(&"farmer")
		p.tales[&"farmer"] = VillageTales.GIVES
		p.revision += 1
	while is_instance_valid(main):
		if hosts and main.day_clock.pinned and FileAccess.file_exists(o.net_out.path_join(MARK)):
			main.day_clock.pinned = false
			main.net.host._phase_sent = -1  # the guests hear of the hour with the next world message
		if not hosts and main._day_seen > 0 and not FileAccess.file_exists(o.net_out.path_join(MARK)):
			FileAccess.open(o.net_out.path_join(MARK), FileAccess.WRITE).close()
		_look(main)
		await physics_frame


func _look(main: Main) -> void:
	var p: WorldProgress = main.world_progress()
	if p != null and p.day != _day:
		_day = p.day
		print("DAWN day %d" % _day)
	var now: PackedStringArray = main.hud._note_texts.duplicate()
	for i: int in now.size():  # by the words, not the row: a full screen drops a note from between two others (Hud._note_to_drop)
		if now.find(now[i]) != i or now.count(now[i]) <= _notes.count(now[i]):
			continue
		var what: String = _kind(now[i])
		if not what.is_empty():
			print("DAWN told %s" % what)
	_notes = now


static func _kind(text: String) -> String:
	for g: int in NamesKo.Grown.values():
		if text == NamesKo.dawn(g as NamesKo.Grown):
			return "dawn=%d" % g
	for i: int in 8:
		var way: Vector2 = Vector2.from_angle(i * PI / 4.0)
		if text == NamesKo.ring_grew(way):
			return "ring"
		if text == NamesKo.ring_kept(way):
			return "kept"
		if text == NamesKo.tale_new(&"farmer", way):
			return "farmer"
	return ""
