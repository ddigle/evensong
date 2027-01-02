class_name CreatureView
extends Node2D
## The picture of one creature (combat/creature_sim.gd, M11a). 2-3 (● R70 새 화풍): the f02 sheets (assets/concept/03-pixel/fable-creatures,
## src/build_f02.py --copy to res://art/fable/), drawn to the body's scale (a villager about 17 px tall). View only: the hit boxes, the
## ring's size and the snare's click are the rules' (Config.CREATURES).
## Every kind has one cell size (CELLS, multiples of 4, art at 1x): its rotations sheet is one row of four cells (south, east, north, west),
## its walk sheet three rows (south, east, north) of WALK_FRAMES frames. In every cell the feet are on the bottom row and the body is centred
## on the cell's middle column. Standing = the rotation's cell (CreatureSim.STAND), walking = the
## six-frame cycle (CreatureSim.frame: the walk's frame time, faster while it flees, Config.CREATURE_FLEE_FRAME_TICKS). West = the east
## cells mirrored by the Rig's scale.x = -1 (● R19 as for the players; the sheet's own west cell is that mirror and is never drawn).
## The node sits on the feet (the cell's bottom row just above it, like Character), so the y-sorted Entities sorts it with the characters;
## the light layer is the actors' (hard), like a heretic. A corpse's node sits lower, on its tile's bottom edge + CORPSE_SORT_PX (the picture
## stays on the feet): its kill's drops lie on that edge (ItemView), and it lies over them for its time instead of under them.
##
## Shows: the walk, the hit flash and the HP bar once hurt (HpBar, the heretic's rule, Heretic.bar_fill; unshaded) BAR_GAP
## px over the kind's tallest picture (height_of: every cell of its rotations and walk sheets, so the bar holds still while it turns and walks), the marks of
## a poison, a stun or a slow (EffectMarks) over the bar, and the corpse (corpse_image: its south standing picture turned a quarter clockwise,
## lying on its side with the head east, west mirrored by the Rig like the rest; its lowest row on the feet row).
## M11b (PLACEHOLDERS drawn in code, unshaded so they read at dusk): a rare creature's HP bar has a notch at the capture threshold
## (Config.CAPTURE_HP_PCT); a creature a snare can take has a blinking gold ring at its feet (glow_pixels); one a snare holds has a dashed
## rope back to where it was thrown from (rope_pixels); a blow that did nothing to it shows the refused cross (EffectMarks).
## The sheets are read into Images once (_measure: the tops, the corpses, the CPU pictures image() and icon() give), never while it
## walks: the body is a Sprite2D region of the imported sheet. CombatView reads them when it is set up on a map with a herd (warm), so
## the first creature does not read them mid-play (a session client's first batch).
## f02 (one standing picture cut into pieces that move by whole px, only the limbs differ): besides the walk a run (RUNS, the walk
## sheet's layout) while it flees, what it does while it stands (IDLES), and for the rare kinds a glow sheet per sheet (GLOWS:
## the fox's tail lamp, the stag's antlers, the owl's eyes and embers in their own colours and a soft light round them) drawn once more
## unshaded over the body, like the enemies' _emissive fire, so they shine in the dark. The glow breathes (GLOW_BREATH) and goes out with
## the creature. No light node: light is the altar's safety. The body is on the middle column in every direction (the feet, the bar and the
## ring share it; the fox's tail and lamp reach out beside it). The corpse is the south picture mirrored before it is turned, so the fox's
## tail lies behind it and not under it, and what glowed on it has gone dull (DULL).

