class_name ChoicePanel
extends Control
## docs/design/combat.md §3: which of the class's two choice skills key 3 is. Open under the collection panel with it (Main, K): over them what they
## are, then a row a skill, the one that is in lit with a gold frame, one the class's page has not opened yet dim; each says at its end how it stands
## (says). The mouse's has a pale frame. A click on the other or key 3 changes it, in the altar's light (Skills.choose_refusal). View only: Main
## decides (`chosen`).

signal chosen(id: StringName)

## IMPL layout (view px): over the skill row, the collection panel's width.
const ROWS: int = 2
const PAD: int = 3
const HEAD_H: int = 13
const ROW_H: int = 20
const GAP: int = 2
const SAID_MS: int = 2500

var player: Player
## The class's choice skills, the first first; &"" for one it has not.
var ids: Array[StringName] = []
## The one under the mouse (&"": none).
var hovered: StringName = &""
## Main.in_altar_light, which choose_skill goes by too.
var in_light: Callable = Callable()
var _said: String = ""
var _said_until: int = 0
var _shown: String = ""


func _init() -> void:
	name = &"ChoicePanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open_for(p: Player) -> void:
	player = p
	ids = Skills.choices(p.class_id())
	ids.resize(ROWS)
	_said = ""
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	hovered = &""
	player = null


## The skill key 3 would change to.
func next() -> StringName:
	if not visible or player == null:
		return &""
	var other: StringName = ids[(ids.find(player.skills.choice) + 1) % ROWS]
	return other if not other.is_empty() else player.skills.choice


## How many more entries of his page open the skill of row `i` (0: it is open).
func waits(i: int) -> int:
	if player == null or ids[i].is_empty() or not Skills.shut(player, ids[i]):
		return 0
	var page: Collection = Collection.of(player.data)
	return Config.CHOICE_OPENS[i] - (page.page_count(player.class_id()) if page != null else 0)


## What row `i` says at its end.
func says(i: int) -> String:
	if player == null or ids[i].is_empty():
		return ""
	var text: String = NamesKo.CHOICE_ROW_WORN if ids[i] == player.skills.choice else NamesKo.CHOICE_ROW_WAITS if waits(i) > 0 \
		else NamesKo.CHOICE_ROW_OPEN if not lit() else NamesKo.CHOICE_ROW_NOW_PAD if Pad.on else NamesKo.CHOICE_ROW_NOW
	return text.format({"three": GameSettings.action_label(&"skill_3"), "n": waits(i)})


## Whether he stands in the altar's light, where key 3's skill is changed.
func lit() -> bool:
	return in_light.is_valid() and in_light.call()


## Why it did not change, in the empty row's or the other's place for a moment ("": nothing to say).
func say(text: String) -> void:
	_said = text
	_said_until = Time.get_ticks_msec() + SAID_MS


static func rect_for(view: Vector2i) -> Rect2i:
	var over: Rect2i = CollectionPanel.panel_rect_for(view)
	return Rect2i(over.position.x, over.end.y + 2, over.size.x, 2 * PAD + HEAD_H + ROWS * ROW_H + (ROWS - 1) * GAP)


static func row_rect(i: int, view: Vector2i) -> Rect2i:
	var p: Rect2i = rect_for(view)
	return Rect2i(p.position + Vector2i(PAD, PAD + HEAD_H + i * (ROW_H + GAP)), Vector2i(p.size.x - 2 * PAD, ROW_H))


func _view() -> Vector2i:
	return Vector2i(get_viewport_rect().size)


func at(point: Vector2) -> StringName:
	for i: int in ids.size():
		if Rect2(row_rect(i, _view())).has_point(point):
			return ids[i]
	return &""


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouse:
		return
	var point: Vector2 = get_local_mouse_position()
	if event is InputEventMouseMotion:
		hovered = at(point)
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not at(point).is_empty():
		chosen.emit(at(point))
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible or player == null or not is_instance_valid(player):
		return
	var now: String = "%s|%s|%s|%d|%d|%s|%s" % [player.skills.choice, hovered, _said if Time.get_ticks_msec() < _said_until else "", waits(0), waits(1), lit(), Pad.on]
	if now != _shown:
		_shown = now
		queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var view: Vector2i = _view()
	var p: Rect2i = rect_for(view)
	draw_rect(Rect2(p), Hud.FILL)
	_frame(p, Hud.FRAME_DARK)
	_frame(p.grow(-1), Hud.FRAME)
	UiText.draw(self, p.position + Vector2i(PAD + 1, PAD - 1), NamesKo.choice_head(), UiText.GOLD)
	var said: String = _said if Time.get_ticks_msec() < _said_until else ""
	for i: int in ids.size():
		var id: StringName = ids[i]
		var r: Rect2i = row_rect(i, view)
		var worn: bool = not id.is_empty() and id == player.skills.choice
		draw_rect(Rect2(r), Hud.FILL if worn else CollectionPanel.CELL_DARK)
		_frame(r, Hud.SELECT if worn else UiText.INK if not id.is_empty() and id == hovered else Hud.FRAME_DARK)
		var is_open: bool = not id.is_empty() and waits(i) <= 0
		var tex: Texture2D = SkillIcons.texture_for(id) if is_open else SkillIcons.lock_texture()
		if tex != null:
			draw_texture(tex, Vector2(r.position + Vector2i(2, 2)))
		var text: String = NamesKo.skill(id) if not id.is_empty() else NamesKo.CHOICE_ROW_NONE
		if not said.is_empty() and not worn:
			UiText.draw(self, r.position + Vector2i(22, 4), said, Hud.SKILL_TEXT_REFUSED)
			said = ""
		else:
			UiText.draw(self, r.position + Vector2i(22, 4), text, UiText.INK if is_open else UiText.DIM)
			UiText.draw(self, Vector2i(r.end.x - 4, r.position.y + 4), says(i), UiText.GOLD if worn else UiText.INK if is_open and lit() else UiText.DIM, 2)


func _frame(r: Rect2i, color: Color) -> void:
	draw_rect(Rect2(Vector2(r.position) + Vector2(0.5, 0.5), Vector2(r.size) - Vector2.ONE), color, false, 1.0)
