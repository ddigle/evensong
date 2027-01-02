class_name TitleMenu
extends Control
## 2-2 (game-concept §14 "시작 메뉴(월드·캐릭터 만들기와 고르기)", 판정 "명령줄 없이 혼자 시작하는가"): the root of scenes/title.tscn, the
## project's main scene. With any command-line flag (tests, bots, sessions, screenshots: CliOptions.wants_title) it hands over to
## scenes/main.tscn at once, as the game started before; with none (or --title) it is the start menu:
##   첫 화면: 시작하기 / 설정 / 게임 끄기
##   캐릭터 고르기: the saved characters (name · class; one that does not load is shown and cannot be picked), 새 캐릭터, 지우기 (twice; R91: one that
##     holds a boss's relic asks once more, with what goes with it)
##   새 캐릭터: name, class (● §2: fixed for good), hair and outfit colour (● brief §5.6 R64, BodyColors) with a walking preview
##   어떻게 할까요 (2-4): 혼자 하기 / 방 열기 / 들어가기
##   월드 고르기 (혼자 하기, 방 열기): the saved worlds (name · seed), 새 월드 (name, seed: empty = a random one), 지우기 (twice)
##   방 열기 (2-4): what to tell friends (AddressBox), then start as the host (2-4c: a room has everything a world played alone has)
##   들어가기 (2-4): the address (RoomAddress.parse), the last ones joined (GameSettings.addresses)
## Starting makes a Main with save flags as --world / --character / --class / --seed / --hair / --outfit and (2-4) --host / --join would give
## (Main.save_flags), in the saves' folder (--save-dir, else Config.SAVE_DIR_DEFAULT): the one way a game starts. 2-4: a session that does
## not start comes back here (Main.to_title) to the room or the address it was started from (`attempt`), with the reason (RoomText). The
## menu loads the settings file (GameSettings) and applies it before anything starts.
## Names: the save names' rules (SaveStore: a-z 0-9 _ - and, R83, Hangul syllables), so the menu says 한글·영문 소문자·숫자.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const LIST_ROWS: int = 7
const NAME_HEIGHT: int = 40
## 2-4: how wide the lines of the room and address screens' texts are.
const TEXT_WIDTH: int = 274
## PROVISIONAL (by eye): the room of the figure in the character maker, and how far down its feet are. A small one stands in the middle of it. A tall one's
## blade reaches 47 px to the left of it at rest and what it leaves in the air (SwingArc) 89 to the right: it stands TALL_X in.
const STAGE: Vector2 = Vector2(72, 96)
const STAGE_TALL: Vector2 = Vector2(136, 96)
const TALL_X: float = 50.0
const FEET_Y: float = 86.0
## A save in the lists that does not load; one that is whole and that only this build cannot read (a newer one wrote it: _why_not).
const NOT_LOADING: String = "열 수 없음"
const OTHER_BUILD: String = "이 버전으로는 열 수 없음"
## R91 (사람이 정함): said before a character that holds a boss's relic is deleted ({relic} with its particle): the boss does not come back.
const RELIC_GOES: String = "이 캐릭터가 {relic} 가지고 있습니다. 지우면 함께 사라집니다. 우두머리는 다시 나오지 않으므로 그 월드의 제단을 더 올리지 못할 수 있습니다."
const NOT_DELETED: String = "지우지 못했습니다. 다른 프로그램이 저장 파일을 쓰고 있습니다. 잠시 뒤 다시 해 보세요."

## cut_name
const NAME_W: int = 170
const NAME_TAIL: int = 5

enum Screen { MAIN, CHARACTERS, NEW_CHARACTER, WORLDS, NEW_WORLD, SETTINGS, MODE, ROOM, JOIN, RELIC }


## 2-4: a session being started from the menu: what was picked, so a failed start comes back to the same screen (a new character has no
## file to pick again yet).
class Attempt:
	extends RefCounted
	var screen: Screen = Screen.JOIN
	var character: String = ""
	var new_class: String = ""
	var hair: int = 0
	var outfit: int = 0
	var world: String = ""
	var world_seed: int = 0
	var address: String = ""


## 2-2 review: why the last start from the menu was refused (Main._refuse_start) or its session ended (2-4, Main.to_title), shown once.
static var last_error: String = ""
## 2-4: the session start under way, until it is played (Main.to_title) or come back from.
static var attempt: Attempt = null
## Only the first title of the process forwards a flagged start to the game (coming back from the pause menu stays here).
static var _booted: bool = false

## PROVISIONAL (by eye): the first screen's column at the left, over the night village (TitleBack): its edge, the big name's top, its buttons'.
const COLUMN_X: int = 34
const BIG_NAME_Y: int = 52
const COLUMN_Y: int = 132

var screen: Screen = Screen.MAIN
var store: SaveStore
var settings: GameSettings
var save_root: String = ""
## --no-save given with --title: every game started from here has it too.
var _no_save: bool = false
## The character picked (or made) for the world screen.
var picked_character: String = ""
var new_class: String = ""
var new_hair: int = 0
var new_outfit: int = 0
## 2-4: the worlds are picked for 방 열기; the room's world (and a new one's seed) and port.
var hosting: bool = false
var room_world: String = ""
var room_seed: int = 0
var room_port: int = Config.DEFAULT_PORT
## The Main this menu started (tests).
var started: Main = null
## Tests: the flags to read in place of this process's (their --save-dir), set before the menu enters the tree.
var options_override: CliOptions = null

