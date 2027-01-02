class_name Capture
extends RefCounted
## M11b: the archer's capture (● game-concept §3, §4 "희귀 생물 포획·사냥은 아처만"; ○ gameplay-design §3.4 "포획: 아처 전용 도구(올가미·덫). 희귀 생물의 HP를
## 일정 이하로 낮춘 뒤 포획 시도 → 컬렉션 등록"; the numbers and the rest PROVISIONAL, Config "M11b"). Pure rules on Player, CreatureSim and
## Creatures, like items/potions.gd: the offline game (core/main.gd) calls begin() when the throw starts and land() on its impact frame.
## M11c: a session's host does the same on its own state (SessionHost._capture, _capture_land): a client's click is a CAPTURE request.
##
## A left click with the snare selected picks the creature under the mouse (target_at) and goes through refusal(): nothing is spent
## and nothing starts unless the player is up and free, an archer, and the creature is a rare one in reach with its HP at or below
## Config.CAPTURE_HP_PCT. Then the throw plays (Config.CAPTURE_ANIM); begin() holds the creature where it stands, so what is in reach at
## the click stays in reach. On the impact frame land() checks everything again (the M6 drink's rule: a creature killed meanwhile, a
## snare gone: nothing is spent), takes one snare and the creature, no dice: the herd registers the capture, its place waits for
## its respawn, and the rare material goes into the inventory (what does not fit lies on the creature's tile). A hit on the archer
## cuts the throw off: nothing spent, and the hold runs out by itself.
##
## ○ 덫 and ○ the herbalist's handover are not built (README "M11b 덫", "M11b 인계").

const SNARE: StringName = &"snare"
## Why a capture was refused (logs, tests).
const WHY_NOT_UP: String = "not up"
const WHY_CARRYING: String = "carrying the altar"
const WHY_PRAYING: String = "praying"
const WHY_PANEL: String = "a panel is open"
const WHY_NOT_ARCHER: String = "archer only"
const WHY_NO_SNARE: String = "no snare"
const WHY_NOTHING: String = "nothing there"
const WHY_PREY: String = "prey cannot be captured"
const WHY_REACH: String = "out of reach"
const WHY_HEALTHY: String = "too healthy"
const WHY_GONE: String = "the creature is gone"


## What a capture did.
class Landed:
	extends RefCounted
	## "" = captured; else why not (nothing was spent).
	var why: String = ""
	var kind: StringName = &""
	var at: Vector2 = Vector2.ZERO
	## The material that went into the inventory, and what lay down for want of room.
	var given: int = 0
	var dropped: int = 0

	func ok() -> bool:
		return why.is_empty()


static func is_snare(id: StringName) -> bool:
	return id == SNARE


## The tick of its action on which a snare lands.
static func impact_tick() -> int:
	return Config.CAPTURE_IMPACT_FRAME * Config.ACTION_FRAME_TICKS


## PROVISIONAL (by eye), view only: so many ticks after the click the rope is seen to leave his hand. The rules hold the animal from the click on and take it on
## impact_tick, and a throw lets go on the tick on which it lands: so the rope was out, and tight, while his arm was still behind him.
const LEAVES_TICK: int = 6


## The tick of a throw whose picture is seen at `tick` of a snare's: his arm comes over till LEAVES_TICK, stays out for as long as the rope is, and goes on from
## there once the animal is taken.
static func seen_tick(tick: int) -> int:
	return tick * impact_tick() / LEAVES_TICK if tick < LEAVES_TICK else maxi(tick, impact_tick())


## The live creature of `herd` the mouse at `mouse` is on: the one whose figure's middle (Creatures.aim_point) is nearest it, within its
## hit box's larger half + Config.CAPTURE_GRAB_PX; the first in the list between two as near. null = none.
static func target_at(herd: Creatures, mouse: Vector2) -> CreatureSim:
	if herd == null:
		return null
	var best: CreatureSim = null
	var best_d: float = INF
	for c: CreatureSim in herd.list:
		if not c.alive():
			continue
		var d: float = Creatures.aim_point(c).distance_to(mouse)
		if d <= maxf(c.num_f("hit_radius_px"), c.num_f("hit_height_px") / 2.0) + Config.CAPTURE_GRAB_PX and d < best_d:
			best = c
			best_d = d
	return best


