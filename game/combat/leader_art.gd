class_name LeaderArt
extends RefCounted
## The heretic leader (boss 1): his pictures (view only: the rules, their timing and the wire are BossFight's). BossView and BossFightView draw them.
## Made by assets/concept/03-pixel/fable-leader/src/build.py and copied byte for byte to res://art/fable/leader/.
##   the body   leader_f01_<BossSim.ANIM_NAMES>.png and its _emissive mask: their cells, columns and blow columns (BossView.cell,
##              BossSim.HIT_COLUMN_*). In the mask the brazier's fire is full strength, the eyes, the burnt mitre and the fire in his hand weaker:
##              the light sits on the brazier (LIGHT_STRENGTH), no higher than LIGHT_UP_PX. A stun holds STUN_FRAME of the hurt sheet
##   the pillar pillar_f01.png, its four looks side by side on PillarArt's cell and foot point (the broken one has its own rubble), and
##              pillar_f01_glint.png, the cracks' lit edges (unshaded at PillarArt.GLINT_ALPHA). Boss 2 has its own (SaintArt)
##   the fight  strips (FX) drawn 1:1 on BossFightView's unshaded layers, and the warnings, in code from the rules' own numbers: every area fills up
##              until the moment it hits, in boss 2's way (SaintView.FILL, two rings on the edge). Everything is read from what a session's mirror
##              has too (the boss's state and tick, the circles, the pillars, the debris, the bolts' ids and places)

const DIR: String = "res://art/fable/leader/"
const SHEETS: int = 6
## A mask pixel this strong is the brazier's fire.
const LIGHT_STRENGTH: int = 200
const PILLAR_LOOKS: int = 4

## The strips (vfx/<name>_f01.png): [frames in a row, cell width, cell height, the cell's point on the rules' place x, y, the radius drawn (px, 0:
## none)]. SWEEP has a row per direction (SWEEP_ROWS).
const SWEEP: StringName = &"sweep"
const BOLT: StringName = &"bolt"
const TAIL: StringName = &"tail"
const IMPACT: StringName = &"impact"
const ERUPT: StringName = &"erupt"
const EMBERS: StringName = &"embers"
const GATHER: StringName = &"gather"
const ROCK: StringName = &"rock"
const DEBRIS: StringName = &"debris"
const FX: Dictionary[StringName, Array] = {
	SWEEP: [6, 80, 80, 40, 40, 36], BOLT: [4, 13, 13, 6, 6, 0], TAIL: [8, 9, 9, 4, 4, 0], IMPACT: [6, 32, 32, 16, 16, 0],
	ERUPT: [8, 48, 64, 24, 42, 18], EMBERS: [8, 40, 40, 20, 20, 18], GATHER: [8, 36, 36, 18, 18, 0], ROCK: [6, 11, 9, 5, 4, 0],
	DEBRIS: [10, 84, 84, 42, 42, 32],
}
## The sweep's directions: STEPS round the circle, rows -45..45 degrees of them drawn, the rest exact quarter turns of those.
const SWEEP_STEPS: int = 32
const SWEEP_ROWS: int = 9
## IMPL: ticks a frame of the strips that run at their own pace.
const FRAME_TICKS: int = 3
## IMPL: the warnings' dot spacing; the volley's lanes: where they start and half their width (the ball's; they end where the bolts do); the falling
## stones' height (px) and the fall circle's fill (stone dust, not fire: it hurts both sides).
const EDGE_STEP_PX: float = 2.0
const LANE_FROM_PX: float = 10.0
const LANE_HALF_PX: float = 3.5
const ROCK_HEIGHT_PX: float = 84.0
const DUST_FILL: Color = Color(BossFightView.DUST, 0.28)
const ROCK_SHADOW: Color = Color(BossFightView.ASH, 0.55)

