extends "res://tests/base_test.gd"
## ● R124: a class's own figure in the turned look (actors/tall/). The repository has none, so all of it goes by a sheet made here of plain colours: what is
## taken for one and what is not, the way it looks and stands and goes, and that everybody without one stays as he was, in every look.

const Combats := preload("res://tests/test_combat.gd")
const WHO: String = "cleric"
const OTHER: String = "paladin"
const HIGH: int = 88
## A picture of the sheet made here: how large, and where in the cell; the feet's middle is that of a column.
const PIC: Vector2i = Vector2i(31, HIGH)
const AT: Vector2i = Vector2i(50, 16)
const FOOT: Vector2 = Vector2(65.5, AT.y + HIGH)


func run() -> Array[String]:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = none()
	_check_sheets()
	_check_ways()
	_check_gait()
	_check_sets_out()
	_check_falls()
	_check_rite()
	_check_acts()
	_check_held()
	_check_weapon()
	_check_bodies()
	_check_down()
	_check_back()
	_check_own_weapon()
	_check_flare()
	_check_wanted()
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
	if rows == 8:
		out["rows"] = 8.0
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
	return drawn(high)


## So high a picture, a figure with two feet in every cell.
static func drawn(high: int) -> ImageTexture:
	var img: Image = Image.create_empty(PIC.x, high, false, Image.FORMAT_RGBA8)
	for y: int in range(0, high, PIC.y):
		img.fill_rect(Rect2i(0, y, PIC.x, HIGH - 20), Color.DARK_RED)
		img.fill_rect(Rect2i(8, y + HIGH - 20, 4, 20), Color.DARK_RED)
		img.fill_rect(Rect2i(20, y + HIGH - 20, 4, 20), Color.DARK_RED)
	return ImageTexture.create_from_image(img)


static func sheet(anims: Dictionary[String, Array], rows: int = 5) -> TallSheet:
	var of: Dictionary = said(anims, rows)
	return TallSheet.made(picture(of), of, "test")


## One with a silver blade that ends at BLADE_END in the cell, and a shield of the same silver whose rim is farther from its chest than that end is, but nearer to its
## hips. Of its four frames as it stands the second shows neither, the third next to nothing, and in the fourth they are 8 dots farther on.
const BLADE_END: Vector2 = Vector2(92.0, 41.0)


static func bladed() -> TallSheet:
	var of: Dictionary = said({"idle": [4, 24.0, 0.0]})
	of["layers"] = ["body", "front:silver"]
	var img: Image = picture(of).get_image()
	var x: int = img.get_width()
	img.crop(x + 60, img.get_height())
	for i: int in 21:
		img.fill_rect(Rect2i(x + 10 + i, 30 - i, 3, 3), Color.WHITE)
	img.fill_rect(Rect2i(x + 4, 40, 20, 20), Color.WHITE)
	img.fill_rect(Rect2i(x + 30, 100, 5, 5), Color.WHITE)
	var cells: Array = []
	for row: int in 5:
		cells.append_array([[float(x), 0.0, 60.0, 60.0, 60.0, 30.0], [], [float(x), 80.0, 60.0, 60.0, 60.0, 30.0], [float(x), 0.0, 60.0, 60.0, 68.0, 30.0]])
	of["anims"]["idle"]["cells"]["front:silver"] = cells
	return TallSheet.made(ImageTexture.create_from_image(img), of, "test")


## Where the weapon in its hand is (TallFigure.weapon), which the light of his talents is on.
func _check_weapon() -> void:
	TallSheet._known[OTHER] = bladed()
	if not check(TallSheet._known[OTHER] != null, "one with a silver blade is taken"):
		return
	var c: Character = add_node(Character.new()) as Character
	c.class_id = OTHER
	c.animate = false
	c.wields = &"silver"
	c.side = Aim.Sector.EAST
	c.be_tall(true)
	c.tall.set_process(false)
	c.tall.show_now()
	var end: Vector2 = (BLADE_END - FOOT) * TallSheet.DOT
	var on: Vector2 = c.tall.weapon(true)
	check(on.distance_to(end) < 0.5, "the blade's end, and not the shield's rim (%s, %s)" % [on, end])
	var middle: Vector2 = c.tall.weapon(false)
	check(middle.distance_to(end) > 3.0 and middle.y > on.y, "or the middle of all of it (%s)" % middle)
	c.wields = TallSheet.BASIC
	c.tall.show_now()
	check(c.tall.weapon(true).distance_to(end) < 0.5, "his first blade, drawn with his arm, ends where the silver one does (%s)" % c.tall.weapon(true))
	c.wields = &"silver"
	c.tall.show_now()
	c.side = Aim.Sector.WEST
	c.tall.show_now()
	check(c.tall.weapon(true).distance_to(end * Vector2(-1.0, 1.0)) < 0.5, "mirrored as he looks the other way (%s)" % c.tall.weapon(true))
	c.side = Aim.Sector.EAST
	for clock: float in [72.0, 24.0, 48.0] as Array[float]:
		c.tall._clock = clock
		c.tall.show_now()
		on = c.tall.weapon(true)
		check(on.distance_to(end + Vector2(8.0, 0.0) * TallSheet.DOT) < 0.5, "tick %d: it goes with the picture, and with none or next to nothing of it seen it is where the next has it (%s)" % [clock, on])
	c.show_action(RigData.Anim.SWORD, 0, null, 10, 10)
	c.tall.show_now()
	check(c.tall._off != Vector2.ZERO and c.tall.weapon(true).distance_to(end + (c.tall._off + Vector2(8.0, 0.0)) * TallSheet.DOT) < 0.5, "and with him as he leans into a blow (%s)" % c.tall._off)
	c.end_action()
	c.wields = &"none"
	c.tall.show_now()
	check_eq(c.tall.weapon(true), Vector2.INF, "with an empty hand nowhere")
	_end(c)
	TallSheet._known[WHO] = armed()
	c = add_node(Character.new()) as Character
	c.class_id = WHO
	c.wields = &"silver"
	c.be_tall(true)
	c.tall.set_process(false)
	check(c.tall.lantern() != Vector2.INF and c.tall.weapon(true) == c.tall.lantern(), "a guide's is his lantern (%s)" % c.tall.weapon(true))
	_end(c)
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0], "dash": [4, 0.0, 0.0]})
	of["layers"] = ["body", "body:armed"]
	for move: String in of["anims"]:
		of["anims"][move]["cells"]["body:armed"] = of["anims"][move]["cells"]["body"]
	of["anims"]["idle"]["muzzle"] = [[90.5, 60.0], [66.5, 70.0], [64.5, 50.0], [80.5, 66.0], [82.5, 54.0]]
	of["anims"]["run"]["muzzle"] = [[95.5, 58.0], [66.5, 70.0], [64.5, 50.0], [80.5, 66.0], [82.5, 54.0]]
	var staff: TallSheet = TallSheet.made(picture(of), of, "staff")
	TallSheet._known[WHO] = staff
	c = add_node(Character.new()) as Character
	c.class_id = WHO
	c.be_tall(true)
	c.tall.set_process(false)
	c.side = Aim.Sector.EAST
	for row: Array in [[&"basic", TallSheet.IDLE, TallSheet.IDLE], [&"silver", TallSheet.RUN, TallSheet.RUN], [&"basic", TallActs.DASH, TallSheet.IDLE], [&"torch", TallSheet.IDLE, &""]]:
		c.wields = row[0]
		var move: StringName = row[1]
		var tells: StringName = row[2]
		c.tall._shows = staff.moves[move]
		c.tall._shown = 0
		var is_at: Vector2 = Vector2.INF if tells.is_empty() else c.tall.leaves(staff.moves[tells])
		check(tells.is_empty() or is_at != Vector2.INF, "setup: it says where")
		check_eq(c.tall.weapon(true), is_at, "a staff drawn with its body, %s, %s: where the sheet says" % [row[0], move])
	_end(c)
	TallSheet._known[OTHER] = null
	TallSheet._known[WHO] = null


## No sheet but those a test makes, whatever lies in art/tall/ on this machine (the repository has none of them).
static func none() -> Dictionary[String, TallSheet]:
	var out: Dictionary[String, TallSheet] = {}
	for class_id: String in Config.CLASSES:
		out[Thief.look(class_id)] = null
	if DirAccess.dir_exists_absolute(TallSheet.DIR):
		for file: String in DirAccess.get_files_at(TallSheet.DIR):
			if file.ends_with(".json"):
				out[file.get_basename()] = null
	return out


static func whole() -> TallSheet:
	return sheet({"idle": [2, 24.0, 0.0], "walk": [4, 0.0, 64.0], "run": [8, 0.0, 160.0]})


## One that has pictures of what it does too.
static func doing() -> TallSheet:
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0], "sword": [6, 0.0, 0.0], "bow": [4, 0.0, 0.0], "drink": [3, 0.0, 0.0],
		"dash": [5, 0.0, 0.0], "hurt": [3, 0.0, 0.0], "death": [6, 0.0, 0.0]})
	of["anims"]["sword"]["lands"] = 4.0
	of["anims"]["bow"]["lands"] = [2.0, 1.0, 1.0, 3.0, 2.0]
	of["anims"]["bow"]["muzzle"] = [[90.5, 60.0], [66.5, 70.0], [64.5, 50.0], [80.5, 66.0], [82.5, 54.0]]
	return TallSheet.made(picture(of), of, "test")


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
	check(TallSheet._read("nobody", false) == null, "no file: none, and nothing is said")
	for at: Array in [[], [0.0, 0.0, 31.0, 900.0, 50.0, 16.0], [0.0, 0.0, 31.0, 88.0, 5000.0, 16.0]]:
		var off: Dictionary = said(idle)
		off["anims"]["idle"]["cells"]["body"][3] = at
		check(TallSheet.made(picture(said(idle)), off, "test") == null, "a body that is not there, not in the png or not in the cell (%s): it is none" % [at])
	var empty: Dictionary = said(idle)
	empty["anims"]["idle"]["cells"]["body"] = []
	check(TallSheet.made(picture(said(idle)), empty, "test") == null, "no body at all: it is none")
	for wrong: Array in [["foot", 3.0], ["foot", [1.0]], ["layers", "body"], ["anims", []]]:
		var bad: Dictionary = said(idle)
		bad[wrong[0]] = wrong[1]
		check(TallSheet.made(picture(said(idle)), bad, "test") == null, "%s is no %s: it is none" % [wrong[1], wrong[0]])


## Its feet are on the node's own place whichever way it looks, and it looks the way the picture has it.
func _check_ways() -> void:
	for rows: int in [5, 3, 8]:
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
			var to: Transform2D = _drawn(b, c)
			var middle: Vector2 = to * (Vector2(PIC.x / 2.0, PIC.y))
			check(middle.is_equal_approx(Vector2(0.5 * TallSheet.DOT, 0.0)), "%d rows, way %d: the same column over the feet (%s)" % [rows, side, middle])
			check(is_equal_approx(absf(to.x.x), TallSheet.DOT) and (to.x.x < 0.0) == (rows == 5 and side in [3, 4, 5] or rows == 3 and c.direction == RigData.Dir.WEST),
				"%d rows, way %d: mirrored to its left, unless it has that too" % [rows, side])
			var row: int = roundi(b.region_rect.position.y) / PIC.y / 2
			check_eq(row, [0, 3, 1, 3, 0, 4, 2, 4][side] if rows == 5 else [0, 3, 1, 6, 5, 7, 2, 4][side] if rows == 8 else TallSheet.ROWS[WayShown.OF_FACING[c.direction]], "%d rows, way %d: its row" % [rows, side])
		c.be_tall(false)
		check(c.tall == null and c.rig.visible and c.seen_body() == c.body, "%d rows: and the small one again" % rows)
		_end(c)