var _screens: Dictionary[Screen, Control] = {}
var _char_list: VBoxContainer
var _world_list: VBoxContainer
var _char_list_error: Label
var _world_list_error: Label
var _char_name: LineEdit
var _world_name: LineEdit
var _world_seed: LineEdit
var _char_error: Label
var _world_error: Label
var _world_title: Label
var _class_buttons: Dictionary[String, Button] = {}
## Playtest 12-11: the picked class's two lines (NamesKo.class_info).
var _class_role: Label
var _class_only: Label
var _hair_label: Label
var _outfit_label: Label
var _preview: Character
var _stage: Control  # it stands on
var _peek: ClassPeek
var _walked: Vector2 = Vector2.ZERO  # how far it has gone on its spot (px)
var _settings_panel: SettingsPanel
var _back: TitleBack
var _small_name: Control
var _armed_delete: String = ""
## Playtest 12-11 (p2-menus-4): the 지우기 that asks now (one at a time).
var _armed_button: Button = null
## R91: the character the RELIC screen asks about, its name and what goes with it.
var _relic_character: String = ""
var _relic_title: Label
var _relic_text: Label
var _mode_title: Label
var _new_world_go: Button
var _world_afresh: Label
var _room_title: Label
var _room_addresses: AddressBox
var _room_error: Label
var _join_title: Label
var _join_address: LineEdit
var _join_recent: GridContainer
var _join_recent_label: Label
var _join_error: Label
var _join_go: Button
## 2-4: 들어가기's 다른 캐릭터: the next character picked goes straight back to the address.
var _pick_for_join: bool = false


func _ready() -> void:
	if DriverPick.leaving:
		process_mode = Node.PROCESS_MODE_DISABLED
		return
	ItemDB.set_trial(false)
	var options: CliOptions = options_override if options_override != null else CliOptions.current()
	if not _booted:
		_booted = true
		if not options.wants_title():
			_forward.call_deferred()
			return
	save_root = options.save_root()
	_no_save = options.no_save
	store = SaveStore.new(save_root)
	settings = GameSettings.load_from(GameSettings.file_for(save_root))
	settings.apply()
	settings.apply_window(true)
	if GameSettings.broken:
		GameSettings.broken = false
		last_error = (last_error + " " if not last_error.is_empty() else "") + "설정 파일이 깨져 %s 설정으로 시작합니다." % ("처음" if GameSettings.broken_none_before else "그 전")
	elif GameSettings.held:
		GameSettings.held = false
		last_error = (last_error + " " if not last_error.is_empty() else "") + "다른 프로그램이 설정 파일을 쓰고 있어 %s 설정으로 시작합니다." % ("처음" if GameSettings.broken_none_before else "그 전")
	add_child(Sfx.new(false))  # 2-3: the buttons' clicks
	add_child(Pad.new())  # R89: whether a controller is in hand (its buttons are Godot's ui_* here)
	theme = MenuTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().set_auto_accept_quit(true)  # back from a game (Main._owns_close): the window's close button quits here
	get_window().title = str(ProjectSettings.get_setting("application/config/name"))
	var error: String = last_error if attempt != null else ""  # the first screen shows it otherwise (_build_main)
	if attempt != null:
		last_error = ""
	_build()
	if attempt != null:
		_come_back(attempt, error)
		attempt = null
	else:
		show_screen(Screen.MAIN)
	_read_ahead()


## Where new worlds have the river village its pictures are read while the player is here, from when this screen can be seen; and everywhere what a fight is drawn with.
func _read_ahead() -> void:
	Ready3D.read_ahead(get_tree())
	if Village.new_kind == Village.Kind.RIVER:
		await RenderingServer.frame_post_draw
		Town3D.ask()


## The tall figure in the maker walks on its spot, towards who looks at it: its steps go by the way it goes (TallGait), not by the clock as the small body's.
func _process(delta: float) -> void:
	if screen != Screen.NEW_CHARACTER or _preview == null or _preview.tall == null:
		return
	_walked += Vector2.DOWN * MAKER_WALK * delta
	_preview.tall.gait.used = MAKER_WALK
	_preview.tall.went(_walked, delta, Vector2.DOWN, false)


## 2-4: a session that did not start: its screen as it was, with why.
func _come_back(a: Attempt, error: String) -> void:
	picked_character = a.character
	new_hair = a.hair
	new_outfit = a.outfit
	set_new_class(a.new_class)
	hosting = a.screen == Screen.ROOM
	room_world = a.world
	room_seed = a.world_seed
	show_screen(a.screen)
	_say(_room_error if hosting else _join_error, error)
	if a.screen == Screen.JOIN:
		_join_address.text = a.address


## A flagged start: the game as before (main.tscn becomes the current scene, so its close button saves: Main._owns_close).
func _forward() -> void:
	get_tree().change_scene_to_file(SfxTour.SCENE if CliOptions.current().sfx_tour else MAIN_SCENE)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MenuTheme.BG)  # until the picture is there


# --- building ---------------------------------------------------------------------------------------------------------------------


## The game's name at the top left (2-4: JoinCover's too).
static func add_name(to: Node) -> void:
	var title: Label = MenuTheme.label("이븐송", UiText.GOLD)
	title.position = Vector2(20, 14)
	title.theme = MenuTheme.get_theme()
	to.add_child(title)
	var sub: Label = MenuTheme.label("아홉 등불", UiText.DIM)
	sub.position = Vector2(20, 28)
	sub.theme = MenuTheme.get_theme()
	to.add_child(sub)


func _build() -> void:
	_back = TitleBack.new()
	add_child(_back)
	_small_name = Control.new()
	_small_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_small_name)
	add_name(_small_name)
	_screens[Screen.MAIN] = _build_main()
	_screens[Screen.CHARACTERS] = _build_characters()
	_screens[Screen.NEW_CHARACTER] = _build_new_character()
	_screens[Screen.WORLDS] = _build_worlds()
	_screens[Screen.NEW_WORLD] = _build_new_world()
	_screens[Screen.MODE] = _build_mode()
	_screens[Screen.ROOM] = _build_room()
	_screens[Screen.JOIN] = _build_join()
	_screens[Screen.RELIC] = _build_relic()
	_settings_panel = SettingsPanel.new(settings)
	_settings_panel.closed.connect(show_screen.bind(Screen.MAIN))
	_screens[Screen.SETTINGS] = _centred(_settings_panel)
	_screens[Screen.SETTINGS].offset_top = 20  # taller than the room under the name (SettingsPanel.SIZE, 270 px of view at 16:9)
	add_child(_peek.card)


