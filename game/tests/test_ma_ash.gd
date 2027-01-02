extends "res://tests/test_tall.gd"
## View only: the corrupted land dot for dot in the turned look: its dead grass, thorns and ribs (Decor3D.DEAD_FINE) and the fire of its small shrine (Cards3D.FIRES,
## BURNS_ITSELF). Every other look keeps the coarse pictures and the shrine's own cone of fire.

const SRC: String = "../assets/concept/04-env/ash-ground/decor_ash_fine_f01.png"
const LEAVES: String = "../assets/concept/04-env/meadow/decor_leaves_fine_f01.png"
const SMALLEST: int = 60  # dots of a picture that is there
const PLACE: Vector2i = Vector2i(3, 0)  # from the player's tile
const SHRINE: Array[StringName] = [&"ash_shrine", &"ash_shrine_cracked"]


func run() -> Array[String]:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = none()
	var kind: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	_check_picture()
	_check_scatters()
	_check_cold()
	for turned: bool in [true, false] as Array[bool]:
		await _check_land(turned)
	Village.new_kind = kind
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
	TallSheet._known = kept
	return failures


## Every cell has its own picture, whole, on the cell's foot.
func _check_picture() -> void:
	var src: String = ProjectSettings.globalize_path("res://").path_join(SRC)
	check(FileAccess.file_exists(src) and FileAccess.get_md5(Decor3D.DEAD_FINE) == FileAccess.get_md5(src), "a byte copy of what was drawn")
	var all: Image = LightGen.to_rgba8((load(Decor3D.DEAD_FINE) as Texture2D).get_image())
	var rows: int = Decor3D.DEAD_STILL + 1
	check_eq(all.get_size(), Vector2i(Decor3D.DEAD_CELL.x * Decor3D.DEAD_IN_ROW, Decor3D.DEAD_CELL.y * rows), "its cells")
	check_eq(Decor3D.DEAD_ROWS, PackedInt32Array([0, 0, 0, 1, 1, 2]), "three coarse grasses, two thorns, the ribs (decor_ash_f01.png)")
	var seen: Dictionary[PackedByteArray, bool] = {}
	for i: int in rows * Decor3D.DEAD_IN_ROW:
		var one: Image = all.get_region(Rect2i(Vector2i(i % Decor3D.DEAD_IN_ROW, i / Decor3D.DEAD_IN_ROW) * Decor3D.DEAD_CELL, Decor3D.DEAD_CELL))
		var used: Rect2i = one.get_used_rect()
		check(used.end.y >= Decor3D.DEAD_CELL.y - 1 and used.position.x > 0 and used.end.x < Decor3D.DEAD_CELL.x and used.position.y > 0, "picture %d stands on its foot and is whole (%s)" % [i, used])
		var dots: int = 0
		for y: int in range(used.position.y, used.end.y):
			for x: int in range(used.position.x, used.end.x):
				dots += int(one.get_pixel(x, y).a > 0.5)
		check(dots >= SMALLEST, "picture %d: %d dots" % [i, dots])
		seen[one.get_data()] = true
	check_eq(seen.size(), rows * Decor3D.DEAD_IN_ROW, "no two alike")


## The fallen leaves: single ones, whole, no two alike, none as large as the three of the flat game's picture were (each a third of 56 dots).
func _check_scatters() -> void:
	var src: String = ProjectSettings.globalize_path("res://").path_join(LEAVES)
	check(FileAccess.file_exists(src) and FileAccess.get_md5(Decor3D.LEAVES_FINE) == FileAccess.get_md5(src), "the leaves: a byte copy of what was drawn")
	var all: Image = LightGen.to_rgba8((load(Decor3D.LEAVES_FINE) as Texture2D).get_image())
	check_eq(all.get_size(), Vector2i(Decor3D.LEAF_CELL.x * Decor3D.DEAD_IN_ROW, Decor3D.LEAF_CELL.y * 2), "their cells")
	var seen: Dictionary[PackedByteArray, bool] = {}
	for i: int in Decor3D.DEAD_IN_ROW * 2:
		var one: Image = all.get_region(Rect2i(Vector2i(i % Decor3D.DEAD_IN_ROW, i / Decor3D.DEAD_IN_ROW) * Decor3D.LEAF_CELL, Decor3D.LEAF_CELL))
		var used: Rect2i = one.get_used_rect()
		check(used.end.y == Decor3D.LEAF_CELL.y and used.position.x > 0 and used.end.x < Decor3D.LEAF_CELL.x, "leaf %d is whole, on its foot (%s)" % [i, used])
		check(used.size.x >= 4 and used.size.x <= 18 and used.size.y >= 2 and used.size.y <= 11, "leaf %d lies, and is small (%s)" % [i, used.size])
		seen[one.get_data()] = true
	check_eq(seen.size(), Decor3D.DEAD_IN_ROW * 2, "no two leaves alike")


