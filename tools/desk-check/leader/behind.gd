extends "film.gd"
## The player right behind the boss, so that the figure covers him, in the same moments of every attack: which of the two is drawn before the other, and how
## much of the boss is left. Pictures: OUT/<attack>_north_<tick>_<look>.png and OUT/none<attack>_north_<look>.png.

## The look's letter: whether the player is drawn before him (Cards3D.own_before), how much of the boss is left then (BossFightView.own_alpha).
const LOOKS: Dictionary[String, Array] = {"p": [false, 0.4], "s": [true, 0.4], "t": [true, 0.7]}
const NEAR: float = 30.0


func _far(_attack: int) -> float:
	return NEAR


func _shot(name: String, f: BossFight, p: Player) -> void:
	if not name.contains("north"):
		return
	var v: BossFightView = _view()
	for look: String in LOOKS:
		Cards3D.own_before = LOOKS[look][0]
		BossFightView.own_alpha = LOOKS[look][1]
		if v != null:
			v.boss.rig.modulate.a = v.sheer()
		if View3D.live != null:
			for i: int in 2:  # who is before whom goes by the frame before
				View3D.live._process(0.0)
		print("LOOK %s_%s there=%.2f" % [name, look, v.boss.rig.modulate.a if v != null else -1.0])
		await super("%s_%s" % [name, look], f, p)


func _view() -> BossFightView:
	var all: Array[Node] = _main.find_children("BossFight", "", true, false)
	for n: Node in all:
		if n is BossFightView and (n as BossFightView).fight == _main.boss_fight():
			return n
	return null
