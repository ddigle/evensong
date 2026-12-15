class_name Heretic
extends Node2D
## The picture of one heretic (combat/heretic_sim.gd): the 03-pixel heretic_v02 sheet for its state and
## frame (feet origin like the players: a 32 cell's (16, 32), a 64 cell's (32, 48)), west = east
## mirrored (Rig scale.x = -1, ● R19 as for the players), the hit flash, and a small HP bar above the
## head once it has been hurt (drawn in code, unshaded; PLACEHOLDER: no HP art exists). The node sits
## on the feet so the y-sorted Entities sorts it with the characters. Light layer: the actors' (hard). M6a: a
## poison mark above the head while it is poisoned (EffectMarks, a code-drawn PLACEHOLDER). M9a: a taunt mark while the
## paladin's taunt forces it. M9b: a stun mark while stunned (the hurt pose held: HereticSim.anim) and a slow mark while slowed.
## 2-3 (● gameplay-design §9 R70; offline). With the new picture set (ArtStyle.fable) each kind draws from its own f01 sheets (HereticArt:
## the manifest heretics_f01.json, the sim's phases on the sheet's columns), an elite from its _elite sheets (R84: same size, ELITE_SCALE), the
## firebomb's flasks' glow (its _emissive masks) once more unshaded over the body like the boss's fire. With the old set (PLACEHOLDER,
## the render checks' set): every kind on the knife's heretic_v02 sheets (KIND_SHEETS) in its own colour (KIND_TINT) with a small
## code-drawn sign of its weapon, an elite ~1.2x in the elite colour on top (ELITE_TINT); the knife that is not an elite exactly as before
## (white, 1x, no sign). Either set: a priest's shield and heal on it as the fx_shield / fx_heal pictures (shaded, their glow unshaded).
## R75 (● §9, the second dungeon's corrupted): the new set from their own f01 sheets (HereticArt, corrupted_f01.json), an elite ~1.2x as the
## heretics'. The old set PLACEHOLDERS as the other kinds (KIND_TINT, a sign) in KIND_SHAPE, a bloated one growing by SWELL_SCALE as it swells.

