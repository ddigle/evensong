class_name FineDrops
extends RefCounted
## View only: an icon that lies in the world with its steps smoothed out, for where the picture is in whole dots (MapCam.dotted; docs/design/art.md): there an
## icon's own px were four dots wide, beside figures of one. No picture of its own for any of them: each px goes by its neighbours (Scale3x), so that a slope is a
## slope and what an artist drew stays the shape and the colours it has. What grows or was always there (of) is TIMES as many dots each way; what somebody
## dropped (dropped) no larger than one who stands by it could hold: a coin was as wide as his face.

const TIMES: int = 3
## What lies there dropped and takes both hands, twice as many dots as its icon, its outline one dot wide: by kind, and these; all else fits a palm and is as many
## dots as its icon has px. PROVISIONAL (by eye): 30 dots and 16, beside a head of about 27.
const IN_ARMS: Array[ItemDB.Kind] = [ItemDB.Kind.TOOL, ItemDB.Kind.ARMOR, ItemDB.Kind.BUILD, ItemDB.Kind.PLACEABLE, ItemDB.Kind.RELIC, ItemDB.Kind.GATHERABLE]
const IN_ARMS_TOO: Array[StringName] = [&"log", &"planks", &"stone_block", &"hide_fine", &"hide_worn"]
const IN_PALM: Array[StringName] = [&"torch"]
## PROVISIONAL (by eye): how much nearer (units, in depth alone) what fits a palm is drawn, so that it is seen on a large thing dropped in the same place.
const PALM_NEARER: float = 0.2
## PROVISIONAL (by eye, and the judges': docs/design/art.md): the light, one dot wide, that falls on what fits a palm from above and the left. Its own outline is
## dark, and so is a good half of what it lies on: grass, a shaded path, a cave's floor. All round it, it was a sticker.
const RIM: Color = Color8(240, 226, 186)
## A dot of the outline is no brighter than this (its red, green and blue, 0..255, together).
const DARK: int = 210
## The dots beside one, and the eight round it, in order.
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
const ROUND: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
## Colours nearer than this (of 255, all channels together) are one line's.
const ALIKE: int = 24
## How it lies, from its place, the bottom middle of its tile (px): a dot of it a dot of the picture. PROVISIONAL (by eye): it is smaller than the icon is there, a
## log is not as long as a man's legs.
const SIDE: float = 16.0 * TIMES / MapCam.DOTS_PX
const BOX: Rect2 = Rect2(-SIDE / 2.0, -SIDE - 2.0, SIDE, SIDE)

static var _made: Dictionary[Array, Texture2D] = {}
static var _feet: Dictionary[Texture2D, Vector3] = {}
static var _glint: QuadMesh


## Whether `id` takes both hands.
static func big(id: StringName) -> bool:
	return IN_ARMS_TOO.has(id) or not IN_PALM.has(id) and ItemDB.has(id) and IN_ARMS.has(ItemDB.get_def(id).kind)


## What `id` looks like where it was dropped. Null: it has no picture.
static func dropped(id: StringName) -> Texture2D:
	var icon: Texture2D = ItemIcons.texture_for(id)
	if icon == null:
		return null
	var size: Vector2i = Vector2i(icon.get_size())
	return _kept([icon, 0], icon, size * 2, func(im: Image) -> Image: return thinned(twice(im))) if big(id) else _kept([icon, 0], icon, size + Vector2i.ONE * 2, rimmed)


## FootShade3D.feet_in() of `tex`, a dropped thing's, from its middle (px); FootShade3D.UNKNOWN: there is no picture of it yet (_kept).
static func feet(tex: Texture2D) -> Vector3:
	return _feet.get(tex, FootShade3D.UNKNOWN)


## Where `tex`, a dropped thing's, is from its foot (px): a dot of it a dot of the picture.
static func box(tex: Texture2D) -> Rect2:
	var side: Vector2 = tex.get_size() / MapCam.DOTS_PX
	return Rect2(-side.x / 2.0, -side.y, side.x, side.y)


