class_name ClassPeek
extends HBoxContainer
## 새 캐릭터: what a character of the picked class fights with from its first day, for a pick that is for good (● §2): the class's weapon and the skills on its
## keys 1, 2 and R, a button each. The one pointed at (the mouse on it, or the controller's cross) says what it does on the card the game itself shows for it
## (InfoCard), and the figure beside it (`figure`) does it once, as in a fight: the action, its length and the tick it lands on are the rules' own. The card's lower
## edge is on the buttons, over the name and the classes: the figure stays in sight. What its weapon leaves in the air (SwingArc) is a fight's too. The choice skills (key 3) come later, by deeds: they are not told of here.

const SLOTS: Array[int] = [Skills.Slot.IDENTITY, Skills.Slot.WEAPON, Skills.Slot.SIGNATURE]
const GAP: int = 3  # px between the card and the buttons
const THROWN: StringName = &"potion_healing"

var class_id: String = ""
var figure: Character = null:
	set(value):
		figure = value
		arc = SwingArc.new()
		figure.add_child(arc)
var arc: SwingArc = null
var card: InfoCard = InfoCard.new()  # whoever builds this puts it over everything else
var _buttons: Array[Button] = []
var _told: int = -1  # which of them the card is of
var _turn: int = 0  # which of its weapon's blows comes next (Config.WEAPON_STROKES)
var _does: StringName = &""  # what the figure does now, by which action (-1: it walks) and for how long (ticks)
var _anim: int = -1
var _land: int = -1  # the tick it lands on
var _tick: float = 0.0


func _init() -> void:
	name = &"ClassPeek"
	for i: int in SLOTS.size() + 1:
		var b: Button = MenuTheme.button("", tell.bind(i))
		b.mouse_entered.connect(tell.bind(i))
		b.focus_entered.connect(tell.bind(i))
		b.mouse_exited.connect(_leave.bind(i))
		b.focus_exited.connect(_leave.bind(i))
		add_child(b)
		_buttons.append(b)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			hush())


## They are those of class `id` now.
func show_for(id: String) -> void:
	hush()
	class_id = id
	for i: int in _buttons.size():
		var what: StringName = _what(i)
		_buttons[i].text = NamesKo.skill(what) if i > 0 else NamesKo.item(what)
		_buttons[i].icon = SkillIcons.texture_for(what) if i > 0 else ItemIcons.texture_for(what)


## The weapon (0), or the skill.
func _what(i: int) -> StringName:
	return Skills.kit_skill(class_id, SLOTS[i - 1]) if i > 0 else Combat.class_weapon(class_id)


## Button `i` is pointed at.
func tell(i: int) -> void:
	if not is_visible_in_tree():
		return
	if _told != i:
		_told = i
		var c: InfoCard.Content = InfoCard.of_skill(class_id, SLOTS[i - 1]) if i > 0 else InfoCard.of_stack(ItemStack.new(_what(0), 1, 0))
		card.show_content(c, Vector2i(global_position) - Vector2i(0, GAP), false)
	elif _anim >= 0:
		return  # it is at it: a click on what the mouse is on
	play(_what(i))


func _leave(i: int) -> void:
	if _told == i:
		_told = -1
		card.hide_card()


## The figure does `what` (the class's weapon, or a skill) once, from its beginning.
func play(what: StringName) -> void:
	if figure == null:
		return
	_does = what
	var strikes: bool = what == _what(0)
	_anim = ItemDB.get_def(what).action if strikes else Skills.anim(what)
	_land = Player.impact_tick_of(what, _anim) if strikes else Skills.impact_tick(what)
	_tick = 0.0
	var all: Array = Config.WEAPON_STROKES.get(what, [&""]) if strikes else [Config.CAST_STROKES.get(_anim, &"")]
	figure.stroke = all[_turn % all.size()]
	_turn += int(strikes)
	_show()


## No card, and the figure goes on walking.
func hush() -> void:
	_told = -1
	card.hide_card()
	_rest()


func _rest() -> void:
	_anim = -1
	if figure != null and figure.action >= 0:
		figure.end_action()
		figure.direction = RigData.Dir.SOUTH
		figure.wields = TallSheet.BASIC
		arc.show_of(figure, &"")


func _show() -> void:
	figure.direction = RigData.Dir.EAST  # a blow is read from the side
	figure.wields = TallActs.held(class_id, _what(0)) if _does != Skills.POTION_THROW else THROWN if _tick < _land else TallSheet.NONE
	figure.show_action(_anim, int(_tick) / Config.ACTION_FRAME_TICKS, null, int(_tick), _land)
	arc.show_of(figure, SwingArc.left_by(figure, _what(0), "" if _does == _what(0) else class_id))


func _process(delta: float) -> void:
	if _anim < 0:
		return
	_tick += delta * Config.NET_TICK_RATE
	if _tick >= Player.action_ticks(_anim):
		_rest()
	else:
		_show()
