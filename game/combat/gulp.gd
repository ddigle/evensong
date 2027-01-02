class_name Gulp
extends RefCounted
## A root (HereticSim.ROOT) struck in its mouth while that is full swallows its own spit (○ 2027-01-01, docs/design/foes.md: "뿌리 아가리"): that spit does not leave it, an elite's
## none of the three, and does to the root itself what it would have done to a player. In the mouth: from before it, as it aims. One blow a spit: who struck
## from there before the mouth was full has spoiled it for himself, and on his own screen it opens no farther then (TallFoe), so a full one is always one to be struck.
## Who stands near strikes as he sees it open; who shoots from afar has to know when it spits next: always as long after the last.
## In a session the host alone says what is swallowed, by its own time as with every blow. Nothing is sent for it: a guest sees the attack jump to where the mouth
## shuts (its `since`) and the burst, and knows of his own early blows himself (NetCombat._spoil).

## PROVISIONAL (by its picture: the last third of the telegraph is the last of the three before it spits): from what part of it on the mouth is full.
const FULL_FROM: float = 2.0 / 3.0
## PROVISIONAL: how far to the side of its aim a blow still goes in (degrees).
const WITHIN_DEG: float = 45.0
## IMPL: what strikes from no farther off than this (px) comes from above it, not from before it.
const ABOVE_PX: float = 4.0
## PROVISIONAL (by its picture: the mouth begins to close): how far into its "recover" it is then.
const SHUTS: int = 8
## PROVISIONAL (counted, 2027-01-01): how much longer it then waits (ticks). Without it the next full mouth comes three swings of a sword after the last: who stood before
## an elite and never let go of the button had 89 of 100 of its spits. So he has 15; with 8 or 28 he would have 31 or 46.
const CHOKES: int = 12


## The tick of its telegraph from which on the mouth of `h` is full.
static func full_at(h: HereticSim) -> int:
	return ceili(h.telegraph() * FULL_FROM)


static func full(h: HereticSim) -> bool:
	return h.rooted() and h.telegraphing() and h.state_ticks >= full_at(h)


## Whether its mouth opens only half way on the screen of `who`, who has struck it too early. A friend beside him has his own chance, and sees it full.
static func spoiled(h: HereticSim, who: Player) -> bool:
	return who != null and h.rooted() and h.telegraphing() and h.spoiled.has(who.get_instance_id())


## A blow of the player with node instance id `by` gets through to `h` in arena `a` (hit_heretic). True: it swallows its spit, and is over that already.
static func takes(a: Arena, h: HereticSim, by: int) -> bool:
	if not h.rooted() or not h.telegraphing() or not before(h, comes_from(a, h, by)):
		return false
	if not full(h):
		h.spoiled[by] = true
		return false
	if h.spoiled.has(by):
		a.count("gulps_spoiled")
		return false
	h.state_ticks = h.telegraph() + mini(SHUTS, h.num_i("recover"))
	h.gulped = true
	a.add_burst(Arena.BurstKind.GULP, h.pos + h.attack_dir * Config.TILE / 2.0, float(Config.TILE), 0, by)
	a.count("gulps")
	return true


## Where what strikes `h` now comes from (px; INF: from nowhere, or no player's: what another foe did in his name).
static func comes_from(a: Arena, h: HereticSim, by: int) -> Vector2:
	if by == 0:
		return Vector2.INF
	if a.striking_way != Vector2.ZERO:
		return h.pos - a.striking_way * Config.TILE
	if a.striking_from.is_finite():
		return a.striking_from
	var p: Player = Creatures.player_of(by)
	return p.sim_position if p != null and a.striking in [HereticSim.Struck.BY_HAND, HereticSim.Struck.HAND_SKILL] else Vector2.INF


## Whether what comes from `at` (px) comes from before it.
static func before(h: HereticSim, at: Vector2) -> bool:
	return at.is_finite() and at.distance_to(h.pos) > ABOVE_PX and absf(h.attack_dir.angle_to(at - h.pos)) <= deg_to_rad(WITHIN_DEG)
