class_name AddressBox
extends VBoxContainer
## 2-4: what a host tells friends: this machine's useful addresses (RoomAddress.local_rows), each with 복사 (the text 들어가기 takes), and what a
## friend elsewhere needs. On the start menu's 방 열기 screen and in a host's pause menu.

## How long 복사 says 복사됨 (PROVISIONAL).
const COPIED_SEC: float = 1.5
const FAR_READY: String = "떨어져 있으면 둘 다 Tailscale 앱을 켜 두어야 합니다"
const FAR_NEEDS: String = "떨어져 있는 친구와는 둘 다 Tailscale 앱이 필요합니다"
## Where each works, where there is little room.
const SMALL: Dictionary[String, String] = {RoomAddress.TAILSCALE: "떨어진 친구", RoomAddress.LAN: "한집 친구"}

## In the pause menu the room's list stands beside it (NamesKo.ROOM_LINE_MAX_W).
var small: bool = false

var _rows: GridContainer
var _port: Label


func _init() -> void:
	add_child(MenuTheme.label("친구에게 알려 줄 주소", UiText.DIM))
	_rows = GridContainer.new()
	_rows.columns = 3
	_rows.add_theme_constant_override(&"h_separation", 6)
	_rows.add_theme_constant_override(&"v_separation", 2)
	add_child(_rows)
	_port = MenuTheme.label("", UiText.DIM)
	add_child(_port)


## Shows `rows` ([address, where it works]) for a room on `port`.
func fill(rows: Array[Array], port: int) -> void:
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for row: Array in rows:
		var text: String = RoomAddress.text_of(str(row[0]), port)
		var address: Label = MenuTheme.label(text)
		address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows.add_child(address)
		var where: String = str(row[1])
		if small and SMALL.has(where):
			where = SMALL[where]
		_rows.add_child(MenuTheme.label(where, UiText.DIM))
		var b: Button = MenuTheme.button("복사", Callable(), 44)
		b.pressed.connect(_copy.bind(b, text))
		_rows.add_child(b)
	_rows.visible = not rows.is_empty()
	# The port only where it is not the usual one, or without an address: a friend on this machine (127.0.0.1) or one who knows the address still needs it.
	var port_text: String = "\n포트 %d (UDP)" % port
	if rows.is_empty():
		_port.text = "쓸 수 있는 주소가 없습니다. Tailscale을 켜세요." + port_text
		return
	var far: bool = rows.any(func(row: Array) -> bool: return str(row[1]) == RoomAddress.TAILSCALE)
	_port.text = (FAR_READY if far else FAR_NEEDS).replace("둘 다 ", "둘 다\n" if small else "둘 다 ") + ("" if port == Config.DEFAULT_PORT else port_text)


func _copy(b: Button, text: String) -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(text)
	b.text = "복사됨"
	await get_tree().create_timer(COPIED_SEC, true).timeout
	if is_instance_valid(b):
		b.text = "복사"
