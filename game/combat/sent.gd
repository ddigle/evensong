class_name Sent
extends RefCounted
## View only, through a camera of whole dots (Stuck3D.draws): what is seen to leave the hand for a skill whose place the rules have at once. The arrow rain's
## arrows go up out of the picture (Stuck3D), the healing mist's bottle and the night forest's seed fly to where it will be, and only as they break there is it
## seen and heard. The rules wait for nothing: the mist heals first on its 30th tick, the forest strikes on its 30th.

const TICKS: int = 12  ## PROVISIONAL (by eye): so long in the air, near or far: as high a throw is as long a one
## PROVISIONAL (by eye): the arrows: how many, how far up (px) each goes a tick, how far toward their place and apart, and how many ticks one is behind another.
const ARROWS: int = 3
const UP_PX: float = 16.0
const ON_PX: float = 3.0
const APART_PX: float = 1.5
const BEHIND: int = 1


## Whether zone `z` is still on its way: thrown, and not broken yet.
static func flies(z: Arena.Zone) -> bool:
	return z.kind == Arena.ZoneKind.MIST and z.age < TICKS and Stuck3D.draws()


## Where what the player with node instance id `by` lets go leaves him: the place on the map and how high over it (px); INF: he is not here. `thrown`: out of his
## hand, else off what he holds.
static func leaves(by: int, thrown: bool) -> Vector3:
	var p: Player = Creatures.player_of(by)
	if p == null:
		return Vector3.INF
	var aside: Vector2 = CombatView.thrown_aside(p, p.sim_position) if thrown else Vector2.ZERO
	if not thrown and p.character.tall != null:
		aside = CombatView.off(p.sim_position, p.sim_position, p.character.tall.muzzle())
	var at: Vector2 = p.sim_position + MapCam.now.on_map(Vector2(aside.x, 0.0))
	return Vector3(at.x, at.y, Config.SHOT_DRAW_LIFT_PX - aside.y)
