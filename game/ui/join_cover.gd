class_name JoinCover
extends CanvasLayer
## 2-4: a join started from the start menu: over the game (whose world is not the host's yet) until the host lets this player in, "접속 중…"
## in the menu's look with the address and 취소 (Esc too: Main.to_title gives the join up). Then it goes and the address is remembered
## (GameSettings.addresses). No answer within Config.NET_CONNECT_TIMEOUT_SEC ends the session (SessionClient.before_tick), and Main goes
## back to the menu with the reason.

const LAYER: int = 30  # over the HUD and the pause menu

var main: Main
var _state: Label


func _init(p_main: Main) -> void:
	main = p_main
	name = &"JoinCover"
	layer = LAYER


func _ready() -> void:
	var back: ColorRect = ColorRect.new()
	back.color = MenuTheme.BG
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	TitleMenu.add_name(self)
	var holder: CenterContainer = CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.offset_top = TitleMenu.NAME_HEIGHT
	holder.theme = MenuTheme.get_theme()
	add_child(holder)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(200, 0)
	holder.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	panel.add_child(box)
	_state = MenuTheme.label("접속 중…", UiText.GOLD)
	box.add_child(_state)
	box.add_child(MenuTheme.label(RoomAddress.text_of(main.save_flags.join_address, main.save_flags.port)))
	var cancel: Button = MenuTheme.button("취소", main.to_title)
	cancel.name = &"Cancel"
	box.add_child(cancel)
	cancel.grab_focus()
	main.net.local_player_ready.connect(_on_in, CONNECT_ONE_SHOT)


func _process(_delta: float) -> void:
	if main.net.client != null and main.net.client.connected_usec > 0:
		_state.text = "월드를 받는 중…"


func _on_in(_p: Player) -> void:
	var s: GameSettings = main.pause_menu.settings
	s.remember_address(RoomAddress.text_of(main.save_flags.join_address, main.save_flags.port))
	s.save()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		main.to_title()