## The shrine's model without its cone: nothing of it shines, and nothing else is gone.
func _check_cold() -> void:
	for key: StringName in SHRINE:
		var was: Array = Solids3D.mesh(key, "props").surface_get_arrays(0)
		var now: Array = Solids3D.cold(key, "props").surface_get_arrays(0)
		var shines: PackedVector2Array = was[Mesh.ARRAY_TEX_UV2]
		var before: PackedInt32Array = was[Mesh.ARRAY_INDEX]
		var after: PackedInt32Array = now[Mesh.ARRAY_INDEX]
		var hot: int = 0
		for i: int in before:
			hot += int(shines[i].y > 0.0)
		var left: int = 0
		for i: int in after:
			left += int(shines[i].y > 0.0)
		check(hot > 0 and left == 0 and after.size() == before.size() - hot, "%s: %d corners shone, %d do" % [key, hot, left])
	check(Solids3D.cold(SHRINE[0], "props") == Solids3D.cold(SHRINE[0], "props") and Solids3D.cold(SHRINE[0], "props") != Solids3D.mesh(SHRINE[0], "props"), "made once, beside the whole one")


func _check_land(turned: bool) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--class=" + WHO, "--test-no-spawns", "--test-no-creatures"] + ["--look=ma" if turned else "--look=old"]))
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(4)
	_check_dead(view, turned)
	_check_fallen(view, turned)
	await _check_shrine(main, view, turned)
	await _check_candles(view, turned)
	_check_lamps(view, turned)
	_check_away(view, turned)
	main.remove_child(view)
	view.free()
	_end(main)