## Where on the map its foot is when it lies at `at` (WorldData.Drop.pos): toward the camera by half its height, which the picture shows as a quarter. Not on its
## tile's edge, where the icons stand: so small a thing would lie beside where the rules have it.
static func foot(tex: Texture2D, at: Vector2) -> Vector2:
	return at + MapCam.now.on_map(Vector2(0.0, tex.get_height() / MapCam.DOTS_PX / 2.0))


## What makes a dropped thing glint now and then (drop_glint.gdshader), hung on its card `on`, whose px are 1 x 1: over its upper right.
static func glint(on: MeshInstance3D) -> MeshInstance3D:
	if _glint == null:
		_glint = QuadMesh.new()
		var look: ShaderMaterial = ShaderMaterial.new()
		look.shader = View3D.shader("res://view3d/drop_glint.gdshader")
		look.set_shader_parameter(&"tint", FixtureView.BAG_GLINT)
		_glint.material = look
	var g: MeshInstance3D = MeshInstance3D.new()
	g.name = &"Glint"
	g.mesh = _glint
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = Vector3(0.22, 0.74, 0.0)
	on.add_child(g)
	return g


## The finer one of `icon`, made once.
static func of(icon: Texture2D) -> Texture2D:
	return larger(icon, TIMES)


## `icon` with `times` (1 .. 3) as many dots each way. With a window it is empty for the first few frames: its px are asked of the graphics card, not waited for
## (FootShade3D.look), and what is given to a texture in that very answer is lost (RenderingDevice begins the frame's work anew after it, 4.7.2): hence deferred.
static func larger(icon: Texture2D, times: int) -> Texture2D:
	if times == 1:
		return icon
	return _kept([icon, times], icon, Vector2i(icon.get_size()) * times, twice if times == 2 else finer)


static func _kept(key: Array, icon: Texture2D, size: Vector2i, how: Callable) -> Texture2D:
	if not _made.has(key):
		var tex: ImageTexture = ImageTexture.create_from_image(Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8))
		_made[key] = tex
		FootShade3D.look(icon, func(im: Image) -> void:
			var out: Image = how.call(im)
			var at: Vector3 = FootShade3D.feet_in(out, Rect2i(Vector2i.ZERO, size), MapCam.DOTS_PX)
			_feet[tex] = Vector3(at.x - size.x / 2.0, at.y, at.z) / MapCam.DOTS_PX
			tex.update.call_deferred(out))
	return _made[key]


## `im` with a light line on its upper left (RIM), and a dot wider on every side.
static func rimmed(im: Image) -> Image:
	var size: Vector2i = im.get_size()
	var out: Image = Image.create_empty(size.x + 2, size.y + 2, false, Image.FORMAT_RGBA8)
	for y: int in size.y + 2:
		for x: int in size.x + 2:
			var p: Vector2i = Vector2i(x - 1, y - 1)
			if _there(im, p):
				out.set_pixel(x, y, im.get_pixelv(p))
			elif _there(im, p + Vector2i.DOWN) or _there(im, p + Vector2i.RIGHT):
				out.set_pixel(x, y, RIM)
	return out


## `im` without the outermost of its dark dots: an outline two dots wide is one. Not where nothing would be left beside them (a bow's string), nor where something
## would come apart (its limb, a stalk, the dot that joins a pommel to its hilt).
static func thinned(im: Image) -> Image:
	var out: Image = im.duplicate() as Image
	for y: int in im.get_height():
		for x: int in im.get_width():
			var p: Vector2i = Vector2i(x, y)
			if _outermost(im, p) and _spare(im, p) and SIDES.any(func(by: Vector2i) -> bool: return not _there(im, p + by) and _there(im, p - by) and _there(im, p - by * 2)) \
					and ROUND.any(func(by: Vector2i) -> bool: return _there(im, p + by) and not _outermost(im, p + by)):
				out.set_pixelv(p, Color(0, 0, 0, 0))
	return out


