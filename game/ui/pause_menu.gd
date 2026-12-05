class_name PauseMenu
extends CanvasLayer
## 2-2 (game-concept §14 "일시정지"): Esc in the game (no panel open) opens it, Esc or 계속하기 closes it. Offline the game stops under it
## (SceneTree.paused; this layer keeps running); in a session the host's world goes on (host authority: nothing may stop it, no
## Engine.time_scale), so it is only a cover and the local player stands (Player.ui_locked).
##   계속하기 / 설정 (SettingsPanel) / 저장하고 첫 화면으로 (offline only: Main.to_title) / 저장하고 끝내기 (Main.request_close)

signal resumed

const LAYER: int = 20

var main: Main
var _menu: PanelContainer
var _settings: SettingsPanel
var _cover: ColorRect
var _title: Label
var _to_title: Button
var _locked_here: bool = false


func _init(p_main: Main) -> void:
	main = p_main
	name = &"PauseMenu"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_cover = ColorRect.new()
	_cover.color = Color(0.02, 0.01, 0.02, 0.6)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_cover)
	var holder: CenterContainer = CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.theme = MenuTheme.get_theme()
	add_child(holder)
	_menu = PanelContainer.new()
	_menu.custom_minimum_size = Vector2(150, 0)
	holder.add_child(_menu)
	var box: VBoxContainer = VBoxContainer.new()
	_menu.add_child(box)
	_title = MenuTheme.label("일시정지", UiText.GOLD)
	box.add_child(_title)
	var resume: Button = MenuTheme.button("계속하기", close)
	resume.name = &"Resume"
	box.add_child(resume)
	box.add_child(MenuTheme.button("설정", _open_settings))
	_to_title = MenuTheme.button("저장하고 첫 화면으로", main.to_title)
	box.add_child(_to_title)
	box.add_child(MenuTheme.button("저장하고 끝내기", main.request_close))
	var flags: CliOptions = main.save_flags if main.save_flags != null else CliOptions.current()
	_settings = SettingsPanel.new(GameSettings.load_from(GameSettings.file_for(flags.save_root())))
	_settings.visible = false
	_settings.closed.connect(_close_settings)
	holder.add_child(_settings)


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_menu.visible = true
	_settings.visible = false
	_title.text = "일시정지" if not main._in_session() else "메뉴 (세션은 계속됩니다)"
	# 2-2 review: only a game the menu started goes back to it (a flagged start's flags would carry into the next game).
	_to_title.visible = not main._in_session() and main.from_title
	if not main._in_session():
		get_tree().paused = true
	elif main.player != null and is_instance_valid(main.player) and not main.player.ui_locked:
		main.player.ui_locked = true
		_locked_here = true
	(_menu.find_child("Resume", true, false) as Button).grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	if _locked_here and main.player != null and is_instance_valid(main.player):
		main.player.ui_locked = false
	_locked_here = false
	resumed.emit()


func _open_settings() -> void:
	_menu.visible = false
	_settings.visible = true


func _close_settings() -> void:
	_settings.visible = false
	_menu.visible = true
	(_menu.find_child("Resume", true, false) as Button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _menu.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