## One there are only pictures of (LostFawn): no kind of the rules' (Config.CREATURES), the last in each table here.
const FAWN: StringName = &"fawn"
## IMPL: every kind's cell (W x H), as the sheets are packed (fable-creatures prompts.md).
const CELLS: Dictionary[StringName, Vector2i] = {
	&"hare": Vector2i(24, 16),
	&"deer": Vector2i(32, 28),
	&"lamp_fox": Vector2i(40, 24),
	&"silver_stag": Vector2i(32, 36),
	&"ash_owl": Vector2i(24, 20),
	FAWN: Vector2i(32, 28),
}
## The rotations sheets: one row, ROTATION_CELLS cells (south, east, north, west).
const ROTATIONS: Dictionary[StringName, Texture2D] = {
	&"hare": preload("res://art/fable/hare_f02_rotations.png"),
	&"deer": preload("res://art/fable/deer_f02_rotations.png"),
	&"lamp_fox": preload("res://art/fable/lamp_fox_f02_rotations.png"),
	&"silver_stag": preload("res://art/fable/silver_stag_f02_rotations.png"),
	&"ash_owl": preload("res://art/fable/ash_owl_f02_rotations.png"),
	FAWN: preload("res://art/fable/fawn_f02_rotations.png"),
}
## The walk sheets: rows south, east, north (RigData.sheet_row), WALK_FRAMES columns.
const WALKS: Dictionary[StringName, Texture2D] = {
	&"hare": preload("res://art/fable/hare_f02_walk.png"),
	&"deer": preload("res://art/fable/deer_f02_walk.png"),
	&"lamp_fox": preload("res://art/fable/lamp_fox_f02_walk.png"),
	&"silver_stag": preload("res://art/fable/silver_stag_f02_walk.png"),
	&"ash_owl": preload("res://art/fable/ash_owl_f02_walk.png"),
	FAWN: preload("res://art/fable/fawn_f02_walk.png"),
}
## f02: the run (a fleeing creature's bound, the owl's low flight), the walk sheets' rows and columns.
const RUNS: Dictionary[StringName, Texture2D] = {
	&"hare": preload("res://art/fable/hare_f02_run.png"),
	&"deer": preload("res://art/fable/deer_f02_run.png"),
	&"lamp_fox": preload("res://art/fable/lamp_fox_f02_run.png"),
	&"silver_stag": preload("res://art/fable/silver_stag_f02_run.png"),
	&"ash_owl": preload("res://art/fable/ash_owl_f02_run.png"),
	FAWN: preload("res://art/fable/fawn_f02_run.png"),
}
## f02: what it does while it stands, the same rows and columns: frame 0 = the standing picture, 1 = a breath, the rest its own (the hare
## sniffs, the deer grazes and from behind looks about, the fox's tail sways, the stag paws, the owl blinks); 2 and 5 lead in and out.
const IDLES: Dictionary[StringName, Texture2D] = {
	&"hare": preload("res://art/fable/hare_f02_idle.png"),
	&"deer": preload("res://art/fable/deer_f02_idle.png"),
	&"lamp_fox": preload("res://art/fable/lamp_fox_f02_idle.png"),
	&"silver_stag": preload("res://art/fable/silver_stag_f02_idle.png"),
	&"ash_owl": preload("res://art/fable/ash_owl_f02_idle.png"),
	FAWN: preload("res://art/fable/fawn_f02_idle.png"),
}
## IMPL (f02): the idle frames in the order they are shown, one every IDLE_STEP_TICKS, round and round (each creature starts elsewhere:
## IDLE_ID_STEPS per id); out of breath (CreatureSim.State.REST) it pants: frames 0 and 1 every PANT_STEP_TICKS.
const IDLE_PLAY: Dictionary[StringName, Array] = {
	&"hare": [0, 0, 0, 1, 1, 0, 0, 0, 2, 3, 2, 3, 2, 4, 0, 1, 1, 0, 0, 0, 1, 1, 0, 5, 1, 0],
	&"deer": [0, 0, 0, 1, 1, 1, 0, 0, 0, 2, 3, 3, 4, 3, 4, 3, 3, 4, 3, 3, 5, 0, 0, 0, 1, 1],
	&"lamp_fox": [0, 0, 1, 1, 1, 0, 2, 3, 3, 4, 0, 5, 5, 0, 2, 3, 3, 4, 0, 0, 1, 1, 1, 0, 0, 5],
	&"silver_stag": [0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 0, 2, 3, 4, 5, 2, 3, 4, 5, 1],
	&"ash_owl": [0, 0, 0, 0, 1, 1, 1, 2, 0, 0, 0, 0, 1, 1, 1, 0, 0, 2, 0, 3, 4, 3, 4, 1, 5, 1],
	FAWN: [0, 0, 0, 1, 1, 1, 0, 0, 0, 2, 3, 3, 4, 3, 4, 3, 3, 4, 3, 3, 5, 0, 0, 0, 1, 1],
}
const IDLE_STEP_TICKS: int = 12
const IDLE_ID_STEPS: int = 7
const PANT_STEP_TICKS: int = 9
## IMPL (f02): a creature that stops where that order (it runs on while the creature walks) is at frame 3 or 4 shows frame 2 for this many
## ticks of its clock first: the deer lowers its head instead of having it on the ground the moment it stops.
const IDLE_LEAD_TICKS: int = 8
## f02: what glows on each of those sheets (key: the sheet; the same cells), the rare kinds' only.
const GLOWS: Dictionary[Texture2D, Texture2D] = {
	preload("res://art/fable/lamp_fox_f02_rotations.png"): preload("res://art/fable/lamp_fox_f02_rotations_glow.png"),
	preload("res://art/fable/lamp_fox_f02_walk.png"): preload("res://art/fable/lamp_fox_f02_walk_glow.png"),
	preload("res://art/fable/lamp_fox_f02_run.png"): preload("res://art/fable/lamp_fox_f02_run_glow.png"),
	preload("res://art/fable/lamp_fox_f02_idle.png"): preload("res://art/fable/lamp_fox_f02_idle_glow.png"),
	preload("res://art/fable/silver_stag_f02_rotations.png"): preload("res://art/fable/silver_stag_f02_rotations_glow.png"),
	preload("res://art/fable/silver_stag_f02_walk.png"): preload("res://art/fable/silver_stag_f02_walk_glow.png"),
	preload("res://art/fable/silver_stag_f02_run.png"): preload("res://art/fable/silver_stag_f02_run_glow.png"),
	preload("res://art/fable/silver_stag_f02_idle.png"): preload("res://art/fable/silver_stag_f02_idle_glow.png"),
	preload("res://art/fable/ash_owl_f02_rotations.png"): preload("res://art/fable/ash_owl_f02_rotations_glow.png"),
	preload("res://art/fable/ash_owl_f02_walk.png"): preload("res://art/fable/ash_owl_f02_walk_glow.png"),
	preload("res://art/fable/ash_owl_f02_run.png"): preload("res://art/fable/ash_owl_f02_run_glow.png"),
	preload("res://art/fable/ash_owl_f02_idle.png"): preload("res://art/fable/ash_owl_f02_idle_glow.png"),
}
const ROTATION_CELLS: int = 4
const WALK_FRAMES: int = CreatureSim.WALK_FRAMES
## IMPL: HP bar height and how far above the picture's top row it sits, and the gap between the bar and the marks.
const BAR_HEIGHT: int = 2
const BAR_GAP: int = 2
const MARK_GAP: int = 6
## IMPL (M11b): the ring's dots and how often they swap, how far it reaches past the hit box and how tall it is, its and the rope's colours
## (§4 faith gold; cream), the rope's dash (lit of each DASH px).
const GLOW_DOTS: int = 20
const GLOW_STEP_TICKS: int = 15
const GLOW_MARGIN_PX: int = 3
const GLOW_HALF_HEIGHT_PX: int = 3
const GLOW_COLOUR: Color = Color8(0xf4, 0xc9, 0x5d)
const ROPE_COLOUR: Color = Color8(0xdc, 0xc4, 0x9a)
const ROPE_DASH: int = 4
const ROPE_LIT: int = 2
## IMPL (M11 creature art review): how far below its tile's bottom edge a corpse sorts (past its drops on that edge, ItemView).
const CORPSE_SORT_PX: int = 1
## Heretic.ash. PROVISIONAL (by eye).
const ASH_TICKS: int = 28
var ash: float = 0.0
## Heretic's.
var data: WorldData
var _falls: Vector2 = Vector2.ZERO
var _rocks: Vector2 = Vector2.ZERO  # Fall.rocked, and the ticks it still does
var _rocks_left: int = 0
## IMPL (f02): the glow's strength, one step every GLOW_BREATH_TICKS of the creature's clock (a slow breath, never out).
const GLOW_BREATH: Array[float] = [1.0, 0.94, 0.86, 0.8, 0.86, 0.94]
const GLOW_BREATH_TICKS: int = 14
## IMPL (f02): the colour a corpse's glowing px go to, and how far (the lamp, the antlers and the eyes are out).
const DULL: Color = Color8(0x4a, 0x37, 0x2c)
const DULL_SHARE: float = 0.65

