extends "film.gd"
## A boss who stands before the player, in the same moments: when his figure is drawn see-through, and which of the two is before the other.
## Pictures: OUT/<attack>_north_<tick>_<look>.png and OUT/none<attack>_north_<look>.png: only north of him can he hide anything.

## The look's letter: whether he is see-through before a circle too (BossFightView.for_circles), whether the player is drawn before him (Cards3D.own_before).
const LOOKS: Dictionary[String, Array] = {"p": [false, false], "q": [true, false], "r": [true, true]}


func _shot(name: String, f: BossFight, p: Player) -> void:
	if not name.contains("north"):
		return
	var v: BossFightView = _view()
	for look: String in LOOKS:
		BossFightView.for_circles = LOOKS[look][0]
		Cards3D.own_before = LOOKS[look][1]
		if v != null:
			v.boss.rig.modulate.a = VillageView.BEHIND_ALPHA if v.someone_behind() else 1.0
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
