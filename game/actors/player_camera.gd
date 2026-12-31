class_name PlayerCamera
extends Camera2D
## Camera centred on one player (● gameplay-design §1: each player has an independent camera).
## It sits on whole pixels (the player node is already rounded) and stays inside `bounds` (the map),
## so no void shows at the edges; where the map is smaller than the view it centres on the map.
## It runs after the players' _process (process_priority 1), so it follows the position the target
## is drawn at this frame (Player draws between simulation ticks).
## 2-1a (view only, core/feel.gd): it leans toward the mouse (● gameplay-design §1 R58, weakly: Config.CAMERA_LEAD_*; only
## once the player has moved the mouse, never under a test aim, with a panel open or with `lead_on` off) and shakes (add_trauma,
## Config.SHAKE_*). The lean is clamped with the player into the map; the shake goes on after the clamp (a few px of the
## edge can show for a moment) and Player.mouse_world takes it back out, so the aim never shakes.
## R79 (view only): glance() shows a place just off the screen for a moment (the altar being raised from a bench away from it): the camera goes
## over by only as much as that place needs, the player stays on the screen, and it comes back by itself.

## So near the picture's edge (px) whoever a glance starts from is taken at most, and what it shows, where it cannot hold both with their margins.
const EDGE_PX: float = 2.0

var target: Node2D
var bounds: Rect2 = Rect2()
## 2-1a: the lean is on (tests that check the aim turn it off) and a panel is open (Main sets it each tick: no lean then).
var lead_on: bool = true
var panel_open: bool = false
## 2-1a: the shake's trauma (0..1) and the offset it gives now (whole px).
var trauma: float = 0.0
## The part of it that is never added to another (raise_trauma): the stronger of the two shakes.
var raised: float = 0.0
var shake: Vector2 = Vector2.ZERO
## GameSettings.shake: the part of every shake that is left (0: it never shakes). Half is half as long as well, as the weak ones are all 1 px.
static var shake_share: float = 1.0
var _lead: Vector2 = Vector2.ZERO
var _by_map: bool = false  # `zoom` is the map's
## R79: the place a glance shows, how long it stays (sec) and how far it is (sec; below 0: no glance).
var _glance_at: Vector2 = Vector2.ZERO
var _glance_hold: float = 0.0
var _glance_age: float = -1.0
var _shake_next_ms: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

static var _live: PlayerCamera = null


func _ready() -> void:
	process_priority = 1
	position_smoothing_enabled = false
	_rng.randomize()
	follow()


func _enter_tree() -> void:
	_live = self


func _exit_tree() -> void:
	if _live == self:
		_live = null


func _process(delta: float) -> void:
	_step(delta)
	follow()


func follow() -> void:
	if target == null or not is_instance_valid(target):
		return
	if MapCam.now.share > 0.0 or _by_map:  # R112: a new map's shows a set height of the world
		_by_map = MapCam.now.share > 0.0
		zoom = get_viewport_rect().size / MapCam.now.view_of(get_viewport_rect().size)
	var view: Vector2 = get_viewport_rect().size / zoom
	var at: Vector2 = target.global_position.round() + _lead.round()
	if _glance_age >= 0.0:
		at += (_shift(inside(at, bounds, view), _glance_at, view) * glance_share(_glance_age, _glance_hold)).round()
	global_position = inside(at, bounds, view).round() + shake


## clamp_center for a picture of `view` px. With a new map's camera `at` is the player's place in the picture, under its middle, and it is moved by a
## share of the picture at most (MapCam.PULL): his head would leave it. Wood or rock stands past the map's edge.
static func inside(at: Vector2, area: Rect2, view: Vector2) -> Vector2:
	var seen: Vector2 = view * _deep()
	if MapCam.now.share == 0.0:
		return clamp_center(at, area, seen)
	if MapCam.now.turns != 0:
		return at  # PROVISIONAL: what a turned picture shows is no box of the map's; past its edge there is the land's own end
	var under: Vector2 = Ground3D.over_ground(Vector2(0.0, MapCam.now.below(view.y)))
	var most: float = MapCam.PULL * seen.y
	var to: Vector2 = clamp_center(at - under, area, seen) + under
	return Vector2(to.x, clampf(to.y, at.y - most, at.y + most))


