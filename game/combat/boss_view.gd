class_name BossView
extends Node2D
## M12a: the heretic leader's picture (combat/boss_sim.gd): LeaderArt's six sheets (BossSim.Anim; sheet(), emissive()): idle (asleep too), walk,
## hurt (the stun holds LeaderArt.STUN_FRAME), death (held on its last frame), attack (the cleave) and cast (the fire volley and the burning
## ground), rows south / east / north, west = east mirrored (● R19: the rig's scale.x, as the heretics and the players). BossSim.anim() /
## frame() pick the sheet and frame; this draws them:
##   - the body: the sheet's cell on the feet (body cells BODY_CELL with the feet on the bottom row's middle, action cells ACTION_CELL
##     holding a body cell at ACTION_AT so the feet row is the same), on the actors' light layer like a heretic
##   - the fire: the sheet's own flame pixels (its _emissive mask, demon orange: ● brief §5.7 R49 the heretic-side fire) drawn once more
##     unshaded over the body (the heretic shrine's flames' way, FixtureView.heretic_glow_texture) so the brazier, the jet, the pillar and
##     the ring of fire read in the dark dungeon; and the orange point light (Config.BOSS_FIRE_LIGHT_*, HERETIC_FIRE_LIGHT_COLOR) on the
##     brazier of the frame shown (the centroid of its strong mask pixels, mirrored west, no higher than LeaderArt.LIGHT_UP_PX unless he faces
##     north; kept where it was on a frame without fire)
##   - asleep: fire and light burn low (Config.BOSS_FIRE_ASLEEP, _step_fire)
##   - dead: the lying frames' brazier still shows its flame pixels unshaded, and its embers keep a faint light (_show_light)
##   - the ground shadow (SHADOW_SIZE: the new robe's hem; ember-tinted while exposed), the hit flash on the body and its fire, the effect
##     marks (stun, slow, taunt, poison) MARKS_GAP rows over the tallest picture
## Where there is a figure of his own for the turned look (TallBoss) it stands in the place of the body and the fire, and the marks go by its height.
## The node sits on the feet in the y-sorted entities.

## --- the sheets' layout (IMPL "M12 보스 그림 시트": the art step's, 03-pixel prompts.md 17차 "game/에 넘길 것") ---
## The body cell (idle, walk, hurt, death: the feet on the bottom row y 47, the body's middle line x 27.5) and the feet point in it (the
## node sits there: the bottom row is drawn just above it, the middle line half a pixel left of it, like a heretic's (16, 32) of 32).
const BODY_CELL: Vector2i = Vector2i(56, 48)
const BODY_FEET: Vector2i = Vector2i(28, 48)
## The action cell (attack, cast) and where a body cell sits in it (feet row y 53, middle line x 31.5; ten rows under the feet for the
## fire on the ground).
const ACTION_CELL: Vector2i = Vector2i(64, 64)
const ACTION_AT: Vector2i = Vector2i(4, 6)
## The tallest picture of the six sheets (px from the feet up, the walk north's hood tip; test_boss_art measures it) and the effect marks'
## gap over it (rows), their lift over a heretic's (EffectMarks.MARK_Y): the icons' bottom row MARKS_GAP rows clear of the hood.
const TALLEST_PX: int = 45
const MARKS_GAP: int = 2
## IMPL (2-1a, Feel): the hit spark's height on the body (px up from the feet) and how far over its head its damage number starts.
const FEEL_BODY_UP: int = 22
const FEEL_OVER: int = 4
const MARKS_LIFT: int = TALLEST_PX + MARKS_GAP + EffectMarks.MARK_Y + EffectMarks.SIZE
## A mask pixel at least this opaque burns (FixtureView's rule).
const GLOW_MIN_ALPHA: int = 128
## The ground shadow (an ellipse of SHADOW_SIZE under the feet: the robe's hem is 20-26 px wide, its body 26-27) and its tint while exposed.
const SHADOW_SIZE: Vector2i = Vector2i(28, 7)
const SHADOW: Color = Color(0.06, 0.05, 0.04, 0.6)
const SHADOW_EXPOSED: Color = Color(0.70, 0.22, 0.06, 0.7)

## Per sheet: its glow texture (the sheet's pixels where the mask burns, the same layout) and, per frame (row x columns + column),
## the flame's middle from the feet (unmirrored, whole px) or NO_FIRE.
static var _glows: Dictionary[int, ImageTexture] = {}
static var _fire: Dictionary[int, PackedVector2Array] = {}
const NO_FIRE: Vector2 = Vector2(INF, INF)

