extends SceneTree
## Counts what is said at the two moments of a day at which most comes at once (docs/design/life-days.md): the morning and the dusk of the eighth day, the altar at its
## first step, everybody served every day (the farmer's seventh favour done the day before, the evening's pot), the first dungeon's heretic shrine broken the day before.
## Which of the rest there is (a ring of mushrooms, yesterday's, a procession, a dance, the lamps put off from the sixth day) is the seed's. For list.txt, the
## fullest day with a procession and with the lamps, and a plain one of each (seeds 3 and 12):
##   script|film.gd|--map=new --seed=93 --test-altar-tier=1 --tag=march
## COUNT lines: when each came (s from the moment), how long it stood; what came together, how long that takes to read from the top at 12 and at 8 letters a
## second (an assumption, as is half a second till he looks up), and which of it was gone before he came to it. The game must run at its own pace: a note's time is the clock's.
## Pictures: OUT/count_<tag>_<morning | dusk | lamps>.png (--tag=<word>).

const DAY: int = 8
const WAKE: float = 0.5
const PACES: Array[float] = [12.0, 8.0]
## Notes at most so far apart (s) came together.
const TOGETHER: float = 1.0

## One note as it stood on the screen (s from the moment; gone < 0: it still stands).
class Said:
	extends RefCounted
	var text: String = ""
	var at: float = 0.0
	var gone: float = -1.0
	var pushed: bool = false

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _tag: String = "day"
var _main: Main
var _said: Array[Said] = []
var _tick: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	for a: String in OS.get_cmdline_user_args():
		_tag = a.trim_prefix("--tag=") if a.begins_with("--tag=") else _tag
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	await _wait(60)
	var d: WorldData = _main.world.data
	var p: WorldProgress = _main.world_progress()
	_main.raise_village(true)
	await _wait(150)  # the houses come up
	_main.player.teleport(d.altar_center_px() + Vector2(0.0, 5.0 * Config.TILE))
	_main.world_ticks = DAY * DayClock.cycle()  # no first evening
	_main._rain_said = true  # nor the first rain
	for y: int in d.size.y:  # he has picked the fields' mushrooms: a ring has room
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if WildGrowth.family(WorldItems.gatherable_for(d.get_value(WorldData.Layer.VEGETATION, c))) == &"mushroom":
				_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0))
	p.day = DAY - 2
	p.day_tier = p.altar_tier
	_main.day_clock.set_ticks(DayClock.cycle() - 5)
	await _wait(60)
	_serve(p)
	p.tales[&"farmer"] = VillageTales.gives(&"farmer")
	var below: WorldData = _main.spread.dungeon
	below.put_placeable(DungeonGen.shrine_rect(below), WorldData.PLACEABLE_SHRINE_BROKEN)
	_main._lantern_how_at = 0  # the seventh day is a pilgrim's: its own words are long gone
	_main.day_clock.set_ticks(DayClock.cycle() - 60)
	await _wait(55)  # that night's pot is told of
	_hush()
	await _watch("morning", 12, {"morning": 60})
	_serve(p)
	await _wait(60)
	_main.day_clock.set_ticks(EveningPot.FROM - 5)
	_hush()
	await _watch("dusk", 20, {"dusk": 60, "lamps": LampEvening.FROM - EveningPot.FROM + 60})
	quit()


## Everybody who lives there got what they asked for today.
func _serve(p: WorldProgress) -> void:
	p.served = VillagerTalk.IDS.filter(func(id: StringName) -> bool: return VillagerTalk.lives(_main.world.data, id))


func _hush() -> void:
	_main.hud._note_texts.clear()
	_main.hud._note_until.clear()
	_main.hud._kept_back.clear()
	_said.clear()
	_tick = 0


## Writes down for `seconds` what is said, and tells of it; `shots`: a picture's name -> the tick it is taken at.
func _watch(what: String, seconds: int, shots: Dictionary[String, int]) -> void:
	for t: int in seconds * 60:
		await physics_frame
		_tick += 1
		_look()
		for name: String in shots:
			if t == shots[name] and not _blind:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/count_%s_%s.png" % [_out, _tag, name])
	print("COUNT %s %s: day %d, %d notes, %d letters" % [_tag, what, _main.world_progress().day, _said.size(), _letters(_said)])
	if what == "morning" and not _said.any(func(s: Said) -> bool: return s.text.begins_with(NamesKo.DAWN)):
		print("COUNT   never stood, pushed out in its own tick: %s" % NamesKo.DAWN)
	for s: Said in _said:
		print("COUNT   %5.1f s, %s  %s" % [s.at, "stood %.1f s%s" % [s.gone - s.at, " (pushed out)" if s.pushed else ""] if s.gone >= 0.0 else "stands", s.text])
	var i: int = 0
	while i < _said.size():
		var j: int = i + 1
		while j < _said.size() and _said[j].at - _said[j - 1].at <= TOGETHER:
			j += 1
		if j - i > 1:
			_tell_together(_said.slice(i, j))
		i = j


func _tell_together(those: Array[Said]) -> void:
	var says: PackedStringArray = []
	for pace: float in PACES:
		var t: float = those[-1].at + WAKE
		var missed: PackedStringArray = []
		for n: int in range(those.size() - 1, -1, -1):  # the newest stands on top
			t += those[n].text.length() / pace
			if those[n].gone >= 0.0 and those[n].gone < t:
				missed.append(those[n].text.left(12))
		says.append("%.0f s at %.0f a second, missed %s" % [_letters(those) / pace, pace, missed])
	print("COUNT   together at %.1f s: %d notes, %d letters; %s; the next step's line: %s" % [those[0].at, those.size(), _letters(those), "; ".join(says), " ".join(_main.hud.next_step)])


func _letters(those: Array[Said]) -> int:
	return those.reduce(func(n: int, s: Said) -> int: return n + s.text.length(), 0)


func _look() -> void:
	var now: PackedStringArray = _main.hud._note_texts
	var fresh: int = 0
	for i: int in range(now.size() - 1, -1, -1):
		if not _said.any(func(s: Said) -> bool: return s.gone < 0.0 and s.text == now[i]):
			var s: Said = Said.new()
			s.text = now[i]
			s.at = _tick / 60.0
			_said.append(s)
			fresh += 1
	for s: Said in _said:
		if s.gone < 0.0 and not now.has(s.text):
			s.gone = _tick / 60.0
			s.pushed = fresh > 0 and now.size() >= Config.NOTES_SHOWN


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