func _panel(width: int) -> VBoxContainer:
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(width, 0)
	var box: VBoxContainer = VBoxContainer.new()
	p.add_child(box)
	_centred(p)
	return box


func _centred(c: Control) -> Control:
	var holder: CenterContainer = CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.offset_top = NAME_HEIGHT
	holder.offset_bottom = -6
	holder.add_child(c)
	add_child(holder)
	return holder


func _build_main() -> Control:
	var holder: Control = Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(140, 0)
	p.position = Vector2(COLUMN_X, COLUMN_Y)
	holder.add_child(p)
	_big_label(holder, "이븐송", UiText.GOLD, 4, BIG_NAME_Y)
	_big_label(holder, "아홉 등불", UiText.INK, 2, BIG_NAME_Y + 46)
	var box: VBoxContainer = VBoxContainer.new()
	p.add_child(box)
	box.add_child(MenuTheme.button("시작하기", show_screen.bind(Screen.CHARACTERS)))
	box.add_child(MenuTheme.button("설정", show_screen.bind(Screen.SETTINGS)))
	box.add_child(MenuTheme.button("게임 끄기", get_tree().quit))
	if not last_error.is_empty():
		box.add_child(MenuTheme.label(MenuTheme.wrap(last_error, TEXT_WIDTH), MenuTheme.ERROR_INK))
		last_error = ""
	return holder


## The name on the first screen, `times` the font's size, with a dark rim.
func _big_label(to: Control, text: String, colour: Color, times: int, y: int) -> void:
	var l: Label = MenuTheme.label(text, colour)
	l.add_theme_font_size_override(&"font_size", UiText.SIZE * times)
	l.add_theme_color_override(&"font_outline_color", UiText.RIM)
	l.add_theme_constant_override(&"outline_size", times * 2)
	l.position = Vector2(COLUMN_X, y)
	to.add_child(l)


func _build_characters() -> Control:
	var box: VBoxContainer = _panel(260)
	box.add_child(MenuTheme.label("캐릭터 고르기", UiText.GOLD))
	_char_list = VBoxContainer.new()
	box.add_child(_list_scroll(_char_list))
	_char_list_error = _quiet_label(box, MenuTheme.ERROR_INK)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	row.add_child(MenuTheme.button("새 캐릭터", show_screen.bind(Screen.NEW_CHARACTER)))
	row.add_child(MenuTheme.button("뒤로", show_screen.bind(Screen.MAIN)))
	_beside(row)
	return box.get_parent().get_parent() as Control


func _build_worlds() -> Control:
	var box: VBoxContainer = _panel(260)
	_world_title = MenuTheme.label("월드 고르기", UiText.GOLD)
	box.add_child(_world_title)
	_world_list = VBoxContainer.new()
	box.add_child(_list_scroll(_world_list))
	_world_list_error = _quiet_label(box, MenuTheme.ERROR_INK)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	row.add_child(MenuTheme.button("새 월드", show_screen.bind(Screen.NEW_WORLD)))
	row.add_child(MenuTheme.button("뒤로", show_screen.bind(Screen.MODE)))
	_beside(row)
	return box.get_parent().get_parent() as Control


func _build_mode() -> Control:
	var box: VBoxContainer = _panel(170)
	_mode_title = MenuTheme.label("", UiText.GOLD)
	box.add_child(_mode_title)
	box.add_child(MenuTheme.button("혼자 하기", pick_mode.bind(false)))
	box.add_child(MenuTheme.button("방 열기 (친구가 들어옴)", pick_mode.bind(true)))
	box.add_child(MenuTheme.button("들어가기 (친구의 방)", show_screen.bind(Screen.JOIN)))
	box.add_child(MenuTheme.button("뒤로", _mode_back))
	return box.get_parent().get_parent() as Control


func _build_room() -> Control:
	var box: VBoxContainer = _panel(290)
	_room_title = MenuTheme.label("", UiText.GOLD)
	box.add_child(_room_title)
	_room_addresses = AddressBox.new()
	box.add_child(_room_addresses)
	box.add_child(MenuTheme.label("모두 게임 버전이 같고 직업은 서로 달라야 합니다", UiText.DIM))
	box.add_child(MenuTheme.label("처음 열 때 방화벽 창이 뜨면 허용하세요", UiText.DIM))
	_room_error = _quiet_label(box, MenuTheme.ERROR_INK)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	var go: Button = MenuTheme.button("방 열기", start_room)
	go.name = &"Go"
	row.add_child(go)
	row.add_child(MenuTheme.button("뒤로", _room_back))
	return box.get_parent().get_parent() as Control


func _build_join() -> Control:
	var box: VBoxContainer = _panel(290)
	_join_title = MenuTheme.label("", UiText.GOLD)
	box.add_child(_join_title)
	box.add_child(MenuTheme.label("방을 연 친구가 알려 준 주소", UiText.DIM))
	_join_address = LineEdit.new()
	_join_address.placeholder_text = "예: 100.64.0.7"
	_join_address.max_length = 120
	_join_address.keep_editing_on_text_submit = true  # Enter on a bad address: the next key still goes into the field
	_join_address.text_submitted.connect(func(_t: String) -> void: join())
	_typed_at_once(_join_address)
	box.add_child(_join_address)
	_join_recent_label = MenuTheme.label("최근에 들어간 방", UiText.DIM)
	box.add_child(_join_recent_label)
	_join_recent = GridContainer.new()
	_join_recent.columns = 2
	box.add_child(_join_recent)
	_join_error = _quiet_label(box, MenuTheme.ERROR_INK)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	_join_go = MenuTheme.button("들어가기", join)
	row.add_child(_join_go)
	row.add_child(MenuTheme.button("다른 캐릭터", _other_character))
	row.add_child(MenuTheme.button("뒤로", show_screen.bind(Screen.MODE)))
	_beside(row)
	return box.get_parent().get_parent() as Control


