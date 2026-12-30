class_name HearthLight
extends RefCounted
## A room that has just become a shelter warms up (docs/design/life.md "발굴"): a soft golden light of its own in the middle of its floor, beside its
## lantern's, comes up while this machine's player rests there and goes out as the door opens. A picture only: it is no light a rule reads.

## PROVISIONAL, all of these (by eye): its reach (px), strength and colour, how long it takes to come up and to go (ticks), and its slow breath
## (ticks, share).
const RADIUS_PX: int = 72
const ENERGY: float = 0.6
const COLOUR: Color = Color(1.0, 0.76, 0.42)
const UP_TICKS: int = 50
const OUT_TICKS: int = 20
const BREATH_TICKS: int = 260
const BREATH: float = 0.07
## Set on a light whose colour the 3D view keeps on the surface too, where the lamps have one of theirs (View3D._lamp): how much of it, 0..1.
const OWN_COLOUR: StringName = &"own_colour"

var light: PointLight2D
## How far it is up (0..1).
var lit: float = 0.0
var _clock: int = 0


static func own_share(of: PointLight2D) -> float:
	return of.get_meta(OWN_COLOUR, 0.0)


## One tick: on a shelter whose light stands at `at` (px; INF: he rests in none), among the lamps of `parent`. `share`: the lamps' by the hour
## (DayClock.torch_scale_at; 1 below ground), kept to as Lighting.show_daylight does with the others.
func step(parent: Node, at: Vector2, share: float = 1.0) -> void:
	_clock += 1
	if not is_instance_valid(light) or light.get_parent() != parent:
		if is_instance_valid(light):
			light.queue_free()
		light = null
		lit = 0.0  # gone with its map too: the next comes up from nothing
	var here: bool = at.is_finite() and (light == null or light.position == at)
	lit = move_toward(lit, 1.0 if here else 0.0, 1.0 / (UP_TICKS if here else OUT_TICKS))
	if light != null and lit <= 0.0:
		light.queue_free()
		light = null
	if light == null:
		if not at.is_finite() or parent == null:
			lit = 0.0
			return
		light = TorchLight.make(RADIUS_PX, 0.0, at)
		light.name = &"HearthLight"
		light.color = COLOUR
		light.set_meta(OWN_COLOUR, 1.0)
		light.texture = TorchLight.soft_texture_for(RADIUS_PX)
		parent.add_child(light)
	var own: float = ENERGY * smoothstep(0.0, 1.0, lit) * (1.0 + BREATH * sin(TAU * _clock / BREATH_TICKS))
	light.set_meta(&"own_energy", own)
	light.energy = own * share
	light.enabled = share > 0.0
