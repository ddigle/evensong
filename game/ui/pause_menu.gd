class_name PauseMenu
extends CanvasLayer
## 2-2 (game-concept §14 "일시정지"): Esc in the game (no panel open) opens it, Esc or 계속하기 closes it. Offline the game stops under it
## (SceneTree.paused; this layer keeps running); in a session the host's world goes on (host authority: nothing may stop it, no
## Engine.time_scale), so it is only a cover and the local player stands (Player.ui_locked).
##   계속하기 / 설정 (SettingsPanel) / 저장하고 첫 화면으로 (a game the menu started: Main.to_title) / 저장하고 끝내기 (Main.request_close)
## 2-4, in a session: a client's 저장하고 방 나가기 and a host's 저장하고 방 닫기 go back to the start menu too. A host sees its addresses and the
## port for friends (AddressBox), and is asked first when others are in the room (they lose the connection). open_lost: a client the menu
## started lost its host; the game goes on alone (M1's rule), so this menu says so and offers the start menu.

signal resumed

const LAYER: int = 20

var main: Main
var _menu: PanelContainer
var _settings: SettingsPanel
var _cover: ColorRect
var _title: Label
var _to_title: Button
var _resume: Button
var _note: Label
var _addresses: AddressBox
## 2-4: the host's question before it closes the room, and what 방 닫기 does then.
var _ask: PanelContainer
var _ask_text: Label
var _ask_yes: Button
var _ask_then: Callable
var _locked_here: bool = false

## The settings file this game's menus change (2-4: also the joined addresses, JoinCover).
var settings: GameSettings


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
	_note = MenuTheme.label("", UiText.INK)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(190, 0)
	_note.visible = false
	box.add_child(_note)
	_resume = MenuTheme.button("계속하기", close)
	_resume.name = &"Resume"
	box.add_child(_resume)
	box.add_child(MenuTheme.button("설정", _open_settings))
	_to_title = MenuTheme.button("저장하고 첫 화면으로", _leave.bind(_go_to_title))
	_to_title.name = &"ToTitle"
	box.add_child(_to_title)
	var quit: Button = MenuTheme.button("저장하고 끝내기", _leave.bind(main.request_close))
	quit.name = &"Quit"
	box.add_child(quit)
	_addresses = AddressBox.new()
	_addresses.visible = false
	box.add_child(_addresses)
	_build_ask(holder)
	var flags: CliOptions = main.save_flags if main.save_flags != null else CliOptions.current()
	settings = GameSettings.load_from(GameSettings.file_for(flags.save_root()))
	_settings = SettingsPanel.new(settings)
	_settings.visible = false
	_settings.closed.connect(_close_settings)
	holder.add_child(_settings)


func _build_ask(holder: CenterContainer) -> void:
	_ask = PanelContainer.new()
	_ask.visible = false
	holder.add_child(_ask)
	var box: VBoxContainer = VBoxContainer.new()
	_ask.add_child(box)
	box.add_child(MenuTheme.label("방을 닫을까요?", UiText.GOLD))
	_ask_text = MenuTheme.label("")
	box.add_child(_ask_text)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	_ask_yes = MenuTheme.button("방 닫기", func() -> void: _ask_then.call())
	row.add_child(_ask_yes)
	row.add_child(MenuTheme.button("취소", _close_ask))


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_menu.visible = true
	_settings.visible = false
	_ask.visible = false
	_note.visible = false
	_resume.text = "계속하기"
	_title.text = "일시정지" if not main._in_session() else "메뉴 (세션은 계속됩니다)"
	# 2-2 review: only a game the menu started goes back to it (a flagged start's flags would carry into the next game).
	_to_title.visible = main.from_title
	_to_title.disabled = false
	_to_title.text = ["저장하고 첫 화면으로", "저장하고 방 닫기", "저장하고 방 나가기"][main.net.role]
	_addresses.visible = main.net.is_host()
	if main.net.is_host():
		_addresses.fill(RoomAddress.local_rows(), main.net.options.port)
	if not main._in_session():
		get_tree().paused = true
	elif main.player != null and is_instance_valid(main.player) and not main.player.ui_locked:
		main.player.ui_locked = true
		_locked_here = true
	_resume.grab_focus()


## 2-4: the host went and the game goes on alone (Main._on_net_ended has made it offline): say so, with the start menu one press away.
func open_lost() -> void:
	close()
	open()
	_title.text = "방이 닫혔거나 연결이 끊겼습니다"
	_note.text = "캐릭터는 저장했습니다. 혼자 계속할 수 있지만 이 월드는 저장되지 않습니다." if not main.character_name.is_empty() \
		else "혼자 계속할 수 있지만 저장되지 않습니다."
	_note.visible = true
	_resume.text = "혼자 계속하기"


## 2-4: leaving by `then`: a host with others in its room is asked first.
func _leave(then: Callable) -> void:
	var others: int = main.net.host.roster.count() - 1 if main.net.is_host() else 0
	if others <= 0:
		then.call()
		return
	_ask_then = then
	_ask_text.text = "함께 있는 %d명의 연결이 끊깁니다.\n월드와 내 캐릭터는 저장됩니다." % others
	_menu.visible = false
	_ask.visible = true
	_ask_yes.grab_focus()


func _close_ask() -> void:
	_ask.visible = false
	_menu.visible = true
	_resume.grab_focus()


func _go_to_title() -> void:
	_to_title.disabled = true
	if main.net.role == NetSession.Role.CLIENT:
		_title.text = "나가는 중…"  # the host confirms first (SessionClient.begin_leave, at most Config.NET_LEAVE_WAIT_TICKS)
	main.to_title()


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
	_resume.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"ui_cancel"):
		return
	if _ask.visible:
		get_viewport().set_input_as_handled()
		_close_ask()
	elif _menu.visible:
		get_viewport().set_input_as_handled()
		close()
