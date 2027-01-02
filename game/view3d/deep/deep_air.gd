class_name DeepAir
extends RefCounted
## All of a wide dungeon's fires, the soft air round them, the light and shade painted on its stones and the motes (Deep3D): one mesh each, from what the
## DeepLots have.

enum Fire {TORCH, CANDLE, RED}
enum Paint {SHADE, SOOT, POOL, ALWAYS}  ## paint.gdshader's: under a thing, on a wall, of a lamp too far off to be real, always there
## IMPL (light by eye with the art).
const FIRE_LIGHT: Array[Color] = [Color("#ffa956"), Color("#ffc67c"), Color("#ff6a34")]
const HALO_TINT: Color = Color(1.0, 0.78, 0.6)  ## redder than the flame: thin orange over the dark turns olive
const HALO_FORCE: PackedFloat32Array = [0.42, 0.20, 0.42]
const HALO_SIZE: PackedFloat32Array = [1.7, 0.55, 1.9]
const CANDLE_LIGHT: Color = Color("#ff9440")
const CANDLE_FORCE: float = 2.2
const SICK_LIGHT: Color = Color(0.50, 0.88, 0.16)
const SICK_FORCE: float = 3.2
const SICK_REACH: float = 1.6
const SICK_AIR: Color = Color(0.20, 0.36, 0.05, 0.13)
const SHADE_TINT: Color = Color(0.10, 0.06, 0.07)
const SOOT_TINT: Color = Color(0.30, 0.20, 0.19)
const SOOT_FORCE: float = 0.42
const POOL: Vector2 = Vector2(4.0, 3.4)  ## paint.gdshader's too
const POOL_FORCE: float = 1.3
const MOTES: int = 16

var flames: DeepBag = DeepBag.new()
var halos: DeepBag = DeepBag.new()
var paint: DeepBag = DeepBag.new()
var dust: DeepBag = DeepBag.new()


func _init(lots: Array[DeepLot]) -> void:
	for lot: DeepLot in lots:
		for f: DeepLot.Fire in lot.fires:
			_fire(f)
		for s: DeepLot.Shade in lot.shades:
			paint.flat(s.at + Vector3(0, 0.040, 0), s.half, SHADE_TINT, Vector2(s.strength, Paint.SHADE))
		for s: Vector4 in lot.soot:
			paint.pane(Vector3(s.x - 0.5, s.w, s.z), Vector3(s.x + 0.5, s.w, s.z), Vector3(s.x + 0.5, s.y - 0.1, s.z), Vector3(s.x - 0.5, s.y - 0.1, s.z), SOOT_TINT,
				Vector2(SOOT_FORCE, Paint.SOOT))
		for g: DeepLot.Glow in lot.warm:
			_warm(g)
		for l: DeepLamps.Lamp in lot.lamps:
			_lamp(l)
		for m: DeepLot.Mote in lot.motes:
			dust.dot(m.at, m.tint, Vector2(m.seed_of, 1))


func _fire(f: DeepLot.Fire) -> void:
	var phase: float = DeepPlan.hash01(int(f.at.x * 32), int(f.at.z * 32) + 5)
	flames.dot(f.at, Color(f.sort * 0.5, 0, 0), Vector2(f.size, phase))
	var tint: Color = FIRE_LIGHT[f.sort].srgb_to_linear() * HALO_TINT
	tint.a = HALO_FORCE[f.sort]
	halos.disc(f.at + Vector3(0, 0.05 if f.sort == Fire.CANDLE else 0.24 * f.size, 0), tint, Vector2(HALO_SIZE[f.sort] * f.size, phase))


func _warm(g: DeepLot.Glow) -> void:
	if g.in_air:
		halos.disc(g.at, SICK_AIR, Vector2(g.reach * 1.6, g.at.x))
	var r: float = g.reach
	paint.flat(Vector3(g.at.x, DeepThings.FOOTING + 0.03, g.at.z + 0.12), Vector2(r, r * 0.8), g.tint, Vector2(g.strength, Paint.ALWAYS))
	var c: Vector3 = g.at + Vector3(0, 0.35, 0.02)
	paint.pane(c + Vector3(-r, r, 0), c + Vector3(r, r, 0), c + Vector3(r, -r, 0), c + Vector3(-r, -r, 0), g.tint, Vector2(g.strength * 0.75, Paint.ALWAYS))


func _lamp(l: DeepLamps.Lamp) -> void:
	paint.flat(Vector3(l.at.x, 0.2, l.at.z + 0.6), POOL, l.tint, Vector2(l.force * POOL_FORCE, Paint.POOL))
	var tint: Color = Color(l.tint.srgb_to_linear() * 0.9, 1.0)
	for i: int in MOTES:
		dust.dot(l.at, tint, Vector2(DeepPlan.hash01(int(l.at.x) + i * 17, int(l.at.z) + 3), 0))
