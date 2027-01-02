extends "res://tests/test_tall_folk.gd"
## A foe before this machine's player who hides more than so much of him is see-through, whatever kind he is, and the player is drawn before him (Cards3D._veil,
## TallView.hides). By sheets of plain colours, as in test_tall: a figure is a box of 31 x 88 dots, of which a px of the ground before the player leaves two rows free.


func run() -> Array[String]:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = none()
	var kind_was: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	_check_share()
	await _check_seen()
	Village.new_kind = kind_was
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
	TallSheet._known = kept
	for flag: Array in [["0", 0.0], ["0.7", 0.7]]:
		check_eq(CliOptions.parse(PackedStringArray(["--test-see-through=%s" % flag[0]])).test_see_through, flag[1], "--test-see-through")
	check(not CliOptions.parse(PackedStringArray(["--test-see-through=1.5"])).errors.is_empty(), "no more than all of him")
	return failures


## Two feet and what is over them (test_tall's picture), by the px.
func _check_share() -> void:
	var one: TallFoe = TallFoe.new(TallSheet.made(picture(foe()), foe(), "test", true))
	var him: TallFoe = TallFoe.new(TallSheet.made(picture(foe()), foe(), "test", true))
	for v: TallFoe in [one, him] as Array[TallFoe]:
		add_node(v)
	check(him.seen().size() > 100, "his body is there (%d points)" % him.seen().size())
	check_eq(one.hides(him, Vector2.ZERO), 1.0, "right before him: all of him")
	var idle: TallSheet.Move = one.sheet.moves[TallSheet.IDLE]
	for side: int in [Aim.Sector.SOUTH, Aim.Sector.EAST, Aim.Sector.WEST, Aim.Sector.NORTH_WEST] as Array[int]:
		one.put(idle, 0, side, TallSheet.NONE, Vector2.ZERO)
		for by: Vector2 in [Vector2(0, 5), Vector2(3, 0), Vector2(-3, 0), Vector2(4, 11), Vector2(-2, -4)] as Array[Vector2]:
			var truly: float = _truly(one, him, by)
			check(absf(one.hides(him, by) - truly) < 0.08 and truly > 0.1, "looking to %d, %s from him: %.2f, by the dot %.2f" % [side, by, one.hides(him, by), truly])
	check_eq([one.hides(him, Vector2(9, 0)), one.hides(him, Vector2(0, 23))], [0.0, 0.0], "beside him, under him: nothing")
	him.put(him.sheet.moves[TallActs.HURT], 0, Aim.Sector.SOUTH, TallSheet.NONE, Vector2(40, 0))
	check(one.hides(him, Vector2.ZERO) < 0.1 and one.hides(him, Vector2(10, 0)) > 0.8, "by where he is seen now, thrown 40 dots aside")
	var waits: TallFoe = TallFoe.new(TallSheet.made(picture(foe()), foe(), "test", true))
	waits.sheet.solid = null
	check_eq([waits.hides(him, Vector2.ZERO), one.hides(waits, Vector2.ZERO)], [0.0, 0.0], "a sheet that is still looked at hides nobody")
	waits.free()


## The same, each dot of him asked.
func _truly(one: TallView, him: TallView, by: Vector2) -> float:
	var n: int = 0
	var all: int = 0
	var img: Image = him.sheet.texture.get_image()
	var other: Image = one.sheet.texture.get_image()
	for y: int in PIC.y:
		for x: int in PIC.x:
			if img.get_pixelv(Vector2i(him.body().region_rect.position) + Vector2i(x, y)).a < 0.5:
				continue
			all += 1
			var on: Vector2 = him.transform * (him.body().position + Vector2(x + 0.5, y + 0.5)) - by
			var there: Vector2 = one.transform.affine_inverse() * on - one.body().position
			n += int(Rect2(Vector2.ZERO, PIC).has_point(there) and other.get_pixelv(Vector2i(one.body().region_rect.position + there)).a > 0.5)
	return float(n) / all


