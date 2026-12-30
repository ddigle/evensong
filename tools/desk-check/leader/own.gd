extends "film.gd"
## The thin white ring round the player's own feet, in the circles that fill where he stands: with it (p) and without it there (w: DeepWarn.own_in_circle).
## Pictures: OUT/<attack>_<side>_<tick>_<look>.png.


func _shot(name: String, f: BossFight, p: Player) -> void:
	if name.contains("west"):
		return
	for look: String in ["p", "w"]:
		DeepWarn.own_in_circle = look == "p"
		if View3D.live != null:
			View3D.live._process(0.0)
		await super("%s_%s" % [name, look], f, p)
