class_name HereticSim
extends RefCounted
## One heretic (M4a: the slice's one enemy kind, melee; 03-pixel heretic sheets): its state and
## the timing of its animations. The arena (combat/arena.gd) runs its behaviour each tick; the view is
## actors/heretic.gd. Values are PROVISIONAL (Config "M4a").
##
## States: IDLE at home, CHASE the target, ATTACK (the telegraph: the knife raised for
## Config.HERETIC_TELEGRAPH_TICKS, then the hit on the hit column, then the rest of the swing; a hit does
## not cut it off, Config.HERETIC_HURT_INTERRUPTS_ATTACK), HURT (staggered), EDGE (its target stepped into
## the altar light: it stands at the edge facing it), RETURN home, DEAD (the death frames, then the corpse
## for Config.HERETIC_CORPSE_TICKS).
##
## Sheets (03-pixel/prompts.md 13차 "M4에 넘길 것"): rows south / east / north, west = east mirrored; walk
## 6, idle 4, hurt 6, death 7 frames in 32 cells (feet y=31, first column 0); attack 8 frames in 64 cells
## (feet y=47, the body at (16, 16), column 0 = the start picture, play from column 1).
##
## 2-3 (● gameplay-design §9 R70, Config.HERETIC_KINDS; Arena.kinds_on): `kind` and `elite`. A bare HereticSim.new() is the
## knife heretic (the M4 one, its numbers the HERETIC_* rows), not an elite. The other
## kinds use the same states (the wire's three bits, the save's range): their own phases live inside ATTACK (the crossbow's aim and shot,
## the firebomb's wind-up and throw, the flagellant's crouch and charge, the priest's cast) and CHASE (keeping a distance, backing off,
## fleeing); a flagellant that runs into a wall is stunned (Arena.stun_heretic). Until each kind has its own sheets they play the knife's.
## R75 (● §9, the second dungeon): the corrupted are three more kinds (corrupted()): the hound (its lunge is a charge), the bloated (its swell is
## its ATTACK's telegraph; killed, its body swells `burst_in` ticks) and the root (rooted(): nothing moves it).

enum State { IDLE, CHASE, ATTACK, HURT, EDGE, RETURN, DEAD }
const KNIFE: StringName = &"knife"
const CROSSBOW: StringName = &"crossbow"
const FIREBOMB: StringName = &"firebomb"
const FLAGELLANT: StringName = &"flagellant"
const PRIEST: StringName = &"priest"
const HOUND: StringName = &"hound"
const BLOATED: StringName = &"bloated"
const ROOT: StringName = &"root"
## The third dungeon's (○ docs/design/foes.md 8).
const HORNED: StringName = &"horned"
const SHADOW: StringName = &"shadow"
const SCORCHER: StringName = &"scorcher"
## 2-4a: every kind in the order of Config.HERETIC_KINDS' rows: a kind's index here is what the wire sends (NetProtocol.EnemyState.kind_byte: at most 32).
const KINDS: Array[StringName] = [KNIFE, CROSSBOW, FIREBOMB, FLAGELLANT, PRIEST, HOUND, BLOATED, ROOT, HORNED, SHADOW, SCORCHER]
## The priest's cast: a heal or a shield (cast_kind).
enum Cast { HEAL, SHIELD, RAISE }
enum Anim { WALK, IDLE, ATTACK, HURT, DEATH }

const STATE_NAMES: PackedStringArray = ["idle", "chase", "attack", "hurt", "edge", "return", "dead"]
const ANIM_NAMES: PackedStringArray = ["walk", "idle", "attack", "hurt", "death"]
## The knife's sheet layout as rule timing (attack_ticks, hit_frame, hurt_ticks, death_ticks). The drawing is the view's: Heretic, HereticArt.
const FRAME_COUNTS: PackedInt32Array = [6, 4, 8, 6, 7]
const FIRST_COLUMN: PackedInt32Array = [0, 0, 1, 0, 0]
## IMPL: walk and idle frame times in ticks (the player's Config.WALK_FRAME_TIME / IDLE_FRAME_TIME).
## From how far swollen on a circle is drawn as about to land (`hot` in deep/warn.gdshaderinc). A bloated one killed past it waits just before it: were it white
## for all of `death_swell`, whoever dodged on the white would be up again before the burst.
const ABOUT_TO: float = 0.84
const WALK_FRAME_TICKS: int = 7
const IDLE_FRAME_TICKS: int = 12