func _check_seen() -> void:
	TallSheet._known["cleric"] = _made(foe())
	TallSheet._known[FOE] = _made(foe())
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--class=cleric", "--test-no-spawns", "--test-no-creatures", "--look=ma"]))
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(4)
	var p: Player = main.player
	p.local_input = false
	var a: Arena = main.arena_here()
	var sims: Array[HereticSim] = []
	for i: int in 3:
		sims.append(a.spawn_heretic(p.sim_position + MapCam.now.on_map(Vector2(100.0 + 20.0 * i, 60.0)), HereticSim.KNIFE))
	await _both(60)  # they come up out of nothing
	main.process_mode = Node.PROCESS_MODE_DISABLED
	TickWay.part = 1.0  # they are moved, and no tick goes by
	var cards: Cards3D = view.cards
	var his: Cards3D.Card = cards._of[p]
	var foes: Array[Cards3D.Card] = []
	for h: HereticSim in sims:
		foes.append(cards._of[main.combat_views[main.current_map].heretics[h.id]])
	if not check(his.tall and foes.all(func(c: Cards3D.Card) -> bool: return c.tall), "setup: all have figures"):
		return
	var far: Vector2 = Vector2(100, 60)
	_stand(cards, foes, [far, far, far])
	check(foes.all(func(c: Cards3D.Card) -> bool: return c.veil == 1.0) and his.fore == 0.0, "nobody before him: all are whole")
	(foes[0].node as Node2D).position = cards.hero_at + MapCam.now.on_map(Vector2(0, 4))
	var seen: Array[float] = []
	for tick: int in 20:
		cards.follow(cards.hero_at, 1.0 / Config.NET_TICK_RATE)
		seen.append(foes[0].veil)
	var from: int = int(Cards3D.HIDES_TICKS)
	check(seen[from - 1] == 1.0 and seen[from + 1] < 1.0 and seen[from + 3] < seen[from + 1] and seen[from + 3] > 0.6 and seen[-1] == Cards3D.VEIL,
		"one comes to stand before him: he thins out over some ticks (%s)" % [seen])
	check(his.fore > 0.0 and foes[0].fore == 0.0 and _depth(his) > _depth(foes[0]), "and the player is drawn before him")
	var h: Heretic = foes[0].node
	check_eq(foes[0].whole, (h.bar_y() - foes[0].box.position.y) * foes[0].fine, "but the marks over his head are whole")
	check_eq(foes[0].mesh.get_instance_shader_parameter(&"veil"), Vector2(foes[0].veil, foes[0].whole), "and so it is drawn")
	check_eq(foes[0].there, 1.0, "his outline and his shadow are not thinned")
	var drawn: ShaderMaterial = foes[0].mesh.material_override as ShaderMaterial
	var inside: ShaderMaterial = drawn.next_pass as ShaderMaterial
	check(drawn.shader == cards._sheet_mat.shader and inside.shader == Cards3D.clear() and inside.next_pass == cards._sheet_mat.next_pass, "what is within is drawn half clear, not as a net")
	check(Cards3D.clear().code.contains("#define WITHIN\n") and Cards3D.clear().code.contains("depth_draw_never"), "by the same shader, which hides nothing behind it")
	check(Cards3D.clear().code.contains("stencil_mode write, compare_always, 2;"), "and leaves the folk's mark: what is laid over the ground next to him and not over him stays off him")
	check_eq(inside.get_shader_parameter(&"sheet"), cards.sheet.get_texture(), "of the same picture")
	check(foes[0].whole > 0.0 and h.bar.get_parent() == h and h.bar.modulate.a == 1.0 and h.modulate.a == 1.0, "and his bar")
	for struck: bool in [true, false] as Array[bool]:
		foes[0].figure.modulate = Player.HIT_FLASH if struck else Color.WHITE
		cards.follow(cards.hero_at, 1.0 / Config.NET_TICK_RATE)
		check_eq(foes[0].mesh.get_instance_shader_parameter(&"veil"), Vector2(1.0 if struck else Cards3D.VEIL, foes[0].whole), "struck he flashes whole, and is see-through again after it (%s)" % struck)
	_stand(cards, foes, [Vector2(0, 20), far, far])
	check_eq(foes[0].veil, Cards3D.VEIL, "a little farther before him, still over half of him: he stays so")
	_stand(cards, foes, [Vector2(0, 30), far, far])
	check(foes[0].veil == 1.0 and his.fore == 0.0 and foes[0].mesh.material_override == cards._sheet_mat, "farther: whole again")
	check_eq(foes[0].mesh.get_instance_shader_parameter(&"veil"), Vector2(1.0, foes[0].whole), "and drawn so")
	_stand(cards, foes, [Vector2(0, 20), far, far])
	check_eq(foes[0].veil, 1.0, "and there he is whole who comes from there")
	for pass_by: int in 3:
		for tick: int in 9:
			(foes[0].node as Node2D).position = cards.hero_at + MapCam.now.on_map(Vector2(0, 4) if tick < 7 else Vector2(20, 4))
			foes[0].at = (foes[0].node as Node2D).position
			cards.follow(cards.hero_at, 1.0 / Config.NET_TICK_RATE)
			check_eq(foes[0].veil, 1.0, "who only leaps past before him is whole")
	for off: Vector2 in [Vector2(0, -4), Vector2(12, 4)] as Array[Vector2]:
		_stand(cards, foes, [off, far, far])
		check_eq(foes[0].veil, 1.0, "%s of him: he hides nothing" % off)
	# two before him, and one beside between them, who hides nothing
	_stand(cards, foes, [Vector2(0, 8), Vector2(2, 3), Vector2(14, 5)])
	check_eq(foes.map(func(c: Cards3D.Card) -> float: return c.veil), [Cards3D.VEIL, Cards3D.VEIL, 1.0], "both who hide him")
	check(_depth(his) > _depth(foes[0]) and _depth(his) > _depth(foes[1]) and _depth(foes[2]) > _depth(his) and _depth(foes[0]) > _depth(foes[1]),
		"he is before both, the third before him, as he stands")
	var tile: Vector2i = Vector2i((cards.hero_at / Config.TILE).floor())
	view.world.data.blockers[tile] = true
	_stand(cards, foes, [Vector2(0, 8), far, far])
	check_eq(foes[0].veil, 1.0, "with a wall between them that hides him, the foe is whole")
	view.world.data.blockers.erase(tile)
	_check_roof(cards, his, foes)
	_check_trunk(cards, his, foes)
	_check_pillar(cards, his, foes)
	p.visible = false
	_stand(cards, foes, [Vector2(0, 8), far, far])
	check_eq(foes[0].veil, 1.0, "nobody to be hidden")
	p.visible = true
	main.process_mode = Node.PROCESS_MODE_INHERIT
	TickWay.part = -1.0
	main.remove_child(view)
	view.free()
	main.get_parent().remove_child(main)
	main.free()