## R91: the question before a character with a boss's relic goes.
func _build_relic() -> Control:
	var box: VBoxContainer = _panel(290)
	_relic_title = MenuTheme.label("", UiText.GOLD)
	box.add_child(_relic_title)
	_relic_text = MenuTheme.label("")
	box.add_child(_relic_text)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	row.add_child(MenuTheme.button("지우기", func() -> void: _delete_character_now(_relic_character)))
	var keep: Button = MenuTheme.button("취소", show_screen.bind(Screen.CHARACTERS))
	keep.name = &"Keep"
	row.add_child(keep)
	return box.get_parent().get_parent() as Control


## A label that takes no room while it says nothing (_say).
func _quiet_label(box: VBoxContainer, color: Color) -> Label:
	var l: Label = MenuTheme.label("", color)
	l.visible = false
	box.add_child(l)
	return l


func _say(l: Label, text: String) -> void:
	l.text = MenuTheme.wrap(text, TEXT_WIDTH)
	l.visible = not text.is_empty()


## For the picked character, alone, who has beaten the saint somewhere (Afresh): that a new world may be begun with empty hands, and his record.
func _afresh_offer() -> String:
	if hosting or not SaveStore.exists(store.character_path(picked_character)):
		return ""
	var r: CharacterSave.Result = CharacterSave.load_from(store.character_path(picked_character))
	return NamesKo.afresh_offer(r.character.vow.fewest) if r.ok() and Afresh.knows(r.character) else ""


## The arrows and a controller's cross go from button to button of `row`: left alone, Godot takes what lies nearest, which beside a list that
## scrolls was a row of the list, and 새 캐릭터 was never reached.
static func _beside(row: Container) -> void:
	for i: int in range(1, row.get_child_count()):
		var one: Control = row.get_child(i - 1)
		var two: Control = row.get_child(i)
		one.focus_neighbor_right = one.get_path_to(two)
		two.focus_neighbor_left = two.get_path_to(one)


## Down from the last `last` controls of `list` goes to `to`.
static func _leads_to(list: Array[Node], last: int, to: Control) -> void:
	for n: Node in list.slice(-last):
		var c: Control = n as Control
		if c != null:
			c.focus_neighbor_bottom = c.get_path_to(to)


func _list_scroll(list: VBoxContainer) -> ScrollContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, LIST_ROWS * 19)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true  # loop 12-24: the arrows never go to a row out of sight
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return scroll


func _build_new_character() -> Control:
	var box: VBoxContainer = _panel(300)
	box.add_child(MenuTheme.label("새 캐릭터", UiText.GOLD))
	var cols: HBoxContainer = HBoxContainer.new()
	box.add_child(cols)
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	_char_name = LineEdit.new()
	_char_name.placeholder_text = "캐릭터 이름 (한글·영문 소문자·숫자)"
	_char_name.max_length = Config.SAVE_NAME_MAX
	_char_name.keep_editing_on_text_submit = true  # playtest 12-11: Enter on a refused name, the next key still goes into the field
	_char_name.text_submitted.connect(func(_t: String) -> void: create_character())
	_typed_at_once(_char_name)
	left.add_child(_char_name)
	left.add_child(MenuTheme.label("직업 (만든 뒤에는 바꿀 수 없음)", UiText.DIM))
	var classes: GridContainer = GridContainer.new()
	classes.columns = 3
	left.add_child(classes)
	for id: String in Config.CLASSES:
		var b: Button = MenuTheme.button(NamesKo.class_name_of(id), pick_class.bind(id))
		b.toggle_mode = true
		classes.add_child(b)
		_class_buttons[id] = b
	# Playtest 12-11 (start-8): what the picked class does, beside its figure (NamesKo.CLASS_INFO).
	_class_role = MenuTheme.label("")
	left.add_child(_class_role)
	_class_only = MenuTheme.label("", UiText.DIM)
	left.add_child(_class_only)
	_hair_label = _chooser(left, "머리색", -1)
	_outfit_label = _chooser(left, "옷 색", 1)
	_stage = Control.new()
	cols.add_child(_stage)
	_preview = Character.new()
	_preview.walking = true
	_stage.add_child(_preview)
	_peek = ClassPeek.new()
	_peek.figure = _preview
	box.add_child(_peek)
	_char_error = MenuTheme.label("", MenuTheme.ERROR_INK)
	box.add_child(_char_error)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	row.add_child(MenuTheme.button("만들기", create_character))
	row.add_child(MenuTheme.button("뒤로", show_screen.bind(Screen.CHARACTERS)))
	set_new_class(Config.DEFAULT_CLASS)
	return box.get_parent().get_parent() as Control


## A "◀ name ▶" row; `which` < 0 = hair, > 0 = outfit. Returns the name label.
func _chooser(box: VBoxContainer, text: String, which: int) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	var l: Label = MenuTheme.label(text, UiText.DIM)
	l.custom_minimum_size = Vector2(40, 0)
	row.add_child(l)
	row.add_child(MenuTheme.button("<", step_color.bind(which, -1)))
	var shown: Label = MenuTheme.label("")
	shown.custom_minimum_size = Vector2(44, 0)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(shown)
	row.add_child(MenuTheme.button(">", step_color.bind(which, 1)))
	return shown


