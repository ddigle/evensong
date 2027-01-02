class_name TallFoe
extends TallView
## View only (● R124): a heretic or one of the corrupted as the turned look shows him (Heretic.be_tall), out of art/tall/foe_<kind>, an elite's foe_<kind>_elite.
## ● R131: two figures of a kind, foe_<kind>_a and _b (foe_<kind>_elite_a and _b), stand mixed in one pack (face_of); nothing else of them differs.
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

const FACES: Array[String] = ["_a", "_b"]

## PROVISIONAL (by eye): from how far swollen on a bloated one trembles (0.3 s before it bursts of itself), and for how long to each side.
const TREMBLES_FROM: float = 0.625
const TREMBLE_TICKS: int = 2

static var _names: Dictionary[StringName, Array] = {}  # by kind, for each of FACES: names_of
static var _elites: Dictionary[StringName, Array] = {}

## How high over his feet he stands and how high his arm goes (px).
var stands: int = 0
var raised: int = 0
## How much of him is over the ground (0 .. 1).
var risen: float = 1.0
var _was: Vector2 = Vector2.INF


func _init(p_sheet: TallSheet) -> void:
	super()
	take(p_sheet)
	stands = ceili(sheet.top * DOT)
	raised = ceili(sheet.reach(ATTACK) * DOT)
	put(sheet.moves[TallSheet.IDLE], 0, Aim.Sector.SOUTH, TallSheet.NONE, Vector2.ZERO)  # till he is shown (show_sim)


## The one that shows `h`; null: there is none, or none that tells what is to be seen of him: the arm he lifts, an elite's own colours, the load of who has one.
static func sheet_for(h: Heretic) -> TallSheet:
	for who: String in names_of(h.kind, h.elite, face_of(h.sim_id)):
		var s: TallSheet = TallSheet.named(who)
		if s != null and s.warns and (h.carried == null or s.always(LOAD)):
			return s
	return null


## Which of FACES the foe with id `id` has: his id alone says it, so he keeps it, and has it on every screen of a session. By twos: those who come up together
## have ids one apart, or two where two kinds take turns (Ambush.wave, Chapel), and odd and even would give all of a kind the same there.
static func face_of(id: int) -> int:
	return (id >> 1) & 1


## The sheets that may show one of `kind` with that face, the first there is: his own, the one of no face, the other face's.
static func names_of(kind: StringName, elite: bool, face: int) -> Array[String]:
	var names: Dictionary[StringName, Array] = _elites if elite else _names
	if not names.has(kind):  # it is asked for in every frame
		var plain: String = "foe_%s%s" % [HereticArt.LOOKS_AS.get(kind, kind), "_elite" if elite else ""]
		var by_face: Array[Array] = []
		for i: int in FACES.size():
			by_face.append([plain + FACES[i], plain, plain + FACES[1 - i]] as Array[String])
		names[kind] = by_face
	return names[kind][face]


## Those of `kinds` are read ahead (TallSheet.want), not on the frame in which the first of them comes (as HereticArt.warm).
static func warm(kinds: Array) -> void:
	var names: PackedStringArray = []
	for kind: StringName in kinds:
		for elite: bool in [false, true]:
			for who: String in names_of(kind, elite, 0):
				if not names.has(who):
					names.append(who)
	TallSheet.want(names)


## As `h` is now, in `pose` (HereticArt.pose's), who looks to `side` (Aim.Sector, in the picture), `off` (px) from his place: a blow shook him, or he is a
## root (Heretic.ROOT_SORT_UP_PX).
func show_sim(h: HereticSim, pose: String, side: int, off: Vector2) -> void:
	if _was != Vector2.INF:
		gait.went(h.pos - _was, float(CombatView.steps) / Config.NET_TICK_RATE, Vector2(PlayerSim.facing_vector(h.facing)))
	else:
		gait.used = h.base_speed()
	_was = h.pos
	var name_of: StringName = sheet.shows(gait.move if pose == "walk" else TallSheet.IDLE)
	for m: StringName in SHOWN.get(pose, []):
		if sheet.moves.has(m):
			name_of = m
			break
	var m: TallSheet.Move = sheet.moves[name_of]
	var idles: bool = name_of == TallSheet.IDLE
	var to: Vector2 = Vector2(off.x / DOT + trembles(h), 0.0)
	var falls: float = 0.0
	if pose == "death":
		falls = falling(float(h.state_ticks) / HereticSim.death_ticks())
	elif pose == "hurt" and idles:
		to += thrown(side, 0.0 if h.stunned() else float(h.state_ticks) / HereticSim.hurt_ticks())
	_dark = h.spent
	put(m, _frame(h, m, name_of, sheet.row_in(m, side)), side, LOAD if h.laden and h.alive() else TallSheet.NONE, to, falls, -off.y / DOT,
		ceili((1.0 - risen) * sheet.top))
	if h.kind == HereticSim.ROOT:
		var down: Vector2 = Heretic.root_down()  # the dark under it is laid on the map, as far from its node as its picture is
		_aside = down.x
		_high = -down.y * Ground3D.per_px()


## How far (dots) a bloated one is shaken to a side now, which is soon to burst.
static func trembles(h: HereticSim) -> float:
	var far: float = h.swell()
	if far < TREMBLES_FROM:
		return 0.0
	var tick: int = h.state_ticks if h.alive() else h.burst_in
	return (1.0 if tick / TREMBLE_TICKS % 2 == 0 else -1.0) * (2.0 if far >= HereticSim.ABOUT_TO else 1.0)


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


## Where he who shoots, spits or throws threatens from as he is seen now: what shines there (a root's open mouth, the burning bottle), for the muzzle is where
## they will be only as he lets go; or the muzzle. INF: he lets nothing go, or his sheet does not say from where.
func threatens() -> Vector2:
	var from: Vector2 = muzzle()
	var lit: Vector2 = shining() if from != Vector2.INF else Vector2.INF
	return lit if lit != Vector2.INF else from


## His arm is up till the blow lands; an elite's next one begins as it lands. A bloated one has swollen as far as in that frame just before it bursts, of
## itself or killed: on the tick it does it is gone. A root's mouth that was struck too early stays a frame behind and is never full (Gulp).
func _blow(h: HereticSim, m: TallSheet.Move, row: int) -> int:
	var lands: int = m.lands[row]
	if h.kind == HereticSim.BLOATED:
		return clampi(floori((h.swell() if not h.alive() else h.swell_after(h.state_ticks)) * (lands + 1) + 0.001), 0, lands)
	if h.state != HereticSim.State.ATTACK:  # a hound come down from its leap
		return mini(lands + 1 + (h.cooldown_ticks() - h.cooldown) * (m.frames - lands - 1) / HereticArt.LAND_TICKS, m.frames - 1)
	var tel: int = h.telegraph()
	if h.charges() and h.state_ticks >= tel:
		return lands
	var over: int = h.attack_len() - tel - (h.blows() - 1) * h.num_i("elite_gap")
	var at: int = TallActs.frame(m, HereticArt.blow_ticks(h, h.state_ticks), tel + maxi(over, 1), tel, row)
	return maxi(at - 1, 0) if Gulp.spoiled(h, Feel.local_player()) else at