var id: int = 0
var pos: Vector2 = Vector2.ZERO
var trail: FoeTrail = null  # a session's host: Arena.trails
## R93: where the last step of Arena._move_toward began (not saved, not sent: only so that a slide is not walked back and forth).
var step_from: Vector2 = Vector2.INF
## Beside finely divided walls (Arena._move_toward): where it is bound for, how near it has come, and the steps aside since that brought it no nearer.
var bound_for: Vector2 = Vector2.INF
var nearest_yet: float = 0.0
var aside: int = 0
## The way out of a raised altar's light round what stands in the straight one (Arena._walk_out_of_light), looked for once each time.
var way_out: PackedVector2Array = []
var way_sought: bool = false
## By day (not saved): whether it is one of too many (Arena.leave_by_day), and whether it is on its way off, after nobody (Arena._walk_off: the night's
## hounds too), its search for the way, and whether the last one found none.
var sent_off: bool = false
var going_off: bool = false
var way_off: Movement.Search = null
var shut_in: bool = false
var home: Vector2 = Vector2.ZERO
var facing: int = RigData.Dir.SOUTH
var state: int = State.IDLE
var state_ticks: int = 0
var hp: int = Config.HERETIC_HP
## The player it goes after (its node instance id) while has_target.
var target_id: int = 0
var has_target: bool = false
var cooldown: int = 0
## The direction of the attack under way (unit vector toward the target when it started).
var attack_dir: Vector2 = Vector2.DOWN
var walking: bool = false
## Ticks it has been on the way home without getting closer (gives up and makes this its home).
var stuck: int = 0
var home_yet: float = INF  # the nearest it has come on this way home (Arena._go_home)
## M4-fix: ticks since it started watching its target in the light (EDGE, and HURT while watching); at
## Arena.edge_wait_ticks() it walks home. The host's AI only (not sent: a client draws EDGE from its state).
var watch_ticks: int = 0
## M6a: poison (Arena.poison_heretic): damage per poison tick, ticks left, ticks to the next poison tick, and
## who threw it (the thrower's node instance id: a death by poison counts as that player's kill).
var poison_damage: int = 0
var poison_ticks: int = 0
var poison_timer: int = 0
var poison_by: int = 0
## M9a (○ gameplay-design §2.3, Arena.threat_on; the host's AI only, not sent): threat per player (node instance id -> threat),
## and the paladin whose taunt forces it onto him (node instance id, 0 = none) for taunt_ticks more ticks (M9c: a taunt's mark
## is sent; M9 review: it ends early once that paladin is no longer up on its map, Arena._step_heretic).
var threat: Dictionary[int, int] = {}
var taunt_by: int = 0
var taunt_ticks: int = 0
## M9b (host-side state like the threat; M9c: only whether each runs is sent, the enemy batch's marks byte): a stun (the paladin's crushing blow, the miner's rockfall: ticks left, it does nothing
## meanwhile, Config.SKILL_STUN_CANCELS_ATTACK) and a slow (the herbalist's sweep: percent off its walking speed, ticks left).
## R84 (사람이 정함; the host's AI only, not sent, not saved): a player's hit makes it notice that player (alert_by, node instance id)
## from farther than it sees (Config.HERETIC_ALERT_SIGHT_PX) for alert_ticks more ticks (Arena.can_target): shot from out of sight, it
## turns on the archer instead of standing.
var alert_by: int = 0
var alert_ticks: int = 0
## R85: new, or a hit or a taunt since its last look: it looks for its target at its next step (Arena._target_now), not at its next
## look tick.
var look_now: bool = true
var stun_ticks: int = 0
var slow_pct: int = 0
var slow_ticks: int = 0
## The weaker one that waits for that to end (Slow): not sent, and not in a save.
var slow_next: Vector2i = Vector2i.ZERO
## M12b (PROVISIONAL "M12b 넓어진 빛 안의 이단", the host's AI only, not sent): the altar's light (its tier went up, Arena.sync_world; or the altar
## was carried when the world was saved and the file has it back, WorldSave.apply_arena)
## reached it where it stood; it walks straight out (Arena._walk_out_of_light) and this goes off once its box is outside.
var lit_out: bool = false
## The way it walks while it sees nobody (Ambush; the host's AI only, not saved): the points still ahead.
var march: PackedVector2Array = []
## How much of its own speed it goes along it at (Roamers).
var pace: float = 1.0
## It prays and sees nobody (Chapel, Procession; the host's AI only, not saved).
var praying: bool = false
## How long the prayer has run whose ring closes on this priest (ticks; 0: none; Arena.step from Chapel.prayed or Procession.prayed; of who puts a lamp out Snuffer.stood; sent). Not saved.
var prayer: int = 0
## It minds nobody and goes its march (Procession's priest; not saved).
var devout: bool = false
## It runs for help and minds nobody on its way (Runner); it ran or was called once (both not saved).
var errand: bool = false
## The "!" over it for this many ticks more: it has just turned on somebody (Snuffer; not saved).
var startled: int = 0
## It carries the load of the day (Hauler), and runs with it (both not saved: neither is he).
var laden: bool = false
var flees: bool = false
## It keeps a shrine (ShrineWatch; not saved), the one that begins on this tile (ShrineWatch.kept_by; NO_CELL: not asked yet).
var keeper: bool = false
var keeps: Vector2i = Walls.NO_CELL
var called: bool = false
## It attacks again sooner (its kind's fierce_cooldown): one of an ambush in the second dungeon, or of a pack whose leader has howled. Not saved.
var fierce: bool = false
## One of many who came together (the same two): they take turns to attack one player (Arena._has_turn). It stays so for good. Not saved.
var crowd: bool = false
## The tile all of its wave go by (its own place is beside it), and whether it was drawn off its march and has no way back to it yet (Arena._way_back).
var march_by: Vector2i = Vector2i(-1, -1)
var astray: bool = false
## Its own place in the wave's room ((-1, -1): none, or it gave up), which stays its home however often it is drawn off a little; and whether it is
## off its march to look where it last saw its prey (Arena._seek): then back there.
var post: Vector2i = Vector2i(-1, -1)
var seeking: bool = false
## How often it lost sight of its prey, on its march or from its place in the room, since it last struck, and where it last saw it. When, by its clock,
## that last counted, and whether it looked up from its blind walk before that was over (a blow, poison, a taunt: look_now): then no loss counts
## within Config.AMBUSH_BLIND_TICKS of the one before.
var losses: int = 0
var lost_at: int = 0
var stirred: bool = false
var seen_at: Vector2 = Vector2.ZERO
## Ticks it goes on along it without looking for anybody (Arena._march_on), unless something hits it.
var blind_ticks: int = 0
## The last of an ambush, which has not begun an attack yet: no spit bursts it (Config.SPIT_BURSTS_BLOATED). Not saved.
var untried: bool = false
## An ordinary one that leaves Config.BEARER_DROPS (Ambush). format-29: saved (the world file's ARNn, a heretic's marks byte).
var bearer: bool = false
## It carries a torch, as those of a procession do, and keeps it when that is over. format-29: saved (the world file's ARNn, the marks byte).
var torch: bool = false
## Display: ticks since spawning (walk / idle frames), hit flash ticks left.
var clock: int = 0
var flash_ticks: int = 0
## View only, in no rule (Feel): whose blow took HP from it last (node instance id; 0: nobody's blow, a poison's too; -1: not told, on another
## machine than the host's), and how it was struck (Arena.striking).
enum Struck { BY_HAND, AFAR, HAND_SKILL, AFAR_SKILL, SIGNATURE, CAST }
var hurt_by: int = -1
var hurt_how: Struck = Struck.AFAR
## The middle of what struck it, where that was a circle on the ground (px; INF: whoever struck it): Fall.
var hurt_from: Vector2 = Vector2.INF
## Its shield took half of that (guards).
var hurt_guarded: bool = false
## 2-3: its kind (Config.HERETIC_KINDS) and whether it is an elite (saved; 2-4a: and sent, the enemy batch's marks byte).
var kind: StringName = KNIFE
var elite: bool = false
## The players who hit or taunted this elite (node instance ids; this run's memory only): it is each one's (Collection, "elite").
var met: Dictionary[int, bool] = {}
## Talents.LEADER: it cowered at another's fall once (not saved).
var cowed: bool = false
## What it was stunned by last is a talent (its stars are in their colour, Heretic; not saved, nor known to a session's client).
var by_talent: bool = false
## Named elites (Config.HERETIC_TRICKS): this elite has its kind's other trick (Arena.tricks_on; not saved: rolled from the id again).
## oath: this crouch is the flagellant's short one; ring: the firebomb lays its fires round itself; spent: the priest has raised one;
## sinks: how often the root sank, sink_in: ticks before it comes up at attack_at (0: it stands). format-29: spent and sinks are saved
## (the world file's ARNn, a heretic's marks byte: sinks 0..WorldSave.SINKS_MAX).
var trick: bool = false
var oath: bool = false
var ring: bool = false
var spent: bool = false
## How many attacks the horned one has begun (the host's only, not saved): every Config.HERETIC_KINDS slam_every-th is the heavy one.
var swings: int = 0
var sinks: int = 0
var sink_in: int = 0
## 2-3 (the host's AI only, not sent; cleared when its map empties): what an attack locked when it started: the firebomb's landing spot,
## the priest's cast (on whom, a heal or a shield), the elite's extra blows left (the crossbow's bolts, the firebomb's flask, the
## flagellant's charge), how far a charge has gone (px) and the players it passed while they dodged (node instance ids).
var attack_at: Vector2 = Vector2.ZERO
var cast_on: int = 0
var cast_kind: int = Cast.HEAL
var extra_left: int = 0
var charge_px: float = 0.0
var charge_passed: Dictionary[int, bool] = {}
## R75 (not saved, gone when its map empties): the ticks before a killed bloated one's body bursts (0: it will not).
var burst_in: int = 0
## (Display.) How far (0..1) it had swollen of itself when it was killed: its body swells on from there, it does not shrink first.
var swelled: float = 0.0
## Who killed it (a player's node instance id; 0: nobody, it burst by itself): the burst of its body is theirs.
var killer: int = 0
## The arena's tick a player last struck or poisoned it, and whether what killed it was lava nobody led it into (Arena._scald): it leaves nothing.
var struck_at: int = -1000000
var unearned: bool = false
## R75 (display, not saved): its last attack was a charge that ran to its end (not one a stun or an emptied map cut off): the hound's bite
## and landing show (HereticArt.pose).
var lunged: bool = false
## The players who struck this root from before it while its mouth was not full yet, in its attack under way (Gulp; not saved, not sent).
var spoiled: Dictionary[int, bool] = {}
var gulped: bool = false  # it swallowed its spit in this attack (as `spoiled`)
## 2-3: a priest's shield on it: the damage it still absorbs and the ticks it lasts (gone when its map empties). Display: the ticks a
## priest's heal still shows on it (Config.HERETIC_HEAL_SHOW_TICKS).
var shield: int = 0
var shield_ticks: int = 0
var heal_ticks: int = 0


