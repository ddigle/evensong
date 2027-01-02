class_name SaintView
extends BossView
## 2-3 (● gameplay-design §9 R77): the corrupted saint's picture and, for BossFightView, its attacks on the ground. Its sheets and effects are
## SaintArt's. Drawn in code: the warnings (the scatter's circles, the cross's four lines, the slam's circle filling up), measured from the
## rules' own numbers, and the ward: while its feet are on a corruption pool (a blow then does half) ash motes turn round its hem; a halved
## blow shuts a grey ring round it and its number is grey (Feel.Tone.WARDED), so a player sees why the damage is low.

## IMPL: the ward's grey (the HUD bar's fill too) and the dots of the cross's warning (old gold, brief §4 faith row).
const WARD: Color = Color8(0x8f, 0x84, 0x76)
const LIGHT: Color = Color8(0xf4, 0xc9, 0x5d)
## IMPL: its halo's light (px over the feet; Config.SAINT_LIGHT_*), where the fallen halo lies, the ward's motes and ring.
const HALO_UP: float = 36.0
const FALLEN_HALO_UP: float = 5.0
const MOTES: int = 6
const WARD_RING_PX: float = 18.0
## The rising picture's frame on which its roots hide a whole body (below).
const ROOT_UP_FRAME: int = 2
## PROVISIONAL (by eye): in so many ticks it is up where it comes out of the ground itself (risen), long before it may spit (Config.SAINT_ROOT_RISE_TICKS).
const UP_TICKS: int = 16
## IMPL: a scatter's blob is seen falling this many ticks, from this high (px).
const DROP_TICKS: int = 24
const DROP_HEIGHT_PX: float = 96.0
## PROVISIONAL (not seen in a window yet): how high over the way from his hand to where it lands a thrown blob goes, in the middle of it.
const THROW_HEIGHT_PX: float = 48.0
## IMPL: the cross's warning: the dots' spacing along a beam's two edges and its middle line.
const LINE_DOT_PX: float = 3.0
## IMPL: what fills each warning up as its blow comes (the slam's circle, the beams' strips, the scatter's circles).
const FILL: Color = BossFightView.FILL
## The HUD boss bar's icon (Hud.show_boss, the leader's mitre's place): a cracked halo over a hollow face.
const HALO_MAP: Array = [
	"..gggg..",
	".gk..gg.",
	"gg.....g",
	"g.kkkk.g",
	"gkssssk.",
	".ksssskg",
	".kFssFk.",
	".ksssSk.",
	"..kSSk..",
	".kSkkSk.",
	"kSSSSSSk",
	"kkkkkkkk",
]
const HALO_COLOURS: Dictionary[String, Color] = {
	"k": Color8(0x1a, 0x17, 0x14), "g": Color8(0xc9, 0x93, 0x2b), "s": Color8(0xef, 0xe3, 0xc6), "S": Color8(0xa3, 0x9d, 0x92),
	"F": Color8(0xff, 0x7a, 0x1a),
}

var ward: Node2D
## The light of its fallen halo (dead).
var ember: PointLight2D
## Its feet are on a pool now (BossFightView.sync); the ticks the last halved blow still shows.
var warded: bool = false
var ward_ticks: int = 0
var _clock: int = 0
## The last effect a sound played for (BossFight's ids only go up).
var _heard: int = 0


func _init() -> void:
	super()
	name = &"Saint"
	ember = TorchLight.make(Config.SAINT_DEAD_LIGHT_RADIUS_PX, Config.SAINT_DEAD_LIGHT_ENERGY, Vector2(0.0, -FALLEN_HALO_UP))
	ember.name = &"FallenHalo"
	ember.color = Config.SAINT_LIGHT_COLOR
	ember.enabled = false
	add_child(ember)
	ward = Node2D.new()
	ward.name = &"Ward"
	ward.material = FixtureView.unshaded_material()
	ward.draw.connect(_draw_ward)
	add_child(ward)


func who() -> StringName:
	return BossSim.SAINT


func _make_light() -> PointLight2D:
	var l: PointLight2D = TorchLight.make(Config.SAINT_LIGHT_RADIUS_PX, Config.SAINT_LIGHT_ENERGY, Vector2(0.0, -HALO_UP))
	l.color = Config.SAINT_LIGHT_COLOR
	return l


