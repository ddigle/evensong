class_name SkillAim
extends RefCounted
## docs/design/combat.md "겨누어 보기" (the settings' choice, off: a skill goes at the press, as ever): with it on, the keys 2, 3 and R of a skill that
## has a place on the ground hold it back while they are down (Casts3D shows the place) and let it go when they come up. Input and screen only:
## a frame, the wire and the rules know nothing of it, they get the press when the key comes up. The controller's buttons are the same actions.

const ACTIONS: Dictionary[int, StringName] = {Skills.Slot.WEAPON: &"skill_2", Skills.Slot.CHOICE: &"skill_3", Skills.Slot.SIGNATURE: &"skill_signature"}

## GameSettings.aim_skills.
static var on: bool = false

## The slot held back now (-1: none).
var slot: int = -1


## The skill key player `p` presses this tick as far as the game is to know (Skills.Slot, -1: none).
func read(p: Player) -> int:
	return step(p, Player.pressed_skill_slot(), Input.is_action_just_pressed(&"dash"), key_down)


static func key_down(s: int) -> bool:
	return Input.is_action_pressed(ACTIONS[s])


## The same with the keys given: `pressed` this tick, `dash` this tick, whether a slot's key is `down`.
func step(p: Player, pressed: int, dash: bool, down: Callable) -> int:
	if not on or not _free(p):
		slot = -1  # nothing is let go: a window, a fall call it off
		return pressed
	if p.dash_goes(dash):
		slot = -1  # so does a dash that starts; a key pressed with it is held as ever
	if pressed >= 0:
		slot = pressed if ACTIONS.has(pressed) and _holds(p, pressed) else -1
		if slot < 0:
			return pressed  # it has no place to show, or it is refused: at once, as ever
	if slot < 0 or down.call(slot):
		return -1
	var let_go: int = slot
	slot = -1
	return -1 if p.vitals.staggered() and pressed < 0 else let_go  # a blow only hides it: held through the stagger it is there again


## What is aimed now (&"": nothing, or let go now it would be refused).
func skill(p: Player) -> StringName:
	return Skills.slot_skill(p, slot) if on and slot >= 0 and _free(p) and not p.vitals.staggered() and _holds(p, slot) else &""


static func _free(p: Player) -> bool:
	return not p.ui_locked and not p.presses_gone() and p.vitals.alive() and not p.carrying_altar \
		and p.prayer_role != Prayer.Role.PRAYING


## Slot `s` would go, but for an action that is still under way or the last ticks of its cooldown.
static func _holds(p: Player, s: int) -> bool:
	var id: StringName = Skills.slot_skill(p, s)
	return p.skills_on and has_place(id) and Skills.refusal(p, s) in ["", Skills.WHY_BUSY, Skills.WHY_COOLDOWN] and p.ready_soon(s) \
		and (id != Skills.STAR_RAIN or p.has_mark())


## Whether skill `id` comes down on a place of its own: a circle on a point or round him, a line, his marked foes. (A swing or an arrow goes the
## way he looks.)
static func has_place(id: StringName) -> bool:
	return not id.is_empty() and (Skills.num_f(id, "radius_px") > 0.0 or id == Skills.STAR_RAIN or id == Thief.CHAIN)