## What the flat game's picture of leaves lay under is the small ones' here, which no wind moves; in every other look the floor has it.
func _check_fallen(view: View3D, turned: bool) -> void:
	view.decor.finish()
	var still: float = Decor3D._mat.get_shader_parameter(&"still_from")
	var sheet: Texture2D = Decor3D._mat.get_shader_parameter(&"sheet")
	check_eq(Decor3D._leaves.size(), Decor3D.DEAD_IN_ROW * 2, "the leaves are on the sheet")
	for at: Rect2i in Decor3D._leaves:
		check(float(at.position.x) >= still and at.end.x <= sheet.get_width() and not Decor3D._dead.any(func(o: Rect2i) -> bool: return o.intersects(at)), "%s: a place of its own, among what stands still" % at)
	var flat: Texture2D = DecorView.textures()[11]
	var many: int = 0
	var wrong: int = 0
	var ought: Dictionary[String, int] = {}  # what lies where
	var kinds: Dictionary[int, bool] = {}
	var one_of: Vector2i = Walls.NO_CELL
	for c: Vector2i in view.world.decor.sprites:
		var s: Sprite2D = view.world.decor.sprites[c]
		if s.texture != flat:
			continue
		many += 1
		wrong += int((s.visibility_layer == Flat3D.NOWHERE) != turned)
		var middle: Vector2 = s.position + flat.get_size() * 0.5
		var strewn: PackedVector3Array = Decor3D.leaves_at(c, middle)
		wrong += int(strewn.size() < Decor3D.LEAVES_LIE.x or strewn.size() > Decor3D.LEAVES_LIE.y)
		var apart: Dictionary[Vector2, bool] = {}
		for one: Vector3 in strewn:
			var foot: Vector2 = Vector2(one.x, one.y)
			wrong += int(foot.distance_to(middle) > Decor3D.LEAVES_ROUND + 0.01 or Vector2i((foot / 16.0).floor()) != c)
			apart[foot.snappedf(1.0)] = true
			kinds[int(one.z)] = true
			if not Walls.is_built(view.world.data, c + Vector2i.UP):
				var is_: String = _lying(Decor3D._leaves[int(one.z)].position.x, view.ground.rest(foot))
				ought[is_] = ought.get(is_, 0) + 1
				one_of = c
		wrong += int(apart.size() < strewn.size() - 1)
	check(many > 8 and wrong == 0 and kinds.size() > 8, "%d places with leaves, %d things wrong, %d kinds" % [many, wrong, kinds.size()])
	var laid: Dictionary[String, int] = {}
	for k: Vector2i in view.decor._all:
		var cards: PackedFloat32Array = view.decor._all[k].multimesh.buffer
		for i: int in range(0, cards.size(), 16):
			var from: float = cards[i + 12]
			if Decor3D._leaves.any(func(o: Rect2i) -> bool: return float(o.position.x) == from):
				var is_: String = _lying(from, Vector3(cards[i + 3], cards[i + 7], cards[i + 11]))
				laid[is_] = laid.get(is_, 0) + 1
	check_eq(laid, ought if turned else {} as Dictionary[String, int], "turned %s: those of them are laid, each in its place" % turned)
	var all: Image = LightGen.to_rgba8((load(Decor3D.LEAVES_FINE) as Texture2D).get_image())
	var drawn: Image = sheet.get_image()
	var other: PackedInt32Array = []
	for i: int in Decor3D._leaves.size():
		var one: Image = all.get_region(Rect2i(Vector2i(i % Decor3D.DEAD_IN_ROW, i / Decor3D.DEAD_IN_ROW) * Decor3D.LEAF_CELL, Decor3D.LEAF_CELL))
		if drawn.get_region(Decor3D._leaves[i]).get_data() != one.get_region(one.get_used_rect()).get_data():
			other.append(i)
	check(other.is_empty(), "each is on the sheet as it was drawn (not: %s)" % other)
	_check_hidden(view, one_of, turned)


static func _lying(from: float, at: Vector3) -> String:
	return "%d at %.3f %.3f %.3f" % [int(from), at.x, at.y, at.z]


## The flat picture of the leaves on tile `c`: in no frame in the floor's picture as well, when the tile is free again or he comes up from below.
func _check_hidden(view: View3D, c: Vector2i, turned: bool) -> void:
	var of: DecorView = view.world.decor
	var layer: int = Flat3D.NOWHERE if turned else 1
	of.sprites[c].free()
	of.sprites.erase(c)
	of._update_grass(c)
	check_eq(of.sprites[c].visibility_layer, layer, "turned %s: a new one" % turned)
	view.decor.leave()
	check_eq(of.sprites[c].visibility_layer, 1, "turned %s: back in the flat game's hands" % turned)
	of._update_grass(c)
	check_eq(of.sprites[c].visibility_layer, 1, "turned %s: and it stays there" % turned)
	view.decor.come(view.ground)
	check_eq(of.sprites[c].visibility_layer, layer, "turned %s: here again" % turned)