func show_sim(b: BossSim) -> void:
	super(b)
	ward_ticks = b.ward_ticks
	ember.enabled = not b.alive()
	if b.alive():
		light.energy = Config.SAINT_LIGHT_ENERGY * fire
	else:  # its light goes out over the death frames as the fallen halo's comes up, and that one stays
		var left: float = 1.0 - float(b.state_ticks) / (Config.HERETIC_DEATH_FRAME_TICKS * BossSim.FRAME_COUNTS[BossSim.Anim.DEATH])
		light.energy = Config.SAINT_LIGHT_ENERGY * maxf(left, 0.0)
		ember.energy = Config.SAINT_DEAD_LIGHT_ENERGY * (1.0 - maxf(left, 0.0))
		light.visible = left > 0.0
		light.enabled = light.visible
	_clock += CombatView.steps
	ward.queue_redraw()


func _show_picture(b: BossSim, row: int, _mirror: float) -> void:
	var pose: Array = SaintArt.pose(b)
	var name_now: String = pose[0]
	frame = pose[1]
	anim = b.anim()
	body.texture = SaintArt.sheet(name_now)
	glow.texture = SaintArt.glow(name_now)
	glow.visible = glow.texture != null
	body.region_rect = Rect2(Vector2(frame * SaintArt.CELL.x, row * SaintArt.CELL.y), Vector2(SaintArt.CELL))
	glow.region_rect = body.region_rect
	body.position = -Vector2(SaintArt.FEET)
	glow.position = body.position
	light.position = Vector2(0.0, -HALO_UP)


## The motes round its hem while its feet are on a pool, and the ring a halved blow shuts round it.
func _draw_ward() -> void:
	if warded:
		for i: int in MOTES:
			var a: float = TAU * i / MOTES + _clock * 0.05
			var at: Vector2 = Vector2(cos(a) * 15.0, sin(a) * 5.0 - 4.0 - float((_clock + i * 9) % 24) / 4.0)
			ward.draw_rect(Rect2(at.round(), Vector2(2, 2)), WARD)
	if ward_ticks > 0:
		var share: float = float(ward_ticks) / Config.SAINT_WARD_SHOW_TICKS
		var middle: Vector2 = Vector2(0.0, -middle_up())
		BossFightView._ring(ward, middle, WARD_RING_PX + 8.0 * share, WARD, 2.0)
		BossFightView._ring(ward, middle, WARD_RING_PX + 8.0 * share - 1.0, Color(WARD, 0.5), 2.0)


# --- its attacks (BossFightView's ground and above layers, unshaded) -----------------------------------------------------------

## Under the figures: the slam's circle filling up, the cross's lines and then its light, what its blows leave for a moment.
static func draw_ground(ci: CanvasItem, fight: BossFight) -> void:
	var b: BossSim = fight.sim
	var told: bool = DeepWarn.tells  # R112: a wide dungeon's picture draws the warnings itself
	if slams(b) and not told:  # its fill: BossFightView.fills
		var r: float = BossSim.attack_num(b.attack, "radius_px")
		var share: float = float(b.state_ticks) / BossSim.strike_tick(b.attack)
		BossFightView._ring(ci, b.pos, r, BossFightView.ORANGE, 2.0)
		BossFightView._ring(ci, b.pos, r - 1.0, BossFightView.SCARLET, 2.0)
		BossFightView._ring(ci, b.pos, r * share, BossFightView.SCARLET, 2.0)
	for m: BossFight.Beam in fight.beams:
		if m.struck:
			if not OurRings3D.draws():
				_light(ci, m)
		elif not told:
			_line(ci, m)
	for f: BossFight.Flash in fight.flashes if not OurRings3D.draws() else [] as Array[BossFight.Flash]:
		_flash(ci, f)


## His slam is on its way.
static func slams(b: BossSim) -> bool:
	return b.state == BossSim.State.ATTACK and BossSim.like(b.attack) == BossSim.Attack.SLAM and not b.stunned() and b.state_ticks < BossSim.strike_tick(b.attack)


## Over the figures: the scatter's blobs coming down on their circles, or, of one whose hand is known (BossFightView.thrown), from there.
static func draw_above(ci: CanvasItem, fight: BossFight, thrown: Dictionary[int, Vector3]) -> void:
	if Stuck3D.draws():
		return  # it flies them itself
	for c: BossFight.Circle in fight.circles:
		var from: Vector3 = thrown.get(c.id, Vector3.INF)
		var seen: Vector3 = blob_at(c, from)
		if seen == Vector3.INF:
			continue
		var on: Vector2 = Vector2(seen.x, seen.y)
		var at: Vector2 = (on - Vector2(0.0, seen.z)).round() + BossFightView.moved(on, seen.z)
		_frame(ci, SaintArt.DROP, SaintArt.strip(SaintArt.DROP), SaintArt.fx_frame(SaintArt.DROP, c.age) % SaintArt.fx_frames(SaintArt.DROP), at)


