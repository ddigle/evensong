class_name PauseMenu
extends CanvasLayer
## 2-2 (game-concept §14 "일시정지"): Esc in the game (no panel open) opens it, Esc or 계속하기 closes it. Offline the game stops under it
## (SceneTree.paused; this layer keeps running); in a session the host's world goes on (host authority: nothing may stop it, no
## Engine.time_scale), so it is only a cover and the local player stands (Player.ui_locked).
##   계속하기 / 설정 (SettingsPanel) / 저장하고 첫 화면으로 (a game the menu started: Main.to_title) / 저장하고 게임 끄기 (Main.request_close)
## 2-4, in a session: a client's 저장하고 방 나가기 and a host's 저장하고 방 닫기 go back to the start menu too. A host sees its addresses
## for friends (AddressBox), and is asked first when others are in the room (they lose the connection). open_lost: a client the menu
## started lost its host; the game goes on alone (M1's rule), so this menu says so and offers the start menu.
## open_unsaved: the save on the way out failed, so the game is still here: try again, leave all the same, or go on playing.

signal resumed

const UNSAVED_WHY: String = "디스크가 가득 찼거나 다른 프로그램이 저장 파일을 쓰고 있을 수 있습니다. 그냥 나가면 마지막 저장 뒤의 진행이 사라집니다."
const UNSAVED_SINCE: String = "이 월드나 캐릭터를 다른 창에서 이어서 하고 저장했습니다. 그 저장을 지키려고 이 창의 것은 저장하지 않습니다."
const LAYER: int = 20
const NOTE_WIDTH: int = 190
## Playtest together-7: px between the buttons and the room's list beside them (PROVISIONAL: a word's gap at Galmuri9).
const ROOM_GAP: int = 12

var main: Main
var _menu: PanelContainer
var _settings: SettingsPanel
var _cover: ColorRect
var _title: Label
var _to_title: Button
var _resume: Button
var _note: Label
var _dies: bool = false  # _note says that leaving now is a death
## Playtest together-7: who is in the room (a session only).
var _room: Label
var _addresses: AddressBox
## 2-4: the host's question before it closes the room, and what 방 닫기 does then.
var _ask: PanelContainer
var _ask_text: Label
var _ask_no: Button
var _ask_then: Callable
## The save on the way out failed: the question, and how the player was leaving.
var _unsaved: PanelContainer
var _unsaved_why: Label
var _unsaved_retry: Button
var _unsaved_leave: Button
var _unsaved_stay: Button
var _unsaved_then: Callable
var _locked_here: bool = false
## The use button went down in here (a click on a slider, a button) and is still down.
var _pressed_here: bool = false

## The settings file this game's menus change (2-4: also the joined addresses, JoinCover).
var settings: GameSettings
var _applied: bool = false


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
	var row: HBoxContainer = HBoxContainer.new()  # playtest together-7: the buttons, then (in a session) the room's list beside them
	row.add_theme_constant_override(&"separation", ROOM_GAP)
	_menu.add_child(row)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # alone, as wide as the panel: it was bare to the right of the buttons
	row.add_child(box)
	_title = MenuTheme.label("일시정지", UiText.GOLD)
	box.add_child(_title)
	_note = MenuTheme.label("", UiText.INK)
	_note.visible = false
	box.add_child(_note)
	_room = MenuTheme.label("", UiText.INK)
	_room.name = &"Room"
	_room.visible = false
	_room.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_room)
	_resume = MenuTheme.button("계속하기", close)
	_resume.name = &"Resume"
	box.add_child(_resume)
	box.add_child(MenuTheme.button("설정", _open_settings))
	_to_title = MenuTheme.button("저장하고 첫 화면으로", _leave.bind(_go_to_title))
	_to_title.name = &"ToTitle"
	box.add_child(_to_title)
	var quit: Button = MenuTheme.button("저장하고 게임 끄기", _leave.bind(main.request_close))
	quit.name = &"Quit"
	box.add_child(quit)
	_addresses = AddressBox.new()
	_addresses.small = true
	_addresses.visible = false
	box.add_child(_addresses)
	_build_ask(holder)
	_build_unsaved(holder)
	_focus_on_hover(holder)
	var flags: CliOptions = main.save_flags if main.save_flags != null else CliOptions.current()
	settings = GameSettings.load_from(GameSettings.file_for(flags.save_root()), main.from_title)
	_settings = SettingsPanel.new(settings)
	_settings.visible = false
	_settings.closed.connect(_close_settings)
	holder.add_child(_settings)


