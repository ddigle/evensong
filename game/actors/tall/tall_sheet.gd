class_name TallSheet
extends RefCounted
## View only (● R124): the pictures of one figure for the turned look (MapCam.dotted), which shows them dot for dot: a dot of theirs is one of the
## picture's, a quarter of a px of the game's, 64 to a tile. They are art/tall/<name>.png and .json: a class's by its own, "foe_knife" and "foe_knife_elite" (every
## HereticSim kind), "farmer" (every Villagers id) and "merchant". This repository has none (● R124: they stay out of
## it): who is without them keeps his small body, and one alone may have them.
##
## The json (every measure in dots):
##   dots_per_tile  64: no other density is taken
##   foot           [x, y] in a cell: the middle between the feet, and the first row under the soles. x ends in .5 where the figure has a middle column
##   top            how high it is over its feet as it stands, hat and all
##   layers         the names of what it is drawn of, from the back to the front: "body" is one of them, its hands empty. "body:armed" is drawn in its place
##                  in a movement that has it, while he has a weapon of its class there, whatever its tier: the body as it holds one, the basic one drawn in.
##                  And "body:torch", "body:watering_can" and the like, while he has that very thing there, drawn in too: his arm is another then.
##                  "back:iron", "front:iron" and the like are what is in its hand, of one kind: they are in it only as he has that one there (TallActs.held: one
##                  of KINDS, or another thing by its name, "front:torch"; a better one, "front:pickaxe_t1", or in a movement without it "front:pickaxe"), each as much of it as the hand and the body leave to be seen in that frame. A movement
##                  without the better weapon has "basic"'s; of what it has none at all, its hand is empty (but in a movement that has "body:armed" alone he is seen
##                  with his weapon, whatever he holds). "glow:iron", or "glow" that is always there: the dots
##                  that shine by themselves, by night too (a lantern's panes, a torch's flame); as dark as they are by day
##   rows           8: it has pictures of its own to the left too, in all of anims, and nothing of it is mirrored; without it, it has five of them, or three
##   anims          by name; "idle" there must be, "walk" and "run" each stands in for the other, and idle for both. What it does goes by TallActs.SHOWN, and
##                  by "dash", "drink", "hurt", and "down", or "death" where that is not; of what it has not, it stands. Of each:
##     frames          how many
##     ticks           how long each is shown (60 a second); or dots_per_cycle: how far it goes over the ground while all of them are shown once. What it does
##                     needs neither: that is over with the rules'
##     enter           of "down", which must say it: how many of its frames, the first ones, take it onto its knee, once; the others are shown over
##                     and over, by `ticks`, as long as it stays there. It gets up by the first ones, the other way round
##     enter_ticks     how long those first ones take, all together, down and up again; without it, ENTER_TICKS
##     lands           of a blow, a shot, a cast: the frame (from 0) in which it lands; or one for each row
##     muzzle          of a shot: [x, y] in a cell for each row: where it leaves the bow or the staff, and a foe's what he shoots, spits or throws
##     cells           by layer: frames after frames for each row, [x, y, w, h, left, top]: where the picture is in the png and where in a cell it goes, each as
##                     large as it is; []: none. Of "body" and "body:armed" one is enough, and each body there is has a picture in every frame
## The rows: the side, the front, the back; and, or it stands in one of those on the diagonals too, the front and the back turned half aside. The side and the two
## diagonals look to the right, and are mirrored for the left; a movement may have one row alone (a fall), the same whichever way it looks, or of a figure with eight
## two, the front turned to the right and to the left (its work); or, of eight, after those five come the left side, the front turned to the left and the back turned
## to the left, for a figure whose two sides are not alike. A cell is no larger than Cards3D.TALL round the foot, of all but the classes than Cards3D.MIDDLE.
## A foe's movements are "attack", which there must be, with "lands": its frames before that are his raised arm, held till the blow; "hurt", "death", and "charge"
## and "stun" of who does that (TallFoe). "back:load", "front:load": the load of one who carries it off. The village's: "talk", "work", "pray" (TallFolk).

