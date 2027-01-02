class_name Heretic
extends Node2D
## The picture of one heretic (combat/heretic_sim.gd): its kind's f01 sheet for its state (HereticArt: the manifests heretics_f01.json and, R75,
## corrupted_f01.json; feet origin like the players: a 32 cell's (16, 32), a 64 cell's (32, 48)), west = east
## mirrored (Rig scale.x = -1, ● R19 as for the players), the hit flash, and a small HP bar above the
## head once it has been hurt (HpBar, unshaded). The node sits
## on the feet so the y-sorted Entities sorts it with the characters. Light layer: the actors' (hard). M6a: a
## poison mark above the head while it is poisoned (EffectMarks). M9a: a taunt mark while the
## paladin's taunt forces it. M9b: a stun mark while stunned (the hurt pose held: HereticSim.anim) and a slow mark while slowed.
## 2-3 (● gameplay-design §9 R70; offline): an elite draws from its _elite sheets (R84: same size, ELITE_SCALE), the
## firebomb's flasks' glow (its _emissive masks) once more unshaded over the body like the boss's fire; a priest's shield and heal on it as the
## fx_shield / fx_heal pictures (shaded, their glow unshaded). R75: a kind without sheets of its own (HereticArt.has_kind) stands in as a
## PLACEHOLDER: the knife's sheets in its colour (KIND_TINT) and shape (KIND_SHAPE), a bloated one growing by SWELL_SCALE as it swells, with a
## small code-drawn sign of its weapon.

## 2-3 PLACEHOLDER: the kinds' colours (multiplied over the sheet; warm, never blue: brief §4).
const KIND_TINT: Dictionary[StringName, Color] = {
	&"knife": Color(1.0, 1.0, 1.0), &"crossbow": Color(0.86, 0.92, 0.74), &"firebomb": Color(1.0, 0.80, 0.62),
	&"flagellant": Color(1.0, 0.70, 0.66), &"priest": Color(0.98, 0.92, 0.80),
	&"hound": Color(0.72, 0.44, 0.38), &"bloated": Color(0.82, 0.80, 0.50), &"root": Color(0.56, 0.40, 0.30),
	&"horned": Color(0.90, 0.62, 0.46), &"shadow": Color(0.42, 0.36, 0.40), &"scorcher": Color(1.0, 0.56, 0.34),
}
## R75 PLACEHOLDER: the corrupted's shapes (times the body's size): the hound low and long, the bloated wide, the root tall.
const KIND_SHAPE: Dictionary[StringName, Vector2] = {
	&"hound": Vector2(1.05, 0.66), &"bloated": Vector2(1.3, 1.0), &"root": Vector2(0.85, 1.15),
}
## R75 PLACEHOLDER: a bloated one about to burst is drawn this much bigger (a share of its size, reached at the burst; its own sheet swells by itself).
const SWELL_SCALE: float = 0.35
## The hound's pictures of coming down and going up are seen from the side, its head to the right: it is turned round while it heads (or bites) to
## the left, or it would slide backwards. PROVISIONAL: it turns once it is this far (px) back from the farthest it came.
const SIDELONG: Array[StringName] = [HereticSim.HOUND, HereticSim.SHADOW]
const TURN_PX: float = 3.0
const AIM_ASIDE: float = 0.15  # an aim nearer to straight up or down than this turns nobody
## R85 (사람이 정함, #181: the crossbow's shot looked weak): view only, a crossbow's body kicks back against its aim as it shoots,
## RECOIL_PX px on the shot's first RECOIL_STEP_TICKS ticks, then less, back to its place (recoil).
const RECOIL_PX: Array[int] = [3, 2, 1]
const RECOIL_STEP_TICKS: int = 3
## R84 (사람이 정함, art review 12-11: 1.2x mixed the pixel sizes): an elite is told by its colours alone (its _elite sheets),
## drawn at the size of the rest. Kept as a factor so the places it scales (bar, signs, stars) stay one rule.
const ELITE_SCALE: float = 1.0
## 2-3 PLACEHOLDER: the weapon sign's place (from the feet) and colours, the shield ring.
const SIGN_AT: Vector2 = Vector2(6, -14)
const SIGN_DARK: Color = Color8(0x1a, 0x17, 0x14)
const SIGN_WOOD: Color = Color8(0x9c, 0x6a, 0x1f)
const SIGN_FIRE: Color = Color8(0xff, 0x7a, 0x1a)
const SIGN_BLOOD: Color = Color8(0xb8, 0x2e, 0x24)
const SIGN_GOLD: Color = Color8(0xf4, 0xc9, 0x5d)
const SIGN_BONE: Color = Color8(0xef, 0xe3, 0xc6)
## 2-3 IMPL: the shield's and the heal's pictures sit centred this far over the feet (the body's middle; an elite's ×ELITE_SCALE).
const FX_LIFT_PX: float = 12.0
## A shield that took all of a blow flashes for the body in it, that felt nothing. PROVISIONAL (by eye): near white, on the ring's own violet.
const SHIELD_FLASH: Color = Color(1.45, 1.45, 1.45)
## Playtest p2-dungeon2-3: a root the saint calls rises on a player's feet (a scatter pool is centred on him) and tied with him in the y-sort,
## drawn over him whole. A root's node sorts this far above its feet (its picture and its sign moved back down onto them), so a
## player standing on them draws in front. PROVISIONAL (by eye, the verifier's "about 4"): one a few px farther north is behind it as before.
const ROOT_SORT_UP_PX: float = 4.0
## IMPL: HP bar size.
const BAR_SIZE: Vector2i = Vector2i(14, 2)
## 2-3: how far over its feet (px) a kind's sheets reach under the bar, its wind-up included: a raised knife, a lit staff, a lifted crossbow
## warn of the blow, so the bar (HpBar) sits over all of it and stays there; the marks a row over the bar. test_mark_art measures the sheets.
const FABLE_TOPS: Dictionary[StringName, int] = {HereticSim.KNIFE: 30, HereticSim.CROSSBOW: 31, HereticSim.FIREBOMB: 26,
	HereticSim.FLAGELLANT: 20, HereticSim.PRIEST: 32, HereticSim.HOUND: 30, HereticSim.BLOATED: 27, HereticSim.ROOT: 31}