func _build_new_world() -> Control:
	var box: VBoxContainer = _panel(220)
	box.add_child(MenuTheme.label("새 월드", UiText.GOLD))
	_world_name = LineEdit.new()
	_world_name.placeholder_text = "월드 이름 (한글·영문 소문자·숫자)"
	_world_name.max_length = Config.SAVE_NAME_MAX
	_world_name.keep_editing_on_text_submit = true  # playtest 12-11: like the character's name; Enter tries it like 만들기
	_world_name.text_submitted.connect(func(_t: String) -> void: create_world())
	_typed_at_once(_world_name)
	box.add_child(_world_name)
	_world_seed = LineEdit.new()
	_world_seed.placeholder_text = "지형 번호 (비우면 새 지형)"
	_world_seed.max_length = 18
	_world_seed.keep_editing_on_text_submit = true
	_world_seed.text_submitted.connect(func(_t: String) -> void: create_world())
	_typed_at_once(_world_seed)
	box.add_child(_world_seed)
	_world_afresh = _quiet_label(box, UiText.DIM)
	_world_error = MenuTheme.label("", MenuTheme.ERROR_INK)
	box.add_child(_world_error)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	_new_world_go = MenuTheme.button("", create_world)
	row.add_child(_new_world_go)
	row.add_child(MenuTheme.button("뒤로", show_screen.bind(Screen.WORLDS)))
	return box.get_parent().get_parent() as Control


# --- screens ----------------------------------------------------------------------------------------------------------------------


func show_screen(s: Screen) -> void:
	screen = s
	_armed_delete = ""
	_armed_button = null
	for k: Screen in _screens:
		_screens[k].visible = k == s
	_small_name.visible = s != Screen.MAIN  # the first screen has it large
	_back.show_for(s == Screen.MAIN)
	match s:
		Screen.MAIN:
			_pick_for_join = false
		Screen.CHARACTERS:
			_fill_characters()
		Screen.MODE:
			_pick_for_join = false
			_mode_title.text = "%s · 어떻게 할까요?" % cut_name(picked_character)
		Screen.WORLDS:
			_world_title.text = ("방을 열 월드 · %s" if hosting else "월드 고르기 · %s") % cut_name(picked_character)
			_fill_worlds()
		Screen.ROOM:
			_fill_room()
		Screen.JOIN:
			_fill_join()
		Screen.NEW_CHARACTER:
			_char_name.text = free_name("캐릭터", store.character_path) if Pad.on else ""
			_char_name.select_all()
			_char_error.text = ""
			_char_name.grab_focus.call_deferred()
			# 2-3: the picture set (the colours' names), playtest 12-11 (p2-menus-6): the keys (the class's line) may have changed in the
			# settings since the screen was built.
			_hold_width()
			set_new_class(new_class)
		Screen.NEW_WORLD:
			_world_name.text = free_name("월드", store.world_path) if Pad.on else ""
			_world_name.select_all()
			_world_seed.text = ""
			_world_error.text = ""
			_new_world_go.text = "다음" if hosting else "만들고 시작"
			_say(_world_afresh, _afresh_offer())
			_world_name.grab_focus.call_deferred()
	_focus_first.call_deferred(_screens[s])


## A name nobody has yet, for a player with only a controller in hand, who cannot type one ("캐릭터1", "캐릭터2" ..; `path_of`: a save's file by
## its name). It is selected, so a keyboard's first key replaces it.
static func free_name(word: String, path_of: Callable) -> String:
	var n: int = 1
	while n < 1000:
		var path: String = path_of.call("%s%d" % [word, n])
		if not SaveStore.exists(path):
			break
		n += 1
	return "%s%d" % [word, n]


## A field the focus comes to by the arrows, the cross or Tab takes the next key: Godot gives it the focus alone, and it stood there deaf
## until Enter or a click. A field being written keeps the arrows and the first Esc for itself: here Up and Down still go on to the next one and
## Esc still goes a screen back (while a Hangul syllable is being put together they are the keyboard's).
func _typed_at_once(field: LineEdit) -> void:
	field.focus_entered.connect(func() -> void:
		if field.has_focus() and not field.is_editing():
			field.edit(), CONNECT_DEFERRED)
	field.gui_input.connect(func(event: InputEvent) -> void:
		if not field.is_editing() or field.has_ime_text() or not event is InputEventKey:
			return
		if event.is_action_pressed(&"ui_cancel"):
			field.accept_event()
			_step_back()
			return
		for side: Side in [SIDE_TOP, SIDE_BOTTOM]:
			if event.is_action_pressed(&"ui_up" if side == SIDE_TOP else &"ui_down", true):
				field.accept_event()
				var next: Control = field.find_valid_focus_neighbor(side)
				if next != null:
					next.grab_focus())


func _focus_first(root: Control) -> void:
	if screen == Screen.NEW_CHARACTER or screen == Screen.NEW_WORLD or screen == Screen.JOIN:
		return
	if screen == Screen.ROOM:
		(root.find_child("Go", true, false) as Button).grab_focus()  # not the first 복사
		return
	if screen == Screen.RELIC and root == _screens[Screen.RELIC]:
		(root.find_child("Keep", true, false) as Button).grab_focus()  # a hasty Enter keeps the character
		return
	var b: Button = _first_button(root)
	if b != null and b.is_visible_in_tree():
		b.grab_focus()


static func _first_button(n: Node) -> Button:
	for c: Node in n.get_children():
		if c is Button and not (c as Button).disabled:
			return c as Button
		var deeper: Button = _first_button(c)
		if deeper != null:
			return deeper
	return null


func _clear(list: VBoxContainer) -> void:
	for c: Node in list.get_children():
		list.remove_child(c)
		c.queue_free()


## loop 12-24: a save's name as the menu writes it: a long one in Hangul pushed the buttons beside it off the 480 px view. Cut in its middle to
## NAME_W px (PROVISIONAL: two of them and a title's words fit), so names that differ at their ends stay apart beside 지우기.
## `w`, `ends`: another width, and how many of its last letters stay.
static func cut_name(save_name: String, w: int = NAME_W, ends: int = NAME_TAIL) -> String:
	if UiText.width(save_name) <= w:
		return save_name
	var tail: String = NamesKo.CUT_MARK + save_name.right(ends)
	var n: int = save_name.length() - ends
	while n > 1 and UiText.width(save_name.left(n) + tail) > w:
		n -= 1
	return save_name.left(n) + tail


