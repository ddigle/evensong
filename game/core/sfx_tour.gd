class_name SfxTour
extends Control
## 2-3 (sound round 2): every sound event of SfxTable one after another, by name, so a person can judge them in two or three minutes
## (`--sfx-tour`, or scenes/sfx_tour.tscn). Each plays as loud as it is where it happens. Keys: space = again (another of its files), left /
## right = the one before / after, enter = mark it, p = wait / go on, esc = leave. The marked ones are listed at the end and printed
## (EVENSONG_SFX_TOUR marked ...).

const SCENE: String = "res://scenes/sfx_tour.tscn"
## IMPL: an event is given at least this long, and this much quiet after its longest file (sec).
const LEAST_SEC: float = 0.9
const QUIET_SEC: float = 0.15
## The first, the second and the third of three, round the row's own pitch. (By name: a list written into a dictionary of packed ones is read as another kind.)
const SECOND_STEPS: PackedInt32Array = [-4, 0, -4]
const SECOND_STEPS_3: PackedInt32Array = [-3, 0, -3]
## IMPL: what is heard up a scale (the prayer's nine lamps, the blows in time at the anvil; a foe struck three times in a row at the
## sword's beat) is played so, its notes this far apart (sec).
const SCALES: Dictionary[StringName, PackedInt32Array] = {&"lamp_lit": SfxScene.LAMP_STEPS, &"hammer_hit": SfxScene.HAMMER_STEPS, &"stir": SfxScene.STIR_STEPS,
	&"hit_second": SECOND_STEPS, &"hit_second_3": SECOND_STEPS_3}
const NOTE_SEC: Dictionary[StringName, float] = {&"lamp_lit": 0.28, &"hammer_hit": 0.6, &"stir": 0.5, &"hit_second": 0.8, &"hit_second_3": 0.8}
const ROWS: int = 13

var events: Array[StringName] = []
var at: int = -1
var left: float = 0.0
var waiting: bool = false
var marked: Array[StringName] = []
var sfx: Sfx = null
var _notes: int = 0
var _note_left: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameSettings.load_from(GameSettings.file_for(CliOptions.current().save_root())).apply()  # the person's own volume
	sfx = Sfx.new()
	add_child(sfx)
	sfx.open = true
	events.assign(SfxTable.EVENTS.keys() if CliOptions.current().sfx_tour_only.is_empty() else CliOptions.current().sfx_tour_only)
	print("EVENSONG_SFX_TOUR events=%d files=%d sec=%d" % [events.size(), SfxLevels.OF.size(), roundi(total_sec())])
	go(0)


## How long event `ev` is given.
static func seconds_of(ev: StringName) -> float:
	var longest: float = 0.0
	for f: String in SfxTable.files(ev):
		var m: Vector4 = SfxLevels.OF.get(f, Vector4.ZERO)
		longest = maxf(longest, (m.w - m.z) / pow(2.0, SfxTable.semitones(ev) / 12.0))
	if SCALES.has(ev):
		longest += NOTE_SEC[ev] * (SCALES[ev].size() - 1)
	return maxf(longest + QUIET_SEC, LEAST_SEC)


func total_sec() -> float:
	var sum: float = 0.0
	for ev: StringName in events:
		sum += seconds_of(ev)
	return sum


func over() -> bool:
	return at >= events.size()


## To event `i` (past the last: the end's list).
func go(i: int) -> void:
	at = clampi(i, 0, events.size())
	queue_redraw()
	if over():
		print("EVENSONG_SFX_TOUR marked %s" % (" ".join(marked) if not marked.is_empty() else "none"))
		return
	again()


func again() -> void:
	if over():
		return
	left = seconds_of(events[at])
	print("EVENSONG_SFX_TOUR %s frame=%d" % [events[at], Engine.get_process_frames()])
	if SCALES.has(events[at]):
		_notes = 0
		_note_left = 0.0
		return
	Sfx.ui(events[at])