## The same while it does not attack (standing, walking, hurt). Bar, marks and name sit over this, or they would seem another's who stands behind it, and
## go up with its arm over FABLE_TOPS while it attacks, LIFT_PX a tick.
const STAND_TOPS: Dictionary[StringName, int] = {HereticSim.KNIFE: 22, HereticSim.CROSSBOW: 20, HereticSim.FIREBOMB: 24,
	HereticSim.FLAGELLANT: 20, HereticSim.PRIEST: 21, HereticSim.HOUND: 27, HereticSim.BLOATED: 24, HereticSim.ROOT: 25}
const LIFT_PX: float = 2.0
## Where the marks are written over him (Cards3D.signs) the stars go round over his bar, under the marks, and are the only sign of a stun: how many rows of their
## strip they fill in all, and how many are free under the last of those.
const STARS_HIGH: int = 13
const STARS_FREE: int = 1
## The load of the day's laden one (HereticSim.laden; docs/design/foes.md "달아나는 자"): a basket of ore on its back (its cell: LOAD_FRAME; made by
## assets/concept/03-pixel/fable-heretics/src/load.py), its middle so far from the feet by facing
## (looking west: the rig turned round), before the body only when that looks away; and how far over the feet bar and marks sit then. PROVISIONAL (by eye).
const LOAD: Texture2D = preload("res://art/enemies/heretic_load_f01.png")
const LOAD_AT: Dictionary[int, Vector2] = {RigData.Dir.SOUTH: Vector2(0, -19), RigData.Dir.EAST: Vector2(-7, -13), RigData.Dir.WEST: Vector2(-7, -13),
	RigData.Dir.NORTH: Vector2(0, -12)}
const LOAD_FRAME: Dictionary[int, int] = {RigData.Dir.SOUTH: 0, RigData.Dir.EAST: 1, RigData.Dir.WEST: 1, RigData.Dir.NORTH: 0}
const LOAD_TOP: int = 27