static func _outermost(im: Image, p: Vector2i) -> bool:
	if not _there(im, p):
		return false
	var c: Color = im.get_pixelv(p)
	return c.r8 + c.g8 + c.b8 < DARK and SIDES.any(func(by: Vector2i) -> bool: return not _there(im, p + by))


## Whether what lies round `p` hangs together without it: going round it, what is there begins once.
static func _spare(im: Image, p: Vector2i) -> bool:
	var begins: int = 0
	for i: int in ROUND.size():
		begins += int(_there(im, p + ROUND[i]) and not _there(im, p + ROUND[i - 1]))
	return begins <= 1


static func _there(im: Image, p: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, im.get_size()).has_point(p) and im.get_pixelv(p).a8 > 0


## `im` twice as large, without its steps (Scale2x).
static func twice(im: Image) -> Image:
	var size: Vector2i = im.get_size()
	var out: Image = Image.create_empty(size.x * 2, size.y * 2, false, Image.FORMAT_RGBA8)
	for y: int in size.y:
		for x: int in size.x:
			var n: Array[Color] = []  # over, left, right, under it
			for by: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN] as Array[Vector2i]:
				var p: Vector2i = Vector2i(x, y) + by
				n.append(im.get_pixelv(p) if Rect2i(Vector2i.ZERO, size).has_point(p) else Color(0, 0, 0, 0))
			for k: int in 4:
				var v: Color = n[0] if k < 2 else n[3]
				var h: Color = n[1] if k % 2 == 0 else n[2]
				var slope: bool = _same(v, h) and not _same(v, n[2] if k % 2 == 0 else n[1]) and not _same(h, n[3] if k < 2 else n[0])
				out.set_pixel(x * 2 + k % 2, y * 2 + k / 2, h if slope else im.get_pixel(x, y))
	return out


## `im` three times as large, without its steps.
static func finer(im: Image) -> Image:
	var size: Vector2i = im.get_size()
	var out: Image = Image.create_empty(size.x * TIMES, size.y * TIMES, false, Image.FORMAT_RGBA8)
	for y: int in size.y:
		for x: int in size.x:
			var n: Array[Color] = []  # a b c / d e f / g h i
			for k: int in 9:
				var p: Vector2i = Vector2i(x + k % 3 - 1, y + k / 3 - 1)
				n.append(im.get_pixelv(p) if Rect2i(Vector2i.ZERO, size).has_point(p) else Color(0, 0, 0, 0))
			var e: Color = n[4]
			var up_left: bool = _same(n[3], n[1]) and not _same(n[1], n[5]) and not _same(n[3], n[7])
			var up_right: bool = _same(n[1], n[5]) and not _same(n[1], n[3]) and not _same(n[5], n[7])
			var low_left: bool = _same(n[3], n[7]) and not _same(n[3], n[1]) and not _same(n[7], n[5])
			var low_right: bool = _same(n[7], n[5]) and not _same(n[3], n[7]) and not _same(n[1], n[5])
			var to: Array[Color] = [
				n[3] if up_left else e, n[1] if up_left and not _same(e, n[2]) or up_right and not _same(e, n[0]) else e, n[5] if up_right else e,
				n[3] if up_left and not _same(e, n[6]) or low_left and not _same(e, n[0]) else e, e, n[5] if up_right and not _same(e, n[8]) or low_right and not _same(e, n[2]) else e,
				n[3] if low_left else e, n[7] if low_left and not _same(e, n[8]) or low_right and not _same(e, n[6]) else e, n[5] if low_right else e]
			for k: int in 9:
				out.set_pixel(x * TIMES + k % 3, y * TIMES + k / 3, to[k])
	return out


## Two that cannot be seen are alike: what colour one has there is its neighbour's (the import's fix_alpha_border).
static func _same(a: Color, b: Color) -> bool:
	return a.a8 == 0 and b.a8 == 0 or absi(a.r8 - b.r8) + absi(a.g8 - b.g8) + absi(a.b8 - b.b8) + absi(a.a8 - b.a8) <= ALIKE
