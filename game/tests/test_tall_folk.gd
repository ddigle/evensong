extends "res://tests/test_tall.gd"
## ● R124: the foes, the village and the merchant by figures of their own in the turned look (TallFoe, TallFolk), and the cells they are drawn in (Cards3D.MIDDLE).
## The repository has none of their pictures: they go by a sheet of plain colours, as in test_tall.

const FOE: String = "foe_knife"
const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")


func run() -> Array[String]:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = none()
	for kind: StringName in Config.HERETIC_KINDS:  # these names are asked for by themselves
		for which: String in ["", "_elite", "_a", "_b", "_elite_a", "_elite_b"] as Array[String]:
			TallSheet._known["foe_%s%s" % [kind, which]] = null
	_check_form()
	var kind_was: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	MapCam.asked = true
	MapCam.use(MapCam.MA)
	_check_foe()
	_check_room()
	_check_effects()
	_check_two()
	_check_folk()
	_check_faces()
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
	await _check_cells()
	Village.new_kind = kind_was
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
	TallSheet._known = kept
	return failures


static func _made(of: Dictionary, middle: bool = true) -> TallSheet:
	var img: Image = Image.create_empty(PIC.x, PIC.y * 250, false, Image.FORMAT_RGBA8)
	img.fill(Color.DARK_RED)
	return TallSheet.made(ImageTexture.create_from_image(img), of, "test", middle)


## A foe with all he may have: he lifts his arm in one frame, strikes in the next and has one more; he falls in one row for every way.
static func foe() -> Dictionary:
	var of: Dictionary = said({"idle": [1, 24.0, 0.0], "walk": [8, 0.0, 144.0], "attack": [3, 0.0, 0.0], "hurt": [2, 0.0, 0.0], "death": [5, 0.0, 0.0]})
	of["anims"]["attack"]["lands"] = 1.0
	var falls: Array = of["anims"]["death"]["cells"]["body"]
	of["anims"]["death"]["cells"]["body"] = falls.slice(0, 5)
	return of


static func _with(of: Dictionary, layer: String) -> Dictionary:
	var layers: Array = of["layers"]
	layers.append(layer)
	for m: String in of["anims"]:
		of["anims"][m]["cells"][layer] = of["anims"][m]["cells"]["body"]
	return of


## Who lies there has the dark under all that is seen of him, and not at the feet he stood on.
func _check_lies(t: TallView, far: float, when: String) -> void:
	check(is_equal_approx(t.lies(), far), "%s: so far over he lies (%.2f)" % [when, t.lies()])
	if far < 1.0:
		check(t.deep() == 0.0 and t.feet().z == 0.0 and t.feet().y < 15.0, "%s: the dark is at his feet (%s, %.1f)" % [when, t.feet(), t.deep()])
		return
	var b: Sprite2D = t.body()
	var seen: Rect2 = t.transform * b.transform * b.get_rect()
	var dark: Vector3 = t.feet()
	check(seen.size.y > 4.0 and seen.end.y <= 0.5, "%s: setup: he is drawn from his foot's row up (%s)" % [when, seen])
	var row: float = -dark.z * MapCam.now.sine  # as it is seen: the ground goes back by more than it goes up in the picture
	check(absf(dark.x - seen.get_center().x) < 0.01 and row < seen.get_center().y + seen.size.y * 0.3 and row > seen.position.y + seen.size.y * 0.3,
		"%s: the dark has its middle under him (%s, %s)" % [when, dark, seen])
	check(dark.y > seen.size.x * 0.7 and t.deep() * MapCam.now.sine > seen.size.y * 0.7, "%s: and is as large (%s, %.1f)" % [when, dark, t.deep()])


func _check_form() -> void:
	var s: TallSheet = _made(foe())
	if not check(s != null, "a foe's is taken"):
		return
	var falls: TallSheet.Move = s.moves[&"death"]
	check_eq(range(8).map(func(side: int) -> int: return s.row_in(falls, side)), [0, 0, 0, 0, 0, 0, 0, 0], "one row whichever way he falls")
	check(s.mirrors(falls, Aim.Sector.WEST) and not s.mirrors(falls, Aim.Sector.EAST), "mirrored for the left")
	check_eq([s.reach(&"attack"), s.reach(&"stun")], [float(HIGH), s.top], "how high his arm goes, or he stands")
	var wide: Dictionary = foe()
	wide["foot"] = [200.5, 300.0]
	check(_made(wide, false) != null and _made(wide) == null, "what goes into a player's cell and not into his: it is none")
	for m: String in ["stun", "charge", "talk", "work", "pray"]:
		var bad: Dictionary = said({"idle": [1, 24.0, 0.0], m: [2, 0.0, 0.0]})
		check(_made(bad) == null, "%s goes on and on, and must say how fast" % m)
	var one: Dictionary = said({"idle": [1, 24.0, 0.0]})
	var cells: Array = one["anims"]["idle"]["cells"]["body"]
	one["anims"]["idle"]["cells"]["body"] = cells.slice(0, 1)
	check(_made(one) == null, "one row to stand in: it is none")
	var both: Dictionary = said({"idle": [1, 24.0, 0.0], "work": [2, 12.0, 0.0]}, 8)
	var works: Array = both["anims"]["work"]["cells"]["body"]
	both["anims"]["work"]["cells"]["body"] = works.slice(0, 4)
	var two: TallSheet = _made(both)
	if check(two != null, "a figure whose sides are not alike may do its work in two rows"):
		var work: TallSheet.Move = two.moves[&"work"]
		check_eq(range(8).map(func(side: int) -> int: return two.row_in(work, side)), [0, 0, 0, 1, 1, 1, 0, 0], "one for each half of the picture")
		check(not two.mirrors(work, Aim.Sector.SOUTH_WEST), "and neither is mirrored")
		two.feet[two.row_in(two.moves[&"idle"], Aim.Sector.SOUTH_WEST)] = Vector3(8.0, 20.0, 0.0)
		var v: TallView = add_node(TallFolk.new(two)) as TallView
		v.put(work, 0, Aim.Sector.SOUTH_WEST, TallSheet.NONE, Vector2.ZERO)
		check_eq(v.feet(), Vector3(8.0, 20.0, 0.0) * TallSheet.DOT, "the dark under him is that of how he stands there, whatever rows his work has")
		v.queue_free()


func _sim(kind: StringName) -> HereticSim:
	var h: HereticSim = HereticSim.new()
	h.id = 7
	h.kind = kind
	h.hp = h.max_hp()
	h.pos = Vector2(400, 400)
	h.facing = RigData.Dir.EAST
	return h


## The frame of `move` that is seen; -1: another one's.
static func _frame(v: Heretic, move: StringName) -> int:
	var m: TallSheet.Move = v.tall.sheet.moves[move]
	var all: Array = m.src[TallSheet.BODY]
	var i: int = all.find(v.tall.body().region_rect)
	return i % m.frames if i >= 0 else -1


