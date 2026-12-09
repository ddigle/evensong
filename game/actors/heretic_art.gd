class_name HereticArt
extends RefCounted
## 2-3 (● R70 새 화풍, ArtStyle.fable): the five heretic kinds' f01 sheets and effects (art/enemies/heretics_f01.json, made by
## assets/concept/03-pixel/fable-heretics/src/build.py; records in its prompts.md) and how a heretic's state is shown on them. View only:
## the rules' timing is the sim's (Config.HERETIC_KINDS, HereticSim), the same with either picture set (two machines in one session may
## differ). The pose maps the sim's phases onto the sheet's columns with the manifest's `key` (the column the game acts on) and `hold`
## (columns that may loop while it aims):
##   walk, idle, hurt, death   the frame HereticSim.frame() gives (the same counts on both sets: 6, 4, 6, 7)
##   the attack                its telegraph plays the columns before the key at Config.HERETIC_ATTACK_FRAME_TICKS each (with a hold:
##                             up to the hold, then the hold looping), the blow's tick shows the key column, then on to the last; an
##                             elite's next blow plays from the key again (the knife's slash, the crossbow's bolt, the firebomb's flask)
##   the flagellant            the crouch is its windup (the hold looping till the charge), the charge its charge loop, a stun its stun loop
##   a stun (another kind)     the hurt frame HereticSim gives (held)
## The sheets' layout is the old one's: rows south, east, north (west mirrored), 32 cells (feet y 31) and 64 cells (the body's 32 at
## (16, 16), feet y 47, column 0 the start picture).

## R75 (the second dungeon's corrupted: hound, bloated, root): their own manifest (CORRUPTED_MANIFEST, the same form: "kinds" and "fx", its files
## relative to CORRUPTED_DIR) is read beside the heretics' as soon as it exists; until then has_kind is false for them and they are drawn as the
## knife's f01 sheets in a PLACEHOLDER colour and shape (actors/heretic.gd), their pool and spit in code (combat/heretic_kinds_view.gd). Anims:
## walk, idle, hurt, death as every kind, the attack's name by ATTACK_ANIM (a "charge" loop for the lunge when there is one); fx: "pool", "spit".

const DIR: String = "res://art/enemies/"
const MANIFEST: String = DIR + "heretics_f01.json"
const CORRUPTED_DIR: String = "res://art/fable/corrupted/"
const CORRUPTED_MANIFEST: String = CORRUPTED_DIR + "corrupted_f01.json"
## The attack sheet's name per kind (the manifest's anim names).
const ATTACK_ANIM: Dictionary[StringName, String] = {
	&"knife": "attack", &"crossbow": "attack", &"firebomb": "throw", &"flagellant": "windup", &"priest": "cast",
	&"hound": "attack", &"bloated": "attack", &"root": "attack",
}
## IMPL: ticks per frame of the looping pictures (a charge: about four times its walking speed; the flagellant's stun; the effects).
const CHARGE_FRAME_TICKS: int = 3
const STUN_FRAME_TICKS: int = 8
const FX_FRAME_TICKS: int = 6
## A mask pixel at least this opaque glows (the boss's rule, BossView.GLOW_MIN_ALPHA).
const GLOW_MIN_ALPHA: int = 128

static var _manifest: Dictionary = {}
static var _textures: Dictionary[String, Texture2D] = {}
static var _glows: Dictionary[String, Texture2D] = {}


static func manifest() -> Dictionary:
	if _manifest.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if parsed is Dictionary:
			_manifest = parsed
		if FileAccess.file_exists(CORRUPTED_MANIFEST):
			_add_manifest(JSON.parse_string(FileAccess.get_file_as_string(CORRUPTED_MANIFEST)), CORRUPTED_DIR)
	return _manifest


## R75: manifest `parsed`'s kinds and fx join the heretics' (an fx name they have stays theirs), their files' paths made whole from `dir`.
static func _add_manifest(parsed: Variant, dir: String) -> void:
	if not parsed is Dictionary:
		return
	var more: Dictionary = parsed
	for part: String in ["kinds", "fx"]:
		var into: Dictionary = _manifest.get_or_add(part, {})
		var rows: Dictionary = more.get(part, {})
		for name: String in rows:
			var row: Dictionary = rows[name]
			if not into.has(name):
				into[name] = _whole_paths(row, dir)


static func _whole_paths(row: Dictionary, dir: String) -> Dictionary:
	var out: Dictionary = row.duplicate(true)
	for key: String in out:
		if out[key] is Dictionary:
			var inner: Dictionary = out[key]
			out[key] = _whole_paths(inner, dir)
		elif key in ["file", "elite", "emissive"] and out[key] is String and not str(out[key]).is_empty():
			out[key] = dir + str(out[key])
	return out


## R75: kind `kind` has its own sheets (the corrupted: once their manifest is in).
static func has_kind(kind: StringName) -> bool:
	var kinds: Dictionary = manifest().get("kinds", {})
	return kinds.has(String(kind))


## The manifest's row for animation `anim` of kind `kind` ({} when there is none).
static func anim_row(kind: StringName, anim: String) -> Dictionary:
	var kinds: Dictionary = manifest().get("kinds", {})
	var k: Dictionary = kinds.get(String(kind), kinds.get("knife", {}))
	var anims: Dictionary = k.get("anims", {})
	var row: Dictionary = anims.get(anim, {})
	return row


## The manifest's row for effect `fx` (bolt, flask, burn, heal, shield).
static func fx_row(fx: String) -> Dictionary:
	var all: Dictionary = manifest().get("fx", {})
	var row: Dictionary = all.get(fx, {})
	return row


