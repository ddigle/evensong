class_name MapCam
extends RefCounted
## R112 (view only): how the camera of the 3D view looks at a map. A map has one of these (`of`), View3D takes it as it starts (`use`), and whatever
## goes by the tilt, the picture's height or the ground's depth reads it from `now`; the shaders have what `use` and `tell` set. OLD is the
## look of every map made before: a picture for each px of the flat game, upright things drawn 1.27 times as high as they are, for the flat
## game's px stand for that. LAND and CAVE are a new map's (--map=new) surface and its dungeons. MA is both of them with --look=ma (● R124, game-concept
## §10): the ground turned by 45 degrees, the camera in the south-east, and the whole picture in dots of a few px of the window each.
## The rules know nothing of it; only what a session's guest is told of goes by the guest's view (box).

## PROVISIONAL (○ concept-art-brief §5.6 R112): a figure of FIGURE_PX (51 dots) fills this share of the picture's height, on foot over FEET of it.
const FIGURE_PX: float = 25.5
const SHARE: float = 0.11
## PROVISIONAL (by eye): how much lower than the player the ground may lie that is still drawn (units), and what the ground's picture has over (px).
const LOWER: float = 1.2
const SPARE_PX: float = 32.0
## PROVISIONAL (by eye): at the map's edge the player goes at most this share of the picture off his place in it.
const PULL: float = 0.13

## PROVISIONAL (by eye): how high a px of the upper picture (names, speech, bars, numbers) is on a new map, as a share of the picture's height: 4.6 px
## in a window 1080 high, as wide as over the player's head while that picture lay on the ground.
const LETTER: float = 4.6 / 1080.0

## The camera's angle over the ground, and its height of view (degrees).
var tilt: float
var fov: float
## How deep the ground is drawn: 1 = a tile as deep as it is wide.
var depth: float
## How many drawn px a px of height has (1: nothing is stretched upright).
var rise: float
## Where in the picture's height the player's feet are, and his share of it; 0 for both: OLD's way, a px as large as the flat game's.
var feet: float
var share: float
## Worked out of those: the angle (radians), its sine, and how many px of the ground lie behind a px of height as the camera sees it.
var angle: float
var sine: float
var along: float
## How many of the eight ways the ground is turned under it, clockwise as the picture shows it (0: north is up in the picture), and that in radians.
## 1: up in the picture is northwest on the map, right is northeast. What the hand says goes by the picture and has to be told in the map's ways (key,
## on_map), what is said to the player by the map and has to be told in the picture's (in_picture, side).
var turns: int = 0
var yaw: float = 0.0
## `sine` for an old map's upper picture (names, speech), which lies flat at the player's height: its px are as high as wide. A new map's stands (letter).
var page: float
## Its picture is drawn in `dots`, and the eye goes from one to the next (View3D).
var dotted: bool = false

static var OLD: MapCam = _old()
## PROVISIONAL (○ concept-art-brief §5.6 R112: to be walked in, then settled): a new map's village and open land, and its dungeons.
static var LAND: MapCam = MapCam.new(27.6, 28.0, 1.0, 1.0, 0.63, SHARE)
static var CAVE: MapCam = MapCam.new(32.0, 28.0, 1.0, 1.0, 0.60, SHARE)
## ● R124: 30 degrees over the ground, a height of view of 6, a figure of FIGURE_PX 16.3 % of the picture's height in a window 1080 high.
static var MA: MapCam = _ma()
## MA's picture: how many dots high it is (● R124: 540, each 2 px of a window 1080 high), and a px of the game's in dots.
static var dots: float = 540.0
const DOTS_PX: float = 4.0
## PROVISIONAL (by eye): of the whole px a dot may have in another window (fit), those are taken that bring the picture nearest to so many dots.
const DOTS_LIKED: float = 600.0
## By so many px (a half) a dot is larger than that where the picture is too much for the machine (View3D's steps), unless too few would be left: the picture shows
## less of the world then, but never much less than a window 1080 high does. PROVISIONAL.
static var larger: float = 0.0
static var high_px: float = 1080.0
const LARGER: float = 0.5
const DOTS_LEAST: float = 480.0
## PROVISIONAL (docs/design/art.md): the screen's own layout beside a picture in dots (px): three of a 1080p window's to each, finer than Config.VIEW_SIZE, and 720, 1080,
## 1440 and 2160 lines are filled without black bars. In a window that Config.VIEW_SIZE fills better (the game's own 1440x810 and 960x540) it is that.
const SCREEN: Vector2i = Vector2i(640, 360)
## The window (px), as View3D last found it.
static var window: Vector2i = Config.WINDOW_SIZE
## This game is to be seen through MA (--look=ma; ● R124: a switch, not what a game starts with). One for a whole session, for where a shot and the mouse meet a
## body goes with it (Combat.look_from): the host's (Main), which every guest is told of with the world (SessionClient.on_welcome).
static var asked: bool = false
## The one that is looked through now (nothing drawn: OLD).
static var now: MapCam = OLD