## Where a foe lies who fell by a wall: his picture goes off it, no farther than it must and never a tile, and in the rules he lies where he fell.
func _check_room() -> void:
	for rows: int in [1, 8] as Array[int]:
		var of: Dictionary = foe()
		var death: Dictionary = of["anims"]["death"]
		if rows == 8:  # as the sheets have it: another picture for every way he looks
			of = said({"idle": [1, 24.0, 0.0], "walk": [8, 0.0, 144.0], "attack": [3, 0.0, 0.0], "hurt": [2, 0.0, 0.0], "death": [5, 0.0, 0.0]}, 8)
			of["anims"]["attack"]["lands"] = 1.0
			death = of["anims"]["death"]
		var cells: Array = death["cells"]["body"]
		for row: int in rows:
			var was: Array = cells[row * 5 + 4]
			cells[row * 5 + 4] = [was[0], was[1], 31.0, 30.0, FOOT.x + _lies_at(row).x, FOOT.y + _lies_at(row).y]
		TallSheet._known[FOE] = _made(of)
		_check_rooms()
	var shut: WorldData = WorldData.new(Vector2i(30, 20))
	shut.layers[WorldData.Layer.WALL].fill(Walls.pack(Walls.KIND_ROCK, 0))
	for y: int in [10, 11] as Array[int]:
		shut.set_value(WorldData.Layer.WALL, Vector2i(10, y), 0)
	var hole: Vector2 = Vector2(168, 186)
	var still: Vector2 = Fall.room(shut, hole, Vector2(1, 0), PackedVector2Array([Vector2(-16, 0), Vector2(16, 0)]))
	check(Movement.can_stand(shut, hole) and still == Vector2(1, 0), "no room anywhere: he lies where the blow took him (%s)" % still)
	TallSheet._known[FOE] = null


## The top left of the 31 x 30 dots that are seen of who lies there, in the sheet's row `row`, from his feet (dots).
static func _lies_at(row: int) -> Vector2:
	return Vector2(-70.0 if row % 2 == 0 else 39.0, -20.0 - 6.0 * (row % 3))


func _check_rooms() -> void:
	var rooms: Dictionary[String, Array] = {"nothing": [], "a wall behind": [Rect2i(0, 0, 30, 10)], "a wall before": [Rect2i(0, 11, 30, 9)], "one to the west": [Rect2i(0, 0, 10, 20)],
		"one to the east": [Rect2i(11, 0, 10, 20)], "a corner": [Rect2i(0, 0, 30, 10), Rect2i(0, 0, 10, 20)], "the other corner": [Rect2i(0, 11, 30, 9), Rect2i(11, 0, 10, 20)]}
	var moved: int = 0
	var slid: int = 0
	for what: String in rooms:
		var d: WorldData = WorldData.new(Vector2i(30, 20))
		for r: Rect2i in rooms[what]:
			for y: int in range(r.position.y, r.end.y):
				for x: int in range(r.position.x, r.end.x):
					d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_ROCK, 0))
		var at: Vector2 = Vector2(168, 173)
		while not Movement.can_stand(d, at) and at.y < 200.0:
			at.y += 1.0
		for facing: int in 4:
			for how: String in ["of poison", "struck", "raised, and of poison", "burst"]:
				var v: Heretic = add_node(Heretic.new()) as Heretic
				v.data = d
				var h: HereticSim = _sim(HereticSim.KNIFE if how != "burst" else HereticSim.BLOATED)
				if how == "burst":
					TallSheet._known["foe_bloated"] = TallSheet._known[FOE]
				h.pos = at
				h.facing = facing
				h.hurt_by = 0
				v.be_tall(true)
				v.show_sim(h)
				if how == "raised, and of poison":
					_fell(v, h, 5)
					h.state = HereticSim.State.CHASE
					h.state_ticks = 0
					h.hp = h.max_hp()
					v.show_sim(h)
					h.hurt_by = 0
				_fell(v, h, 5 if how == "struck" else 0)
				var gone: Vector2 = v._falls
				var blow: Vector2 = Fall.reach(d, at, Fall.struck(at, 5, h.hurt_from, facing, h.hurt_how), h.hurt_how) if how == "struck" else Vector2.ZERO
				var here: int = _on_walls(d, at + blow, v.tall)
				var name_: String = "%s, facing %d, %s" % [what, facing, how]
				if how == "burst":
					check_eq(gone, Vector2.ZERO, "%s: it stays" % name_)
				else:
					check(_on_walls(d, at + gone, v.tall) == 0 or gone.length() > Config.TILE - Fall.ROOM_STEP - 0.01, "%s: all of him is on the ground (%s from %s, %d of him)" % [name_, gone, at, here])
					check(gone.length() < Config.TILE and v.position == (at + gone).round() and h.pos == at and Movement.can_stand(d, at + gone), "%s: where he could stand, and only his picture (%s)" % [name_, gone])
					for back: float in [0.25, 0.5, 0.75] as Array[float]:  # less of it is not enough
						var less: Vector2 = blow.lerp(gone, back)
						check(gone.distance_to(blow) < Fall.ROOM_STEP * 2.0 or _on_walls(d, at + less, v.tall) > 0 or not Movement.can_stand(d, at + less) or (gone - blow).length() * (1.0 - back) < Fall.ROOM_STEP * 2.0,
							"%s: %s is enough, he goes %s" % [name_, less, gone])
					check(here > 0 or gone == blow, "%s: nothing under him, no farther than the blow takes him (%s)" % [name_, gone])
				moved += int(gone != blow)
				slid += int(blow.length() > 1.0)
				v.show_sim(h)
				check_eq(v._falls, gone, "%s: once" % name_)
				v.get_parent().remove_child(v)
				v.free()
	TallSheet._known["foe_bloated"] = null
	check(moved > 20 and slid > 12, "setup: many of them lay on a wall (%d), and blows took many along (%d)" % [moved, slid])


## He dies of who has the id `by` (0: nobody's blow), and lies there.
static func _fell(v: Heretic, h: HereticSim, by: int) -> void:
	if by == 0:
		h.poison_ticks = 60
		h.hp = 1
		v.show_sim(h)
	h.hp = 0
	h.hurt_by = by
	h.hurt_from = h.pos + Vector2(-20.0, -6.0)
	h.state = HereticSim.State.DEAD
	for t: int in Config.HITSTOP_TICKS + Fall.TICKS + 1:
		h.state_ticks = t
		v.show_sim(h)
	h.state_ticks = HereticSim.death_ticks() + 2
	v.show_sim(h)


## How many points of what the test's figure shows of itself on the ground are over a wall. (Its upper edge is as high over the ground as it is thick; his outline counts
## for nothing, he is looked at by every SIEVEth dot.)
static func _on_walls(d: WorldData, at: Vector2, t: TallView) -> int:
	var m: TallSheet.Move = t.sheet.moves[&"death"]
	var all: Array = m.src[TallSheet.BODY]
	var from: Vector2 = _lies_at(all.find(t.body().region_rect) / m.frames)
	var n: int = 0
	for x: float in [4.0, 9.0, 16.0, 22.0, 27.0] as Array[float]:
		for y: float in [TallView.THICK + 3.0, 26.0] as Array[float]:
			var on: Vector2 = Vector2((from.x + x) * (-1.0 if t.mirrored() else 1.0), (from.y + y) / MapCam.now.sine)
			n += int(Movement.is_blocked(d, Vector2i(((at + on.rotated(-MapCam.now.yaw) * TallSheet.DOT) / Config.TILE).floor())))
	return n


