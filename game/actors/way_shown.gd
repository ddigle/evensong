class_name WayShown
extends RefCounted
## Which of the eight ways on the map a player is shown looking (Aim.Sector). It matters in a picture with the ground turned (MapCam.turns): the rules know four
## (Player.facing), and there those four are the picture's diagonals: walking straight to its right he faces north or east, whichever came last, so what
## is drawn, a standing dash and a controller at rest take this. Never further from the rules' facing than the way next to it, but in a dash (Player._drawn_facing).

## PROVISIONAL (by feel): how much of the way he goes comes into the one shown each tick. The two keys of a diagonal are never let go in one tick: for
## the three or four between them it stays the diagonal. A turn by a quarter or more is there at once.
const EASE: float = 0.23
## PROVISIONAL (measured on packs of hounds and the deer herd: at 0.23 a picture went to and fro five times in a minute's walk): the same for who is no player.
## Along a wall, a tree or one another they go by turns this way and that, and what is shown is the way between.
const EASE_SLOW: float = 0.15
## PROVISIONAL (by feel): so far past the middle between two of the eight before the other is shown.
const EDGE: float = deg_to_rad(5.0)
## PROVISIONAL (by eye): so near to the middle between two of the four pictures (about 10 degrees) a blow has the one of the rules' facing, as a walk there has.
const NEAREST: float = 0.25
const OF_FACING: Dictionary[int, int] = {RigData.Dir.SOUTH: Aim.Sector.SOUTH, RigData.Dir.EAST: Aim.Sector.EAST, RigData.Dir.NORTH: Aim.Sector.NORTH,
	RigData.Dir.WEST: Aim.Sector.WEST}

var sector: int = Aim.Sector.SOUTH
var _way: Vector2 = Vector2.ZERO
var _at: Vector2 = Vector2.INF
## The way he struck, till he goes another (ZERO: he does not strike).
var _struck: Vector2 = Vector2.ZERO


## `ticks` on the way `dir` over the map.
func goes(dir: Vector2, ticks: float = 1.0) -> void:
	var to: Vector2 = dir.normalized()
	_way = to if _way.dot(to) <= 0.01 else _way.lerp(to, 1.0 - pow(1.0 - EASE, ticks))
	_struck = Vector2.ZERO
	_look(_way)


## He strikes, shoots or looks the way `to`: at once. `facing` is the rules' of that same tick.
func aims(to: Vector2, facing: int) -> void:
	_way = to.normalized()
	_struck = _way
	_look(_way)
	_between(facing)


## A quarter from the rules' `facing`: the way between the two. They face from the feet and in four ways, he strikes from his body in all: what he looks at lies
## about there, and near the edge of two of the four the facing goes to and fro.
func _between(facing: int) -> void:
	var off: int = posmod(sector - OF_FACING[facing] + 4, 8) - 4
	if absi(off) == 2:
		sector = posmod(OF_FACING[facing] + signi(off), 8)


func _look(to: Vector2) -> void:
	if turned_by(to):
		sector = Aim.sector(to, sector)


## Whether he is shown another way once he looks `to`.
func turned_by(to: Vector2) -> bool:
	return to != Vector2.ZERO and absf(angle_difference(sector * PI / 4.0, to.angle())) > PI / 8.0 + EDGE


## A foe, a beast or one of the village at `at`, who faces `facing` by the rules: which of the four pictures to draw him with. He is seen to go the way he moves
## (backwards, with his face to whom he backs away from), unless he strikes (`to`) or does not go by himself (`still`: thrown, or fallen).
func of(at: Vector2, facing: int, to: Vector2 = Vector2.ZERO, still: bool = false) -> int:
	if MapCam.now.turns == 0:
		return facing
	var by: Vector2 = at - _at if _at.is_finite() else Vector2.ZERO
	_at = at
	_struck = Vector2.ZERO
	if to != Vector2.ZERO:
		aims(to, facing)
	elif not still and by.length_squared() > 0.0001:
		_way = _way.lerp(by.normalized() if by.dot(Vector2(PlayerSim.facing_vector(facing))) >= 0.0 else -by.normalized(), EASE_SLOW)
		_look(_way)
	_between(facing)
	keep(facing)
	return picture(facing)


## Which side of the rules' `facing` it is: -1 the way before it (Aim.Sector: against the clock), 0 the same, 1 the one after.
func turn(facing: int) -> int:
	return clampi(posmod(sector - OF_FACING[facing] + 4, 8) - 4, -1, 1)


## Somebody else's blow, as his state tells it (NetProtocol.PlayerState.turn).
func told(facing: int, side: int) -> void:
	sector = posmod(OF_FACING[facing] + side, 8)
	_way = Vector2.from_angle(sector * PI / 4.0)
	_struck = Vector2.ZERO


func keep(facing: int) -> void:
	var own: int = OF_FACING[facing]
	if posmod(sector - own + 1, 8) > 2:
		sector = own
		_way = Vector2.ZERO
	if _struck.dot(Vector2(PlayerSim.facing_vector(facing))) < 0.0:
		_struck = Vector2.ZERO


## Which of a body's four pictures shows it: the picture's own up, down and aside; a diagonal there is a way the rules face, and has its picture. A blow nearer
## to one of the four has that one, for his picture tells where it goes.
func picture(facing: int) -> int:
	var blow: Vector2 = MapCam.now.in_picture(_struck)
	if absf(absf(blow.x) - absf(blow.y)) > NEAREST:
		return RigData.facing_toward(Vector2.ZERO, blow)
	var seen: int = MapCam.now.side(sector)
	return facing if seen % 2 == 1 else OF_FACING.find_key(seen)