## 2-3: kind `k`'s number `key` (Config.HERETIC_KINDS; 0 when the row has none).
static func kind_num(k: StringName, key: String) -> float:
	var row: Dictionary = Config.HERETIC_KINDS.get(k, Config.HERETIC_KINDS[KNIFE])
	var v: float = row.get(key, 0.0)
	return v


func num(key: String) -> float:
	return kind_num(kind, key)


func num_i(key: String) -> int:
	return roundi(kind_num(kind, key))


## Named elites: its trick's number `key` (Config.HERETIC_TRICKS).
func trick_num(key: String) -> float:
	var row_of: Dictionary = Config.HERETIC_TRICKS.get(kind, {})
	var v: float = row_of.get(key, 0.0)
	return v


## An elite with its kind's first trick (HERETIC_KINDS elite_*).
func again() -> bool:
	return elite and not trick


## One of the third dungeon's.
func deep() -> bool:
	return kind == HORNED or kind == SHADOW or kind == SCORCHER


## Whether the horned one's shield is between it and what comes from `from` (px) now: the side it looks to is covered, whatever it does, but for a stun.
## Who strikes asks it with where his blow comes from as it lands (Arena.hit_heretic does for every blow there is).
func guards(from: Vector2, looks: int = -1) -> bool:
	return kind == HORNED and alive() and not stunned() and from.is_finite() and (from - pos).dot(Vector2(PlayerSim.facing_vector(facing if looks < 0 else looks))) > 0.0