## Behind a roof of the village (Roofs) what it hides of him shows through it, and of the foes by him, and every warning on the ground is drawn over it. The village's own
## art is no part of the repository: an empty one is moved instead, so that he stands where he is asked to.
func _check_roof(cards: Cards3D, his: Cards3D.Card, foes: Array[Cards3D.Card]) -> void:
	var far: Vector2 = Vector2(150, 60)
	var at: Vector3 = cards.ground.at(cards.hero_at)
	cards.town = Town3D.new()
	cards.town.roofs = Roofs.ALL & ~(1 << Roofs.TOWER)
	var inn: Vector3 = Vector3(Roofs.AT[2].x, 0.0, Roofs.AT[2].y)
	var back: Vector3 = Vector3(MapCam.now.back().x, 0.0, MapCam.now.back().z).normalized()
	for near: bool in [true, false] as Array[bool]:
		cards.town.position = at - inn + back * (3.0 if near else -3.5)
		_stand(cards, foes, [Vector2(10, -2), far, far])
		check_eq(cards._past, Roofs.PAST if near else 0.0, "%s the inn: what warns is drawn over its roof" % ("behind" if near else "before"))
		check_eq([his.roofed, foes[0].roofed, foes[1].roofed], [near, near, false], "he shows through it, and a foe by him; no foe far away")
		check_eq([his.mesh.sorting_offset, foes[0].mesh.sorting_offset], [Cards3D.SHOWN.y, Cards3D.SHOWN.x] if near else [0.0, 0.0], "over the pools under him, his own shape the last")
		check_eq(his.mesh.material_override, cards._roofed_mats[0] if near else cards._sheet_mat, "and so it is drawn")
		if near:
			check(foes[0].mesh.material_overlay == null, "his shape by night is not drawn over it too")
		else:
			check_eq(foes[0].mesh.material_overlay, cards._behind, "his shape by night as anywhere")
		check_eq(his.fore, 0.0, "who sticks out from behind it is as he is anywhere")
	cards.town.position = at - Vector3(Roofs.AT[9].x, 1.2, Roofs.AT[9].y) + back * 2.5
	_stand(cards, foes, [far, far, far])
	check(not his.roofed, "a bell tower that is not built yet hides nobody")
	check(Roofs.behind(at - cards.town.position, Roofs.ALL) > 0.9, "a built one does")
	cards.town.position = at - inn + back * 3.0
	_stand(cards, foes, [Vector2(0, 8), far, far])
	check(foes[0].veil == Cards3D.VEIL and foes[0].roofed, "setup: a foe stands before him there")
	check_eq(foes[0].mesh.get_instance_shader_parameter(&"veil"), Vector2(1.0, foes[0].whole), "he is not thinned to an outline with nothing in it")
	cards.town.roofs = Roofs.ALL & ~(1 << 2)
	_stand(cards, foes, [Vector2(10, -2), far, far])
	check(not his.roofed and not foes[0].roofed and cards._past == 0.0, "where no inn stands yet there is no roof")
	_check_posts(cards, his, foes, at)
	cards.town.roofs = Roofs.ALL
	# a foe at the end of what is near him, behind a roof all the while: he shows until he is well past it
	_stand(cards, foes, [far, far, far])
	var to: Array[Vector2] = []
	for i: int in 360:
		var side: Vector2 = Vector2.from_angle(deg_to_rad(i)) * Cards3D.ROOF_NEAR
		if to.is_empty() and ([0.95, 1.05, 1.2] as Array[float]).all(func(k: float) -> bool: return cards._behind_roof(cards.hero_at + side * k)):
			to.append(side)
	if check(not to.is_empty(), "setup: a way along which all is behind roofs"):
		var seen: Array[bool] = []
		for k: float in [1.05, 0.95, 1.05, 1.2] as Array[float]:
			(foes[0].node as Node2D).position = cards.hero_at + to[0] * k
			foes[0].at = (foes[0].node as Node2D).position
			cards.follow(cards.hero_at, 1.0)
			seen.append(foes[0].roofed)
		check_eq(seen, [false, true, true, false] as Array[bool], "no flicker at the end of it")
	MapCam.now.dotted = false
	_stand(cards, foes, [far, far, far])
	check(not his.roofed and cards._past == 0.0, "only where the picture is of whole dots: else a window is opened")
	MapCam.now.dotted = true
	cards.town.free()
	cards.town = null
	_stand(cards, foes, [far, far, far])
	check(not his.roofed and cards._past == 0.0, "and only in the village")
	for m: ShaderMaterial in cards._roofed_mats:
		var over: ShaderMaterial = m.next_pass as ShaderMaterial
		check(m.shader == cards._sheet_mat.shader and over.shader == Cards3D.through(), "him himself, and over the roof what is hidden of him")
		check_eq(over.get_shader_parameter(&"sheet"), cards.sheet.get_texture(), "of the same picture")
	check_eq((cards._roofed_mats[1].next_pass as ShaderMaterial).get_shader_parameter(&"edge_tint"), Cards3D.FOE_EDGE, "a foe's edge is red, as it is by night")
	var code: String = Cards3D.through().code
	check(code.contains("stencil_mode read, compare_not_equal, 2;") and code.contains("depth_test_inverted") and code.contains("#define THROUGH 0.80\n"), "only where he is not seen anyway, and something stands well before him")
	for path: String in ["burning_ground.gdshader", "pool.gdshader", "our_blow.gdshader", "our_ring.gdshader", "deep/warn.gdshaderinc"]:
		check(FileAccess.get_file_as_string("res://view3d/" + path).contains(" + past_roof"), "%s is drawn over the roof too" % path)
		if path != "deep/warn.gdshaderinc":
			check(FileAccess.get_file_as_string("res://view3d/" + path).contains("stencil_mode read, compare_not_equal, 2;"), "%s: but not over the folk" % path)


