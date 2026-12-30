class_name FriendSkill
extends RefCounted
## The first time a friend's skill is about to strike where the player at this machine stands, a word over his own head says that it does him no harm.
## Eight who were shown the pictures without a word all left the forest a friend had called, and all four who were asked about it the bell
## (docs/design/combat.md): what is seen says that it strikes, not whose it is. Said once in a sitting, for SHOWN_TICKS in all; a foe's sign under him
## or a loose roof over him hushes it, for there he has to go. The screen's only: read from the fight as it is, which a session's guest has too; nothing is saved.

## PROVISIONAL (○, to be read once): how long it is shown in all (ticks).
const SHOWN_TICKS: int = 3 * 60

var shown: bool = false
var _left: int = SHOWN_TICKS


## A tick in arena `a` (null: none here) with player `p`; `hushed`: another word is over his head.
func step(a: Arena, p: Player, hushed: bool) -> void:
	if _left <= 0 or a == null or hushed or not p.vitals.alive() or not (shown or comes_down(a, p)) or threatened(a, p.sim_position):
		shown = false
		return
	shown = true
	_left -= 1


## Whether a friend's skill that strikes has yet to come down on where `p` stands.
static func comes_down(a: Arena, p: Player) -> bool:
	var me: int = p.get_instance_id()
	for s: Arena.Strike in a.strikes:
		if _friends(s.owner_id, me) and p.sim_position.distance_to(s.pos) <= s.radius:
			return true
	for c: ChoiceCasts.Cast in a.casts.list:
		if not _friends(c.owner_id, me) or c.skill == Skills.BULWARK or c.past(p.sim_position):  # the bulwark is a shelter
			continue
		for i: int in range(c.done, c.spots.size()):
			if p.sim_position.distance_to(c.spots[i]) <= c.radius:
				return true
	return false


static func _friends(owner_id: int, me: int) -> bool:
	return owner_id != 0 and owner_id != me


## Whether a foe's sign lies under feet at `feet`, or a friend's skill may bring the roof down on them.
static func threatened(a: Arena, feet: Vector2) -> bool:
	return a.roof != null and a.roof.looms(feet) or DeepWarn.signs(a).any(func(s: DeepSign) -> bool: return s.covers(feet))