## The HUD boss bar's icon (Hud): his burnt mitre over the bone face.
const MITRE_MAP: Array = [
	"...kk...",
	"..k66k..",
	".kS66Rk.",
	"kSR66RFk",
	"kSR66RrF",
	"kRR66RRk",
	"krR66Rrk",
	".k6655k.",
	".kkkkkk.",
	".kG65Gk.",
	".k5kk5k.",
	"..kkkk..",
]
const MITRE_COLOURS: Dictionary[String, Color] = {
	"k": Color8(0x19, 0x10, 0x0f), "r": Color8(0x54, 0x10, 0x10), "R": Color8(0x7d, 0x17, 0x17), "S": Color8(0xa8, 0x2a, 0x1c),
	"5": Color8(0x8f, 0x84, 0x73), "6": Color8(0xbd, 0xb1, 0x99), "F": Color8(0xff, 0x7a, 0x1a), "G": Color8(0xff, 0xb3, 0x47),
}
## IMPL: his figure, for what bursts behind it: half its width, and its height with a burst's lower half over the mitre's tip (px).
const COVER_HALF_PX: float = 11.0
const COVER_UP_PX: float = 54.0
## The frames of TAIL a bolt that nothing stopped goes out with.
const OUT_FRAMES: int = 4
## The hurt sheet's column a stun holds, bent over the staff. A hit plays columns 0 to 2, a small flinch, and BossSim.frame's column for a stun
## (Config.SKILL_STUN_FRAME) is one of those.
const STUN_FRAME: int = 3
## IMPL: the highest over his feet his fire's light sits (px) unless he faces north. On a brazier raised over his head it lit the floor behind him and
## left whoever stood in the fan before him dark.
const LIGHT_UP_PX: float = 20.0
## PROVISIONAL: the light the fallen brazier's embers keep when he is dead (no document gives one): half the saint's fallen halo's, so the body shows.
const DEAD_LIGHT_ENERGY: float = Config.SAINT_DEAD_LIGHT_ENERGY * 0.5

static var _pillars: Dictionary[String, AtlasTexture] = {}


## Sheet `a` (BossSim.Anim, walk to cast) and its fire mask.
static func sheet(a: int) -> Texture2D:
	return HereticArt.texture(DIR + "leader_f01_%s.png" % BossSim.ANIM_NAMES[a])


static func emissive(a: int) -> Texture2D:
	return HereticArt.texture(DIR + "leader_f01_%s_emissive.png" % BossSim.ANIM_NAMES[a])


## The pillar's picture of state `look`, and its cracks' lit edges.
static func pillar(look: int) -> Texture2D:
	return _pillar_part("pillar_f01.png", look)


static func pillar_glint(look: int) -> Texture2D:
	return _pillar_part("pillar_f01_glint.png", look)


static func _pillar_part(file: String, look: int) -> Texture2D:
	var i: int = clampi(look, 0, PILLAR_LOOKS - 1)
	var key: String = "%s|%d" % [file, i]
	if not _pillars.has(key):
		var part: AtlasTexture = AtlasTexture.new()
		part.atlas = HereticArt.texture(DIR + file)
		var size: Vector2 = Vector2(part.atlas.get_width() / PILLAR_LOOKS, part.atlas.get_height())
		part.region = Rect2(Vector2(size.x * i, 0.0), size)
		_pillars[key] = part
	return _pillars[key]


static func strip(fx: StringName) -> Texture2D:
	return HereticArt.texture(DIR + "vfx/%s_f01.png" % fx)


static func frames(fx: StringName) -> int:
	return HereticArt.item(FX[fx], 0)


static func cell(fx: StringName) -> Vector2i:
	return Vector2i(HereticArt.item(FX[fx], 1), HereticArt.item(FX[fx], 2))


static func anchor(fx: StringName) -> Vector2i:
	return Vector2i(HereticArt.item(FX[fx], 3), HereticArt.item(FX[fx], 4))


static func drawn_radius(fx: StringName) -> int:
	return HereticArt.item(FX[fx], 5)


## Every strip and pillar now (BossFightView.setup: no hitch on the first frame it is drawn).
static func warm() -> void:
	for fx: StringName in FX:
		strip(fx)
	for k: int in PILLAR_LOOKS:
		pillar(k)
		pillar_glint(k)


# --- drawing (ci: BossFightView's ground or above layer) ---------------------------------------------------------------------

## Frame `f` of strip `fx` on `at`, `grow` times its size (1 unless a rule's radius is no longer the drawn one: SkillVfx.SCALE_SLACK_PX).
static func draw_fx(ci: CanvasItem, fx: StringName, f: int, at: Vector2, grow: float = 1.0) -> void:
	var c: Vector2i = cell(fx)
	var src: Rect2 = Rect2(Vector2(clampi(f, 0, frames(fx) - 1) * c.x, 0), Vector2(c))
	ci.draw_texture_rect_region(strip(fx), Rect2(at.round() - Vector2(anchor(fx)) * grow, src.size * grow), src)