var rig: Node2D
var body: Sprite2D
## His figure for the turned look, in the small body's place (be_tall); null: he has none.
var tall: TallFoe = null
## How much of that is over the ground (0 .. 1): a root that comes up (SaintView.risen).
var risen: float = 1.0
## 2-3: the body's glowing pixels (unshaded, the same region), and the shield's and the heal's pictures (each a
## shaded sprite with its glow unshaded on top).
var glow: Sprite2D
var shield_fx: Node2D
var heal_fx: Node2D
## 2-3 R73: the stars looping round a stunned heretic's head (SkillVfx stun_stars, unshaded).
var stun_stars: Sprite2D
## The load of one who carries it (LOAD_AT), made when first shown.
var carried: Sprite2D = null
## The torch of one in a procession (HereticSim.torch), made when first lit.
var torch: PointLight2D = null
var bar: Node2D
## 2-3: the weapon sign of a kind without sheets (code-drawn, unshaded), and what is shown.
var kind_sign: Node2D
var _sign_faces: int = -1
var kind: StringName = HereticSim.KNIFE
var elite: bool = false
## Named elites: its trick's name over its head (show_trick), and the priest's glow out once it has raised one.
var trick_name: HeadName = null
var spent: bool = false
var shielded: bool = false
## 2-3: the picture shown (tests read it): the manifest's anim and the sheet's column.
var fable_anim: String = ""
var fable_column: int = 0
## The halo of one at prayer (show_prayer), made when first needed, right over the bar's place; the marks and the name go over it.
var halo: PrayerHalo = null
## M6a: the poison mark above the head (EffectMarks).
var marks: EffectMarks
var sim_id: int = 0
var stands: Vector2 = Vector2.INF  # where he is, not on whole px as the node (Cards3D.stands)
var _sim: HereticSim = null  # who was shown last (be_tall)
## 2-1a (Sfx): the HP and life the sounds last saw of sim `_snd_id` (another sim: nothing on its first look).
var _snd_id: int = -1
var _snd_hp: int = 0
var _snd_alive: bool = true
## 2-1a (Feel): poisoned at the last look, and the syncs left of the hit pause's shake.
var _snd_poisoned: bool = false
var _hitstop: int = 0
## The flash (HereticSim.flash_ticks) at the last look, and whether it is of a blow a shield took all of.
var _snd_flash: int = 0
## docs/design/gear-late.md "가": whether a talent held it.
var _snd_held: bool = false
var _held: bool = false
## Its shield took half of the last blow (HereticSim.hurt_guarded): it stands behind it as if nothing were, for as long as it reels.
var _braced: bool = false
## View only: how far the corpse has fallen to ash (Cards3D shows it), over its last ASH_TICKS. PROVISIONAL (by eye).
const ASH_TICKS: int = 36
var ash: float = 0.0
## View only: he has made ready to strike, or struck, since he came. Who has only just come is whole from then on (Cards3D).
var warned: bool = false
## Fall: the ground under it (its feet's way as it falls), and how far it slides in all.
var data: WorldData
var _falls: Vector2 = Vector2.ZERO
var _fell: bool = false  # in this very tick: where there is room for him to lie is still to be found
var _rocks: Vector2 = Vector2.ZERO  # Fall.rocked, and the ticks it still does
var _rocks_left: int = 0
## The sim's animation (HereticSim.Anim) at the last show: FixtureView.fade_trees reads it (awake or not), and tests.
var anim: int = HereticSim.Anim.IDLE
## The way it faced at the last show (RigData.Dir): Embers3D hangs its coal there (a hound's red is on its head: rig.scale.x).
var facing: int = RigData.Dir.SOUTH  # as drawn: with the ground turned, by WayShown
var _shown: WayShown = WayShown.new()
var hp_ratio: float = 1.0
## perf [5]: what the last show set (its facing and marks packed, the feet, the HP, the kind, the pose, the swelling); -1 = nothing yet.
var _shown_key: int = -1
var _shown_feet: Vector2 = Vector2.INF
var _shown_hp: int = -1
var _shown_kind: StringName = &""
var _shown_pose: Array = []
var _shown_swell: float = -1.0
var _left: bool = false  # which way it looks (SIDELONG), and the farthest it came that way
var _left_x: float = 0.0


func _init() -> void:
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
	glow.visible = false
	rig.add_child(glow)
	shield_fx = _fx_node(&"ShieldFx")
	heal_fx = _fx_node(&"HealFx")
	bar = Node2D.new()
	bar.name = &"HpBar"
	bar.material = FixtureView.unshaded_material()
	bar.visible = false
	bar.draw.connect(_draw_bar)
	add_child(bar)
	light_mask = Config.LIGHT_LAYER_ACTORS
	kind_sign = Node2D.new()
	kind_sign.name = &"KindSign"
	kind_sign.material = FixtureView.unshaded_material()
	kind_sign.visible = false
	kind_sign.draw.connect(_draw_sign)
	add_child(kind_sign)
	marks = EffectMarks.new()
	add_child(marks)
	stun_stars = Sprite2D.new()
	stun_stars.name = &"StunStars"
	stun_stars.material = FixtureView.unshaded_material()
	stun_stars.light_mask = Config.LIGHT_LAYER_ACTORS
	stun_stars.visible = false
	add_child(stun_stars)


## Shows his own figure (`on`: there is one, TallFoe.sheet_for), or the small body again.
func be_tall(on: bool) -> void:
	if on == (tall != null):
		return
	if on:
		tall = TallFoe.new(TallFoe.sheet_for(self))
		add_child(tall)
		move_child(tall, rig.get_index() + 1)  # under a shield's light
		if _sim != null:  # and as he is now: he may have his arm up
			_show_tall(_sim, HereticArt.pose(_sim))
	else:
		remove_child(tall)
		tall.queue_free()
		tall = null
		if _sim != null:
			_show_small(_sim, RigData.sheet_row(facing))
	rig.visible = not on
	_shown_key = -1


func _show_tall(h: HereticSim, pose: Array) -> void:
	var what: String = pose[0]
	tall.modulate = Player.HIT_FLASH if h.flash_ticks > 0 and not _held else KIND_TINT[h.kind] if h.deep() else Color.WHITE  # who wears another's picture
	tall.risen = risen
	tall.show_sim(h, what, MapCam.now.side(_shown.sector), rig.position)


## How far its prayer has come (0..1; below 0: none is under way), as a halo over its head. Before show_sim, which puts the marks over it.
func show_prayer(fill: float) -> void:
	if halo == null:
		if fill < 0.0:
			return
		halo = PrayerHalo.new()
		add_child(halo)
	if halo.visible != (fill >= 0.0):
		_shown_key = -1
	halo.show_fill(fill, CombatView.steps)


