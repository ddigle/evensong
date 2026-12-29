class_name Feast3D
extends Node3D
## View only: what is in the air while the village dances (Feast): petals that go round the altar with the ring, and a ring of light over the plaza as
## each turn begins. The dancers are VillagerView's.

## PROVISIONAL (by eye).
const PETALS: int = 140
const MOTES: int = 40
const HUE: Color = Color(0.34, 0.22, 0.1)

var _petals: MultiMeshInstance3D
var _mat: ShaderMaterial
var _ground: Ground3D
var _rite: Rite3D
var _round: float = 0.0
var _way: float = 0.0
var _turn: int = -1
var _rounds: int = 0


func _init() -> void:
	name = &"Feast3D"


func setup(ground: Ground3D, rite: Rite3D) -> void:
	_ground = ground
	_rite = rite
	_mat = Weather3D._material("res://view3d/petals.gdshader")
	_mat.set_shader_parameter(&"flat_y", 0.7071 * Ground3D.A / MapCam.OLD.depth)
	_petals = Weather3D.many(PETALS, _mat, Weather3D._corners())
	add_child(_petals)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in PETALS:
		_petals.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		_petals.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), (i + 0.5) / PETALS))


## One frame at tick `ticks` of the day; `on`: they dance tonight, round `middle` (world px). `rounds`: how many turns the local player
## danced with them (DanceAlong): one more is seen as they rest.
func follow(on: bool, ticks: int, middle: Vector2, delta: float, rounds: int = 0) -> void:
	if rounds > _rounds:
		_rite.wave(middle, Feast.RADIUS + 26.0, 1.8, HUE * 1.5, 1.0)
		_rite.motes(Rect2(middle - Vector2.ONE * Feast.RADIUS, Vector2.ONE * Feast.RADIUS * 2.0), MOTES, HUE * 1.5)
	_rounds = rounds
	var much: float = Feast.much(ticks) if on else 0.0
	_petals.visible = much > 0.0
	if much <= 0.0:
		_turn = -1
		return
	var turn: int = floori((ticks - Feast.TURNS_FROM) / float(Feast.TURN_TICKS))
	var in_turn: int = posmod(ticks - Feast.TURNS_FROM, Feast.TURN_TICKS)
	if turn != _turn and turn >= 0 and in_turn < 30:
		_rite.wave(middle, Feast.RADIUS + 14.0, 1.6, HUE, 0.6)
	_turn = turn
	_way = move_toward(_way, (1.0 if turn % 2 == 0 else -1.0) if in_turn < Feast.TURN_TICKS * 0.8 else 0.0, delta * 1.5)
	_round += _way * delta * 0.75
	_mat.set_shader_parameter(&"much", much)
	_mat.set_shader_parameter(&"gone", _round)
	_mat.set_shader_parameter(&"middle", _ground.at(middle))
