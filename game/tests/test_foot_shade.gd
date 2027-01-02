extends "res://tests/base_test.gd"
## The dark under who stands on the ground (view3d/foot_shade3d.gd): as wide as the feet in the very picture that is shown, whatever its size and side; steady
## through a movement; lighter under who leaps. On a map: test_view3d.


func run() -> Array[String]:
	_check_feet()
	_check_under()
	_check_row()
	_check_tools()
	_check_put()
	return failures


## A figure in a cell of 20 x 24: feet of `feet` px about x 8, a hem of `hem` px above them, its lowest row on `ground`.
func _draw(img: Image, cell: Vector2i, feet: int, hem: int, ground: int, big: int = 1) -> void:
	var at: Vector2i = cell * Vector2i(20, 24) * big
	img.fill_rect(Rect2i(at + Vector2i(8 - hem / 2, ground - 14) * big, Vector2i(hem, 12) * big), Color.RED)
	img.fill_rect(Rect2i(at + Vector2i(8 - feet / 2, ground - 2) * big, Vector2i(feet, 2) * big), Color.BLUE)


func _sheet(cells: Vector2i, big: int = 1) -> Image:
	return Image.create_empty(20 * cells.x * big, 24 * cells.y * big, false, Image.FORMAT_RGBA8)


func _check_feet() -> void:
	var img: Image = _sheet(Vector2i.ONE)
	check_eq(FootShade3D.feet_in(img, Rect2i(0, 0, 20, 24)), Vector3.ZERO, "nothing drawn, no feet")
	_draw(img, Vector2i.ZERO, 6, 6, 20)
	check_eq(FootShade3D.feet_in(img, Rect2i(0, 0, 20, 24)), Vector3(8, 6, 20), "as wide as the feet")
	_draw(img, Vector2i.ZERO, 6, 12, 20)
	check_eq(FootShade3D.feet_in(img, Rect2i(0, 0, 20, 24)), Vector3(8, 9, 20), "and half of what the hem is wider")
	img = _sheet(Vector2i.ONE, 4)
	_draw(img, Vector2i.ZERO, 6, 12, 20, 4)
	check_eq(FootShade3D.feet_in(img, Rect2i(0, 0, 80, 96), 4.0), Vector3(32, 36, 80), "four px of the picture to a px of the world")


func _check_under() -> void:
	var img: Image = _sheet(Vector2i.ONE)
	_draw(img, Vector2i.ZERO, 6, 6, 20)
	var who: Node2D = add_node(Node2D.new()) as Node2D
	who.position = Vector2(300, 200)
	var rig: Node2D = Node2D.new()
	who.add_child(rig)
	var body: Sprite2D = Sprite2D.new()
	body.centered = false
	body.texture = ImageTexture.create_from_image(img)
	body.offset = Vector2(-10, -20)
	rig.add_child(body)
	check_eq(FootShade3D.under(who, body), Vector3(-2, 6, 0), "from the figure's place")
	rig.scale.x = -1.0
	check_eq(FootShade3D.under(who, body), Vector3(2, 6, 0), "mirrored with its rig")
	rig.scale.x = 1.0
	rig.position.y = -3.0
	check_eq(FootShade3D.under(who, body).z, 3.0, "3 px over the ground, in a sheet seen before")
	rig.position.y = 0.0
	var big: Image = _sheet(Vector2i.ONE, 4)
	_draw(big, Vector2i.ZERO, 6, 6, 20, 4)
	body.texture = ImageTexture.create_from_image(big)
	body.offset = Vector2(-40, -80)
	body.scale = Vector2(0.25, 0.25)
	check_eq(FootShade3D.under(who, body), Vector3(-2, 6, 0), "a picture four times as fine stands as wide")
	body.scale = Vector2(0.5, 0.5)
	check_eq(FootShade3D.under(who, body), Vector3(-4, 12, 0), "twice as large, twice as wide")