## The lower edge of what stands over the bar, or over the halo: the stars', where they are over the bar.
func _stars_y() -> int:
	return bar_y() - 2 - (PrayerHalo.HEIGHT if halo != null and halo.visible else 0)


## The marks', over those.
func _marks_y() -> int:
	return _stars_y() - (STARS_HIGH + EffectMarks.GAP if _stars_over() else 0)


func _stars_over() -> bool:
	return stun_stars.visible and Cards3D.signs()


## How far over the bar's place the marks and the stars reach that stand there now (px; 0: none).
func marks_over_bar() -> int:
	return bar_y() - _marks_y() + EffectMarks.FABLE_SIZE if not marks.shown.is_empty() else bar_y() - _stars_y() + STARS_HIGH if _stars_over() else 0


## The lower edge of what stands over the marks.
func _name_y() -> int:
	return _marks_y() - (0 if marks.shown.is_empty() else EffectMarks.FABLE_SIZE + EffectMarks.GAP)


## How far a root's picture is put back onto its feet (px of the picture), from a node that is ROOT_SORT_UP_PX up the map: as the picture shows that way, or it
## would grow beside its place where the land is turned.
static func root_down() -> Vector2:
	return (MapCam.now.in_picture(Vector2(0.0, ROOT_SORT_UP_PX)) / Vector2(1.0, Ground3D.per_px())).round()


## How far over its sim's feet its damage number starts (a root's picture is put higher than its feet); below 0: under the bars down there (bar_under).
func _number_up() -> int:
	return (int(ROOT_SORT_UP_PX) if kind == HereticSim.ROOT else 0) + (-ceili(bar_under) - UiText.LINE if bar_under > 0.0 else number_over())


## How far over its picture's feet it would start over all that stands over its head now.
func number_over() -> int:
	var named: bool = trick_name != null and trick_name.visible
	return Feel.OVER_HEAD_PX - _name_y() + ceili(bar_up) + (UiText.LINE if named else 0)


## Named elites: `name_text` over its head while `near` (Main); in Hud.WARN_INK he is the one to be struck.
func show_trick(name_text: String, near: bool, ink: Color = UiText.INK) -> void:
	if trick_name == null:
		if not near:
			return
		trick_name = HeadName.new()
		add_child(trick_name)
	trick_name.position.y = float(_name_y() - UiText.LINE - HeadName.TOP_Y)
	trick_name.show_name(name_text, near, ink)


