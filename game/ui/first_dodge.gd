class_name FirstDodge
extends RefCounted
## The first time a sign of the leader's lies under the player at this machine, a word over his own head says how to get out of it
## (docs/design/combat.md: nothing told what the signs on the ground mean, and the dash's line, FirstKeys, goes with the first dash). It goes when he
## is out, and comes back with the next one under him till he has dashed out of one or has seen it for SHOWN_TICKS in all: who only walks on is out of a
## third of the first signs (a ring is where he was) and has learned nothing by it.
## The screen's only: read from the fight as it is, which a session's guest has too; nothing is saved.
## Another of these tells it of the saint's slam and beams (`saint`), to who knows it of the leader's too: most of what the saint takes of who loses to it is the slam
## (docs/design/combat.md). There it is told only while one lies under him, and he knows it once a dash has taken him out of one: a dash at the saint does not (WayOut).

## PROVISIONAL: how long it is shown in all, in one sitting (ticks; a note's time): who stands still sees it through the leader's next attack.
const SHOWN_TICKS: int = 4 * 60

## He dashed while one lay under him.
var knows: bool = false
var shown: bool = false
var _saint: bool = false
var _dashed: bool = false  # at the last tick, with one under him
var _left: int = SHOWN_TICKS
var _under: bool = false


func _init(saint: bool = false) -> void:
	_saint = saint


## A tick of fight `f` (null: none here) with player `p`.
func step(f: BossFight, p: Player) -> void:
	if f == null or f.sim == null or f.saintly() != _saint or not p.vitals.alive():
		_under = false
		shown = false
		return
	var under: bool = lies_under(f, p.sim_position)
	var out: bool = _under and not under and warns(f)
	if out and (p.vitals.dashing() or _dashed) if _saint else under and p.vitals.dashing():
		knows = true
	_dashed = under and p.vitals.dashing()
	_under = under
	shown = not knows and _left > 0 and (under or shown and not out and not _saint)
	if shown:
		_left -= 1


## Whether an attack of `f` is still only drawn on the ground.
static func warns(f: BossFight) -> bool:
	return _winding_up(f.sim) or f.circles.any(func(c: BossFight.Circle) -> bool: return not c.erupted)


static func _winding_up(b: BossSim) -> bool:
	return b.state == BossSim.State.ATTACK and not b.stunned() and b.state_ticks < BossSim.strike_tick(b.attack)


## Whether somebody whose feet are at `feet` is hit if he stays: the rules' own reach (BossFight._strike, _step_bolt, _step_circles). Of the saint's only by the slam and
## the beams, not by the circles that fall here and there.
static func lies_under(f: BossFight, feet: Vector2) -> bool:
	if f.saintly():
		return f.beams.any(func(m: BossFight.Beam) -> bool: return not m.struck and m.covers(Combat.body_point(feet))) \
			or BossSim.like(f.sim.attack) == BossSim.Attack.SLAM and _winding_up(f.sim) and feet.distance_to(f.sim.pos) <= BossSim.attack_num(f.sim.attack, "radius_px")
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