## The horned one's attack is the heavy one (of its last, while it is at none): then attack_at is where it comes down.
func slams() -> bool:
	return kind == HORNED and attack_at != Vector2.ZERO


## The shadow is nowhere: no blow, no shot and nobody's hand meets it.
func gone() -> bool:
	return kind == SHADOW and state == State.ATTACK and state_ticks < num_i("gone")


## A blow can meet it.
func open() -> bool:
	return alive() and not gone()


## The shadow is back and has not struck yet: a blow that hurts it now breaks it off.
func breaks_off() -> bool:
	return kind == SHADOW and state == State.ATTACK and not gone() and state_ticks < telegraph()


## Where the scorcher's fires come down: a line through attack_at, an elite's a cross.
func line_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var way: Vector2 = pos.direction_to(attack_at) * num("line_gap_px")
	var far: int = num_i("line_spots") / 2
	for i: int in range(-far, far + 1):
		out.append(attack_at + way * i)
		if elite and i != 0:
			out.append(attack_at + way.orthogonal() * i)
	return out


## Where the trick's fires (firebomb) or pools (bloated) come to lie round it.
func ring_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n: int = roundi(trick_num("spots"))
	for i: int in n:
		out.append(pos + Vector2(trick_num("ring_px"), 0.0).rotated(TAU * (float(i) / n + posmod(id, 5) / 5.0)))
	return out