static func grow_for(fx: StringName, radius: float) -> float:
	var drawn: float = drawn_radius(fx)
	return 1.0 if drawn <= 0.0 or absf(radius - drawn) <= SkillVfx.SCALE_SLACK_PX else radius / drawn


## A warned circle: two rings on its edge, the ring of what fills it (full: it hits; BossFightView.fills).
static func warn_circle(ci: CanvasItem, at: Vector2, radius: float, share: float, outer: Color, inner: Color) -> void:
	BossFightView._ring(ci, at, radius, outer, EDGE_STEP_PX)
	BossFightView._ring(ci, at, radius - 1.0, inner, EDGE_STEP_PX)
	BossFightView._ring(ci, at, radius * share, inner, EDGE_STEP_PX)


## The cleave's fan filling up from his feet to its reach.
static func warn_cleave(ci: CanvasItem, b: BossSim) -> void:
	var reach: float = BossSim.attack_num(BossSim.Attack.CLEAVE, "reach_px")
	var half: float = deg_to_rad(BossSim.attack_num(BossSim.Attack.CLEAVE, "arc_deg")) / 2.0
	var share: float = clampf(float(b.state_ticks) / maxi(BossSim.strike_tick(BossSim.Attack.CLEAVE), 1), 0.0, 1.0)
	var mid: float = b.attack_dir.angle()
	var n: int = maxi(ceili(reach * half * 2.0 / EDGE_STEP_PX), 6)
	if reach * share > 2.0:
		var fan: PackedVector2Array = [b.pos]
		for i: int in n + 1:
			fan.append(b.pos + Vector2.from_angle(mid - half + half * 2.0 * i / n) * reach * share)
		ci.draw_colored_polygon(fan, SaintView.FILL)
	for i: int in n + 1:
		var way: Vector2 = Vector2.from_angle(mid - half + half * 2.0 * i / n)
		BossFightView._dot(ci, b.pos + way * reach, BossFightView.ORANGE)
		BossFightView._dot(ci, b.pos + way * (reach - 1.0), BossFightView.SCARLET)
		BossFightView._dot(ci, b.pos + way * reach * share, BossFightView.SCARLET)
	for side: float in [-half, half]:
		var d: float = 6.0
		while d < reach:
			BossFightView._dot(ci, b.pos + Vector2.from_angle(mid + side) * d, BossFightView.ORANGE)
			d += EDGE_STEP_PX


## The sweep's row and turn for a cleave along `dir`: the brazier runs clockwise over the fan; `mirrored` (he faces west, the east picture turned
## round) the other way.
static func sweep_pose(dir: Vector2, mirrored: bool) -> Array:
	var d: Vector2 = Vector2(-dir.x, dir.y) if mirrored else dir
	var step: int = posmod(roundi(d.angle() * SWEEP_STEPS / TAU), SWEEP_STEPS)
	var per: int = SWEEP_STEPS / 4
	var quarter: int = roundi(float(step) / per)
	var x: Vector2 = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][quarter % 4]
	var y: Vector2 = Vector2(-x.y, x.x)
	if mirrored:
		x.x = -x.x
		y.x = -y.x
	return [step - quarter * per + SWEEP_ROWS / 2, Transform2D(x, y, Vector2.ZERO)]


## The fire his staff leaves over the fan, `age` ticks after the blow; `mirrored`: as he is drawn (BossView.rig).
static func draw_sweep(ci: CanvasItem, b: BossSim, age: int, mirrored: bool) -> void:
	var f: int = age / FRAME_TICKS
	if f >= frames(SWEEP):
		return
	var pose: Array = sweep_pose(b.attack_dir, mirrored)
	var row: int = pose[0]
	var turn: Transform2D = pose[1]
	turn.origin = b.pos.round()
	var c: Vector2i = cell(SWEEP)
	var grow: float = grow_for(SWEEP, BossSim.attack_num(BossSim.Attack.CLEAVE, "reach_px"))
	ci.draw_set_transform_matrix(turn)
	ci.draw_texture_rect_region(strip(SWEEP), Rect2(-Vector2(anchor(SWEEP)) * grow, Vector2(c) * grow), Rect2(Vector2(f * c.x, row * c.y), Vector2(c)))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## The volley's lanes filling up outwards, one along each bolt's whole way: to what stops it (a wall, a standing pillar), else its range. Full, the