var stands: Vector2 = Vector2.INF  # where he is, not on whole px as the node (Cards3D.stands)
var rig: Node2D
var body: Sprite2D
## His figure for the turned look, in the small body's place (be_tall); null: he has none.
var tall: TallBoss = null
var glow: Sprite2D
var shadow: Node2D
var light: PointLight2D
var marks: EffectMarks
## What is shown (tests read it).
var anim: int = BossSim.Anim.IDLE
var frame: int = 0
var exposed: bool = false
## The flame of the frame shown, from the feet (mirrored west).
var fire_at: Vector2 = Vector2.ZERO
## How much of its fire burns (Config.BOSS_FIRE_ASLEEP .. 1; below 0: not seen yet).
var fire: float = -1.0


func _init() -> void:
	name = &"Boss"
	light_mask = Config.LIGHT_LAYER_ACTORS
	shadow = Node2D.new()
	shadow.name = &"Shadow"
	shadow.draw.connect(_draw_shadow)
	add_child(shadow)
	rig = Node2D.new()
	rig.name = &"Rig"
	add_child(rig)
	body = Sprite2D.new()
	body.name = &"Body"
	body.centered = false
	body.region_enabled = true
	body.light_mask = Config.LIGHT_LAYER_ACTORS
	rig.add_child(body)
	glow = Sprite2D.new()
	glow.name = &"Glow"
	glow.centered = false
	glow.region_enabled = true
	glow.material = FixtureView.unshaded_material()
	rig.add_child(glow)
	light = _make_light()
	light.name = &"FireLight"
	add_child(light)
	marks = EffectMarks.new()
	marks.position = Vector2(0, -MARKS_LIFT)
	add_child(marks)


## Its light (2-3: the saint's halo has its own, SaintView).
func _make_light() -> PointLight2D:
	var l: PointLight2D = TorchLight.make(Config.BOSS_FIRE_LIGHT_RADIUS_PX, Config.BOSS_FIRE_LIGHT_ENERGY, Vector2.ZERO)
	l.color = Config.HERETIC_FIRE_LIGHT_COLOR
	return l


## The cell size of sheet `a` (BossSim.Anim).
static func cell(a: int) -> Vector2i:
	return ACTION_CELL if is_action(a) else BODY_CELL


static func is_action(a: int) -> bool:
	return a == BossSim.Anim.ATTACK or a == BossSim.Anim.CAST


## The feet point in a cell of sheet `a`.
static func feet_in_cell(a: int) -> Vector2i:
	return BODY_FEET + ACTION_AT if is_action(a) else BODY_FEET


## Where a cell's top-left goes relative to the feet.
static func cell_offset(a: int) -> Vector2i:
	return -feet_in_cell(a)


## The columns of sheet `a` (the start picture's column, then its frames).
static func columns(a: int) -> int:
	return BossSim.FIRST_COLUMN[a] + BossSim.FRAME_COUNTS[a]


## Source rect of frame `f` (played frame) of sheet `a` in sheet row `row`.
static func frame_rect(a: int, row: int, f: int) -> Rect2i:
	var c: Vector2i = cell(a)
	return Rect2i(Vector2i((BossSim.FIRST_COLUMN[a] + f) * c.x, row * c.y), c)


## Sheet `a` and its flame mask (A=255 where a pixel burns, RGB its glow strength: the 04-env candB format).
static func sheet(a: int) -> Texture2D:
	return LeaderArt.sheet(a)


static func emissive(a: int) -> Texture2D:
	return LeaderArt.emissive(a)


## Every glow texture and flame point now (BossFightView.setup, when the dungeon's fight gets its view: 22-27 ms of pixel loops measured
## headless on this desktop, which would hitch the boss's first frame mid-fight).
static func warm() -> void:
	for a: int in LeaderArt.SHEETS:
		glow_texture(a)


## Sheet `a`'s glow: its pixels where its mask burns, nothing else (cached).
static func glow_texture(a: int) -> ImageTexture:
	if not _glows.has(a):
		_build(a)
	return _glows[a]


## The flame's middle in frame `f` of sheet `a`, row `row`, from the feet (whole px, unmirrored), or NO_FIRE.
static func fire_point(a: int, row: int, f: int) -> Vector2:
	if not _fire.has(a):
		_build(a)
	return _fire[a][row * BossSim.FRAME_COUNTS[a] + f]


