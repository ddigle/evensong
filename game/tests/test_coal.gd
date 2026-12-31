extends "res://tests/test_tall_folk.gd"
## What a heretic is seen by at night (Embers3D) where the picture is of whole dots (MapCam.dotted): a picture of its own, from a tall one's hand on the side he looks to.


func run() -> Array[String]:
	var img: Image = ShotArt.sheet("coal").get_image()
	var burning: PackedInt32Array = [0, 0, 0, 0, 0, 0, 0, 0]
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0:
				var red: float = c.srgb_to_linear().r
				check(c.a == 1.0 and absf(red - 0.25) > 0.03, "dot (%d, %d): whole, and plainly fire or iron to the shader (%.2f)" % [x, y, red])
				burning[x * 8 / img.get_width()] += int(red > 0.25)
	for n: int in burning:
		check(n >= 160, "in each of them as much burns as in the px of old, by which he is seen from afar (%s)" % burning)
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		var all: Embers3D = add_node(Embers3D.new()) as Embers3D
		var mat: ShaderMaterial = all.material_override as ShaderMaterial
		check_eq(mat.get_shader_parameter(&"fine") == true, look.dotted, "the picture there, the px of old elsewhere")
	var h: Heretic = add_node(Heretic.new()) as Heretic
	h.facing = RigData.Dir.WEST
	check_eq(Embers3D.place(h), Vector2(-Embers3D.HAND.x, -Embers3D.HAND.y), "a small one's is in his hand")
	var tall: TallFoe = TallFoe.new(TallSheet.made(picture(foe()), foe(), "test", true))
	h.tall = tall
	h.add_child(tall)
	for side: int in [Aim.Sector.EAST, Aim.Sector.WEST] as Array[int]:
		tall.put(tall.sheet.moves[TallSheet.IDLE], 0, side, TallSheet.NONE, Vector2.ZERO)
		check_eq(Embers3D.place(h), Vector2(Embers3D.HIP.x * (1.0 if side == Aim.Sector.EAST else -1.0), -Embers3D.HIP.y), "a tall one's hangs from his hand (%d)" % side)
	check(Embers3D.HIP.y * MapCam.DOTS_PX > img.get_height() - 27.5, "and off the ground")
	MapCam.use(MapCam.OLD)
	return failures
