class_name Pour3D
extends Node3D
## View only, through a camera of whole dots (MapCam.dotted): the water on its way from the can to the tile it is for, whoever pours it. It is no part of his picture, for
## he may stand anywhere on his own tile: it leaves the spout where his sheet says that is (TallSheet's "muzzle" of "watering") and comes down in the middle of the tile. With no
## such sheet there is none. What flies up as the tile gets wet is Debris3D's; it comes while this still falls.

## The ticks before and after the one it lands on that it leaves the spout: as long as he holds the can low (○), less what the last of it takes to come down. PROVISIONAL (by eye): how long it falls, and
## what it throws up where it comes down takes of that.
const BEFORE: int = 12
const AFTER: int = 9
const FALLS: float = 8.0
const HOPS: float = 0.4
## PROVISIONAL (by eye): how many threads, how far (units) the outer ones come down from the middle, and the drops of each on its way.
const THREADS: int = 3
const APART: float = 0.11
const DROPS: int = 20
const MOST: int = Config.MAX_PLAYERS
## IMPL: how far (units) toward the camera it is drawn when it goes that way: a figure's card is half a unit before his feet (card.gdshader).
const BEFORE_HIM: float = 0.6

var drops: Array[Drop] = []
var _ground: Ground3D
var _all: MultiMesh


class Drop:
	var at: Vector3
	var long: float = 1.0  # dots
	var light: float = 0.0  # 0 .. 1
	var near: float = 0.0  # BEFORE_HIM


func setup(ground: Ground3D) -> void:
	_ground = ground
	_all = MultiMesh.new()
	_all.transform_format = MultiMesh.TRANSFORM_3D
	_all.use_custom_data = true
	_all.mesh = QuadMesh.new()
	_all.instance_count = MOST * THREADS * DROPS
	_all.visible_instance_count = 0
	var n: MultiMeshInstance3D = MultiMeshInstance3D.new()
	n.multimesh = _all
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3.ONE * -4096.0, Vector3.ONE * 8192.0)
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = View3D.shader("res://view3d/pour.gdshader")
	n.material_override = look
	add_child(n)


func follow(folk: Array[Player]) -> void:
	drops.clear()
	for p: Player in folk:
		if drops.size() + THREADS * DROPS <= MOST * THREADS * DROPS and p.character.is_visible_in_tree():
			_pours(p)
	_all.visible_instance_count = drops.size()
	for i: int in drops.size():
		_all.set_instance_transform(i, Transform3D(Basis.IDENTITY, drops[i].at))
		_all.set_instance_custom_data(i, Color(drops[i].long, drops[i].light, drops[i].near))


## The tile he pours on: a guest's machine is not told a friend's, but sees which way he looks.
static func cell_of(p: Player) -> Vector2i:
	var here: Vector2i = Aim.feet_cell(p.sim_position)
	var off: Vector2i = (p.action_cell - here).abs()
	return p.action_cell if maxi(off.x, off.y) == 1 else Aim.target_cell(p.sim_position, p.shown.sector)


## How far a drop that is by turns the `i`th of a thread is on its way at `tick` of what lands on `land`: 0 at the spout, 1 on the ground, up to 1 + HOPS as it hops off that;
## below 0: there is none.
static func far(i: int, tick: float, land: int) -> float:
	var whole: float = FALLS * (1.0 + HOPS)
	var t: float = fposmod(tick - whole * i / DROPS, whole)
	var left: float = tick - t
	return t / FALLS if left >= land - BEFORE and left <= land + AFTER else -1.0


func _pours(p: Player) -> void:
	var him: Character = p.character
	if him.action != RigData.Anim.WATERING or him.tall == null or him.tick < 0 or him.tall.seen_move() != &"watering":  # else it is a weapon's end that his picture tells of
		return
	var from: Vector3 = Sent.leaves(p.get_instance_id(), false) if him.tall.muzzle() != Vector2.INF else Vector3.INF
	if from == Vector3.INF:
		return
	var land: int = him.land if him.land > 0 else RigData.frame_count(RigData.Anim.WATERING) * Config.ACTION_FRAME_TICKS * 5 / 8
	var middle: Vector2 = (Vector2(cell_of(p)) + Vector2(0.5, 0.5)) * Config.TILE
	var spout: Vector3 = _ground.at(Vector2(from.x, from.y), from.z * MapCam.now.rise)
	spout.y += _ground.at(p.sim_position).y - _ground.at(Vector2(from.x, from.y)).y  # his picture stands on the ground at his feet
	var down: Vector3 = _ground.at(middle)
	var right: Vector3 = MapCam.now.turned(Vector3.RIGHT)
	var near: float = BEFORE_HIM if MapCam.now.in_picture(middle - p.sim_position).y > -1.0 else 0.0
	for thread: int in THREADS:
		var aside: float = (thread - (THREADS - 1) / 2.0) * APART
		for i: int in DROPS:
			var t: float = far(i, him.tick + thread * 0.37, land)
			if t < 0.0:
				continue
			var d: Drop = Drop.new()
			d.near = near
			var own: float = fposmod((i + thread * 7) * 0.618, 1.0)
			d.light = own
			var foot: Vector3 = down + right * aside
			if t <= 1.0:
				d.at = spout.lerp(foot, t)
				d.at.y = lerpf(spout.y, foot.y, pow(t, 1.7))
				d.long = 2.0 + roundf(own) + roundf(t)
			else:
				var s: float = (t - 1.0) / HOPS
				d.at = foot + right * (own - 0.5) * 0.3 * s + Vector3(0.0, 0.1 * (0.5 + own) * 4.0 * s * (1.0 - s), 0.0)
			drops.append(d)