func show_sim(h: HereticSim) -> void:
	sim_id = h.id
	ash = h.ashen(ASH_TICKS)
	warned = warned or h.alive() and h.state == HereticSim.State.ATTACK  # a guest may see him first in the middle of it
	var by_itself: bool = h.kind == HereticSim.BLOATED and not h.alive() and h.burst_in == 0  # R75: it burst, nobody hit it
	if _snd_id == h.id and is_visible_in_tree() and not by_itself:
		var lost: int = _snd_hp - h.hp
		if _snd_alive and not h.alive():
			Sfx.play(&"death", h.pos)
		elif lost > 0 and not (h.hurt_guarded and not Feel.poison_tick(_snd_poisoned or h.poisoned(), lost)):  # a shield sounds by itself (SfxEars)
			Sfx.play(Feel.struck_sound(h.hurt_by, h.hurt_how, Feel.poison_tick(_snd_poisoned or h.poisoned(), lost)), h.pos)
		if lost > 0:
			_fell = not h.alive() and h.kind not in Fall.STAYS
			if _fell:
				_falls = Vector2.ZERO  # a priest may have raised him
			var poison: bool = Feel.poison_tick(_snd_poisoned or h.poisoned(), lost)
			var guarded: bool = h.hurt_guarded and not poison and h.alive()
			if not poison and not guarded and h.kind != HereticSim.ROOT and (h.alive() or h.kind not in Fall.STAYS):
				var way: Vector2 = Fall.struck(h.pos, h.hurt_by, h.hurt_from, h.facing, h.hurt_how)
				if h.alive():
					_rocks = Fall.reach(data, h.pos, way, h.hurt_how)
					_rocks_left = Fall.ROCK_TICKS
				else:
					_falls = Fall.reach(data, h.pos, way, h.hurt_how)
					Fall.shed(self, h.pos, way, true)
			_hitstop = Feel.foe_hit(self, h.pos, lost, not h.alive(), poison, Feel.BODY_UP, _number_up(), false, false,
				Element.Foe.HERETIC, h.hurt_by, h.hurt_how, Vector2(PlayerSim.facing_vector(h.facing)) if guarded else Vector2.ZERO)
			_held = guarded
			_braced = guarded or _braced and poison
		elif lost == 0 and h.alive() and h.flash_ticks > _snd_flash:
			_held = true
			Feel.foe_held(self, h.pos, -Fall.way(h.pos, h.hurt_by, h.hurt_from, h.facing), h.hurt_by, h.hurt_how)
	elif _snd_id != h.id:
		_shown = WayShown.new()
		_left = waits_left(h)  # a pack that waits does not look all one way
		_left_x = _across(h)
		_hitstop = 0
		_held = false
		_braced = false
		_falls = Vector2.ZERO
		_rocks_left = 0
		_lift = -1.0
	_show_torch(h.torch and h.alive())
	var held: bool = h.by_talent and h.alive() and h.stunned()
	if held and not _snd_held and _snd_id == h.id and is_visible_in_tree():
		Sfx.play(&"talent_held", h.pos)
	_snd_held = held
	_snd_id = h.id
	_snd_hp = h.hp
	_snd_alive = h.alive()
	_snd_poisoned = h.poisoned()
	_snd_flash = h.flash_ticks
	_held = _held and h.flash_ticks > 0
	_braced = _braced and h.state == HereticSim.State.HURT and not h.stunned()
	var down: Vector2 = root_down() if h.kind == HereticSim.ROOT else Vector2.ZERO  # playtest p2-dungeon2-3
	rig.position = Feel.jitter(_hitstop) + down + recoil(h)  # R85: the crossbow's kick
	kind_sign.position = down
	_hitstop = maxi(_hitstop - CombatView.steps, 0)
	var slid: Vector2 = Vector2.ZERO
	if h.alive():
		slid = Fall.rocked(_rocks, _rocks_left)
	elif _falls != Vector2.ZERO:
		slid = Fall.gone(_falls, h.state_ticks)
	_rocks_left = maxi(_rocks_left - CombatView.steps, 0)
	var sorts: Vector2 = Vector2(0.0, ROOT_SORT_UP_PX) if h.kind == HereticSim.ROOT else Vector2.ZERO
	stands = h.pos + slid - sorts
	var feet: Vector2 = (h.pos + slid).round() - sorts
	anim = h.anim()
	var strikes: bool = h.state == HereticSim.State.ATTACK
	facing = _shown.of(h.pos, h.facing, h.attack_dir if strikes else Vector2.ZERO, _thrown(h) or strikes)
	_sim = h
	var pose: Array = HereticArt.pose(h) if not _braced else HereticArt.stands(h)
	if tall != null:
		_show_tall(h, pose)
		if _fell:
			_falls = Fall.room(data, h.pos, _falls, tall.lain())
	_fell = false
	var row: int = RigData.sheet_row(facing)
	# perf [5]: what the rest of this shows; the same as at the last show: nothing to set (the sound and the hit pause ran above). A shield,
	# a heal or the stun's stars loop on the heretic's clock: shown every time while one is on.
	var fx_on: bool = h.shielded() or h.alive() and (h.heal_ticks > 0 or h.stunned())
	var mask: int = (1 if h.poisoned() else 0) | (2 if h.taunted() or h.errand or h.flees or h.startled > 0 else 0) | (4 if h.stunned() else 0) | (8 if h.slowed() else 0) if h.alive() else 0
	var lifted: bool = _lift_bar(h)
	var mirrored: bool = _looks_left(h)
	var key: int = row | (1 if mirrored else 0) << 2 | (1 if h.flash_ticks > 0 and not _held else 0) << 3 \
		| (1 if h.alive() else 0) << 4 | mask << 5 | (1 if fx_on else 0) << 9 | (1 if h.elite else 0) << 10 | (1 if h.spent else 0) << 11 | (1 if h.laden else 0) << 12
	if not fx_on and not lifted and key == _shown_key and feet == _shown_feet and h.hp == _shown_hp and h.kind == _shown_kind and pose == _shown_pose \
			and h.swell() == _shown_swell:
		return
	_shown_key = key
	_shown_feet = feet
	_shown_hp = h.hp
	_shown_kind = h.kind
	_shown_pose = pose
	_shown_swell = h.swell()
	position = feet
	var size: float = ELITE_SCALE if h.elite else 1.0  # 2-3
	var shape: Vector2 = Vector2.ONE * size
	if not HereticArt.has_kind(h.kind):  # R75
		var placeholder: Vector2 = KIND_SHAPE.get(h.kind, Vector2.ONE)
		shape *= placeholder * (1.0 + SWELL_SCALE * h.swell())
	rig.scale = Vector2(-shape.x if mirrored else shape.x, shape.y)
	_show_body(h, row, pose)
	_show_load(h)
	var full: int = maxi(h.max_hp(), 1)  # 2-3: the kind's (an elite's) full HP; the knife's = Config.HERETIC_HP
	var ratio: float = float(h.hp) / full
	bar.visible = h.alive() and h.hp < full
	var kinds: Array[int] = []
	if mask & 1:
		kinds.append(EffectMarks.Kind.POISON)
	if mask & 2:
		kinds.append(EffectMarks.Kind.TAUNT)  # M9a: the paladin's taunt forces it; or it runs, for help (Runner) or off with its load (Hauler)
	stun_stars.visible = h.alive() and h.stunned() and SkillVfx.texture(&"stun_stars") != null
	if mask & 4 and not _stars_over():
		kinds.append(EffectMarks.Kind.STUN)  # M9b
	if stun_stars.visible:
		SkillVfx.show(stun_stars, &"stun_stars", SkillVfx.loop_frame(&"stun_stars", h.clock), size * SkillVfx.STUN_STARS_LIFT_PX)
		if _stars_over():
			stun_stars.position.y = _stars_y() + STARS_FREE - stun_stars.texture.get_height() / 2.0
		stun_stars.modulate = TalentLight.light if h.by_talent else Color.WHITE
	if mask & 8:
		kinds.append(EffectMarks.Kind.SLOW)  # M9b
	marks.show_kinds(kinds)
	bar.position.y = bar_y()
	marks.put_bottom(_marks_y())
	if halo != null:
		halo.put_bottom(bar_y() - 2)
	if ratio != hp_ratio:
		hp_ratio = ratio
		bar.queue_redraw()