## The same behind what is no building: a pier of the gate hid all of him. Where each stands is told here again, its middle and how high it is: one step behind it he shows, before it, beside it
## and where it is too low to reach him in the picture he is as anywhere, and there is no arch before the altar's second tier. `at`: where he is.
func _check_posts(cards: Cards3D, his: Cards3D.Card, foes: Array[Cards3D.Card], at: Vector3) -> void:
	var far: Vector2 = Vector2(150, 60)
	var away: Array[Vector2] = [far, far, far]
	var back: Vector3 = Vector3(MapCam.now.back().x, 0.0, MapCam.now.back().z).normalized()
	var side: Vector3 = back.cross(Vector3.UP)
	var posts: Dictionary[String, Vector3] = {"the gate's western pier": Vector3(-0.8, 2.95, 20.05), "the gate's eastern pier": Vector3(3.75, 2.95, 20.05), "the arch": Vector3(9.0, 2.5, 13.4),
		"the wayside shrine": Vector3(-11.6, 1.75, 2.0), "the board": Vector3(8.5, 1.8, 5.3), "the well": Vector3(17.5, 1.9, 6.9), "the haystack": Vector3(-21.0, 1.8, 0.8)}
	cards.town.roofs = 0
	for who: String in posts:
		var post: Vector3 = posts[who]
		var foot: Vector3 = Vector3(post.x, 0.0, post.z)
		var seen: Array[bool] = []
		for off: Vector3 in [back * 1.6, back * -1.8, back * 1.6 + side * 3.6, back * (post.y * 1.732 + 2.5)] as Array[Vector3]:
			cards.town._tier = 1
			cards.town.position = at - foot + off
			_stand(cards, foes, away)
			seen.append(his.roofed)
			check_eq(cards._past, Roofs.PAST if his.roofed else 0.0, "%s: what warns is drawn over it as well" % who)
		check_eq(seen, [true, false, false, false] as Array[bool], "%s: behind it, before it, beside it, far behind it" % who)
		cards.town._tier = 0
		cards.town.position = at - foot + back * 1.6
		_stand(cards, foes, away)
		check_eq(his.roofed, who != "the arch", "%s before the altar's second tier" % who)


