class_name MenuTheme
extends RefCounted
## 2-2: the look of the start menu, the settings and the pause menu (Godot controls on the 480x270 canvas): Galmuri9 at its pixel size
## (UiText), dark wood panels with a thin frame, gold when hovered or focused. Colours from brief §4 (base and faith rows). PROVISIONAL.

const BG: Color = Color(0.07, 0.05, 0.06)
const PANEL: Color = Color(0.13, 0.09, 0.08, 0.96)
const FRAME: Color = Color(0.42, 0.30, 0.21)
const BUTTON: Color = Color(0.18, 0.12, 0.10)
const BUTTON_HOVER: Color = Color(0.25, 0.17, 0.12)
const DISABLED_INK: Color = Color(0.45, 0.40, 0.36)
const ERROR_INK: Color = Color(0.93, 0.45, 0.36)

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _make()
	return _theme


static func _box(fill: Color, frame: Color, h: int = 6, v: int = 2) -> StyleBoxFlat:
	var b: StyleBoxFlat = StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = frame
	b.set_border_width_all(1)
	b.content_margin_left = h
	b.content_margin_right = h
	b.content_margin_top = v
	b.content_margin_bottom = v
	b.anti_aliasing = false
	return b


static func _make() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = UiText.FONT
	t.default_font_size = UiText.SIZE
	for type: StringName in [&"Button", &"Label", &"LineEdit", &"CheckBox"]:
		t.set_color(&"font_color", type, UiText.INK)
		t.set_color(&"font_hover_color", type, UiText.GOLD)
		t.set_color(&"font_focus_color", type, UiText.GOLD)
		t.set_color(&"font_pressed_color", type, UiText.GOLD)
		t.set_color(&"font_disabled_color", type, DISABLED_INK)
	t.set_stylebox(&"normal", &"Button", _box(BUTTON, FRAME))
	t.set_stylebox(&"hover", &"Button", _box(BUTTON_HOVER, UiText.GOLD))
	t.set_stylebox(&"pressed", &"Button", _box(BUTTON_HOVER, UiText.GOLD))
	t.set_stylebox(&"focus", &"Button", _box(Color(0, 0, 0, 0), UiText.GOLD))
	t.set_stylebox(&"disabled", &"Button", _box(BUTTON, Color(FRAME, 0.5)))
	t.set_stylebox(&"normal", &"LineEdit", _box(Color(0.05, 0.03, 0.03), FRAME, 4, 2))
	t.set_stylebox(&"focus", &"LineEdit", _box(Color(0, 0, 0, 0), UiText.GOLD, 4, 2))
	t.set_color(&"caret_color", &"LineEdit", UiText.GOLD)
	t.set_color(&"font_placeholder_color", &"LineEdit", DISABLED_INK)
	t.set_stylebox(&"panel", &"PanelContainer", _box(PANEL, FRAME, 8, 6))
	t.set_stylebox(&"panel", &"Panel", _box(PANEL, FRAME, 8, 6))
	t.set_stylebox(&"slider", &"HSlider", _box(Color(0.05, 0.03, 0.03), FRAME, 0, 2))
	t.set_stylebox(&"grabber_area", &"HSlider", _box(FRAME, FRAME, 0, 2))
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", _box(UiText.GOLD, UiText.GOLD, 0, 2))
	t.set_constant(&"separation", &"VBoxContainer", 3)
	t.set_constant(&"separation", &"HBoxContainer", 4)
	return t


static func label(text: String, color: Color = UiText.INK) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_color_override(&"font_color", color)
	return l


## 2-4: `text` broken into lines at most `width` px wide, at spaces only (a Label's own wrapping also breaks inside Korean words).
static func wrap(text: String, width: int) -> String:
	var out: String = ""
	var line: String = ""
	for word: String in text.split(" "):
		var longer: String = word if line.is_empty() else line + " " + word
		if not line.is_empty() and UiText.width(longer) > width:
			out += line + "\n"
			line = word
		else:
			line = longer
	return out + line


static func button(text: String, on_press: Callable, min_width: int = 0) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 0)
	b.pressed.connect(Sfx.ui.bind(&"select"))  # 2-3
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b