func mark() -> void:
	if over():
		return
	if marked.has(events[at]):
		marked.erase(events[at])
	else:
		marked.append(events[at])
	queue_redraw()


func _process(delta: float) -> void:
	if over():
		return
	var ev: StringName = events[at]
	if SCALES.has(ev) and _notes < SCALES[ev].size():
		_note_left -= delta
		if _note_left <= 0.0:
			Sfx.play(ev, size / 2.0, SCALES[ev][_notes])
			_notes += 1
			_note_left = NOTE_SEC[ev]
	if waiting:
		return
	left -= delta
	if left <= 0.0:
		go(at + 1)


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or (k.echo and k.keycode != KEY_LEFT and k.keycode != KEY_RIGHT):
		return
	match k.keycode:
		KEY_SPACE:
			again()
		KEY_RIGHT:
			go(at + 1)
		KEY_LEFT:
			go(at - 1)
		KEY_ENTER, KEY_KP_ENTER:
			mark()
		KEY_P:
			waiting = not waiting
			queue_redraw()
		KEY_ESCAPE:
			if not over():
				go(events.size())
			else:
				get_tree().quit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MenuTheme.BG)
	UiText.draw(self, Vector2i(16, 10), "효과음 들어보기", UiText.GOLD)
	if over():
		_draw_end()
		return
	UiText.draw(self, Vector2i(roundi(size.x) - 16, 10), "%d / %d%s" % [at + 1, events.size(), "  멈춤" if waiting else ""], UiText.DIM, 2)
	var group: String = ""
	for i: int in at + 1:
		group = SfxTable.GROUPS.get(events[i], group)
	UiText.draw(self, Vector2i(16, 26), group, UiText.DIM)
	var first: int = clampi(at - 4, 0, maxi(events.size() - ROWS, 0))
	for i: int in mini(ROWS, events.size()):
		var ev: StringName = events[first + i]
		var y: int = 44 + i * 14
		var now: bool = first + i == at
		if now:
			draw_rect(Rect2(10, y - 2, size.x - 20, 14), MenuTheme.BUTTON_HOVER)
		var ink: Color = UiText.GOLD if now else (UiText.DIM if first + i < at else UiText.INK)
		UiText.draw(self, Vector2i(16, y), ("* " if marked.has(ev) else "") + SfxTable.label(ev), ink)
		UiText.draw(self, Vector2i(220, y), String(ev), ink if now else UiText.DIM)
		UiText.draw(self, Vector2i(roundi(size.x) - 16, y), "%d개  %d dB" % [SfxTable.files(ev).size(), roundi(SfxTable.level(ev))],
			ink if now else UiText.DIM, 2)
	UiText.draw(self, Vector2i(16, roundi(size.y) - 34), _short(", ".join(SfxTable.files(events[at])), roundi(size.x) - 32), UiText.DIM)
	UiText.draw(self, Vector2i(16, roundi(size.y) - 18),
		"스페이스 다시   왼쪽/오른쪽 앞뒤   엔터 표시(바꿀 소리)   P 멈춤   Esc 끝", UiText.INK)


func _draw_end() -> void:
	UiText.draw(self, Vector2i(16, 34), "끝났습니다." if marked.is_empty() else "끝났습니다. 표시한 소리 %d개:" % marked.size(), UiText.INK)
	for i: int in marked.size():
		UiText.draw(self, Vector2i(16 + (i / ROWS) * 226, 52 + (i % ROWS) * 14), "%s  %s" % [SfxTable.label(marked[i]), marked[i]], UiText.GOLD)
	UiText.draw(self, Vector2i(16, roundi(size.y) - 18), "왼쪽 다시 듣기   Esc 닫기", UiText.INK)


static func _short(text: String, w: int) -> String:
	var t: String = text
	while UiText.width(t) > w and t.length() > 4:
		t = t.left(t.length() - 4) + "..."
	return t