## With the trunk of a tree of the field right before him, or a little to a side, what it hides of him is drawn over it; two tiles behind it and before it not.
func _check_trunk(cards: Cards3D, his: Cards3D.Card, foes: Array[Cards3D.Card]) -> void:
	var far: Vector2 = Vector2(150, 60)
	var d: WorldData = cards.data
	var me: Vector2i = Aim.cell_of(cards.hero_at)
	var was: Dictionary[Vector2i, int] = {}
	for y: int in range(-4, 5):
		for x: int in range(-4, 5):
			var c: Vector2i = me + Vector2i(x, y)
			was[c] = d.get_value(WorldData.Layer.PLACEABLE, c)
			d.set_value(WorldData.Layer.PLACEABLE, c, 0)
	var rows: Dictionary[Vector2i, bool] = {Vector2i(1, 1): true, Vector2i(1, 0): true, Vector2i(2, 2): false, Vector2i(2, 0): false, Vector2i(-1, -1): false, Vector2i(2, -2): false}
	for off: Vector2i in rows:
		var c: Vector2i = me + off
		d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TREE)
		_stand(cards, foes, [Vector2(4, -4), far, far])
		check_eq([his.roofed, foes[0].roofed, cards._past], [rows[off], false, 0.0], "a tree %s tiles from him: whether he shows through it, he alone" % off)
		d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_STUMP)
		_stand(cards, foes, [far, far, far])
		check(not his.roofed, "a stump hides nobody")
		d.set_value(WorldData.Layer.PLACEABLE, c, 0)
	d.set_value(WorldData.Layer.PLACEABLE, me + Vector2i(1, 1), WorldData.PLACEABLE_TREE)
	d.set_value(WorldData.Layer.PLACEABLE, me + Vector2i(1, 0), WorldData.PLACEABLE_WORKBENCH)
	_stand(cards, foes, [far, far, far])
	check(not his.roofed, "nor does he show through a tree with a workbench before him too: he would be drawn over the bench")
	for c: Vector2i in was:
		d.set_value(WorldData.Layer.PLACEABLE, c, was[c])
	check_has(Cards3D.through().code, "float himself = past_roof + by_stone > 0.0 ? 0.0 : 1.0;", "over a trunk he is himself, over a roof a dark shape")