## Where the figures' board (Viewport.snap_2d_transforms_to_pixel) draws `n`, seen from `from`: each node's own place is rounded.
func _drawn(n: Node2D, from: Node2D) -> Transform2D:
	var to: Transform2D = Transform2D.IDENTITY
	while n != from:
		var own: Transform2D = n.transform
		own.origin = (own.origin + Vector2.ONE * 0.5).floor()
		to = own * to
		n = n.get_parent() as Node2D
	return to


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


## It sets out as it goes on: who runs shows no step of a walk first and who walks none of a run, however fast the screen is, whenever in a tick or a stand it begins, and
## whether it is drawn between the ticks (oneself, a villager) or on whole px (a friend).
func _check_sets_out() -> void:
	for row: Array in [["a player", Config.WALK_SPEED, TallSheet.RUN], ["along a wall", Config.WALK_SPEED * sqrt(0.5), TallSheet.RUN], ["a villager", Config.VILLAGER_SPEED, TallSheet.WALK],
			["a swollen one", HereticSim.kind_num(HereticSim.BLOATED, "speed"), TallSheet.WALK]] as Array[Array]:
		var pace: float = row[1]
		var own: StringName = row[2]
		for hz: int in [30, 60, 75, 144, 240]:
			for whole_px: bool in [false, true]:
				var wrong: int = 0
				var gone: int = 0
				for begins: int in 24:
					var g: TallGait = TallGait.new()
					g.used = Config.WALK_SPEED if own == TallSheet.RUN else pace
					var start: float = (18 + begins) * 1.0 / Config.NET_TICK_RATE
					var at: float = 0.0
					for i: int in hz * 2:  # he stands, goes for half a second, stands, and goes again
						var t: float = float(i) / hz
						var x: float = pace * (clampf(t - start, 0.0, 0.5) + maxf(t - start - 1.0, 0.0))
						x = floorf(x) if whole_px else x
						g.went(Vector2(x - at, 0.0), 1.0 / hz, Vector2.RIGHT)
						at = x
						wrong += int(g.move != own and g.move != TallSheet.IDLE)
						gone += int(g.move == own)
				check(wrong == 0 and gone > hz * 24 / 2, "%s at %d pictures a second%s: %d of the other steps, %d of its own" % [row[0], hz, ", on whole px" if whole_px else "", wrong, gone])
	# Who last ran and now walks is seen to soon enough.
	var h: TallGait = TallGait.new()
	var late: int = 0
	for i: int in 60:
		h.went(Vector2(Config.VILLAGER_SPEED / 60.0, 0.0), 1.0 / 60.0, Vector2.RIGHT)
		late += int(h.move != TallSheet.WALK)
	check(late <= 9 and h.move == TallSheet.WALK, "the first slow walk of one who ran: %d ticks late" % late)


## Its body in frame `i` of the side.
static func _shows(m: TallSheet.Move, i: int) -> Rect2:
	return m.src[TallSheet.BODY][i]


## What it does: by its own pictures, in the rules' time.
func _check_acts() -> void:
	var s: TallSheet = doing()
	if not check(s != null, "one with pictures of what it does is taken"):
		return
	check_eq([TallActs.of(s, RigData.Anim.SWORD, false), TallActs.of(s, RigData.Anim.AXE, false), TallActs.of(s, RigData.Anim.MAGIC, true), TallActs.of(s, RigData.Anim.MAGIC, false),
		TallActs.of(s, RigData.Anim.WATERING, false)], [&"sword", &"sword", &"drink", TallSheet.IDLE, TallSheet.IDLE], "its own, the nearest, and else it stands: who drinks casts nothing")
	for anim: int in RigData.ACTION_ANIMS + RigData.POSE_ANIMS:
		check(TallActs.SHOWN.has(anim) and TallActs.of(whole(), anim, false) == TallSheet.IDLE, "%s: with no picture of it he stands" % RigData.ANIM_NAMES[anim])
	_check_stand_ins()
	var m: TallSheet.Move = s.moves[&"sword"]
	for lasts: int in [12, 24, 30]:
		for land: int in [1, 7, 11]:
			var seen: Array[int] = []
			for t: int in lasts + 1:
				seen.append(TallActs.frame(m, t, lasts, land))
			var sorted: Array[int] = seen.duplicate()
			sorted.sort()
			check(seen == sorted and seen[0] == 0 and seen[land] == 4 and seen[land - 1] < 4 and seen[lasts] == 5, "%d ticks, landing on %d: as it lands so does the picture's (%s)" % [lasts, land, seen])
	check_eq([0, 9, 10, 29, 30, 99].map(func(t: int) -> int: return TallActs.frame(s.moves[&"hurt"], t, 30)), [0, 0, 1, 2, 2, 2], "where nothing lands all of them within its time, and the last stays")
	check_eq(range(5).map(func(row: int) -> int: return TallActs.frame(s.moves[&"bow"], 10, 20, 10, row)), [2, 1, 1, 3, 2], "a frame for each way to land in")
	for wrong: Array in [["lands", 6.0], ["lands", -1.0], ["lands", [1.0, 2.0]], ["muzzle", [[1.0, 2.0]]]]:
		var bad: Dictionary = said({"idle": [2, 24.0, 0.0], "sword": [6, 0.0, 0.0]})
		bad["anims"]["sword"][wrong[0]] = wrong[1]
		check(TallSheet.made(picture(bad), bad, "test") == null, "a blow with %s %s: it is none" % wrong)
	TallSheet._known[WHO] = s
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.animate = false
	c.side = Aim.Sector.EAST
	c.be_tall(true)
	c.tall.set_process(false)
	var b: Sprite2D = c.seen_body()
	c.tall.show_now()
	var stands: Vector2 = _drawn(b, c).origin
	c.show_action(RigData.Anim.SWORD, 3, null, 13, 13)
	c.tall.show_now()
	check(b.region_rect == _shows(m, 4) and _drawn(b, c).origin.is_equal_approx(stands), "his blow lands in its picture, and he stands where he stood")
	c.drinks = true  # as he drank
	c.show_action(RigData.Anim.HURT, 0)
	c.tall.show_now()
	check(b.region_rect == _shows(s.moves[&"hurt"], 0) and _drawn(b, c).origin.is_equal_approx(stands), "struck, by his own picture: he is not thrown back besides")
	c.show_action(RigData.Anim.DEATH, 0)
	c.tall.show_now()
	c.animate = true
	c.tall._process(TallFigure.FALL_TICKS / Config.NET_TICK_RATE)
	check(b.region_rect == _shows(s.moves[&"death"], 5) and c.tall.rotation == 0.0 and c.tall.lies() == 1.0 and c.tall.deep() > 10.0, "down, by his own: he is not turned, and lies there")
	c.end_action()
	var seen: Dictionary[Rect2, bool] = {}
	for i: int in Config.DASH_TICKS:
		c.tall.went(Vector2(i * 4.0, 0.0), 1.0 / 60.0, Vector2.RIGHT, true)
		c.tall.show_now()
		var dash: Array = s.moves[TallActs.DASH].src[&"body"]
		check(dash.has(b.region_rect), "tick %d of a dash is one of its pictures" % i)
		seen[b.region_rect] = true
	c.tall.went(Vector2(44.0, 0.0), 1.0 / 60.0, Vector2.RIGHT, false)
	check(seen.size() == 5 and c.tall.seen_move() != TallActs.DASH, "all of them in the dash, and no longer (%d)" % seen.size())
	for side: int in [Aim.Sector.EAST, Aim.Sector.WEST, Aim.Sector.SOUTH_EAST]:
		c.side = side
		c.show_action(RigData.Anim.BOW, 2)
		c.tall.show_now()
		var at: Vector2 = (Vector2(80.5, 66.0) if side == Aim.Sector.SOUTH_EAST else Vector2(90.5, 60.0)) - FOOT
		check(c.tall.muzzle().is_equal_approx(at * TallSheet.DOT * Vector2(-1.0 if side == Aim.Sector.WEST else 1.0, 1.0)), "way %d: a shot leaves the bow (%s)" % [side, c.tall.muzzle()])
	_check_both(c)
	TallSheet._known[WHO] = s
	c.tall.wear()
	s.moves[&"bow"].muzzle = s.moves[&"bow"].muzzle.slice(0, 3)
	check(c.tall.muzzle() == Vector2.INF, "of a way his sheet does not tell it of: nothing, and no error")
	c.end_action()
	c.tall.show_now()
	check(c.tall.muzzle() == Vector2.INF, "standing he lets none go")
	# With no picture of it he leans into a blow as it lands, and not as he drinks or prays.
	TallSheet._known[WHO] = whole()
	c.be_tall(false)
	c.be_tall(true)
	c.tall.set_process(false)
	c.animate = false
	b = c.seen_body()
	c.side = Aim.Sector.EAST
	c.tall.show_now()
	stands = _drawn(b, c).origin
	var ends: int = RigData.frame_count(RigData.Anim.SWORD) * Config.ACTION_FRAME_TICKS - 1
	for row: Vector3i in [Vector3i(12, 13, 0), Vector3i(13, 13, int(TallFigure.LEANS)), Vector3i(ends, 13, 0), Vector3i(13, -1, 0)] as Array[Vector3i]:
		c.show_action(RigData.Anim.SWORD, 0, null, row.x, row.y)
		c.tall.show_now()
		check(_drawn(b, c).origin.is_equal_approx(stands + Vector2(row.z * TallSheet.DOT, 0.0)), "tick %d of a blow on %d: he leans %d dots into it" % [row.x, row.y, row.z])
	_end(c)


## Of what its sheet has no blow and no cast for, a throw is seen, and it lands as that does; what is shot, watered and drunk is no throw.
func _check_stand_ins() -> void:
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "bow": [4, 0.0, 0.0], "throw": [8, 0.0, 0.0], "drink": [3, 0.0, 0.0]})
	of["anims"]["throw"]["lands"] = [3.0, 4.0, 5.0, 3.0, 4.0]
	var s: TallSheet = TallSheet.made(picture(of), of, "test")
	if not check(s != null, "one that throws and strikes with nothing is taken"):
		return
	TallSheet._known[WHO] = s
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.animate = false
	c.wields = &"axe"
	c.be_tall(true)
	c.tall.set_process(false)
	for anim: int in [RigData.Anim.PICKAXE, RigData.Anim.AXE, RigData.Anim.HOE, RigData.Anim.SICKLE, RigData.Anim.SWORD, RigData.Anim.MAGIC]:
		for way: Vector2i in [Vector2i(Aim.Sector.EAST, 3), Vector2i(Aim.Sector.SOUTH, 4), Vector2i(Aim.Sector.NORTH, 5)] as Array[Vector2i]:
			c.side = way.x
			for tick: int in [13, 14]:
				c.show_action(anim, 0, null, tick, 14)
				c.tall.show_now()
				check(c.tall.seen_move() == &"throw" and (c.tall._shown == way.y) == (tick == 14) and c.tall._shown <= way.y, "%s, way %d, tick %d: a throw that lands with it (%s, %d)" % [RigData.ANIM_NAMES[anim],
					way.x, tick, c.tall.seen_move(), c.tall._shown])
	check_eq([TallActs.of(s, RigData.Anim.BOW, false), TallActs.of(s, RigData.Anim.WATERING, false), TallActs.of(s, RigData.Anim.MAGIC, true)], [&"bow", TallSheet.IDLE, &"drink"], "and what is not like one is none")
	check_eq([TallActs.of(doing(), RigData.Anim.HOE, false), TallActs.of(doing(), RigData.Anim.SICKLE, false)], [&"sword", &"sword"], "who has a blow strikes with that")
	_end(c)