func _check_foe() -> void:
	var s: TallSheet = _made(foe())
	var v: Heretic = add_node(Heretic.new()) as Heretic
	var h: HereticSim = _sim(HereticSim.KNIFE)
	v.show_sim(h)
	check(TallView.sheet_of(v) == null, "no sheet: his small body")
	TallSheet._known[FOE] = s
	check(TallView.sheet_of(v) == s, "one: it shows him")
	var small: int = v.bar_y()
	v.be_tall(true)
	v.show_sim(h)
	check(v.tall != null and not v.rig.visible and FootShade3D.body_of(v) == v.tall.body(), "in the small one's place")
	check(v.bar_y() == -ceili(HIGH * TallSheet.DOT) - Heretic.BAR_SIZE.y - 1, "his bar is over this one's head (%d)" % v.bar_y())
	h.state = HereticSim.State.ATTACK
	var seen: Array[int] = []
	for t: int in h.attack_len():
		h.state_ticks = t
		v.show_sim(h)
		seen.append(_frame(v, &"attack"))
	var tel: int = h.telegraph()
	check(seen.slice(0, tel).all(func(f: int) -> bool: return f == 0) and seen[tel] == 1 and seen[-1] == 2, "his arm is up till the tick the blow lands on, %d (%s)" % [tel, seen])
	h.flash_ticks = 4
	h.hp -= 1  # or a shield took it, and that flashes
	h.state = HereticSim.State.HURT
	h.state_ticks = 0
	v.show_sim(h)
	check(v.tall.modulate == Player.HIT_FLASH and _frame(v, &"hurt") == 0, "struck, he flashes")
	h.flash_ticks = 0
	h.state_ticks = HereticSim.hurt_ticks() - 1
	v.show_sim(h)
	check(v.tall.modulate == Color.WHITE and _frame(v, &"hurt") == 1, "and no longer")
	h.state = HereticSim.State.DEAD
	for row: Vector2i in [Vector2i(0, 0), Vector2i(HereticSim.death_ticks() - 1, 4), Vector2i(HereticSim.death_ticks() + 60, 4)] as Array[Vector2i]:
		h.state_ticks = row.x
		v.show_sim(h)
		check(_frame(v, &"death") == row.y and v.tall.rotation == 0.0, "dead for %d ticks: he lies as his picture has it" % h.state_ticks)
		_check_lies(v.tall, 0.0 if row.x == 0 else 1.0, "dead for %d ticks" % row.x)
	h.state = HereticSim.State.CHASE
	h.state_ticks = 0
	h.walking = true
	var steps: Dictionary[int, bool] = {}
	for i: int in 60:
		h.pos.x += 0.7
		v.show_sim(h)
		steps[_frame(v, &"walk")] = true
	check(steps.size() == 8 and not steps.has(-1), "he goes by the way, all of his steps (%s)" % [steps.keys()])
	_check_lies(v.tall, 0.0, "up again")
	# What there is to know of him is not lost: an elite's colours, his load.
	h.elite = true
	v.show_sim(h)
	check(TallView.sheet_of(v) == null, "an elite with no picture of his own: the small one, which has his colours")
	TallSheet._known[FOE + "_elite"] = _made(foe())
	check(TallView.sheet_of(v) == TallSheet._known[FOE + "_elite"], "with one: that")
	h.elite = false
	h.laden = true
	v.show_sim(h)
	check(TallView.sheet_of(v) == null, "one with a load his sheet has no picture of: the small one")
	TallSheet._known[FOE] = _made(_with(foe(), "back:load"))
	check(TallView.sheet_of(v) != null, "and with one, that")
	v.be_tall(false)
	v.be_tall(true)
	v.show_sim(h)
	check(v.tall.parts[&"back:load"].visible, "his load is seen")
	h.state = HereticSim.State.DEAD
	v.show_sim(h)
	check(not v.tall.parts[&"back:load"].visible, "and is not on the dead, as on the small one")
	var steps_without: Dictionary = _with(foe(), "back:load")
	var its: Dictionary = steps_without["anims"]["walk"]["cells"]
	its.erase("back:load")
	TallSheet._known[FOE] = _made(steps_without)
	check(TallView.sheet_of(v) == null, "one whose load would be gone as he runs off with it: the small one, dead too")
	var early: Dictionary = foe()
	early["anims"]["attack"]["lands"] = 0.0
	TallSheet._known[FOE] = _made(early)
	h.laden = false
	var bare_one: Heretic = add_node(Heretic.new()) as Heretic
	h.state = HereticSim.State.CHASE
	bare_one.show_sim(h)
	check(TallView.sheet_of(bare_one) == null, "one that strikes in its first frame has no arm to lift")
	TallSheet._known[FOE] = _made(foe())
	h.state = HereticSim.State.ATTACK
	h.state_ticks = h.telegraph()
	bare_one.show_sim(h)
	bare_one.be_tall(true)
	check(_frame(bare_one, &"attack") == 1, "who comes into the picture in the middle of a blow is seen in it at once")
	bare_one.queue_free()
	var armless: Dictionary = foe()
	var anims: Dictionary = armless["anims"]
	anims.erase("attack")
	TallSheet._known[FOE] = _made(armless)
	check(TallSheet._known[FOE] != null and TallView.sheet_of(v) == null, "one that does not show his arm go up: nobody could tell his blow")
	h.state = HereticSim.State.HURT
	h.state_ticks = 0
	v.show_sim(h)
	v.be_tall(false)
	check(v.rig.visible and v.tall == null and v.bar_y() == small, "and the small one again")
	var back: Array = [v.body.texture, v.body.region_rect, v.body.position, v.glow.visible]
	v.show_sim(h)
	check(v.body.texture == HereticArt.texture(HereticArt.file_of(HereticArt.anim_row(h.kind, "hurt"), false)) and back == [v.body.texture, v.body.region_rect, v.body.position, v.glow.visible],
		"as he is now, and not as he was when he took the other (%s)" % [back])
	v.queue_free()
	_check_kinds()


## A priest's shield and heal on him are drawn dot for dot where he has his own figure, in the small body's place and as large as they say they are.
func _check_effects() -> void:
	TallSheet._known[FOE] = _made(foe())
	var v: Heretic = add_node(Heretic.new()) as Heretic
	var h: HereticSim = _sim(HereticSim.KNIFE)
	h.shield = 5
	h.shield_ticks = 100
	h.heal_ticks = 100
	for own: bool in [false, true, false] as Array[bool]:
		v.be_tall(own)
		v.show_sim(h)
		for fx: String in HereticArt.FX_FINE:
			var n: Node2D = v.shield_fx if fx == "shield" else v.heal_fx
			var lit: Sprite2D = n.get_node(^"Glow") as Sprite2D
			check(n.visible and lit.visible and (n.get_node(^"Base") as Sprite2D).visible == not own, "%s, his own figure %s: it shows" % [fx, own])
			check((lit.texture == HereticArt.fine_fx(fx)) == own and is_equal_approx(lit.scale.x, TallSheet.DOT if own else 1.0), "%s: by his dots (%s)" % [fx, lit.scale])
			check_eq(n.position, Vector2(0.0, -Heretic.FX_LIFT_PX), "%s: about his middle" % fx)
	for fx: String in HereticArt.FX_FINE:
		var tex: Texture2D = HereticArt.fine_fx(fx)
		check_eq(tex.get_width(), HereticArt.FX_FINE[fx] * tex.get_height(), "%s: as many frames as are shown" % fx)
		var seen: Dictionary[Rect2i, bool] = {}
		for t: int in HereticArt.FX_FINE[fx] * HereticArt.FX_FRAME_TICKS + 5:
			seen[HereticArt.fine_rect(fx, t)] = true
		check(seen.size() == HereticArt.FX_FINE[fx] and seen.keys().all(func(r: Rect2i) -> bool: return Rect2i(Vector2i.ZERO, tex.get_size()).encloses(r)), "%s: each of them in its turn" % fx)
	TallSheet._known[FOE] = null


