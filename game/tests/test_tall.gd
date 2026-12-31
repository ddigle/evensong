extends "res://tests/base_test.gd"
## ● R124: a class's own figure in the turned look (actors/tall/). The repository has none, so all of it goes by a sheet made here of plain colours: what is
## taken for one and what is not, the way it looks and stands and goes, and that everybody without one stays as he was, in every look.

const WHO: String = "cleric"
const OTHER: String = "paladin"
const HIGH: int = 88
## A picture of the sheet made here: how large, and where in the cell; the feet's middle is that of a column.
const PIC: Vector2i = Vector2i(31, HIGH)
const AT: Vector2i = Vector2i(50, 16)
const FOOT: Vector2 = Vector2(65.5, AT.y + HIGH)


func run() -> Array[String]:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = {}
	for class_id: String in Config.CLASSES:
		TallSheet._known[Thief.look(class_id)] = null
	_check_sheets()
	_check_ways()
	_check_gait()
	_check_falls()
	var kind: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	await _check_world()
	Village.new_kind = kind
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
	TallSheet._known = kept
	return failures


func _end(n: Node) -> void:
	n.get_parent().remove_child(n)
	n.free()


## The json of a sheet with these movements (name -> [frames, ticks, dots_per_cycle]), all its pictures one under the other: each has two feet of 8 dots, 16 wide
## with what is between them.
static func said(anims: Dictionary[String, Array], rows: int = 5) -> Dictionary:
	var out: Dictionary = {"dots_per_tile": 64.0, "foot": [FOOT.x, FOOT.y], "top": float(HIGH), "layers": ["body"], "anims": {}}
	var y: int = 0
	for name: String in anims:
		var row: Array = anims[name]
		var frames: int = row[0]
		var cells: Array = []
		for i: int in frames * rows:
			cells.append([0.0, float(y), float(PIC.x), float(PIC.y), float(AT.x), float(AT.y)])
			y += PIC.y
		out["anims"][name] = {"frames": float(frames), "ticks": row[1], "dots_per_cycle": row[2], "cells": {"body": cells}}
	return out


static func picture(of: Dictionary) -> ImageTexture:
	var high: int = 0
	for name: String in of["anims"]:
		var cells: Array = of["anims"][name]["cells"]["body"]
		high += cells.size() * PIC.y
	var img: Image = Image.create_empty(PIC.x, high, false, Image.FORMAT_RGBA8)
	for y: int in range(0, high, PIC.y):
		img.fill_rect(Rect2i(0, y, PIC.x, HIGH - 20), Color.DARK_RED)
		img.fill_rect(Rect2i(8, y + HIGH - 20, 4, 20), Color.DARK_RED)
		img.fill_rect(Rect2i(20, y + HIGH - 20, 4, 20), Color.DARK_RED)
	return ImageTexture.create_from_image(img)


static func sheet(anims: Dictionary[String, Array], rows: int = 5) -> TallSheet:
	var of: Dictionary = said(anims, rows)
	return TallSheet.made(picture(of), of, "test")


static func whole() -> TallSheet:
	return sheet({"idle": [2, 24.0, 0.0], "walk": [4, 0.0, 64.0], "run": [8, 0.0, 160.0]})


func _check_sheets() -> void:
	var s: TallSheet = whole()
	if not check(s != null, "a whole one is taken"):
		return
	check(s.moves.size() == 3 and s.moves[&"run"].rows == 5 and s.moves[&"run"].src[&"body"].size() == 40, "all of it")
	check(s.feet.size() == 5 and s.feet[0].is_equal_approx(Vector3(0.5, 16.0, 0.0)), "its feet are found, as wide as both and on the ground (%s)" % [s.feet])
	var idle: Dictionary[String, Array] = {"idle": [2, 24.0, 0.0]}
	check_eq([s.shows(&"run"), sheet(idle).shows(&"run"), sheet({"idle": [1, 9.0, 0.0], "run": [2, 0.0, 90.0]}).shows(&"walk"), s.shows(&"sword")],
		[&"run", &"idle", &"run", &"idle"], "what it has not is shown by the nearest it has")
	for row: Array in [["foot", null], ["anims", {}], ["dots_per_tile", 32.0], ["layers", ["cape"]]]:
		var bad: Dictionary = said(idle)
		var key: String = row[0]
		if row[1] == null:
			bad.erase(key)
		else:
			bad[key] = row[1]
		check(TallSheet.made(picture(said(idle)), bad, "test") == null, "%s wrong: it is none" % key)
	var short: Dictionary = said(idle)
	var cells: Array = short["anims"]["idle"]["cells"]["body"]
	cells.pop_back()
	check(TallSheet.made(picture(said(idle)), short, "test") == null and TallSheet.made(null, said(idle), "test") == null and TallSheet.made(picture(said(idle)), {}, "test") == null,
		"a picture short, none, or no json: it is none")
	check(TallSheet._read("nobody") == null, "no file: none, and nothing is said")


