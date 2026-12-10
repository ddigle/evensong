extends SceneTree
## 2-4: plays the start menu as a person does (mouse clicks and keys pushed into the window), in its own process:
##   godot [--headless] --path game --script res://tests/fixtures/menu_driver.gd -- --title --save-dir=<dir> --drive=<steps file>
## One step a line (tests/test_net_menu.gd):
##   click:<text>       the first visible, enabled button whose text starts so (waits until there is one)
##   type:<text>        typed into the field that has the focus (over what is selected); clear empties it
##   key:<name>         a key (Escape, Enter, Tab ...)
##   see:<text>         waits until a visible label or button holds the text
##   unseen:<text>      none does now
##   field:<text>       the visible field (LineEdit) holds exactly this
##   screen:<name>      waits for the start menu on that TitleMenu.Screen
##   play               waits until the local player is in the game, in a session or alone
##   players:<n>        waits until this session has n players
##   frames:<n>         waits
##   port:<n>           the port 방 열기 uses
##   mark:<file> / wait:<file>     writes / waits for a file
##   shot:<file.png>    the window (not headless)
##   quit
## Prints "DRIVE ok <step>" or "DRIVE FAIL <step>" and then quits 0 / 9.

const STEP_SEC: float = 25.0
const EXIT_FAILED: int = 9


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/title.tscn")
	await process_frame
	await process_frame
	var path: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--drive="):
			path = a.trim_prefix("--drive=")
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		var step: String = line.strip_edges()
		if step.is_empty() or step.begins_with("#"):
			continue
		if not await _step(step.get_slice(":", 0), step.substr(step.find(":") + 1) if step.contains(":") else ""):
			print("DRIVE FAIL %s | on screen: %s" % [step, " / ".join(_texts())])
			quit(EXIT_FAILED)
			return
		print("DRIVE ok %s" % step)
	quit(0)


func _step(what: String, arg: String) -> bool:
	match what:
		"click":
			if not await _until(func() -> bool: return _button(arg) != null):
				return false
			await process_frame  # the containers have placed it
			var at: Vector2 = _button(arg).get_global_rect().get_center()
			for pressed: bool in [true, false]:
				var e: InputEventMouseButton = InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = pressed
				e.position = at
				e.global_position = at
				root.push_input(e, true)
				await process_frame
		"type":
			for i: int in arg.length():
				var k: InputEventKey = InputEventKey.new()
				k.unicode = arg.unicode_at(i)
				k.pressed = true
				root.push_input(k, true)
			await process_frame
		"clear":
			var field: LineEdit = _field()
			if field == null:
				return false
			field.clear()
		"key":
			for pressed: bool in [true, false]:
				var k: InputEventKey = InputEventKey.new()
				k.keycode = OS.find_keycode_from_string(arg)
				k.physical_keycode = k.keycode
				k.pressed = pressed
				root.push_input(k, true)
				await process_frame
		"see":
			return await _until(func() -> bool: return _sees(arg))
		"unseen":
			return not _sees(arg)
		"field":
			return _field() != null and _field().text == arg
		"screen":
			return await _until(func() -> bool:
				var t: TitleMenu = current_scene as TitleMenu
				return t != null and t.is_node_ready() and TitleMenu.Screen.keys()[t.screen] == arg)
		"play":
			return await _until(func() -> bool:
				var m: Main = current_scene as Main
				return m != null and m.player != null and m.get_node_or_null(^"JoinCover") == null)
		"players":
			return await _until(func() -> bool:
				var m: Main = current_scene as Main
				return m != null and m.net.members.size() == arg.to_int())
		"frames":
			for i: int in arg.to_int():
				await process_frame
		"port":
			(current_scene as TitleMenu).room_port = arg.to_int()
		"mark":
			FileAccess.open(arg, FileAccess.WRITE).store_string("1")
		"wait":
			return await _until(func() -> bool: return FileAccess.file_exists(arg))
		"shot":
			await RenderingServer.frame_post_draw
			return root.get_texture().get_image().save_png(arg) == OK
		"quit":
			quit(0)
		_:
			return false
	return true


func _until(ready: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(STEP_SEC * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var done: bool = ready.call()
		if done:
			return true
		await process_frame
	return false


## The visible controls in the window, in tree order.
func _visible(n: Node, out: Array[Control]) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c as CanvasLayer).visible:
			continue
		if c is Control:
			if not (c as Control).visible:
				continue
			out.append(c as Control)
		_visible(c, out)


func _button(text: String) -> Button:
	var all: Array[Control] = []
	_visible(root, all)
	for c: Control in all:
		if c is Button and not (c as Button).disabled and (c as Button).text.begins_with(text):
			return c as Button
	return null


func _field() -> LineEdit:
	var all: Array[Control] = []
	_visible(root, all)
	for c: Control in all:
		if c is LineEdit:
			return c as LineEdit
	return null


func _texts() -> PackedStringArray:
	var all: Array[Control] = []
	var out: PackedStringArray = []
	_visible(root, all)
	for c: Control in all:
		if c is Label and not (c as Label).text.is_empty():
			out.append((c as Label).text.replace("\n", " "))
		elif c is Button:
			out.append("[%s]" % (c as Button).text)
	return out


func _sees(text: String) -> bool:
	for t: String in _texts():
		if t.contains(text):
			return true
	return false