## bolts fly. perf [4]: `view` (BossFightView) keeps each way's cells for the volley instead of walking them again in every draw.
static func warn_volley(ci: CanvasItem, fight: BossFight, view: BossFightView = null) -> void:
	var b: BossSim = fight.sim
	var from: Vector2 = Combat.body_point(b.pos)
	var most: float = BossSim.attack_num(BossSim.Attack.VOLLEY, "range_px")
	var share: float = clampf(float(b.state_ticks) / maxi(BossSim.strike_tick(BossSim.Attack.VOLLEY), 1), 0.0, 1.0)
	var reaches: PackedFloat64Array = view.lane_reaches(from, b.volley_dirs, most) if view != null and fight.data != null else []
	for i: int in b.volley_dirs.size():
		var dir: Vector2 = b.volley_dirs[i]
		var reach: float = most
		if not reaches.is_empty():
			reach = reaches[i]
		elif fight.data != null:
			reach = fight.beam_reach(from, dir, most)
		if reach <= LANE_FROM_PX + LANE_HALF_PX:
			continue
		var at: Vector2 = lane_start(b)
		var tip: float = LANE_FROM_PX + (reach - LANE_HALF_PX - LANE_FROM_PX) * share
		var side: Vector2 = dir.orthogonal() * LANE_HALF_PX
		ci.draw_colored_polygon([at + dir * LANE_FROM_PX + side, at + dir * tip + side, at + dir * (tip + LANE_HALF_PX), at + dir * tip - side,
			at + dir * LANE_FROM_PX - side], SaintView.FILL)
		var d: float = LANE_FROM_PX
		while d < reach:
			BossFightView._dot(ci, at + dir * d + side, BossFightView.ORANGE if d <= tip else BossFightView.SCARLET)
			BossFightView._dot(ci, at + dir * d - side, BossFightView.ORANGE if d <= tip else BossFightView.SCARLET)
			d += EDGE_STEP_PX * 1.5
		for k: int in 4:  # the arrow's head
			BossFightView._dot(ci, at + dir * (tip + LANE_HALF_PX - k) + dir.orthogonal() * k, BossFightView.ORANGE)
			BossFightView._dot(ci, at + dir * (tip + LANE_HALF_PX - k) - dir.orthogonal() * k, BossFightView.ORANGE)


## Where the volley's lanes are drawn from: the bolts' own height (draw_bolt), which is also where they hit a figure (Combat.shot_hits_box), or with the
## ground turned his feet (BossFightView.line_off); the walls stop them on the ground's line (`reach`).
static func lane_start(b: BossSim) -> Vector2:
	return Combat.body_point(b.pos) + BossFightView.line_off()


## A burning circle: filling up with the ground cracking open under it, then the fire standing on it.
static func draw_circle(ci: CanvasItem, c: BossFight.Circle) -> void:
	if not c.erupted:
		var share: float = clampf(float(c.age) / maxi(c.telegraph, 1), 0.0, 1.0)
		warn_circle(ci, c.pos, c.radius, share, BossFightView.ORANGE, BossFightView.SCARLET)
		draw_fx(ci, EMBERS, int(share * frames(EMBERS)), c.pos, grow_for(EMBERS, c.radius))
		return
	draw_fx(ci, ERUPT, (c.age - c.telegraph) * frames(ERUPT) / maxi(c.show, 1), c.pos, grow_for(ERUPT, c.radius))


## The dust a breaking pillar's fall circle fills up with.
static func fall_dust(ci: CanvasItem, p: BossFight.Pillar) -> void:
	ci.draw_circle(p.centre(), p.fall_radius, BossFightView.FALL_VEIL)
	ci.draw_circle(p.centre(), p.fall_radius * (1.0 - fall_left(p)), DUST_FILL)


## That circle's rings, and the stones' shadows coming together on it.
static func warn_fall(ci: CanvasItem, p: BossFight.Pillar) -> void:
	var left: float = fall_left(p)
	warn_circle(ci, p.centre(), p.fall_radius, 1.0 - left, BossFightView.DUST, BossFightView.DUST_DARK)
	for i: int in BossFightView.PEBBLES.size():
		var w: float = roundf((7.0 - 2.0 * (i % 3)) * (1.0 - 0.6 * left))
		ci.draw_rect(Rect2((rock_place(p, i) - Vector2(w / 2.0, 1.0)).floor(), Vector2(w, 2.0)), ROCK_SHADOW)


