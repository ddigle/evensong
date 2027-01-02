class_name CloseAim
extends RefCounted
## With the mouse on a foe (or NEAR_PX beside him) whom a melee blow reaches, it goes from his feet to the foe's. Else it goes from his chest to the mouse (Combat.aim_origin), and of a foe
## right before him that is up to 40 degrees past him, with the mouse on his head or his feet: he was struck, but he who struck looked aside of him, and so did the
## stroke. For who aims only: the blow's aim code is sent as ever. The bow, the staff, what works on the ground and the controller are as they were.

## OFF: as without it (to compare). FOE: the tip at his feet (AimMark3D) stays where the mouse is. MARK: it turns to the foe as well, in TURN_TICKS.
enum Way {OFF, FOE, MARK}
const WORDS: Dictionary[String, Way] = {"off": Way.OFF, "foe": Way.FOE, "mark": Way.MARK}
## PROVISIONAL: as long as this (ticks) the tip takes for a turn of 45 degrees.
const TURN_TICKS: float = 6.0
## PROVISIONAL (○ 2027-01-03, combat.md): the mouse so near (px) beside a foe is on him too, if it is on nobody. Of a hand that shakes by 4 px on a head one blow in six went
## more than 45 degrees aside of him, with this three in a hundred.
const NEAR_PX: float = 4.0

static var way: Way = Way.FOE


## The aim code of the blow of `p` by the skill of slot `slot` or (below 0) with what he holds, the mouse at `at`; `to_mouse`: the mouse's, which it is where that is on
## nobody whom it reaches, and where by that it is a wall's or a crop's (Arena.pick_points_at, harvests): who stands at its edge does not make a blow of that.
static func of(p: Player, at: Vector2, slot: int, to_mouse: int) -> int:
	var reach: float = reach_of(p, slot)
	if way == Way.OFF or reach <= 0.0 or Pad.on and p.test_aim == null or not p.arena_provider.is_valid():
		return to_mouse
	var a: Arena = p.arena_provider.call()
	var feet: Vector2 = Skills.foe_at(a, at, p.sim_position, reach, 0.0 if Skills.foe_at(a, at) != Vector2.INF else NEAR_PX)
	if feet == Vector2.INF or feet.distance_to(p.sim_position) < Combat.ON_ORIGIN_PX:
		return to_mouse
	if slot < 0:
		var item: StringName = p.inventory.selected_stack().id
		if Combat.is_mining_swing(a.data, item, p.aim_cell) and not a.pick_points_at(p, item, to_mouse) or Arena.harvests(a, p, item, p.aim_cell, to_mouse):
			return to_mouse
	return Combat.aim_code(feet - p.sim_position)


## How far a blow of `p` reaches, by the skill of slot `slot` or (below 0) with what he holds (px); 0: that is no melee blow.
static func reach_of(p: Player, slot: int) -> float:
	if slot >= 0:
		var id: StringName = Skills.slot_skill(p, slot)
		return Skills.num_f(id, "reach_px") if id in HeldBlow.SKILLS else 0.0
	var held: ItemStack = p.inventory.selected_stack()
	var a: Combat.Attack = Combat.attack_of(p, held.id) if held != null else null
	return a.reach if a != null and a.kind == Combat.Kind.MELEE else 0.0