## The rotations and walk sheets as RGBA8 Images (key "<kind>/rot", "<kind>/walk"), each kind's first opaque row over all their cells, its
## height and its corpse. Filled once by _measure.
static var _sheets: Dictionary[String, Image] = {}
static var _tops: Dictionary[StringName, int] = {}
static var _corpses: Dictionary[StringName, ImageTexture] = {}
static var _heights: Dictionary[StringName, int] = {}

var stands: Vector2 = Vector2.INF  # where it is, not on whole px as the node (Cards3D.stands)
var rig: Node2D
var body: Sprite2D
## f02: the body's glowing part (GLOWS), the body's cell unshaded.
var glow: Sprite2D
var bar: Node2D
## M11b: the ring and the rope, under the body.
var halo: Node2D
var marks: EffectMarks
var sim_id: int = 0
## 2-1a (Sfx): the HP and life the sounds last saw of sim `_snd_id` (another sim: nothing on its first look).
var _snd_id: int = -1
var _snd_hp: int = 0
var _snd_alive: bool = true
## 2-1a (Feel): poisoned at the last look, and the syncs left of the hit pause's shake.
var _snd_poisoned: bool = false
var _snd_refused: int = 0
var _hitstop: int = 0
## What is shown (tests read it): the kind, the sheet row (0 south, 1 east, 2 north), the frame (CreatureSim.STAND or a walk frame).
var kind: StringName = &""
var row: int = 0
var _looks: WayShown = WayShown.new()
var frame: int = CreatureSim.STAND
## f02: the frame is the run sheet's (it flees), and the idle sheet's frame a standing one shows (STAND: the standing picture).
var running: bool = false
var idle_frame: int = CreatureSim.STAND
var _idle_lead_to: int = 0
var hp_ratio: float = 1.0
## M11b: the ring's phase (-1 = no ring), the rope's far end from the feet (zero = no rope).
var glow_phase: int = -1
var rope_to: Vector2i = Vector2i.ZERO
var _bar_top: int = 0
## perf [5]: what the last show set (its pose and marks packed, the feet, the HP, the kind); -1 = nothing yet.
var _shown_key: int = -1
var _shown_feet: Vector2 = Vector2.INF
var _shown_hp: int = -1
var _shown_hp_max: int = -1
var _shown_kind: StringName = &""


