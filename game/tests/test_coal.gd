extends "res://tests/test_tall_folk.gd"
## What a heretic is seen by at night (Embers3D) where the picture is of whole dots (MapCam.dotted): a cup of its own picture, a small one on a strap at the belt of a tall one.


func run() -> Array[String]:
	var img: Image = ShotArt.sheet("coal").get_image()
	var burning: PackedInt32Array = []
	burning.resize(16)
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0:
				var red: float = c.srgb_to_linear().r
				check(c.a == 1.0 and absf(red - 0.25) > 0.03, "dot (%d, %d): whole, and plainly fire or iron to the shader (%.2f)" % [x, y, red])
				burning[x * 8 / img.get_width() + y * 2 / img.get_height() * 8] += int(red > 0.25)
	for i: int in burning.size():
		var n: int = burning[i]
		check(n >= 160 if i < 8 else n >= 30 and n < 80, "in each of them as much burns as in the px of old, by which he is seen from afar, in a small one less (%s)" % burning)
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		var all: Embers3D = add_node(Embers3D.new()) as Embers3D
		var mat: ShaderMaterial = all.material_override as ShaderMaterial
		check_eq(mat.get_shader_parameter(&"fine") == true, look.dotted, "the picture there, the px of old elsewhere")
	var h: Heretic = add_node(Heretic.new()) as Heretic
	h.facing = RigData.Dir.WEST
	check_eq(Embers3D.place(h), Vector2(-Embers3D.HAND.x, -Embers3D.HAND.y), "a small one's is in his hand")
	check_eq(Embers3D.has(h), Embers3D.Has.CUP, "a cup")
	var tall: TallFoe = TallFoe.new(TallSheet.made(picture(foe()), foe(), "test", true))
	h.tall = tall
	h.add_child(tall)
	for side: int in [Aim.Sector.EAST, Aim.Sector.WEST] as Array[int]:
		tall.put(tall.sheet.moves[TallSheet.IDLE], 0, side, TallSheet.NONE, Vector2.ZERO)
		check_eq(Embers3D.place(h), Vector2(Embers3D.BELT_ASIDE * (1.0 if side == Aim.Sector.EAST else -1.0), -Embers3D.BELT.y), "a tall one's hangs at his hip (%d)" % side)
	tall.put(tall.sheet.moves[TallSheet.IDLE], 0, Aim.Sector.SOUTH, TallSheet.NONE, Vector2.ZERO)
	check_eq(Embers3D.place(h), Vector2(Embers3D.BELT.x, -Embers3D.BELT.y), "to the side where he faces us")
	check_eq(Embers3D.has(h), Embers3D.Has.LAMP, "a small one")
	h.kind = HereticSim.FIREBOMB
	check_eq(Embers3D.has(h), Embers3D.Has.NOTHING, "who holds a fire of his own has none")
	h.kind = HereticSim.FLAGELLANT
	check_eq(Embers3D.has(h), Embers3D.Has.LAMP, "the big one has")
	for anim: int in [HereticSim.Anim.ATTACK, HereticSim.Anim.HURT] as Array[int]:
		h.anim = anim
		check_eq(Embers3D.has(h), Embers3D.Has.NOTHING, "but not while he bends down to his blow, or kneels (%d)" % anim)
	h.kind = HereticSim.KNIFE
	check_eq(Embers3D.has(h), Embers3D.Has.LAMP, "another has")
	_check_carried(h)
	h.kind = HereticSim.CROSSBOW
	check_eq(Embers3D.has(h), Embers3D.Has.NOTHING, "a crossbow is held before it")
	h.kind = HereticSim.PRIEST
	for side: int in 8:
		tall.put(tall.sheet.moves[TallSheet.IDLE], 0, side, TallSheet.NONE, Vector2.ZERO)
		check((Embers3D.has(h) == Embers3D.Has.NOTHING) == (Vector2(Aim.SECTOR_OFFSETS[side]).y < 0.0), "his back hides it (%d)" % side)
	h.kind = HereticSim.HOUND
	check_eq(Embers3D.has(h), Embers3D.Has.NOTHING, "a hound has the air alone")
	MapCam.use(MapCam.OLD)
	_check_apart()
	return failures


## A small one is drawn over its air, by itself: as near as the card of who has it, which is nearer where he stands behind one who is seen through.
func _check_carried(h: Heretic) -> void:
	var e: Embers3D = add_node(Embers3D.new()) as Embers3D
	e.begin()
	e.carry(h, Vector3(3, 0, 4), 1.0, 0.25)
	h.kind = HereticSim.HOUND
	e.carry(h, Vector3.ZERO, 1.0, 0.0)
	h.kind = HereticSim.KNIFE
	e.end()
	check_eq(e.multimesh.visible_instance_count, 3, "the air, the small one, and a hound's air")
	var card: RegExMatch = RegEx.create_from_string("float nearer = ([0-9.]+) \\+ down \\+ fore;").search(FileAccess.get_file_as_string("res://view3d/card.gdshader"))
	var own: RegExMatch = RegEx.create_from_string("nearer = ([0-9.]+) \\+ INSTANCE_CUSTOM.w \\+ VERTEX.y \\*").search(FileAccess.get_file_as_string("res://view3d/embers.gdshader"))
	if check(card != null and own != null, "both say how near they are"):
		check_between(own.get_string(1).to_float() - card.get_string(1).to_float(), 0.01, 0.1, "just before his card, and behind whoever stands before him")


## Over the folk's own cards there is less of the red air, round them all of it; an old look has one of all.
func _check_apart() -> void:
	for look: MapCam in [MapCam.MA, MapCam.LAND] as Array[MapCam]:
		MapCam.use(look)
		var e: Embers3D = add_node(Embers3D.new()) as Embers3D
		var one: ShaderMaterial = e.material_override as ShaderMaterial
		var on: ShaderMaterial = one.next_pass as ShaderMaterial
		if not check((on != null) == look.dotted and one.shader.code.contains("stencil_mode read, compare_not_equal, 2;") == look.dotted, "round the folk"):
			continue
		if on == null:
			continue
		var much: float = on.get_shader_parameter(&"air_much")
		var round_him: Variant = one.get_shader_parameter(&"air_much")
		check(on.shader.code.contains("stencil_mode read, compare_equal, 2;") and is_equal_approx(much, Embers3D.ON_FOLK) and typeof(round_him) == TYPE_NIL,
			"and on them")
		var coal: Texture2D = on.get_shader_parameter(&"coal")
		var coal_round: Texture2D = one.get_shader_parameter(&"coal")
		check(coal != null and coal == coal_round and on.render_priority == one.render_priority, "the coal itself is the same")
	MapCam.use(MapCam.OLD)