const DIR: String = "res://art/tall/"
const DOT: float = 1.0 / MapCam.DOTS_PX
const PER_TILE: int = 64
## PROVISIONAL (by eye): how long it takes to go down on its knee, and as long to get up, where its sheet does not say.
const ENTER_TICKS: int = 12
const IDLE: StringName = &"idle"
const WALK: StringName = &"walk"
const RUN: StringName = &"run"
const BODY: StringName = &"body"
const ARMED: StringName = &"body:armed"
const GLOW: String = "glow"
## The weapon of its class as the smith leaves it (Gear.tier), and a hand with nothing in it.
const NONE: StringName = &"none"
const BASIC: StringName = &"basic"
const KINDS: Array[StringName] = [BASIC, &"iron", &"silver"]
## What goes on and on.
const LOOPS: Array[StringName] = [IDLE, WALK, RUN, &"charge", &"stun", &"talk", &"work", &"pray"]  # TallFoe.CHARGE, STUN, TallFolk.TALK, WORK, PRAY
## PROVISIONAL (by eye): how high over its feet, of its whole height, the place is that a weapon's end is farthest from (spot): the hips. From the chest a shield's
## rim, of the same silver, was as far as the blade's end in some steps of a paladin's walk.
const HIPS: float = 0.35
## PROVISIONAL (dots): what lies so near the end is the end, and of fewer than FEW nothing is seen.
const END: float = 4.0
const FEW: int = 30
## What is shown for a movement it has not: the first of these it has.
const INSTEAD: Dictionary[StringName, Array] = {WALK: [RUN, IDLE], RUN: [WALK, IDLE]}
## By the way it looks in the picture (Aim.Sector): its row.
const ROWS: Array[int] = [0, 3, 1, 3, 0, 4, 2, 4]
const ROWS_8: Array[int] = [0, 3, 1, 6, 5, 7, 2, 4]
const ROWS_3: Array[int] = [0, 0, 1, 0, 0, 0, 2, 0]


class Move:
	extends RefCounted
	var frames: int = 1
	var ticks: int = 0  # a frame; 0: it goes by the way
	var way: float = 0.0  # dots a cycle
	var lands: PackedInt32Array = []  # of each row; none: nothing does
	var muzzle: PackedVector2Array = []  # from the foot
	var rows: int = 0
	var src: Dictionary[StringName, Array] = {}  # layer -> of Rect2 in the texture (Rect2(): nothing there), row after row
	var at: Dictionary[StringName, PackedVector2Array] = {}  # and its corner in the cell
	var kinds: Array[StringName] = []  # what it has pictures of in its hand
	var enter: int = 0  # so many frames once, in so many ticks, then the others over and over
	var enter_ticks: int = ENTER_TICKS
	var whose: Dictionary[StringName, TallSheet] = {}  # of a suit (TallParts): a layer whose picture is another's
	var paints: Dictionary[StringName, ShaderMaterial] = {}  # and what gives one other colours

	## One as long and as fast, with nothing in it.
	func bare() -> Move:
		var m: Move = Move.new()
		m.frames = frames
		m.ticks = ticks
		m.way = way
		m.lands = lands
		m.rows = rows
		return m

	## Layer `from` of `m`, whose pictures are `art`'s and lie `by` farther in this one's cell, as its own layer `l`.
	func take(l: StringName, m: Move, from: StringName, art: TallSheet, by: Vector2) -> void:
		src[l] = m.src[from]
		at[l] = Transform2D(0.0, by) * m.at[from]
		whose[l] = art
		var kind: StringName = TallSheet.kind_of(l)
		if not kind.is_empty() and not kinds.has(kind):
			kinds.append(kind)

	## What is seen in its hand, of who holds `kind`: for a better one the basic one may stand.
	func shows(kind: StringName) -> StringName:
		for own: StringName in [kind, Gear.base(kind)] as Array[StringName]:
			if kinds.has(own):
				return own
		return BASIC if KINDS.has(kind) and kinds.has(BASIC) else NONE

	## The layer that is its body then.
	func body(kind: StringName) -> StringName:
		for own: StringName in [StringName("%s:%s" % [BODY, kind]), StringName("%s:%s" % [BODY, Gear.base(kind)])] as Array[StringName]:
			if src.has(own):
				return own
		return ARMED if src.has(ARMED) and (KINDS.has(kind) or not src.has(BODY)) else BODY