func _init() -> void:
	_measure()
	halo = Node2D.new()
	halo.name = &"Halo"
	halo.material = FixtureView.unshaded_material()
	halo.visible = false
	halo.draw.connect(_draw_halo)
	add_child(halo)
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
	bar = Node2D.new()
	bar.name = &"HpBar"
	bar.material = FixtureView.unshaded_material()
	bar.visible = false
	bar.draw.connect(_draw_bar)
	add_child(bar)
	light_mask = Config.LIGHT_LAYER_ACTORS
	marks = EffectMarks.new()
	add_child(marks)


## The cell size of kind `k` (all its cells, every sheet).
static func cell_size(k: StringName) -> Vector2i:
	return CELLS[k]


## The sheet that holds frame `f` of kind `k`: the rotations for CreatureSim.STAND, else the walk (the run when `run`).
static func sheet(k: StringName, f: int, run: bool = false) -> Texture2D:
	return ROTATIONS[k] if f == CreatureSim.STAND else (RUNS[k] if run else WALKS[k])


## The cell of kind `k` in sheet row `r` (RigData.sheet_row: 0 south, 1 east, 2 north) and frame `f` on sheet(k, f).
static func region(k: StringName, r: int, f: int) -> Rect2i:
	var s: Vector2i = cell_size(k)
	if f == CreatureSim.STAND:
		return Rect2i(Vector2i(r * s.x, 0), s)
	return Rect2i(Vector2i(f * s.x, r * s.y), s)