## One with its class's weapon in its hand: behind it a basic one and an iron, before it a basic one, of another size than the body; drinking there is none.
static func armed() -> TallSheet:
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "run": [2, 0.0, 160.0], "drink": [1, 0.0, 0.0]})
	of["layers"] = ["back:basic", "back:iron", "body", "front:basic", "front:silver", "glow:basic"]
	for l: String in ["back:basic", "back:iron", "front:basic", "glow:basic"]:
		for m: String in ["idle", "run"] if l != "back:iron" else ["idle"]:
			var cells: Array = []
			for i: int in 10:
				cells.append([] if i == 3 else [1.0, float(i), 12.0, 40.0, 90.0, 30.0 + i])
			of["anims"][m]["cells"][l] = cells
	of["anims"]["idle"]["cells"]["front:silver"] = range(10).map(func(_i: int) -> Array: return [])
	return TallSheet.made(picture(of), of, "test")


func _check_held() -> void:
	for row: Array in [["cleric", &"holy_light", &"basic"], ["paladin", &"sword_t1", &"iron"], ["paladin", &"sword_t2", &"silver"], ["archer", &"bow_t1", &"iron"],
			["paladin", &"pickaxe", &"pickaxe"], ["paladin", &"pickaxe_t1", &"pickaxe_t1"], ["miner", &"pickaxe_t1", &"iron"], ["herbalist", &"sickle", &"basic"], ["cleric", &"sickle_t2", &"sickle_t2"], ["miner", &"torch", &"torch"],
			["miner", &"axe", &"axe"], ["miner", &"hoe", &"hoe"], ["miner", &"watering_can", &"watering_can"], ["miner", &"", &"none"], ["cleric", &"potion_healing", &"potion_healing"],
			["cleric", &"potion_buff", &"potion_buff"], ["cleric", &"potion_poison", &"potion_poison"], [Thief.ID, Config.THIEF_WEAPON, Gear.base(Config.THIEF_WEAPON)]]:
		var cls: String = row[0]
		var item: StringName = row[1]
		check(item.is_empty() or Config.THIEF_GEAR.has(item) or ItemDB.get_def(item) != null, "%s is an item" % item)  # his daggers are the trial's alone
		check_eq(TallActs.held(cls, item), row[2], "a %s's figure with %s in his hand" % [cls, item])
	_check_better()
	_check_worn()
	var lit: StringName = Element.variant(&"sword_t2", Element.FIRE)
	check_eq(TallActs.held("paladin", lit), &"silver", "with an element on it too (%s)" % lit)
	var s: TallSheet = armed()
	if not check(s != null, "one with weapons is taken"):
		return
	TallSheet._known[WHO] = s
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.animate = false
	c.side = Aim.Sector.EAST
	c.be_tall(true)
	c.tall.set_process(false)
	for row: Array in [[&"basic", ["back:basic", "body", "front:basic", "glow:basic"]], [&"iron", ["back:iron", "body"]], [&"silver", ["back:basic", "body", "front:basic", "glow:basic"]], [&"none", ["body"]], [&"torch", ["body"]]]:
		c.wields = row[0]
		c.tall.show_now()
		check_eq(_seen(c), row[1], "standing with %s" % row[0])
	c.wields = &"basic"
	c.tall.show_now()
	var b: Sprite2D = c.tall.parts[&"front:basic"]
	var stands: Vector2 = (_drawn(b, c).origin - _drawn(c.seen_body(), c).origin) / TallSheet.DOT
	check(b.region_rect == Rect2(1, 0, 12, 40) and stands.is_equal_approx(Vector2(90, 30) - Vector2(AT)), "each where it goes in the cell (%s)" % stands)
	c.tall._clock = 30.0
	c.side = Aim.Sector.SOUTH
	c.direction = RigData.Dir.SOUTH
	c.tall.show_now()
	check_eq(_seen(c), ["body"], "in the frame in which nothing of it is seen, nothing")
	c.side = Aim.Sector.EAST
	c.direction = RigData.Dir.EAST
	c.tall._clock = 0.0
	c.wields = &"iron"
	for i: int in 12:
		c.tall.went(Vector2(i * 2.0, 0.0), 1.0 / 60.0, Vector2.RIGHT, false)
	c.tall.show_now()
	check(c.tall.seen_move() == TallSheet.RUN and _seen(c) == ["back:basic", "body", "front:basic", "glow:basic"], "of which there is no iron one as he runs: the basic one (%s)" % [_seen(c)])
	c.drinks = true
	c.show_action(RigData.Anim.MAGIC, 0)
	c.tall.show_now()
	check_eq(_seen(c), ["body"], "and as he drinks there is none")
	_end(c)
	for wrong: Array in [["front:basic", [900.0, 0.0, 12.0, 40.0, 90.0, 30.0]], ["front:basic", [0.0, 0.0, 12.0, 40.0, 900.0, 30.0]]]:
		var bad: Dictionary = said({"idle": [1, 24.0, 0.0]})
		bad["layers"] = ["body", wrong[0]]
		bad["anims"]["idle"]["cells"][wrong[0]] = range(5).map(func(_i: int) -> Array: return wrong[1])
		check(TallSheet.made(picture(bad), bad, "test") == null, "a weapon that is not in the png or not in the cell (%s): it is none" % [wrong[1]])


## A body of its own for who holds a weapon of his class: it stands with a torch too, it runs with nothing to be seen of either, and it only strikes armed.
static func bodied() -> Dictionary:
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "run": [2, 0.0, 160.0], "sword": [2, 0.0, 0.0]})
	of["layers"] = ["back:torch", "body", "body:armed", "body:watering_can", "front:iron", "front:torch", "glow:torch"]
	var all: Array = of["anims"]["sword"]["cells"]["body"]
	of["anims"]["sword"]["cells"] = {"body:armed": all}
	of["anims"]["idle"]["cells"]["body:armed"] = all.duplicate(true)
	of["anims"]["idle"]["cells"]["body:watering_can"] = all.duplicate(true)
	for l: String in ["back:torch", "front:iron", "front:torch", "glow:torch"]:
		of["anims"]["idle"]["cells"][l] = range(10).map(func(i: int) -> Array: return [1.0, float(i), 12.0, 40.0, 90.0, 30.0])
	return of


static func bare(of: Dictionary) -> TallSheet:
	return TallSheet.made(ImageTexture.create_from_image(Image.create_empty(PIC.x, 30 * PIC.y, false, Image.FORMAT_RGBA8)), of, "test")


## What he has on is not what he holds, though both are of iron: a sheet with it is seen as the one without, whatever is in his hand.
func _check_worn() -> void:
	var seen: Array[Array] = []
	for worn: Array in [[], ["top:iron", "top:silver", "top:hide", "hat:iron", "hat:silver", "top:iron@armed", "top:iron@torch", "hat:iron@torch"]]:
		var of: Dictionary = bodied()
		of["layers"] += worn
		var all: Array = of["anims"]["sword"]["cells"]["body:armed"]
		for m: String in of["anims"]:
			for l: String in worn:
				of["anims"][m]["cells"][l] = all.duplicate(true)
		var s: TallSheet = bare(of)
		if not check(s != null, "one with %s is taken" % [worn]):
			return
		var v: TallView = add_node(TallView.new()) as TallView
		v.take(s)
		var rows: Array = []
		for m: StringName in s.moves:
			for hand: StringName in [&"none", &"basic", &"iron", &"silver", &"torch", &"watering_can", &"hide"]:
				v._choose(s.moves[m], hand)
				rows.append([m, hand, s.moves[m].shows(hand), s.always(hand), v._on.duplicate()])
		seen.append(rows)
		_end(v)
	check(seen[0].size() == 21 and seen[0] == seen[1], "what is seen with things to wear in the sheet: %s, without them %s" % [seen[1], seen[0]])


## A tool that is no weapon of his class, by its tier; where a movement has none of that one, the basic one.
func _check_better() -> void:
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "run": [2, 0.0, 160.0]})
	of["layers"] = ["body", "body:pickaxe", "body:sickle_t1", "front:basic", "front:pickaxe", "front:pickaxe_t1"]
	var all: Array = of["anims"]["idle"]["cells"]["body"]
	for l: String in ["body:pickaxe", "body:sickle_t1", "front:basic", "front:pickaxe", "front:pickaxe_t1"]:
		of["anims"]["idle"]["cells"][l] = all.duplicate(true)
	of["anims"]["run"]["cells"]["front:pickaxe"] = all.duplicate(true)
	var s: TallSheet = bare(of)
	if not check(s != null, "one with better tools is taken"):
		return
	for row: Array in [[&"pickaxe", &"pickaxe", &"body:pickaxe", &"pickaxe"], [&"pickaxe_t1", &"pickaxe_t1", &"body:pickaxe", &"pickaxe"], [&"pickaxe_t2", &"pickaxe", &"body:pickaxe", &"pickaxe"],
			[&"sickle_t1", &"none", &"body:sickle_t1", &"none"], [&"sickle", &"none", &"body", &"none"], [&"silver", &"basic", &"body", &"none"]]:
		var stands: TallSheet.Move = s.moves[TallSheet.IDLE]
		var hand: StringName = row[0]
		check_eq([stands.shows(hand), stands.body(hand), s.moves[TallSheet.RUN].shows(hand)], row.slice(1), "with %s: what is in the hand and the body that holds it, and as he runs" % hand)


func _check_bodies() -> void:
	var s: TallSheet = bare(bodied())
	if not check(s != null, "one with a body that holds its weapon is taken"):
		return
	TallSheet._known[WHO] = s
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.animate = false
	c.side = Aim.Sector.EAST
	c.be_tall(true)
	c.tall.set_process(false)
	for row: Array in [[&"basic", ["body:armed"]], [&"iron", ["body:armed", "front:iron"]], [&"silver", ["body:armed"]], [&"none", ["body"]], [&"hoe", ["body"]], [&"watering_can", ["body:watering_can"]],
			[&"torch", ["back:torch", "body", "front:torch", "glow:torch"]]]:
		c.wields = row[0]
		c.tall.show_now()
		check_eq(_seen(c), row[1], "standing with %s" % row[0])
		check(c.seen_body().visible, "and what is taken for its body is the one that is seen")
	for hand: StringName in [&"iron", &"torch"] as Array[StringName]:
		c.wields = hand
		c.show_action(RigData.Anim.SWORD, 0)
		c.tall.show_now()
		check_eq(_seen(c), ["body:armed"], "a movement that has one body has that whatever he holds (%s)" % hand)
	c.end_action()
	for hand: StringName in [&"iron", &"watering_can"] as Array[StringName]:
		c.wields = hand
		for i: int in 12:
			c.tall.went(Vector2(i * 2.0, 0.0), 1.0 / 60.0, Vector2.RIGHT, false)
		c.tall.show_now()
		check(c.tall.seen_move() == TallSheet.RUN and _seen(c) == ["body"], "of which there is none that holds %s as he runs: the other (%s)" % [hand, _seen(c)])
	_end(c)
	var gap: Dictionary = bodied()
	gap["anims"]["sword"]["cells"]["body:armed"][3] = []
	var hole: Dictionary = bodied()
	hole["anims"]["idle"]["cells"]["body:watering_can"][3] = []
	var unarmed: Dictionary = bodied()
	var idle: Dictionary = unarmed["anims"]["idle"]["cells"]
	idle.erase("body")
	check_eq([TallSheet.kind_of(&"body:torch"), TallSheet.kind_of(TallSheet.ARMED), TallSheet.kind_of(&"glow:torch")], [&"", &"", &"torch"], "a body is not what it holds")
	check(bare(gap) == null and bare(hole) == null and bare(unarmed) == null, "a frame of it without a body, or nothing to stand by with empty hands: it is none")


