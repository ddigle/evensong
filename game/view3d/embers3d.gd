class_name Embers3D
extends MultiMeshInstance3D
## What a heretic is seen by at night on the surface: a coal in an iron cup that he carries, one small picture that shines (no lamp), and its red on his own
## picture (card.gdshader's `brand`). Among a new village's flowers his pale hood was one more flower. A hound has only the red air about its head, and
## who throws fire has it round his own torch, while that is drawn. A figure of his own (Heretic.tall) has a small one on a strap at his belt (has()), as near as
## his own picture: what hides him hides it. The cup before his legs hung on nothing and hid half of him (four of four who saw it first, AI). Where a tree or a house hides him his shape shows through it (card_behind.gdshader).
## Looks only: whether it is night is the shaders' own to say (`shine`), and nothing here is asked by a rule, a save or a session.

## Enough for all who are near the camera (Cards3D.NEAR), and as many small ones; more go without.
const MOST: int = 128
## PROVISIONAL (by eye, and three who did not know the picture were asked): the red air's picture (units); where it is, px from the feet, to the side he
## looks to and up: the coal, a hound's head (of one that runs away too), the torch as drawn; how much of its red falls on him, and on a hound.
const SIZE: float = 2.7
const HAND: Vector2 = Vector2(8.0, 10.0)
const BELT: Vector2 = Vector2(2.0, 7.0)  # of a tall one: the strap's upper end is at his belt
const BELT_ASIDE: float = 0.5  # of one who is seen from the side, whose hip is in his middle
const HEAD: Vector2 = Vector2(9.0, 12.0)
const HEAD_AWAY: Vector2 = Vector2(5.0, 21.0)
const TORCH: Vector2 = Vector2(8.0, 17.0)
const ON_HIM: float = 1.0
const ON_HOUND: float = 0.7
## Where the picture is of whole dots so much of the red air lies over the folk, on whatever card (their stencil's mark: Cards3D.marking). Round them it is whole:
## he is seen from as far.
const ON_FOLK: float = 0.5

## What one of them draws (embers.gdshader's who.z): the cup in the red air, the small one alone, the air alone.
enum Has { CUP, LAMP, NOTHING }

static var _parts: Dictionary[String, Shader] = {}
var _n: int = 0


func _init() -> void:
	name = &"Embers3D"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * SIZE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-1000.0, -10.0, -1000.0), Vector3(3000.0, 60.0, 3000.0))  # they go with whoever carries them
	if not MapCam.now.dotted:
		material_override = _look(View3D.shader("res://view3d/embers.gdshader"))
		return
	var on: ShaderMaterial = _look(_apart("compare_equal"))
	on.set_shader_parameter(&"air_much", ON_FOLK)
	material_override = _look(_apart("compare_not_equal"))
	material_override.next_pass = on


static func _look(s: Shader) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = s
	if MapCam.now.dotted:
		look.set_shader_parameter(&"fine", true)
		look.set_shader_parameter(&"coal", ShotArt.sheet("coal"))
	look.render_priority = 2  # over water and the signs on the ground (View3D)
	return look


## embers.gdshader where the folk's mark is, or where it is not.
static func _apart(how: String) -> Shader:
	if not _parts.has(how):
		var s: Shader = Shader.new()
		s.code = View3D.shader("res://view3d/embers.gdshader").code.replace("shader_type spatial;", "shader_type spatial;\nstencil_mode read, %s, 2;" % how)
		_parts[how] = s
	return _parts[how]


## Before a frame's first carry().
func begin() -> void:
	_n = 0


## After its last.
func end() -> void:
	multimesh.visible_instance_count = _n
	visible = _n > 0


## Where his coal is, px from his feet, y down.
static func place(h: Heretic) -> Vector2:
	if h.tall != null:  # on the side the picture has him look to
		var own: Vector2 = HEAD if h.kind == HereticSim.HOUND else Vector2(BELT_ASIDE, BELT.y) if h.tall.aside() else BELT
		return Vector2(-own.x if h.tall.left() else own.x, -own.y)
	if h.kind == HereticSim.HOUND:  # drawn from the side whichever way it goes: on its head, where that is turned (Heretic.SIDELONG)
		var head: Vector2 = HEAD_AWAY if h.facing == RigData.Dir.NORTH else HEAD
		return Vector2(head.x * signf(h.rig.scale.x), -head.y)
	var at: Vector2 = TORCH if _torch(h) else HAND
	return Vector2(-at.x if h.facing == RigData.Dir.WEST or h.facing == RigData.Dir.NORTH else at.x, -at.y)


## Whether he is drawn with a torch of his own: not from the side.
static func _torch(h: Heretic) -> bool:
	return h.kind == HereticSim.FIREBOMB and (h.facing == RigData.Dir.SOUTH or h.facing == RigData.Dir.NORTH)


## How much of the red falls on him: none on who has no hands (a root, a bloated one), none on the dead.
static func on(h: Heretic) -> float:
	if h.anim == HereticSim.Anim.DEATH or h.kind == HereticSim.ROOT or h.kind == HereticSim.BLOATED:
		return 0.0
	return ON_HOUND if h.kind == HereticSim.HOUND else ON_HIM


## What is seen in his hand or at his belt. Of the tall ones: seen from behind, his back hides it; a crossbow is held right before it; who throws fire holds his own in
## every picture; and the big one has it at his belt only as he stands and walks: it hung on his back as he bent down, and in the air as he knelt.
static func has(h: Heretic) -> Has:
	if h.kind == HereticSim.HOUND or _torch(h):
		return Has.NOTHING
	if h.tall == null:
		return Has.CUP
	if h.tall.away() or h.kind == HereticSim.CROSSBOW or h.kind == HereticSim.FIREBOMB:
		return Has.NOTHING
	return Has.LAMP if h.kind != HereticSim.FLAGELLANT or h.anim == HereticSim.Anim.WALK or h.anim == HereticSim.Anim.IDLE else Has.NOTHING


## Where his coal is from his feet in the 3D view (units): place() as the camera has it.
static func off(h: Heretic) -> Vector3:
	var at: Vector2 = place(h) * Ground3D.PX
	return MapCam.now.turned(Vector3(at.x, -at.y / MapCam.now.rise, 0.0))


## One for `h`, who stands at `foot`, of whom `there` is drawn and whose card is `fore` nearer (Cards3D). A small one is one more, over its air.
func carry(h: Heretic, foot: Vector3, there: float, fore: float = 0.0) -> void:
	var what: Has = has(h)
	for draws: Has in [Has.NOTHING, Has.LAMP] as Array[Has] if what == Has.LAMP else [what] as Array[Has]:
		if _n >= MOST:
			return
		multimesh.set_instance_transform(_n, Transform3D(Basis.IDENTITY, foot + off(h)))
		multimesh.set_instance_custom_data(_n, Color(fposmod(h.sim_id * 0.37, 1.0), there, float(draws), fore))
		_n += 1
