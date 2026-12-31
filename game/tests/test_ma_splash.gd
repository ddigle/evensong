extends "res://tests/base_test.gd"
## View only: a thrown potion that broke, in whole dots in the turned look (Splash3D), on the upper picture in every other (CombatView).

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")


func run() -> Array[String]:
	check_eq(Vector2i(ShotArt.sheet("smash").get_size()), Vector2i(Splash3D.COLUMNS, 3) * int(Splash3D.CELL * MapCam.DOTS_PX), "a row for each effect, by fine_splash.gdshader's cells")
	check_eq(Splash3D.cell_of(Potions.effect_of(&"potion_healing"), 0), 0, "the first: healing, as it breaks")
	check_eq(Splash3D.cell_of(2, Config.SPLASH_SHOW_TICKS - 1), Splash3D.COLUMNS * 3 - 1, "the last: the poison's last")
	check_eq(Splash3D.cell_of(1, Config.SPLASH_SHOW_TICKS * 9), Splash3D.COLUMNS * 2 - 1, "never the next one's")
	var data: WorldData = C.open_world(Vector2i(40, 30))
	for look: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		var a: Arena = K.kind_arena(data)
		var root: Node2D = add_node(Node2D.new()) as Node2D
		var entities: Node2D = Node2D.new()
		root.add_child(entities)
		var view: CombatView = CombatView.new()
		root.add_child(view)
		view.setup(a, entities)
		for i: int in Splash3D.MOST + 1:
			var s: Arena.Splash = Arena.Splash.new()
			s.id = i + 1
			s.item = &"potion_healing"
			s.pos = C.feet(Vector2i(4 + i, 15))
			s.age = i
			a.splashes.append(s)
		view.sync([], true)
		var flat: Sprite2D = view.splashes[1].get_node(^"Sprite") as Sprite2D
		check(flat.visible != look.dotted, "on the upper picture, but not where the picture is of whole dots")
		MapCam.use(MapCam.OLD if look.dotted else MapCam.MA)
		view.sync([], true)
		check(flat.visible == look.dotted, "one that broke while the looks changed is not seen twice")
		MapCam.use(look)
		view.sync([], true)
		var ground: Ground3D = Ground3D.new()
		ground.decks = [Rect2(a.splashes[3].pos - Vector2(40, 40), Vector2(80, 80))]
		var fine: Splash3D = add_node(Splash3D.new()) as Splash3D
		fine.follow(a, ground)
		check_eq(fine.broken.size(), Splash3D.MOST if look.dotted else 0, "there it is this one's, so many at most")
		check(fine.visible == look.dotted, "else nothing of it is drawn")
		if look.dotted:
			var foot: Vector3 = fine.broken[2].origin - Vector3(0.0, Splash3D.FOOT / cos(look.angle) * Ground3D.PX, 0.0)
			check(foot.is_equal_approx(ground.at(a.splashes[2].pos)), "it stands on the ground where it broke (%s)" % foot)
			check(fine.lies.size() == Splash3D.MOST and is_equal_approx(fine.lies[3], ground.height(a.splashes[3].pos)) and fine.lies[3] > fine.lies[9],
				"its shader knows how high that is: what is seen below it lies on that, not under it")
			check_eq(fine.cells[9], Splash3D.cell_of(0, 9), "at its age")
			a.splashes.clear()
			fine.follow(a, ground)
			check(not fine.visible and fine.broken.is_empty(), "over, it is gone")
			fine.follow(null, ground)
			check(not fine.visible, "and where no fight is there is none")
		fine.get_parent().remove_child(fine)
		fine.free()
		root.get_parent().remove_child(root)
		root.free()
	MapCam.use(MapCam.OLD)
	return failures
