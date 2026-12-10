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
##   the attacks  the columns before hit_column at Config.HERETIC_ATTACK_FRAME_TICKS each, or faster when the wind-up is short (the scatter's), so
##                the last of them (the warning pose) is reached and held until the blow's tick (BossSim.picture_blow_tick: the cross's and
##                the slam's hit at their telegraph's end, the scatter's throw at its throw_tick), hit_column on that tick, then on at
##                HERETIC_ATTACK_FRAME_TICKS, the last held while it stands. hit_column: a number, or one per row
##
## The pillar: pillar_f01.png, the four looks (BossFight.Pillar.look) side by side, each PillarArt's picture size on the same foot point, and
## pillar_f01_glint.png, the cracks' lit edges in the same layout (drawn unshaded at PillarArt.GLINT_ALPHA: the states read in the dark).
## The effects (vfx/<name>_f01.png, the manifest's "fx": {"<name>": {frame, frames, fps, anchor}}): frames in one row, drawn 1:1 with the anchor on
## the rules' place: beam (BEAM_CELL frames pointing east) and beam_diag (the same beam drawn at 45 degrees, south-east; the other turns are quarter
## turns and flips), both cut where the beam stops and played once over its show_ticks; scatter_drop (a blob coming down, looping),
## scatter_land, slam and root_rise (once).

const DIR: String = "res://art/fable/saint/"
const MANIFEST: String = DIR + "saint_f01.json"
const PILLAR: String = DIR + "pillar_f01.png"
const PILLAR_GLINT: String = DIR + "pillar_f01_glint.png"
const ANIMS: PackedStringArray = ["walk", "idle", "scatter", "cross", "slam", "hurt", "death"]
const CELL: Vector2i = Vector2i(64, 64)
const FEET: Vector2i = Vector2i(32, 58)
const BEAM: String = "beam"
const BEAM_DIAG: String = "beam_diag"
const DROP: String = "scatter_drop"
const LAND: String = "scatter_land"
const SLAM: String = "slam"
const RISE: String = "root_rise"
const FX: PackedStringArray = [BEAM, BEAM_DIAG, DROP, LAND, SLAM, RISE]
const BEAM_CELL: Vector2i = Vector2i(128, 16)
const PILLAR_LOOKS: int = 4

static var _manifest: Dictionary = {}
static var _loaded: bool = false
static var _looked: bool = false
static var _body: bool = false
static var _pillars: Dictionary[String, AtlasTexture] = {}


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
	if not _looked:  # once: the views ask every tick
		_looked = true
		_body = true
		for anim: String in ANIMS:
			var file: String = HereticArt.text(anim_row(anim), "file")
			_body = _body and not file.is_empty() and ResourceLoader.exists(DIR + file)
	return ArtStyle.fable and _body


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
		var pace: int = clampi(blow / (hit - first + 1), 1, step)
		return [anim, mini(first + b.state_ticks / pace, maxi(hit - 1, first))]
	return [anim, mini(hit + (b.state_ticks - blow) / step, columns - 1)]


## The pillar's picture of state `look` (null: the first boss's is drawn, PillarArt).
static func pillar(look: int) -> Texture2D:
	return _pillar_part(PILLAR, look)


## Its cracks' lit edges in state `look` (full alpha: the view draws them at PillarArt.GLINT_ALPHA).
static func pillar_glint(look: int) -> Texture2D:
	return _pillar_part(PILLAR_GLINT, look)


static func _pillar_part(path: String, look: int) -> Texture2D:
	if not ArtStyle.fable or not ResourceLoader.exists(path):
		return null
	var k: String = "%s|%d" % [path, clampi(look, 0, PILLAR_LOOKS - 1)]
	if not _pillars.has(k):
		var whole: Texture2D = HereticArt.texture(path)
		var size: Vector2i = Vector2i(whole.get_width() / PILLAR_LOOKS, whole.get_height())
		var part: AtlasTexture = AtlasTexture.new()
		part.atlas = whole
		part.region = Rect2(Vector2(size.x * clampi(look, 0, PILLAR_LOOKS - 1), 0), Vector2(size))
		_pillars[k] = part
	return _pillars[k]


# --- the effects -----------------------------------------------------------------------------------------------------------

## Effect `fx`'s strip (null: its code-drawn placeholder).
static func strip(fx: String) -> Texture2D:
	var path: String = DIR + "vfx/%s_f01.png" % fx
	return HereticArt.texture(path) if ArtStyle.fable and ResourceLoader.exists(path) else null


## Effect `fx`'s manifest row ({}: none).
static func fx_row(fx: String) -> Dictionary:
	var all: Dictionary = manifest().get("fx", {})
	var row: Dictionary = all.get(fx, {})
	return row


static func _fx_point(fx: String, key: String, fallback: Vector2i) -> Vector2i:
	var v: Array = fx_row(fx).get(key, [])
	return Vector2i(HereticArt.item(v, 0), HereticArt.item(v, 1)) if v.size() == 2 else fallback


static func fx_cell(fx: String) -> Vector2i:
	return _fx_point(fx, "frame", BEAM_CELL if fx == BEAM else Vector2i(16, 16))


static func fx_frames(fx: String) -> int:
	return maxi(HereticArt.num(fx_row(fx), "frames", 1), 1)


## The frame of `fx` `ticks` after it started, at its own pace (fx_frames or more: it is over, or the caller loops it).
static func fx_frame(fx: String, ticks: int) -> int:
	return ticks * maxi(HereticArt.num(fx_row(fx), "fps", 15), 1) / Config.NET_TICK_RATE


## The source rect of frame `f`.
static func fx_rect(fx: String, f: int) -> Rect2:
	var c: Vector2i = fx_cell(fx)
	return Rect2(Vector2(f * c.x, 0), Vector2(c))


## The pixel of a frame that goes on the rules' place.
static func fx_anchor(fx: String) -> Vector2i:
	return _fx_point(fx, "anchor", fx_cell(fx) / 2)


## Everything the fight will draw, loaded now (BossFightView.setup: no hitch on its first frame).
static func warm() -> void:
	if has_body():
		for anim: String in ANIMS:
			glow(anim)
	for fx: String in FX:
		strip(fx)
	for k: int in PILLAR_LOOKS:
		pillar(k)
		pillar_glint(k)