## Its feet are on the node's own place whichever way it looks, and it looks the way the picture has it.
func _check_ways() -> void:
	for rows: int in [5, 3]:
		TallSheet._known[WHO] = sheet({"idle": [2, 24.0, 0.0]}, rows)
		var c: Character = add_node(Character.new()) as Character
		c.animate = false
		c.class_id = WHO
		c.be_tall(true)
		check(c.tall != null and not c.rig.visible and c.seen_body() == c.tall.parts[&"body"], "%d rows: in the small one's place" % rows)
		for side: int in 8:
			c.side = side
			c.direction = [RigData.Dir.EAST, RigData.Dir.SOUTH, RigData.Dir.SOUTH, RigData.Dir.WEST, RigData.Dir.WEST, RigData.Dir.NORTH, RigData.Dir.NORTH, RigData.Dir.EAST][side]
			c.tall.show_now()
			var b: Sprite2D = c.seen_body()
			var to: Transform2D = c.global_transform.affine_inverse() * b.global_transform
			var middle: Vector2 = to * (Vector2(PIC.x / 2.0, PIC.y))
			check(middle.is_equal_approx(Vector2(0.5 * TallSheet.DOT, 0.0)), "%d rows, way %d: the same column over the feet (%s)" % [rows, side, middle])
			check(is_equal_approx(absf(to.x.x), TallSheet.DOT) and (to.x.x < 0.0) == (side in [3, 4, 5] if rows == 5 else c.direction == RigData.Dir.WEST),
				"%d rows, way %d: looks to its left there" % [rows, side])
			var row: int = roundi(b.region_rect.position.y) / PIC.y / 2
			check_eq(row, [0, 3, 1, 3, 0, 4, 2, 4][side] if rows == 5 else TallSheet.ROWS[WayShown.OF_FACING[c.direction]], "%d rows, way %d: its row" % [rows, side])
		c.be_tall(false)
		check(c.tall == null and c.rig.visible and c.seen_body() == c.body, "%d rows: and the small one again" % rows)
		_end(c)


func _check_gait() -> void:
	var run: TallSheet.Move = whole().moves[&"run"]
	var g: TallGait = TallGait.new()
	var step: Vector2 = Vector2(Config.WALK_SPEED / 60.0, 0.0)
	var at: float = 0.0
	for i: int in 40:
		g.went(step, 1.0 / 60.0, Vector2.RIGHT)
		at += step.x
		check_eq(g.frame(run, 0.0), floori(at * 4.0 / 160.0 * 8.0) % 8, "step %d goes by the way" % i)
	check_eq(g.move, TallSheet.RUN, "at the ordinary speed it runs")
	var was: float = g.way
	g.went(-step, 1.0 / 60.0, Vector2.RIGHT)
	check(g.way < was, "backwards the steps go back")
	g.went(Vector2(900, 0), 1.0 / 60.0, Vector2.RIGHT)
	check_eq([g.move, g.way < was], [TallSheet.RUN, true], "set down elsewhere: that is no step")
	was = g.way
	g.went(step * 3.0, 1.0 / 60.0, Vector2.RIGHT, true)
	check_eq([g.move, g.way], [TallSheet.RUN, was], "a dash holds the step")
	for i: int in 12:
		g.went(Vector2.ZERO, 1.0 / 60.0, Vector2.RIGHT)
	check_eq(g.move, TallSheet.IDLE, "then it stands")
	for i: int in 12:
		g.went(step * 0.3, 1.0 / 60.0, Vector2.RIGHT)
	check_eq(g.move, TallSheet.WALK, "slowly it walks")