## How far what its trick is about to do has come (0..1; 0: nothing under way): the firebomb's ring, the priest's raising, the bloated one's
## swelling, the root on its way up (Arena.trick_marks).
## The same of what the third dungeon's are about to do.
func trick_fill() -> float:
	if deep():
		return clampf(float(state_ticks) / maxi(telegraph(), 1), 0.0, 1.0) if telegraphing() and attack_at != Vector2.ZERO else 0.0
	if not trick:
		return 0.0
	if sink_in > 0 and alive():
		return 1.0 - float(sink_in) / maxf(trick_num("sink"), 1.0)
	if kind == BLOATED:
		return swell()
	var shows: bool = kind == FIREBOMB and ring or kind == PRIEST and cast_kind == Cast.RAISE
	return clampf(float(state_ticks) / maxi(telegraph(), 1), 0.0, 1.0) if shows and telegraphing() else 0.0


## 2-3: its full HP (the kind's; an elite's Config.HERETIC_ELITE_HP_PCT percent of it). The knife's = Config.HERETIC_HP.
func max_hp() -> int:
	return max_hp_of(kind, elite)


## 2-4a: the full HP of a heretic of kind `k` (an elite with `is_elite`): the most the wire takes for one.
static func max_hp_of(k: StringName, is_elite: bool) -> int:
	var base: int = roundi(kind_num(k, "hp"))
	return base * Config.HERETIC_ELITE_HP_PCT / 100 if is_elite else base


## 2-3: it becomes kind `k` (an elite with `is_elite`) at its full HP.
func make(k: StringName, is_elite: bool) -> void:
	kind = k if Config.HERETIC_KINDS.has(k) else KNIFE
	elite = is_elite
	hp = max_hp()


## Named elites: how near a player is when it first strikes (px): its trick's name shows a little before (Main).
func first_strike_px() -> float:
	match kind:
		CROSSBOW, FIREBOMB:
			return num("keep_max_px")
		FLAGELLANT, HOUND:
			return num("charge_range_px")
		PRIEST:
			return num("cast_range_px")
		ROOT:
			return num("bolt_range_px")
		SHADOW:
			return num("vanish_range_px")
		SCORCHER:
			return num("keep_max_px")
	return 0.0


## 2-3: its walking speed unslowed (the knife's = Config.HERETIC_SPEED), its sight (Config.HERETIC_SIGHT_PX), its telegraph and its
## cooldown after an attack (Config.HERETIC_TELEGRAPH_TICKS, HERETIC_ATTACK_COOLDOWN_TICKS).
func base_speed() -> float:
	return Config.RUNNER_SPEED if errand else num("speed")


func sight() -> float:
	return num("sight_px")


func telegraph() -> int:
	return roundi(trick_num("telegraph")) if oath else num_i("slam_telegraph" if slams() else "telegraph")


func cooldown_ticks() -> int:
	return num_i("fierce_cooldown") if fierce and num_i("fierce_cooldown") > 0 else num_i("cooldown")


## 2-3: how long an attack it starts lasts (ticks): the knife's the M4 swing (attack_ticks; an elite's second slash later), the crossbow's
## and the firebomb's its telegraph, its extra blows and its recover, the priest's its telegraph and recover. The flagellant's charge
## ends by itself (Arena): its crouch counts here.
func attack_len() -> int:
	match kind:
		KNIFE:
			if trick:
				return maxi(attack_ticks(row()), telegraph() + roundi(trick_num("leap")))
			return attack_ticks(row()) + (num_i("elite_gap") if elite else 0)
		CROSSBOW:
			return telegraph() + (num_i("elite_gap") * (num_i("elite_shots") - 1) if again() else 0) + num_i("recover")
		FIREBOMB:
			return telegraph() + (num_i("elite_gap") if again() else 0) + num_i("recover")
	return telegraph() + num_i("slam_recover" if slams() else "recover")