## The same for the controller's stick, whose way counts and not how far it is pushed (its point lies past the reach at more than half a tilt,
## and nothing shows where): the first creature on the way from `feet` toward `to`, as far as the snare goes; none there: the one at `to`.
static func target_along(herd: Creatures, feet: Vector2, to: Vector2) -> CreatureSim:
	var way: Vector2 = (to - feet).normalized()
	for px: int in range(4, Config.CAPTURE_REACH_PX + 1, 4):
		var c: CreatureSim = target_at(herd, feet + way * px)
		if c != null:
			return c
	return target_at(herd, to)


## Whether creature `c` is within the snare's reach of player `p`: Config.CAPTURE_REACH_PX, feet to feet, and nothing that stops a shot
## between their body points.
## For a session's guest also where his screen has it still, as a blow by hand has it (FoeTrail): one that runs off was within his reach there.
static func in_reach(p: Player, c: CreatureSim) -> bool:
	var late: Vector2 = c.trail.was(c.pos) if p.sees_late and c.trail != null else Vector2.INF
	return _reaches(p, c.pos) or late != Vector2.INF and _reaches(p, late)


static func _reaches(p: Player, at: Vector2) -> bool:
	return p.sim_position.distance_to(at) <= Config.CAPTURE_REACH_PX \
			and Combat.line_clear(p.data, Combat.body_point(p.sim_position), Combat.body_point(at))


## Why player `p` may not snare creature `c` now ("" = it may). `thrown`: the snare is in the air already (land): a window opened since does
## not stop it (loop 12-23: it did for the host and offline, never for a guest, whose windows the host does not know).
static func refusal(p: Player, c: CreatureSim, thrown: bool = false) -> String:
	if not p.vitals.alive():
		return WHY_NOT_UP
	if p.carrying_altar:
		return WHY_CARRYING
	if p.prayer_role == Prayer.Role.PRAYING:
		return WHY_PRAYING
	if p.ui_locked and not thrown:
		return WHY_PANEL
	if p.class_id() != Config.HUNTER_CLASS:
		return WHY_NOT_ARCHER
	if p.inventory.count_of(SNARE) < 1:
		return WHY_NO_SNARE
	if c == null or not c.alive():
		return WHY_NOTHING
	if not c.rare():
		return WHY_PREY
	if not in_reach(p, c) and not (thrown and p.sees_late and c.held() and c.held_by == p.get_instance_id()):
		return WHY_REACH  # a guest's throw that was let go stands: what it holds is no nearer as it lands than it was (in_reach)
	if not c.can_be_taken():
		return WHY_HEALTHY
	return ""


## The throw of player `p` at creature `c` started: `c` is held until the impact frame (Config.CAPTURE_HOLD_SLACK_TICKS past it). M11c:
## `slack` more on a host, whose hold runs on its own clock while a client's frames may come late (Config.NET_CAPTURE_HOLD_SLACK_TICKS).
static func begin(p: Player, herd: Creatures, c: CreatureSim, slack: int = 0) -> void:
	if herd != null and c != null:
		herd.hold(c, impact_tick() + Config.CAPTURE_HOLD_SLACK_TICKS + slack, Combat.body_point(p.sim_position), p.get_instance_id())


## Player `p`'s throw at the creature with id `creature_id` of `herd` reaches its impact frame.
static func land(p: Player, herd: Creatures, creature_id: int) -> Landed:
	var r: Landed = Landed.new()
	var c: CreatureSim = herd.by_id(creature_id) if herd != null else null
	r.why = WHY_GONE if c == null or not c.alive() else refusal(p, c, true)
	if not r.ok():
		return r
	if not Potions.take_one(p.inventory, p.action_slot, SNARE, ItemDB.Grade.NONE):
		r.why = WHY_NO_SNARE
		return r
	r.kind = c.kind
	r.at = c.pos
	herd.capture(c)
	r.dropped = p.inventory.add(Config.RARE_MATERIAL, Config.CAPTURE_MATERIAL_COUNT)
	r.given = Config.CAPTURE_MATERIAL_COUNT - r.dropped
	if r.dropped > 0:
		herd.lay_down(r.at, Config.RARE_MATERIAL, r.dropped)
	return r