## The picture (the whole cell, RGBA8) of `k` in sheet row `r`, frame `f`, read from the sheet (no texture is read: _measure keeps it).
static func image(k: StringName, r: int, f: int) -> Image:
	_measure()
	var img: Image = _sheets["%s/%s" % [k, "rot" if f == CreatureSim.STAND else "walk"]]
	return img.get_region(region(k, r, f))


## Where the cell's top-left goes relative to the feet: bottom middle on the feet (every cell's width is even).
static func picture_offset(k: StringName) -> Vector2i:
	var s: Vector2i = cell_size(k)
	return Vector2i(-s.x / 2, -s.y)


## The bar's place (its outline's top row).
func bar_y() -> int:
	return -height_of(kind) - BAR_GAP - BAR_HEIGHT - 2


## How tall kind `k` stands: from its feet row to the first opaque row of the tallest of all its cells (the HP bar's place). perf [5]: kept
## per kind once measured (the sheets do not change while the game runs). `_set` says nothing any more: test_r85 still passes it.
static func height_of(k: StringName, _set: bool = true) -> int:
	var h: int = _heights.get(k, -1)
	if h >= 0:
		return h
	_measure()
	h = cell_size(k).y - _tops[k]
	_heights[k] = h
	return h


## The corpse of `k`: its south standing picture mirrored (what hangs to the right of it, the fox's tail, lies behind it), what glows on it
## gone dull, turned a quarter clockwise (on its side, the head east) and cropped to what is drawn.
static func corpse_image(k: StringName) -> Image:
	var south: int = RigData.sheet_row(RigData.Dir.SOUTH)
	var img: Image = image(k, south, CreatureSim.STAND)
	var shine: Texture2D = GLOWS.get(ROTATIONS[k])
	if shine != null:
		var lit: Image = LightGen.to_rgba8(shine.get_image()).get_region(region(k, south, CreatureSim.STAND))
		for y: int in img.get_height():
			for x: int in img.get_width():
				if lit.get_pixel(x, y).a8 == 255:
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(DULL, DULL_SHARE))
	img.flip_x()
	img.rotate_90(CLOCKWISE)
	return img.get_region(img.get_used_rect())


static func corpse_texture(k: StringName) -> ImageTexture:
	_measure()
	return _corpses[k]


## Where the corpse's top-left goes relative to the feet: bottom middle on the feet.
static func corpse_offset(k: StringName) -> Vector2i:
	var s: Vector2i = corpse_texture(k).get_size()
	return Vector2i(-s.x / 2, -s.y)


## Where a corpse's node sits (its y-sort point) for feet `feet` (whole px): its tile's bottom edge + CORPSE_SORT_PX, past its kill's drops.
static func corpse_sort_y(feet: Vector2) -> float:
	return float((Aim.feet_cell(feet).y + 1) * Config.TILE + CORPSE_SORT_PX)


## The collection panel's picture of `k`: its east standing picture, cropped to what is drawn.
static func icon(k: StringName) -> Image:
	var img: Image = image(k, RigData.sheet_row(RigData.Dir.EAST), CreatureSim.STAND)
	return img.get_region(img.get_used_rect())


## The first row of `img` with an opaque pixel (alpha >= 128), or its height when none.
static func first_opaque_row(img: Image) -> int:
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a8 >= 128:
				return y
	return img.get_height()


