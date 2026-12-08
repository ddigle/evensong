class_name Heretic
extends Node2D
## The picture of one heretic (combat/heretic_sim.gd): the 03-pixel heretic_v02 sheet for its state and
## frame (feet origin like the players: a 32 cell's (16, 32), a 64 cell's (32, 48)), west = east
## mirrored (Rig scale.x = -1, ● R19 as for the players), the hit flash, and a small HP bar above the
## head once it has been hurt (drawn in code, unshaded; PLACEHOLDER: no HP art exists). The node sits
## on the feet so the y-sorted Entities sorts it with the characters. Light layer: the actors' (hard). M6a: a
## poison mark above the head while it is poisoned (EffectMarks, a code-drawn PLACEHOLDER). M9a: a taunt mark while the
## paladin's taunt forces it. M9b: a stun mark while stunned (the hurt pose held: HereticSim.anim) and a slow mark while slowed.
## 2-3 (● gameplay-design §9 R70; offline): each kind draws from its own sheets (KIND_SHEETS) in its own colour (KIND_TINT) with a small
## code-drawn sign of its weapon (the crossbow's bow, the firebomb's flask, the flagellant's scourge, the priest's sun), an elite ~1.2x in
## the elite colour on top (ELITE_SCALE, ELITE_TINT), a priest's shield a ring around it. PLACEHOLDER until the kinds' sheets come
## (art/fable-heretics: heretic_<kind>_f01_<anim>.png and the _elite copies): every kind uses the knife's heretic_v02 sheets, and the
## knife that is not an elite is drawn exactly as before (white, 1x, no sign).

const SHEETS: Array[Texture2D] = [
	preload("res://art/enemies/heretic_v02_walk.png"), preload("res://art/enemies/heretic_v02_idle.png"),
	preload("res://art/enemies/heretic_v02_attack.png"), preload("res://art/enemies/heretic_v02_hurt.png"),
	preload("res://art/enemies/heretic_v02_death.png"),
]
## 2-3: the sheets per kind (HereticSim.Anim order; the cells as HereticSim.CELLS). Swap a row when its kind's own sheets come.
const KIND_SHEETS: Dictionary[StringName, Array] = {
	&"knife": SHEETS, &"crossbow": SHEETS, &"firebomb": SHEETS, &"flagellant": SHEETS, &"priest": SHEETS,
}
## 2-3 PLACEHOLDER: the kinds' colours (multiplied over the sheet; warm, never blue: brief §4) and the elite's.
const KIND_TINT: Dictionary[StringName, Color] = {
	&"knife": Color(1.0, 1.0, 1.0), &"crossbow": Color(0.86, 0.92, 0.74), &"firebomb": Color(1.0, 0.80, 0.62),
	&"flagellant": Color(1.0, 0.70, 0.66), &"priest": Color(0.98, 0.92, 0.80),
}
const ELITE_TINT: Color = Color(1.0, 0.86, 0.5)
const ELITE_SCALE: float = 1.2
## 2-3 PLACEHOLDER: the weapon sign's place (from the feet) and colours, the shield ring.
const SIGN_AT: Vector2 = Vector2(6, -14)
const SIGN_DARK: Color = Color8(0x1a, 0x17, 0x14)
const SIGN_WOOD: Color = Color8(0x9c, 0x6a, 0x1f)
const SIGN_FIRE: Color = Color8(0xff, 0x7a, 0x1a)
const SIGN_BLOOD: Color = Color8(0xb8, 0x2e, 0x24)
const SIGN_GOLD: Color = Color8(0xf4, 0xc9, 0x5d)
const SHIELD_RING: Color = Color8(0xf4, 0xc9, 0x5d, 0xb0)
const SHIELD_RADIUS: float = 12.0
## IMPL: HP bar size and place (above the head, the frame top is 32 px above the feet).
const BAR_SIZE: Vector2i = Vector2i(14, 2)
const BAR_Y: int = -34
const BAR_BACK: Color = Color8(0x1a, 0x17, 0x14)
const BAR_FILL: Color = Color8(0xa3, 0x49, 0x2c)

var rig: Node2D
var body: Sprite2D
var bar: Node2D
## 2-3: the weapon sign and the shield ring (code-drawn, unshaded), and what they show.
var kind_sign: Node2D
var kind: StringName = HereticSim.KNIFE
var elite: bool = false
var shielded: bool = false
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