## Down, on one knee: once down to it, there as long as it lasts, and up again the same way, unless he goes.
func _check_down() -> void:
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "run": [2, 0.0, 160.0], "down": [6, 20.0, 0.0], "death": [3, 0.0, 0.0]})
	of["anims"]["down"]["enter"] = 4.0
	of["anims"]["down"]["enter_ticks"] = 24.0
	var s: TallSheet = TallSheet.made(picture(of), of, "test")
	if not check(s != null, "one that goes down on its knee is taken"):
		return
	var m: TallSheet.Move = s.moves[TallActs.DOWN]
	check_eq([0, 5, 6, 23, 24, 43, 44, 63, 64, 84].map(func(t: int) -> int: return TallActs.down(m, t)), [0, 0, 1, 3, 4, 4, 5, 5, 4, 5], "down once, in its own 24 ticks, and then it breathes")
	check_eq([0, 5, 6, 23, 99].map(func(t: int) -> int: return TallActs.up(m, t)), [3, 3, 2, 0, 0], "up: the same, back, in as many")
	var down: Dictionary = of["anims"]["down"]
	down.erase("enter_ticks")
	check_eq(TallSheet.made(picture(of), of, "test").moves[TallActs.DOWN].enter_ticks, TallSheet.ENTER_TICKS, "one that does not say how long has a time too")
	check_eq(_wide_down(of, 0.0), TallFigure.KNEELS_WIDE, "and one without a way down is there at once, the dark under it too")
	for wrong: Array in [["enter", 6.0], ["enter", -1.0], ["enter", null], ["enter", "4"], ["enter_ticks", 0.0], ["ticks", 0.0]]:
		var bad: Dictionary = said({"idle": [2, 24.0, 0.0], "down": [6, 20.0, 0.0]})
		bad["anims"]["down"]["enter"] = 4.0
		bad["anims"]["down"][wrong[0]] = wrong[1]
		check(TallSheet.made(picture(bad), bad, "test") == null, "down with %s %s: it is none" % wrong)
	TallSheet._known[WHO] = s
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.set_process(false)
	c.side = Aim.Sector.EAST
	c.be_tall(true)
	var f: TallFigure = c.tall
	f.set_process(false)
	f.show_now()
	var wide: Vector3 = f.feet()
	c.show_action(RigData.Anim.DEATH, 0)
	f.show_now()
	check(c.seen_body().region_rect == _shows(m, 0), "down: it goes onto its knee")
	check(f.feet() == wide, "the dark under it as wide as it stood")
	f._process(25.0 / Config.NET_TICK_RATE)
	check(c.seen_body().region_rect == _shows(m, 4) and f.rotation == 0.0, "and stays on it: it does not lie")
	check(f.feet().is_equal_approx(wide * Vector3(1.0, TallFigure.KNEELS_WIDE, 1.0)), "nor does the dark under it: that is wider by a knee and a foot (%s of %s)" % [f.feet(), wide])
	f._process(20.0 / Config.NET_TICK_RATE)
	check(c.seen_body().region_rect == _shows(m, 5), "there it breathes")
	c.end_action()
	f.show_now()
	check(c.seen_body().region_rect == _shows(m, 3), "helped up it begins to rise")
	f._process(22.0 / Config.NET_TICK_RATE)
	check(c.seen_body().region_rect == _shows(m, 0) and f.feet().y < wide.y * 1.05, "by the same way, and the dark goes in with it")
	f._process(5.0 / Config.NET_TICK_RATE)
	check(f.seen_move() == TallSheet.IDLE and f.feet() == wide, "and stands")
	c.show_action(RigData.Anim.DEATH, 0)
	f.show_now()
	c.end_action()
	f.show_now()
	for i: int in 4:
		f.went(Vector2(i * 2.0, 0.0), 1.0 / 60.0, Vector2.RIGHT, false)
	f.show_now()
	check(f.seen_move() == TallSheet.RUN, "who goes at once goes")
	for i: int in 12:
		f.went(Vector2(6.0, 0.0), 1.0 / 60.0, Vector2.RIGHT, false)
	f.show_now()
	check(f.seen_move() == TallSheet.IDLE, "and where he stops he does not get up again")
	for ticks: float in [1.0, 13.0] as Array[float]:  # of the 24 it takes down, and back
		c.show_action(RigData.Anim.DEATH, 0)
		f.show_now()
		f._process(ticks / Config.NET_TICK_RATE)
		var deep: int = TallActs.down(m, ticks)
		c.end_action()
		f.show_now()
		check(c.seen_body().region_rect == _shows(m, deep), "helped up after %d ticks he rises from where he had come to, frame %d" % [ticks, deep])
	c.show_action(RigData.Anim.HURT, 0)
	f.show_now()
	c.end_action()
	f.show_now()
	check(f.seen_move() == TallSheet.IDLE, "struck as he rises, he does not begin again")
	c.show_action(RigData.Anim.DEATH, 0)
	c.be_tall(false)
	c.be_tall(true)
	check(c.tall.seen_move() == TallActs.DOWN and c.seen_body().region_rect in [_shows(m, 4), _shows(m, 5)], "who was never seen up is there already")
	_end(c)


## A blow whose sheet says how it comes back: it ends in the pose it struck in, the next begins from there, and only who stands there after it comes back, once.
func _check_back() -> void:
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "run": [2, 0.0, 160.0], "sword": [8, 0.0, 0.0]})
	of["anims"]["sword"]["lands"] = 2.0
	TallSheet._known[WHO] = TallSheet.made(picture(of), of, "test")
	check_eq([0, 11, 12, 18, 24, 30, 36, 42, 47].map(func(t: int) -> int: return TallActs.frame(TallSheet._known[WHO].moves[&"sword"], t, 48, 12)), [0, 1, 2, 3, 4, 5, 6, 7, 7], "one that does not say: all within the blow")
	of["anims"]["sword"]["back"] = 2.0
	var s: TallSheet = TallSheet.made(picture(of), of, "test")
	var m: TallSheet.Move = s.moves[&"sword"]
	check_eq([0, 11, 12, 18, 24, 30, 36, 42, 47].map(func(t: int) -> int: return TallActs.frame(m, t, 48, 12)), [0, 1, 2, 3, 4, 5, 5, 5, 5], "one that does keeps the last before them, and what comes before is as it was")
	for wrong: float in [-1.0, 6.0]:
		var bad: Dictionary = of.duplicate(true)
		bad["anims"]["sword"]["back"] = wrong
		check(TallSheet.made(picture(bad), bad, "test") == null, "%d frames to come back in, of a blow that lands in the third of eight: it is none" % wrong)
	TallSheet._known[WHO] = s
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.set_process(false)
	c.side = Aim.Sector.EAST
	c.be_tall(true)
	var f: TallFigure = c.tall
	f.set_process(false)
	var tick: float = 1.0 / Config.NET_TICK_RATE
	var blow: Callable = func(from: int, to: int) -> Array[int]:  # its frames from tick `from` of it up to `to`
		var out: Array[int] = []
		for t: int in range(from, to):
			c.show_action(RigData.Anim.SWORD, t / Config.ACTION_FRAME_TICKS, null, t, 12)
			f._process(tick)
			out.append(f._shown)
		return out
	var after: Callable = func(ticks: int) -> Array[int]:  # which of them each tick after it shows (-1: he stands)
		var out: Array[int] = []
		for t: int in ticks:
			f._process(tick)
			out.append(f._shown if f.seen_move() == &"sword" else -1)
		return out
	var two: Array[int] = blow.call(0, 48) + blow.call(0, 48)
	check(two[47] == 5 and two[48] == 0 and not 6 in two and not 7 in two, "two in a row: from the end of the one into the start of the other")
	c.end_action()
	check_eq(after.call(14), [6, 6, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7, -1, -1], "he stands there then: back, once")
	blow.call(0, 48)
	c.end_action()
	after.call(3)
	f.went(Vector2.ZERO, tick, Vector2.RIGHT, false)
	for i: int in 4:
		f.went(Vector2(i * 2.0, 0.0), tick, Vector2.RIGHT, false)
	f.show_now()
	check_eq(f.seen_move(), TallSheet.RUN, "who goes at once goes")
	for i: int in 12:
		f.went(Vector2(6.0, 0.0), tick, Vector2.RIGHT, false)
	f.show_now()
	check_eq(f.seen_move(), TallSheet.IDLE, "and where he stops he does not come back from it any more")
	blow.call(0, 48)
	c.end_action()
	after.call(2)
	check_eq(blow.call(0, 2), [0, 0] as Array[int], "a blow as he comes back: from its start")
	c.end_action()
	check_eq(after.call(2), [-1, -1], "broken off before it came down there is nothing to come back from")
	blow.call(0, 30)
	c.show_action(RigData.Anim.HURT, 0)
	f._process(tick)
	c.end_action()
	check_eq(after.call(2), [-1, -1], "nor is there for who was struck after it")
	blow.call(0, 48)
	c.end_action()
	f.went(Vector2(6.0, 0.0), tick, Vector2.RIGHT, true)
	check_eq(after.call(1), [-1], "nor for who dashes off")
	f.went(Vector2(6.0, 0.0), tick, Vector2.RIGHT, false)
	blow.call(0, 30)
	c.end_action()
	TallSheet._known[WHO] = TallSheet.made(picture(said({"idle": [2, 24.0, 0.0]})), said({"idle": [2, 24.0, 0.0]}), "test")
	f.wear()
	check(f._struck.is_empty() and f.seen_move() == TallSheet.IDLE, "nor for who has become another as it ends: that one may have no such blow (%s)" % f._struck)
	_end(c)


## How many times as wide as standing the dark is under one made of `of` whose way down has no picture, `ticks` after it went.
func _wide_down(of: Dictionary, ticks: float) -> float:
	var made: Dictionary = of.duplicate(true)
	made["anims"]["down"]["enter"] = 0.0
	TallSheet._known[WHO] = TallSheet.made(picture(made), made, "test")
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.set_process(false)
	c.be_tall(true)
	c.tall.set_process(false)
	c.tall.show_now()
	var stands: float = c.tall.feet().y
	c.show_action(RigData.Anim.DEATH, 0)
	c.tall.show_now()
	c.tall._process(ticks / Config.NET_TICK_RATE)
	var out: float = snappedf(c.tall.feet().y / stands, 0.001)
	_end(c)
	return out