## Three pictures of a movement whose feet go in and out a little, one that lies, one that leaps.
func _check_row() -> void:
	var img: Image = _sheet(Vector2i(5, 2))
	for x: int in 3:
		_draw(img, Vector2i(x, 0), 8 if x == 1 else 6, 8 if x == 1 else 6, 20)
	_draw(img, Vector2i(3, 0), 16, 16, 20)
	_draw(img, Vector2i(4, 0), 6, 6, 14)
	var who: Node2D = add_node(Node2D.new()) as Node2D
	var body: Sprite2D = Sprite2D.new()
	body.centered = false
	body.texture = ImageTexture.create_from_image(img)
	body.offset = Vector2(-10, -20)
	body.hframes = 5
	body.vframes = 2
	who.add_child(body)
	var seen: Array[Vector3] = []
	for x: int in 5:
		body.frame = x
		seen.append(FootShade3D.under(who, body))
	check(seen[0] == seen[1] and seen[1] == seen[2] and seen[0].y >= 6.0 and seen[0].y <= 8.0, "the shade keeps still while he steps: %s" % [seen])
	check(seen[3].y == 16.0 and seen[3].z == 0.0, "who falls has one of his own length: %s" % seen[3])
	check(seen[4].z == 6.0 and seen[4].z > FootShade3D.AIR_PX, "who leaps is in the air: %s" % seen[4])


## Whatever a player swings, the shade stays under him and not under the tool.
func _check_tools() -> void:
	for cls: String in ["paladin", "cleric", "miner", "archer", "herbalist"]:
		var p: Player = Player.new()
		p.local_input = false
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.setup(WorldData.new(), cls, Vector2.ZERO)
		add_node(p)
		p.character.animate = false
		var side: Array[float] = []
		for way: int in [RigData.Dir.SOUTH, RigData.Dir.EAST, RigData.Dir.WEST, RigData.Dir.NORTH] as Array[int]:
			p.character.direction = way as RigData.Dir
			var still: Vector3 = FootShade3D.under(p, p.character.body)
			side.append(still.x)
			var off: float = 0.0
			for a: int in RigData.ANIM_NAMES.size():
				if RigData.is_action(a):
					for f: int in RigData.frame_count(a):
						p.character.show_action(a, f)
						var feet: Vector3 = FootShade3D.under(p, p.character.body)
						off = maxf(off, maxf(absf(feet.x - still.x), maxf(absf(feet.y - still.y) / 2.0, absf(feet.z))))
			p.character.end_action()
			check(still.y > 4.0 and off <= 2.0, "%s, way %d: at most %.1f px off how he stands (%s)" % [cls, way, off, still])
		check(side[1] == -side[2] and side[1] != 0.0, "%s: west is east mirrored (%s)" % [cls, side])


func _check_put() -> void:
	var shades: FootShade3D = FootShade3D.new(false)
	shades.begin()
	shades.put(Vector3.ZERO, Basis.IDENTITY, 0.4, 1.0)
	shades.put(Vector3.ZERO, Basis.IDENTITY, 0.4, 0.0)
	shades.end()
	check_eq(shades.multimesh.visible_instance_count, 1, "none for who is not there")
	var stands: Vector2 = FootShade3D.half_of(0.4, 0.0)
	check_eq(FootShade3D.half_of(0.4, 0.1), stands, "no flatter for who lies than for who stands")
	var lies: Vector2 = FootShade3D.half_of(0.4, 2.0)
	check(lies.x == stands.x and lies.y > 1.0 and stands.y < 0.5, "as deep as he lies there (%s, %s)" % [lies, stands])
	shades.begin()
	for i: int in FootShade3D.MOST + 5:
		shades.put(Vector3(i, 0, 0), Basis.IDENTITY, 0.4, 1.0)
	shades.end()
	check_eq(shades.multimesh.visible_instance_count, FootShade3D.MOST, "no more than there is room for")
	shades.free()
