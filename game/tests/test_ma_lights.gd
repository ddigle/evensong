extends "res://tests/test_tall.gd"
## View only: what shines and what floats, dot for dot in the turned look (ShotArt's fire, star, call, bits, lamp): a torch's fire and a torch thrown (Flames3D), the
## loose bits (View3D.bit_look), the call at the end of a tall figure's blade (TallFigure.calls). Every other look keeps the flat game's pictures.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const PLACE: Vector2i = Vector2i(3, 0)  # from the player's tile


func run() -> Array[String]:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = none()
	var kind: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	_check_bits()
	_check_plates()
	_check_call()
	_check_hours()
	for turned: bool in [true, false] as Array[bool]:
		await _check_fires(turned)
	Village.new_kind = kind
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
	TallSheet._known = kept
	return failures


## From the day to the night and back (Town3D.air_into; the scene's own hours are not in the repository): the sun's strength is the hour's, but how far its shadows are drawn is the
## camera's, which told it before in the same frame: with the scene's 40 units none fell in MA's picture while the hour went on. And the crowns lose the sun's light only as
## the moon's comes.
func _check_hours() -> void:
	var t: Town3D = Town3D.new()
	t.air = {"from": [Vector3(-0.5, 0.8, 0.0), Vector3(-0.9, 0.4, 0.0), Vector3(-0.7, 0.6, 0.0)], "sun/light_energy": [2.0, 3.0, 1.0],
		"sun/directional_shadow_max_distance": [40.0, 40.0, 40.0], "sun/directional_shadow_fade_start": [0.96, 0.96, 0.96]}
	t.from = 1
	t.to = 2
	t.share = 0.5
	for look: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		var sun: DirectionalLight3D = DirectionalLight3D.new()
		sun.directional_shadow_max_distance = 170.0
		sun.directional_shadow_fade_start = 0.5
		add_node(sun)
		t.air_into(Environment.new(), sun, false)
		check_eq(sun.light_energy, 2.0, "half way from the dusk to the night the sun is half as strong")
		var far: Vector2 = Vector2(sun.directional_shadow_max_distance, sun.directional_shadow_fade_start)
		check(far.is_equal_approx(Vector2(170.0, 0.5) if look == MapCam.MA else Vector2(40.0, 0.96)), "and its shadows reach as far as %s: %s" % ["before" if look == MapCam.MA else "the scene has it", far])
	MapCam.use(MapCam.OLD)
	t.free()
	var leaf: String = (load("res://view3d/town/leaf.gdshader") as Shader).code
	check(leaf.contains("* sunny * (1.0 - night);") and leaf.contains("* mass_c * night;") and leaf.contains(", dark, night);") and not leaf.contains("night > 0.0 ?"),
		"a crown's two lights pass into each other")


## A square, or a picture of its own; what heals is seen beside him and not before his face.
func _check_bits() -> void:
	for look: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		for bit: View3D.Bit in [View3D.Bit.LEAF, View3D.Bit.CROSS, View3D.Bit.SPARK, View3D.Bit.PLUS, View3D.Bit.FLY, View3D.Bit.DUST, View3D.Bit.CHIP, View3D.Bit.EMBER] as Array[View3D.Bit]:
			var p: GPUParticles3D = View3D._specks(4, 1.0, 0.1, Color.WHITE, bit)
			var m: Material = (p.draw_pass_1 as QuadMesh).material
			check((m is ShaderMaterial) == look.dotted and (not look.dotted or m == View3D.bit_look(bit)), "bit %d has its picture in whole dots alone" % bit)
			p.free()
		var plain: GPUParticles3D = View3D._specks(4, 1.0, 0.1, Color.WHITE)
		check((plain.draw_pass_1 as QuadMesh).material is StandardMaterial3D, "what is no such bit is a square anywhere")
		plain.free()
		check((Debris3D._fine(View3D.Bit.SPARK) == null) == not look.dotted, "a spark too")
		var plain_puff: QuadMesh = QuadMesh.new()
		check((Debris3D._fine(View3D.Bit.DUST, plain_puff) == plain_puff) == not look.dotted, "and dust off the ground, by the look of now")
		var thrown: Array[Mesh] = [CastFx._cube(1.6, false), CastFx._cube(CastFx.FLAKY - 0.1, true), CastFx._cube(CastFx.DUSTY - 0.1, true), CastFx._cube(CastFx.DUSTY, true)]
		if look.dotted:
			for i: int in thrown.size():
				var its: View3D.Bit = [View3D.Bit.EMBER, View3D.Bit.ASH, View3D.Bit.CHIP, View3D.Bit.DUST][i]
				check(thrown[i] == Debris3D._fine(its), "what a skill throws, %d: a shard of light, a flake, a stone, dust" % i)
		else:
			check(thrown.all(func(m: Mesh) -> bool: return m is BoxMesh), "what a skill throws: cubes elsewhere")
	var bits: Vector2i = Vector2i(ShotArt.sheet("bits").get_size())
	check_eq(bits, Vector2i(8, View3D.Bit.BLOWN + View3D.ROWS[View3D.Bit.BLOWN]) * 15, "a row for each, by speck.gdshader's cells")
	MapCam.use(MapCam.OLD)