## ● R131: two figures of a kind, mixed in one pack by their ids alone.
func _check_two() -> void:
	for by: int in [1, 2] as Array[int]:  # a pack comes up with one id after another, or in turn with others of another kind
		for first: int in range(1, 41):
			var faces: Array = range(4).map(func(i: int) -> int: return TallFoe.face_of(first + i * by))
			check(faces.count(0) == 2 and faces.count(1) == 2, "four from %d on, %d apart: two and two (%s)" % [first, by, faces])
	check(TallFoe.face_of(0xFFFFFFFF) in [0, 1], "the last id there can be")
	var ones: Array[Heretic] = [_one(4), _one(6)]
	check(TallFoe.face_of(4) == 0 and TallFoe.face_of(6) == 1 and TallView.sheet_of(ones[0]) == null and TallView.sheet_of(ones[1]) == null, "no sheet: small bodies")
	var a: TallSheet = _made(foe())
	var b: TallSheet = _made(foe())
	var plain: TallSheet = _made(foe())
	TallSheet._known[FOE + "_b"] = b
	check(TallView.sheet_of(ones[0]) == b and TallView.sheet_of(ones[1]) == b, "one of the two: it shows them all")
	TallSheet._known[FOE] = plain
	check(TallView.sheet_of(ones[0]) == plain and TallView.sheet_of(ones[1]) == b, "the one of no face for who has not his own")
	TallSheet._known[FOE + "_a"] = a
	check(TallView.sheet_of(ones[0]) == a and TallView.sheet_of(ones[1]) == b, "both: each his own")
	var early: Dictionary = foe()
	early["anims"]["attack"]["lands"] = 0.0
	TallSheet._known[FOE + "_b"] = _made(early)
	TallSheet._known[FOE] = null
	check(TallView.sheet_of(ones[1]) == a, "his does not show his arm go up: the other's, which does")
	TallSheet._known[FOE + "_a"] = _made(_with(foe(), "back:load"))
	TallSheet._known[FOE + "_b"] = b
	check(TallView.sheet_of(ones[1]) == b, "with nothing on his back")
	ones[1]._sim.laden = true
	ones[1].show_sim(ones[1]._sim)
	check(TallView.sheet_of(ones[1]) == TallSheet._known[FOE + "_a"], "and with a load that his sheet has not: the other's, which has it")
	ones[0]._sim.elite = true
	ones[0].show_sim(ones[0]._sim)
	check(TallView.sheet_of(ones[0]) == null, "an elite is not shown by an ordinary one's")
	TallSheet._known[FOE + "_elite_b"] = plain
	check(TallView.sheet_of(ones[0]) == plain, "by an elite's of the other face")
	TallSheet._known[FOE + "_elite_a"] = b
	check(TallView.sheet_of(ones[0]) == b, "and by his own")
	for v: Heretic in ones:
		v.queue_free()
	for which: String in ["_a", "_b", "_elite_a", "_elite_b"] as Array[String]:
		TallSheet._known[FOE + which] = null
	for elite: bool in [false, true]:
		var all: Array[String] = TallFoe.names_of(HereticSim.HOUND, elite, 0)
		var kept: Array = all.map(func(who: String) -> TallSheet: return TallSheet._known[who])
		for who: String in all:
			TallSheet._known.erase(who)
		TallFoe.warm([HereticSim.HOUND])
		check(all.size() == 3 and all.all(func(who: String) -> bool: return TallSheet._known.has(who)), "all of them are read before the first comes (%s)" % [all])
		for i: int in all.size():
			TallSheet._known[all[i]] = kept[i]


## One with that id, seen.
func _one(id: int) -> Heretic:
	var h: HereticSim = _sim(HereticSim.KNIFE)
	h.id = id
	var v: Heretic = add_node(Heretic.new()) as Heretic
	v.show_sim(h)
	return v


## A root that comes up: as much of it as is over the ground, the top first, its foot where it will stand.
func _check_rising(v: Heretic, h: HereticSim) -> void:
	var line: float = v.tall.body().position.y + v.tall.body().region_rect.size.y
	var whole: Rect2 = v.tall.body().region_rect
	var at: Vector2 = v.tall.body().position
	var feet: Vector3 = v.tall.feet()
	for up: float in [0.0, 0.25, 0.7, 1.0] as Array[float]:
		v.risen = up
		v.show_sim(h)
		var b: Sprite2D = v.tall.body()
		check(b.visible == (up > 0.0), "%.2f of it: seen" % up)
		if b.visible:
			check(b.region_rect.position == whole.position and absf(b.region_rect.size.y - whole.size.y * up) <= 1.0, "%.2f of it, from the top (%s of %s)" % [up, b.region_rect, whole])
			check(is_equal_approx(b.position.y + b.region_rect.size.y, line) and b.position.x == at.x, "%.2f of it: down to the ground and no farther" % up)
		check(v.tall.feet() == feet, "its shade lies where it will stand")
	check(v.tall.body().region_rect == whole and v.tall.body().position == at, "up, it is as it was")


## Every kind, with what its blow is: seen to land when it does, and no error in whatever it does.
func _check_kinds() -> void:
	for kind: StringName in Config.HERETIC_KINDS:
		var sheet: String = "foe_%s" % HereticArt.LOOKS_AS.get(kind, kind)
		TallSheet._known[sheet] = _made(_with(foe(), "glow"))
		var h: HereticSim = _sim(kind)
		var v: Heretic = add_node(Heretic.new()) as Heretic
		v.show_sim(h)
		v.be_tall(true)
		v.show_sim(h)
		var aside: float = v.tall._aside
		var feet: Vector2 = v.position + MapCam.now.on_map(Vector2(aside, -v.tall.feet().z))
		check(feet.distance_to(h.pos) < 1.5 and (kind == HereticSim.ROOT or aside == 0.0), "a %s's feet are where the rules have them (%s)" % [kind, feet - h.pos])
		if kind == HereticSim.ROOT:
			_check_rising(v, h)
		h.state = HereticSim.State.ATTACK
		h.attack_dir = Vector2.RIGHT
		for t: int in ([0, h.telegraph() - 1, h.telegraph()] if kind != HereticSim.BLOATED else [0, h.telegraph() - 1]) as Array[int]:  # that is gone then
			h.state_ticks = t
			v.show_sim(h)
			check_eq(_frame(v, &"attack"), int(t >= h.telegraph() or kind == HereticSim.BLOATED and t > 0), "a %s's arm, %d ticks into a blow of %d" % [kind, t, h.telegraph()])
		check(v.tall.parts[&"glow"].visible, "what shines of him")
		var way: Vector2 = Embers3D.place(v)
		check(v.tall.left() == (way.x < 0.0), "a %s's coal is where he looks to (%s)" % [kind, way])
		h.state_ticks = h.telegraph() + 3
		v.show_sim(h)
		check(_frame(v, &"walk") >= 0 if h.charging() and kind == HereticSim.FLAGELLANT else _frame(v, &"attack") >= 1, "a %s after it" % kind)
		h.spent = true
		h.state = HereticSim.State.CHASE
		v.show_sim(h)
		check(not v.tall.parts[&"glow"].visible, "and does not when it is out")
		h.spent = false
		v.show_sim(h)
		check(v.tall.parts[&"glow"].visible, "and again")
		h.stun_ticks = 20
		v.show_sim(h)
		check(v.stun_stars.position.y < -HIGH * TallSheet.DOT, "the stars go over his own head")
		check(_frame(v, &"hurt") == 0, "a %s, stunned, is held as he was struck" % kind)
		h.stun_ticks = 0
		v.queue_free()
		_check_blows(kind)
		TallSheet._known[sheet] = null
	_check_own_ways()
	_check_let_go()