## Wherever the land is dead: the fine pictures there and nowhere else, each a dot of its own to a dot of the look.
func _check_dead(view: View3D, turned: bool) -> void:
	var d: WorldData = view.world.data
	var coarse: int = DecorView.PATHS.size() + Decor3D.TALL_KINDS
	var sheet: Texture2D = Decor3D._mat.get_shader_parameter(&"sheet")
	var still: float = Decor3D._mat.get_shader_parameter(&"still_from")
	var from: float = Decor3D._mat.get_shader_parameter(&"fine_from")
	var clumps_to: float = Decor3D._mat.get_shader_parameter(&"clumps_to")
	check(clumps_to >= from and clumps_to <= still, "what is drawn 32 dots to a tile lies between the small things and these (%s .. %s)" % [from, clumps_to])
	check_eq(Decor3D._dead.size(), (Decor3D.DEAD_STILL + 1) * Decor3D.DEAD_IN_ROW, "they are on the sheet")
	for i: int in Decor3D._dead.size():
		var at: Rect2i = Decor3D._dead[i]
		check(float(at.position.x) >= clumps_to and at.end.x <= sheet.get_width() and at.end.y <= sheet.get_height(), "picture %d: %s" % [i, at])
		check((float(at.position.x) >= still) == (i / Decor3D.DEAD_IN_ROW == Decor3D.DEAD_STILL), "only bone stands still in the wind (%d)" % i)
	var ash: Vector2i = Walls.NO_CELL
	var rows: Dictionary[int, int] = {}
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if not Decor3D.may_wither(d, c):
				continue
			for e: Vector3i in Decor3D.ash_at(c):
				var at: Rect2i = Decor3D.dead_cell(e, c)
				check(at.has_area() == turned, "what is dead at %s is fine in whole dots alone" % c)
				if turned:
					rows[Decor3D._dead.find(at) / Decor3D.DEAD_IN_ROW] = Decor3D.DEAD_ROWS[e.x - coarse]
				ash = c
	check(not turned or rows.size() == 3 and rows[0] == 0 and rows[1] == 1 and rows[2] == 2, "grass for grass, thorns for thorns, ribs for ribs (%s)" % rows)
	var all: Image = LightGen.to_rgba8((load(Decor3D.DEAD_FINE) as Texture2D).get_image())
	var laid: Image = sheet.get_image()
	var other: PackedInt32Array = []
	for i: int in Decor3D._dead.size():
		var one: Image = all.get_region(Rect2i(Vector2i(i % Decor3D.DEAD_IN_ROW, i / Decor3D.DEAD_IN_ROW) * Decor3D.DEAD_CELL, Decor3D.DEAD_CELL))
		if laid.get_region(Decor3D._dead[i]).get_data() != one.get_region(one.get_used_rect()).get_data():
			other.append(i)
	check(other.is_empty(), "each lies there as it was drawn (not: %s)" % other)
	check(not Decor3D.dead_cell(Vector3i(coarse - 1, 0, 0), Vector2i.ZERO).has_area(), "the meadow's are not these")
	if not check(ash != Walls.NO_CELL, "setup: there is dead land"):
		return
	var job: Decor3D.Job = view.decor._begin(ash / DecorView.SQUARE)
	while not view.decor._row(job):
		pass
	var fine: int = 0
	var wrong: PackedStringArray = []
	var feet: Dictionary[Vector3, bool] = {}
	for y: int in range(job.k.y * DecorView.SQUARE, (job.k.y + 1) * DecorView.SQUARE):
		for x: int in range(job.k.x * DecorView.SQUARE, (job.k.x + 1) * DecorView.SQUARE):
			for e: Vector3i in Decor3D.ash_at(Vector2i(x, y)):
				feet[view.ground.rest(Vector2(x, y) * Config.TILE + Vector2(e.y, e.z)).snappedf(0.001)] = true
	for i: int in range(0, job.cards.size(), 16):  # as MultiMesh.buffer: a run without a window keeps nothing of that
		var look: Color = Color(job.cards[i + 12], job.cards[i + 13], job.cards[i + 14], job.cards[i + 15])
		if _on_sheet(look) < 0:
			continue
		fine += 1
		var foot: Vector3 = Vector3(job.cards[i + 3], job.cards[i + 7], job.cards[i + 11])
		if not (is_equal_approx(job.cards[i], look.b / 64.0) and is_equal_approx(job.cards[i + 5] * cos(MapCam.now.angle), look.a / 64.0) and feet.has(foot.snappedf(0.001))):
			wrong.append("%s %.3f %.3f at %s" % [look, job.cards[i], job.cards[i + 5], foot])
	check((fine > 0) == turned and wrong.is_empty(), "%d of the %d on its square are fine, dot for dot, where the coarse ones stand (not: %s)" % [fine, job.cards.size() / 16, ", ".join(wrong)])


static func _on_sheet(look: Color) -> int:
	for i: int in Decor3D._dead.size():
		var at: Rect2i = Decor3D._dead[i]
		if int(look.r) == at.position.x and int(look.b) == at.size.x and int(look.a) == at.size.y:
			return i
	return -1