## A mesh of px: in the turned look in plates of one colour, not px by px, and yet its faces cover what they did, on every side.
func _check_plates() -> void:
	var rows: PackedStringArray = ["..aab", ".aaab", "aab.b", "aabbb", "..a.."]
	var hues: Dictionary = {"a": Color.RED, "b": Color.BLUE}
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		var full: PackedStringArray = CastFx._finer(CastFx._finer(rows)) if look.dotted else rows
		var one: float = CastFx.PX / 4.0 if look.dotted else CastFx.PX
		var ought: Dictionary[Vector3i, float] = {}
		for y: int in full.size():
			for x: int in full[y].length():
				if full[y][x] == ".":
					continue
				for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
					var by: Vector2i = Vector2i(x, y) + way
					if by.y < 0 or by.y >= full.size() or by.x < 0 or by.x >= full[y].length() or full[by.y][by.x] == ".":
						var side: Vector3i = Vector3i(way.x, -way.y, 0)
						ought[side] = ought.get(side, 0.0) + one * 2.0 * CastFx.PX
				for z: int in [1, -1] as Array[int]:
					ought[Vector3i(0, 0, z)] = ought.get(Vector3i(0, 0, z), 0.0) + one * one
		var arr: Array = CastFx.voxels(rows, hues).surface_get_arrays(0)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var is_: Dictionary[Vector3i, float] = {}
		for i: int in range(0, pos.size(), 3):
			var side: Vector3i = Vector3i(nrm[i].round())
			is_[side] = is_.get(side, 0.0) + (pos[i + 1] - pos[i]).cross(pos[i + 2] - pos[i]).length() / 2.0
		check_eq(is_.size(), 6, "six sides")
		for side: Vector3i in ought:
			var whole: float = is_.get(side, 0.0)
			check(absf(whole - ought[side]) < ought[side] * 0.02, "its side %s is whole (%.5f of %.5f)" % [side, whole, ought[side]])
		var px: int = roundi(ought[Vector3i(0, 0, 1)] / (one * one))
		check(pos.size() < px * 8 if look.dotted else pos.size() >= px * 12, "of far fewer corners than one by one (%d of %d px)" % [pos.size(), px])
	MapCam.use(MapCam.OLD)


## The star of a taunt opens where the blade ends and stays there, though he turns or lowers it; it is over when he is told so.
func _check_call() -> void:
	TallSheet._known[OTHER] = bladed()
	var c: Character = add_node(Character.new()) as Character
	c.class_id = OTHER
	c.animate = false
	c.wields = &"silver"
	c.side = Aim.Sector.EAST
	c.be_tall(true)
	var f: TallFigure = c.tall
	f.set_process(false)
	f.show_now()
	check(not f.cry.visible, "he does not call")
	f.sheet._asked = true
	f.sheet.reads = true
	f.calls(0.0)
	check(not f.cry.visible, "its picture is still being read, so where the blade ends is not known: no star over his head for that")
	f.sheet._asked = false
	f.sheet.reads = false
	var end: Vector2 = f.weapon(true)
	f.calls(0.0)
	check(f.cry.visible and f.cry.frame == 0 and _at(f).distance_to(end) <= TallSheet.DOT, "a star at the blade's end (%s, %s)" % [_at(f), end])
	c.side = Aim.Sector.WEST
	f.show_now()
	f.calls(0.5)
	check(f.cry.frame == TallFigure.CALL_FRAMES / 2 and _at(f).distance_to(end) <= TallSheet.DOT, "it stays where it opened (%s)" % _at(f))
	f.calls(1.0)
	check_eq(f.cry.frame, TallFigure.CALL_FRAMES - 1, "its last picture")
	f.calls(-1.0)
	check(not f.cry.visible, "and it is over")
	c.wields = &"none"
	c.side = Aim.Sector.SOUTH
	f.show_now()
	f.calls(0.0)
	check(_at(f).is_equal_approx(Vector2(0.0, -HIGH * TallSheet.DOT - TallFigure.CALL_OVER)), "with no blade to hold up it is over his head (%s)" % _at(f))
	_end(c)
	_check_caller()
	TallSheet._known[OTHER] = null