## Playtest 12-11 (start-14): the button under the mouse takes the keys' focus, so one button is lit, not one by the keys and one by the mouse.
static func _focus_on_hover(under: Node) -> void:
	for n: Node in under.find_children("*", "Button", true, false):
		var b: Button = n as Button
		b.mouse_entered.connect(b.grab_focus)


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
	row.add_child(MenuTheme.button("방 닫기", func() -> void: _ask_then.call()))
	_ask_no = MenuTheme.button("취소", _close_ask)
	row.add_child(_ask_no)


func _build_unsaved(holder: CenterContainer) -> void:
	_unsaved = PanelContainer.new()
	_unsaved.name = &"Unsaved"
	_unsaved.visible = false
	holder.add_child(_unsaved)
	var box: VBoxContainer = VBoxContainer.new()
	_unsaved.add_child(box)
	box.add_child(MenuTheme.label("저장하지 못했습니다", MenuTheme.ERROR_INK))
	_unsaved_why = MenuTheme.label("")
	box.add_child(_unsaved_why)
	_unsaved_retry = MenuTheme.button("다시 저장하고 나가기", func() -> void: _unsaved_then.call())
	_unsaved_retry.name = &"Retry"
	box.add_child(_unsaved_retry)
	_unsaved_leave = MenuTheme.button("저장하지 않고 나가기", func() -> void: main.leave_unsaved(_unsaved_then))
	_unsaved_leave.name = &"LeaveUnsaved"
	box.add_child(_unsaved_leave)
	_unsaved_stay = MenuTheme.button("돌아가기", _close_unsaved)
	_unsaved_stay.name = &"Stay"
	box.add_child(_unsaved_stay)


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_pressed_here = false
	_menu.visible = true
	_settings.visible = false
	_ask.visible = false
	_unsaved.visible = false
	_note.visible = false
	_resume.text = "계속하기"
	_title.text = "일시정지" if not main._in_session() else "메뉴 (게임은 계속됩니다)"
	# 2-2 review: only a game the menu started goes back to it (a flagged start's flags would carry into the next game).
	_to_title.visible = main.from_title
	_to_title.disabled = false
	_to_title.text = ["저장하고 첫 화면으로", "저장하고 방 닫기", "저장하고 방 나가기"][main.net.role]
	_addresses.visible = main.net.is_host()
	if main.net.is_host():
		_addresses.fill(RoomAddress.local_rows(), main.net.options.port)
	_dies = false
	_warn()
	refresh_room()
	if not main._in_session():
		get_tree().paused = true
	elif main.player != null and is_instance_valid(main.player) and not main.player.ui_locked:
		main.player.ui_locked = true
		_locked_here = true
	_resume.grab_focus()


## The open menu of a session: the game goes on behind it, and the player may go down or be helped up meanwhile.
func _process(_delta: float) -> void:
	if visible and _menu.visible and main._in_session():
		_warn()


func _warn() -> void:
	var dies: bool = _leaving_dies()
	if dies == _dies:
		return
	_dies = dies
	_note.text = MenuTheme.wrap("지금 나가면 죽은 것으로 치고 재료·소모품의 절반을 전투불능이 된 자리의 가방에 떨어뜨립니다.", NOTE_WIDTH)
	_note.visible = dies


## Playtest 12-11 (p2-menus-1a): whether leaving now (저장하고 게임 끄기, 첫 화면으로, 방 나가기) is a death: the player is down and
## Config.LEAVE_WHILE_DOWN_DIES holds where it leaves from (Main.die_if_down offline in a world a file keeps; SessionHost.die_on_leave for
## the host's own player and for a client's LEAVE). Said when the menu opens.
func _leaving_dies() -> bool:
	var p: Player = main.player
	if not Config.LEAVE_WHILE_DOWN_DIES or p == null or not is_instance_valid(p) or p.vitals.life != Vitals.Life.DOWN:
		return false
	return main._in_session() or not main.world_name.is_empty()