func _init(p_tilt: float, p_fov: float, p_depth: float, p_rise: float, p_feet: float = 0.0, p_share: float = 0.0) -> void:
	tilt = p_tilt
	fov = p_fov
	depth = p_depth
	rise = p_rise
	feet = p_feet
	share = p_share
	angle = deg_to_rad(tilt)
	sine = sin(angle)
	along = depth / tan(angle)
	page = sine


## Its angle is asin(0.62), said twice, rounded: the camera's turn by the degrees, all else by the other.
static func _old() -> MapCam:
	var c: MapCam = MapCam.new(38.3, 26.0, 0.62, 1.0)
	c.angle = 0.66874
	c.sine = 0.62
	c.page = c.sine
	c.rise = cos(c.angle)
	c.along = c.rise
	return c


## The camera of the map `data`.
static func of(data: WorldData) -> MapCam:
	if data == null:
		return OLD
	var own: MapCam = Village.layout_of(data).cam if data.map_id == Config.MAP_SURFACE else CAVE if DungeonSet.of(data.size).wide else OLD
	return MA if own.share > 0.0 and asked else own


static func _ma() -> MapCam:
	var c: MapCam = MapCam.new(30.0, 6.0, 1.0, 1.0, 0.58, SHARE).turned_by(1)
	c.share = FIGURE_PX * cos(c.angle) * DOTS_PX / 540.0
	c.dotted = true
	return c


## So many px of a window `high` of them high a dot of MA's picture takes, a whole number of them.
static func dot_in(high: float) -> float:
	var k: float = maxf(floorf(high / DOTS_LIKED), 1.0)
	return k + 1.0 if maxf(high / (k + 1.0) / DOTS_LIKED, DOTS_LIKED * (k + 1.0) / high) < maxf(high / k / DOTS_LIKED, DOTS_LIKED * k / high) else k


## How many it takes now.
static func dot() -> float:
	return dot_in(high_px) + (larger if may_grow() else 0.0)


## Whether one may be larger in the window as it is (LARGER).
static func may_grow() -> bool:
	return high_px / (dot_in(high_px) + LARGER) >= DOTS_LEAST


## The window is `high` px high: so many dots MA's picture gets.
static func fit(high: float) -> void:
	high_px = high
	dots = high / dot()
	MA.share = FIGURE_PX * cos(MA.angle) * DOTS_PX / dots
	if now == MA:
		MA.tell()


static func use(cam: MapCam) -> void:
	now = cam
	RenderingServer.global_shader_parameter_set(&"ground_depth", cam.depth)
	RenderingServer.global_shader_parameter_set(&"look_sine", cam.sine)
	RenderingServer.global_shader_parameter_set(&"look_turn", Vector2(cos(cam.yaw), -sin(cam.yaw)))
	if cam.share > 0.0:
		cam.tell()


