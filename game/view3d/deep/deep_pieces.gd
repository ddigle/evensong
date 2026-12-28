class_name DeepPieces
extends RefCounted
## The small things of the wide dungeons (Deep3D): pieces.json and pieces.bin, baked by assets/concept/04-env/deep/src/bake.py. `things/` stand in it
## (DeepThings), `floor/` lie about (DeepFloor). Read once; after that any thread may ask.

const FOLDER: String = "res://art/deep/"

static var _all: Dictionary[StringName, Piece] = {}


class Piece:
	var at: PackedVector3Array
	var normal: PackedVector3Array
	var uv: PackedVector2Array
	var uv2: PackedVector2Array
	var tint: PackedColorArray
	var high: float  ## of what lies about (units)
	var fires: Array[Fire] = []
	var shades: Array[Shade] = []
	var warm: Vector4 = Vector4.ZERO  ## candle light painted round it: where, how far (0: none)
	var sick: Vector4 = Vector4.ZERO  ## the same of what glows green


class Fire:
	var at: Vector3
	var size: float
	var sort: int  ## DeepAir.Fire


## The dark under a thing.
class Shade:
	var at: Vector3
	var half: Vector2
	var strength: float


static func load_all() -> void:
	if not _all.is_empty():
		return
	var said: Dictionary = (load(FOLDER + "pieces.json") as JSON).data
	var bin: PackedByteArray = FileAccess.get_file_as_bytes(FOLDER + "pieces.bin").decompress(_int(said["bytes"]), FileAccess.COMPRESSION_GZIP)
	var each: Dictionary = said["pieces"]
	for key: String in each:
		var row: Dictionary = each[key]
		_all[StringName(key)] = _read(row, bin)


static func has(key: StringName) -> bool:
	return _all.has(key)


static func of(key: StringName) -> Piece:
	return _all[key]


static func _read(e: Dictionary, bin: PackedByteArray) -> Piece:
	var p: Piece = Piece.new()
	var at: int = _int(e["at"])
	var n: int = _int(e["n"])
	p.at = bin.slice(at, at + n * 12).to_vector3_array()
	at += n * 12
	p.normal = bin.slice(at, at + n * 12).to_vector3_array()
	at += n * 12
	p.uv = bin.slice(at, at + n * 8).to_vector2_array()
	at += n * 8
	p.uv2 = bin.slice(at, at + n * 8).to_vector2_array()
	at += n * 8
	p.tint = bin.slice(at, at + n * 16).to_color_array()
	p.high = _num(e.get("high", 0.0))
	for f: Array in e.get("fires", []):
		var fire: Fire = Fire.new()
		fire.at = Vector3(_num(f[0]), _num(f[1]), _num(f[2]))
		fire.size = _num(f[3])
		fire.sort = _int(f[4])
		p.fires.append(fire)
	for f: Array in e.get("shade", []):
		var shade: Shade = Shade.new()
		shade.at = Vector3(_num(f[0]), _num(f[1]), _num(f[2]))
		shade.half = Vector2(_num(f[3]), _num(f[4]))
		shade.strength = _num(f[5])
		p.shades.append(shade)
	p.warm = _four(e, "warm")
	p.sick = _four(e, "sick")
	return p


static func _four(e: Dictionary, key: String) -> Vector4:
	var a: Array = e.get(key, [])
	return Vector4.ZERO if a.is_empty() else Vector4(_num(a[0]), _num(a[1]), _num(a[2]), _num(a[3]))


static func _num(v: Variant) -> float:
	var f: float = v
	return f


static func _int(v: Variant) -> int:
	return int(_num(v))