const SHEETS: Array[Texture2D] = [
	preload("res://art/enemies/heretic_v02_walk.png"), preload("res://art/enemies/heretic_v02_idle.png"),
	preload("res://art/enemies/heretic_v02_attack.png"), preload("res://art/enemies/heretic_v02_hurt.png"),
	preload("res://art/enemies/heretic_v02_death.png"),
]
## The old set's cell per sheet (HereticSim.Anim order; the frame counts and first columns are HereticSim's, rule timing).
const CELLS: PackedInt32Array = [32, 32, 64, 32, 32]
## 2-3: the old set's sheets per kind (HereticSim.Anim order, the cells as CELLS): the knife's for every kind.
const KIND_SHEETS: Dictionary[StringName, Array] = {
	&"knife": SHEETS, &"crossbow": SHEETS, &"firebomb": SHEETS, &"flagellant": SHEETS, &"priest": SHEETS,
	&"hound": SHEETS, &"bloated": SHEETS, &"root": SHEETS,
}
## 2-3 PLACEHOLDER: the kinds' colours (multiplied over the sheet; warm, never blue: brief §4) and the elite's.
const KIND_TINT: Dictionary[StringName, Color] = {
	&"knife": Color(1.0, 1.0, 1.0), &"crossbow": Color(0.86, 0.92, 0.74), &"firebomb": Color(1.0, 0.80, 0.62),
	&"flagellant": Color(1.0, 0.70, 0.66), &"priest": Color(0.98, 0.92, 0.80),
	&"hound": Color(0.72, 0.44, 0.38), &"bloated": Color(0.82, 0.80, 0.50), &"root": Color(0.56, 0.40, 0.30),
}
## R75 PLACEHOLDER: the corrupted's shapes (times the body's size): the hound low and long, the bloated wide, the root tall.
const KIND_SHAPE: Dictionary[StringName, Vector2] = {
	&"hound": Vector2(1.05, 0.66), &"bloated": Vector2(1.3, 1.0), &"root": Vector2(0.85, 1.15),
}
## R75 PLACEHOLDER: a bloated one about to burst is drawn this much bigger (a share of its size, reached at the burst; the new set's sheet swells).
const SWELL_SCALE: float = 0.35
const ELITE_TINT: Color = Color(1.0, 0.86, 0.5)
## R85 (사람이 정함, #181: the crossbow's shot looked weak): view only, a crossbow's body kicks back against its aim as it shoots,
## RECOIL_PX px on the shot's first RECOIL_STEP_TICKS ticks, then less, back to its place (recoil).
const RECOIL_PX: Array[int] = [3, 2, 1]
const RECOIL_STEP_TICKS: int = 3
## R84 (사람이 정함, art review 12-11: 1.2x mixed the pixel sizes): an elite is told by its colours alone (its _elite sheets, ELITE_TINT on
## the old set), drawn at the size of the rest. Kept as a factor so the places it scales (bar, signs, stars) stay one rule.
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
## Playtest p2-dungeon2-3: a root the saint calls rises on a player's feet (a scatter pool is centred on him) and tied with him in the y-sort,
## drawn over him whole. A root's node sorts this far above its feet (its picture and the old set's roots sign moved back down onto them), so a
## player standing on them draws in front. PROVISIONAL (by eye, the verifier's "about 4"): one a few px farther north is behind it as before.
const ROOT_SORT_UP_PX: float = 4.0
## IMPL: HP bar size and place (above the head, the frame top is 32 px above the feet).
const BAR_SIZE: Vector2i = Vector2i(14, 2)
const BAR_Y: int = -34
const BAR_BACK: Color = Color8(0x1a, 0x17, 0x14)
const BAR_FILL: Color = Color8(0xa3, 0x49, 0x2c)
## 2-3: how far over its feet (px) a kind's new sheets reach under the bar, its wind-up included: a raised knife, a lit staff, a lifted crossbow
## warn of the blow, so the bar (HpBar) sits over all of it and stays there; the marks a row over the bar. test_mark_art measures the sheets.
const FABLE_TOPS: Dictionary[StringName, int] = {HereticSim.KNIFE: 30, HereticSim.CROSSBOW: 31, HereticSim.FIREBOMB: 26,
	HereticSim.FLAGELLANT: 20, HereticSim.PRIEST: 32, HereticSim.HOUND: 30, HereticSim.BLOATED: 27, HereticSim.ROOT: 31}

var rig: Node2D
var body: Sprite2D
## 2-3: the body's glowing pixels (the new set; unshaded, the same region), and the shield's and the heal's pictures (either set; each a
## shaded sprite with its glow unshaded on top).
var glow: Sprite2D
var shield_fx: Node2D
var heal_fx: Node2D
## 2-3 R73: the new set's stars looping round a stunned heretic's head (SkillVfx stun_stars, unshaded; the old set has the mark only).
var stun_stars: Sprite2D
var bar: Node2D
## 2-3: the weapon sign and the shield ring (code-drawn, unshaded), and what they show.
var kind_sign: Node2D
var kind: StringName = HereticSim.KNIFE
var elite: bool = false
var shielded: bool = false
## 2-3: the new set's picture shown (tests read it): the manifest's anim and the sheet's column.
var fable_anim: String = ""
var fable_column: int = 0
## M6a: the poison mark above the head (EffectMarks).
var marks: EffectMarks
var sim_id: int = 0
## 2-1a (Sfx): the HP and life the sounds last saw of sim `_snd_id` (another sim: nothing on its first look).
var _snd_id: int = -1
var _snd_hp: int = 0
var _snd_alive: bool = true
## 2-1a (Feel): poisoned at the last look, and the syncs left of the hit pause's shake.
var _snd_poisoned: bool = false
var _hitstop: int = 0
## What is shown (tests read it).
var anim: int = HereticSim.Anim.IDLE
var frame: int = 0
var hp_ratio: float = 1.0
## perf [5]: what the last show set (its pose and marks packed, the feet, the HP, the kind, the new set's pose, the swelling); -1 = nothing yet.
var _shown_key: int = -1
var _shown_feet: Vector2 = Vector2.INF
var _shown_hp: int = -1
var _shown_kind: StringName = &""
var _shown_pose: Array = []
var _shown_swell: float = -1.0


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