## The small shrine: in whole dots its bowl's fire is Flames3D's, whole or cracked, and gone with it when it is broken.
func _check_shrine(main: Main, view: View3D, turned: bool) -> void:
	var w: GameWorld = main.current_world()
	var c: Vector2i = Aim.feet_cell(main.player.sim_position) + PLACE
	w.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_ASH_SHRINE)
	w.fixtures.update_cell(c)
	await await_frames(4)
	var node: Node2D = w.fixtures.nodes.get(c, null)
	if not check(node != null and view.cards._of.has(node), "setup: a small shrine stands there"):
		return
	var card: Cards3D.Card = view.cards._of[node]
	for cracked: bool in [false, true, false] as Array[bool]:  # struck, and whole again
		FixtureView.show_ash_shrine_cracked(node, cracked)
		await await_frames(3)
		var key: StringName = SHRINE[int(cracked)]
		check(card.body.mesh == (Solids3D.cold(key, "props") if turned else Solids3D.mesh(key, "props")), "%s: its model %s its cone" % [key, "without" if turned else "with"])
		check_eq(card.wicks.size(), int(turned), "%s: fires of Flames3D's" % key)
		if not turned:
			continue
		var up: Vector3 = Vector3(0.0, Flames3D.FOOT / cos(MapCam.now.angle) * Ground3D.PX, 0.0)
		var burns: Array[int] = []
		for i: int in view.flames.burning.size():
			if view.flames.burning[i].origin.is_equal_approx(card.wicks[0] + up):
				burns.append(int(view.flames.looks[i].g))
		check_eq(burns.size(), 1, "%s: it burns" % key)
		check_eq(card.burns, [Flames3D.HERESY_SMALL if cracked else Flames3D.HERESY], "%s: lower once it is cracked" % key)
		var fire: AABB = _hot(key)
		var at: Vector3 = card.body.transform.affine_inverse() * card.wicks[0]
		check(absf(at.x - fire.get_center().x) < 0.5 * Ground3D.PX and absf(at.z - fire.get_center().z) < 0.5 * Ground3D.PX and absf(at.y - fire.position.y) < 1.0 * Ground3D.PX,
			"%s: in the bowl, where the cone stood (%s of %s)" % [key, at / Ground3D.PX, fire])
		check(card.cell < 0 and not card.mesh.visible, "%s: and on no card" % key)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_ASH_SHRINE_BROKEN))
	await await_frames(4)
	node = w.fixtures.nodes.get(c, null)
	check(not view.cards.fires().has(card) and (node == null or not view.cards._of.has(node) or view.cards._of[node].wicks.is_empty()), "broken, it burns no more")


## What shines of model `key`.
static func _hot(key: StringName) -> AABB:
	var arr: Array = Solids3D.mesh(key, "props").surface_get_arrays(0)
	var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var shines: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var lit: PackedVector3Array = []
	for i: int in at.size():
		if shines[i].y > 0.0:
			lit.append(at[i])
	var box: AABB = AABB(lit[0], Vector3.ZERO)
	for p: Vector3 in lit:
		box = box.expand(p)
	return box