## By class; null: it has none.
static var _known: Dictionary[String, TallSheet] = {}
static var _coming: PackedStringArray = []  # whose pictures another thread reads (ask())
static var _due: PackedStringArray = []  # those of them that are taken in as they come (take_in())

var texture: Texture2D
var under: TallSheet = null  # of a suit (TallParts): the class's own, whose pictures are in every movement that no piece has
var foot: Vector2
var top: float
var both: bool = false  # it has eight rows: its left is drawn too
var warns: bool = false  # a foe's: his arm is up before his blow lands, whichever way he looks
var layers: Array[StringName] = []
var moves: Dictionary[StringName, Move] = {}
var _reaches: Dictionary[StringName, float] = {}  # reach(), and always(), once asked
var _always: Dictionary[StringName, bool] = {}
## By row, where its feet are as it stands (FootShade3D.feet_in, but from the foot); empty: its picture is still looked at.
var feet: Array[Vector3] = []
## Which of its dots are a body's, one of each SIEVE x SIEVE of them asked (TallView.hides); null: its picture is still looked at.
const SIEVE: int = 4
var solid: BitMap = null
var in_solid: Transform2D = Transform2D.IDENTITY  # where in `solid` a dot of the picture is
var _read_out: Image = null  # its picture, once spot() was asked for; and what that found: [where in the picture, where in the cell, by_end] -> dots
var _asked: bool = false
var reads: bool = false  # asked for, and not come yet: spot() finds nothing till then
var _spots: Dictionary[Array, Vector2] = {}


## What in its hand layer `l` belongs to; &"": it is always there, or a body.
static func kind_of(l: StringName) -> StringName:
	return StringName(String(l).get_slice(":", 1)) if String(l).contains(":") and not is_body(l) else &""


## Whether layer `l` is all of him, of which one alone is seen (Move.body).
static func is_body(l: StringName) -> bool:
	return String(l).get_slice(":", 0) == String(BODY)


## Whether layer `l` shines by itself.
static func shines(l: StringName) -> bool:
	return String(l).get_slice(":", 0) == GLOW


## The one that shows class `class_id`; null: it has its small body.
static func of(class_id: String) -> TallSheet:
	return named(Thief.look(class_id))


## The one in art/tall/ by this name, or null: of all but the classes it has to go into a cell of Cards3D.MIDDLE.
static func named(who: String) -> TallSheet:
	if not _known.has(who):
		_known[who] = _read(who, not Config.CLASSES.has(who))
	return _known[who]


## Has the pictures of `classes` read on another thread, before the first of them comes: a friend's would hold up the frame in which he does.
static func ask(classes: PackedStringArray) -> void:
	var names: PackedStringArray = []
	for c: String in classes:
		names.append(Thief.look(c))
	_request(names)


static func _request(names: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless":
		return  # the renderer there has no lock for its textures (DeepAhead)
	for who: String in names:
		if not _known.has(who) and not _coming.has(who) and ResourceLoader.exists(DIR + who + ".png") \
				and ResourceLoader.load_threaded_request(DIR + who + ".png") == OK:
			_coming.append(who)


## The sheets `names` are wanted soon: another thread reads their pictures, and take_in has them made, one a frame, as they come. Who asks for one
## before that (named) waits for it. Without a window: all of them now.
static func want(names: PackedStringArray) -> void:
	_request(names)
	for who: String in names:
		if not _coming.has(who):
			named(who)
		elif not _due.has(who):
			_due.append(who)


## Once a frame: makes one of those wanted whose picture is there.
static func take_in() -> void:
	for i: int in _due.size():
		var who: String = _due[i]
		if not _coming.has(who) or ResourceLoader.load_threaded_get_status(DIR + who + ".png") != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_due.remove_at(i)
			named(who)
			return


static func _picture(who: String) -> Texture2D:
	if not _coming.has(who):
		return load(DIR + who + ".png") as Texture2D
	_coming.remove_at(_coming.find(who))
	return ResourceLoader.load_threaded_get(DIR + who + ".png") as Texture2D


## Lets go of the textures.
static func forget() -> void:
	_known.clear()
	_due.clear()
	for who: String in _coming.duplicate():
		_picture(who)


static func _read(who: String, middle: bool) -> TallSheet:
	var file: String = DIR + who
	if not ResourceLoader.exists(file + ".png") or not FileAccess.file_exists(file + ".json"):
		return null
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(file + ".json"))
	var said: Dictionary = read if read is Dictionary else {}
	return made(_picture(who), said, who, middle)


