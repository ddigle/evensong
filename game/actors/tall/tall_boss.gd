class_name TallBoss
extends TallView
## View only (● R131): the heretic leader or the corrupted saint as the turned look shows him (BossView.be_tall), out of art/tall/boss_leader and boss_saint
## (docs/design/foes-bosses.md). His clock is the rules', as a foe's (TallFoe): what is seen of a blow is seen on the tick on which it lands, and the host's and a
## guest's screen show the same frame on the same tick of it. There is none of his being hit: he flashes and shakes as he stands.
##
## His movements are those of a foe (TallSheet), but that he has one for each of his attacks, by its name (BossSim.ATTACK_IDS: "cleave", "volley", "burn";
## "scatter", "cross", "slam"), with "lands"; the burn's, which has no blow, without: all of it is over as he walks on. "volley" and "scatter" may have a
## "muzzle": where the bolts and the thrown clots leave him. "stun" is how he stands while he can do nothing, over and over.
## A layer "glow:awake" is there only while he is not asleep: a light within him that goes out and is not left to smoulder. "glow" burns on.

const SHEETS: Dictionary[StringName, String] = {BossSim.LEADER: "boss_leader", BossSim.SAINT: "boss_saint",
	BossSim.DEMON: "boss_saint"}  # borrowed, as his name for each blow is (BossSim.like), till he has his own
const AWAKE: StringName = &"awake"

## How high over his feet he stands, and how high what is drawn of him goes now: up with his arms in a blow, and down again (px).
var stands: int = 0
var high: float = 0.0
var _was: Vector2 = Vector2.INF


func _init(p_sheet: TallSheet) -> void:
	super()
	take(p_sheet)
	stands = ceili(sheet.top * DOT)
	high = stands
	put(sheet.moves[TallSheet.IDLE], 0, Aim.Sector.SOUTH, TallSheet.NONE, Vector2.ZERO)  # till he is shown (show_sim)


## The one that shows boss `who` (BossSim.id); null: there is none, or none that tells what he is about to do.
static func sheet_for(who: StringName) -> TallSheet:
	var s: TallSheet = TallSheet.named(SHEETS[who])
	return s if s != null and tells(s, who) else null


## Whether sheet `s` has all of `who`'s attacks, and his arms are up in each before it lands, whichever way he looks.
static func tells(s: TallSheet, who: StringName) -> bool:
	return BossSim.attacks_of(who).all(func(a: int) -> bool:
		var m: TallSheet.Move = s.moves.get(_name_of(a))
		return m != null and not m.lands.has(0) and (not m.lands.is_empty() or BossSim.picture_blow_tick(a) >= BossSim.attack_length(a)))


## As `b` is now, who looks to `side` (Aim.Sector, in the picture), `off` (px) from his place: a blow shook him.
func show_sim(b: BossSim, side: int, off: Vector2) -> void:
	if _was != Vector2.INF:
		gait.went(b.pos - _was, float(CombatView.steps) / Config.NET_TICK_RATE, Vector2(PlayerSim.facing_vector(b.facing)))
	else:
		gait.used = b.speed()
	_was = b.pos
	var name_of: StringName = sheet.shows(_does(b))
	var m: TallSheet.Move = sheet.moves[name_of]
	var falls: float = falling(float(b.state_ticks) / HereticSim.death_ticks()) if not b.alive() and name_of == TallSheet.IDLE else 0.0
	put(m, _frame(b, m, sheet.row_in(m, side)), side, AWAKE if b.state != BossSim.State.SLEEP else TallSheet.NONE, Vector2(off.x / DOT, 0.0), falls, -off.y / DOT)
	var to: float = maxf(ceilf(sheet.reach(name_of) * DOT), stands) if b.state == BossSim.State.ATTACK else float(stands)
	high = move_toward(high, to, Heretic.LIFT_PX * CombatView.steps)


func _does(b: BossSim) -> StringName:
	if not b.alive():
		return TallActs.DEATH
	if b.stunned():
		return TallFoe.STUN
	if b.state == BossSim.State.ATTACK:
		return _name_of(b.attack)
	return gait.move if b.walking else TallSheet.IDLE


static func _name_of(a: int) -> StringName:
	return BossSim.ATTACK_IDS[BossSim.like(a)]


func _frame(b: BossSim, m: TallSheet.Move, row: int) -> int:
	if not b.alive():
		return TallActs.frame(m, b.state_ticks, HereticSim.death_ticks())
	if b.state == BossSim.State.ATTACK and not b.stunned():
		return TallActs.frame(m, b.state_ticks, BossSim.attack_length(b.attack), BossSim.picture_blow_tick(b.attack), row)
	return gait.frame(m, b.clock)


## Where what he lets go in attack `a` leaves him as he looks now (TallView.leaves), whatever he is seen to do: a guest sees it before the blow.
func muzzle(a: int) -> Vector2:
	return leaves(sheet.moves[_name_of(a)])
