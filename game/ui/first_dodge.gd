class_name FirstDodge
extends RefCounted
## The first time a sign of the leader's lies under the player at this machine and he has got out of none yet, a word over his own head says how
## (docs/design/combat.md: nothing told what the signs on the ground mean, and the dash's line, FirstKeys, goes with the first dash). Once a sitting.
## The screen's only: read from the fight as it is, which a session's guest has too; nothing is saved.

## PROVISIONAL: how long it stays if he does not get out (ticks; a note's time): through the leader's next attack.
const SHOWN_TICKS: int = 4 * 60

## He got out of a sign's ground before it landed, or dashed while it lay under him: he knows.
var knows: bool = false
## Ticks it is still shown.
var left: int = 0
var _told: bool = false
var _under: bool = false


## A tick of fight `f` (null: none here) with player `p`.
func step(f: BossFight, p: Player) -> void:
	left = maxi(left - 1, 0)
	if knows or f == null or f.sim == null or f.saint() or not p.vitals.alive():
		_under = false
		left = 0
		return
	var under: bool = lies_under(f, p.sim_position)
	if under and p.vitals.dashing() or _under and not under and warns(f):
		knows = true
		left = 0
	elif under and not _told:
		_told = true
		left = SHOWN_TICKS
	_under = under


## Whether an attack of `f` is still only drawn on the ground.
static func warns(f: BossFight) -> bool:
	return _winding_up(f.sim) or f.circles.any(func(c: BossFight.Circle) -> bool: return not c.erupted)


static func _winding_up(b: BossSim) -> bool:
	return b.state == BossSim.State.ATTACK and not b.stunned() and b.state_ticks < BossSim.strike_tick(b.attack)


## Whether somebody whose feet are at `feet` is hit if he stays: the rules' own reach (BossFight._strike, _step_bolt, _step_circles).
static func lies_under(f: BossFight, feet: Vector2) -> bool:
	for c: BossFight.Circle in f.circles:
		if not c.erupted and feet.distance_to(c.pos) <= c.radius:
			return true
	var b: BossSim = f.sim
	if not _winding_up(b):
		return false
	match b.attack:
		BossSim.Attack.CLEAVE:
			return Combat.melee_hits(f.data, b.pos, b.attack_dir, feet, BossSim.attack_num(b.attack, "reach_px"), BossSim.attack_num(b.attack, "arc_deg"))
		BossSim.Attack.VOLLEY:
			var from: Vector2 = Combat.body_point(b.pos)
			for dir: Vector2 in b.volley_dirs:
				var along: float = clampf((Combat.body_point(feet) - from).dot(dir), 0.0, f.beam_reach(from, dir, BossSim.attack_num(b.attack, "range_px")))
				if Combat.shot_hits_body(from + dir * along, feet):
					return true
	return false