## Its lantern flares up as a light leaves it: brightest on that tick, from the frame before, and back; not for a drink, nor in a hand without one.
func _check_flare() -> void:
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.set_process(false)
	TallSheet._known[WHO] = bare(bodied())
	c.be_tall(true)
	c.tall.set_process(false)
	c.wields = &"torch"
	var lit: Array[float] = []
	for tick: int in [0, 11, 12, 15, 18, 24, 30, 35] as Array[int]:
		c.show_action(RigData.Anim.MAGIC, 0, null, tick, 18)
		c.tall.show_now()
		lit.append(snappedf(c.tall.flares(), 0.01))
	check_eq(lit, [0.0, 0.0, 0.0, 0.5, 1.0, 0.5, 0.0, 0.0] as Array[float], "it lands on 18")
	c.show_action(RigData.Anim.MAGIC, 0, null, 18, 18)
	c.drinks = true
	check_eq(c.tall.flares(), 0.0, "who drinks casts nothing")
	c.drinks = false
	c.side = Aim.Sector.EAST
	c.tall.show_now()
	var right: Vector2 = c.tall.lantern()
	c.side = Aim.Sector.WEST
	c.tall.show_now()
	check(right != Vector2.INF and is_equal_approx(right.y, c.tall.lantern().y) and absf(right.x + c.tall.lantern().x) <= 2.0 * TallSheet.DOT, "mirrored, it is on the other side (%s, %s)" % [right, c.tall.lantern()])
	c.wields = &""
	c.tall.show_now()
	check_eq([c.tall.lantern(), c.tall.flares()], [Vector2.INF, 0.0], "an empty hand shines by nothing")
	_end(c)


## The foes' sheets are taken in one a frame as their pictures come, those asked for before that at once (TallSheet.want, take_in). No thread reads
## here (_request), so the names stand for sheets that are not there: read, they are known, as null.
func _check_wanted() -> void:
	TallSheet._due = ["nobody_1", "nobody_2", "nobody_3"]
	TallSheet.take_in()
	check(TallSheet._known.has("nobody_1") and not TallSheet._known.has("nobody_2") and TallSheet._due.size() == 2, "one a frame")
	TallSheet.named("nobody_3")
	check(TallSheet._known.has("nobody_3"), "one that comes before its turn is read at once")
	for i: int in 2:
		TallSheet.take_in()
	check(TallSheet._known.has("nobody_2") and TallSheet._due.is_empty(), "all in the end")
	TallSheet.take_in()
	TallSheet.want(["nobody_4"])
	check(TallSheet._known.has("nobody_4") and TallSheet._due.is_empty(), "no thread reads it: now")
	TallFoe.warm([&"knife", &"hound"])
	check(["foe_knife_a", "foe_knife", "foe_knife_b", "foe_knife_elite_b", "foe_hound_elite_a"].all(func(who: String) -> bool: return TallSheet._known.has(who)),
		"every sheet that may show one of those kinds is wanted")
	TallSheet._due = ["nobody_5"]
	TallSheet.forget()
	check(TallSheet._due.is_empty() and TallSheet._known.is_empty(), "let go of: none is waited for any more")


## The layers that are seen, from the back to the front.
## On his knee, as he gets up, in a rite and with holy water it is the weapon he has that is seen, whatever is in his hand; in a tool's work and a blow nothing changes.
func _check_own_weapon() -> void:
	var of: Dictionary = bodied()
	var more: Dictionary = said({"idle": [2, 24.0, 0.0], "down": [6, 20.0, 0.0], "magic": [8, 0.0, 0.0]})
	for move: String in ["down", "magic"]:
		var cells: Array = more["anims"][move]["cells"]["body"]
		of["anims"][move] = more["anims"][move]
		of["anims"][move]["cells"] = {"body:armed": cells, "front:iron": cells.map(func(_c: Array) -> Array: return [1.0, 0.0, 12.0, 40.0, 90.0, 30.0])}
	of["anims"]["sword"]["cells"]["front:iron"] = range(10).map(func(_i: int) -> Array: return [1.0, 0.0, 12.0, 40.0, 90.0, 30.0])
	of["anims"]["down"]["enter"] = 4.0
	var img: Image = Image.create_empty(PIC.x, 90 * PIC.y, false, Image.FORMAT_RGBA8)
	var s: TallSheet = TallSheet.made(ImageTexture.create_from_image(img), of, "test")
	if not check(s != null, "one that kneels armed is taken"):
		return
	var known: Dictionary[String, TallSheet] = TallSheet._known.duplicate()
	TallSheet._known[OTHER] = s
	var p: Player = Player.new()
	p.setup(Combats.open_world(), OTHER, Vector2(240, 160))
	add_node(p)
	p.character.be_tall(true)
	p.character.tall.set_process(false)
	p.inventory.clear()
	p.inventory.slots[0] = ItemStack.new(&"torch", 3, 0)
	p.inventory.slots[1] = ItemStack.new(&"sword_t1", 1, 0)
	p.inventory.select(0)
	var iron: Array[String] = ["body:armed", "front:iron"]
	var plain: Array[String] = ["body:armed"]
	check_eq(_shown_now(p), ["back:torch", "body", "front:torch", "glow:torch"], "he stands with his torch")
	p.channel_tick = 20
	check_eq(_shown_now(p), iron, "he purifies with it in his hand, and raises his iron sword")
	p.channel_tick = 0
	p.start_action(Config.HOLY_WATER_ANIM, &"holy_water")
	check_eq(_shown_now(p), iron, "and with holy water")
	p.action_anim = RigData.Anim.SWORD
	p.action_item = &"sickle"
	check_eq(_shown_now(p), plain, "a sickle's work has no weapon of his in it")
	p.action_anim = -1
	p.action_item = &""
	p.vitals.life = Vitals.Life.DOWN
	check_eq(_shown_now(p), iron, "on his knee he has it")
	p.inventory.slots[1].durability = 0
	check_eq(_shown_now(p), plain, "broken, the first one")
	p.inventory.slots[1].durability = 9
	p.character.tall._since = 99.0  # all the way down
	p.vitals.life = Vitals.Life.ALIVE
	check_eq([_shown_now(p), p.character.tall.seen_move()], [iron, TallActs.DOWN], "and as he gets up")
	p.held_from_state = true
	for hand: StringName in [&"sword_t1", &"torch"] as Array[StringName]:
		p.state_held = hand
		p.show_state(p.sim_position, RigData.Dir.SOUTH, false)
	p.vitals.life = Vitals.Life.DOWN
	check_eq(_shown_now(p), iron, "a friend, the one he had last")
	TallSheet._known = known
	_end(p)


func _shown_now(p: Player) -> Array:
	p._sync_view()
	p.character.tall.show_now()
	return _seen(p.character)


static func _seen(c: Character) -> Array:
	return c.tall.parts.keys().filter(func(l: StringName) -> bool: return c.tall.parts[l].visible).map(func(l: StringName) -> String: return String(l))


## Of eight rows: what each way tells is its own, and none is another's mirrored.
func _check_both(c: Character) -> void:
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "bow": [4, 0.0, 0.0]}, 8)
	of["anims"]["bow"]["lands"] = [2.0, 1.0, 1.0, 3.0, 2.0, 0.0, 1.0, 3.0]
	of["anims"]["bow"]["muzzle"] = [[90.5, 60.0], [66.5, 70.0], [64.5, 50.0], [80.5, 66.0], [82.5, 54.0], [30.5, 61.0], [40.5, 67.0], [38.5, 55.0]]
	var s: TallSheet = TallSheet.made(picture(of), of, "test")
	if not check(s != null and s.both, "one with its left too is taken"):
		return
	TallSheet._known[WHO] = s
	c.tall.wear()
	c.show_action(RigData.Anim.BOW, 5, null, 5, 5)
	var here: Array[Vector2] = [Vector2(90.5, 60.0), Vector2(80.5, 66.0), Vector2(66.5, 70.0), Vector2(40.5, 67.0), Vector2(30.5, 61.0), Vector2(38.5, 55.0), Vector2(64.5, 50.0), Vector2(82.5, 54.0)]
	for side: int in 8:
		c.side = side
		c.tall.show_now()
		check(c.tall.muzzle().is_equal_approx((here[side] - FOOT) * TallSheet.DOT), "way %d of eight: a shot leaves the bow where it is there (%s)" % [side, c.tall.muzzle()])
		var row: int = [0, 3, 1, 6, 5, 7, 2, 4][side]
		check(c.seen_body().region_rect == _shows(s.moves[&"bow"], row * 4 + s.moves[&"bow"].lands[row]), "and it lands in its own frame")
	c.show_action(RigData.Anim.DEATH, 0)
	for side: int in [Aim.Sector.EAST, Aim.Sector.WEST] as Array[int]:
		c.side = side
		c.tall._does = RigData.Anim.DEATH
		c.tall._since = TallFigure.LONG_AGO
		c.tall.show_now()
		check((c.tall.rotation < 0.0) == (side == Aim.Sector.EAST) and c.tall.scale.x > 0.0, "way %d: it falls on its back" % side)
	c.end_action()
	for rows: float in [8.0, 6.0] as Array[float]:
		var bad: Dictionary = said({"idle": [2, 24.0, 0.0]})
		bad["rows"] = rows
		check(TallSheet.made(picture(bad), bad, "test") == null, "%s rows of which there are five: it is none" % rows)


func _check_falls() -> void:
	TallSheet._known[WHO] = whole()
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.set_process(false)
	c.be_tall(true)
	c.tall.set_process(false)
	c.tall.show_now()
	var b: Sprite2D = c.seen_body()
	var stands: Vector2 = _drawn(b, c).origin
	c.show_action(RigData.Anim.HURT, 0)
	c.tall.show_now()
	check(_drawn(b, c).origin.is_equal_approx(stands - Vector2(0.0, TallFigure.THROWN * TallSheet.DOT)), "struck from the front it is thrown back (%s)" % _drawn(b, c))
	var steps: Dictionary[float, bool] = {}
	for i: int in Config.HURT_TICKS + 1:
		c.show_action(RigData.Anim.HURT, 0, null, i)
		c.tall.show_now()
		steps[stands.y - _drawn(b, c).origin.y] = true
	c.show_action(RigData.Anim.HURT, 0, null, 2)
	c.tall.show_now()
	check(_drawn(b, c).origin.y < stands.y, "struck again before he stands, he is thrown back again")
	c.show_action(RigData.Anim.HURT, 0, null, Config.HURT_TICKS)
	c.tall.show_now()
	check(steps.size() > 5 and _drawn(b, c).origin.is_equal_approx(stands), "dot by dot, and stands there again (%s)" % [steps.keys()])
	_check_sent(c, b, stands)
	TallSheet._known[WHO] = doing()
	c.be_tall(false)
	c.be_tall(true)
	c.tall.set_process(false)
	c.tall.show_now()
	check(c.tall.sheet.moves.has(&"hurt"), "setup: one that has a picture of it")
	_check_sent(c, c.seen_body(), _drawn(c.seen_body(), c).origin)
	TallSheet._known[WHO] = whole()
	c.be_tall(false)
	c.be_tall(true)
	c.tall.set_process(false)
	c.tall.show_now()
	b = c.seen_body()
	stands = _drawn(b, c).origin
	c.rig.position.y = -5.0
	c.tall.show_now()
	check(_drawn(b, c).origin.is_equal_approx(stands - Vector2(0.0, 5.0)) and c.tall.feet().z == 5.0, "it leaps as high as the small one, and the dark under it knows")
	c.rig.position.y = 0.0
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