## Out of `said` (the json's); null, with a warning, if it is not one.
static func made(p_texture: Texture2D, said: Dictionary, who: String, middle: bool = false) -> TallSheet:
	var s: TallSheet = TallSheet.new()
	s.texture = p_texture
	var why: String = "no picture" if p_texture == null else s._take(said)
	if why.is_empty() and not s._whole(middle):
		why = "not all of it is there"
	if why.is_empty():
		s.warns = s.moves.has(TallFoe.ATTACK) and not s.moves[TallFoe.ATTACK].lands.is_empty() and not s.moves[TallFoe.ATTACK].lands.has(0)
		FootShade3D.look(p_texture, func(img: Image) -> void:  # and keeps it till then
			s._find_feet(img)
			s._sieve(img))
		return s
	push_warning("TallSheet %s: %s" % [who, why])
	return null


## A piece's (TallParts), which is no figure by itself: of `said` what movements there are; none, if it is not as it should be.
static func piece(p_texture: Texture2D, said: Dictionary) -> TallSheet:
	var s: TallSheet = TallSheet.new()
	s.texture = p_texture
	if not s._take(said, false).is_empty() or not s._inside(false):
		s.moves.clear()
	return s


## Whose picture layer `l` of `m` is.
func owner(m: Move, l: StringName) -> TallSheet:
	var own: TallSheet = m.whose.get(l)
	return own if own != null else under if under != null else self


## Why it cannot be drawn by `said` ("": it can). `figure`: with a body, and something to stand by.
func _take(said: Dictionary, figure: bool = true) -> String:
	for key: String in ["foot", "top", "layers", "anims"]:
		if not said.has(key):
			return "no '%s'" % key
	if _number(said, "dots_per_tile", PER_TILE) != PER_TILE:
		return "not %d dots to a tile" % PER_TILE
	if not said["foot"] is Array or not said["layers"] is Array or not said["anims"] is Dictionary:
		return "not in its form"
	var at: Array = said["foot"]
	if at.size() != 2:
		return "not a foot"
	foot = Vector2(Village.real(at[0]), Village.real(at[1]))
	top = _number(said, "top", 0.0)
	both = said.has("rows") and Village.num(said["rows"]) == ROWS_8.size()
	if said.has("rows") and not both and Village.num(said["rows"]) != 5:
		return "%s rows" % said["rows"]
	for l: Variant in said["layers"]:
		layers.append(StringName(str(l)))
	var all: Dictionary = said["anims"]
	for m: String in all:
		var row: Dictionary = all[m]
		var why: String = _add(StringName(m), row, figure)
		if not why.is_empty():
			return "%s: %s" % [m, why]
	return "" if not figure or moves.has(IDLE) and layers.has(BODY) and moves.size() == all.size() else "nothing to stand by"


## Whether there is a body in all of it, in the png and in a cell round the foot. A json that is not as it should be ends _take before it can say so.
func _whole(middle: bool) -> bool:
	if not _inside(middle):
		return false
	for m: Move in moves.values():
		if not m.src.has(BODY) and not m.src.has(ARMED):
			return false
	return moves.has(IDLE) and moves[IDLE].src.has(BODY)