## What the river village's shaders know of it (cam.gdshaderinc).
func tell() -> void:
	RenderingServer.global_shader_parameter_set(&"look_from", back())
	RenderingServer.global_shader_parameter_set(&"play_cam", play())
	RenderingServer.global_shader_parameter_set(&"play_edge", edge())


## How far before the camera the player's feet are (units). How much deeper than for OLD, for which the village's ranges were told, a place behind him
## lies, and how much farther a thing as high hides. 1 with a blur, 0 without.
func play() -> Vector4:
	return Vector4(FIGURE_PX * Ground3D.PX * cos(angle) / (share * 2.0 * tan(deg_to_rad(fov / 2.0))), cos(angle) / OLD.rise, OLD.sine / tan(angle), float(not dotted))


## The picture's lower edge: how far before his feet it meets the ground, and how much farther for each unit of height (units).
func edge() -> Vector2:
	var low: float = (2.0 * feet - 1.0) * tan(deg_to_rad(fov / 2.0))
	var out: float = 1.0 / tan(angle + deg_to_rad(fov / 2.0))
	return Vector2(play().x * (cos(angle) - low * sin(angle) - out * (sin(angle) + low * cos(angle))), out)


## The same camera with the ground turned under it by `p_turns` of the eight ways.
func turned_by(p_turns: int) -> MapCam:
	turns = posmod(p_turns, 8)
	yaw = turns * PI / 4.0
	return self


## A way on the ground as the picture shows it (x right, y down) is this one on the map. How deep the picture shows the ground is not in it
## (Ground3D.over_ground, before this).
func on_map(way: Vector2) -> Vector2:
	return way if turns == 0 else way.rotated(-yaw)


## The other way round: a way on the map as the picture shows it (Ground3D.on_screen, after this).
func in_picture(way: Vector2) -> Vector2:
	return way if turns == 0 else way.rotated(yaw)


## on_map of one of the eight ways a key or a stick says: one of the eight again (ZERO stays).
func key(way: Vector2i) -> Vector2i:
	var out: Vector2i = way
	for i: int in turns if way != Vector2i.ZERO else 0:
		out = Vector2i(signi(out.x + out.y), signi(out.y - out.x))
	return out


## The one of the eight ways (from the right, clockwise: NamesKo.COMPASS) that the map's `way` of them is in the picture.
func side(way: int) -> int:
	return posmod(way + turns, 8)


## A way of the 3D view told from the camera's side (x right, y up, z to the camera), in the view's own.
func turned(way: Vector3) -> Vector3:
	return way if turns == 0 else way.rotated(Vector3.UP, yaw)


## How many px the bars, the bag and every word on the screen have to lie in.
func screen() -> Vector2i:
	return SCREEN if dotted and _filled(SCREEN) >= _filled(Config.VIEW_SIZE) else Config.VIEW_SIZE


## How many of the window's lines a layout of `size` fills: each of its px is as many whole ones as fit.
static func _filled(size: Vector2i) -> int:
	return mini(window.x / size.x, window.y / size.y) * size.y


## How many px of the ground, from north to south, a px of the picture's height shows (1 where a px keeps its size).
func per_px() -> float:
	return depth / sine


## per_px of the upper picture where it lies (Cards3D.written).
func per_letter() -> float:
	return depth / page


## How many drawn px a px of a new map's upper picture takes in a picture `high` of them high: whole ones, that its dots are all alike.
func letter(high: float) -> float:
	var asked: float = CliOptions.current().test_words
	return high / 1080.0 * asked if asked > 0.0 else maxf(roundf(high * LETTER), 1.0)


## The models of art/hd2d's dungeon.* and props.* are made as high as OLD draws them: what they are to be scaled by, upright.
func model() -> Vector3:
	return Vector3(1.0, OLD.rise / rise, 1.0)


## How much of the flat game's px the picture shows in a window of `window` of them.
func view_of(window: Vector2) -> Vector2:
	return window if share == 0.0 else window * FIGURE_PX * cos(angle) / share / window.y


