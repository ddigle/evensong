class_name SaintArt
extends RefCounted
## 2-3 (● gameplay-design §9 R77, ArtStyle.fable): the corrupted saint's pictures, read from res://art/fable/saint/ when they are there (view only:
## the rules and their timing are BossFight's whatever is drawn). Every piece stands alone: a file that is missing, or the old picture set, gives
## null and the view draws its PLACEHOLDER (combat/saint_view.gd: the leader's sheets tinted, code-drawn effects; the first boss's pillar).
##
## The body: saint_f01.json {"anims": {"<anim>": {file, emissive, cell, columns, frames, hit_column}}}, anims walk, idle, scatter, cross, slam,
## hurt, death; cells CELL with the feet on FEET, rows south, east, north (west mirrors east), the first played column = columns - frames. How a
## tick picks a column (pose()):
##   walk, idle   loop, HereticSim.WALK_FRAME_TICKS / IDLE_FRAME_TICKS a frame (asleep: idle)
##   hurt         the hit flash while it stands, 2 ticks a frame; a stun holds frame Config.SKILL_STUN_FRAME
##   death        Config.HERETIC_DEATH_FRAME_TICKS a frame, the last one held for good
##   the attacks  the columns before hit_column at Config.HERETIC_ATTACK_FRAME_TICKS each, the last of them held until the blow's tick
##                (BossSim.picture_blow_tick: the cross's and the slam's hit at their telegraph's end, the scatter's throw at its throw_tick),
##                hit_column on that tick, then on at the same pace, the last held while it stands. hit_column: a number, or one per row
##
## The pillar: pillar_f01.png, the four looks (BossFight.Pillar.look) side by side, each PillarArt's picture size on the same foot point.
## The effects (vfx/): strips of frames FX_FRAME_TICKS each, drawn 1:1 on the rules' places: beam_f01 (BEAM_CELL frames pointing east from their left
## edge, their middle row on the beam's line, cut where the beam stops, played once over its show_ticks), scatter_drop_f01 (a blob coming down),
## scatter_land_f01, slam_f01, root_rise_f01 (square frames in one row, or the manifest's "vfx": {"<name>": {"cell": [w, h], "origin": [x, y]}}).
## An origin not given is the frame's middle, root_rise's the middle of its bottom row.

const DIR: String = "res://art/fable/saint/"
const MANIFEST: String = DIR + "saint_f01.json"
const PILLAR: String = DIR + "pillar_f01.png"
const ANIMS: PackedStringArray = ["walk", "idle", "scatter", "cross", "slam", "hurt", "death"]
const CELL: Vector2i = Vector2i(64, 64)
const FEET: Vector2i = Vector2i(32, 58)
const BEAM: String = "beam"
const DROP: String = "scatter_drop"
const LAND: String = "scatter_land"
const SLAM: String = "slam"
const RISE: String = "root_rise"
const BEAM_CELL: Vector2i = Vector2i(128, 16)
const FX_FRAME_TICKS: int = 4
const PILLAR_LOOKS: int = 4

static var _manifest: Dictionary = {}
static var _loaded: bool = false
static var _pillars: Dictionary[int, AtlasTexture] = {}


static func manifest() -> Dictionary:
	if not _loaded:
		_loaded = true
		if FileAccess.file_exists(MANIFEST):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
			if parsed is Dictionary:
				_manifest = parsed
	return _manifest


## The manifest's row of animation `anim` ({}: none).
static func anim_row(anim: String) -> Dictionary:
	var anims: Dictionary = manifest().get("anims", {})
	var row: Dictionary = anims.get(anim, {})
	return row


## The saint's own body is drawn (the new set, every sheet there).
static func has_body() -> bool:
	if not ArtStyle.fable:
		return false
	for anim: String in ANIMS:
		var file: String = HereticArt.text(anim_row(anim), "file")
		if file.is_empty() or not ResourceLoader.exists(DIR + file):
			return false
	return true


## Animation `anim`'s sheet and its glowing part (null without a mask).
static func sheet(anim: String) -> Texture2D:
	return HereticArt.texture(DIR + HereticArt.text(anim_row(anim), "file"))


static func glow(anim: String) -> Texture2D:
	var row: Dictionary = anim_row(anim)
	var mask: String = HereticArt.text(row, "emissive")
	return HereticArt.glow(DIR + HereticArt.text(row, "file"), DIR + mask if not mask.is_empty() else "")


## The column of `row` (a manifest row) its blow shows on in sheet row `r`.
static func hit_column(row: Dictionary, r: int) -> int:
	var v: Variant = row.get("hit_column", 0)
	if v is Array:
		var per_row: Array = v
		return HereticArt.item(per_row, mini(r, per_row.size() - 1)) if not per_row.is_empty() else 0
	return HereticArt.num(row, "hit_column") if v != null else 0