## Source rect of frame `f` of heretic animation `a` in sheet row `row`.
static func frame_rect(a: int, row: int, f: int) -> Rect2i:
	var c: int = CELLS[a]
	return Rect2i(Vector2i((HereticSim.FIRST_COLUMN[a] + f) * c, row * c), Vector2i(c, c))


## 2-3: heretic `h`'s picture on the old set's knife sheet: [HereticSim.Anim, frame]. The sim's (HereticSim.anim, frame) for the knife
## that is not an elite and outside an attack; another kind's telegraph its own length (the frames before the hit frame, the last held),
## a charge the walk frames (HereticArt.CHARGE_FRAME_TICKS), an elite's next blow the swing again from its hit frame.
static func old_pose(h: HereticSim) -> Array:
	var a: int = h.anim()
	if a != HereticSim.Anim.ATTACK or h.kind == HereticSim.KNIFE and not h.elite:
		return [a, h.frame()]
	if h.charging():
		var walk: int = HereticSim.FRAME_COUNTS[HereticSim.Anim.WALK]
		return [HereticSim.Anim.WALK, ((h.state_ticks - h.telegraph()) / HereticArt.CHARGE_FRAME_TICKS) % walk]
	var tel: int = h.telegraph()
	var t: int = HereticArt.blow_ticks(h, h.state_ticks)
	var pre: int = HereticSim.hit_frame(h.row())
	if t < tel:
		return [a, mini(t / Config.HERETIC_ATTACK_FRAME_TICKS, maxi(pre - 1, 0))]
	return [a, mini(pre + (t - tel) / Config.HERETIC_ATTACK_FRAME_TICKS, HereticSim.FRAME_COUNTS[a] - 1)]


## Where the cell's top-left goes relative to the feet: (16, 32) of a 32 frame, plus the 64 cell's pad.
static func cell_offset(a: int) -> Vector2i:
	var pad: int = (CELLS[a] - Config.CHAR_FRAME.x) / 2
	return -RigData.FRAME_ORIGIN - Vector2i(pad, pad)


