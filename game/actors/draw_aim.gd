class_name DrawAim
extends RefCounted
## Where the arrow on the string points until it leaves. The rules take the aim of the press and let the arrow go more than half a second later: with OFF it
## flies where he pressed. With one of the others it goes with the mouse (Player.step_frame). Everybody's own player starts with FOLLOWS (--test-draw has the
## others): measured, ALL and HELD are the same to a fight, and with HELD a mouse that is on its way to the next foe does not take the arrow along. A blade's or
## a pickaxe's blow stays where it was begun.
## A session's guest tells his host (Op.AIM, Player.tell_draw), and the frame that says it turns the arrow on both machines (PlayerSim.turn_arrow): each time
## he turns with it as the others see him (his facing, or WayShown's eight ways), and as it comes to rest. That is HELD, whichever of them was asked for.

enum Follow { OFF, ALL, NEAR, HELD }
const FOLLOWS: Follow = Follow.HELD
const WORDS: Dictionary[String, Follow] = {"off": Follow.OFF, "all": Follow.ALL, "near": Follow.NEAR, "held": Follow.HELD}
## PROVISIONAL. NEAR: no further to either side of the press than this (Combat.aim_code: 45 degrees).
const NEAR_CODES: int = Combat.AIM_STEPS / 8
## PROVISIONAL. HELD: so many ticks before it leaves it stays where it is, for a foe to see and step aside (0.1 s).
const HELD_TICKS: int = 6
## A guest's last word comes in the last of so many ticks before that with nothing else to say (a frame carries one request).
const LAST_WORD: int = 3
## The arrows that fly the way he aims; the others come down where he pointed, and that is shown at the press.
const SKILLS_TOO: Array[StringName] = [Skills.PIERCING_ARROW, Skills.FAN_SHOT]

var follow: Follow = Follow.OFF
## The aim code of the press.
var from: int = 0


## Whether what he does with `item` (a skill: its id) is an arrow on the string.
static func draws(item: StringName) -> bool:
	if Skills.is_skill(item):
		return SKILLS_TOO.has(item)
	var a: Combat.Attack = Combat.attack_for(item)
	return a != null and a.kind == Combat.Kind.ARROW


## Whether an Op.AIM turns it, `tick` ticks into action `anim` with `item` (after the frame's step).
static func turns(item: StringName, anim: int, tick: int) -> bool:
	return anim >= 0 and draws(item) and Player.impact_tick_of(item, anim) - tick >= HELD_TICKS


## The aim code now, `left` ticks before the arrow leaves: it was `code`, and `mouse` is where the mouse is.
func at(code: int, mouse: int, left: int) -> int:
	match follow:
		Follow.ALL:
			return mouse
		Follow.NEAR:
			var half: int = Combat.AIM_STEPS / 2
			return posmod(from + clampi(posmod(mouse - from + half, Combat.AIM_STEPS) - half, -NEAR_CODES, NEAR_CODES), Combat.AIM_STEPS)
		Follow.HELD:
			return mouse if left >= HELD_TICKS else code
	return code