## Behind a pillar of a wide dungeon whoever it may hide shows through it, dark with an edge, friend or foe; before it, beside it and far behind it nobody does.
func _check_pillar(cards: Cards3D, his: Cards3D.Card, foes: Array[Cards3D.Card]) -> void:
	var far: Vector2 = Vector2(150, 60)
	var me: Vector2i = Aim.cell_of(cards.hero_at)
	cards.deep = Deep3D.new()
	cards.deep.plan = DeepPlan.new(DungeonGen.generate(3, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON]), null, DeepPlan.Buried.new())
	var rows: Dictionary[Vector2i, bool] = {Vector2i(1, 1): true, Vector2i(2, 2): true, Vector2i(2, 1): true, Vector2i(3, 3): true, Vector2i(4, 4): false, Vector2i(-1, -1): false, Vector2i(5, 0): false, Vector2i(0, 5): false}
	for off: Vector2i in rows:
		cards.deep.plan.pillars = [me + Vector2i(40, 0), me + off] as Array[Vector2i]
		_stand(cards, foes, [Vector2(5, -3), far, far])
		check_eq([his.roofed, foes[0].roofed, foes[1].roofed], [rows[off], rows[off], false], "a pillar %s tiles from him: whether he shows through it, and a foe by him; no foe far away" % off)
	cards.deep.plan.pillars = [me + Vector2i(1, 1)] as Array[Vector2i]
	_stand(cards, foes, [Vector2(0, 8), far, far])
	check(his.roofed and foes[0].veil == Cards3D.VEIL and not foes[0].roofed, "who stands before him there is see-through, and no more than that")
	var boss: Cards3D.Card = Cards3D.Card.new()
	boss.node = add_node(BossView.new()) as Node2D
	boss.mesh = add_node(MeshInstance3D.new()) as MeshInstance3D
	boss.roofed = cards._by_pillar(boss.node, cards.hero_at)
	cards._see_through(boss, 0.0)
	check_eq(boss.mesh.material_override, cards._roofed_mats[1], "a boss too, with a foe's edge")
	check(not cards._by_pillar(add_node(Node2D.new()) as Node2D, cards.hero_at), "and nothing that is nobody")
	MapCam.now.dotted = false
	_stand(cards, foes, [far, far, far])
	check(not his.roofed, "only where the picture is of whole dots: else a hole is opened")
	MapCam.now.dotted = true
	var there: Cards3D = Cards3D.new()
	there.deep = cards.deep
	there.setup(add_node(Node2D.new()) as Node2D, cards.ground, cards.solids)
	check_eq(there._sheet_mat.shader, Cards3D.marking(), "down there they leave their mark too: nobody shows through who stands before him")
	for i: int in 2:
		check_eq([(there._roofed_mats[i].next_pass as ShaderMaterial).get_shader_parameter(&"by_stone"), (cards._roofed_mats[i].next_pass as ShaderMaterial).get_shader_parameter(&"by_stone")], [1.0, 0.0],
			"dark behind a pillar, himself behind a trunk")
	there.free()
	MapCam.now.dotted = false
	there = Cards3D.new()
	there.deep = cards.deep
	there.setup(add_node(Node2D.new()) as Node2D, cards.ground, cards.solids)
	check_ne(there._sheet_mat.shader, Cards3D.marking(), "in any other picture of it they leave none, as they never did")
	there.free()
	MapCam.now.dotted = true
	cards.deep.free()
	cards.deep = null


## Each so far (px, in the picture) from the player, long enough.
func _stand(cards: Cards3D, foes: Array[Cards3D.Card], at: Array[Vector2]) -> void:
	for i: int in foes.size():
		(foes[i].node as Node2D).position = cards.hero_at + MapCam.now.on_map(at[i])
		foes[i].at = (foes[i].node as Node2D).position
	for turn: int in 3:
		cards.follow(cards.hero_at, 1.0)


## How far before the camera's back (units) a card is drawn, the greater the nearer.
static func _depth(c: Cards3D.Card) -> float:
	return MapCam.now.in_picture(c.at).y * Ground3D.PX / cos(MapCam.now.angle) + c.fore