static func _at(f: TallFigure) -> Vector2:
	return f.transform.basis_xform(f.cry.position)


## The fight tells him to, and leaves the strip's pillar out; what is on the ground stays. A small body has the strip.
func _check_caller() -> void:
	MapCam.use(MapCam.MA)
	var data: WorldData = C.open_world(Vector2i(40, 30))
	for tall: bool in [true, false] as Array[bool]:
		var a: Arena = K.kind_arena(data)
		var root: Node2D = add_node(Node2D.new()) as Node2D
		var entities: Node2D = Node2D.new()
		root.add_child(entities)
		var view: CombatView = CombatView.new()
		root.add_child(view)
		view.setup(a, entities)
		var p: Player = Player.new()
		p.setup(data, OTHER, C.feet(Vector2i(20, 15)))
		entities.add_child(p)
		p.set_process(false)
		p.character.wields = &"silver"
		p.character.be_tall(tall)
		var b: Arena.Burst = Arena.Burst.new()
		b.id = 5
		b.kind = Arena.BurstKind.TAUNT
		b.radius = 64.0
		b.owner_id = p.get_instance_id()
		b.age = Config.SKILL_BURST_TICKS / 2
		a.bursts.append(b)
		view._sync_bursts()
		var strip: Sprite2D = view.bursts[5].get_node(^"Sprite") as Sprite2D
		check(strip.visible != tall and view.burst_grounds.has(5), "%s: the pillar, or his own light; the ring either way" % tall)
		if tall:
			check(p.character.tall.cry.visible and p.character.tall.cry.frame == TallFigure.CALL_FRAMES / 2, "half of its time, half of its pictures")
		a.bursts.clear()
		view._sync_bursts()
		check(view.bursts.is_empty() and (not tall or not p.character.tall.cry.visible), "over with the burst")
		_end(root)
	MapCam.use(MapCam.OLD)