## Who purifies raises his blade once and keeps it up till it is done: every picture in which it is up, one after the other, and not the way back.
func _check_rite() -> void:
	var known: Dictionary[String, TallSheet] = TallSheet._known.duplicate()
	var of: Dictionary = said({"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0], "magic": [8, 0.0, 0.0]})
	of["anims"]["magic"]["lands"] = 3.0
	TallSheet._known["paladin"] = TallSheet.made(picture(of), of, "test")
	var p: Player = Player.new()
	p.setup(Combats.open_world(), "paladin", Vector2(240, 160))
	add_node(p)
	p.character.be_tall(true)
	p.character.tall.set_process(false)
	var seen: PackedInt32Array = []
	for t: int in range(1, Config.PURIFY_CHANNEL_TICKS):
		p.channel_tick = t
		p._sync_view()
		p.character.tall.show_now()
		check(p.character.tall.seen_move() == &"magic", "tick %d: with the movement of a cast" % t)
		seen.append(p.character.tall._shown)
	check_eq(seen.slice(0, Player.RITE_RAISED), PackedInt32Array(range(Player.RITE_RAISED).map(func(t: int) -> int: return t * 3 / Player.RITE_RAISED)), "he raises it")
	var up: PackedInt32Array = seen.slice(Player.RITE_RAISED)
	var all: Dictionary[int, bool] = {}
	for i: int in up.size():
		all[up[i]] = true
		check(i == 0 and up[i] == 3 or i > 0 and absi(up[i] - up[i - 1]) <= 1, "then goes from one to the next (%s)" % up)
	var kept: Array = all.keys()
	kept.sort()
	check_eq(kept, [3, 4, 5, 6], "and never lowers it")
	p.channel_tick = 0
	p._sync_view()
	p.character.tall.show_now()
	check_eq(p.character.tall.seen_move(), TallSheet.IDLE, "till it is over")
	TallSheet._known = known
	p.get_parent().remove_child(p)
	p.free()


## `c`, whose body `b` is drawn at `stands` while he stands, struck from each side: away from there as far as a foe goes of it, for as long, and back.
func _check_sent(c: Character, b: Sprite2D, stands: Vector2) -> void:
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1, 1).normalized()] as Array[Vector2]:
		c.shoved = way
		c.show_action(RigData.Anim.HURT, 0, null, 0)
		c.tall.show_now()
		var off: Vector2 = _drawn(b, c).origin - stands
		var goes: Vector2 = Ground3D.on_screen(way * TallFigure.REELS * Fall.ROCKS)
		check(off.distance_to(goes) <= TallSheet.DOT, "struck that way %s it goes there (%s: %s)" % [way, off, goes])
		c.show_action(RigData.Anim.HURT, 0, null, Fall.ROCK_TICKS)
		c.tall.show_now()
		check(_drawn(b, c).origin.is_equal_approx(stands), "and stands again before it can do anything (%s)" % [_drawn(b, c).origin - stands])
	check(Fall.ROCK_TICKS < Config.HURT_TICKS, "setup: that is before the stagger is over")
	c.shoved = Vector2.ZERO
	c.end_action()
	c.tall.show_now()


## How far in the picture (px: to its right, down it) place `there` of the world is seen from who stands at `feet`: as his own picture is measured.
static func _from_feet(ground: Ground3D, feet: Vector2, there: Vector3) -> Vector2:
	var cam: MapCam = MapCam.now
	var way: Vector3 = (there - ground.at(feet)) / Ground3D.PX
	return Vector2(way.dot(cam.turned(Vector3.RIGHT)), -way.dot(cam.turned(Vector3(0.0, cos(cam.angle), -sin(cam.angle)))))


## The same of what leaves him at `origin`, drawn `aside` from there (CombatView.off).
static func _leaves_at(feet: Vector2, origin: Vector2, aside: Vector2) -> Vector2:
	return MapCam.now.in_picture(origin - feet) * Vector2(1.0, MapCam.now.sine) + Vector2(aside.x, (aside.y - Config.SHOT_DRAW_LIFT_PX) * cos(MapCam.now.angle))


## An arrow of his is seen to leave the bow to a dot, as it is drawn in the world, and the rain's that go up; and comes onto its line.
func _check_shot(main: Main, solid: View3D, p: Player, ally: Player) -> void:
	var a: Arena = main.arenas[main.current_map]
	var view: CombatView = main.combat_views[main.current_map]
	var bow: Vector2 = p.character.tall.muzzle()
	for who: Player in [p, ally] as Array[Player]:
		var s: Arena.Shot = Arena.Shot.new()
		s.id = 9000 + who.character.get_index() + int(who == ally) * 100
		s.owner_id = who.get_instance_id()
		s.origin = Combat.body_point(who.sim_position)
		s.dir = Vector2.RIGHT
		a.shots.append(s)
		for gone: float in [0.0, 10.0, 40.0]:
			s.pos = s.origin + s.dir * gone
			view.sync([p, ally])
			solid.stuck.follow(a, null, 1.0 / 60.0, view)
			var drawn: Array[Stuck3D.Arrow] = solid.stuck.flying
			if not check_eq(drawn.size(), 1, "one arrow"):
				continue
			var seen: Vector2 = _from_feet(solid.ground, who.sim_position, drawn[0].place.origin)
			var line: Vector2 = _leaves_at(who.sim_position, s.pos, Vector2.ZERO)
			var due: Vector2 = line if who == ally else line + (bow - _leaves_at(who.sim_position, s.origin, Vector2.ZERO)) * (1.0 - gone / 40.0)
			check(seen.distance_to(due) < TallSheet.DOT, "%s arrow, %.0f px on its way: seen at %s, not %s" % ["his" if who == p else "his friend's", gone, due, seen])
			if who == p and gone == 0.0:
				check(seen.distance_to(bow) < TallSheet.DOT, "it leaves the bow (%s, not %s)" % [bow, seen])
		a.shots.clear()
		view.sync([p, ally])
	var up: Vector3 = Sent.leaves(p.get_instance_id(), false)
	check(_from_feet(solid.ground, p.sim_position, solid.ground.at(Vector2(up.x, up.y), up.z)).distance_to(bow) < TallSheet.DOT, "and those that go up for a rain (%s)" % up)


## What a tall figure throws leaves the hand he throws with, a bottle and a torch, and comes down where the rules have it; another's as before.
func _check_thrown(main: Main, solid: View3D, p: Player, ally: Player) -> void:
	p.character.show_action(RigData.Anim.THROW, 3)
	p.character.tall.show_now()
	var origin: Vector2 = Combat.body_point(p.sim_position)
	var hand: Vector2 = CombatView.HANDS[p.character.side] * TallSheet.DOT
	var from: Vector2 = CombatView.thrown_aside(p, origin)
	check(_leaves_at(p.sim_position, origin, from).distance_to(hand) < 0.01, "way %d: from his hand (%s)" % [p.character.side, from])
	check(_from_feet(solid.ground, p.sim_position, solid.ground.at(p.sim_position) + Snare3D.hand(p)).distance_to(hand) < TallSheet.DOT, "a snare's rope too, to the dot")
	check_eq([CombatView.thrown_aside(ally, origin), CombatView.thrown_aside(null, origin)], [Vector2.ZERO, Vector2.ZERO], "a small body's and nobody's: as before")
	var side: int = p.character.side
	for way: int in 8:
		p.character.side = way
		var at: Vector2 = _leaves_at(p.sim_position, origin, CombatView.thrown_aside(p, origin))
		check(absf(at.x) > 3.0 and (at.x > 0.0) == (way in [0, 1, 2, 6, 7]) and at.y < -6.0 and at.y > -21.5, "way %d: out on that side, between his belt and the top of his head (%s)" % [way, at])
	p.character.side = side
	var a: Arena = main.arenas[main.current_map]
	var view: CombatView = main.combat_views[main.current_map]
	for far: float in [90.0, 24.0]:
		for who: Player in [p, ally] as Array[Player]:
			var f: Arena.Flask = a.throw_potion(who, &"potion_poison", 0, origin + Vector2(far, 0.0))
			for k: float in [0.0, 0.5, 1.0]:
				f.pos = f.origin.lerp(f.target, k)
				view.sync([p, ally])
				var bottle: Sprite2D = view.flasks[f.id].get_node(^"Sprite")
				var off: Vector2 = bottle.position - Vector2(CombatView.flask_offset(k))
				var left: float = 0.0 if who == ally else maxf(1.0 - k * far / minf(CombatView.SHOT_EASE_PX, far), 0.0)
				check(off.distance_to(from * left) < 1.0, "%.0f px, at %.1f of it: %s off its line" % [far, k, off])
				solid.stuck.follow(a, null, 1.0 / 60.0, view)  # who draws it here, dot by dot
				var drawn: Array[Stuck3D.Arrow] = solid.stuck.flying.filter(func(s: Stuck3D.Arrow) -> bool: return s.picture >= Stuck3D.FLASKS and s.picture < Stuck3D.BOMBS)
				if check_eq(drawn.size(), 1, "one bottle"):
					var there: Vector2 = MapCam.now.in_picture(drawn[0].at - f.pos) - Vector2(0.0, drawn[0].high - CombatView.flask_lift(k))
					check(there.distance_to(from * left) < 0.01 and not bottle.visible, "and so it is drawn (%s)" % there)
					if who == p and k == 0.0:
						var seen: Vector2 = _from_feet(solid.ground, p.sim_position, drawn[0].place.origin)
						check(seen.distance_to(hand) < TallSheet.DOT, "the bottle is seen to leave his hand (%s, not %s)" % [hand, seen])
			a.flasks.clear()
			view.sync([p, ally])
	var there: Vector2i = Aim.cell_of(origin + Vector2(64, 0))
	var torch: TorchThrow.Flight = TorchThrow.Flight.new(main.current_world(), origin, there, 0, from)
	var plain: TorchThrow.Flight = TorchThrow.Flight.new(main.current_world(), origin, there)
	for tick: int in 60:
		var off: Vector2 = (torch.node.get_node(^"Sprite") as Sprite2D).position - (plain.node.get_node(^"Sprite") as Sprite2D).position
		if tick == 0:
			check(off.distance_to(from) < 1.0, "a torch too (%s)" % off)
		plain.step()
		if torch.step():
			check_eq((torch.node.get_node(^"Sprite") as Sprite2D).position, (plain.node.get_node(^"Sprite") as Sprite2D).position, "and it stands where it did")
			break
	torch.gone()
	plain.gone()
	check(main._threw_from(Combat.body_point(ally.sim_position) + Vector2(5, 0)) == ally and main._threw_from(origin + Vector2(500, 0)) == null, "whose a torch is that another threw: who stands there")
	p.character.end_action()


func _check_world() -> void:
	for turned: bool in [true, false]:
		TallSheet._known[WHO] = whole()
		TallSheet._known[OTHER] = null
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--class=" + WHO, "--test-no-spawns", "--test-no-creatures"]
			+ ["--look=ma" if turned else "--look=old"]))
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