## The place on the ground under circle `c`'s blob and how high it is over that (px); INF: it is not in the air. `from`: the same of the hand it left (INF: it
## only comes down). `later`: so many ticks from now, of one that is in the air now.
static func blob_at(c: BossFight.Circle, from: Vector3, later: int = 0) -> Vector3:
	if not c.pool or c.erupted:
		return Vector3.INF
	if from != Vector3.INF:
		var t: float = inverse_lerp(BossSim.picture_blow_tick(BossSim.Attack.SCATTER), c.telegraph, c.age + later)
		return from.lerp(Vector3(c.pos.x, c.pos.y, 0.0), t) + Vector3(0.0, 0.0, THROW_HEIGHT_PX * 4.0 * t * (1.0 - t))
	if c.left() > DROP_TICKS:
		return Vector3.INF
	var share: float = float(c.left() - later) / DROP_TICKS
	return Vector3(c.pos.x, c.pos.y, DROP_HEIGHT_PX * share * absf(share))


## For how many ticks that blob, which is in the air, has been there.
static func blob_ticks(c: BossFight.Circle, from: Vector3) -> int:
	return c.age - BossSim.picture_blow_tick(BossSim.Attack.SCATTER) if from != Vector3.INF else DROP_TICKS - c.left()


## A beam's warning: its two edges and its middle line, the middle's dots running out, and its strip filling up from the body (full: it strikes).
static func _line(ci: CanvasItem, m: BossFight.Beam) -> void:
	ci.draw_set_transform(m.from, m.dir.angle())
	ci.draw_rect(Rect2(0.0, -m.half_width, m.length * clampf(float(m.age) / maxi(m.telegraph, 1), 0.0, 1.0), m.half_width * 2.0), FILL)
	ci.draw_set_transform(Vector2.ZERO)
	var side: Vector2 = m.dir.orthogonal() * m.half_width
	var d: float = 0.0
	while d <= m.length:
		BossFightView._dot(ci, m.from + m.dir * d + side, BossFightView.ORANGE)
		BossFightView._dot(ci, m.from + m.dir * d - side, BossFightView.ORANGE)
		d += LINE_DOT_PX
	d = fmod(m.age * 1.5, LINE_DOT_PX * 4.0)
	while d <= m.length:
		ci.draw_rect(Rect2((m.from + m.dir * d).floor(), Vector2(2, 2)), LIGHT)
		d += LINE_DOT_PX * 4.0


## A struck beam's light, going out over its show ticks.
static func _light(ci: CanvasItem, m: BossFight.Beam) -> void:
	var share: float = float(m.shown) / maxi(m.show, 1)
	var slant: bool = is_equal_approx(absf(m.dir.x), absf(m.dir.y))  # the strip of a slant lies at just 45 degrees; the demon's go every way
	var fx: String = SaintArt.BEAM_DIAG if slant else SaintArt.BEAM
	var tex: Texture2D = SaintArt.strip(fx)
	var n: int = SaintArt.fx_frames(fx)
	var src: Rect2 = SaintArt.fx_rect(fx, mini(int(share * n), n - 1))
	var anchor: Vector2 = Vector2(SaintArt.fx_anchor(fx))
	if slant:  # drawn south-east, flipped for the other three; cut square across its line like the straight one
		ci.draw_set_transform(m.from.round(), 0.0, Vector2(signf(m.dir.x), signf(m.dir.y)))
		var along: Vector2 = Vector2.ONE.normalized()
		var side: Vector2 = along.orthogonal() * m.half_width
		var quad: PackedVector2Array = [side, along * m.length + side, along * m.length - side, -side]
		var uvs: PackedVector2Array = []
		for q: Vector2 in quad:
			uvs.append((src.position + anchor + q) / tex.get_size())
		ci.draw_colored_polygon(quad, Color.WHITE, uvs, tex)
	else:
		ci.draw_set_transform(m.from.round(), m.dir.angle())
		src.size.x = minf(roundf(m.length), src.size.x)
		ci.draw_texture_rect_region(tex, Rect2(-anchor, src.size), src)
	ci.draw_set_transform(Vector2.ZERO)


## What a blow leaves for a moment: its strip once (a root's rising stands among the figures: rise_sprite).
static func _flash(ci: CanvasItem, f: BossFight.Flash) -> void:
	if f.what == &"rise":
		return
	var fx: String = SaintArt.LAND if f.what == &"land" else SaintArt.SLAM
	if SaintArt.fx_frame(fx, f.age) < SaintArt.fx_frames(fx):
		_frame(ci, fx, SaintArt.strip(fx), SaintArt.fx_frame(fx, f.age), f.pos)


