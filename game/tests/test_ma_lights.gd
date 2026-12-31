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
	_check_call()
	for turned: bool in [true, false] as Array[bool]:
		await _check_fires(turned)
	Village.new_kind = kind
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
	TallSheet._known = kept
	return failures


## A square, or a picture of its own; what heals is seen beside him and not before his face.
func _check_bits() -> void:
	for look: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		for bit: View3D.Bit in [View3D.Bit.LEAF, View3D.Bit.CROSS, View3D.Bit.SPARK, View3D.Bit.PLUS] as Array[View3D.Bit]:
			var p: GPUParticles3D = View3D._specks(4, 1.0, 0.1, Color.WHITE, bit)
			var m: Material = (p.draw_pass_1 as QuadMesh).material
			check((m is ShaderMaterial) == look.dotted and (not look.dotted or m == View3D.bit_look(bit)), "bit %d has its picture in whole dots alone" % bit)
			p.free()
		var plain: GPUParticles3D = View3D._specks(4, 1.0, 0.1, Color.WHITE)
		check((plain.draw_pass_1 as QuadMesh).material is StandardMaterial3D, "what is no such bit is a square anywhere")
		plain.free()
		check((Debris3D._fine(View3D.Bit.SPARK) == null) == not look.dotted, "a spark too")
	var bits: Vector2i = Vector2i(ShotArt.sheet("bits").get_size())
	check_eq(bits, Vector2i(8, View3D.Bit.PLUS + 1) * 15, "a row for each, by speck.gdshader's cells")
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
	_check_candle(view, w)
	await _check_pot(view, w, Arena.spawn_feet(c + Vector2i(0, 5)))
	if not turned:
		check(view.flames.burning.is_empty() and not view.flames.visible and card.flame == null and card.cell >= 0 and fire.visibility_layer == 1 and flying.visible, "the flat game's fire, on its card")
		_leave(main, view)
		return
	check(view.flames.visible and view.flames.burning.size() == view.cards.fires().size() and view.flames.burning.size() >= 2, "both burn (%d)" % view.flames.burning.size())
	check(fire.visibility_layer != 1 and card.cell < 0 and not card.mesh.visible and not flying.visible, "and on no card: the torch needs none any more")
	check(int(view.flames.looks[0].r) >= Flames3D.THROWN, "the one in the air first")
	var i: int = view.cards.fires().find(card)
	var up: Vector3 = Vector3(0.0, Flames3D.FOOT / cos(MapCam.now.angle) * Ground3D.PX, 0.0)
	check(view.flames.burning[i].origin.is_equal_approx(card.wick + up) and view.flames.looks[i].r < Flames3D.FRAMES and view.flames.looks[i].g == 0.0,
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


## The candle of the relic bench burns on its wick, seen from the front or from a corner: the flame is the flat game's picture, the candle a solid.
func _check_candle(view: View3D, w: GameWorld) -> void:
	for n: Node2D in w.fixtures.nodes.values():
		if n.name.begins_with("RelicBench"):
			var c: Cards3D.Card = view.cards._of.get(n)
			if not check(c != null and c.body.visible and c.wick.is_finite(), "setup: the bench is a solid"):
				return
			var f: Sprite2D = n.get_node(^"Flame") as Sprite2D
			var off: Vector3 = view.cards.spot(c, f.position + Vector2(2.0, 7.0)) - c.wick
			var look: MapCam = MapCam.now
			check(absf(off.dot(look.turned(Vector3.RIGHT))) < 1.0 * Ground3D.PX and absf(off.y * cos(look.angle) - off.dot(look.turned(Vector3.BACK)) * sin(look.angle)) < 2.0 * Ground3D.PX,
				"its flame is on its candle (%s px)" % (off / Ground3D.PX))
			return
	check(false, "setup: a relic bench stands there")


## The evening's pot at `at`: its fire, which stands before the logs, is under the pot from wherever it is seen.
func _check_pot(view: View3D, w: GameWorld, at: Vector2) -> void:
	var pot: EveningPot = EveningPot.new()
	pot.show(true, w.entities, w.data)
	if not check(is_instance_valid(pot.view), "setup: there is a place for the pot"):
		return
	pot.view.position = at
	await await_frames(3)
	var c: Cards3D.Card = view.cards._of.get(pot.view)
	if check(c != null and c.body.visible, "setup: the pot is a solid"):
		var off: Vector3 = view.cards.spot(c, EveningPot.FIRE_AT - EveningPot.FOOT + Vector2(6.5, 8.0)) - c.body.transform * Vector3(0.0, 0.0, -6.5 * Ground3D.PX)
		check(absf(off.dot(MapCam.now.turned(Vector3.RIGHT))) < 1.0 * Ground3D.PX and off.dot(MapCam.now.turned(Vector3.BACK)) > 2.0 * Ground3D.PX, "its fire is under it and before the logs (%s px)" % (off / Ground3D.PX))
	pot.hide()
	await await_frames(3)


func _leave(main: Main, view: View3D) -> void:
	main.remove_child(view)
	view.free()
	_end(main)