## What a tall foe shoots, spits or throws leaves his bow, his mouth or his hand, wherever the ground is turned to and wherever he looks, and comes onto the
## rules' line; one whose sheet does not say where, and a small body, let it go as before.
func _check_let_go() -> void:
	const MUZZLES: Array = [[90.5, 60.0], [66.5, 70.0], [64.5, 50.0], [80.5, 66.0], [82.5, 54.0]]
	var saying: Dictionary = foe()
	saying["anims"]["attack"]["muzzle"] = MUZZLES
	var data: WorldData = C.open_world(Vector2i(60, 60))
	for kind: StringName in [HereticSim.CROSSBOW, HereticSim.ROOT, HereticSim.FIREBOMB] as Array[StringName]:
		for says: bool in [true, false]:
			TallSheet._known["foe_%s" % kind] = _made(saying if says else foe())
			for way: Vector2 in [Vector2(1, -1), Vector2(-1, 1), Vector2(0, -1), Vector2(-1, 0)] as Array[Vector2]:
				_let_go(data, kind, way.normalized(), says)
		TallSheet._known["foe_%s" % kind] = null
	_check_star()


## The star over who aims (DeepWarn) is seen where he threatens from: on what shines there in the frame he is in, else at his muzzle; and square to the look.
func _check_star() -> void:
	const SHINES: Array = [0.0, 0.0, 10.0, 6.0, 70.0, 20.0]  # a small part near the head's right, in every frame
	var says: Dictionary = foe()
	says["anims"]["attack"]["muzzle"] = [[90.5, 60.0], [66.5, 70.0], [64.5, 50.0], [80.5, 66.0], [82.5, 54.0]]
	var shines: Dictionary = _with(says.duplicate(true), "glow")
	for m: String in shines["anims"]:
		var bodies: Array = shines["anims"][m]["cells"]["body"]
		shines["anims"][m]["cells"]["glow"] = bodies.map(func(_cell: Array) -> Array: return SHINES)
	var data: WorldData = C.open_world(Vector2i(60, 60))
	var cam: MapCam = MapCam.now
	for kind: StringName in [HereticSim.CROSSBOW, HereticSim.ROOT, HereticSim.FIREBOMB] as Array[StringName]:
		for of: Dictionary in [foe(), says, shines] as Array[Dictionary]:
			TallSheet._known["foe_%s" % kind] = _made(of)
			for way: Vector2 in [Vector2(1, -1), Vector2(-1, 1)] as Array[Vector2]:
				var a: Arena = K.kind_arena(data)
				var view: CombatView = add_node(CombatView.new()) as CombatView
				var here: Node2D = add_node(Node2D.new()) as Node2D
				view.setup(a, here)
				var h: HereticSim = a.spawn_heretic(Vector2(400, 400), kind)
				h.attack_at = h.pos + way * 60.0
				a._start_attack(h, way)
				h.state_ticks = 5
				view.sync()
				var v: Heretic = view.heretics[h.id]
				v.be_tall(true)
				view.sync()
				var due: Vector2 = v.tall.muzzle()
				if of == shines:
					due = (Vector2(70.0 + 5.0, 20.0 + 3.0) - FOOT) * TallSheet.DOT * Vector2(-1.0 if v.tall.left() else 1.0, 1.0)
				var there: Array[DeepSign] = DeepWarn.signs(a).filter(func(s: DeepSign) -> bool: return s.shape == DeepSign.Shape.FLASH)
				if check_eq(there.size(), 1, "a %s has one star" % kind):
					var at: Transform3D = DeepWarn.flash_lies(cam, there[0], Vector2.ONE)
					var from: Vector3 = (at.origin - Vector3(h.pos.x, 0.0, h.pos.y) * DeepWarn.PX) / DeepWarn.PX
					var right: Vector3 = cam.turned(Vector3.RIGHT)
					var seen: Vector2 = Vector2(from.dot(right), -from.dot(cam.back().cross(right)))
					if of.hash() != foe().hash():
						check(seen.distance_to(due) < 1.01, "a %s's star, looking to %d: at %s, not %s" % [kind, v.tall._side, due, seen])
					else:
						check(absf(seen.x) < 0.01 and seen.y < 0.0, "one whose sheet does not say has it over his middle (%s)" % seen)
					check(at.basis.y.normalized().is_equal_approx(cam.back()) and at.basis.x.normalized().is_equal_approx(right), "square to the look")
				view.clear()
				view.queue_free()
				here.queue_free()
		TallSheet._known["foe_%s" % kind] = null
	var flat: Transform3D = DeepWarn.flash_lies(MapCam.CAVE, DeepSign.flash(Vector2(16, 48), 32.0, 0.2), Vector2.ONE * 2.0)
	check(flat.is_equal_approx(Transform3D(Basis(Vector3(2, 0, 0), Vector3(0, 0, 1), Vector3(0, -2, 0)), Vector3(1, 2, 3.16))), "through every other camera upright, as it was")


func _let_go(data: WorldData, kind: StringName, way: Vector2, says: bool) -> void:
	var a: Arena = K.kind_arena(data)
	var view: CombatView = add_node(CombatView.new()) as CombatView
	var here: Node2D = add_node(Node2D.new()) as Node2D
	view.setup(a, here)
	var h: HereticSim = a.spawn_heretic(Vector2(400, 400), kind)
	var other: HereticSim = a.spawn_heretic(Vector2(410, 400), kind)  # as near as they come to each other
	for one: HereticSim in [h, other] as Array[HereticSim]:
		one.state = HereticSim.State.ATTACK
		one.attack_dir = way
	other.attack_dir = -way
	view.sync()
	var v: Heretic = view.heretics[h.id]
	v.be_tall(true)
	view.heretics[other.id].be_tall(true)
	view.sync()
	var stands: Vector2 = v.position + MapCam.now.on_map(v.rig.position * Vector2(1.0, Ground3D.per_px()))
	check(stands.distance_to(h.pos) < 1.5, "a %s is seen where the rules have it (%s)" % [kind, stands - h.pos])
	var s: TallSheet = v.tall.sheet
	var dark: Vector3 = v.tall.feet()
	if check(dark != FootShade3D.UNKNOWN, "its feet are known"):
		var idle: TallSheet.Move = s.moves[TallSheet.IDLE]
		var own: float = s.feet[s.row_in(idle, v.tall._side)].x * TallSheet.DOT * (-1.0 if s.mirrors(idle, v.tall._side) else 1.0)
		var lies: Vector2 = v.position + MapCam.now.on_map(Vector2(dark.x - own, -dark.z))
		check(lies.distance_to(h.pos) < 1.5, "and the dark under it is there too (%s)" % (lies - h.pos))
	var row: int = s.row_in(s.moves[&"attack"], v.tall._side)
	var muzzle: Vector2 = v.tall.muzzle()
	if says:
		var out: Vector2 = s.moves[&"attack"].muzzle[row] * TallSheet.DOT
		check(muzzle == Vector2(-out.x if v.tall.left() else out.x, out.y), "a %s's, looking to %d (%s)" % [kind, v.tall._side, muzzle])
	else:
		check(muzzle == Vector2.INF, "a sheet that does not say")
	var from: Vector2 = Combat.body_point(h.pos)
	var b: BossFight.Bolt = BossFight.Bolt.new()  # as a guest has it: nobody's
	b.id = 900
	b.pos = from
	b.origin = from
	b.dir = way
	var f: Arena.Flask = Arena.Flask.new()
	f.id = 900
	f.origin = from
	f.pos = from
	f.target = from + way * 90.0
	match kind:
		HereticSim.CROSSBOW:
			a.bolts.append(b)
		HereticSim.ROOT:
			a.spits.append(b)
		_:
			a.bombs.append(f)
	view.sync()
	var kv: HereticKindsView = view.kinds_view
	var node: Node2D = kv.bolts.get(900, kv.spits.get(900, kv.bombs.get(900, null)))
	var flies: Stuck3D = add_node(Stuck3D.new()) as Stuck3D
	flies.setup(data, Ground3D.new())
	var lift: Vector2 = Vector2(0, Config.SHOT_DRAW_LIFT_PX)
	var foot: Vector2 = MapCam.now.in_picture(from - h.pos) / Vector2(1.0, Ground3D.per_px())
	for gone: float in [0.0, 20.0, 40.0]:
		b.pos = from + way * gone
		f.pos = b.pos
		view.sync()
		var aside: Vector2 = view.aside_of_bomb(f) if kind == HereticSim.FIREBOMB else view.aside_of_bolt(b)
		var due: Vector2 = ((muzzle - foot) / Vector2(1.0, cos(MapCam.now.angle)) + lift) * (1.0 - gone / 40.0) if says else Vector2.ZERO
		check(aside.is_equal_approx(due), "a %s's, %d px on its way to %s: %s from its line, not %s" % [kind, gone, way, due, aside])
		for part: Node2D in node.get_children():
			if part is PointLight2D:
				continue
			var off: Vector2 = part.position + lift if kind != HereticSim.FIREBOMB else part.position - Vector2(CombatView.flask_offset(f.progress()) + Vector2i(8, 8))
			check(off.is_equal_approx(due.round()), "and all there is of it (%s, %s)" % [part.name, off])
		flies._see_flying(a, view)
		flies._lay()
		if says and gone == 0.0:
			var it: Vector2 = _from_feet(Ground3D.new(), h.pos, flies.flying[0].place.origin)
			check(it.distance_to(muzzle) < TallSheet.DOT, "a %s's is seen to leave it to a dot (%s, not %s)" % [kind, muzzle, it])
		if kind != HereticSim.ROOT:
			var high: float = Config.SHOT_DRAW_LIFT_PX if kind == HereticSim.CROSSBOW else CombatView.flask_lift(f.progress())
			var seen: Vector2 = MapCam.now.in_picture(flies.flying[0].at - b.pos) / Vector2(1.0, Ground3D.per_px()) - Vector2(0.0, flies.flying[0].high - high)
			check(seen.is_equal_approx(due), "nor is it drawn in dots elsewhere (%s)" % seen)
	v.be_tall(false)
	b.id = 901
	f.id = 901
	b.pos = from
	f.pos = from
	view.sync()
	check(view.aside_of_bolt(b) == Vector2.ZERO and view.aside_of_bomb(f) == Vector2.ZERO, "a small body's begins on its line")
	flies.queue_free()
	view.clear()
	view.queue_free()
	here.queue_free()


