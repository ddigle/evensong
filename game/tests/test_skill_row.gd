extends "res://tests/base_test.gd"
## The skill row and the bars as they stand in the turned look (SkillRow): nothing runs into anything, the line on the meter stands where R begins to go,
## and in any other look all of it is where it was.

const ALL: Array[String] = ["paladin", "archer", "cleric", "miner", "herbalist", Thief.ID]
const BARS: int = Config.HOTBAR_SLOTS


func run() -> Array[String]:
	var was: Array[Vector2i] = _places()
	for view: Vector2i in [MapCam.SCREEN, Vector2i(860, 360), Vector2i(640, 480)] as Array[Vector2i]:
		check(not SkillRow.on(), "a wide window alone does not lay it out so")
		MapCam.window = Config.WINDOW_SIZE
		MapCam.now = MapCam.MA
		check(SkillRow.on(), "the turned look does")
		_check_row(view)
		_check_meter(view)
		MapCam.now = MapCam.OLD
	check_eq(_places(), was, "looked at as before: all where it was")
	MapCam.now = MapCam.MA
	MapCam.window = Vector2i(1440, 810)
	check(not SkillRow.on(), "nor in a window which the other picture units fill better")
	MapCam.now = MapCam.OLD
	MapCam.window = Config.WINDOW_SIZE
	_check_dial()
	return failures


## The hour's dial: the sun rises at its left, stands highest at noon and sets at its right, in the dial all the way (its last row, at either end, is behind the land), and the clock goes from 0 to 1 twice a day.
func _check_dial() -> void:
	var inner: Rect2i = SkillRow.DIAL
	check(inner.position.x > SkillRow.METER.end.x + 4 and inner.end.y < SkillRow.EFFECTS_TOP, "apart from the bars")
	for i: int in SkillRow.DIAL_STEPS + 1:
		var at: Vector2i = SkillRow.dial_at(float(i) / SkillRow.DIAL_STEPS)
		check(at.x - 2 >= inner.position.x and at.x + 2 < inner.end.x and at.y - 2 >= inner.position.y and at.y + 2 <= inner.end.y, "step %d in it: %s" % [i, at])
	check(SkillRow.dial_at(0.0).x < SkillRow.dial_at(0.5).x and SkillRow.dial_at(0.5).x < SkillRow.dial_at(1.0).x and SkillRow.dial_at(0.5).y < SkillRow.dial_at(0.1).y, "from the left over the top to the right")
	var clock: DayClock = DayClock.new()
	for row: Array in [[0, 0.0], [Config.DAY_TICKS / 2, 0.5], [Config.DAY_TICKS, 0.0], [Config.DAY_TICKS + Config.NIGHT_TICKS / 2, 0.5]]:
		var at_tick: int = row[0]
		var gone: float = row[1]
		clock.set_ticks(at_tick)
		check(is_equal_approx(clock.gone(), gone), "tick %d: %.2f gone" % [at_tick, clock.gone()])
	clock.set_ticks(DayClock.cycle() - 1)
	check(clock.gone() > 0.99 and clock.gone() < 1.0, "the last tick of the night")


func _places() -> Array[Vector2i]:
	var view: Vector2i = Config.VIEW_SIZE
	return [Hud.skill_slot_origin(0, BARS, view), Hud.skill_slot_origin(3, BARS, view), Hud.skill_bar_rect(BARS, view).position, Hud.skill_text_at(BARS, view),
		Hud.effect_icon_at(0), Hud.bars_at(), Vector2i(Hud.bar_covers(BARS, view).position), Vector2i(Hud.bars_end(), Hud.skill_row_top(BARS, view))]


