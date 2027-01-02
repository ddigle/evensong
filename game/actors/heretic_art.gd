class_name HereticArt
extends RefCounted
## 2-3 (● R70 새 화풍): the five heretic kinds' f01 sheets and effects (art/enemies/heretics_f01.json, made by
## assets/concept/03-pixel/fable-heretics/src/build.py; records in its prompts.md) and how a heretic's state is shown on them. View only:
## the rules' timing is the sim's (Config.HERETIC_KINDS, HereticSim). The pose maps the sim's phases onto the sheet's columns with the manifest's `key` (the column the game acts on) and `hold`
## (columns that may loop while it aims):
##   walk, idle, hurt, death   the frame HereticSim.frame() gives (the sheets have its counts: 6, 4, 6, 7)
##   the attack                its telegraph plays the columns before the key at Config.HERETIC_ATTACK_FRAME_TICKS each (with a hold:
##                             up to the hold, then the hold looping), the blow's tick shows the key column, then on to the last; an
##                             elite's next blow plays from the key again (the knife's slash, the crossbow's bolt, the firebomb's flask)
##   the flagellant            the crouch is its windup (the hold looping till the charge), the charge its charge loop, a stun its stun loop
##   a stun (another kind)     the hurt frame HereticSim gives (held)
## The sheets' layout: rows south, east, north (west mirrored), 32 cells (feet y 31) and 64 cells (the body's 32 at
## (16, 16), feet y 47, column 0 the start picture).

## R75 (the second dungeon's corrupted: hound, bloated, root): their own manifest (CORRUPTED_MANIFEST, the same form: "kinds" and "fx", its files
## relative to CORRUPTED_DIR, made by assets/concept/03-pixel/fable-corrupted/src/build.py) is read beside the heretics'. Their poses:
##   the hound      the crouch (the hold looping), the leap (the key) held while it lunges, then the bite and the landing (LAND_TICKS), held while it rests
##   the bloated    the sheet swells: the hold flashing, the widest column (the key) just before it bursts; killed, its body swells the same
##                  way till it bursts, then lies as the death sheet's heap
##   the root       as the crossbow (its walk, a sway, is never used: it does not walk)
## fx: "pool" and an elite's "pool_big", "spit", "spit_hit" (combat/heretic_kinds_view.gd); the rest are SkillVfx strips.

const DIR: String = "res://art/enemies/"
const MANIFEST: String = DIR + "heretics_f01.json"
const CORRUPTED_DIR: String = "res://art/fable/corrupted/"
const CORRUPTED_MANIFEST: String = CORRUPTED_DIR + "corrupted_f01.json"
## The attack sheet's name per kind (the manifest's anim names).
const ATTACK_ANIM: Dictionary[StringName, String] = {
	&"knife": "attack", &"crossbow": "attack", &"firebomb": "throw", &"flagellant": "windup", &"priest": "cast",
	&"hound": "attack", &"bloated": "attack", &"root": "attack", &"horned": "attack", &"shadow": "attack", &"scorcher": "throw",
}
## PROVISIONAL: whose pictures the third dungeon's wear, in a colour of their own (Heretic.KIND_TINT), until each has its own.
const LOOKS_AS: Dictionary[StringName, StringName] = {&"horned": &"knife", &"shadow": &"hound", &"scorcher": &"firebomb"}
## IMPL: ticks per frame of the looping pictures (a charge: about four times its walking speed; the flagellant's stun; the effects).
const CHARGE_FRAME_TICKS: int = 3
const STUN_FRAME_TICKS: int = 8
## R75 IMPL: a lunge over, the bite's column and the next (landing, low on its legs) show this long, the landing till its rest is over.
const LAND_TICKS: int = 12
const FX_FRAME_TICKS: int = 6
## The effects that are on him, drawn anew dot for dot for who is shown by his own figure (TallFoe): of each how many frames, square, in one row, all of it
## shining (fx_<name>_fine_f01.png, assets/concept/03-pixel/fable-heretics/src/fine.py).
const FX_FINE: Dictionary[String, int] = {"shield": 12, "heal": 8}
## A mask pixel at least this opaque glows (the boss's rule, BossView.GLOW_MIN_ALPHA).
const GLOW_MIN_ALPHA: int = 128
## The glow sheets baked by that rule (tools/bake_glows.gd; tests/test_glow_bake.gd fails when one no longer matches its sheet and mask):
## built here they cost 3-4 ms a big sheet on the frame a kind, an elite or an animation first shows, mid-fight. One per sheet (baked_glow).
const GLOW_DIR: String = "res://art/glow/"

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
	var other: StringName = LOOKS_AS.get(kind, &"knife")
	var k: Dictionary = kinds.get(String(kind), kinds.get(String(other), {}))
	var anims: Dictionary = k.get("anims", {})
	var row: Dictionary = anims.get(anim, {})
	return row