## How many px of the ground a px of the screen shows, each way (the 3D view looks at it aslant: Ground3D.per_px).
static func _deep() -> Vector2:
	return Vector2(1.0, Ground3D.per_px())


## glance_shift on the ground: `view` and its margins are the screen's px.
static func _shift(from: Vector2, at: Vector2, view: Vector2) -> Vector2:
	var under: Vector2 = Vector2(0.0, MapCam.now.below(view.y))  # `from` is the player's place in the picture
	var by: Vector2 = glance_shift(MapCam.now.in_picture(from) / _deep() - under, MapCam.now.in_picture(at) / _deep(), view)
	by.y = maxf(by.y, minf(under.y + _margin(Config.GLANCE_KEEP_PX, view).y - view.y / 2.0, 0.0))
	return MapCam.now.on_map(Ground3D.over_ground(by))


## R79: shows map point `at` for `hold` seconds. Returns how long the camera takes to get there (sec); 0: no glance, `at` is well on the screen
## already or so far off that the player would leave it (in the turned look: before it is in the picture at all).
func glance(at: Vector2, hold: float) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var view: Vector2 = get_viewport_rect().size / zoom
	var from: Vector2 = inside(target.global_position.round(), bounds, view)
	var shift: Vector2 = _shift(from, at, view)
	var short: Vector2 = (MapCam.now.in_picture(_shift(from + shift, at, view)) / _deep()).abs()  # so much nearer the edge than it should be
	var inset: Vector2 = _margin(Config.GLANCE_INSET_PX, view)
	if shift == Vector2.ZERO or (short.x > inset.x or short.y > inset.y if MapCam.now.dotted else _shift(from + shift, at, view).length() > 0.5):
		return 0.0
	_glance_at = at
	_glance_hold = hold
	_glance_age = 0.0
	return Config.GLANCE_GO_SEC


## R79: the least move of a `view`-sized view centred on `from` that has `at` Config.GLANCE_INSET_PX inside it, at most what keeps `from` (the
## player) Config.GLANCE_KEEP_PX inside; where the turned look's picture just holds both, `from` goes on toward its very edge (EDGE_PX) till `at` is at the other.
static func glance_shift(from: Vector2, at: Vector2, view: Vector2) -> Vector2:
	var room: Vector2 = view / 2.0 - _margin(Config.GLANCE_INSET_PX, view)
	var keep: Vector2 = view / 2.0 - _margin(Config.GLANCE_KEEP_PX, view)
	var d: Vector2 = at - from
	if not MapCam.now.dotted:
		return (d - d.clamp(-room, room)).clamp(-keep, keep)
	var by: Vector2 = (d - d.clamp(-room, room)).clamp(-keep, keep)
	var edge: Vector2 = view / 2.0 - Vector2(EDGE_PX, EDGE_PX)
	var more: Vector2 = d - (d - by).clamp(-edge, edge)
	return Vector2(more.x if absf(more.x) <= edge.x else by.x, more.y if absf(more.y) <= edge.y else by.y)


## A margin of `px` in Config.VIEW_SIZE: in the turned look, whose picture shows a quarter as much of the world, the same share of it.
static func _margin(px: Vector2, view: Vector2) -> Vector2:
	return px if not MapCam.now.dotted else px * (view / Vector2(Config.VIEW_SIZE)).min(Vector2.ONE)


## R79: how much of the move shows `age` seconds into a glance that stays `hold` (there and back, eased).
static func glance_share(age: float, hold: float) -> float:
	var back: float = age - Config.GLANCE_GO_SEC - hold
	return smoothstep(0.0, 1.0, age / Config.GLANCE_GO_SEC) if back <= 0.0 else 1.0 - smoothstep(0.0, 1.0, back / Config.GLANCE_BACK_SEC)


## The camera in the tree (null: none).
static func live() -> PlayerCamera:
	return _live if _live != null and is_instance_valid(_live) else null


