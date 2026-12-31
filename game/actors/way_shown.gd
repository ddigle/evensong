class_name WayShown
extends RefCounted
## Which of the eight ways on the map a player is shown looking (Aim.Sector), in a picture with the ground turned (MapCam.turns). The rules know four
## (Player.facing), and there those four are the picture's diagonals: walking straight to its right he faces north or east, whichever came last, so what
## is drawn, a standing dash and a controller at rest take this. Never further from the rules' facing than the way next to it.

## PROVISIONAL (by feel): how much of the way he goes comes into the one shown each tick. The two keys of a diagonal are never let go in one tick: for
## the three or four between them it stays the diagonal. A turn by a quarter or more is there at once.
const EASE: float = 0.23
## PROVISIONAL (by feel): so far past the middle between two of the eight before the other is shown.
const EDGE: float = deg_to_rad(5.0)
const OF_FACING: Dictionary[int, int] = {RigData.Dir.SOUTH: Aim.Sector.SOUTH, RigData.Dir.EAST: Aim.Sector.EAST, RigData.Dir.NORTH: Aim.Sector.NORTH,
	RigData.Dir.WEST: Aim.Sector.WEST}

var sector: int = Aim.Sector.SOUTH
var _way: Vector2 = Vector2.ZERO


## A tick on the way `dir` over the map.
func goes(dir: Vector2) -> void:
	var to: Vector2 = dir.normalized()
	_way = to if _way.dot(to) <= 0.01 else _way.lerp(to, EASE)
	_look(_way)


## He strikes, shoots or looks the way `to`: at once.
func aims(to: Vector2) -> void:
	_way = to.normalized()
	_look(_way)


func _look(to: Vector2) -> void:
	if to != Vector2.ZERO and absf(angle_difference(sector * PI / 4.0, to.angle())) > PI / 8.0 + EDGE:
		sector = Aim.sector(to, sector)


func keep(facing: int) -> void:
	var own: int = OF_FACING[facing]
	if posmod(sector - own + 1, 8) > 2:
		sector = own
		_way = Vector2.ZERO


## Which of a body's four pictures shows it: the picture's own up, down and aside; a diagonal there is a way the rules face, and has its picture.
func picture(facing: int) -> int:
	var seen: int = MapCam.now.side(sector)
	return facing if seen % 2 == 1 else OF_FACING.find_key(seen)