## How far the camera is from the middle of a picture `high` px high (units).
func away(high: float) -> float:
	return high * Ground3D.PX / 2.0 / tan(deg_to_rad(fov / 2.0))


## The way from there to the camera.
func back() -> Vector3:
	return turned(Vector3(0.0, sin(deg_to_rad(tilt)), cos(deg_to_rad(tilt))))


## The middle of the picture over the player's place on the ground: LOOK_UP_PX up, or so far up the picture that his feet are at `feet`.
func lift(high: float) -> Vector3:
	if share == 0.0:
		return Vector3(0.0, View3D.LOOK_UP_PX * Ground3D.PX, 0.0)
	return turned(Vector3(0.0, cos(angle), -sine) * (2.0 * feet - 1.0) * high * Ground3D.PX / 2.0)


## Up to how many times Config.NET_CREATURE_VIEW_PX a session's guest is told of the animals, north and south (SessionHost.in_view): as far as his
## picture can show the ground, at the map's edge and leaning toward the mouse too.
func told() -> float:
	if share == 0.0:
		return per_px()
	if turns != 0:
		return 1.0  # PROVISIONAL: what it shows is a lozenge within that of the flat game's north, south and sides
	var high: float = view_of(Vector2.ONE).y
	return (-reach(Vector2.ONE * high).position.y + (PULL * high + Config.CAMERA_LEAD_MAX_PX) * per_px()) \
		/ (Config.NET_CREATURE_VIEW_PX.y + Config.NET_CREATURE_VIEW_NORTH_PX)


## The feet's place under the middle of the picture (px of the picture).
func below(high: float) -> float:
	return (feet - 0.5) * high if share > 0.0 else 0.0


## The ground a picture of `view` px shows round the player's place (px of the ground; as wide as at its far edge), `lower` units under it too.
func reach(view: Vector2, lower: float = LOWER) -> Rect2:
	if turns != 0:
		var all: Rect2 = Rect2()
		for up: float in [1.0, -1.0]:
			var c: Vector2 = _corner(view, up, lower)
			for x: float in [c.x, -c.x]:
				all = all.expand(on_map(Vector2(x, c.y)))
		return all
	var far: Vector2 = _corner(view, 1.0, lower)
	return Rect2(-far.x, far.y, 2.0 * far.x, _corner(view, -1.0, lower).y - far.y)


## The same ground as it is, narrow in front and wide at the far edge, round the player's place: its four corners, the far ones LOWER under him.
func corners(view: Vector2) -> PackedVector2Array:
	var far: Vector2 = _corner(view, 1.0, LOWER)
	var near: Vector2 = _corner(view, -1.0, 0.0)
	return [on_map(Vector2(-far.x, far.y)), on_map(far), on_map(near), on_map(Vector2(-near.x, near.y))]


## The point `high` units over the player's place, from there, that shows at `on` of a picture of `view` px (-1..1, right and up; its middle 0, 0).
func over(view: Vector2, on: Vector2, high: float) -> Vector3:
	var from: Vector3 = lift(view.y) + back() * away(view.y)
	var half: float = tan(deg_to_rad(fov / 2.0))
	var dir: Vector3 = turned(Vector3(on.x * half * view.x / view.y, on.y * half * cos(angle) - sine, -cos(angle) - on.y * half * sine))
	return from + dir * (from.y - high) / -dir.y


## The ground in the picture's right corner, the far (`up` 1) or the near (-1) one, `lower` units under the player's place.
func _corner(view: Vector2, up: float, lower: float) -> Vector2:
	var from: Vector3 = (lift(view.y) + back() * away(view.y)).rotated(Vector3.UP, -yaw)  # told from the camera's side
	var half: float = tan(deg_to_rad(fov / 2.0))
	var dir: Vector3 = Vector3(half * view.x / view.y, up * half * cos(angle) - sine, -cos(angle) - up * half * sine)
	var at: Vector3 = from + dir * (from.y + lower) / -dir.y
	return Vector2(at.x, at.z * depth) / Ground3D.PX