func _inside(middle: bool) -> bool:
	var png: Rect2 = Rect2(Vector2.ZERO, texture.get_size())
	var cell: Rect2 = Rect2(foot.floor() - Vector2(Cards3D.MIDDLE_FOOT if middle else Cards3D.SMALL_FOOT) * MapCam.DOTS_PX, Cards3D.MIDDLE if middle else Cards3D.TALL)
	for m: Move in moves.values():
		for l: StringName in m.src:
			for i: int in m.src[l].size():
				var src: Rect2 = m.src[l][i]
				if src.has_area() and not (png.encloses(src) and cell.encloses(Rect2(m.at[l][i], src.size))) or not src.has_area() and is_body(l):
					return false
	return true


func _add(m: StringName, said: Dictionary, bodied: bool = true) -> String:
	var a: Move = Move.new()
	a.frames = roundi(_number(said, "frames", 0))
	a.ticks = roundi(_number(said, "ticks", 0))
	a.way = _number(said, "dots_per_cycle", 0.0)
	var cells: Dictionary = said.get("cells", {})
	a.enter = roundi(_number(said, "enter", 0))
	a.enter_ticks = roundi(_number(said, "enter_ticks", ENTER_TICKS))
	if a.frames < 1 or m in LOOPS and a.ticks < 1 and a.way <= 0.0 or m == TallActs.DOWN and (a.ticks < 1 or not (said.get("enter") is float or said.get("enter") is int)) or bodied and not (cells.has(String(BODY)) or cells.has(String(ARMED))):
		return "no frames, no time or no body"
	if a.enter < 0 or a.enter >= a.frames or a.enter_ticks < 1:
		return "%d of %d frames to begin with, in %d ticks" % [a.enter, a.frames, a.enter_ticks]
	for l: StringName in layers:
		var of_it: Array = cells.get(String(l), [])
		if of_it.is_empty():
			continue
		var src: Array[Rect2] = []
		var at: PackedVector2Array = []
		for c: Array in of_it:
			src.append(Rect2(Village.real(c[0]), Village.real(c[1]), Village.real(c[2]), Village.real(c[3])) if c.size() == 6 else Rect2())
			at.append(Vector2(Village.real(c[4]), Village.real(c[5])) if c.size() == 6 else Vector2.ZERO)
		if a.rows == 0:
			a.rows = src.size() / a.frames
		if a.rows not in ([1, 2, ROWS_8.size()] if both else [1, 3, 5]) or m == IDLE and a.rows < 3 or src.size() != a.rows * a.frames:
			return "%d pictures of '%s' for %d frames" % [src.size(), l, a.frames]
		if src.any(func(r: Rect2) -> bool: return r.has_area()) and not kind_of(l).is_empty() and not a.kinds.has(kind_of(l)):
			a.kinds.append(kind_of(l))
		a.src[l] = src
		a.at[l] = at
	if said.get("lands", []) is Array:
		var lands: Array = said.get("lands", [])
		for of_row: Variant in lands:
			a.lands.append(roundi(Village.real(of_row)))
	else:
		a.lands.resize(a.rows)
		a.lands.fill(roundi(_number(said, "lands", 0.0)))
	for at_frame: int in a.lands:
		if at_frame < 0 or at_frame >= a.frames:
			return "it lands in %s of %d frames" % [a.lands, a.frames]
	if a.lands.size() not in [0, a.rows]:
		return "it lands in %s for %d rows" % [a.lands, a.rows]
	for p: Array in said.get("muzzle", []):
		a.muzzle.append(Vector2(Village.real(p[0]), Village.real(p[1])) - foot)
	if a.muzzle.size() not in [0, a.rows]:
		return "%d muzzles for %d rows" % [a.muzzle.size(), a.rows]
	moves[m] = a
	return ""


func _find_feet(img: Image) -> void:
	var m: Move = moves[IDLE]
	for row: int in m.rows:
		var cell: Rect2 = m.src[BODY][row * m.frames]
		var to: Vector2 = m.at[BODY][row * m.frames] - foot
		var f: Vector3 = FootShade3D.feet_in(img, Rect2i(cell), MapCam.DOTS_PX)
		feet.append(Vector3(f.x + to.x, f.y, -f.z - to.y))