static func _frame(ci: CanvasItem, fx: String, tex: Texture2D, f: int, at: Vector2) -> void:
	var src: Rect2 = SaintArt.fx_rect(fx, f)
	ci.draw_texture_rect_region(tex, Rect2(at.round() - Vector2(SaintArt.fx_anchor(fx)), src.size), src)


## The roots bursting out of a pool round the one that grows there: a y-sorted figure just in front of it, or null (over, or the picture is of whole dots: there
## the ground breaks open as it does for every other root, Burst3D, and it comes up out of it, risen).
static func rise_sprite(f: BossFight.Flash) -> Node2D:
	if Burst3D.draws() or f.what != &"rise" or SaintArt.fx_frame(SaintArt.RISE, f.age) >= SaintArt.fx_frames(SaintArt.RISE):
		return null
	var n: Node2D = Node2D.new()
	n.name = StringName("RootRise_%d" % f.id)
	n.position = f.pos.round() + Vector2.DOWN
	var s: Sprite2D = Sprite2D.new()
	s.name = &"Sprite"
	s.texture = SaintArt.strip(SaintArt.RISE)
	s.centered = false
	s.region_enabled = true
	s.material = FixtureView.unshaded_material()  # it reads in the dark, like the other effects
	s.position = Vector2.UP - Vector2(SaintArt.fx_anchor(SaintArt.RISE))
	n.add_child(s)
	return n


## The one growing out of the pool at `at` is still below: the roots round it (rise_sprite) are not up yet (RISE's frames before ROOT_UP_FRAME).
static func below(fight: BossFight, at: Vector2) -> bool:
	if fight == null or Burst3D.draws():
		return false
	for f: BossFight.Flash in fight.flashes:
		if f.what == &"rise" and f.pos.distance_to(at) < 2.0 and SaintArt.fx_frame(SaintArt.RISE, f.age) < ROOT_UP_FRAME:
			return true
	return false


## How much (0 .. 1) of the root that grows out of the pool at `at` is over the ground where the picture is of whole dots; 1: it stands, as every other.
static func risen(fight: BossFight, at: Vector2) -> float:
	if fight != null and Burst3D.draws():
		for f: BossFight.Flash in fight.flashes:
			if f.what == &"rise" and f.pos.distance_to(at) < 2.0:
				return 1.0 - pow(1.0 - clampf(float(f.age) / UP_TICKS, 0.0, 1.0), 2.0)
	return 1.0


## Moves `n` (rise_sprite's) on to `f`'s frame now. Returns false once it is over.
static func show_rise(n: Node2D, f: BossFight.Flash) -> bool:
	var i: int = SaintArt.fx_frame(SaintArt.RISE, f.age)
	(n.get_node(^"Sprite") as Sprite2D).region_rect = SaintArt.fx_rect(SaintArt.RISE, i)
	return i < SaintArt.fx_frames(SaintArt.RISE)


## BossFight.Flash.what -> its sound.
const FLASH_SOUNDS: Dictionary[StringName, StringName] = {&"slam": &"saint_slam", &"rise": &"root_rise", &"land": &"pool_land"}


func flash_sound(what: StringName) -> StringName:
	return FLASH_SOUNDS.get(what, &"")


func beam_sound() -> StringName:
	return &"saint_light"


## The sounds of what its blows did since the last sync (view only; its warnings, waking and phase: SfxEars) and the slam's shake near the
## local player. Several circles landing on one tick are one sound (Sfx). R84 (사람이 정함): a flash or a beam already older than
## HereticKindsView.LATE_TICKS when first seen (a player who came in during the fight: the map entry's landed circles) makes no sound.
func hear(fight: BossFight) -> void:
	var last: int = _heard
	for f: BossFight.Flash in fight.flashes:
		if f.id > _heard and is_visible_in_tree() and f.age <= HereticKindsView.LATE_TICKS:
			Sfx.play(flash_sound(f.what), f.pos)
			var me: Player = Feel.local_player()
			if f.what == &"slam" and me != null and me.sim_position.distance_to(f.pos) <= Config.SHAKE_NEAR_PX:
				PlayerCamera.add_trauma(Config.SHAKE_HURT)
		last = maxi(last, f.id)
	for m: BossFight.Beam in fight.beams:
		if m.struck and m.id > _heard:
			if is_visible_in_tree() and m.id == fight.beams[0].id and m.shown <= HereticKindsView.LATE_TICKS:
				Sfx.play(beam_sound(), m.from)
			last = maxi(last, m.id)
	_heard = last