## How many ticks more a hound stands where its leap ended, the first of its cooldown ("rest"; an elite's after its last leap): the time to
## strike back.
func rest_left() -> int:
	return maxi(num_i("rest") - (cooldown_ticks() - cooldown), 0) if lunged else 0


## 2-3: a charging flagellant (past its crouch). R75: or a lunging hound.
func charging() -> bool:
	return charges() and state == State.ATTACK and state_ticks > telegraph()


## R75: its attack is a crouch and a charge (Arena._charge).
func charges() -> bool:
	return kind == FLAGELLANT or kind == HOUND


## R75: one of the second dungeon's corrupted.
func corrupted() -> bool:
	return kind == HOUND or kind == BLOATED or kind == ROOT


## R75: grown into the ground: it never walks and no blow pushes it.
func rooted() -> bool:
	return kind == ROOT


## R75: how far a bloated one has swollen before it bursts (0..1), alive or dead.
func swell() -> float:
	if kind != BLOATED:
		return 0.0
	if burst_in > 0:
		var t: float = 1.0 - float(burst_in) / maxi(num_i("death_swell"), 1)
		return t if t >= ABOUT_TO else lerpf(minf(swelled, ABOUT_TO), ABOUT_TO, t / ABOUT_TO)
	return swell_after(state_ticks) if telegraphing() else 0.0


## Killed: dead from this tick on.
func fall() -> void:
	swelled = swell_after(state_ticks) if kind == BLOATED and state == State.ATTACK else 0.0
	state = State.DEAD
	state_ticks = 0


## How far a bloated one has swollen `ticks` after it began to.
func swell_after(ticks: int) -> float:
	return clampf(float(ticks) / maxi(telegraph(), 1), 0.0, 1.0)


## 2-3: the crossbow aiming (its aim line shows), the firebomb winding up (its landing ring), the flagellant crouching, the priest casting.
func telegraphing() -> bool:
	return state == State.ATTACK and state_ticks < telegraph() and alive() and not stunned()


func shielded() -> bool:
	return alive() and shield > 0


func alive() -> bool:
	return state != State.DEAD


func row() -> int:
	return RigData.sheet_row(facing)


## The attack frame (0-based played frame) the knife lands on for sheet row `r`.
static func hit_frame(r: int) -> int:
	return Config.HERETIC_HIT_COLUMN[r] - FIRST_COLUMN[Anim.ATTACK]


## Ticks an attack in sheet row `r` lasts: the telegraph, then the frames from the hit frame on.
static func attack_ticks(r: int) -> int:
	return Config.HERETIC_TELEGRAPH_TICKS + (FRAME_COUNTS[Anim.ATTACK] - hit_frame(r)) * Config.HERETIC_ATTACK_FRAME_TICKS


## The attack frame shown `t` ticks into an attack in row `r`: the frames before the hit frame at the
## attack frame time, the last of them held until the telegraph ends, then on from the hit frame.
static func attack_frame(r: int, t: int) -> int:
	var pre: int = hit_frame(r)
	if t < Config.HERETIC_TELEGRAPH_TICKS:
		return mini(t / Config.HERETIC_ATTACK_FRAME_TICKS, maxi(pre - 1, 0))
	return mini(pre + (t - Config.HERETIC_TELEGRAPH_TICKS) / Config.HERETIC_ATTACK_FRAME_TICKS,
		FRAME_COUNTS[Anim.ATTACK] - 1)


static func hurt_ticks() -> int:
	return FRAME_COUNTS[Anim.HURT] * Config.HERETIC_HURT_FRAME_TICKS


static func death_ticks() -> int:
	return FRAME_COUNTS[Anim.DEATH] * Config.HERETIC_DEATH_FRAME_TICKS


## The animation and frame to show now. M9b: a stunned heretic shows its hurt pose, frame Config.SKILL_STUN_FRAME held.
func anim() -> int:
	if stunned():
		return Anim.HURT
	match state:
		State.ATTACK:
			return Anim.ATTACK
		State.HURT:
			return Anim.HURT
		State.DEAD:
			return Anim.DEATH
	return Anim.WALK if walking else Anim.IDLE