## Source rect of frame `f` of heretic animation `a` in sheet row `row`.
static func frame_rect(a: int, row: int, f: int) -> Rect2i:
	var c: int = HereticSim.CELLS[a]
	return Rect2i(Vector2i((HereticSim.FIRST_COLUMN[a] + f) * c, row * c), Vector2i(c, c))


## Where the cell's top-left goes relative to the feet: (16, 32) of a 32 frame, plus the 64 cell's pad.
static func cell_offset(a: int) -> Vector2i:
	var pad: int = (HereticSim.CELLS[a] - Config.CHAR_FRAME.x) / 2
	return -RigData.FRAME_ORIGIN - Vector2i(pad, pad)


func show_sim(h: HereticSim) -> void:
	sim_id = h.id
	if _snd_id == h.id and is_visible_in_tree():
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
	rig.position = Feel.jitter(_hitstop)
	_hitstop = maxi(_hitstop - 1, 0)
	position = h.pos.round()
	anim = h.anim()
	frame = h.frame()
	var row: int = RigData.sheet_row(h.facing)
	var size: float = ELITE_SCALE if h.elite else 1.0  # 2-3
	rig.scale = Vector2(-size if RigData.is_mirrored(h.facing) else size, size)
	var sheets: Array = KIND_SHEETS.get(h.kind, SHEETS)
	var sheet: Texture2D = sheets[anim]
	if body.texture != sheet:
		body.texture = sheet
	body.region_rect = Rect2(frame_rect(anim, row, frame))
	body.position = Vector2(cell_offset(anim))
	body.modulate = Player.HIT_FLASH if h.flash_ticks > 0 else tint_of(h.kind, h.elite)
	if h.kind != kind or h.elite != elite or h.shielded() != shielded:
		kind = h.kind
		elite = h.elite
		shielded = h.shielded()
		kind_sign.visible = kind != HereticSim.KNIFE or shielded
		kind_sign.queue_redraw()
	if kind_sign.visible:
		kind_sign.scale = Vector2(-1.0 if RigData.is_mirrored(h.facing) else 1.0, 1.0)
	var full: int = maxi(h.max_hp(), 1)  # 2-3: the kind's (an elite's) full HP; the knife's = Config.HERETIC_HP
	var ratio: float = float(h.hp) / full
	bar.visible = h.alive() and h.hp < full
	var kinds: Array[int] = []
	if h.alive() and h.poisoned():
		kinds.append(EffectMarks.Kind.POISON)
	if h.taunted():
		kinds.append(EffectMarks.Kind.TAUNT)  # M9a: the paladin's taunt forces it
	if h.stunned():
		kinds.append(EffectMarks.Kind.STUN)  # M9b
	if h.slowed():
		kinds.append(EffectMarks.Kind.SLOW)  # M9b
	marks.show_kinds(kinds)
	if ratio != hp_ratio:
		hp_ratio = ratio
		bar.queue_redraw()


## 2-3: the colour kind `k` (an elite with `is_elite`) is drawn in (white: the knife, not an elite).
static func tint_of(k: StringName, is_elite: bool) -> Color:
	var c: Color = KIND_TINT.get(k, Color.WHITE)
	return c * ELITE_TINT if is_elite else c


## 2-3: the weapon sign (beside the body, mirrored with it) and a shield's ring.
func _draw_sign() -> void:
	if shielded:
		kind_sign.draw_arc(Vector2(0, -10), SHIELD_RADIUS * (ELITE_SCALE if elite else 1.0), 0.0, TAU, 24, SHIELD_RING, 1.0)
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


## The bar's filled width (px) for an HP ratio (at least 1 px while alive).
static func bar_fill(ratio: float) -> int:
	return clampi(ceili(ratio * BAR_SIZE.x), 1 if ratio > 0.0 else 0, BAR_SIZE.x)


func _draw_bar() -> void:
	var left: Vector2 = Vector2(-BAR_SIZE.x / 2 - 1, BAR_Y - 1)
	bar.draw_rect(Rect2(left, Vector2(BAR_SIZE + Vector2i(2, 2))), BAR_BACK)
	bar.draw_rect(Rect2(left + Vector2.ONE, Vector2(bar_fill(hp_ratio), BAR_SIZE.y)), BAR_FILL)