## The stones coming down on it (over the figures); through a camera of whole dots they fly in the world (Stuck3D).
static func draw_rocks(ci: CanvasItem, p: BossFight.Pillar, ticks: int) -> void:
	if not falls_flat():
		return
	for i: int in BossFightView.PEBBLES.size():
		var high: float = rock_high(p, i)
		draw_fx(ci, ROCK, (i % 3) * 2 + (ticks / 5 + i) % 2, rock_place(p, i) - Vector2(0.0, high) + BossFightView.moved(rock_place(p, i), high))


## Whether what comes down is drawn here, in px: else Stuck3D and Burst3D have it.
static func falls_flat() -> bool:
	return not MapCam.now.dotted


## How high (px) stone `i` still is.
static func rock_high(p: BossFight.Pillar, i: int) -> float:
	var left: float = clampf(fall_left(p) - 0.06 * (i % 3), 0.0, 1.0)
	return ROCK_HEIGHT_PX * left * (0.4 + 0.6 * left)


static func fall_left(p: BossFight.Pillar) -> float:
	return clampf(float(p.falling) / maxf(Config.BOSS_PILLARS["telegraph_ticks"], 1.0), 0.0, 1.0)


static func rock_place(p: BossFight.Pillar, i: int) -> Vector2:
	return p.centre() + rock_off(p.fall_radius, i)


## How far from the middle of a fall circle of `radius` stone `i` comes down.
static func rock_off(radius: float, i: int) -> Vector2:
	return Vector2(BossFightView.PEBBLES[i]) * (radius / 22.0)


## The stones landed: the dust rolling out to the circle's edge (Burst3D.FALL, through a camera of whole dots).
static func draw_debris(ci: CanvasItem, d: BossFight.Debris) -> void:
	if not falls_flat():
		return
	draw_fx(ci, DEBRIS, d.age * frames(DEBRIS) / BossFight.DEBRIS_SHOW_TICKS, d.pos, grow_for(DEBRIS, d.radius))


## Whether what bursts at `at` is behind his figure standing at `feet`: it is drawn under him, or it would look like a blow he took. (A bolt in the air
## is always drawn over him: it hurts.)
static func behind(at: Vector2, feet: Vector2) -> bool:
	var off: Vector2 = MapCam.now.in_picture(at - feet)
	return absf(off.x) < COVER_HALF_PX and off.y < 0.0 and off.y - Config.SHOT_DRAW_LIFT_PX > -COVER_UP_PX


## He draws his fire together for a blow: the sparks come in to it.
static func gathers(b: BossSim) -> bool:
	return b != null and b.state == BossSim.State.ATTACK and not b.stunned() and b.state_ticks < BossSim.picture_blow_tick(b.attack)


## Where a bolt ended, `age` ticks ago: its burst, or (`out`: nothing stopped it, its range was over or he died) only a puff going out.
static func draw_burst(ci: CanvasItem, at: Vector2, age: int, out: bool) -> void:
	draw_fx(ci, TAIL if out else IMPACT, age / FRAME_TICKS, at - Vector2(0.0, Config.SHOT_DRAW_LIFT_PX))


static func burst_ticks(out: bool) -> int:
	return (OUT_FRAMES if out else frames(IMPACT)) * FRAME_TICKS


## A fire bolt: its ball, and behind it, as far as it has flown (`flown` px), puffs going out. `aside_of`: how far from its line it is seen there
## (BossFightView.aside_of).
static func draw_bolt(ci: CanvasItem, bolt: BossFight.Bolt, flown: float, ticks: int, aside_of: Callable) -> void:
	var at: Vector2 = (bolt.pos - Vector2(0.0, Config.SHOT_DRAW_LIFT_PX)).round()
	var beat: int = ticks / FRAME_TICKS + bolt.id
	for k: int in [3, 2, 1, 0]:
		if 5.0 + 4.0 * k > flown:
			continue
		var sway: Vector2 = bolt.dir.orthogonal() * [0.0, 1.0, 0.0, -1.0][(beat + k) % 4]
		var back: Vector2 = bolt.dir * (5.0 + 4.0 * k)
		var off: Vector2 = aside_of.call(bolt, bolt.pos - back)
		draw_fx(ci, TAIL, k + (4 if (beat + k) % 3 == 0 else 0), at - back + sway + BossFightView.moved(bolt.pos - back, Config.SHOT_DRAW_LIFT_PX, off))
	var aside: Vector2 = aside_of.call(bolt, bolt.pos)
	draw_fx(ci, BOLT, beat % frames(BOLT), at + BossFightView.moved(bolt.pos, Config.SHOT_DRAW_LIFT_PX, aside))
