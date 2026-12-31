extends "res://tests/base_test.gd"
## BurningGround3D: its flames stand where it hurts and nowhere else, and the flat game lays none on the map in the turned look.


func run() -> Array[String]:
	var radius: float = HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px")
	for id: int in 40:
		var spots: Array[Vector4] = BurningGround3D.spots(id, radius)
		check(spots.size() == 12, "twelve flames (%d)" % spots.size())
		for s: Vector4 in spots:
			check(Vector2(s.x, s.y).length() <= radius * 0.9 and s.w > 20.0, "fire %d: a flame within the rim (%s)" % [id, s])
	check(BurningGround3D.spots(1, radius) != BurningGround3D.spots(2, radius), "no fire like the one before")
	var was: MapCam = MapCam.now
	var a: Arena = Arena.new()
	a.setup(WorldData.new(Vector2i(20, 20)), 1)
	a._lay_fire(Vector2(160, 160), 1)
	var v: HereticKindsView = HereticKindsView.new()
	v.arena = a
	check(v.burnt().size() == 1, "through the game's own camera it is drawn as it was")
	MapCam.now = MapCam.MA
	check(v.burnt().is_empty() and a.fires.size() == 1, "in the turned look it burns, and is not drawn on the map")
	check(BurningGround3D.near(Vector4(10, 10, 0, 0)) > BurningGround3D.near(Vector4(0, 0, 0, 0)), "nearer is farther down the picture")
	MapCam.now = was
	return failures