## Reads the sheets now (CombatView.setup on a map with a herd), not when the first creature comes.
static func warm() -> void:
	_measure()


## Reads every kind's rotations and walk sheet once and keeps the tops (the bar) and the corpses.
static func _measure() -> void:
	if not _sheets.is_empty():
		return
	for k: StringName in CELLS:
		_sheets["%s/rot" % k] = LightGen.to_rgba8(sheet(k, CreatureSim.STAND).get_image())
		_sheets["%s/walk" % k] = LightGen.to_rgba8(sheet(k, 0).get_image())
	for k2: StringName in CELLS:
		var top: int = CELLS[k2].y
		for r: int in RigData.ROWS:
			top = mini(top, first_opaque_row(image(k2, r, CreatureSim.STAND)))
			for f: int in WALK_FRAMES:
				top = mini(top, first_opaque_row(image(k2, r, f)))
		_tops[k2] = top
		_corpses[k2] = ImageTexture.create_from_image(corpse_image(k2))


## `once` (perf [2]): the only show of this tick (CombatView.creatures_by_owner). The hit pause then also counts down the show that was
## made before the herd's step, so it lasts and shakes as when every tick showed it twice.
func show_sim(c: CreatureSim, once: bool = false) -> void:
	ash = c.ashen(ASH_TICKS)
	var walked: bool = sim_id == c.id and kind == c.kind and frame != CreatureSim.STAND
	sim_id = c.id
	if _snd_id == c.id and is_visible_in_tree():
		var lost: int = _snd_hp - c.hp
		if _snd_alive and not c.alive():
			Sfx.play(&"death", c.pos)
		elif lost <= 0 and c.refused_ticks > _snd_refused and c.refused_by != 0:
			Sfx.play(&"clink", c.pos)  # as on a pillar: this hand does nothing to it
		elif lost > 0:
			Sfx.play(&"hit" if c.rare() else Feel.struck_sound(c.hurt_by, c.hurt_how, Feel.poison_tick(_snd_poisoned or c.poisoned(), lost)), c.pos)
		if lost > 0:
			var poison: bool = Feel.poison_tick(_snd_poisoned or c.poisoned(), lost)
			if not poison:
				var way: Vector2 = Fall.struck(c.pos, c.hurt_by, c.hurt_from, c.facing, c.hurt_how)
				if c.alive():
					_rocks = Fall.reach(data, c.pos, way, c.hurt_how)
					_rocks_left = Fall.ROCK_TICKS
				else:
					_falls = Fall.reach(data, c.pos, way, c.hurt_how)
					Fall.shed(self, c.pos, way, false)
			_hitstop = Feel.foe_hit(self, c.pos, lost, not c.alive(), poison,
				Feel.BODY_UP, height_of(c.kind) + BAR_GAP + BAR_HEIGHT + 4, false, false, Element.foe_of(c), c.hurt_by, c.hurt_how)
	elif _snd_id != c.id:
		_looks = WayShown.new()
		_hitstop = 0
		_falls = Vector2.ZERO
		_rocks_left = 0
	_snd_id = c.id
	_snd_hp = c.hp
	_snd_alive = c.alive()
	_snd_poisoned = c.poisoned()
	_snd_refused = c.refused_ticks
	if once:
		_hitstop = maxi(_hitstop - CombatView.steps, 0)
		_rocks_left = maxi(_rocks_left - CombatView.steps, 0)
	rig.position = Feel.jitter(_hitstop)
	_hitstop = maxi(_hitstop - CombatView.steps, 0)
	kind = c.kind
	var feet: Vector2 = c.pos.round()
	var slid: Vector2 = Vector2.ZERO
	stands = c.pos
	if c.alive():
		slid = Fall.rocked(_rocks, _rocks_left)
		stands += slid
		slid = slid.round()
	elif _falls != Vector2.ZERO:
		slid = Fall.gone(_falls, c.state_ticks).round()
	_rocks_left = maxi(_rocks_left - CombatView.steps, 0)
	var facing: int = _looks.of(c.pos, c.facing, Vector2.ZERO, c.stunned() or c.held() or not c.alive())
	row = RigData.sheet_row(facing)
	frame = c.frame()
	running = c.state == CreatureSim.State.FLEE and frame != CreatureSim.STAND
	idle_frame = idle_of(c, facing)
	if idle_frame != 3 and idle_frame != 4:
		_idle_lead_to = 0
	elif walked:
		_idle_lead_to = c.clock + IDLE_LEAD_TICKS
	if c.clock < _idle_lead_to:
		idle_frame = 2
	var dead: bool = not c.alive()
	var mask: int = (1 if c.poisoned() else 0) | (2 if c.stunned() else 0) | (4 if c.slowed() else 0) \
		| (8 if c.refused_ticks > 0 and c.alive() else 0)
	var phase: int = (c.clock / GLOW_STEP_TICKS) % 2 if c.can_be_taken() else -1
	var rope: Vector2i = Vector2i((c.held_from - c.pos).round()) if c.held() else Vector2i.ZERO
	# perf [5]: what the rest of this shows; the same as at the last show: nothing to set (the sound, the hit pause and the idle lead ran above)
	var key: int = row | (frame + 1) << 2 | (idle_frame + 1) << 6 | (1 if running else 0) << 10 \
		| (1 if RigData.is_mirrored(facing) else 0) << 11 | (1 if dead else 0) << 12 | (1 if c.flash_ticks > 0 else 0) << 13 \
		| ((c.clock / GLOW_BREATH_TICKS) % GLOW_BREATH.size()) << 14 | mask << 17 | (phase + 1) << 21
	if key == _shown_key and feet + slid == _shown_feet and c.hp == _shown_hp and c.hp_max() == _shown_hp_max and rope == rope_to \
			and kind == _shown_kind:
		return
	_shown_key = key
	_shown_feet = feet + slid
	_shown_hp = c.hp
	_shown_hp_max = c.hp_max()
	_shown_kind = kind
	position = feet if dead else feet + slid
	rig.scale = Vector2(-1.0 if RigData.is_mirrored(facing) else 1.0, 1.0)
	var tex: Texture2D = corpse_texture(kind) if dead else (IDLES[kind] if idle_frame > 0 else sheet(kind, frame, running))
	if body.texture != tex:
		body.texture = tex
	body.region_enabled = not dead
	var cell: Rect2 = Rect2(region(kind, row, idle_frame if idle_frame > 0 else frame))
	if not dead and body.region_rect != cell:
		body.region_rect = cell
	body.position = Vector2(corpse_offset(kind) if dead else picture_offset(kind))
	if dead:
		position.y = corpse_sort_y(feet)
		body.position.y += feet.y - position.y  # the picture stays on the feet
		position += slid
	body.modulate = Player.HIT_FLASH if c.flash_ticks > 0 else Color.WHITE
	var shine: Texture2D = null if dead else GLOWS.get(tex)
	glow.visible = shine != null
	if shine != null:
		if glow.texture != shine:
			glow.texture = shine
		if glow.region_rect != cell:
			glow.region_rect = cell
		glow.position = body.position
		glow.modulate = Color(body.modulate, breath(c.clock))
	var top: int = bar_y()
	var ratio: float = float(c.hp) / c.hp_max()
	bar.visible = c.alive() and c.hp < c.hp_max()
	if ratio != hp_ratio or top != _bar_top:
		hp_ratio = ratio
		_bar_top = top
		bar.queue_redraw()
	var kinds: Array[int] = []
	if mask & 1:
		kinds.append(EffectMarks.Kind.POISON)
	if mask & 2:
		kinds.append(EffectMarks.Kind.STUN)
	if mask & 4:
		kinds.append(EffectMarks.Kind.SLOW)
	if mask & 8:
		kinds.append(EffectMarks.Kind.REFUSED)  # M11b
	marks.show_kinds(kinds)
	marks.position = Vector2(0.0, top - MARK_GAP - EffectMarks.SIZE - EffectMarks.MARK_Y)
	if phase != glow_phase or rope != rope_to:
		glow_phase = phase
		rope_to = rope
		halo.queue_redraw()
	halo.visible = (phase >= 0 or rope != Vector2i.ZERO) and not MapCam.now.dotted  # there OurRings3D and Snare3D have them