## Saint `b`'s picture now: [animation, sheet column] (the class comment's rule).
static func pose(b: BossSim) -> Array:
	var a: int = b.anim()
	var anim: String = BossSim.ANIM_NAMES[a]
	var row: Dictionary = anim_row(anim)
	var columns: int = maxi(HereticArt.num(row, "columns", 1), 1)
	var frames: int = clampi(HereticArt.num(row, "frames", columns), 1, columns)
	var first: int = columns - frames
	match a:
		BossSim.Anim.DEATH:
			return [anim, first + mini(b.state_ticks / Config.HERETIC_DEATH_FRAME_TICKS, frames - 1)]
		BossSim.Anim.HURT:
			return [anim, first + mini(Config.SKILL_STUN_FRAME if b.stunned() else (Config.HIT_FLASH_TICKS - b.flash_ticks) / 2, frames - 1)]
		BossSim.Anim.WALK:
			return [anim, first + (b.clock / HereticSim.WALK_FRAME_TICKS) % frames]
		BossSim.Anim.IDLE:
			return [anim, first + (b.clock / HereticSim.IDLE_FRAME_TICKS) % frames]
	var hit: int = clampi(hit_column(row, b.row()), first, columns - 1)
	var blow: int = BossSim.picture_blow_tick(b.attack)
	var step: int = Config.HERETIC_ATTACK_FRAME_TICKS
	if b.state_ticks < blow:
		return [anim, mini(first + b.state_ticks / step, maxi(hit - 1, first))]
	return [anim, mini(hit + (b.state_ticks - blow) / step, columns - 1)]


## The pillar's picture of state `look` (null: the first boss's is drawn, PillarArt).
static func pillar(look: int) -> Texture2D:
	if not ArtStyle.fable or not ResourceLoader.exists(PILLAR):
		return null
	var k: int = clampi(look, 0, PILLAR_LOOKS - 1)
	if not _pillars.has(k):
		var whole: Texture2D = HereticArt.texture(PILLAR)
		var size: Vector2i = Vector2i(whole.get_width() / PILLAR_LOOKS, whole.get_height())
		var part: AtlasTexture = AtlasTexture.new()
		part.atlas = whole
		part.region = Rect2(Vector2(size.x * k, 0), Vector2(size))
		_pillars[k] = part
	return _pillars[k]


# --- the effects -----------------------------------------------------------------------------------------------------------

## Effect `fx`'s strip (null: its code-drawn placeholder).
static func strip(fx: String) -> Texture2D:
	var path: String = DIR + "vfx/%s_f01.png" % fx
	return HereticArt.texture(path) if ArtStyle.fable and ResourceLoader.exists(path) else null


static func _fx_point(fx: String, key: String, fallback: Vector2i) -> Vector2i:
	var all: Dictionary = manifest().get("vfx", {})
	var row: Dictionary = all.get(fx, {})
	var v: Array = row.get(key, [])
	return Vector2i(HereticArt.item(v, 0), HereticArt.item(v, 1)) if v.size() == 2 else fallback


static func fx_cell(fx: String, tex: Texture2D) -> Vector2i:
	if fx == BEAM:
		return BEAM_CELL
	return _fx_point(fx, "cell", Vector2i(tex.get_height(), tex.get_height()))


static func fx_frames(fx: String, tex: Texture2D) -> int:
	var c: Vector2i = fx_cell(fx, tex)
	return maxi(tex.get_width() / maxi(c.x, 1), 1) * maxi(tex.get_height() / maxi(c.y, 1), 1)


## The source rect of frame `f` (frames left to right, then down).
static func fx_rect(fx: String, tex: Texture2D, f: int) -> Rect2:
	var c: Vector2i = fx_cell(fx, tex)
	var across: int = maxi(tex.get_width() / maxi(c.x, 1), 1)
	return Rect2(Vector2(f % across * c.x, f / across * c.y), Vector2(c))


static func fx_origin(fx: String, tex: Texture2D) -> Vector2i:
	var c: Vector2i = fx_cell(fx, tex)
	return _fx_point(fx, "origin", Vector2i(c.x / 2, c.y - 1 if fx == RISE else c.y / 2))


## Everything the fight will draw, loaded now (BossFightView.setup: no hitch on its first frame).
static func warm() -> void:
	if has_body():
		for anim: String in ANIMS:
			glow(anim)
	for fx: String in [BEAM, DROP, LAND, SLAM, RISE]:
		strip(fx)
	for k: int in PILLAR_LOOKS:
		pillar(k)
