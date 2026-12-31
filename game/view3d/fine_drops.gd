class_name FineDrops
extends RefCounted
## View only: a dropped thing's icon with its steps smoothed out, TIMES as many dots each way, for where the picture is in whole dots (MapCam.dotted;
## docs/design/art.md): there an icon's own px were four dots wide, beside figures of one. No picture of its own for any of them: each px goes by its
## neighbours (Scale3x), so that a slope is a slope and what an artist drew stays the shape and the colours it has.

const TIMES: int = 3
## Colours nearer than this (of 255, all channels together) are one line's.
const ALIKE: int = 24
## How it lies, from its place, the bottom middle of its tile (px): a dot of it a dot of the picture. PROVISIONAL (by eye): it is smaller than the icon is there, a
## log is not as long as a man's legs.
const SIDE: float = 16.0 * TIMES / MapCam.DOTS_PX
const BOX: Rect2 = Rect2(-SIDE / 2.0, -SIDE - 2.0, SIDE, SIDE)

static var _made: Dictionary[Array, Texture2D] = {}


## The finer one of `icon`, made once.
static func of(icon: Texture2D) -> Texture2D:
	return larger(icon, TIMES)


## `icon` with `times` (1 .. 3) as many dots each way. With a window it is empty for the first few frames: its px are asked of the graphics card, not waited for
## (FootShade3D.look), and what is given to a texture in that very answer is lost (RenderingDevice begins the frame's work anew after it, 4.7.2): hence deferred.
static func larger(icon: Texture2D, times: int) -> Texture2D:
	if times == 1:
		return icon
	var key: Array = [icon, times]
	if not _made.has(key):
		var size: Vector2i = Vector2i(icon.get_size()) * times
		var tex: ImageTexture = ImageTexture.create_from_image(Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8))
		_made[key] = tex
		FootShade3D.look(icon, func(im: Image) -> void: tex.update.call_deferred(twice(im) if times == 2 else finer(im)))
	return _made[key]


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