func show_sim(h: HereticSim) -> void:
	sim_id = h.id
	var by_itself: bool = h.kind == HereticSim.BLOATED and not h.alive() and h.burst_in == 0  # R75: it burst, nobody hit it
	if _snd_id == h.id and is_visible_in_tree() and not by_itself:
		var lost: int = _snd_hp - h.hp
		if _snd_alive and not h.alive():
			Sfx.play(&"death", h.pos)
		elif lost > 0:
			Sfx.play(&"hit", h.pos)
		if lost > 0:
			_hitstop = Feel.foe_hit(self, h.pos, lost, not h.alive(), Feel.poison_tick(_snd_poisoned or h.poisoned(), lost))
	elif _snd_id != h.id:
		_hitstop = 0
	_snd_id = h.id
	_snd_hp = h.hp
	_snd_alive = h.alive()
	_snd_poisoned = h.poisoned()
	var sort_up: Vector2 = Vector2(0.0, ROOT_SORT_UP_PX) if h.kind == HereticSim.ROOT else Vector2.ZERO  # playtest p2-dungeon2-3
	rig.position = Feel.jitter(_hitstop) + sort_up + recoil(h)  # R85: the crossbow's kick
	kind_sign.position = sort_up
	_hitstop = maxi(_hitstop - 1, 0)
	var feet: Vector2 = h.pos.round() - sort_up
	var shown: Array = old_pose(h)
	anim = shown[0]
	frame = shown[1]
	var row: int = RigData.sheet_row(h.facing)
	# perf [5]: what the rest of this shows; the same as at the last show: nothing to set (the sound and the hit pause ran above). A shield,
	# a heal or the stun's stars loop on the heretic's clock: shown every time while one is on.
	var fx_on: bool = h.shielded() or h.alive() and (h.heal_ticks > 0 or h.stunned())
	var mask: int = (1 if h.alive() and h.poisoned() else 0) | (2 if h.taunted() else 0) | (4 if h.stunned() else 0) | (8 if h.slowed() else 0)
	var pose: Array = HereticArt.pose(h) if ArtStyle.fable else []
	var key: int = row | (1 if RigData.is_mirrored(h.facing) else 0) << 2 | (1 if h.flash_ticks > 0 else 0) << 3 \
		| (1 if h.alive() else 0) << 4 | mask << 5 | (1 if fx_on else 0) << 9 | (1 if ArtStyle.fable else 0) << 10 \
		| (1 if h.elite else 0) << 11 | anim << 12 | frame << 16
	if not fx_on and key == _shown_key and feet == _shown_feet and h.hp == _shown_hp and h.kind == _shown_kind and pose == _shown_pose \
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
	if not ArtStyle.fable or not HereticArt.has_kind(h.kind):  # R75
		var placeholder: Vector2 = KIND_SHAPE.get(h.kind, Vector2.ONE)
		shape *= placeholder * (1.0 + SWELL_SCALE * h.swell())
	rig.scale = Vector2(-shape.x if RigData.is_mirrored(h.facing) else shape.x, shape.y)
	if ArtStyle.fable:
		_show_fable(h, row, pose)
	else:
		_show_old(h, row)
	var full: int = maxi(h.max_hp(), 1)  # 2-3: the kind's (an elite's) full HP; the knife's = Config.HERETIC_HP
	var ratio: float = float(h.hp) / full
	bar.visible = h.alive() and h.hp < full
	var kinds: Array[int] = []
	if mask & 1:
		kinds.append(EffectMarks.Kind.POISON)
	if mask & 2:
		kinds.append(EffectMarks.Kind.TAUNT)  # M9a: the paladin's taunt forces it
	if mask & 4:
		kinds.append(EffectMarks.Kind.STUN)  # M9b
	stun_stars.visible = ArtStyle.fable and h.alive() and h.stunned() and SkillVfx.texture(&"stun_stars") != null
	if stun_stars.visible:
		SkillVfx.show(stun_stars, &"stun_stars", SkillVfx.loop_frame(&"stun_stars", h.clock), size * SkillVfx.STUN_STARS_LIFT_PX)
	if mask & 8:
		kinds.append(EffectMarks.Kind.SLOW)  # M9b
	marks.show_kinds(kinds)
	if ArtStyle.fable:
		marks.put_bottom(bar_y() - 2)
	if ratio != hp_ratio:
		hp_ratio = ratio
		bar.queue_redraw()


## The old set (heretic_v02 for every kind, the 2-3 placeholders on top).
func _show_old(h: HereticSim, row: int) -> void:
	var sheets: Array = KIND_SHEETS.get(h.kind, SHEETS)
	var sheet: Texture2D = sheets[anim]
	if body.texture != sheet:
		body.texture = sheet
	body.region_rect = Rect2(frame_rect(anim, row, frame))
	body.position = Vector2(cell_offset(anim))
	body.modulate = Player.HIT_FLASH if h.flash_ticks > 0 else tint_of(h.kind, h.elite)
	glow.visible = false
	if h.kind != kind or h.elite != elite:
		kind = h.kind
		elite = h.elite
		kind_sign.queue_redraw()
	kind_sign.visible = kind != HereticSim.KNIFE
	_show_effects(h)
	if kind_sign.visible:
		kind_sign.scale = Vector2(-1.0 if RigData.is_mirrored(h.facing) else 1.0, 1.0)


## 2-3: the new set (HereticArt): the kind's f01 sheet (an elite's _elite one) at the sim's pose (`p`, HereticArt.pose), its glow, the shield and
## heal pictures.
func _show_fable(h: HereticSim, row: int, p: Array) -> void:
	var own: bool = HereticArt.has_kind(h.kind)  # R75: a kind without sheets: the knife's, coloured, with a sign
	if h.kind != kind or h.elite != elite:
		kind_sign.queue_redraw()
		bar.queue_redraw()
	kind_sign.visible = not own
	kind = h.kind
	elite = h.elite
	fable_anim = p[0]
	fable_column = p[1]
	var r: Dictionary = HereticArt.anim_row(h.kind, fable_anim)
	var cell: int = HereticArt.num(r, "cell", 32)
	var file: String = HereticArt.file_of(r, h.elite)
	var sheet: Texture2D = HereticArt.texture(file)
	if body.texture != sheet:
		body.texture = sheet
	body.region_rect = Rect2(HereticArt.cell_rect(cell, row, fable_column))
	body.position = Vector2(HereticArt.cell_offset(cell))
	body.modulate = Player.HIT_FLASH if h.flash_ticks > 0 else (Color.WHITE if own else KIND_TINT.get(h.kind, Color.WHITE))
	var g: Texture2D = HereticArt.glow(file, HereticArt.text(r, "emissive"))
	glow.visible = g != null
	if g != null:
		glow.texture = g
		glow.region_rect = body.region_rect
		glow.position = body.position
		glow.modulate = body.modulate
	_show_effects(h)