## [name, line, loads] of every saved character (TitleMenu rows; also the tests').
func character_rows() -> Array[Array]:
	var out: Array[Array] = []
	for n: String in store.character_names():
		var r: CharacterSave.Result = CharacterSave.load_from(store.character_path(n))
		if r.ok():
			out.append([n, "%s · %s" % [cut_name(n), NamesKo.class_name_of(r.character.class_id)], true])
		else:
			out.append([n, "%s · %s" % [cut_name(n), _why_not(store.character_path(n), r.stands)], false])
	return out


## What the list says of save `path` that does not load (`stands`: WorldSave.Saved.stands, also a file another program has for itself now).
static func _why_not(path: String, stands: bool) -> String:
	return OTHER_BUILD if stands and not SaveStore.held(path) else NOT_LOADING


func world_rows() -> Array[Array]:
	var out: Array[Array] = []
	for n: String in store.world_names():
		var s: WorldSave.Saved = WorldSave.load_from(store.world_path(n))
		var what: String = "지형 번호 %d" % s.world_seed if s.ok() else _why_not(store.world_path(n), s.stands)
		if s.ok() and Village.new_kind == Village.Kind.RIVER and Village.kind_of(s.maps[Config.MAP_SURFACE]) != Village.Kind.RIVER:
			what += " · " + NamesKo.OLD_VILLAGE  # it keeps its look: not to be taken for the new one gone wrong
		out.append([n, "%s · %s" % [cut_name(n), what], s.ok()])
	return out


func _fill_characters() -> void:
	_say(_char_list_error, "")
	_clear(_char_list)
	var rows: Array[Array] = character_rows()
	if rows.is_empty():
		_char_list.add_child(MenuTheme.label("저장된 캐릭터가 없습니다", UiText.DIM))
	for row: Array in rows:
		_char_list.add_child(_save_row(row, pick_character.bind(str(row[0])), _delete_character.bind(str(row[0]))))
	if not rows.is_empty():
		_leads_to(_char_list.get_child(-1).get_children(), 2, _first_below(_char_list_error))


## 2-4
func _fill_room() -> void:
	_room_title.text = "방 열기 · %s · %s" % [cut_name(room_world), cut_name(picked_character)]
	_room_addresses.fill(RoomAddress.local_rows(), room_port)
	_say(_room_error, "")


## PROVISIONAL (by eye): how fast the figure in the maker walks (px a second): a walk, where he goes at Config.WALK_SPEED in the world, a run for this body.
const MAKER_WALK: float = 1.6 * Config.TILE
## PROVISIONAL: a recent room's address on its button (px inside it), and how many of its last letters stay (the end of the name and the port).
const ADDRESS_W: int = 120
const ADDRESS_TAIL: int = 11


## 2-4: the newest address is in the field already (press Enter to go back to the same room).
func _fill_join() -> void:
	_join_title.text = "들어가기 · %s" % cut_name(picked_character)
	if _join_address.text.is_empty() and not settings.addresses.is_empty():
		_join_address.text = settings.addresses[0]
	for c: Node in _join_recent.get_children():
		_join_recent.remove_child(c)
		c.queue_free()
	for a: String in settings.addresses:
		var b: Button = MenuTheme.button(cut_name(a, ADDRESS_W, ADDRESS_TAIL), _use_address.bind(a), 135)
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_join_recent.add_child(b)
	var rest: int = _join_recent.get_child_count() % _join_recent.columns
	_leads_to(_join_recent.get_children(), rest if rest > 0 else _join_recent.columns, _join_go)
	_join_recent.visible = not settings.addresses.is_empty()
	_join_recent_label.visible = _join_recent.visible
	_say(_join_error, "")
	_focus_address.call_deferred()


## All of it selected: Enter goes there, a paste or typing replaces it.
func _focus_address() -> void:
	_join_address.grab_focus()
	_join_address.caret_column = _join_address.text.length()
	_join_address.select_all()


func _use_address(text: String) -> void:
	_join_address.text = text
	_join_go.grab_focus()


func _fill_worlds() -> void:
	_say(_world_list_error, "")
	_clear(_world_list)
	var rows: Array[Array] = world_rows()
	if rows.is_empty():
		_world_list.add_child(MenuTheme.label("저장된 월드가 없습니다", UiText.DIM))
	for row: Array in rows:
		_world_list.add_child(_save_row(row, pick_world.bind(str(row[0])), _delete_world.bind(str(row[0]))))
	if not rows.is_empty():
		_leads_to(_world_list.get_child(-1).get_children(), 2, _first_below(_world_list_error))


## The first button of the row under the error line `l`.
static func _first_below(l: Label) -> Control:
	return l.get_parent().get_child(l.get_index() + 1).get_child(0) as Control


func _save_row(row: Array, on_pick: Callable, on_delete: Callable) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	var b: Button = MenuTheme.button(str(row[1]), on_pick)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var loads: bool = row[2]
	b.disabled = not loads
	h.add_child(b)
	var d: Button = MenuTheme.button("지우기", Callable())
	d.pressed.connect(func() -> void: _arm_delete(d, str(row[0]), on_delete))
	h.add_child(d)
	return h


## 지우기 twice: the first press asks, the second removes. Playtest 12-11 (p2-menus-4): asking in one row puts the row that asked before back
## to 지우기, and the button keeps its width while it asks (the row does not jump).
func _arm_delete(b: Button, save_name: String, on_delete: Callable) -> void:
	if _armed_delete == save_name:
		_armed_delete = ""
		_armed_button = null
		on_delete.call()
		return
	if _armed_button != null and is_instance_valid(_armed_button):
		_armed_button.text = "지우기"
	_armed_delete = save_name
	_armed_button = b
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, b.size.x)
	b.text = "정말?"


func _delete_character(save_name: String) -> void:
	var relics: PackedStringArray = relics_of(CharacterSave.load_from(store.character_path(save_name)).character)
	if relics.is_empty():
		_delete_character_now(save_name)
		return
	_relic_character = save_name
	_relic_title.text = "%s · 정말 지울까요?" % cut_name(save_name)
	_relic_text.text = MenuTheme.wrap(RELIC_GOES.format({"relic": NamesKo.josa(", ".join(relics), "을", "를")}), TEXT_WIDTH)
	show_screen(Screen.RELIC)