func _sieve(img: Image) -> void:
	var small: Image = img.duplicate() as Image  # a headless renderer's is the texture's own
	small.resize(ceili(img.get_width() / float(SIEVE)), ceili(img.get_height() / float(SIEVE)), Image.INTERPOLATE_NEAREST)
	var by: Vector2 = Vector2(small.get_size()) / Vector2(img.get_size())
	in_solid = Transform2D(0.0, by, 0.0, Vector2(0.5, 0.5) - by / 2.0)  # the one that was asked is the first of its SIEVE x SIEVE: from its middle it is as far either way
	solid = BitMap.new()
	solid.create_from_image_alpha(small, 0.5)


## Where in `src` of its picture, whose corner is at `at` in a cell, the thing is that is there (dots from that corner): the end of it that is farthest from the
## hips if `by_end`, else its middle. INF: there is next to nothing, or the picture is not read out yet (FootShade3D.look).
func spot(src: Rect2, at: Vector2, by_end: bool) -> Vector2:
	if not _asked:
		_asked = true
		reads = true
		FootShade3D.look(texture, func(img: Image) -> void:
			_read_out = img
			reads = false)
	if _read_out == null:
		return Vector2.INF
	var key: Array = [src.position, at, by_end]
	if not _spots.has(key):
		_spots[key] = _find_spot(src, foot - Vector2(0.0, top * HIPS) - at, by_end)
	return _spots[key]


func _find_spot(src: Rect2, hips: Vector2, by_end: bool) -> Vector2:
	var bytes: PackedByteArray = _read_out.get_region(Rect2i(src)).get_data()
	var wide: int = int(src.size.x)
	var seen: PackedVector2Array = []
	var end: Vector2 = hips
	for i: int in bytes.size() / 4:
		if bytes[4 * i + 3] > 127:
			seen.append(Vector2(i % wide + 0.5, i / wide + 0.5))
			if seen[-1].distance_squared_to(hips) > end.distance_squared_to(hips):
				end = seen[-1]
	if seen.size() < FEW:
		return Vector2.INF
	var sum: Vector2 = Vector2.ZERO
	var n: int = 0
	for dot: Vector2 in seen:
		if not by_end or dot.distance_to(end) <= END:
			sum += dot
			n += 1
	return sum / n


## The row of `m` in which it looks to `side` (Aim.Sector).
func row_in(m: Move, side: int) -> int:
	return 0 if m.rows == 1 else int(looks_left(side)) if m.rows == 2 else ROWS_8[side] if m.rows == ROWS_8.size() else ROWS_3[side] if m.rows == 3 else ROWS[side]


## Whether that is another one's, mirrored.
func mirrors(m: Move, side: int) -> bool:
	return m.rows not in [2, ROWS_8.size()] and looks_left(side)  # a suit has eight of them where its class's own may have five


## How high over its feet the pictures of `m` reach (dots), arm and weapon and all; as high as it stands, if it has none.
func reach(m: StringName) -> float:
	if not moves.has(m):
		return top
	if _reaches.has(m):  # the bars ask for it in every frame
		return _reaches[m]
	var most: float = 0.0
	for l: StringName in moves[m].src:
		for i: int in moves[m].src[l].size():
			if moves[m].src[l][i] != Rect2():
				most = maxf(most, foot.y - moves[m].at[l][i].y)
	_reaches[m] = most
	return most


## Whether it has pictures of `kind` in all it does while it is up: none of what it carries comes and goes with its steps.
func always(kind: StringName) -> bool:
	if not _always.has(kind):
		_always[kind] = moves.keys().all(func(m: StringName) -> bool: return m in [TallActs.DEATH, TallActs.DOWN] or moves[m].kinds.has(kind))
	return _always[kind]


static func looks_left(side: int) -> bool:
	return side > Aim.Sector.SOUTH and side < Aim.Sector.NORTH


static func _number(said: Dictionary, key: String, other: float) -> float:
	return Village.real(said[key]) if said.has(key) else other


## Which of its movements shows `m`.
func shows(m: StringName) -> StringName:
	if moves.has(m):
		return m
	for other: StringName in INSTEAD.get(m, []):
		if moves.has(other):
			return other
	return IDLE