static func text(row: Dictionary, key: String) -> String:
	var v: String = row.get(key, "")
	return v


## Element `i` of a manifest number list, whole.
static func item(list: Array, i: int) -> int:
	var v: float = list[i]
	return roundi(v)


static func num(row: Dictionary, key: String, fallback: int = 0) -> int:
	var v: float = row.get(key, fallback)
	return roundi(v)


## The texture of file `file` in DIR (loaded once; null for ""; R75: a whole res:// path as it is).
static func texture(file: String) -> Texture2D:
	if file.is_empty():
		return null
	if not _textures.has(file):
		_textures[file] = load(file if file.begins_with("res://") else DIR + file) as Texture2D
	return _textures[file]


## The glowing part of sheet `file`: its pixels where mask `mask` burns (the boss's way), the same layout; null without a mask.
static func glow(file: String, mask: String) -> Texture2D:
	if file.is_empty() or mask.is_empty():
		return null
	var key: String = file + "|" + mask
	if not _glows.has(key):
		var lit: Image = LightGen.to_rgba8(texture(file).get_image())
		var em: Image = LightGen.to_rgba8(texture(mask).get_image())
		var out: Image = Image.create_empty(lit.get_width(), lit.get_height(), false, Image.FORMAT_RGBA8)
		for y: int in mini(lit.get_height(), em.get_height()):
			for x: int in mini(lit.get_width(), em.get_width()):
				if em.get_pixel(x, y).a8 >= GLOW_MIN_ALPHA:
					out.set_pixel(x, y, lit.get_pixel(x, y))
		_glows[key] = ImageTexture.create_from_image(out)
	return _glows[key]


## The sheet file of `row` for an elite or not.
static func file_of(row: Dictionary, elite: bool) -> String:
	var f: String = text(row, "elite") if elite else ""
	return f if not f.is_empty() else text(row, "file")


## Heretic `h`'s picture now: [anim name, the sheet's column].
static func pose(h: HereticSim) -> Array:
	if not h.alive():
		return ["death", h.frame()]
	if h.stunned():
		if h.kind == HereticSim.FLAGELLANT and not anim_row(h.kind, "stun").is_empty():
			var stun: Dictionary = anim_row(h.kind, "stun")
			return ["stun", num(stun, "first_column") + (h.clock / STUN_FRAME_TICKS) % maxi(num(stun, "frames", 1), 1)]
		return ["hurt", h.frame()]
	match h.state:
		HereticSim.State.HURT:
			return ["hurt", h.frame()]
		HereticSim.State.ATTACK:
			return _attack_pose(h)
	return ["walk" if h.anim() == HereticSim.Anim.WALK else "idle", h.frame()]


static func _attack_pose(h: HereticSim) -> Array:
	var tel: int = h.telegraph()
	var t: int = h.state_ticks
	var aft: int = Config.HERETIC_ATTACK_FRAME_TICKS
	if h.charging() and not anim_row(h.kind, "charge").is_empty():
		var charge: Dictionary = anim_row(h.kind, "charge")
		var n: int = maxi(num(charge, "frames", 1), 1)
		return ["charge", num(charge, "first_column") + ((t - tel) / CHARGE_FRAME_TICKS) % n]
	var name: String = ATTACK_ANIM.get(h.kind, "attack")
	var row: Dictionary = anim_row(h.kind, name)
	var first: int = num(row, "first_column", 1)
	var last: int = first + maxi(num(row, "frames", 1), 1) - 1
	var keys: Dictionary = row.get("key", {})
	var key: int = last
	for k: String in keys:
		key = num(keys, k)
	t = blow_ticks(h, t)
	if t >= tel:
		return [name, mini(key + (t - tel) / aft, last)]
	var hold: Array = row.get("hold", [])
	var step: int = t / aft
	if hold.is_empty():
		return [name, mini(first + step, maxi(key - 1, first))]
	var hold_from: int = item(hold, 0)
	var lead: int = maxi(hold_from - first, 0)
	if step < lead:
		return [name, first + step]
	return [name, item(hold, (step - lead) % hold.size())]


## `t` ticks into `h`'s attack as its current blow sees them: an elite's next blow (every elite_gap ticks after the telegraph) plays
## the swing again from its key.
static func blow_ticks(h: HereticSim, t: int) -> int:
	var tel: int = h.telegraph()
	if t >= tel and h.blows() > 1:
		var gap: int = maxi(h.num_i("elite_gap"), 1)
		t -= mini((t - tel) / gap, h.blows() - 1) * gap
	return t


## The source rect of column `column` in row `row` of a sheet of `cell` px cells.
static func cell_rect(cell: int, row: int, column: int) -> Rect2i:
	return Rect2i(Vector2i(column * cell, row * cell), Vector2i(cell, cell))


## Where a `cell` px cell's top-left goes from the feet: (16, 32) of a 32 cell, plus the 64 cell's pad.
static func cell_offset(cell: int) -> Vector2i:
	var pad: int = (cell - Config.CHAR_FRAME.x) / 2
	return -RigData.FRAME_ORIGIN - Vector2i(pad, pad)


## Frame `i` of effect `fx` (its region in the strip) at `ticks` when it loops.
static func fx_rect(fx: String, ticks: int) -> Rect2i:
	var row: Dictionary = fx_row(fx)
	var size: Array = row.get("frame", [16, 16])
	var w: int = item(size, 0)
	var hgt: int = item(size, 1)
	var n: int = maxi(num(row, "frames", 1), 1)
	return Rect2i(Vector2i(((ticks / FX_FRAME_TICKS) % n) * w, 0), Vector2i(w, hgt))