## R91: the names of the bosses' relics `c` holds (null: a character that does not load, none).
static func relics_of(c: CharacterSave.Sheet) -> PackedStringArray:
	var out: PackedStringArray = []
	if c == null:
		return out
	for st: ItemStack in c.stacks:
		if st != null and st.def() != null and st.def().is_relic() and not out.has(NamesKo.item(st.id)):
			out.append(NamesKo.item(st.id))
	return out


func _delete_character_now(save_name: String) -> void:
	if screen != Screen.CHARACTERS:
		show_screen(Screen.CHARACTERS)
	var gone: bool = _remove(store.character_path(save_name))
	_fill_characters()
	_say(_char_list_error, "" if gone else NOT_DELETED)
	_focus_first.call_deferred(_screens[screen])  # the button that had it is gone with its row


func _delete_world(save_name: String) -> void:
	var gone: bool = _remove(store.world_path(save_name))
	if gone:
		_forget_world(save_name)
	_fill_worlds()
	_say(_world_list_error, "" if gone else NOT_DELETED)
	_focus_first.call_deferred(_screens[screen])


## No character comes back to a dungeon or a bag of deleted world `world`: a new one may take its name (Main._resume_place). A file that waits for
## another one of its save (SaveStore.finish: written over, that save would be lost) stays as it is.
func _forget_world(world: String) -> void:
	for n: String in store.character_names():
		var path: String = store.character_path(n)
		if not store.finish([path]).is_empty():
			continue
		var bytes: PackedByteArray = CharacterSave.without_world(SaveStore.read_bytes(path, Config.CHARACTER_FILE_MAX_BYTES), world)
		if not bytes.is_empty():
			store.write_together([SaveStore.part(path, bytes)])


## Removes a save, after the last save it was part of is in place (SaveStore.finish: the other file of that save, a character or a world, stays
## and must not miss it). When that cannot be done now nothing goes. Returns whether it is gone.
func _remove(path: String) -> bool:
	return store.finish([path]).is_empty() and SaveStore.remove(path)


# --- choices ----------------------------------------------------------------------------------------------------------------------


func pick_character(save_name: String) -> void:
	picked_character = save_name
	show_screen(Screen.JOIN if _pick_for_join else Screen.MODE)


## 2-4: 혼자 하기 or 방 열기: the worlds next.
func pick_mode(p_hosting: bool) -> void:
	hosting = p_hosting
	show_screen(Screen.WORLDS)


## `world` picked or just named: 방 열기 shows the room first, 혼자 하기 starts.
func pick_world(world: String, world_seed: int = 0) -> void:
	if not hosting:
		start_world(world, world_seed)
		return
	room_world = world
	room_seed = world_seed
	show_screen(Screen.ROOM)


## 뒤로 (or Esc) from 어떻게 할까요?: the list. Playtest 12-11 (p2-menus-3): a character made just now has no file until its first world starts
## (create_character), so it goes back to 새 캐릭터 as it was made (name, class, colours), not to a list without it.
func _mode_back() -> void:
	if SaveStore.exists(store.character_path(picked_character)):
		show_screen(Screen.CHARACTERS)
		return
	show_screen(Screen.NEW_CHARACTER)
	_char_name.text = picked_character
	_char_name.caret_column = _char_name.text.length()


## 뒤로 (or Esc) from 방 열기: likewise a world named just now, which has no file until the room opens, goes back to 새 월드 with its name and seed.
func _room_back() -> void:
	if room_world.is_empty() or SaveStore.exists(store.world_path(room_world)):
		show_screen(Screen.WORLDS)
		return
	show_screen(Screen.NEW_WORLD)
	_world_name.text = room_world
	_world_name.caret_column = _world_name.text.length()
	_world_seed.text = str(room_seed)


func _other_character() -> void:
	_pick_for_join = true
	show_screen(Screen.CHARACTERS)


## A class's button: its figure strikes a blow with its weapon.
func pick_class(id: String) -> void:
	set_new_class(id)
	_peek.play(Combat.class_weapon(id))


func set_new_class(id: String) -> void:
	new_class = id
	for k: String in _class_buttons:
		_class_buttons[k].button_pressed = k == id
	_preview.class_id = id
	_preview.be_tall(_shows_tall(id))
	_preview.scale = Vector2.ONE * (MapCam.DOTS_PX if _preview.tall != null else 2.0)  # a px for each dot
	_stage.custom_minimum_size = STAGE_TALL if _preview.tall != null else STAGE
	_preview.position = Vector2(TALL_X if _preview.tall != null else STAGE.x / 2.0, FEET_Y)
	_say_class(id)
	for shown: Label in [_hair_label, _outfit_label] as Array[Label]:
		(shown.get_parent() as Control).visible = _preview.tall == null  # ● R128: the tall figure's colours are its own
	_show_colors()


func _say_class(id: String) -> void:
	var info: PackedStringArray = NamesKo.class_info(id)
	_class_role.text = Pad.words(info[0])
	_class_only.text = Pad.words(info[1])
	_peek.show_for(id)


## 새 캐릭터 is as wide for every class as for the one with the longest words: it stands in the middle, so going from one class to the next moved their buttons
## from under the mouse.
func _hold_width() -> void:
	var box: Control = _peek.get_parent() as Control
	for id: String in Config.CLASSES:
		_say_class(id)
		box.custom_minimum_size.x = maxf(box.custom_minimum_size.x, box.get_combined_minimum_size().x)


## Whether one of `class_id` is shown by his tall figure here: so he is seen in the world he would begin (Cards3D).
func _shows_tall(class_id: String) -> bool:
	var o: CliOptions = options_override if options_override != null else CliOptions.current()
	return Village.new_kind == Village.Kind.RIVER and NewMap.turned([o] as Array[CliOptions]) and TallSheet.of(class_id) != null