## The manifest's row for effect `fx` (bolt, flask, burn, heal, shield; R75: pool, pool_big, spit, spit_hit).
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
		_textures[file] = load(whole_path(file)) as Texture2D
	return _textures[file]


## File `file`'s res:// path (a name in DIR, or a whole path as it is).
static func whole_path(file: String) -> String:
	return file if file.begins_with("res://") else DIR + file


## The glowing part of sheet `file`: its pixels where mask `mask` burns (glow_image, the boss's way), the same layout; null without a mask.
## Its baked sheet (baked_glow) when there is one, else built here.
static func glow(file: String, mask: String) -> Texture2D:
	if file.is_empty() or mask.is_empty():
		return null
	var key: String = file + "|" + mask
	if not _glows.has(key):
		var baked: String = baked_glow(file)
		_glows[key] = load(baked) as Texture2D if ResourceLoader.exists(baked) else ImageTexture.create_from_image(make_glow(file, mask))
	return _glows[key]


## Where sheet `file`'s baked glow is: <its name>_glow.png in GLOW_DIR (an elite's sheet shares the plain one's mask but has its own).
static func baked_glow(file: String) -> String:
	return GLOW_DIR + whole_path(file).get_file().get_basename() + "_glow.png"


## Sheet `file`'s glow by the rule, from the imported sheet and mask (what the bake writes, and what glow() builds without one).
static func make_glow(file: String, mask: String) -> Image:
	return glow_image(texture(file).get_image(), texture(mask).get_image())