## An elite's blows, one after the other: each is seen to land on its own tick, and his arm is up before it.
func _check_blows(kind: StringName) -> void:
	var h: HereticSim = _sim(kind)
	h.elite = true
	if h.blows() < 2:
		return
	TallSheet._known["foe_%s_elite" % kind] = _made(foe())
	var v: Heretic = add_node(Heretic.new()) as Heretic
	v.show_sim(h)
	v.be_tall(true)
	h.state = HereticSim.State.ATTACK
	var gap: int = h.num_i("elite_gap")
	for i: int in h.blows():
		for t: int in [h.telegraph() - 1, h.telegraph()] as Array[int]:
			h.state_ticks = t + i * gap
			v.show_sim(h)
			if t == h.telegraph() or i == 0:
				check_eq(_frame(v, &"attack"), int(t == h.telegraph()), "an elite %s's blow %d, on tick %d" % [kind, i + 1, h.state_ticks])
	v.queue_free()
	TallSheet._known["foe_%s_elite" % kind] = null


## What only one kind does: a hound comes down from its leap, a bloated one swells once more as it is killed, a flagellant has a charge and a stun of his own.
func _check_own_ways() -> void:
	TallSheet._known["foe_hound"] = _made(foe())
	var h: HereticSim = _sim(HereticSim.HOUND)
	var v: Heretic = add_node(Heretic.new()) as Heretic
	v.show_sim(h)
	v.be_tall(true)
	h.state = HereticSim.State.CHASE
	h.lunged = true
	h.cooldown = h.cooldown_ticks()
	v.show_sim(h)
	check(h.rest_left() > 0 and _frame(v, &"attack") == 2, "a hound that has leapt comes down (%d)" % _frame(v, &"attack"))
	h.cooldown = 0
	v.show_sim(h)
	check(_frame(v, &"idle") == 0, "and stands")
	v.queue_free()
	TallSheet._known["foe_hound"] = null
	TallSheet._known["foe_bloated"] = _made(foe())
	h = _sim(HereticSim.BLOATED)
	v = add_node(Heretic.new()) as Heretic
	v.show_sim(h)
	v.be_tall(true)
	h.hp = 0
	h.state = HereticSim.State.DEAD
	var swells: Array[int] = []
	for left: int in range(h.num_i("death_swell"), 0, -1):
		h.burst_in = left
		v.show_sim(h)
		swells.append(_frame(v, &"attack"))
	check(swells[0] == 0 and swells[-1] == 1 and not swells.has(-1) and not swells.has(2), "a bloated one, killed, swells to its widest (%s)" % [swells])
	h.swelled = 0.6
	h.burst_in = h.num_i("death_swell")
	v.show_sim(h)
	check(_frame(v, &"attack") == 1, "killed half swollen it does not shrink first (%d)" % _frame(v, &"attack"))
	for far: float in [0.0, 1.0]:  # as wide from tick to tick: what tells that it will burst is that it trembles
		h.swelled = far
		var stood: Dictionary[float, bool] = {}
		for left: int in range(h.num_i("death_swell"), h.num_i("death_swell") - 8, -1):
			h.burst_in = left
			v.show_sim(h)
			stood[v.tall.body().position.x] = true
		check_eq(stood.size(), 2 if far > 0.0 else 1, "killed %.0f%% swollen: shaken to both sides" % (far * 100.0) if far > 0.0 else "killed as it stood: not shaken yet")
	v.queue_free()
	TallSheet._known["foe_bloated"] = null
	var of: Dictionary = said({"idle": [1, 24.0, 0.0], "attack": [3, 0.0, 0.0], "charge": [4, 5.0, 0.0], "stun": [2, 10.0, 0.0]})
	of["anims"]["attack"]["lands"] = 1.0
	TallSheet._known["foe_flagellant"] = _made(of)
	h = _sim(HereticSim.FLAGELLANT)
	v = add_node(Heretic.new()) as Heretic
	v.show_sim(h)
	v.be_tall(true)
	h.state = HereticSim.State.ATTACK
	h.state_ticks = h.telegraph() + 4
	v.show_sim(h)
	check(h.charging() and _frame(v, &"charge") >= 0, "a flagellant charges in his own way")
	h.stun_ticks = 30
	v.show_sim(h)
	check(_frame(v, &"stun") >= 0, "and has his own way to reel")
	v.queue_free()
	TallSheet._known["foe_flagellant"] = null
	_check_mouth()


## A root's mouth: full in the last frame before it spits on just the ticks the rules take it for full (Gulp), and never on the screen of who struck too early.
func _check_mouth() -> void:
	var of: Dictionary = said({"idle": [1, 24.0, 0.0], "attack": [8, 0.0, 0.0]})
	of["anims"]["attack"]["lands"] = 3.0
	TallSheet._known["foe_root"] = _made(of)
	var h: HereticSim = _sim(HereticSim.ROOT)
	var v: Heretic = add_node(Heretic.new()) as Heretic
	v.show_sim(h)
	v.be_tall(true)
	h.state = HereticSim.State.ATTACK
	var me: Player = add_node(Player.new()) as Player
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = me
	for early: bool in [false, true] as Array[bool]:
		h.spoiled[me.get_instance_id() if early else 1] = true  # 1: a friend's
		var wrong: Array[int] = []
		for t: int in h.telegraph():
			h.state_ticks = t
			v.show_sim(h)
			if (_frame(v, &"attack") == 2) != (Gulp.full(h) and not early):
				wrong.append(t)
		check(wrong.is_empty(), "its mouth is seen full when it is, struck too early %s: not on ticks %s" % [early, wrong])
	h.state_ticks = h.telegraph()
	v.show_sim(h)
	check_eq(_frame(v, &"attack"), 3, "it spits with its mouth open all the same")
	h.state_ticks = h.telegraph() + Gulp.SHUTS
	v.show_sim(h)
	check_eq(_frame(v, &"attack"), 5, "one that has swallowed shuts it")
	for n: Node in [v, cam, me] as Array[Node]:
		n.queue_free()
	TallSheet._known["foe_root"] = null