## Playtest together-7: who is in the room, one line each in slot order (NamesKo.room_line), as session `s` has them.
static func room_rows(s: NetSession) -> PackedStringArray:
	var out: PackedStringArray = []
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		var name: String = s.names.get(slot, "")
		var deed: StringName = s.deeds.get(slot, &"")
		out.append(NamesKo.room_line(name, m.class_id, m == s.local, deed))
	return out


## Playtest together-7: the room's list beside the buttons while in a session (Main calls it again when someone comes or goes while it is open).
func refresh_room() -> void:
	var on: bool = main._in_session() and not main.net.members.is_empty()
	_room.visible = on
	if on:
		var rows: PackedStringArray = room_rows(main.net)
		_room.text = "함께 있는 사람 %d명\n%s" % [rows.size(), "\n".join(rows)]


## 2-4: the host went and the game goes on alone (Main._on_net_ended has made it offline): say so, with the start menu one press away.
## `saved`: whether the character was written then.
func open_lost(saved: bool) -> void:
	close()
	open()
	_title.text = "방이 닫혔거나 연결이 끊겼습니다"
	_note.text = MenuTheme.wrap(("캐릭터는 저장했습니다." if saved else "캐릭터를 저장하지 못했습니다. 나갈 때 다시 저장합니다.")
		+ " 혼자 계속할 수 있지만 이 월드는 저장되지 않습니다.", NOTE_WIDTH)
	_note.visible = true
	_resume.text = "혼자 계속하기"


## The save on the way out failed (Main._saved_to_leave): `then` leaves again. A session that is over leaves no game to go back to: the tree
## stops, and the ways out are the only ones. `since`: the same save was gone on with in another window (SaveStore.WRITTEN_SINCE): trying again
## cannot help.
func open_unsaved(then: Callable, since: bool = false) -> void:
	open()
	_unsaved_then = then
	_menu.visible = false
	_unsaved.visible = true
	_unsaved_stay.visible = not _over()
	if _over():
		get_tree().paused = true
	_unsaved_why.text = MenuTheme.wrap(UNSAVED_SINCE if since else UNSAVED_WHY, NOTE_WIDTH)
	_unsaved_retry.visible = not since
	(_unsaved_leave if since else _unsaved_retry).grab_focus()


func _close_unsaved() -> void:
	main.stay()
	open()


## Whether the session this game was in has ended (a client that lost its host and went on alone is offline: not over).
func _over() -> bool:
	return main._in_session() and main.net.over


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
	_ask_no.grab_focus()  # a second Enter must not cut everyone off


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
	if main.player != null and is_instance_valid(main.player):
		main.player.take_presses()
		if _pressed_here:
			main.player.take_hold()
	resumed.emit()


## In a game started by flags nothing of the settings file is in effect until its owner opens this panel: then all of it is, as the panel says
## (it showed keys the game did not have, and moving one slider changed them all).
func _open_settings() -> void:
	if not main.from_title and not _applied:
		_applied = true
		settings.apply()
	_menu.visible = false
	_settings.visible = true
	_settings.take_focus()  # loop 12-24: the button that had it is hidden now, and the arrows had nothing to start from


func _close_settings() -> void:
	_settings.visible = false
	_menu.visible = true
	_resume.grab_focus()


## Closed by a key with that button still down, it is no blow: one held since before the menu goes on, this one not before it is pressed anew.
func _input(event: InputEvent) -> void:
	if visible and event.is_action(&"use_item"):
		_pressed_here = event.is_pressed()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"ui_cancel"):
		return
	if _ask.visible:
		get_viewport().set_input_as_handled()
		_close_ask()
	elif _unsaved.visible:
		get_viewport().set_input_as_handled()
		if _unsaved_stay.visible:
			_close_unsaved()
	elif _menu.visible:
		get_viewport().set_input_as_handled()
		close()