## The rule: `sheet`'s pixels where `mask` is at least GLOW_MIN_ALPHA opaque, as they are; clear elsewhere (RGBA8, the sheet's size).
static func glow_image(sheet: Image, mask: Image) -> Image:
	var lit: Image = LightGen.to_rgba8(sheet)
	var em: Image = LightGen.to_rgba8(mask)
	var out: Image = Image.create_empty(lit.get_width(), lit.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in mini(lit.get_height(), em.get_height()):
		for x: int in mini(lit.get_width(), em.get_width()):
			if em.get_pixel(x, y).a8 >= GLOW_MIN_ALPHA:
				out.set_pixel(x, y, lit.get_pixel(x, y))
	return out


## Every (sheet, mask) the game glows, as glow() gets them: each heretic and corrupted animation with a mask (its elite sheet too, the same
## mask), their effects with one, the saint's (SaintArt) and the sealed second entrance (FixtureView). The bake and its test go by this list.
static func glow_pairs() -> Array[PackedStringArray]:
	var pairs: Array[PackedStringArray] = []
	var kinds: Dictionary = manifest().get("kinds", {})
	for k: String in kinds:
		var kind_row: Dictionary = kinds[k]
		var anims: Dictionary = kind_row.get("anims", {})
		for a: String in anims:
			var row: Dictionary = anims[a]
			if not text(row, "emissive").is_empty():
				pairs.append(PackedStringArray([text(row, "file"), text(row, "emissive")]))
				if not text(row, "elite").is_empty():
					pairs.append(PackedStringArray([text(row, "elite"), text(row, "emissive")]))
	var fx: Dictionary = manifest().get("fx", {})
	for n: String in fx:
		var effect: Dictionary = fx[n]
		if not text(effect, "emissive").is_empty():
			pairs.append(PackedStringArray([text(effect, "file"), text(effect, "emissive")]))
	for anim: String in SaintArt.ANIMS:
		var saint: Dictionary = SaintArt.anim_row(anim)
		if not text(saint, "file").is_empty() and not text(saint, "emissive").is_empty():
			pairs.append(PackedStringArray([SaintArt.DIR + text(saint, "file"), SaintArt.DIR + text(saint, "emissive")]))
	pairs.append(PackedStringArray([FixtureView.FABLE_ENTRANCE2_SEALED.resource_path, FixtureView.FABLE_ENTRANCE2_SEAL]))
	return pairs


## Every sheet of the kinds `of`, plain and elite, with its glow, read now (CombatView.setup: none on the frame it is first drawn).
static func warm(of: Array) -> void:
	for kind: StringName in of:
		var kinds: Dictionary = manifest().get("kinds", {})
		var k: Dictionary = kinds.get(String(kind), {})
		var anims: Dictionary = k.get("anims", {})
		for anim: String in anims:
			var row: Dictionary = anims[anim]
			for elite: bool in [false, true]:
				texture(file_of(row, elite))
				glow(file_of(row, elite), text(row, "emissive"))


## The sheet file of `row` for an elite or not.
static func file_of(row: Dictionary, elite: bool) -> String:
	var f: String = text(row, "elite") if elite else ""
	return f if not f.is_empty() else text(row, "file")


## Heretic `h`'s picture now: [anim name, the sheet's column].
static func pose(h: HereticSim) -> Array:
	if not h.alive():
		if h.burst_in > 0 and has_kind(h.kind):  # R75: a killed bloated one's body swells
			var swelling: String = ATTACK_ANIM.get(h.kind, "attack")
			return [swelling, _aim_column(h, anim_row(h.kind, swelling), floori(h.swell() * h.telegraph() + 0.001), h.telegraph())]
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
		HereticSim.State.CHASE:  # R75: a hound that just lunged
			var since: int = h.cooldown_ticks() - h.cooldown
			if h.kind == HereticSim.HOUND and h.rest_left() > 0:
				var lunge: Dictionary = anim_row(h.kind, "attack")
				if lunge.has("bite"):
					return ["attack", num(lunge, "bite") + mini(since * 2 / LAND_TICKS, 1)]
	return ["walk" if h.anim() == HereticSim.Anim.WALK else "idle", h.frame()]


## As one that stands there, whatever befell it.
static func stands(h: HereticSim) -> Array:
	return ["idle", h.still_frame()]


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
	if h.kind == HereticSim.HOUND and t >= tel:
		return [name, key_column(row)]  # R75: in the air as long as the lunge lasts
	t = blow_ticks(h, t)
	if t >= tel:
		return [name, mini(key_column(row) + (t - tel) / aft, last_column(row))]
	return [name, _aim_column(h, row, t, tel)]


## The sheet's column `t` ticks into a telegraph of `tel`: the columns before the key, its hold looping. R75: a swelling bloated one's last
## frame before it bursts is the key (its widest).
static func _aim_column(h: HereticSim, row: Dictionary, t: int, tel: int) -> int:
	var aft: int = Config.HERETIC_ATTACK_FRAME_TICKS
	var first: int = num(row, "first_column", 1)
	var key: int = key_column(row)
	if h.kind == HereticSim.BLOATED and tel - t <= aft:
		return key
	var hold: Array = row.get("hold", [])
	var step: int = t / aft
	if hold.is_empty():
		return mini(first + step, maxi(key - 1, first))
	var lead: int = maxi(item(hold, 0) - first, 0)
	return first + step if step < lead else item(hold, (step - lead) % hold.size())


static func last_column(row: Dictionary) -> int:
	return num(row, "first_column", 1) + maxi(num(row, "frames", 1), 1) - 1


## The column of `row` the game acts on (its "key"; the last one without).
static func key_column(row: Dictionary) -> int:
	var keys: Dictionary = row.get("key", {})
	var key: int = last_column(row)
	for k: String in keys:
		key = num(keys, k)
	return key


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
	return _fx_frame(fx, (ticks / FX_FRAME_TICKS) % maxi(num(fx_row(fx), "frames", 1), 1))


## The same of effect `fx` as FX_FINE has it.
static func fine_rect(fx: String, ticks: int) -> Rect2i:
	return cell_rect(fine_fx(fx).get_height(), 0, (ticks / FX_FRAME_TICKS) % FX_FINE[fx])


static func fine_fx(fx: String) -> Texture2D:
	return texture("fx_%s_fine_f01.png" % fx)


## R75: an effect that plays once at its own "fps": its region `ticks` after it started (no area once it is over).
static func fx_once_rect(fx: String, ticks: int) -> Rect2i:
	var row: Dictionary = fx_row(fx)
	var i: int = ticks * num(row, "fps", 10) / Config.NET_TICK_RATE
	return _fx_frame(fx, i) if i < num(row, "frames", 1) else Rect2i()


static func _fx_frame(fx: String, i: int) -> Rect2i:
	var size: Vector2i = _fx_point(fx, "frame", Vector2i(16, 16))
	return Rect2i(Vector2i(i * size.x, 0), size)


## R75: the pixel of effect `fx`'s frame that goes on its place in the world (its "anchor"; the middle without).
static func fx_anchor(fx: String) -> Vector2i:
	return _fx_point(fx, "anchor", _fx_point(fx, "frame", Vector2i(16, 16)) / 2)


static func _fx_point(fx: String, key: String, fallback: Vector2i) -> Vector2i:
	var list: Array = fx_row(fx).get(key, [])
	return Vector2i(item(list, 0), item(list, 1)) if list.size() == 2 else fallback