## f02: the idle sheet's frame `c` shows now (IDLE_PLAY), STAND when it walks, lies dead, is stunned or held by a snare (it stands still).
static func idle_of(c: CreatureSim, seen: int = -1) -> int:
	if c.walking or not c.alive() or c.stunned() or c.held():
		return CreatureSim.STAND
	if c.state == CreatureSim.State.REST:
		return (c.clock / PANT_STEP_TICKS) % 2
	var play: Array = IDLE_PLAY[c.kind]
	var f: int = play[(c.clock / IDLE_STEP_TICKS + c.id * IDLE_ID_STEPS) % play.size()]
	if c.kind == FAWN and (c.facing if seen < 0 else seen) == RigData.Dir.SOUTH and (f == 3 or f == 4):
		return 2  # grazing seen from before its back looks like a mushroom's cap
	return f


## f02: how strong the glow is at `clock` (the creature's: the herd's clock, so a session's screens breathe together).
static func breath(clock: int) -> float:
	return GLOW_BREATH[(clock / GLOW_BREATH_TICKS) % GLOW_BREATH.size()]


## M11b: the ring's dots of kind `k` in `phase` (0, 1: every other dot), relative to the feet: an ellipse GLOW_MARGIN_PX past its hit box,
## GLOW_HALF_HEIGHT_PX tall, centred a px above the feet.
static func glow_pixels(k: StringName, phase: int) -> Array[Vector2i]:
	var row_of: Dictionary = Config.CREATURES[k]
	var half_x: float = row_of["hit_radius_px"]
	half_x += GLOW_MARGIN_PX
	var out: Array[Vector2i] = []
	for i: int in GLOW_DOTS:
		if i % 2 != phase:
			continue
		var a: float = TAU * i / GLOW_DOTS
		var p: Vector2i = Vector2i(roundi(half_x * cos(a)), roundi(GLOW_HALF_HEIGHT_PX * sin(a)) - 1)
		if not out.has(p):
			out.append(p)
	return out


