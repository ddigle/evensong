class_name TallFoe
extends TallView
## View only (● R124): a heretic or one of the corrupted as the turned look shows him (Heretic.be_tall), out of art/tall/foe_<kind>, an elite's foe_<kind>_elite.
## His clock is the rules': what is seen of his blow is seen on the tick on which it lands, whatever frames his sheet has for it, and till then his arm is up.
## The box he is hit in is the rules' too, and is not asked here.

const ATTACK: StringName = &"attack"
const CHARGE: StringName = &"charge"
const STUN: StringName = &"stun"
## The load of the day's laden one, a layer of his (TallSheet: "back:load").
const LOAD: StringName = &"load"
## What shows a pose of HereticArt's: whatever his blow is called there, it is "attack" here.
const SHOWN: Dictionary[String, Array] = {"attack": [ATTACK], "throw": [ATTACK], "windup": [ATTACK], "cast": [ATTACK], "charge": [CHARGE, TallSheet.RUN, TallSheet.WALK, ATTACK],
	"stun": [STUN, TallActs.HURT], "hurt": [TallActs.HURT], "death": [TallActs.DEATH]}

static var _names: Dictionary[StringName, String] = {}
static var _elites: Dictionary[StringName, String] = {}

## How high over his feet he stands and how high his arm goes (px).
var stands: int = 0
var raised: int = 0
var _was: Vector2 = Vector2.INF


func _init(p_sheet: TallSheet) -> void:
	super()
	take(p_sheet)
	stands = ceili(sheet.top * DOT)
	raised = ceili(sheet.reach(ATTACK) * DOT)
	put(sheet.moves[TallSheet.IDLE], 0, Aim.Sector.SOUTH, TallSheet.NONE, Vector2.ZERO)  # till he is shown (show_sim)


## The one that shows `h`; null: there is none, or it does not tell what is to be seen of him: the arm he lifts, an elite's own colours, the load of who has one.
static func sheet_for(h: Heretic) -> TallSheet:
	var s: TallSheet = TallSheet.named(_name_of(h.kind, h.elite))
	if s == null or not s.warns or h.carried != null and not s.always(LOAD):
		return null
	return s


static func _name_of(kind: StringName, elite: bool) -> String:
	var names: Dictionary[StringName, String] = _elites if elite else _names
	if not names.has(kind):  # it is asked for in every frame
		names[kind] = "foe_%s%s" % [kind, "_elite" if elite else ""]
	return names[kind]


## Reads those of `kinds` now, not on the frame in which the first of them comes (as HereticArt.warm).
static func warm(kinds: Array) -> void:
	for kind: StringName in kinds:
		for elite: bool in [false, true]:
			TallSheet.named(_name_of(kind, elite))


## As `h` is now, in `pose` (HereticArt.pose's), who looks to `side` (Aim.Sector, in the picture), `off` (px) from his place: a blow shook him, or he is a
## root (Heretic.ROOT_SORT_UP_PX).
func show_sim(h: HereticSim, pose: String, side: int, off: Vector2) -> void:
	if _was != Vector2.INF:
		gait.went(h.pos - _was, float(CombatView.steps) / Config.NET_TICK_RATE, Vector2(PlayerSim.facing_vector(h.facing)))
	_was = h.pos
	var name_of: StringName = sheet.shows(gait.move if pose == "walk" else TallSheet.IDLE)
	for m: StringName in SHOWN.get(pose, []):
		if sheet.moves.has(m):
			name_of = m
			break
	var m: TallSheet.Move = sheet.moves[name_of]
	var idles: bool = name_of == TallSheet.IDLE
	var to: Vector2 = Vector2(off.x / DOT, 0.0)
	var falls: float = 0.0
	if pose == "death":
		falls = falling(float(h.state_ticks) / HereticSim.death_ticks())
	elif pose == "hurt" and idles:
		to += thrown(side, 0.0 if h.stunned() else float(h.state_ticks) / HereticSim.hurt_ticks())
	_dark = h.spent
	put(m, _frame(h, m, name_of, sheet.row_in(m, side)), side, LOAD if h.laden and h.alive() else TallSheet.NONE, to, falls, -off.y / DOT)
	if h.kind == HereticSim.ROOT:
		_high = -Heretic.ROOT_SORT_UP_PX  # the dark under it is laid on the map, that far from its node


func _frame(h: HereticSim, m: TallSheet.Move, name_of: StringName, row: int) -> int:
	match name_of:
		ATTACK:
			return _blow(h, m, row)
		TallActs.HURT:
			return 0 if h.stunned() else TallActs.frame(m, h.state_ticks, HereticSim.hurt_ticks())
		TallActs.DEATH:
			return TallActs.frame(m, h.state_ticks, HereticSim.death_ticks())
	var own: float = h.chance() % 4096  # a pack comes up in one tick: it does not step and breathe as one
	return gait.frame(m, h.clock + own, own)


## Where his bow, his open mouth or the bottle in his hand is as he lets go (TallView.leaves), whatever he is seen to do: a guest sees the shot before the blow.
func muzzle() -> Vector2:
	return leaves(sheet.moves[ATTACK]) if sheet.moves.has(ATTACK) else Vector2.INF


## His arm is up till the blow lands; an elite's next one begins as it lands. A bloated one has swollen as far as in that frame just before it bursts, of
## itself or killed: on the tick it does it is gone.
func _blow(h: HereticSim, m: TallSheet.Move, row: int) -> int:
	var lands: int = m.lands[row]
	if h.kind == HereticSim.BLOATED:
		var all: int = h.telegraph() if h.alive() else h.num_i("death_swell")
		return clampi((h.state_ticks if h.alive() else all - h.burst_in) * (lands + 1) / maxi(all, 1), 0, lands)
	if h.state != HereticSim.State.ATTACK:  # a hound come down from its leap
		return mini(lands + 1 + (h.cooldown_ticks() - h.cooldown) * (m.frames - lands - 1) / HereticArt.LAND_TICKS, m.frames - 1)
	var tel: int = h.telegraph()
	if h.charges() and h.state_ticks >= tel:
		return lands
	var over: int = h.attack_len() - tel - (h.blows() - 1) * h.num_i("elite_gap")
	return TallActs.frame(m, HereticArt.blow_ticks(h, h.state_ticks), tel + maxi(over, 1), tel, row)