## Which way a SIDELONG one looks before it has gone anywhere: any, so that a pack that waits does not look all one way.
static func waits_left(h: HereticSim) -> bool:
	return (h.chance() >> 8) % 2 == 1


## Thrown back, or sliding from its leap: it did not turn.
static func _thrown(h: HereticSim) -> bool:
	return h.state == HereticSim.State.HURT or h.stunned() or h.rest_left() > 0 or not h.alive()


## How far to the picture's right it stands.
static func _across(h: HereticSim) -> float:
	return MapCam.now.in_picture(h.pos).x


## Whether its picture is turned round: facing west, and SIDELONG.
func _looks_left(h: HereticSim) -> bool:
	var x: float = _across(h)
	if facing == RigData.Dir.EAST or facing == RigData.Dir.WEST:
		_left = RigData.is_mirrored(facing)
		_left_x = x
		return _left
	if not SIDELONG.has(h.kind):
		return false
	if h.state == HereticSim.State.ATTACK and h.attack_dir != Vector2.ZERO:
		var aside: float = MapCam.now.in_picture(h.attack_dir.normalized()).x
		if absf(aside) >= AIM_ASIDE:
			_left = aside < 0.0
		_left_x = x
	elif _thrown(h):
		_left_x = x
	elif (x - _left_x) * (-1.0 if _left else 1.0) >= 0.0:
		_left_x = x
	elif absf(x - _left_x) >= TURN_PX:
		_left = not _left
		_left_x = x
	return _left


## 2-3 (HereticArt): the kind's f01 sheet (an elite's _elite one) at the sim's pose (`p`, HereticArt.pose), its glow, the shield and
## heal pictures.
func _show_body(h: HereticSim, row: int, p: Array) -> void:
	var own: bool = HereticArt.has_kind(h.kind)  # R75: a kind without sheets: the knife's, coloured, with a sign
	if h.kind != kind or h.elite != elite or h.kind == HereticSim.HORNED and _sign_faces != facing:
		_sign_faces = facing
		kind_sign.queue_redraw()
		bar.queue_redraw()
	kind_sign.visible = not own
	kind = h.kind
	elite = h.elite
	fable_anim = p[0]
	fable_column = p[1]
	spent = h.spent
	if tall == null:
		_show_small(h, row)
	_show_effects(h)


## The small body, which nobody sees while he has a figure of his own (be_tall), as fable_anim has it.
func _show_small(h: HereticSim, row: int) -> void:
	var r: Dictionary = HereticArt.anim_row(h.kind, fable_anim)
	var cell: int = HereticArt.num(r, "cell", 32)
	var file: String = HereticArt.file_of(r, h.elite)
	var sheet: Texture2D = HereticArt.texture(file)
	if body.texture != sheet:
		body.texture = sheet
	body.region_rect = Rect2(HereticArt.cell_rect(cell, row, fable_column))
	body.position = Vector2(HereticArt.cell_offset(cell))
	body.modulate = Player.HIT_FLASH if h.flash_ticks > 0 and not _held else (Color.WHITE if HereticArt.has_kind(h.kind) else KIND_TINT.get(h.kind, Color.WHITE))
	var g: Texture2D = HereticArt.glow(file, HereticArt.text(r, "emissive"))
	glow.visible = g != null and not spent
	if g != null:
		glow.texture = g
		glow.region_rect = body.region_rect
		glow.position = body.position
		glow.modulate = body.modulate


func _show_load(h: HereticSim) -> void:
	var on: bool = h.laden and h.alive()
	if carried == null:
		if not on:
			return
		carried = Sprite2D.new()
		carried.name = &"Load"
		carried.texture = LOAD
		carried.hframes = 2
		carried.light_mask = Config.LIGHT_LAYER_ACTORS
		rig.add_child(carried)
	carried.visible = on
	if on:
		carried.frame = LOAD_FRAME[facing]
		carried.position = LOAD_AT[facing] - Vector2(0, fable_column % 2 if h.anim() == HereticSim.Anim.WALK else 0)
		carried.modulate = body.modulate
		rig.move_child(carried, -1 if facing == RigData.Dir.NORTH else 0)