## What his hand shows as he plays: what he has there now, and in an act what he began it with.
func _check_hand(p: Player) -> void:
	var staff: Array[String] = ["back:basic", "body", "front:basic", "glow:basic"]
	var at: int = p.inventory.selected
	check_eq(_seen(p.character), staff, "his staff")
	var empty: int = -1
	for i: int in Config.HOTBAR_SLOTS:
		empty = i if p.inventory.stack_at(i) == null else empty
	if not check(empty >= 0, "a slot with nothing in it"):
		return
	p.inventory.selected = empty
	await _ticks(p, 3)
	check_eq(_seen(p.character), ["body"], "another slot: an empty hand, where he stands")
	p.start_action(RigData.Anim.MAGIC, &"heal")
	p.action_skill = Skills.HEAL
	p.action_skill_slot = Skills.Slot.IDENTITY
	check_eq(TallActs.held(WHO, p.wielded_id()), &"basic", "but in a skill his staff, though he has it not in his hand")
	p.action_skill = &""
	p.action_item = &"holy_light_t1"
	check_eq(TallActs.held(WHO, p.wielded_id()), &"iron", "and in a cast the one he began it with")
	p.action_anim = -1
	p.inventory.selected = at
	p.set_carrying_altar(true)
	check_eq(p.character.wields, &"none", "none under the altar")
	p.set_carrying_altar(false)
	var had: StringName = p.inventory.stack_at(at).id
	p.inventory.stack_at(at).id = &"holy_light_t1"
	await _ticks(p, 3)
	check_eq(_seen(p.character), ["back:iron", "body"], "made better, the better one")
	p.inventory.stack_at(at).id = had
	await _ticks(p, 3)
	check_eq(_seen(p.character), staff, "and his own again")


## What he throws is in his hand till it flies; what he only makes with a throw's movement does not leave it.
func _check_throw(p: Player) -> void:
	p.action_anim = RigData.Anim.THROW
	p.action_item = TorchThrow.TORCH
	p.action_skill = &""
	var flies: int = Player.impact_tick_of(TorchThrow.TORCH, RigData.Anim.THROW)
	for row: Array in [[flies - 1, TorchThrow.TORCH], [flies, &""], [flies + 9, &""]]:
		p.action_tick = row[0]
		check_eq(p.wielded_id(), row[1], "a torch, thrown on tick %d, on tick %d" % [flies, row[0]])
	p.action_skill = &"healing_mist"
	check_eq(TallActs.held(WHO, p.wielded_id()), &"basic", "his weapon stays")
	p.action_anim = -1
	p.action_tick = 0
	p.action_item = &""
	p.action_skill = &""


## So many ticks of the rules in which `p` does nothing (his own input is off here), and a frame after them.
func _ticks(p: Player, n: int) -> void:
	for i: int in n:
		p.apply_input(Vector2i.ZERO, 1.0 / Config.NET_TICK_RATE)
	await await_frames(2)


func _check_turned(main: Main, view: View3D) -> void:
	var p: Player = main.player
	var ally: Player = main.allies[0]
	var mine: Cards3D.Card = view.cards._of[p]
	var his: Cards3D.Card = view.cards._of[ally]
	check(p.character.tall != null and mine.tall and mine.cell >= 0, "whose class has one is shown by it")
	check(ally.character.tall == null and not his.tall and ally.character.rig.visible, "whose class has none keeps his small body beside him")
	var low: int = view.cards._corner(mine).y
	check(low >= Cards3D.SHEET.y and view.cards.sheet.size.y >= low + Cards3D.TALL.y, "in a cell under the others (%d of %s; the villagers' own are there too where their art is)" % [low, view.cards.sheet.size])
	check(p.character.wields == TallActs.held(WHO, p.held_id()) and p.character.wields == TallSheet.BASIC, "with his staff in his hand (%s)" % p.held_id())
	check(mine.src.size == Vector2(Cards3D.TALL), "as fine as the picture (%s)" % mine.src)
	check(p.effect_marks.position == ally.effect_marks.position and mine.high == his.high, "what is written over them is held to their heads: his marks no higher for his own height")
	TallSheet._known[OTHER] = whole()
	for off: Vector2 in [Vector2.ZERO, Vector2(-60, -60), Vector2(35, 50)] as Array[Vector2]:  # up the picture, and down
		ally.teleport(p.position + off)
		await await_frames(2)
		check(his.tall == (his.cell >= 0), "his friend has one now")
		for lead: float in [-30.0, 0.0, 30.0]:  # the mouse far up or down the window: the camera goes that way
			for odd: bool in [false, true]:
				view.cards.eye = view.ground.at(p.position + Vector2(lead, lead)) + MapCam.now.back() * MapCam.now.away(view.cards.paper.size.y / view.cards.letter)
				_check_dots(view.cards, mine, odd)
				if off != Vector2.ZERO:
					_check_dots(view.cards, his, odd)
	TallSheet._known[OTHER] = null
	await await_frames(2)
	check(not his.tall and his.coarse, "and his small body again")
	for f: String in ["card", "card_soft", "card_behind"]:
		check(View3D.shader("res://view3d/%s.gdshader" % f).code.contains("on_screen(PROJECTION_MATRIX, v.xyz)"), "%s draws every row as far as the feet" % f)
	var marked: bool = view.cards._behind.get_shader_parameter(&"marked")
	check(marked, "who is hidden by night has his mask in the red")
	var root: Window = main.get_tree().root
	var was: Vector2i = root.size
	for size: Vector2i in [Vector2i(1680, 1050), Vector2i(1920, 1009), Vector2i(1920, 1080), was] as Array[Vector2i]:  # 525 rows of dots, 504 and a bit, 540
		root.size = size
		await await_frames(3)
		var to: Vector3 = view.cards._foot(mine, mine.at) * Vector3(1, 0, 1) + Vector3(0, view.cards.floor_at, 0) - view.cards.eye
		var at: Vector2 = view.cards.dots / 2.0 + Vector2(to.dot(MapCam.now.turned(Vector3.RIGHT)),
			-to.dot(MapCam.now.turned(Vector3(0.0, cos(MapCam.now.angle), -sin(MapCam.now.angle))))) * view.cards.lens / view.cards._deep(to + view.cards.eye)
		check(view.cards.dots == view.cards.dots.floor() and at.distance_to(at.round()) < 0.02, "a window of %s, %s dots: the camera has his feet on the corner of one (%s)" % [size, view.cards.dots, at])
		_check_dots(view.cards, mine, false)
	# He runs to the picture's right (the map's north-east) and is drawn from the side.
	p.local_input = false
	for i: int in 20:
		p.apply_input(Vector2i(1, -1), 1.0 / 60.0)
		await main.get_tree().physics_frame  # not a picture each: one that takes long on a busy computer makes a walk of it
	check_eq([p.character.side, p.character.tall.seen_move()], [Aim.Sector.EAST, TallSheet.RUN], "up and right on the map he runs to the right in the picture")
	check(mine.shade.z > 2.0 and mine.shade.z < 8.0, "the dark under him is as wide as his feet (%s)" % mine.shade)
	# A shot of his leaves the bow, wherever the picture has it, and comes onto the rules' line.
	TallSheet._known[WHO] = doing()
	p.character.be_tall(false)
	p.character.be_tall(true)
	p.character.show_action(RigData.Anim.BOW, 2)
	p.character.tall.show_now()
	var shot: Arena.Shot = Arena.Shot.new()
	shot.origin = Combat.body_point(p.sim_position)
	shot.owner_id = p.get_instance_id()
	var way: Vector2 = CombatView._aside(shot, [ally, p])
	check(_leaves_at(p.sim_position, shot.origin, way).distance_to(p.character.tall.muzzle()) < 0.01, "his shot leaves the bow (%s)" % way)
	shot.owner_id = ally.get_instance_id()
	check(CombatView._aside(shot, [p, ally]) == Vector2.ZERO, "and his friend's, close by, does not leave it")
	_check_shot(main, view, p, ally)
	p.character.end_action()
	_check_thrown(main, view, p, ally)
	_check_told(ally)
	_check_drinks(p, view)
	_check_drinks(ally, view)
	TallSheet._known[WHO] = whole()
	p.character.be_tall(false)
	# Another class while he stands there.
	p.character.class_id = OTHER
	await await_frames(2)
	check(p.character.tall == null and not mine.tall and mine.src.size == Vector2(Cards3D.SMALL) and p.character.rig.visible, "of another class he is small again")
	p.character.class_id = WHO
	await await_frames(2)
	check(p.character.tall != null and mine.tall, "and back")
	TallSheet._known[WHO] = armed()
	p.character.tall.wear()
	await await_frames(2)
	await _check_hand(p)
	check(mine.glows.has(p.character.tall.parts[&"glow:basic"]) and not mine.glows.has(p.character.tall.parts[&"front:basic"]), "what shines of his staff does on his card, and no more")
	# The body that holds his staff, and with a torch the other: his card goes by the one that is seen.
	TallSheet._known[WHO] = TallSheet.made(drawn(30 * PIC.y), bodied(), "test")  # one with feet: under an empty picture the dark goes
	p.character.tall.wear()
	for row: Array in [[&"basic", TallSheet.ARMED, false], [&"torch", TallSheet.BODY, true]]:
		p.character.wields = row[0]
		await await_frames(2)
		check_eq([p.character.seen_body(), mine.walks], [p.character.tall.parts[row[1]], p.character.tall.parts[row[1]]], "with %s in his hand" % row[0])
		check_eq(p.character.tall.parts[&"glow:torch"].visible, row[2], "and its flame")
	check(mine.glows.has(p.character.tall.parts[&"glow:torch"]) and mine.shade.w > 0.5, "which shines, over the dark at his feet")
	p.character.show_action(RigData.Anim.MAGIC, 0, null, 18, 18)
	p.character.tall.show_now()
	view.glints.cast(view.cards.folk(), false)
	var lamp: OmniLight3D = view.glints.lantern
	var from: Vector3 = lamp.position - view.ground.at(p.position)
	check(lamp.visible and lamp.light_energy > 0.0 and Vector2(from.x, from.z).length() < 2.5 and from.y > 0.3, "as it leaves his lantern, a light falls on the ground round him (%s)" % from)
	var full: float = lamp.light_energy
	p.character.show_action(RigData.Anim.MAGIC, 0, null, 24, 18)
	view.glints.cast(view.cards.folk(), false)
	check(is_equal_approx(lamp.light_energy, full * 0.5), "and goes back")
	p.action_skill = &"healing_mist"
	view.glints.cast(view.cards.folk(), false)
	check(not lamp.visible, "a skill has a light of its own")
	p.action_skill = &""
	p.character.end_action()
	view.glints.cast(view.cards.folk(), false)
	check(not lamp.visible, "and who does nothing none")
	TallSheet._known[WHO] = whole()
	p.character.tall.wear()
	await await_frames(2)
	_check_throw(p)
	main.travel(Config.MAP_DUNGEON)
	await await_frames(4)
	check(MapCam.now == MapCam.MA and main.player.character.tall != null and view.cards._of[main.player].tall, "on another map too")


