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

var target: Node2D
var bounds: Rect2 = Rect2()
## 2-1a: the lean is on (tests that check the aim turn it off) and a panel is open (Main sets it each tick: no lean then).
var lead_on: bool = true
var panel_open: bool = false
## 2-1a: the shake's trauma (0..1) and the offset it gives now (whole px).
var trauma: float = 0.0
var shake: Vector2 = Vector2.ZERO
var _lead: Vector2 = Vector2.ZERO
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
	var view: Vector2 = get_viewport_rect().size / zoom
	global_position = clamp_center(target.global_position.round() + _lead.round(), bounds, view).round() + shake


## The camera in the tree (null: none).
static func live() -> PlayerCamera:
	return _live if _live != null and is_instance_valid(_live) else null


## 2-1a: adds `amount` to the live camera's trauma (at most 1).
static func add_trauma(amount: float) -> void:
	var c: PlayerCamera = live()
	if c != null:
		c.trauma = minf(c.trauma + amount, 1.0)


## 2-1a: the live camera's shake offset now (Player.mouse_world takes it out of the aim).
static func shake_now() -> Vector2:
	var c: PlayerCamera = live()
	return c.shake if c != null else Vector2.ZERO


## 2-1a: the lean for a mouse `off` px from the screen's middle.
static func lead_of(off: Vector2) -> Vector2:
	return (off * Config.CAMERA_LEAD_SHARE).limit_length(Config.CAMERA_LEAD_MAX_PX)


func _step(delta: float) -> void:
	var want: Vector2 = Vector2.ZERO
	var p: Player = target as Player if target != null and is_instance_valid(target) else null
	if lead_on and not panel_open and p != null and p.mouse_used():
		want = lead_of(get_global_mouse_position() - get_screen_center_position())
	_lead = _lead.lerp(want, 1.0 - exp(-Config.CAMERA_LEAD_RATE * delta))
	trauma = maxf(trauma - Config.SHAKE_DECAY_PER_SEC * delta, 0.0)
	if trauma <= 0.0:
		shake = Vector2.ZERO
		return
	var now: int = Time.get_ticks_msec()
	if now >= _shake_next_ms:
		_shake_next_ms = now + Config.SHAKE_STEP_MS
		var a: float = maxf(Config.SHAKE_MAX_PX * trauma * trauma, 1.0)
		shake = Vector2(_rng.randf_range(-a, a), _rng.randf_range(-a, a)).round()
		if shake == Vector2.ZERO:
			shake.x = 1.0 if _rng.randi() % 2 == 0 else -1.0  # every step moves at least 1 px while there is trauma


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