func _show_torch(on: bool) -> void:
	if on == (torch != null):
		return
	if on:
		torch = TorchLight.small(Config.PROCESSION_TORCH_RADIUS_PX, Config.PROCESSION_TORCH_ENERGY, Vector2(0.0, -Config.SHOT_DRAW_LIFT_PX))
		add_child(torch)
	else:
		torch.queue_free()
		torch = null


## 2-3: a priest's shield and heal on `h`.
func _show_effects(h: HereticSim) -> void:
	shielded = h.shielded()
	var lift: float = (ELITE_SCALE if h.elite else 1.0) * FX_LIFT_PX
	_show_fx(shield_fx, "shield", shielded, h.clock, lift)
	shield_fx.modulate = SHIELD_FLASH if _held else Color.WHITE
	_show_fx(heal_fx, "heal", h.alive() and h.heal_ticks > 0, h.clock, lift)


## 2-3: a picture of effect `fx` (HereticArt.fx_row) centred `lift` px over the feet while `on`, its frame at `ticks`.
func _show_fx(n: Node2D, fx: String, on: bool, ticks: int, lift: float) -> void:
	n.visible = on
	if not on:
		return
	n.position = Vector2(0.0, -lift)
	var base: Sprite2D = n.get_node(^"Base") as Sprite2D
	var lit: Sprite2D = n.get_node(^"Glow") as Sprite2D
	base.visible = tall == null
	lit.scale = Vector2.ONE * (1.0 if tall == null else TallSheet.DOT)
	if tall != null:
		lit.visible = true
		lit.texture = HereticArt.fine_fx(fx)
		lit.region_rect = HereticArt.fine_rect(fx, ticks)
		return
	var r: Dictionary = HereticArt.fx_row(fx)
	var file: String = HereticArt.text(r, "file")
	var rect: Rect2 = Rect2(HereticArt.fx_rect(fx, ticks))
	base.texture = HereticArt.texture(file)
	base.region_rect = rect
	var g: Texture2D = HereticArt.glow(file, HereticArt.text(r, "emissive"))
	lit.visible = g != null
	lit.texture = g
	lit.region_rect = rect


## 2-3: an effect picture's node: a shaded sprite (the actors' light) and its glow unshaded on top, centred.
func _fx_node(node_name: StringName) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = node_name
	n.visible = false
	var base: Sprite2D = Sprite2D.new()
	base.name = &"Base"
	base.region_enabled = true
	base.light_mask = Config.LIGHT_LAYER_ACTORS
	n.add_child(base)
	var lit: Sprite2D = Sprite2D.new()
	lit.name = &"Glow"
	lit.region_enabled = true
	lit.material = FixtureView.unshaded_material()
	n.add_child(lit)
	add_child(n)
	return n


## 2-3: the weapon sign (beside the body).
func _draw_sign() -> void:
	var o: Vector2 = SIGN_AT * (ELITE_SCALE if elite else 1.0)
	match kind:
		HereticSim.CROSSBOW:
			kind_sign.draw_rect(Rect2(o + Vector2(-1, 0), Vector2(5, 1)), SIGN_WOOD)
			kind_sign.draw_rect(Rect2(o + Vector2(2, -2), Vector2(1, 5)), SIGN_DARK)
		HereticSim.FIREBOMB:
			kind_sign.draw_rect(Rect2(o + Vector2(0, -1), Vector2(1, 1)), SIGN_DARK)
			kind_sign.draw_rect(Rect2(o + Vector2(-1, 0), Vector2(3, 3)), SIGN_FIRE)
		HereticSim.FLAGELLANT:
			kind_sign.draw_rect(Rect2(o + Vector2(0, -2), Vector2(1, 3)), SIGN_DARK)
			kind_sign.draw_rect(Rect2(o + Vector2(1, 1), Vector2(1, 2)), SIGN_BLOOD)
			kind_sign.draw_rect(Rect2(o + Vector2(2, 2), Vector2(1, 2)), SIGN_BLOOD)
		HereticSim.PRIEST:
			var top: Vector2 = Vector2(-1, -24) * (ELITE_SCALE if elite else 1.0)
			kind_sign.draw_rect(Rect2(top, Vector2(3, 3)), SIGN_GOLD)
			kind_sign.draw_rect(Rect2(top + Vector2(1, -1), Vector2(1, 5)), SIGN_GOLD)
			kind_sign.draw_rect(Rect2(top + Vector2(-1, 1), Vector2(5, 1)), SIGN_GOLD)
		HereticSim.HOUND:  # R75: bared teeth
			for i: int in 3:
				kind_sign.draw_rect(Rect2(o + Vector2(i * 2 - 2, 2), Vector2(1, 2)), SIGN_BONE)
			kind_sign.draw_rect(Rect2(o + Vector2(-2, 1), Vector2(5, 1)), SIGN_BLOOD)
		HereticSim.BLOATED:  # R75: sores on the belly
			for at: Vector2 in [Vector2(-4, -10), Vector2(1, -8), Vector2(-1, -13)]:
				kind_sign.draw_rect(Rect2(at, Vector2(2, 2)), SIGN_BLOOD)
		HereticSim.HORNED:
			_draw_shield()
		HereticSim.SCORCHER:
			for i: int in 3:
				kind_sign.draw_rect(Rect2(o + Vector2(i * 3 - 1, -i), Vector2(2, 2)), SIGN_FIRE)
		HereticSim.ROOT:  # R75: roots out of the ground round its feet
			for at: Vector2 in [Vector2(-10, -3), Vector2(-6, -1), Vector2(4, -1), Vector2(8, -3)]:
				kind_sign.draw_rect(Rect2(at, Vector2(2, 3)), SIGN_DARK)
				kind_sign.draw_rect(Rect2(at + Vector2(0, -1), Vector2(1, 1)), SIGN_BLOOD)