## M11b: the rope's lit px, relative to the feet, from 4 px above the feet to `to`.
static func rope_pixels(to: Vector2i) -> Array[Vector2i]:
	var from: Vector2i = Vector2i(0, -4)
	var out: Array[Vector2i] = []
	var steps: int = maxi(absi(to.x - from.x), absi(to.y - from.y))
	for k: int in steps + 1:
		if k % ROPE_DASH < ROPE_LIT:
			var t: float = float(k) / maxi(steps, 1)
			out.append(Vector2i(Vector2(from).lerp(Vector2(to), t).round()))
	return out


func _draw_halo() -> void:
	if glow_phase >= 0:
		for p: Vector2i in glow_pixels(kind, glow_phase):
			halo.draw_rect(Rect2(Vector2(p), Vector2.ONE), GLOW_COLOUR)
	if rope_to != Vector2i.ZERO:
		for p: Vector2i in rope_pixels(rope_to):
			halo.draw_rect(Rect2(Vector2(p), Vector2.ONE), ROPE_COLOUR)


## M11b: the notch's column in the HP bar's fill: the capture threshold's share of its width.
static func notch_x() -> int:
	return Heretic.BAR_SIZE.x * Config.CAPTURE_HP_PCT / 100


func _draw_bar() -> void:
	var w: int = Heretic.BAR_SIZE.x
	var left: Vector2 = Vector2(-w / 2 - 1, _bar_top)
	HpBar.paint(bar, left, Vector2i(w, BAR_HEIGHT), Heretic.bar_fill(hp_ratio), HpBar.FOE)
	if Creatures.is_rare(kind):
		HpBar.notch(bar, left, Vector2i(w, BAR_HEIGHT), notch_x())  # M11b: standing out of the bar