func frame() -> int:
	if stunned():
		return Config.SKILL_STUN_FRAME
	match state:
		State.ATTACK:
			return attack_frame(row(), state_ticks)
		State.HURT:
			return mini(state_ticks / Config.HERETIC_HURT_FRAME_TICKS, FRAME_COUNTS[Anim.HURT] - 1)
		State.DEAD:
			return mini(state_ticks / Config.HERETIC_DEATH_FRAME_TICKS, FRAME_COUNTS[Anim.DEATH] - 1)
	var own: int = clock + chance() % (WALK_FRAME_TICKS * IDLE_FRAME_TICKS * 12)  # a pack comes up in one tick: it does not step and breathe as one
	if walking:
		return (own / WALK_FRAME_TICKS) % FRAME_COUNTS[Anim.WALK]
	return still_frame()


## The frame of one that only stands there.
func still_frame() -> int:
	return ((clock + chance() % (WALK_FRAME_TICKS * IDLE_FRAME_TICKS * 12)) / IDLE_FRAME_TICKS) % FRAME_COUNTS[Anim.IDLE]


## A number of its own, the same on every screen: for what only the picture needs (its id cannot do: a pack's may all be odd). None without an id.
func chance() -> int:
	return absi(hash(id)) if id > 0 else 0


## 2-3: the blows one attack lands: one; an elite knife's two, an elite crossbow's elite_shots bolts, an elite firebomb's two flasks.
func blows() -> int:
	if not again():
		return 1
	match kind:
		KNIFE, FIREBOMB:
			return 2
		CROSSBOW:
			return maxi(num_i("elite_shots"), 1)
	return 1


## The knife is out (the telegraph and the swing): every attack frame but the start picture's.
func knife_out() -> bool:
	return state == State.ATTACK


## View only: how far its corpse has fallen to ash (0..1, whole at finished()), over the last `over` ticks it lies.
func ashen(over: int) -> float:
	return clampf(1.0 - float(death_ticks() + Config.HERETIC_CORPSE_TICKS - state_ticks) / over, 0.0, 1.0) if state == State.DEAD else 0.0


## Gone for good (the corpse has lain long enough).
func finished() -> bool:
	return state == State.DEAD and state_ticks >= death_ticks() + Config.HERETIC_CORPSE_TICKS


func describe() -> String:
	var what: String = "" if kind == KNIFE and not elite else " %s%s" % [kind, " elite" if elite else ""]  # 2-3
	return "heretic %d%s %s hp=%d at %.1f,%.1f facing=%s" % [id, what, STATE_NAMES[state], hp, pos.x, pos.y,
		RigData.DIR_NAMES[facing]]


## M6a: poisoned now (M6-fix: only while alive; a dead heretic's poison has ended).
func poisoned() -> bool:
	return alive() and poison_ticks > 0


## M9a: a taunt forces it now (alive only).
func taunted() -> bool:
	return alive() and taunt_ticks > 0 and taunt_by != 0


## M9a: its threat on the player with node instance id `player_id` (0 when none).
func threat_of(player_id: int) -> int:
	var v: int = threat.get(player_id, 0)
	return v


## M9a: the highest threat it holds on anyone (0 when none).
func top_threat() -> int:
	var top: int = 0
	for v: int in threat.values():
		top = maxi(top, v)
	return top


## M9b: stunned now (alive only).
func stunned() -> bool:
	return alive() and stun_ticks > 0


## M9b: slowed now (alive only).
func slowed() -> bool:
	return alive() and slow_ticks > 0 and slow_pct > 0


## One more slow on it, and a tick of what it has (Slow).
func slow_more(pct: int, ticks: int) -> void:
	_slowed_by(Slow.add(Vector2i(slow_pct, slow_ticks), slow_next, Vector2i(pct, ticks)))


func slow_tick() -> void:
	if slow_ticks > 0:
		_slowed_by(Slow.tick(Vector2i(slow_pct, slow_ticks), slow_next))


func _slowed_by(both: Array[Vector2i]) -> void:
	slow_pct = both[0].x
	slow_ticks = both[0].y
	slow_next = both[1]


## M9b: no stun, no slow (a death, the map emptying). 2-3: and no priest's shield.
func end_skill_effects() -> void:
	stun_ticks = 0
	slow_pct = 0
	slow_ticks = 0
	shield = 0
	shield_ticks = 0
