class_name Snare3D
extends Node3D
## View only, through a camera whose picture is of whole dots (MapCam.dotted): the rope of a snare (Capture), from the hand that threw it to the animal it holds. The flat
## game's (CreatureView.rope_pixels) is drawn on the animal's own card, by the map's ways: in the turned look it ran 45 degrees off the archer, in dots of four, so it is left out
## there. It leaves his hand as his arm is out (Capture.LEAVES_TICK), flies, a loop at its end, and is drawn tight when it is there. The ring under an animal a snare can take is OurRings3D's.

## PROVISIONAL (by eye): how high the animal's neck is (px, at most: a small one's is its middle), and a hand nobody knows the place of (a small body's); so many ticks it flies.
const HAND_PX: float = 12.0
const NECK_PX: float = 8.0
const FLIES: float = 6.0

var _ground: Ground3D
var _ropes: Array[MeshInstance3D] = []
var _since: Dictionary[int, float] = {}  # by the animal: how long it has been on its way (ticks)


func setup(ground: Ground3D) -> void:
	name = &"Snare3D"
	_ground = ground


## One frame of herd `herd` (null: none on the map shown), `ticks` after the last. `cards`: who is drawn where (null: where the rules have them).
func follow(herd: Creatures, ticks: float, cards: Cards3D = null) -> void:
	var n: int = 0
	var held: Dictionary[int, bool] = {}
	for c: CreatureSim in (herd.list if herd != null and MapCam.now.dotted else [] as Array[CreatureSim]):
		if not c.alive() or not c.held():
			continue
		held[c.id] = true
		var feet: Vector2 = c.held_from + Vector2(0.0, Config.FEET_HEIGHT / 2.0)  # Combat.body_point of who threw it
		var who: Player = cards.player_at(feet) if cards != null else null
		if not _since.has(c.id):  # a guest hears that it holds when his arm is out already
			_since[c.id] = clampf(float(who.action_tick), 0.0, Capture.LEAVES_TICK) if who != null and who.action_anim == Config.CAPTURE_ANIM else 0.0
		_since[c.id] += ticks
		var out: float = _since[c.id] - Capture.LEAVES_TICK
		if out < 0.0:
			continue
		if n == _ropes.size():
			_ropes.append(_rope())
		var from: Vector3 = _ground.at(cards.between(who) if who != null else feet) + hand(who)
		var to: Vector3 = _ground.at(cards.animal(c) if cards != null else c.pos, neck(c.kind) / MapCam.now.rise)
		var m: ShaderMaterial = _ropes[n].material_override
		m.set_shader_parameter(&"from", from)
		m.set_shader_parameter(&"way", (to - from) * clampf(out / FLIES, 0.1, 1.0))
		m.set_shader_parameter(&"there", out >= FLIES)
		_ropes[n].visible = true
		n += 1
	for id: int in _since.keys():
		if not held.has(id):
			_since.erase(id)
	for i: int in range(n, _ropes.size()):
		_ropes[i].visible = false


## From the feet of `who` (null: nobody knows who it is) to the hand he throws with, where the picture has it.
static func hand(who: Player) -> Vector3:
	if who == null or who.character.tall == null:
		return Vector3(0.0, HAND_PX / MapCam.now.rise * Ground3D.PX, 0.0)
	var at: Vector2 = CombatView.throwing_hand(who) * Ground3D.PX
	return MapCam.now.turned(Vector3(at.x, -at.y / cos(MapCam.now.angle), 0.0))  # he stands upright, and a height is seen from above


static func neck(kind: StringName) -> float:
	return minf(NECK_PX, CreatureView.height_of(kind) / 2.0)


## How many are to be seen (tests).
func shown() -> int:
	return _ropes.filter(func(r: MeshInstance3D) -> bool: return r.visible).size()


func _rope() -> MeshInstance3D:
	var r: MeshInstance3D = Star3D.strip(0.0)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader("res://view3d/snare.gdshader")
	r.material_override = m
	add_child(r)
	return r