## The nine lamps of a prayer: in whole dots each that is not lit shows how it is with the other flames, and with its cup where the altar's model has no nine;
## in every other look it has its mark.
func _check_lamps(view: View3D, turned: bool) -> void:
	var altar: Altar = view.world.altar
	if not check(altar != null and altar.seen != null, "setup: an altar with its model"):
		return
	var looks: PackedInt32Array = [Altar.Look.LIT, Altar.Look.LIT, Altar.Look.GUTTER, Altar.Look.SOOT, Altar.Look.EMBER, Altar.Look.UNLIT, Altar.Look.UNLIT, Altar.Look.UNLIT, Altar.Look.UNLIT]
	altar.show_lamps(looks)
	view._mark_lamps()
	view.flames.follow(view.cards)
	var marks: int = view._marks.filter(func(m: MeshInstance3D) -> bool: return m.visible).size()
	var in_town: bool = view.town != null and view.town.altar_here  # a build with the village's own pictures: its altar has no nine
	check_eq(marks, 0 if turned else 5 if in_town else 3, "a coarse mark for each that is not lit, in the flat game's dots alone")
	var want: Array[int] = []
	if turned:
		for look: int in looks:
			if in_town:
				want.append(Flames3D.CUP if look == Altar.Look.LIT else Flames3D.CUP_OUT)
			if look != Altar.Look.UNLIT and (in_town or look != Altar.Look.LIT):
				want.append(Flames3D._cell(look))
	check_eq(_lamp_cells(view), want, "one fails, one smokes, one is asked; the lit burn on the model, where it has the nine")
	if turned:
		view.flames.lamps = PackedVector3Array([Vector3.ZERO, Vector3.ONE, Vector3.UP])
		view.flames.lamp_looks = PackedInt32Array([Altar.Look.LIT, Altar.Look.EMBER, Altar.Look.UNLIT])
		view.flames.cups = true
		view.flames.follow(view.cards)
		check_eq(_lamp_cells(view), [Flames3D.CUP, Flames3D.LAMP, Flames3D.CUP_OUT, Flames3D.ASKED, Flames3D.CUP_OUT] as Array[int], "each in its cup, and in the last no flame")
		var n: int = view.flames.looks.size()
		check_eq(view.flames.looks[n - 4].a - view.flames.looks[n - 5].a, 5.0, "a flame stands on the brim, which is five dots up")
	altar.show_lamps(PackedInt32Array())
	view._mark_lamps()
	view.flames.follow(view.cards)
	check(_lamp_cells(view).is_empty() and view.flames.lamps.is_empty(), "and with the prayer they go")


## The altar carried elsewhere: in whole dots the village's own model goes with it, its lamps too, and is what shows where it would stand; in every other look
## it is the game's own. (A stand-in: the village's pictures are in no public build.)
func _check_away(view: View3D, turned: bool) -> void:
	var w: GameWorld = view.world
	var home: Rect2i = w.data.altar_rect
	var t: Town3D = Town3D.new()
	var mine: Town3D.Piece = _stand_in(true)
	var other: Town3D.Piece = _stand_in(false)
	t.pieces.assign([mine, other])
	t._data = w.data
	t._ground = view.ground
	t.position = Town3D.middle_of(w.data)
	t.look(true)
	var lamp: Vector3 = t.lamp_at(0)
	check(t.altar_here and t.altar_off == Vector3.ZERO and mine.node.visible and other.node.visible, "in its place")
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(w.data):
		w.apply_edit(e)
	t.look(true)
	check(not t.altar_here and not mine.node.visible and other.node.visible, "in his arms it is nowhere")
	var there: Rect2i = Rect2i(home.position + Vector2i(7, 9), home.size)
	for e: EditLog.WorldEdit in AltarMove.place_edits(there):
		w.apply_edit(e)
	t.mind_altar()
	check_eq(t.altar_here, turned, "set down elsewhere, it is known at once")
	var at: Vector3 = view.ground.rest(AltarMove.centre_px(there)) if turned else t.position
	check((t.position + mine.node.position).is_equal_approx(at + mine.place) and other.node.position == other.place, "it stands there, and nothing else went along (%s)" % mine.node.position)
	check((t.lamp_at(0) - lamp).is_equal_approx(at - t.position), "its lamps too")
	var g: Ghost3D = view.ghost
	var was: Town3D = g.town
	g.town = t
	g._altars.clear()
	g.altar.show_at(Rect2i(there.position + Vector2i(0, 4), there.size), true)
	g.follow(0)
	if turned:
		var near: ShaderMaterial = g.shown.material_override as ShaderMaterial
		var atlas: Texture2D = near.get_shader_parameter(&"atlas")
		var src: Array = t.altar_model(0)
		var its: Texture2D = src[1]
		check(g.shown.visible and atlas == its, "where it would stand it shows itself")
		var hues: PackedColorArray = g.shown.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		check(absf(hues[0].r - 0.8) < 0.01, "as light as it is (%s)" % hues[0])
		check(t.altar_model(1).is_empty(), "each tier has its own")
	else:
		check(g.shown.mesh == null or g.shown.mesh.get_faces().size() != 36, "where it would stand it is the game's own")
	g.altar.show_at(Rect2i(), false)
	g.town = was
	g._altars.clear()
	g.follow(0)
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(w.data) + AltarMove.place_edits(home):
		w.apply_edit(e)
	t.look(true)
	check(t.altar_here and mine.node.position == mine.place, "and back")
	t.free()  # and its pieces with it


