class_name DeepLamps
extends Node3D
## The real lights of a wide dungeon (Deep3D). It has many more lamps than a phone's renderer can light a stone with, so only the nearest to what the camera
## looks at are real, and each passes into the pool painted under it (paint.gdshader) before it goes. The player's own light burns a little lower beside
## a lamp; only it throws shadows. The others' is no light here (View3D.bears): eight of them took all the lamps' places, and the walls went dark.

## IMPL (light by eye with the art): so many shine at once at most (the Mobile renderer's limit for a mesh); cheaply fewer.
const REAL: int = 8
const REAL_CHEAP: int = 5
## How far (tiles) from there they reach: aside, to the north, to the south; from which share of it on they fade.
const REACH: Vector4 = Vector4(15.0, 13.0, 12.0, 0.80)
const FADE: float = 0.9  ## a light's fall (omni_attenuation)
## The one light he carries (Player.body_light), over the middle of the pool it makes on the ground, the walls and whoever stands near. Not on him nor his shadow:
## so near it burnt his face yellow, and hung before him its pool lay before his feet. PROVISIONAL: chosen blind by three, 12-30, of ten; the wide and the
## bright ones lost every time.
const OWN_LIGHT: Color = Color("#ffc27e")
const OWN_OVER: float = 1.5
const OWN_REACH: float = 5.4
const OWN_FADE: float = 1.1
## By dungeon: how strong it is at most; what it is at least of that, and how much lamplight on the floor would make it needless.
const OWN_FORCE: Array[float] = [2.7, 3.1]
const OWN_LEAST: float = 0.75
const OWN_GOAL: float = 1.6
const BIAS: float = 0.06
## How soft the edge of its shadows is and how dark they are, where the picture is of whole dots: there an edge as sharp as the engine's went straight across the
## stones and looked like a seam in the floor. PROVISIONAL: chosen blind of three, 2027-01-02.
const OWN_EDGE: float = 8.0
const OWN_DARK: float = 0.85


class Lamp:
	var at: Vector3
	var tint: Color
	var reach: float
	var force: float
	var phase: float
	var deed: bool = false  ## no lamp: what somebody does (View3D.light_on)

	func _init(p_at: Vector3, p_tint: Color, p_reach: float, p_force: float) -> void:
		at = p_at
		tint = p_tint
		reach = p_reach
		force = p_force
		phase = DeepPlan.hash01(int(at.x * 7), int(at.z * 5))


## What burns as one of the game's wall torches does shines like one here: a stronger or wider one more by as much.
const TORCH: Vector2 = DeepThings.TORCH
const REACHES: Vector2 = Vector2(1.5, 9.0)
## The bosses' (the leader's coals, the saint's halo): colour, how far, how strong; where from their feet.
const BOSS_LIGHT: Array[Color] = [Color("#ff8a48"), Color("#ffc878")]
const BOSS: Array[Vector2] = [Vector2(4.5, 1.8), Vector2(9.5, 2.2)]
const BOSS_AT: Vector3 = Vector3(0.2, 1.5 * DeepThings.H, 0.6)
const OUT_SEC: float = 0.3  ## IMPL: how long one takes to come up and to die down


## The dungeon's own, and what burns besides (a torch put down, a thrown flame, a boss) this frame.
var lamps: Array[Lamp] = []
var others: Array[Lamp] = []
var own: OmniLight3D
var own_wide: float = 1.0  ## a fire armour's or a torch's in his hand reaches so much farther (TorchLight.set_body_light)
var own_on: bool = true  ## the dead carry none
var _own_much: float = 1.0
var shining: int = 0
var _bulbs: Array[OmniLight3D] = []
var _in: Array[Lamp] = []  # what burns in each of them
var _second: bool
var _burns: Dictionary[int, Lamp] = {}  # by the flat light's instance id: it may be freed first
var _much: Dictionary[int, float] = {}
var _full: Dictionary[int, float] = {}
var _seen: Dictionary[int, bool] = {}


func _init(second: bool) -> void:
	_second = second
	own = _bulb()
	own.light_color = OWN_LIGHT
	own.omni_attenuation = OWN_FADE
	own.light_cull_mask &= ~View3D.CARRIER
	own.shadow_caster_mask &= ~View3D.CARRIER
	own.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	own.shadow_bias = BIAS
	if MapCam.now.dotted:
		own.shadow_blur = OWN_EDGE
		own.shadow_opacity = OWN_DARK
	for i: int in REAL - 1:
		_bulbs.append(_bulb())


func _bulb() -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.omni_attenuation = FADE
	l.light_specular = 0.0
	l.visible = false
	add_child(l)
	return l


## What burns besides: begin(), also() (a `deed`: it is no lamp) or of_boss() for each, done().
func begin() -> void:
	_seen.clear()