## A torch put down and one in the air: in whole dots their fire is Flames3D's and nowhere else, where the solid's wick is; else it is on the card.
func _check_fires(turned: bool) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--class=" + WHO, "--test-no-spawns", "--test-no-creatures"] + ["--look=ma" if turned else "--look=old"]))
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(4)
	var w: GameWorld = main.current_world()
	var c: Vector2i = Aim.feet_cell(main.player.sim_position) + PLACE
	w.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TORCH)
	w.fixtures.update_cell(c)
	var on: Rect2i = Rect2i(c + Vector2i(3, -4), Config.RELIC_BENCH_FOOTPRINT)
	w.data.put_placeable(on, WorldData.PLACEABLE_RELIC)
	for x: int in on.size.x:
		for y: int in on.size.y:
			w.fixtures.update_cell(on.position + Vector2i(x, y))
	main.torch_out = TorchThrow.Flight.new(w, Combat.body_point(main.player.sim_position), c + Vector2i(0, 3))
	await await_frames(4)
	var node: Node2D = w.fixtures.nodes.get(c, null)
	if not check(node != null and view.cards._of.has(node), "setup: a torch stands there"):
		_leave(main, view)
		return
	var card: Cards3D.Card = view.cards._of[node]
	var fire: Sprite2D = node.get_node(^"Flame") as Sprite2D
	var flying: Sprite2D = main.torch_out.node.get_node(^"Sprite") as Sprite2D
	check(card.body.visible, "it is a solid")
	if not turned:
		check(view.flames.burning.is_empty() and not view.flames.visible and card.flames.is_empty() and card.cell >= 0 and fire.visibility_layer == 1 and flying.visible, "the flat game's fire, on its card")
		_leave(main, view)
		return
	check(view.flames.visible and view.flames.burning.size() == view.cards.fires().size() + view.flames.candles.size() and view.cards.fires().size() >= 2, "both burn, and the candles of the rare zone's stones (%d)" % view.flames.burning.size())
	check(fire.visibility_layer != 1 and card.cell < 0 and not card.mesh.visible and not flying.visible, "and on no card: the torch needs none any more")
	check(int(view.flames.looks[0].r) >= Flames3D.THROWN, "the one in the air first")
	check((view._flies.draw_pass_1 as QuadMesh).material == View3D.bit_look(View3D.Bit.FLY), "and the fireflies are fireflies")
	var i: int = view.cards.fires().find(card)
	var up: Vector3 = Vector3(0.0, Flames3D.FOOT / cos(MapCam.now.angle) * Ground3D.PX, 0.0)
	check(view.flames.burning[i].origin.is_equal_approx(card.wicks[0] + up) and view.flames.looks[i].r < Flames3D.FRAMES and view.flames.looks[i].g == 0.0,
		"on its wick, in its own colour (%s)" % view.flames.looks[i])
	var body: AABB = card.body.transform * card.body.mesh.get_aabb()
	var foot: Vector3 = view.flames.burning[i].origin - up
	check(foot.y > body.position.y + body.size.y * 0.5 and foot.y < body.end.y + 0.3 * Ground3D.PX, "at its head (%.2f of %.2f .. %.2f)" % [foot.y, body.position.y, body.end.y])
	check(absf((foot - body.get_center()).dot(MapCam.now.turned(Vector3.RIGHT))) < 3.0 * Ground3D.PX, "and over it, not beside it (%s)" % (foot - body.get_center()))
	var n: int = 1
	for item: StringName in CrystalLight.COLOURS:
		w.fixtures._colour_flame(c, item)
		view.flames.follow(view.cards)
		check_eq(int(view.flames.looks[i].g), n, "in %s's hue" % item)
		n += 1
	await _check_others(view, w, on, Arena.spawn_feet(c + Vector2i(0, 5)))
	main.land_torch()
	w.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE)
	w.fixtures.update_cell(c)
	await await_frames(3)
	check(not view.cards.fires().has(card), "taken up, it burns no more")
	var f: TorchThrow.Flight = TorchThrow.Flight.new(w, Combat.body_point(main.player.sim_position), c + Vector2i(6, 0))  # one that this test alone moves
	var cells: Dictionary[int, bool] = {}
	var beside: float = 0.0
	var low: float = INF
	for i_step: int in 5:
		for tick: int in 3:
			f.step()
		await await_frames(2)
		cells[int(view.flames.looks[0].r)] = true
		var by: Vector3 = view.flames.burning[0].origin - view.ground.at(f.node.position)
		beside = maxf(beside, absf(by.dot(MapCam.now.turned(Vector3.RIGHT))))
		low = minf(low, by.y)
	var least: int = cells.keys().min()
	check(cells.size() >= 3 and least >= Flames3D.THROWN, "it turns as it flies (%s)" % [cells.keys()])
	check(beside < 0.2 and low > 0.2, "over the ground it is thrown across (%.2f aside, %.2f up)" % [beside, low])
	f.gone()
	_leave(main, view)