## 2-1a: adds `amount` to the live camera's trauma, up to `most`.
static func add_trauma(amount: float, most: float = 1.0) -> void:
	var c: PlayerCamera = live()
	if c != null:
		c.trauma = maxf(c.trauma, minf(c.trauma + amount * shake_share, most * shake_share))


## The same for what is not added to anything: of several such at once, and of them and the rest, the strongest alone shakes.
static func raise_trauma(amount: float) -> void:
	var c: PlayerCamera = live()
	if c != null:
		c.raised = maxf(c.raised, minf(amount, 1.0) * shake_share)


## How much it shakes now (0..1).
func felt() -> float:
	return maxf(trauma, raised)


## 2-1a: the live camera's shake offset now (Player.mouse_world takes it out of the aim).
static func shake_now() -> Vector2:
	var c: PlayerCamera = live()
	return c.shake if c != null else Vector2.ZERO


## 2-1a: the lean for a mouse `off` px from the screen's middle.
static func lead_of(off: Vector2) -> Vector2:
	return (off * Config.CAMERA_LEAD_SHARE).limit_length(Config.CAMERA_LEAD_MAX_PX)


func _step(delta: float) -> void:
	if _glance_age >= 0.0:
		_glance_age += delta
		if _glance_age >= Config.GLANCE_GO_SEC + _glance_hold + Config.GLANCE_BACK_SEC:
			_glance_age = -1.0
	var want: Vector2 = Vector2.ZERO
	var p: Player = target as Player if target != null and is_instance_valid(target) else null
	if lead_on and not panel_open and p != null and Pad.on:
		want = lead_of(Pad.lean())
	elif lead_on and not panel_open and p != null and p.mouse_used():
		want = lead_of(get_global_mouse_position() - get_screen_center_position() - Vector2(0.0, MapCam.now.below(get_viewport_rect().size.y / zoom.y)))
	_lead = _lead.lerp(MapCam.now.on_map(Ground3D.over_ground(want)), 1.0 - exp(-Config.CAMERA_LEAD_RATE * delta))
	trauma = maxf(trauma - Config.SHAKE_DECAY_PER_SEC * delta, 0.0)
	raised = maxf(raised - Config.SHAKE_DECAY_PER_SEC * delta, 0.0)
	var much: float = felt()
	if much <= 0.0:
		shake = Vector2.ZERO
		return
	var now: int = Time.get_ticks_msec()
	if now >= _shake_next_ms:
		_shake_next_ms = now + Config.SHAKE_STEP_MS
		var a: float = maxf(Config.SHAKE_MAX_PX * much * much, 1.0)
		shake = Vector2(_rng.randf_range(-a, a), _rng.randf_range(-a, a)).round()
		if shake == Vector2.ZERO:
			shake.x = 1.0 if _rng.randi() % 2 == 0 else -1.0  # every step moves at least 1 px while there is trauma


## The ground of a map of `area` that the picture of a player whose feet are at `feet` may show, in the widest window: Config.NET_CREATURE_VIEW_PX, held at
## the map's edge as the camera is; `deep`: so many times as far north and south (the map's camera, MapCam.told).
static func widest(feet: Vector2, area: Rect2, deep: float) -> Rect2:
	var view: Vector2 = Config.NET_CREATURE_VIEW_PX * Vector2(2.0, 2.0 * deep)
	return Rect2(clamp_center(feet - Vector2(0.0, Config.NET_CREATURE_VIEW_NORTH_PX * deep), area, view) - view / 2.0, view)


## Closest view centre to `p` that keeps a `view`-sized view inside `area` (centred on an axis where
## the area is smaller than the view). An empty area does not clamp.
static func clamp_center(p: Vector2, area: Rect2, view: Vector2) -> Vector2:
	if area.size == Vector2.ZERO:
		return p
	var half: Vector2 = view / 2.0
	var lo: Vector2 = area.position + half
	var hi: Vector2 = area.end - half
	var out: Vector2 = p
	out.x = area.get_center().x if lo.x > hi.x else clampf(p.x, lo.x, hi.x)
	out.y = area.get_center().y if lo.y > hi.y else clampf(p.y, lo.y, hi.y)
	return out