func also(l: PointLight2D, at: Vector3, deed: bool = false) -> void:
	var wide: float = l.texture.get_width() * l.texture_scale / 2.0 / Config.WALL_TORCH_LIGHT_RADIUS_PX
	_burn(l.get_instance_id(), at, l.color, clampf(TORCH.x * wide, REACHES.x, REACHES.y), TORCH.y * l.energy / Config.WALL_TORCH_LIGHT_ENERGY, deed)


## `fire`: how much of it burns (BossView.fire: asleep it is embers).
func of_boss(l: PointLight2D, feet: Vector3, fire: float = 1.0) -> void:
	var b: Vector2 = BOSS[int(_second)]
	_burn(l.get_instance_id(), feet + BOSS_AT, BOSS_LIGHT[int(_second)], b.x, b.y * fire, true)


func _burn(id: int, at: Vector3, tint: Color, reach: float, force: float, deed: bool) -> void:
	if not _burns.has(id):
		_burns[id] = Lamp.new(at, tint, reach, 0.0)
		_much[id] = 0.0
	_burns[id].at = at
	_burns[id].tint = tint
	_burns[id].reach = reach
	_burns[id].deed = deed
	_full[id] = force
	_seen[id] = true


func done(delta: float) -> void:
	others.clear()
	_own_much = move_toward(_own_much, float(own_on), delta / OUT_SEC)
	for id: int in _burns.keys():
		_much[id] = move_toward(_much[id], float(_seen.has(id)), delta / OUT_SEC)
		if _much[id] <= 0.0 and not _seen.has(id):
			_burns.erase(id)
			_much.erase(id)
			_full.erase(id)
			continue
		_burns[id].force = _full[id] * _much[id]
		others.append(_burns[id])


## `look`: what the camera looks at, `feet`: the player's; `paint`: the pools' material.
func follow(look: Vector3, feet: Vector3, paint: ShaderMaterial, cheap: bool) -> void:
	own.visible = _own_much > 0.0
	if own.shadow_enabled == cheap:  # set anew it has its shadows drawn again, though nobody moved
		own.shadow_enabled = not cheap
	own.position = feet + Vector3(0.0, OWN_OVER, 0.0)
	own.omni_range = OWN_REACH * own_wide
	own.light_energy = _own_much * OWN_FORCE[int(_second)] * clampf(1.0 - floor_light(feet) / OWN_GOAL, OWN_LEAST, 1.0)
	paint.set_shader_parameter(&"her", look)
	var near: Array[Lamp] = []
	var far: Dictionary[Lamp, float] = {}
	for l: Lamp in lamps + others:
		var d: float = Vector2((l.at.x - look.x) / REACH.x, (l.at.z - look.z) / (REACH.y if l.at.z < look.z else REACH.z)).length()
		if d < 1.0:
			far[l] = d
			near.append(l)
	near.sort_custom(func(a: Lamp, b: Lamp) -> bool: return far[a] < far[b])
	var free: int = (REAL_CHEAP if cheap else REAL) - 1
	var cut: float = far[near[free]] if near.size() > free else 1.0  # more than may shine: the reach shrinks for real and painted light alike
	paint.set_shader_parameter(&"reach", Vector4(REACH.x * cut, REACH.y * cut, REACH.z * cut, REACH.w))
	shining = mini(near.size(), free)
	_in = near.slice(0, shining)
	var t: float = Time.get_ticks_msec() / 1000.0
	for i: int in _bulbs.size():
		_bulbs[i].visible = i < shining
		if i < shining:
			var l: Lamp = near[i]
			_bulbs[i].position = l.at
			_bulbs[i].light_color = l.tint
			_bulbs[i].omni_range = l.reach
			_bulbs[i].light_energy = l.force * (1.0 - smoothstep(REACH.w, 1.0, far[l] / cut)) * (1.0 + 0.05 * sin(t * 5.3 + l.phase * 40.0) + 0.03 * sin(t * 11.7 + l.phase * 90.0))


## The light on a card at `at`, as View3D.light_on has it: x of the lamps (they throw no shadows), y of what somebody does. `own` is not in it.
func on_card(at: Vector3) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	for i: int in _in.size():
		sum[int(_in[i].deed)] += View3D.falls(_bulbs[i], _bulbs[i].position, at)
	return sum


## How much lamplight lies on the floor at `at`, as fire.gdshaderinc has it; the player's own left out.
func floor_light(at: Vector3) -> float:
	var sum: float = 0.0
	for l: Lamp in lamps + others:
		var d: float = l.at.distance_to(at)
		if d >= l.reach:
			continue
		var n: float = 1.0 - pow(d / l.reach, 4.0)
		var tint: Color = l.tint.srgb_to_linear()
		var e: float = n * n * pow(d, -FADE) * l.force * maxf(tint.r, tint.g)
		sum += e * 2.7 / (1.0 + 3.1 * e) * smoothstep(0.035, 0.17, e) * l.at.y / d
	return sum