## The horned one's shield, on the side it looks to.
func _draw_shield() -> void:
	var at: Vector2 = Vector2(PlayerSim.facing_vector(facing)) * 7.0 + Vector2(0, -9)
	var wide: float = 4.0 if facing == RigData.Dir.EAST or facing == RigData.Dir.WEST else 9.0
	kind_sign.draw_rect(Rect2(at - Vector2(wide / 2.0 + 1.0, 6.0), Vector2(wide + 2.0, 12.0)), SIGN_DARK)
	kind_sign.draw_rect(Rect2(at - Vector2(wide / 2.0, 5.0), Vector2(wide, 10.0)), SIGN_WOOD)
	kind_sign.draw_rect(Rect2(at - Vector2(1.0, 2.0), Vector2(2.0, 4.0)), SIGN_GOLD)


## The bar's filled width (px) for an HP ratio (at least 1 px while alive).
static func bar_fill(ratio: float) -> int:
	return clampi(ceili(ratio * BAR_SIZE.x), 1 if ratio > 0.0 else 0, BAR_SIZE.x)


## R85: how far (whole px) `h`'s body is drawn back from its feet now: a crossbow just after its shot (its blow's key tick), against its aim.
static func recoil(h: HereticSim) -> Vector2:
	if h.kind != HereticSim.CROSSBOW or not h.alive() or h.state != HereticSim.State.ATTACK or h.stunned() or h.attack_dir == Vector2.ZERO:
		return Vector2.ZERO
	var since: int = HereticArt.blow_ticks(h, h.state_ticks) - h.telegraph()
	if since < 0 or since >= RECOIL_PX.size() * RECOIL_STEP_TICKS:
		return Vector2.ZERO
	return (-MapCam.now.in_picture(h.attack_dir.normalized()) * RECOIL_PX[since / RECOIL_STEP_TICKS]).round()


## How far the bar and the name are drawn over their place, for another foe's are there (Cards3D._part_bars; px).
var bar_up: float = 0.0
## How far under his feet the bars end that are drawn there and not over a head, his and those in rows under it (the same; px), while over his head is the
## player's face or a number would go up over that; 0: elsewhere.
var bar_under: float = 0.0
## How far the bar's place is on its way from STAND_TOPS to FABLE_TOPS (px; below 0: not shown yet).
var _lift: float = -1.0


## Moves it on by the ticks gone by; whether it moved.
func _lift_bar(h: HereticSim) -> bool:
	var most: float = 0.0
	if h.state == HereticSim.State.ATTACK:
		most = float(_raised(h.kind) - _stands(h.kind))
	var was: float = _lift
	_lift = most if was < 0.0 else move_toward(was, most, LIFT_PX * CombatView.steps)
	return _lift != was


## How high over its feet a figure of kind `k` stands, and how high its arm goes (px).
func _stands(k: StringName) -> int:
	return tall.stands if tall != null else STAND_TOPS[HereticArt.LOOKS_AS.get(k, k)]


func _raised(k: StringName) -> int:
	return tall.raised if tall != null else FABLE_TOPS[HereticArt.LOOKS_AS.get(k, k)]


## The bar's place (its inside's top row): its outline ends right over the figure as it is now (an elite's ×ELITE_SCALE).
func bar_y() -> int:
	return mini(rest_y(), _over(_stands(kind) + maxf(_lift, 0.0)))


## The same while it does not attack (Cards3D's height of its words).
func rest_y() -> int:
	var loaded: bool = carried != null and carried.visible
	return _over(maxf(_stands(kind), LOAD_TOP if loaded else 0))


## The highest it goes: over its raised arm.
func raised_y() -> int:
	return mini(rest_y(), _over(_raised(kind)))


## The bar's place over a figure `top` px high.
func _over(top: float) -> int:
	return -ceili(top * (ELITE_SCALE if elite else 1.0)) - BAR_SIZE.y - 1


func _draw_bar() -> void:
	var left: Vector2 = Vector2(-BAR_SIZE.x / 2 - 1, -1)
	HpBar.paint(bar, left, BAR_SIZE, bar_fill(hp_ratio), HpBar.FOE)
