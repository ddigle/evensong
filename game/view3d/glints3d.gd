class_name Glints3D
extends Node3D
## View only: the light a hit spark (Feel.Spark) throws on the ground and on whoever stands round it. A few lamps that take turns.

## PROVISIONAL (by eye): how many at once, how long (s), how wide (units), how bright at night and by day.
const MOST: int = 4
const SEC: float = 0.22
const REACH: float = 3.4
const NIGHT: float = 5.0
const DAY: float = 1.6
const SEEN: float = 340.0  # px from the player: a fight out of the picture takes no lamp
const WARM: Color = Color(1.0, 0.74, 0.4)  # a white spark's own picture is gold

var _lamps: Array[OmniLight3D] = []
var _left: PackedFloat32Array = []  # 1 .. 0
var _most: PackedFloat32Array = []
var _sec: PackedFloat32Array = []
var _next: int = 0
var _ground: Ground3D
var _hour: Callable


func setup(ground: Ground3D, hour: Callable) -> void:
	_ground = ground
	_hour = hour
	for i: int in MOST:
		var l: OmniLight3D = OmniLight3D.new()
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lamps.append(l)
		_left.append(0.0)
		_most.append(0.0)
		_sec.append(SEC)


func flash(feet: Vector2, up: float, tint: Color, size: float, sec: float = SEC) -> void:
	if View3D.live != null and View3D.live.main.player != null and View3D.live.main.player.position.distance_to(feet) > SEEN:
		return
	var l: OmniLight3D = _lamps[_next]
	var h: float = _hour.call()
	l.position = _ground.at(feet, maxf(up, 6.0)) + Vector3(0.0, 0.0, 0.4)  # before the body, or its card would stay dark
	l.light_color = tint * WARM if tint.get_luminance() > 0.95 else tint
	l.omni_range = REACH * lerpf(0.7, 1.0, clampf(size, 0.0, 1.0))
	_most[_next] = lerpf(DAY, NIGHT, h) * size
	_left[_next] = 1.0
	_sec[_next] = sec
	_next = (_next + 1) % MOST


func follow(delta: float) -> void:
	for i: int in MOST:
		if _left[i] > 0.0:
			_lamps[i].light_energy = _most[i] * _left[i] * _left[i]
			_left[i] = maxf(_left[i] - delta / _sec[i], 0.0)
			_lamps[i].visible = _left[i] > 0.0


func lit() -> int:
	var n: int = 0
	for l: OmniLight3D in _lamps:
		n += int(l.visible)
	return n