static func _build(a: int) -> void:
	var lit: Image = LightGen.to_rgba8(sheet(a).get_image())
	var em: Image = LightGen.to_rgba8(emissive(a).get_image())
	var out: Image = Image.create_empty(lit.get_width(), lit.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in lit.get_height():
		for x: int in lit.get_width():
			if em.get_pixel(x, y).a8 >= GLOW_MIN_ALPHA:
				out.set_pixel(x, y, lit.get_pixel(x, y))
	_glows[a] = ImageTexture.create_from_image(out)
	var points: PackedVector2Array = PackedVector2Array()
	var feet: Vector2i = feet_in_cell(a)
	for row: int in RigData.ROWS:
		for f: int in BossSim.FRAME_COUNTS[a]:
			var r: Rect2i = frame_rect(a, row, f)
			var sum: Vector2 = Vector2.ZERO
			var n: int = 0
			for y2: int in range(r.position.y, r.end.y):
				for x2: int in range(r.position.x, r.end.x):
					var m: Color = em.get_pixel(x2, y2)
					if m.a8 >= GLOW_MIN_ALPHA and m.r8 >= LeaderArt.LIGHT_STRENGTH:  # the eyes and the burnt mitre glow but carry no light
						sum += Vector2(x2 - r.position.x, y2 - r.position.y) + Vector2(0.5, 0.5)
						n += 1
			points.append(NO_FIRE if n == 0 else (sum / n - Vector2(feet)).round())
	_fire[a] = points


## Shows `b` as it is now.
## 2-1a (Sfx): the HP the sounds last saw (-1 = nothing yet).
var _snd_hp: int = -1
## 2-1a (Feel): poisoned at the last look, and the syncs left of the hit pause's shake.
var _snd_poisoned: bool = false
var _looks: WayShown = WayShown.new()
var _hitstop: int = 0
## As he was shown last: the fight's own, and the way he looked in the picture (Aim.Sector).
var _sim: BossSim = null
var _side: int = Aim.Sector.SOUTH


## 2-3: what its HP going down sounds like: its death, a blow its pool halved (the saint's ward), any other.
static func hit_event(b: BossSim) -> StringName:
	if not b.alive():
		return &"saint_death" if b.id == BossSim.SAINT else &"boss_death"
	return &"ward_hit" if b.ward_ticks > 0 else &"boss_hit"


## What he was set up with was nobody's look: the next finds him as he is then, and no blow struck in between. (A guest's is set up before the host has said
## a word of him, with one asleep and whole: NetCombat.known.)
func unseen() -> void:
	_snd_hp = -1
	fire = -1.0


func show_sim(b: BossSim) -> void:
	# Audit 2: a wake by fewer players than its last fight works its max HP out lower (its HP drops with no blow): only what is under the new
	# full is a blow. A max that went up changes nothing here (a late joiner's first body: NetBoss's).
	_snd_hp = mini(_snd_hp, b.hp_max)
	if _snd_hp >= 0 and b.hp < _snd_hp and is_visible_in_tree():
		Sfx.play(hit_event(b), b.pos)  # 2-1a (Sfx)
		_hitstop = Feel.foe_hit(self, b.pos, _snd_hp - b.hp, not b.alive(), Feel.poison_tick(_snd_poisoned or b.poisoned(),
			_snd_hp - b.hp, b.own("exposed_damage_pct") if exposed or b.exposed() else 100.0), middle_up(), head_up() + FEEL_OVER, true, b.ward_ticks > 0, Element.Foe.BOSS, b.hurt_by, b.hurt_how)
	_snd_hp = b.hp
	_snd_poisoned = b.poisoned()
	rig.position = Feel.jitter(_hitstop)
	_hitstop = maxi(_hitstop - CombatView.steps, 0)
	stands = b.pos
	position = b.pos.round()
	# Asleep the leader has his back to us, at his prayers like those of the chapel: he turns round as he wakes.
	var asleep: bool = b.state == BossSim.State.SLEEP
	var facing: int = RigData.Dir.NORTH if asleep and b.id == BossSim.LEADER \
		else _looks.of(b.pos, b.facing, b.attack_dir if b.state == BossSim.State.ATTACK else Vector2.ZERO, not b.alive())
	var row: int = RigData.sheet_row(facing)
	var mirror: float = -1.0 if RigData.is_mirrored(facing) else 1.0
	rig.scale = Vector2(mirror, 1.0)
	_show_picture(b, row, mirror)
	var alive: bool = b.alive()
	body.modulate = Player.HIT_FLASH if b.flash_ticks > 0 and alive else tint()
	_step_fire(b)
	glow.modulate = Color(body.modulate * fire, body.modulate.a)
	_sim = b
	_side = MapCam.now.side(_looks.sector) if not asleep else Aim.Sector.NORTH if b.id == BossSim.LEADER else Aim.Sector.SOUTH
	if tall != null:
		_show_tall()
	marks.put_bottom(-head_up() - MARKS_GAP)
	_show_light(b)
	if exposed != b.exposed():
		exposed = b.exposed()
		shadow.queue_redraw()
	var kinds: Array[int] = []
	if b.poisoned():
		kinds.append(EffectMarks.Kind.POISON)
	if b.taunted():
		kinds.append(EffectMarks.Kind.TAUNT)
	if b.stunned():
		kinds.append(EffectMarks.Kind.STUN)
	if b.slowed():
		kinds.append(EffectMarks.Kind.SLOW)
	if not alive:
		kinds.clear()
	marks.show_kinds(kinds)


## Which boss it shows (BossSim.id).
func who() -> StringName:
	return BossSim.LEADER


## What colours the figure it shows: one in another's clothes (DemonView).
func tint() -> Color:
	return Color.WHITE


## Shows his own figure (`on`: there is one, TallBoss.sheet_for), or the small body again.
func be_tall(on: bool) -> void:
	if on == (tall != null):
		return
	if on:
		tall = TallBoss.new(TallBoss.sheet_for(who()))
		add_child(tall)
		move_child(tall, rig.get_index() + 1)
		if _sim != null:  # and as he is now: he may have his arms up
			_show_tall()
	else:
		remove_child(tall)
		tall.queue_free()
		tall = null
	rig.visible = not on


func _show_tall() -> void:
	tall.modulate = body.modulate
	tall.show_sim(_sim, _side, rig.position)
	var lit: Vector2 = tall.shining()
	fire_at = CombatView.upright(lit if lit != Vector2.INF else Vector2(0.0, -middle_up()))


## How high over its feet (px) it ends as it is seen now, and where a blow's spark is on it.
func head_up() -> int:
	return TALLEST_PX if tall == null else ceili(tall.high)


func middle_up() -> int:
	return FEEL_BODY_UP if tall == null else tall.stands / 2


## Whether it is drawn by a picture turned round.
func mirrored() -> bool:
	return rig.scale.x < 0.0 if tall == null else tall.mirrored()


## Its fire goes down as it sleeps, and flares up as it wakes; the first look finds it as it is.
func _step_fire(b: BossSim) -> void:
	var to: float = Config.BOSS_FIRE_ASLEEP if b.state == BossSim.State.SLEEP else 1.0
	var over: int = Config.BOSS_FIRE_SINK_TICKS if to < fire else Config.BOSS_FIRE_RISE_TICKS
	fire = move_toward(fire, to, (1.0 - Config.BOSS_FIRE_ASLEEP) * CombatView.steps / over) if fire >= 0.0 else to


## The light: dead, the leader's sinks with him over the death frames to the embers of the fallen brazier
## (LeaderArt.DEAD_LIGHT_ENERGY), so what is left of him can be seen. The saint does its own (SaintView.show_sim).
func _show_light(b: BossSim) -> void:
	light.visible = b.alive()
	if b.id == BossSim.LEADER:
		var sunk: float = clampf(float(b.state_ticks) / (Config.HERETIC_DEATH_FRAME_TICKS * BossSim.FRAME_COUNTS[BossSim.Anim.DEATH]), 0.0, 1.0)
		light.energy = Config.BOSS_FIRE_LIGHT_ENERGY * fire if b.alive() else lerpf(Config.BOSS_FIRE_LIGHT_ENERGY, LeaderArt.DEAD_LIGHT_ENERGY, sunk)
		light.visible = true
	light.enabled = light.visible


## The sheet, its frame and the light on its flame for `b` as it is now (2-3: the saint has its own, SaintView).
func _show_picture(b: BossSim, row: int, mirror: float) -> void:
	anim = b.anim()
	frame = b.frame()
	if anim == BossSim.Anim.HURT and b.stunned():
		frame = LeaderArt.STUN_FRAME
	var tex: Texture2D = sheet(anim)
	if body.texture != tex:
		body.texture = tex
		glow.texture = glow_texture(anim)
	var r: Rect2 = Rect2(frame_rect(anim, row, frame))
	body.region_rect = r
	glow.region_rect = r
	body.position = Vector2(cell_offset(anim))
	glow.position = body.position
	var at: Vector2 = fire_point(anim, row, frame)
	if at != NO_FIRE:
		fire_at = Vector2(at.x * mirror, at.y)
		light.position = fire_at
		if row != RigData.Dir.NORTH:
			light.position.y = maxf(at.y, -LeaderArt.LIGHT_UP_PX)


## The ground shadow's rows from the feet (an ellipse of SHADOW_SIZE), one rect a row (test_boss_art measures them).
static func shadow_rows() -> Array[Rect2]:
	var rows: Array[Rect2] = []
	var half: Vector2 = Vector2(SHADOW_SIZE) / 2.0
	for y: int in range(-roundi(half.y), roundi(half.y) + 1):
		var t: float = float(y) / maxf(half.y, 1.0)
		var w: int = roundi(half.x * sqrt(maxf(1.0 - t * t, 0.0)))
		rows.append(Rect2(Vector2(-w, y - 1), Vector2(2 * w + 1, 1)))
	return rows


## The ground shadow's colour now: ember-tinted while exposed.
func shadow_colour() -> Color:
	return SHADOW_EXPOSED if exposed else SHADOW


func _draw_shadow() -> void:
	var c: Color = shadow_colour()
	for r: Rect2 in shadow_rows():
		shadow.draw_rect(r, c)