func _check_row(view: Vector2i) -> void:
	var hot_end: int = Hud.slot_origin(BARS - 1, BARS, view).x + Hud.SLOT
	var picture: Rect2i = Rect2i(Vector2i.ZERO, view)
	var names: GameSettings = GameSettings.new()
	for wide: bool in [false, true] as Array[bool]:
		if wide:
			for row: Array in [[&"skill_1", KEY_SPACE], [&"skill_2", KEY_SHIFT], [&"skill_3", KEY_ENTER], [&"skill_signature", KEY_BACKSPACE], [&"drink_heal", KEY_CAPSLOCK]]:
				var action: StringName = row[0]
				var code: Key = row[1]
				var key: InputEventKey = InputEventKey.new()
				key.physical_keycode = code
				names.bind(action, key)
			names.apply()
		var keys: Array[Rect2i] = Hud.skill_key_plates(BARS, view)
		for slot: int in SkillState.SLOT_COUNT:
			var what: String = "slot %d in %s%s" % [slot, view, ", wide names" if wide else ""]
			var r: Rect2i = Hud.skill_slot_rect(slot, BARS, view)
			check(picture.encloses(keys[slot].grow(1)) and picture.encloses(r.grow(2)) and keys[slot].intersects(r), "%s: in the picture, its key on it" % what)
			check(r.position.x > hot_end + Hud.SKILL_GAP and keys[slot].position.x - 1 > hot_end, "%s: apart from the bag's things" % what)
			if slot > 0:
				check(not r.intersects(Hud.skill_slot_rect(slot - 1, BARS, view).grow(1)) and not keys[slot].intersects(keys[slot - 1].grow(1)), "%s: clear of the one before" % what)
			check(UiText.width(Hud.skill_key_shown(slot)) <= keys[slot].size.x, "%s: the name on its key" % what)
		var drink: Rect2i = Hud.heal_slot_rect(BARS, view)
		var its: Rect2i = Hud.heal_key_plate(BARS, view)
		check(picture.encloses(drink) and drink.position.x > Hud.skill_slot_rect(Skills.Slot.SIGNATURE, BARS, view).end.x + 2 and picture.encloses(its.grow(1)) and its.intersects(drink)
			and not its.intersects(keys[-1].grow(1)), "the drink key's slot right of R's, its key clear of R's (%s%s)" % [view, ", wide names" if wide else ""])
		keys.append(its)
		var words: Vector2i = Hud.skill_text_left("신념 부족", BARS, view)
		check(keys.all(func(k: Rect2i) -> bool: return words.y + UiText.LINE <= k.position.y) and words.y + UiText.LINE < Hud.skill_slot_origin(0, BARS, view).y, "the words over it all")
	GameSettings.new().apply()
	for sign_: String in Hud.CROSS_SIGNS.values():
		check(UiText.FONT.has_char(sign_.unicode_at(0)), "the cross's %s in the letters its key is written in" % sign_)
	var covers: Rect2 = Hud.bar_covers(BARS, view)
	for slot: int in SkillState.SLOT_COUNT:
		check(covers.encloses(Rect2(Hud.skill_slot_rect(slot, BARS, view))), "slot %d is of what covers the picture's bottom" % slot)


func _check_meter(view: Vector2i) -> void:
	var bars: int = Hud.bars_at().x
	check(SkillRow.METER.position.x == bars and SkillRow.METER.size.x == Hud.HP_BAR.x and SkillRow.METER.position.y > Hud.BAR_AT.y + SkillRow.STAMINA_DOWN + Hud.STAMINA_BAR.y + 1,
		"the third bar right under the others")
	for class_id: String in ALL:
		var x: int = SkillRow.cost_x(class_id)
		var cost: int = Skills.signature_cost(class_id)
		var cap: int = Skills.resource_cap(class_id)
		check(x > SkillRow.METER.position.x and x < SkillRow.METER.end.x, "%s: the line on the meter" % class_id)
		if cap > 0:
			var paid: int = ceili(float(cost) / cap * SkillRow.METER.size.x)
			var short: int = ceili(float(cost - 2) / cap * SkillRow.METER.size.x)
			check(SkillRow.METER.position.x + paid == x and short < paid, "%s: what pays for R ends at it, what does not ends before it" % class_id)
		else:
			check_eq(x, SkillRow.METER.position.x + cost * SkillRow.LEAF_STEP - 1, "%s: after the last leaf R takes" % class_id)
		var key: Rect2i = SkillRow.cost_key(class_id)
		check(key.position.x >= 1 and key.position.x <= x and key.end.x > x and key.position.y > SkillRow.METER.end.y and key.end.y + 1 < Hud.effect_icon_at(0).y,
			"%s: R's key under the line, over the effects" % class_id)
		check(SkillRow.MARKS.has(class_id) or cap <= 0, "%s: a mark before a bar" % class_id)
	check(Hud.effect_icon_at(Hud.SIGN_ROWS).y < Hud.slot_origin(Config.INVENTORY_SLOTS - 1, BARS, view).y, "the effects' rows end over the open bag")