## 2-3: a priest's shield and heal on `h` (either set).
func _show_effects(h: HereticSim) -> void:
	shielded = h.shielded()
	var lift: float = (ELITE_SCALE if h.elite else 1.0) * FX_LIFT_PX
	_show_fx(shield_fx, "shield", shielded, h.clock, lift)
	_show_fx(heal_fx, "heal", h.alive() and h.heal_ticks > 0, h.clock, lift)


## 2-3: a picture of effect `fx` (HereticArt.fx_row) centred `lift` px over the feet while `on`, its frame at `ticks`.
func _show_fx(n: Node2D, fx: String, on: bool, ticks: int, lift: float) -> void:
	n.visible = on
	if not on:
		return
	var r: Dictionary = HereticArt.fx_row(fx)
	var file: String = HereticArt.text(r, "file")
	var rect: Rect2 = Rect2(HereticArt.fx_rect(fx, ticks))
	var base: Sprite2D = n.get_node(^"Base") as Sprite2D
	var lit: Sprite2D = n.get_node(^"Glow") as Sprite2D
	base.texture = HereticArt.texture(file)
	base.region_rect = rect
	var g: Texture2D = HereticArt.glow(file, HereticArt.text(r, "emissive"))
	lit.visible = g != null
	lit.texture = g
	lit.region_rect = rect
	n.position = Vector2(0.0, -lift)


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


## 2-3: the colour kind `k` (an elite with `is_elite`) is drawn in (white: the knife, not an elite).
static func tint_of(k: StringName, is_elite: bool) -> Color:
	var c: Color = KIND_TINT.get(k, Color.WHITE)
	return c * ELITE_TINT if is_elite else c


## 2-3: the weapon sign (beside the body, mirrored with it; the old set).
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
		HereticSim.ROOT:  # R75: roots out of the ground round its feet
			for at: Vector2 in [Vector2(-10, -3), Vector2(-6, -1), Vector2(4, -1), Vector2(8, -3)]:
				kind_sign.draw_rect(Rect2(at, Vector2(2, 3)), SIGN_DARK)
				kind_sign.draw_rect(Rect2(at + Vector2(0, -1), Vector2(1, 1)), SIGN_BLOOD)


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
	return (-h.attack_dir.normalized() * RECOIL_PX[since / RECOIL_STEP_TICKS]).round()


## The bar's place (its inside's top row) in the set drawn now: the new set's outline ends right over FABLE_TOPS (an elite's ×ELITE_SCALE).
func bar_y() -> int:
	if not ArtStyle.fable:
		return BAR_Y
	var top: int = FABLE_TOPS.get(kind, FABLE_TOPS[HereticSim.KNIFE])
	return -ceili(top * (ELITE_SCALE if elite else 1.0)) - BAR_SIZE.y - 1


func _draw_bar() -> void:
	var left: Vector2 = Vector2(-BAR_SIZE.x / 2 - 1, bar_y() - 1)
	if ArtStyle.fable:
		HpBar.paint(bar, left, BAR_SIZE, bar_fill(hp_ratio), HpBar.FOE)
		return
	bar.draw_rect(Rect2(left, Vector2(BAR_SIZE + Vector2i(2, 2))), BAR_BACK)
	bar.draw_rect(Rect2(left + Vector2.ONE, Vector2(bar_fill(hp_ratio), BAR_SIZE.y)), BAR_FILL)