static func _stand_in(altar: bool) -> Town3D.Piece:
	var p: Town3D.Piece = Town3D.Piece.new()
	var m: MeshInstance3D = MeshInstance3D.new()
	var box: Array = BoxMesh.new().get_mesh_arrays()
	var at: PackedVector3Array = box[Mesh.ARRAY_VERTEX]
	var hues: PackedColorArray = []
	hues.resize(at.size())
	hues.fill(Color(0.4, 0.4, 0.4))
	box[Mesh.ARRAY_COLOR] = hues
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box)
	m.mesh = mesh
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = load("res://view3d/town/altar.gdshader")
	look.set_shader_parameter(&"atlas", ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)))
	m.material_override = look
	m.position = Vector3(0.5, 0.0, 0.25)
	p.node = m
	p.place = m.position
	p.levels = 1 if altar else 7
	p.altar = altar
	return p


## The first cell of each lamp's picture that is drawn.
static func _lamp_cells(view: View3D) -> Array[int]:
	var out: Array[int] = []
	for v: Color in view.flames.looks:
		var cell: int = int(v.r)
		if cell >= Flames3D.LAMP:
			out.append(cell if cell >= Flames3D.CUP else cell - cell % Flames3D.FRAMES)
	return out


## The stones round the rare zone stand in whole dots alone, and the candle of each burns on its wick: counted in dots from the stone's foot, as its card is laid (fine_arrow.gdshaderinc).
func _check_candles(view: View3D, turned: bool) -> void:
	var w: GameWorld = view.world
	w.data.rare_zone = RareZone.new(Aim.feet_cell(view.main.player.sim_position), 9)
	w.show_rare_zone()
	await await_frames(3)
	check(not w.rare_view.spots.is_empty(), "setup: a rare zone with its stones")
	check_eq(w.rare_view.standing.size(), w.rare_view.spots.size() if turned else 0, "its stones stand in whole dots alone")
	var lit: Array[int] = []
	for i: int in view.flames.burning.size():
		if int(view.flames.looks[i].r) / Flames3D.FRAMES == Flames3D.CANDLE / Flames3D.FRAMES:
			lit.append(i)
	check_eq(lit.size(), w.rare_view.standing.size(), "a candle on each")
	for i: int in mini(lit.size(), w.rare_view.standing.size()):
		var s: Sprite2D = w.rare_view.standing[i]
		var over: Vector2 = Vector2(view.flames.looks[lit[i]].b, view.flames.looks[lit[i]].a)
		check_eq(over, FineFinds.top(FineFinds.cell_of(s)) * MapCam.DOTS_PX + Vector2(0.0, 20.0), "whole dots over its foot")
		var stone: Array[Cards3D.Card] = view.cards._plain.filter(func(c: Cards3D.Card) -> bool: return c.node == s)
		if not check_eq(stone.size(), 1, "the stone's card"):
			continue
		var told: Variant = stone[0].mesh.get_instance_shader_parameter(&"brand")
		var lit_at: Vector3 = told if typeof(told) == TYPE_VECTOR3 else Vector3.ZERO
		var cell: Rect2 = FineFinds.cell_of(s)
		var its: Image = FineFinds.sheet().get_image().get_region(Rect2i(cell))
		check(lit_at.z == 1.0 and its.get_pixel(int(lit_at.x), int(lit_at.y) + 6).a > 0.5 and its.get_pixel(int(lit_at.x), int(lit_at.y) + 5).a < 0.5, "its candle lights it from right over its wick (%s)" % lit_at)
		var at: Vector3 = view.ground.at(view.cards._stands(stone[0])) + MapCam.now.turned(Vector3.RIGHT) * over.x / 64.0 + Vector3(0.0, over.y / 64.0 / cos(MapCam.now.angle), 0.0)
		check(view.flames.burning[lit[i]].origin.distance_to(at) < 1e-4, "and there it burns, on the stone where that is drawn (%s)" % view.flames.burning[lit[i]].origin)
