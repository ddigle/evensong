extends "film.gd"
## The player right behind the boss, so that the figure covers him, in the same moments of every attack: the boss is see-through and he is drawn before it
## (Cards3D.before_boss). Pictures: OUT/<attack>_north_<tick>.png and OUT/none<attack>_north.png.

const NEAR: float = 30.0


func _far(_attack: int) -> float:
	return NEAR


func _shot(name: String, f: BossFight, p: Player) -> void:
	if name.contains("north"):
		await super(name, f, p)
