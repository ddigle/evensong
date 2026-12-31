class_name Rumble
## 게임패드의 진동 (R89's controller): the hand feels, once each, what the local player's own blows meet and what he is struck by (Feel, where the camera shakes for
## them), and nothing else: nothing that lasts (a bow drawn, a poison), and nothing the picture and the sounds do not tell. Screen only: no rule, no save of a
## world, nothing sent. Only while the controller is in hand (Pad.on) and the settings do not have it off (`on`, GameSettings.rumble; the camera's own shake is
## another switch).
##
## Two motors, so that the hand tells the two apart: MINE, the small one, short and light: a blow by its weight (Config.BLOW_WEIGHTS), a wall or a tree chipped, a
## bolt knocked down. TAKEN, the big one, low and longer: HP lost, by how much, and going down. What shakes the ground alone (a leader's slam that missed, a
## room caving in) is seen and heard: a hand that shook would say it had struck him.

enum Motor { MINE, TAKEN }

## PROVISIONAL (nobody has held it: the machine the game is made on has no controller): how strongly each motor turns and for how long (sec) at a trauma of 0
## (never less: under about a quarter a motor hardly starts) and of 1.
const POWER: Array[Vector2] = [Vector2(0.25, 1.0), Vector2(0.3, 1.0)]
const SEC: Array[Vector2] = [Vector2(0.05, 0.15), Vector2(0.1, 0.5)]

static var on: bool = true
## In place of the controller, (weak, strong, sec), 0 sec: be still. A test's.
static var hand: Callable = Callable()
## The time now where it is not the real one (msec; -1: it is). A test's.
static var clock_ms: int = -1
static var _power: Array[float] = [0.0, 0.0]
static var _until: Array[int] = [0, 0]


## `much` (0..1): what the same thing adds to the camera's trauma. Of what one motor is asked at once the strongest alone.
static func feel(motor: Motor, much: float) -> void:
	if not on or not Pad.on or much <= 0.0:
		return
	var now: int = Time.get_ticks_msec() if clock_ms < 0 else clock_ms
	for m: int in Motor.size():
		if now >= _until[m]:
			_power[m] = 0.0
	var power: float = lerpf(POWER[motor].x, POWER[motor].y, minf(much, 1.0))
	if power <= _power[motor]:
		return
	_power[motor] = power
	_until[motor] = now + roundi(lerpf(SEC[motor].x, SEC[motor].y, minf(much, 1.0)) * 1000.0)
	# One call sets both motors, and for one length: the shorter goes on with the longer, a tenth of a second or so.
	_send(_power[Motor.MINE], _power[Motor.TAKEN], (maxi(_until[0], _until[1]) - now) / 1000.0)


## At once: the controller put down, the window left, the game closed, the switch off.
static func still() -> void:
	if _until[0] == 0 and _until[1] == 0:
		return  # it never asked for anything
	_power = [0.0, 0.0]
	_until = [0, 0]
	_send(0.0, 0.0, 0.0)


static func _send(weak: float, strong: float, sec: float) -> void:
	if hand.is_valid():
		hand.call(weak, strong, sec)
	elif sec > 0.0:
		Input.start_joy_vibration(Pad.device, weak, strong, sec)
	else:
		Input.stop_joy_vibration(Pad.device)