## The candle of the relic bench on `bench`, the evening's pot at `at` and a heretics' shrine beyond it: each of their fires is on its own place of the solid.
func _check_others(view: View3D, w: GameWorld, bench: Rect2i, at: Vector2) -> void:
	var right: Vector3 = MapCam.now.turned(Vector3.RIGHT)
	var c: Cards3D.Card = view.cards._of.get(w.fixtures.nodes.get(bench.position))
	if check(c != null and c.wicks.size() == 1 and _burn(view, c) == [Flames3D.CANDLE], "the candle burns (%s)" % [_burn(view, c) if c != null else []]):
		check(c.cell < 0 and absf((c.body.transform * c.body.mesh.get_aabb()).end.y - c.wicks[0].y) < 0.3 * Ground3D.PX, "on its candle's very top, and on no card")
	var pot: EveningPot = EveningPot.new()
	pot.show(true, w.entities, w.data)
	if check(is_instance_valid(pot.view), "setup: there is a place for the pot"):
		pot.view.position = at
		await await_frames(3)
		c = view.cards._of.get(pot.view)
		if check(c != null and _burn(view, c) == [Flames3D.HEARTH], "the pot's fire burns"):
			var off: Vector3 = c.wicks[0] - c.body.transform * Vector3(0.0, 0.0, -6.5 * Ground3D.PX)
			check(absf(off.dot(right)) < 1.0 * Ground3D.PX and off.dot(MapCam.now.turned(Vector3.BACK)) > 2.0 * Ground3D.PX, "under it and before the logs, from here too (%s px)" % (off / Ground3D.PX))
	pot.hide()
	var shrine: Rect2i = Rect2i(Vector2i((at / Config.TILE).floor()) + Vector2i(3, 0), Config.SHRINE_FOOTPRINT)
	w.data.put_placeable(shrine, WorldData.PLACEABLE_SHRINE)
	w.fixtures.update_cell(shrine.position)
	await await_frames(3)
	c = view.cards._of.get(w.fixtures.nodes.get(shrine.position))
	if check(c != null and _burn(view, c) == [Flames3D.HERESY, Flames3D.HERESY, Flames3D.HERESY_SMALL], "a shrine's three burn"):
		var box: AABB = (c.body.transform * c.body.mesh.get_aabb()).grow(0.5 * Ground3D.PX)
		check(box.has_point(c.wicks[0]) and box.has_point(c.wicks[1]) and box.has_point(c.wicks[2]), "on it")
		check_eq(c.body.get_instance_shader_parameter(&"veils"), 2.0, "who stands behind it is seen through a hole no larger than he is")
		check(FileAccess.get_file_as_string("res://view3d/solid.gdshaderinc").contains("mix(by, body_at(w, cam, hero), veils - 1.0)"), "which is what the shader makes of a 2")
		var behind: Vector2 = c.node.position + MapCam.now.on_map(Vector2(0.0, -14.0))
		var foe: HereticSim = view.main.arena_here().spawn_heretic(behind + MapCam.now.on_map(Vector2(20.0, 0.0)), HereticSim.HOUND)
		for i: int in 60:
			if not view.cards.foes_at().is_empty():
				break
			await await_frames(1)
		check_eq(view.cards.foes_at().size(), 1, "setup: one foe is drawn")
		var was: Vector2 = view.cards.hero_at
		for row: Array in [[behind, 1.0], [behind + MapCam.now.on_map(Vector2(-60.0, 0.0)), 2.0], [behind, 1.0]]:
			view.cards.hero_at = row[0]
			view.cards._open_wide(c, c.node.position, 1.0)
			check_eq(c.body.get_instance_shader_parameter(&"veils"), row[1], "as wide as a wall's while a foe is behind it beside him (%s)" % [row])
		view.main.arena_here().heretics.erase(foe)
		await await_frames(3)
		view.cards.hero_at = behind
		view.cards._open_wide(c, c.node.position, 1.0)
		check_eq(c.opens, 2.0, "and no wider once that is gone")
		view.cards.hero_at = was
		check_eq(view.cards._veils(BoxMesh.new()), 0.0, "what is low has none")
		check(c.wicks[0].dot(right) < c.wicks[2].dot(right) and c.wicks[2].dot(right) < c.wicks[1].dot(right) and c.wicks[2].y > c.wicks[0].y + 0.3, "two beside and one over them")


## What burns on the wicks of `c`: the first picture of each.
func _burn(view: View3D, c: Cards3D.Card) -> Array[int]:
	var out: Array[int] = []
	var up: Vector3 = Vector3(0.0, Flames3D.FOOT / cos(MapCam.now.angle) * Ground3D.PX, 0.0)
	for at: Vector3 in c.wicks:
		for i: int in view.flames.burning.size():
			if view.flames.burning[i].origin.is_equal_approx(at + up):
				out.append(int(view.flames.looks[i].r) / Flames3D.FRAMES * Flames3D.FRAMES)
	return out


func _leave(main: Main, view: View3D) -> void:
	main.remove_child(view)
	view.free()
	_end(main)