## Of a friend on another machine only what is in his hand is told, not his skill.
func _check_told(ally: Player) -> void:
	var was: String = ally.class_id()
	var held: bool = ally.held_from_state
	ally.held_from_state = true
	for row: Array in [["archer", RigData.Anim.BOW, &"potion_healing", Skills.impact_tick(Skills.FAN_SHOT)], ["archer", RigData.Anim.BOW, &"bow", Player.impact_tick_of(&"bow", RigData.Anim.BOW)],
			["cleric", RigData.Anim.MAGIC, &"potion_healing", Skills.impact_tick(&"heal")], ["miner", RigData.Anim.MAGIC, &"potion_healing", -1]]:
		var cls: String = row[0]
		var anim: int = row[1]
		var hand: StringName = row[2]
		var lands: int = row[3]
		ally.character.class_id = cls
		ally.action_anim = anim
		ally._shown_item = hand
		ally.told_drinks = cls == "miner"
		check_eq(ally._seen_to_land(), lands, "%s with %s in hand, action %d: when it is seen to land" % [cls, hand, anim])
	check(ally.sips(), "he is told to drink")
	ally.told_drinks = false
	for cls: String in Config.CLASSES:  # whichever it is, once what it does is told (a tick off, as that may be): on its own tick; till then none that lands sooner is taken for it
		ally.character.class_id = cls
		for id: StringName in Skills.of_class(cls):
			var at: int = Skills.impact_tick(id)
			ally.action_anim = Skills.anim(id)
			for hand: StringName in [Config.CLASS_WEAPONS[cls], &"torch"] as Array[StringName]:
				ally._shown_item = hand
				check(ally._seen_to_land() >= at or hand != &"torch", "%s's %s, not told yet, with %s: no sooner than it does" % [cls, id, hand])
				ally.shown_casts = true
				for off: int in [-1, 0, 1]:
					ally.shown_land = at + off
					check_eq(ally._seen_to_land(), at, "%s's %s, told, with %s" % [cls, id, hand])
				ally.shown_casts = false
	ally.character.class_id = "miner"
	ally.action_anim = RigData.Anim.MAGIC
	ally._shown_item = &"potion_healing"
	ally.character.class_id = "cleric"
	check(not ally.sips(), "a cleric's is a prayer, with the bottle in the hand all along")
	for row: Array in [[&"sword", &"potion_healing", true], [&"potion_healing", &"potion_healing", true], [&"potion_healing", &"potion_healing", false], [&"holy_light", &"holy_light", false]]:
		var at_rest: StringName = row[0]
		var meanwhile: StringName = row[1]
		var drinks: bool = row[2]
		ally.told_drinks = false
		ally.state_held = at_rest
		ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false)
		for tick: int in 12:
			ally.state_held = at_rest if tick < 2 else meanwhile  # what is held is told of a state late (Player.SHOWN_LATE_TICKS)
			ally.told_drinks = drinks
			ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false, false, RigData.Anim.MAGIC, tick)
		check_eq(ally.sips(), drinks, "a cleric with %s in the hand at rest and %s meanwhile, told to drink %s" % [at_rest, meanwhile, drinks])
	ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false)
	check(not ally.sips(), "at rest again: no")
	_check_his_weapon(ally)
	ally.action_anim = RigData.Anim.MAGIC
	ally.held_from_state = false
	ally.action_item = &"potion_healing"
	check(ally.sips() and ally._seen_to_land() == -1, "but not to himself: he drinks, and strikes nothing")
	ally.action_anim = -1
	ally.action_item = &""
	ally._shown_item = &""
	ally.told_drinks = false
	ally.state_held = &""
	ally.held_from_state = held
	ally.character.class_id = was


## With another thing in his slot a friend's skill was cast with that, or with bare hands: the weapon of his class is in them, as he sees it himself.
func _check_his_weapon(ally: Player) -> void:
	for row: Array in [["miner", RigData.Anim.PICKAXE, &"torch", &"pickaxe"], ["archer", RigData.Anim.BOW, &"torch", &"bow"], ["archer", RigData.Anim.BOW, &"", &"bow"],
			["cleric", RigData.Anim.MAGIC, &"axe", &"holy_light"], ["paladin", RigData.Anim.MAGIC, &"torch", &"sword"], ["paladin", RigData.Anim.SWORD, &"potion_healing", &"sword"],
			["paladin", RigData.Anim.MAGIC, &"holy_water", &"holy_water"], ["cleric", RigData.Anim.MAGIC, &"dust_earth", &"dust_earth"], ["miner", RigData.Anim.AXE, &"axe", &"axe"],
			["archer", RigData.Anim.PICKAXE, &"pickaxe", &"pickaxe"], ["archer", RigData.Anim.HOE, &"hoe", &"hoe"], ["herbalist", RigData.Anim.THROW, &"potion_healing", &"potion_healing"],
			["miner", RigData.Anim.MAGIC, &"potion_healing", &"potion_healing"], ["archer", RigData.Anim.BOW, &"bow", &"bow"], ["miner", -1, &"torch", &"torch"]]:
		ally.character.class_id = row[0]
		var anim: int = row[1]
		var hand: StringName = row[2]
		ally._his_weapon = &""
		ally.state_held = hand
		ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false)
		for tick: int in 4:
			ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false, false, anim, tick)
		check_eq(ally.wielded_id(), row[3], "a friend, %s, with '%s' in his slot, action %d" % [row[0], hand, anim])
	ally.character.class_id = "archer"
	for hand: StringName in [&"bow_t1", &"torch"] as Array[StringName]:
		ally.state_held = hand
		ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false)
	ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false, false, RigData.Anim.BOW, 1)
	check_eq(ally.wielded_id(), &"bow_t1", "the one of iron, if he had that last")
	ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false)
	ally.character.class_id = "cleric"
	for tick: int in 4:
		ally.state_held = &"potion_healing" if tick > 1 else &"torch"
		ally.told_drinks = true
		ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false, false, RigData.Anim.MAGIC, tick)
	check_eq(ally.wielded_id(), &"potion_healing", "the bottle he drinks from by its key")
	ally.held_from_state = false
	ally.action_item = &"axe"
	check_eq(ally.wielded_id(), &"axe", "of himself he knows")
	ally.held_from_state = true
	ally.action_item = &""
	ally.show_state(ally.sim_position, RigData.Dir.SOUTH, false)
	ally.character.class_id = "cleric"


## With a bottle drawn in his hand there is none beside it. What he eats is drawn in no hand: he stands, and has it at his mouth, as fine as he is; from behind it
## is not seen. A friend's the same, by what is told of him.
func _check_drinks(p: Player, view: View3D) -> void:
	var cls: String = p.class_id()
	var held: bool = p.held_from_state
	p.held_from_state = p != view.main.player
	p.character.class_id = "miner"
	var known: Dictionary[String, TallSheet] = TallSheet._known
	for with: TallSheet in [whole(), doing()] as Array[TallSheet]:
		TallSheet._known = {"miner": with}
		p.character.be_tall(false)
		p.character.be_tall(true)
		p.action_anim = Config.DRINK_ANIM
		p.action_tick = 4
		for item: StringName in [&"potion_healing", &"roast_meat", &"meat"] as Array[StringName]:
			p.action_item = item if not p.held_from_state else &""  # of a friend that is not told
			p._shown_item = item if p.held_from_state else &""
			p.told_drinks = p.held_from_state
			p._sync_view()
			check(p.empty_handed() and not TallSheet.KINDS.has(p.character.wields), "%s: his weapon is out of his hands (%s)" % [item, p.character.wields])
			var bottle: bool = item == &"potion_healing" and with.moves.has(TallActs.DRINK)
			for side: int in 8:
				var label: String = "%s, %s, looking %s, a friend %s" % [item, "with a bottle drawn" if with.moves.has(TallActs.DRINK) else "with none", Aim.SECTOR_NAMES[side], p.held_from_state]
				p.character.side = side
				p.character.tall.show_now()
				check_eq(p.character.tall.seen_move(), TallActs.DRINK if bottle else TallSheet.IDLE, label + ": what he is seen to do")
				view.takes.drinks([p] as Array[Player])
				var behind: bool = side in [Aim.Sector.NORTH_WEST, Aim.Sector.NORTH, Aim.Sector.NORTH_EAST]
				if not check_eq(view.takes._drinks.size(), 0 if bottle or behind else 1, label + ": one of it, where it is seen") or bottle or behind:
					continue
				var pic: Sprite3D = view.takes._drinks.values()[0]
				check(is_equal_approx(pic.pixel_size, Ground3D.PX * TallSheet.DOT) and pic.rotation.z == 0.0, label + ": dot for dot as he is, and straight")
				var from: Vector2 = p.character.tall.to_mouth(0.0)
				var to: Vector2 = p.character.tall.to_mouth(1.0)
				check(to.y < from.y and -to.y > with.top * 0.6 * TallSheet.DOT and -to.y < with.top * 0.8 * TallSheet.DOT, "%s: up to his mouth (%s, %s)" % [label, from, to])
				check(signf(snappedf(to.x, 0.01)) == signf(snappedf(cos(side * PI / 4.0), 0.01)), "%s: on the side he looks to (%s)" % [label, to])
		p.action_tick = Potions.impact_tick(Config.DRINK_ANIM)
		view.takes.drinks([p] as Array[Player])
		check(view.takes._drinks.is_empty(), "till it works")
	p.action_item = &"pickaxe"
	p._shown_item = &"pickaxe"
	for row: Array in [[RigData.Anim.THROW, true], [RigData.Anim.SWORD, false], [RigData.Anim.MAGIC, false], [-1, false]]:
		p.action_anim = row[0]
		check_eq(p.empty_handed(), row[1], "action %d: whether his hands are without it" % p.action_anim)
	TallSheet._known = known
	p.character.class_id = cls
	p.held_from_state = held
	p.action_anim = -1
	p.action_tick = 0
	p.action_item = &""
	p._shown_item = &""
	p.told_drinks = false
	p.character.be_tall(false)
	p._sync_view()


## A dot of his is a dot of the picture's, and lies on one: in a picture of `odd` rows too.
func _check_dots(cards: Cards3D, c: Cards3D.Card, odd: bool) -> void:
	var was: Vector2 = cards.dots
	var lens: Vector2 = cards.lens
	if odd:
		cards.dots += Vector2.ONE
		cards.lens *= cards.dots / was
	cards._lay(c, c.at, Rect2(-Vector2(Cards3D.SMALL_FOOT), Vector2(Cards3D.SMALL)), c.src)
	var look: MapCam = MapCam.now
	var foot: Vector3 = cards._foot(c, c.at)
	foot = cards._on_dot(foot, Vector2.ONE * cards._deep(foot) / cards.lens)
	var to: Vector3 = foot - cards.eye
	var a: Vector2 = cards.dots / 2.0 + Vector2(to.dot(look.turned(Vector3.RIGHT)), -to.dot(look.turned(Vector3(0.0, cos(look.angle), -sin(look.angle))))) * cards.lens / c.as_far
	var dot: Vector2 = Vector2(c.mesh.scale.x / Cards3D.TALL.x, c.mesh.scale.y * cos(look.angle) / Cards3D.TALL.y) * cards.lens / c.as_far
	check(a.distance_to(a.round()) < 0.02 and dot.distance_to(Vector2.ONE) < 0.0002, "%s, odd %s: his feet are on a dot (%s), and one of his is one (%s)" % [c.at, odd, a, dot])
	cards.dots = was
	cards.lens = lens