func _check_folk() -> void:
	var said: Dictionary = said({"idle": [1, 24.0, 0.0], "walk": [8, 0.0, 144.0], "talk": [1, 24.0, 0.0], "work": [2, 12.0, 0.0]})
	TallSheet._known["farmer"] = _made(said)
	var v: VillagerView = add_node(VillagerView.new(&"farmer")) as VillagerView
	check(TallView.sheet_of(v) != null, "the farmer has one")
	v.be_tall(true)
	check(not v.rig.visible and FootShade3D.body_of(v) == v.tall.body(), "in the small one's place")
	var s: Villagers.Spot = Villagers.Spot.new()
	s.outdoors = true
	s.shown = 1.0
	s.walking = true
	s.facing = RigData.Dir.SOUTH
	var steps: Dictionary[Rect2, bool] = {}
	for i: int in 90:
		s.pos += Vector2(0.0, 32.0 / 60.0)
		v.show_spot(s, Vector2(100, 100))
		v._process(1.0 / 60.0)
		if i > 10:
			steps[v.tall.body().region_rect] = true
	var walk: TallSheet.Move = v.tall.sheet.moves[&"walk"]
	check(steps.size() == 8 and steps.keys().all(func(r: Rect2) -> bool: return walk.src[TallSheet.BODY].has(r)), "he walks by the way he goes (%d)" % steps.size())
	s.walking = false
	for i: int in 20:
		v.show_spot(s, Vector2(100, 100))
		v._process(1.0 / 60.0)
	check(v.tall.sheet.moves[&"idle"].src[&"body"].has(v.tall.body().region_rect), "he stands")
	v.does = TallFolk.WORK
	v._process(1.0 / 60.0)
	check(v.tall.sheet.moves[&"work"].src[&"body"].has(v.tall.body().region_rect), "he is at his work")
	v.does = TallFolk.PRAY
	v._process(1.0 / 60.0)
	check(v.tall.sheet.moves[&"idle"].src[&"body"].has(v.tall.body().region_rect), "what he has no picture of he does standing")
	v.does = TallFolk.WORK
	v.say("...")
	v._process(1.0 / 60.0)
	check(v.tall.sheet.moves[&"talk"].src[&"body"].has(v.tall.body().region_rect), "and talks with his hand up")
	v.be_tall(false)
	check(v.rig.visible, "and the small one again")
	v.queue_free()
	var lit: Dictionary = _with(said({"idle": [1, 24.0, 0.0], "pray": [1, 24.0, 0.0]}), "glow")
	var prays: Dictionary = lit["anims"]["pray"]["cells"]
	prays.erase("glow")
	for its: bool in [true, false] as Array[bool]:
		TallSheet._known["pilgrim"] = _made(lit if its else said({"idle": [1, 24.0, 0.0]}))
		var w: PilgrimView = add_node(PilgrimView.new()) as PilgrimView
		w.be_tall(true)
		check(w.tall != null and w.lamp.visible != its, "the pilgrim's own figure with a lamp of its own: %s, or he keeps the small one" % its)
		if its:
			w.visible = true
			w.does = TallFolk.PRAY
			w._process(1.0 / 60.0)
			check(w.lamp.visible, "and has it where it has no lamp")
			w.does = &""
			w._process(1.0 / 60.0)
			check(not w.lamp.visible, "and not where it has")
		w.be_tall(false)
		check(w.lamp.visible, "and the small body its own")
		check(w.lamp.texture == PilgrimView._lamp_picture and w.lamp.scale == Vector2.ONE and w.lamp.position == PilgrimView.LAMP_AT, "of its size, where that holds it")
		w.queue_free()
	TallSheet._known["pilgrim"] = null
	TallSheet._known["merchant"] = _made(said({"idle": [1, 24.0, 0.0]}))
	var m: MerchantView = add_node(MerchantView.new()) as MerchantView
	var was: float = m.prompt.position.y
	m.be_tall(true)
	check(not m.rig.visible and m.prompt.position == Vector2(-17.0, -32.0) * TallSheet.DOT - Vector2(0.0, HIGH * TallSheet.DOT + MerchantView.FINE_GAP), "the merchant's bubble is over his own head")
	check(m.prompt.texture.resource_path == MerchantView.FINE and m.prompt.scale == Vector2.ONE * TallSheet.DOT and m.prompt.material == null, "in his own dots, and in the light he stands in")
	for dir: int in [RigData.Dir.EAST, RigData.Dir.WEST] as Array[int]:
		m.facing = dir
		m._process(0.01)
		check((m.tall.scale.x < 0.0) == (dir == RigData.Dir.WEST), "he looks at who stands there")
	m.be_tall(false)
	check(m.rig.visible and m.prompt.position.y == was and m.prompt.texture == MerchantView.prompt_texture() and m.prompt.scale == Vector2.ONE and m.prompt.material != null, "and the small one again")
	m.queue_free()
	TallSheet._known["farmer"] = null
	TallSheet._known["merchant"] = null


## ● R129: two figures of each of them, and the world's seed says which one lives in it: the pilgrims take turns. Who has not that one is shown by the one
## under his plain name, and who has neither by his small body.
func _check_faces() -> void:
	var ids: Array[StringName] = [&"farmer", &"innkeeper", &"smith", &"miller", &"merchant"]
	var met: Dictionary[String, int] = {}
	for id: StringName in ids:
		var firsts: int = 0
		for world_seed: int in range(1, 201):
			firsts += int(Villagers.face_of(world_seed, id) == StringName("%s_a" % id))
		check(firsts > 70 and firsts < 130, "%s: either in about half of all worlds (%d of 200)" % [id, firsts])
	for world_seed: int in range(1, 201):
		met["".join(ids.map(func(id: StringName) -> String: return String(Villagers.face_of(world_seed, id)).right(1)))] = world_seed
	check(met.size() > 25, "each by himself: %d of the 32 ways to mix five" % met.size())
	check(Villagers.face_of(7, &"smith", 1) != Villagers.face_of(7, &"smith") and Villagers.face_of(7, &"smith", 2) == Villagers.face_of(7, &"smith"), "by turns")
	var data: WorldData = SurfaceGen.generate(7, Config.MAP_SIZE, Village.Kind.RIVER)
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var folk: VillagerFolk = VillagerFolk.new()
	var l: Village.Layout = Village.layout_of(data)
	folk.setup(root, l.villagers, Village.origin_of(data), l.altar, data.world_seed)
	for v: VillagerView in folk.views:
		check_eq(v.face, Villagers.face_of(7, v.id), "%s is the one of this world" % v.id)
	var smith: VillagerView = folk.views[folk.views.find_custom(func(v: VillagerView) -> bool: return v.id == &"smith")]
	var plain: TallSheet = _made(said({"idle": [1, 24.0, 0.0]}))
	var own: TallSheet = _made(said({"idle": [1, 24.0, 0.0]}))
	check(TallView.sheet_of(smith) == null, "neither: his small body")
	TallSheet._known["smith"] = plain
	check(TallView.sheet_of(smith) == plain, "the plain one, as there is no other")
	TallSheet._known[String(Villagers.face_of(7, &"smith", 1))] = own
	check(TallView.sheet_of(smith) == plain, "the other one is another world's")
	TallSheet._known[String(smith.face)] = own
	check(TallView.sheet_of(smith) == own, "his own before the plain one")
	TallSheet._known["smith"] = null
	var fixtures: FixtureView = FixtureView.new()
	fixtures.setup(data, root, root, root)
	fixtures._add_merchant(Vector2i(4, 4))
	check_eq(fixtures.merchant_at(Vector2i(4, 4)).face, Villagers.face_of(7, &"merchant"), "and so the merchant")
	fixtures.free()
	root.queue_free()