func _check_falls() -> void:
	TallSheet._known[WHO] = whole()
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.set_process(false)
	c.be_tall(true)
	c.tall.set_process(false)
	c.show_action(RigData.Anim.HURT, 0)
	c.tall.show_now()
	check(is_equal_approx(c.tall.position.y, -TallFigure.THROWN * TallSheet.DOT), "struck from the front it is thrown back (%s)" % c.tall.position)
	c.tall._process(Config.HURT_TICKS / float(Config.NET_TICK_RATE))
	check(c.tall.position == Vector2.ZERO, "and stands there again")
	for anim: int in [RigData.Anim.SWORD, RigData.Anim.MAGIC, RigData.Anim.BOW, RigData.Anim.WATERING, RigData.Anim.THROW]:
		c.show_action(anim, 1)
		c.tall.show_now()
		check(c.tall.seen_move() == TallSheet.IDLE and not c.hand_light.visible, "action %d, of which it has no picture: it stands" % anim)
	c.show_action(RigData.Anim.DEATH, 0)
	c.tall.show_now()
	check(c.tall.rotation == 0.0, "down: it begins to fall")
	c.tall._process(TallFigure.FALL_TICKS / Config.NET_TICK_RATE)
	check(is_equal_approx(absf(c.tall.rotation), PI / 2.0) and c.tall.feet().y > 10.0, "and lies, with the dark of all of it under it (%.2f, %s)" % [c.tall.rotation, c.tall.feet()])
	c.be_tall(false)
	c.be_tall(true)
	check(is_equal_approx(absf(c.tall.rotation), PI / 2.0), "who was never seen up lies there already")
	_end(c)


func _check_world() -> void:
	for turned: bool in [true, false]:
		TallSheet._known[WHO] = whole()
		TallSheet._known[OTHER] = null
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--class=" + WHO, "--test-no-spawns", "--test-no-creatures"]
			+ (["--look=ma"] if turned else [])))
		add_node(main)
		await await_frames(2)
		main.add_ally(OTHER, false)
		var view: View3D = View3D.new(main)
		main.add_child(view)
		await await_frames(4)
		if turned:
			await _check_turned(main, view)
		else:
			check(main.player.character.tall == null and view.cards.sheet.size == Cards3D.SHEET, "in the other look he has his small body, and there is no room made for more")
		var p: Player = main.player
		main.remove_child(view)
		check(p.character.tall == null and p.character.rig.visible, "%s: and when that view is gone" % turned)
		view.free()
		_end(main)


func _check_turned(main: Main, view: View3D) -> void:
	var p: Player = main.player
	var ally: Player = main.allies[0]
	var mine: Cards3D.Card = view.cards._of[p]
	var his: Cards3D.Card = view.cards._of[ally]
	check(p.character.tall != null and mine.tall and mine.cell >= 0, "whose class has one is shown by it")
	check(ally.character.tall == null and not his.tall and ally.character.rig.visible, "whose class has none keeps his small body beside him")
	check(view.cards.sheet.size.y == Cards3D.SHEET.y + Cards3D.TALL.y * Cards3D.TALL_ROWS and view.cards._corner(mine).y >= Cards3D.SHEET.y, "in a cell under the others")
	check(mine.src.size == Vector2(Cards3D.TALL), "as fine as the picture (%s)" % mine.src)
	check(p.effect_marks.position.y - ally.effect_marks.position.y == -p.character.tall.over(), "his marks as much lower as he is")
	# A dot of his is a dot of the picture's, and lies on one.
	var size: Vector2 = view.cards.paper.size * MapCam.dots / view.cards.paper.size.y
	var foot: Vector3 = view.cards._on_dot(view.ground.at(mine.at))
	var a: Vector2 = view.cards._drawn_on(foot, size)
	var up: Vector2 = view.cards._drawn_on(foot + Vector3(0.0, 21.0 * mine.mesh.scale.y / Cards3D.SMALL.y, 0.0), size)
	check(a.distance_to(a.round()) < 0.02 and absf(a.y - up.y - 21.0 * MapCam.DOTS_PX) < 0.4, "his feet are on a dot, and 21 px of him are %.1f dots high" % (a.y - up.y))
	# He runs to the picture's right (the map's north-east) and is drawn from the side.
	p.local_input = false
	for i: int in 20:
		p.apply_input(Vector2i(1, -1), 1.0 / 60.0)
		await await_frames(1)
	check_eq([p.character.side, p.character.tall.seen_move()], [Aim.Sector.EAST, TallSheet.RUN], "up and right on the map he runs to the right in the picture")
	check(mine.shade.z > 2.0 and mine.shade.z < 8.0, "the dark under him is as wide as his feet (%s)" % mine.shade)
	# Another class while he stands there.
	p.character.class_id = OTHER
	await await_frames(2)
	check(p.character.tall == null and not mine.tall and mine.src.size == Vector2(Cards3D.SMALL) and p.character.rig.visible, "of another class he is small again")
	p.character.class_id = WHO
	await await_frames(2)
	check(p.character.tall != null and mine.tall, "and back")
	main.travel(Config.MAP_DUNGEON)
	await await_frames(4)
	check(MapCam.now == MapCam.MA and main.player.character.tall != null and view.cards._of[main.player].tall, "on another map too")