func step_color(which: int, step: int) -> void:
	if which < 0:
		new_hair = posmod(new_hair + step, BodyColors.HAIR_PRESETS.size())
	else:
		new_outfit = posmod(new_outfit + step, BodyColors.OUTFIT_PRESETS.size())
	_show_colors()


func _show_colors() -> void:
	_hair_label.text = BodyColors.hair_name(new_hair)  # 2-3: the drawn colours' names differ by picture set (preset 0)
	_outfit_label.text = BodyColors.outfit_name(new_outfit)
	_preview.set_colors(new_hair, new_outfit)


## Why `raw` cannot name a new save in `path_of`'s folder ("" = it can).
func _name_refusal(raw: String, taken: bool) -> String:
	if raw.strip_edges().is_empty():
		return "이름을 넣으세요"
	var n: String = raw.strip_edges().to_lower()
	if SaveStore.RESERVED.has(n):
		return "Windows가 쓰는 이름이라 쓸 수 없습니다"
	if (n.begins_with("_") or n.begins_with("-")) and SaveStore.name_refusal("a" + n.left(Config.SAVE_NAME_MAX - 1)).is_empty():
		return "이름은 글자나 숫자로 시작해야 합니다"
	for ch: String in n:
		if SaveStore.is_lone_letter(ch.unicode_at(0)):
			return "ㅋ, ㅎ 같은 낱글자는 이름에 쓸 수 없습니다"
	if not SaveStore.name_refusal(n).is_empty():
		return "이름은 한글·영문 소문자·숫자·_·- 로, %d자까지" % Config.SAVE_NAME_MAX
	if taken:
		return "이미 있는 이름입니다"
	return ""


## 만들기: the new character's file is written when its first world starts (Main._write_new); until then it is only picked.
func create_character() -> bool:
	if Pad.on and _char_name.text.strip_edges().is_empty():
		_char_name.text = free_name("캐릭터", store.character_path)  # the controller came to hand on this very screen
	var n: String = _char_name.text.strip_edges().to_lower()
	var why: String = _name_refusal(n, SaveStore.name_refusal(n).is_empty() and SaveStore.exists(store.character_path(n)))
	_char_error.text = why
	if not why.is_empty():
		return false
	pick_character(n)
	return true


func create_world() -> bool:
	if Pad.on and _world_name.text.strip_edges().is_empty():
		_world_name.text = free_name("월드", store.world_path)
	var n: String = _world_name.text.strip_edges().to_lower()
	var why: String = _name_refusal(n, SaveStore.name_refusal(n).is_empty() and SaveStore.exists(store.world_path(n)))
	var seed_text: String = _world_seed.text.strip_edges()
	if why.is_empty() and not seed_text.is_empty() and not seed_text.is_valid_int():
		why = "지형 번호는 숫자로"
	_world_error.text = why
	if not why.is_empty():
		return false
	var world_seed: int = seed_text.to_int() if not seed_text.is_empty() else randi_range(1, 999999)
	pick_world(n, world_seed)
	return true


## The flags a start from this menu gives Main (the class, the colours only for a character not saved yet; the seed only for a new world).
## 2-4: `session` is the --host / --join flag ("" = alone); a join has no `world` (the host's).
func start_flags(world: String, world_seed: int = 0, session: String = "") -> CliOptions:
	var args: PackedStringArray = ["--save-dir=" + save_root, "--character=" + picked_character]
	if not world.is_empty():
		args.append("--world=" + world)
	if not session.is_empty():
		args.append(session)
	if not SaveStore.exists(store.character_path(picked_character)):
		args.append_array(["--class=" + new_class, "--hair=%d" % new_hair, "--outfit=%d" % new_outfit])
	if not world.is_empty() and not SaveStore.exists(store.world_path(world)):
		args.append("--seed=%d" % world_seed)
	if _no_save:
		args.append("--no-save")
	return CliOptions.parse(args)


## Starts the game in `world` (a new one of `world_seed`) with the picked character: main.tscn replaces this scene.
func start_world(world: String, world_seed: int = 0) -> void:
	_start(start_flags(world, world_seed))


## 2-4: 방 열기: the room's world as the host (--host).
func start_room() -> void:
	_note_attempt(Screen.ROOM)
	_start(start_flags(room_world, room_seed, "--host=%d" % room_port))


## 2-4: 들어가기: the address in the field (--join); why not under it. Returns whether it started.
func join() -> bool:
	var p: RoomAddress.Parsed = RoomAddress.parse(_join_address.text)
	_say(_join_error, p.error)
	if not p.ok():
		_focus_address()
		return false
	_join_address.text = p.text
	_note_attempt(Screen.JOIN)
	_start(start_flags("", 0, "--join=" + p.text))
	return true


func _note_attempt(from: Screen) -> void:
	attempt = Attempt.new()
	attempt.screen = from
	attempt.character = picked_character
	attempt.new_class = new_class
	attempt.hair = new_hair
	attempt.outfit = new_outfit
	attempt.world = room_world
	attempt.world_seed = room_seed
	attempt.address = _join_address.text


func _start(flags: CliOptions) -> void:
	var main: Main = (load(MAIN_SCENE) as PackedScene).instantiate() as Main
	main.save_flags = flags
	main.from_title = true
	started = main
	get_tree().change_scene_to_node(main)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_step_back()


## One screen back (Esc, a controller's B).
func _step_back() -> void:
	match screen:
		Screen.CHARACTERS:
			show_screen(Screen.MAIN)
		Screen.NEW_CHARACTER, Screen.RELIC:
			show_screen(Screen.CHARACTERS)
		Screen.MODE:
			_mode_back()
		Screen.WORLDS, Screen.JOIN:
			show_screen(Screen.MODE)
		Screen.NEW_WORLD:
			show_screen(Screen.WORLDS)
		Screen.ROOM:
			_room_back()