## More of them than there are cells: a row more for as long as there is room, and then small bodies; nobody is not seen.
func _check_cells() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--class=cleric", "--test-no-spawns", "--test-no-creatures", "--look=ma"]))
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(4)
	var cards: Cards3D = view.cards
	check(cards.sheet.size == Cards3D.SHEET, "nobody has a figure: no room is made for one")
	TallSheet._known[FOE] = _made(foe())
	var p: Player = main.player
	p.local_input = false
	var a: Arena = main.arena_here()
	var most: int = Cards3D.MIDDLE_COLS * Cards3D.MIDDLE_ROWS
	var all: Array[HereticSim] = []
	for i: int in most + 3:
		all.append(a.spawn_heretic(p.sim_position + Vector2.from_angle(i) * 40.0, HereticSim.KNIFE))
		if i == 2:
			await _both(3)
			check_eq(cards.sheet.size.y, Cards3D.SHEET.y + Cards3D.MIDDLE.y, "three: one row of cells")
	await _both(4)
	var with_one: Array[Cards3D.Card] = []
	var without: int = 0
	for h: HereticSim in all:
		var v: Heretic = main.combat_views[main.current_map].heretics[h.id]
		var c: Cards3D.Card = cards._of[v]
		check(c.cell >= 0 and c.mesh.visible and c.tall == (v.tall != null) and v.rig.visible != c.tall, "he is seen, one way or the other")
		if c.tall:
			with_one.append(c)
		else:
			without += 1
	check_eq([with_one.size(), without, cards.sheet.size.y], [most, 3, Cards3D.SHEET.y + Cards3D.MIDDLE.y * Cards3D.MIDDLE_ROWS], "as many as there are cells, and the others are small")
	var at: Dictionary[Vector2i, bool] = {}
	var inside: Rect2i = Rect2i(Vector2i.ZERO, cards.sheet.size)
	for c: Cards3D.Card in with_one:
		at[cards._corner(c)] = true
		check(c.src == Rect2(cards._corner(c), Cards3D.MIDDLE) and inside.encloses(Rect2i(c.src)), "his cell is on the sheet (%s)" % c.src)
	check(at.size() == most and at.keys().all(func(v: Vector2i) -> bool: return v.y >= Cards3D.SHEET.y), "each his own, under the others")
	TallSheet._known["cleric"] = whole()
	await _both(3)
	var mine: Cards3D.Card = cards._of[p]
	check(mine.tall and not mine.middle and cards._corner(mine).y == Cards3D.SHEET.y + Cards3D.MIDDLE.y * Cards3D.MIDDLE_ROWS and mine.src.size == Vector2(Cards3D.TALL),
		"a player who comes to one later has his under theirs")
	var other: Cards3D.Card = with_one[0]
	var look: MapCam = MapCam.now
	var dot: Vector2 = Vector2(other.mesh.scale.x / Cards3D.MIDDLE.x, other.mesh.scale.y * cos(look.angle) / Cards3D.MIDDLE.y) * cards.lens / other.as_far
	check(dot.distance_to(Vector2.ONE) < 0.0002, "a dot of a foe's is one of the picture's (%s)" % dot)
	# One falls: what keeps the sun off the ground lies there as he does, and stands again when he does, or is seen by his small body.
	var told: Variant = other.mesh.get_instance_shader_parameter(&"laid")  # nothing, or the shader's own: nobody has told it anything yet
	check(other.laid == 0.0 and (typeof(told) == TYPE_NIL or str(told) == "0.0"), "he stands, and so does his shadow (%s)" % told)
	var fallen: HereticSim = all.filter(func(h: HereticSim) -> bool: return main.combat_views[main.current_map].heretics[h.id] == other.node)[0]
	fallen.state = HereticSim.State.DEAD
	fallen.state_ticks = HereticSim.death_ticks() + 1
	await _both(3)
	check_eq([other.laid, other.mesh.get_instance_shader_parameter(&"laid")], [1.0, 1.0], "he lies there, and so does his shadow")
	other.shade.x = INF  # at once, and not by and by
	await _both(2)
	check(other.shade.y < -4.0, "and the dark under him goes up the picture to his middle (%s)" % other.shade)
	TallSheet._known[FOE] = null
	await _both(2)
	check_eq([other.tall, other.mesh.get_instance_shader_parameter(&"laid")], [false, 0.0], "his small body keeps its own")
	TallSheet._known[FOE] = _made(foe())
	fallen.state = HereticSim.State.CHASE
	fallen.state_ticks = 0
	await _both(3)
	check_eq(other.mesh.get_instance_shader_parameter(&"laid"), 0.0, "and up again")
	# A player who falls by another way than a foe's: he lies on the ground as well, and is not in the air.
	mine.figure._lies = 1.0
	mine.shade.x = INF
	cards._shade(mine, p.position, 1.0, 1.0)
	check(mine.feet.z > FootShade3D.AIR_PX and mine.shade.y < 0.0 and mine.shade.w == 1.0, "and the dark under a player who lies there is under him (%s, %s)" % [mine.feet, mine.shade])
	mine.figure._lies = 0.0
	mine.shade.x = INF
	await _both(2)
	check(mine.laid == 0.0 and mine.shade.y > -FootShade3D.AIR_PX, "until he stands (%s)" % mine.shade)
	# One of them goes far away, and one who had none has his cell; he comes back, and is small.
	var gone: Cards3D.Card = with_one[5]
	var cell: Vector2i = cards._corner(gone)
	var one: HereticSim = all.filter(func(h: HereticSim) -> bool: return main.combat_views[main.current_map].heretics[h.id] == gone.node)[0]
	var was: Vector2 = one.pos
	one.pos += Vector2(900.0, 0.0)
	(gone.node as Heretic).show_sim(one)
	await _both(3)
	var now: Array[Vector2i] = []
	for h: HereticSim in all:
		var c: Cards3D.Card = cards._of[main.combat_views[main.current_map].heretics[h.id]]
		if c.tall and c.cell >= 0:
			now.append(cards._corner(c))
	check(gone.cell < 0 and now.size() == most and now.count(cell) == 1, "whose cell is free goes to another (%d of %d, %d)" % [now.size(), most, gone.cell])
	one.pos = was
	(gone.node as Heretic).show_sim(one)
	await _both(3)
	check(gone.cell >= 0 and not gone.tall and (gone.node as Heretic).rig.visible and gone.mesh.visible, "and he who comes back to none is small")
	with_one.erase(gone)
	TallSheet._known[FOE] = null
	await _both(3)
	check(with_one.all(func(c: Cards3D.Card) -> bool: return not c.tall and c.cell >= 0 and c.coarse) and cards._free_middle.size() == most, "and all their small bodies again")
	main.remove_child(view)
	view.free()
	main.get_parent().remove_child(main)
	main.free()


## So many ticks of the rules, and a picture after each: whoever comes is in the second only once he is in the first.
func _both(n: int) -> void:
	for i: int in n:
		await (Engine.get_main_loop() as SceneTree).physics_frame
		await await_frames(1)
