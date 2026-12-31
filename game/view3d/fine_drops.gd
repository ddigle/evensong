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

static var _made: Dictionary[Texture2D, Texture2D] = {}


## The finer one of `icon`, made once.
static func of(icon: Texture2D) -> Texture2D:
	if not _made.has(icon):
		_made[icon] = ImageTexture.create_from_image(finer(LightGen.to_rgba8(icon.get_image())))
	return _made[icon]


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


static func _same(a: Color, b: Color) -> bool:
	return absi(a.r8 - b.r8) + absi(a.g8 - b.g8) + absi(a.b8 - b.b8) + absi(a.a8 - b.a8) <= ALIKE
